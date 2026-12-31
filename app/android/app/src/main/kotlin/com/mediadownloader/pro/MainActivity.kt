package com.mediadownloader.pro

import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Hosts two channels:
 *
 *  * `com.mediadownloader.pro/share` — receives links shared from other apps
 *    (ACTION_SEND text/plain) and hands them to Dart, both when the app is
 *    cold-started by the share and while it is already running.
 *  * `com.mediadownloader.pro/ytdlp` + `/ytdlp_progress` — the on-device
 *    download engine: yt-dlp and FFmpeg run inside the app (bundled Python),
 *    so nothing is sent to a server. `update` fetches the latest yt-dlp
 *    release so a platform change does not need a new APK.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialSharedText: String? = null

    private var ytdlpChannel: MethodChannel? = null
    private var progressChannel: EventChannel? = null
    private var progressSink: EventChannel.EventSink? = null

    private val engineExecutor: ExecutorService = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var engineInitialized = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialSharedText = extractSharedText(intent)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mediadownloader.pro/share",
        )
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "getInitialSharedText") {
                result.success(initialSharedText)
                initialSharedText = null
            } else {
                result.notImplemented()
            }
        }

        ytdlpChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mediadownloader.pro/ytdlp",
        )
        progressChannel = EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mediadownloader.pro/ytdlp_progress",
        )
        progressChannel?.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                progressSink = events
            }

            override fun onCancel(arguments: Any?) {
                progressSink = null
            }
        })

        ytdlpChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "init" -> runAsync(result) {
                    ensureEngine()
                    null
                }

                "version" -> runAsync(result) {
                    ensureEngine()
                    engineVersion()
                }

                "update" -> runAsync(result) {
                    ensureEngine()
                    val status = YoutubeDL.getInstance()
                        .updateYoutubeDL(applicationContext, YoutubeDL.UpdateChannel.STABLE)
                    status?.name ?: "UNKNOWN"
                }

                "info" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.error("BAD_ARGS", "url is required", null)
                    } else {
                        runAsync(result) {
                            ensureEngine()
                            fetchInfo(url)
                        }
                    }
                }

                "download" -> {
                    val url = call.argument<String>("url")
                    val formatSelector = call.argument<String>("formatSelector")
                    val outputDir = call.argument<String>("outputDir")
                    val outputTemplate = call.argument<String>("outputTemplate")
                    val taskId = call.argument<String>("taskId")
                    val extractAudio = call.argument<Boolean>("extractAudio") ?: false
                    val audioFormat = call.argument<String>("audioFormat")
                    if (url.isNullOrBlank() ||
                        formatSelector.isNullOrBlank() ||
                        outputDir.isNullOrBlank() ||
                        taskId.isNullOrBlank()
                    ) {
                        result.error("BAD_ARGS", "url, formatSelector, outputDir and taskId are required", null)
                    } else {
                        runAsync(result) {
                            ensureEngine()
                            download(
                                url = url,
                                formatSelector = formatSelector,
                                outputDir = outputDir,
                                outputTemplate = outputTemplate ?: "%(title)s.%(ext)s",
                                taskId = taskId,
                                extractAudio = extractAudio,
                                audioFormat = audioFormat,
                            )
                        }
                    }
                }

                "cancel" -> {
                    val taskId = call.argument<String>("taskId")
                    if (taskId.isNullOrBlank()) {
                        result.error("BAD_ARGS", "taskId is required", null)
                    } else {
                        runAsync(result) { YoutubeDL.getInstance().destroyProcessById(taskId) }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val text = extractSharedText(intent)
        if (text != null) {
            channel?.invokeMethod("onSharedText", text)
        }
    }

    override fun onDestroy() {
        progressChannel?.setStreamHandler(null)
        ytdlpChannel?.setMethodCallHandler(null)
        engineExecutor.shutdown()
        super.onDestroy()
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent?.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            return intent.getStringExtra(Intent.EXTRA_TEXT)
        }
        return null
    }

    /**
     * yt-dlp's bundled Python has to be unpacked once per install; FFmpeg is
     * required for audio extraction (`-x`). Both calls are idempotent.
     */
    @Synchronized
    private fun ensureEngine() {
        if (engineInitialized) return
        YoutubeDL.getInstance().init(applicationContext)
        FFmpeg.getInstance().init(applicationContext)
        engineInitialized = true
    }

    /**
     * Installed yt-dlp version, e.g. `2025.11.12`; null when the engine cannot
     * answer. Read by running `--version`, which is the same path a download
     * uses, so it cannot disagree with what actually runs.
     */
    private fun engineVersion(): String? {
        return try {
            val response = YoutubeDL.getInstance()
                .execute(YoutubeDLRequest(listOf("--version")))
            response.out.trim().ifBlank { null }
        } catch (e: Exception) {
            null
        }
    }

    /** yt-dlp's `--dump-single-json` for one link, handed to Dart as JSON. */
    private fun fetchInfo(url: String): String {
        val request = YoutubeDLRequest(url)
        request.addOption("--dump-single-json")
        request.addOption("--no-playlist")
        request.addOption("--no-warnings")
        request.addOption("--no-update")
        return YoutubeDL.getInstance().execute(request).out.trim()
    }

    /**
     * Runs yt-dlp for one link and returns the finished file's absolute path.
     * `--print after_move:filepath` reports the real path after FFmpeg
     * merging/extraction, which the output template alone cannot predict.
     */
    private fun download(
        url: String,
        formatSelector: String,
        outputDir: String,
        outputTemplate: String,
        taskId: String,
        extractAudio: Boolean,
        audioFormat: String?,
    ): String {
        val dir = File(outputDir)
        dir.mkdirs()

        val request = YoutubeDLRequest(url)
        request.addOption("--no-playlist")
        request.addOption("--no-update")
        request.addOption("-f", formatSelector)
        request.addOption("-o", File(dir, outputTemplate).absolutePath)
        if (extractAudio) {
            request.addOption("-x")
            if (!audioFormat.isNullOrBlank()) {
                request.addOption("--audio-format", audioFormat)
            }
        }
        request.addOption("--no-simulate")
        request.addOption("--print", "after_move:filepath")

        val response = YoutubeDL.getInstance().execute(request, taskId) { progress, etaSeconds, _ ->
            mainHandler.post {
                progressSink?.success(
                    mapOf(
                        "taskId" to taskId,
                        "progress" to progress.toDouble(),
                        "etaSeconds" to etaSeconds,
                    ),
                )
            }
        }

        val path = response.out
            .lines()
            .map { it.trim() }
            .lastOrNull { it.startsWith("/") && File(it).exists() }
        return path ?: throw IllegalStateException(
            "yt-dlp finished but reported no output file" +
                if (response.err.isBlank()) "" else ": ${response.err.trim().take(400)}",
        )
    }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
        engineExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: YoutubeDL.CanceledException) {
                mainHandler.post { result.error("CANCELLED", "cancelled", null) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error(
                        "YTDLP_ERROR",
                        e.message ?: e.javaClass.simpleName,
                        null,
                    )
                }
            }
        }
    }
}
