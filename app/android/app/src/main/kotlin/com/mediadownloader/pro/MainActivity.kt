package com.mediadownloader.pro

import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import com.yausername.youtubedl_android.YoutubeDLResponse
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit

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
 *
 * Every yt-dlp run is guarded by a stall watchdog. `YoutubeDL.execute()`
 * blocks on `Process.waitFor()` with no timeout, so a run that never prints
 * anything (a stuck challenge solve, a dead network call) used to leave the
 * task sitting at 0% forever with no error at all. The watchdog stops the
 * process and turns that into a real failure with the last lines yt-dlp
 * printed, so the UI can never be silent again.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialSharedText: String? = null

    private var appChannel: MethodChannel? = null
    private var ytdlpChannel: MethodChannel? = null
    private var progressChannel: EventChannel? = null
    private var progressSink: EventChannel.EventSink? = null

    private val engineExecutor: ExecutorService = Executors.newCachedThreadPool()
    private val watchdogExecutor: ScheduledExecutorService =
        Executors.newSingleThreadScheduledExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    /** Last time each running yt-dlp process produced output, by task id. */
    private val lastOutputAt = ConcurrentHashMap<String, Long>()

    /** Idle time (ms) recorded when the watchdog stopped a process. */
    private val stalledFor = ConcurrentHashMap<String, Long>()

    /** The last few lines yt-dlp printed, per task id, for error reports. */
    private val lastLines = ConcurrentHashMap<String, ArrayDeque<String>>()

    /** Set while `updateYoutubeDL` rewrites the yt-dlp directory. */
    @Volatile
    private var updating = false

    @Volatile
    private var engineInitialized = false

    /** Set when the previous launch never reached the first frame. */
    private var previousLaunchAt: Long? = null

    /**
     * Written before anything else in the launch can fail, and cleared once
     * the first frame renders. If the process dies in between, the next
     * launch can say so on screen, which is the only way to tell a native
     * death from a Dart error on a phone with no computer attached.
     */
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        try {
            val prefs = getSharedPreferences(LAUNCH_PREFS, MODE_PRIVATE)
            val marker = prefs.getLong(LAUNCH_KEY, 0L)
            previousLaunchAt = if (marker > 0L) marker else null
            prefs.edit().putLong(LAUNCH_KEY, System.currentTimeMillis()).commit()
        } catch (e: Exception) {
            previousLaunchAt = null
        }
        super.onCreate(savedInstanceState)
    }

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

        // App metadata (the About screen). Kept separate from the downloader
        // channel so reading the version never touches the engine.
        appChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mediadownloader.pro/app",
        )
        appChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "version" -> result.success(appVersion())
                "launchState" -> result.success(
                    mapOf("previousCrashAt" to previousLaunchAt),
                )
                "markStarted" -> {
                    previousLaunchAt = null
                    try {
                        getSharedPreferences(LAUNCH_PREFS, MODE_PRIVATE)
                            .edit()
                            .remove(LAUNCH_KEY)
                            .commit()
                    } catch (e: Exception) {
                        // Nothing to clear: carry on.
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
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

                "status" -> runAsync(result) {
                    ensureEngine()
                    engineStatus()
                }

                "update" -> runAsync(result) {
                    ensureEngine()
                    awaitEngineIdle()
                    updating = true
                    try {
                        val status = YoutubeDL.getInstance()
                            .updateYoutubeDL(applicationContext, YoutubeDL.UpdateChannel.STABLE)
                        status?.name ?: "UNKNOWN"
                    } finally {
                        updating = false
                    }
                }

                "info" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.error("BAD_ARGS", "url is required", null)
                    } else {
                        runAsync(result) {
                            ensureEngine()
                            awaitEngineIdle()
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
                            awaitEngineIdle()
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
        appChannel?.setMethodCallHandler(null)
        engineExecutor.shutdown()
        watchdogExecutor.shutdownNow()
        super.onDestroy()
    }

    /** Version name and code the platform installed, for the About screen. */
    private fun appVersion(): Map<String, Any?> {
        return try {
            val pm = applicationContext.packageManager
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(packageName, android.content.pm.PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(packageName, 0)
            }
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            mapOf("version" to info.versionName, "build" to code.toString())
        } catch (e: Exception) {
            mapOf("version" to null, "build" to null)
        }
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
     * `updateYoutubeDL` deletes and rewrites the yt-dlp directory, so a run
     * that starts mid-update would find no script. Wait for an in-flight
     * update instead of racing it (bounded, so a stuck update cannot block
     * downloads forever).
     */
    private fun awaitEngineIdle() {
        val deadline = SystemClock.elapsedRealtime() + UPDATE_WAIT_MS
        while (updating && SystemClock.elapsedRealtime() < deadline) {
            Thread.sleep(200)
        }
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

    /**
     * What the engine actually has on this device: the running yt-dlp
     * version, the release the updater last installed, and whether the pieces
     * yt-dlp needs for YouTube are present (the bundled QuickJS runtime and
     * the Python/FFmpeg native libraries). Surfaced in the app so a failure
     * can be read instead of guessed at.
     */
    private fun engineStatus(): Map<String, Any?> {
        val nativeDir = File(applicationInfo.nativeLibraryDir)
        val quickJs = File(nativeDir, "libqjs.so")
        val python = File(nativeDir, "libpython.so")
        val ffmpeg = File(nativeDir, "libffmpeg.so")
        return mapOf(
            "ytdlpVersion" to engineVersion(),
            "installedRelease" to YoutubeDL.version(applicationContext),
            "quickJsPath" to quickJs.absolutePath,
            "quickJsExists" to quickJs.exists(),
            "quickJsExecutable" to quickJs.canExecute(),
            "pythonExists" to python.exists(),
            "ffmpegExists" to ffmpeg.exists(),
        )
    }

    /** yt-dlp's `--dump-single-json` for one link, handed to Dart as JSON. */
    private fun fetchInfo(url: String): String {
        val request = YoutubeDLRequest(url)
        request.addOption("--dump-single-json")
        request.addOption("--no-playlist")
        request.addOption("--no-warnings")
        request.addOption("--no-update")
        request.addOption("--socket-timeout", "20")
        request.addOption("--retries", "2")
        val response = runGuarded(
            request = request,
            id = "info-${UUID.randomUUID()}",
            stallMs = INFO_STALL_MS,
        )
        return response.out.trim()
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
        // One progress line per line break, so the progress parser always sees
        // a whole line; bounded socket waits so a dead connection fails
        // instead of hanging the task at 0%.
        request.addOption("--newline")
        request.addOption("--socket-timeout", "20")
        request.addOption("--retries", "3")

        val response = runGuarded(
            request = request,
            id = taskId,
            stallMs = DOWNLOAD_STALL_MS,
        ) { progress, etaSeconds, _ ->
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

    /**
     * Runs one yt-dlp command with a stall watchdog. When the process prints
     * nothing for [stallMs] it is stopped and reported as a failure carrying
     * the last lines it produced, instead of hanging the caller forever.
     */
    private fun runGuarded(
        request: YoutubeDLRequest,
        id: String,
        stallMs: Long,
        onProgress: ((Float, Long, String) -> Unit)? = null,
    ): YoutubeDLResponse {
        lastOutputAt[id] = SystemClock.elapsedRealtime()
        lastLines[id] = ArrayDeque()
        val watchdog = watchdogExecutor.scheduleAtFixedRate({
            val last = lastOutputAt[id]
            if (last != null) {
                val idle = SystemClock.elapsedRealtime() - last
                if (idle >= stallMs) {
                    lastOutputAt.remove(id)
                    stalledFor[id] = idle
                    YoutubeDL.getInstance().destroyProcessById(id)
                }
            }
        }, WATCHDOG_TICK_MS, WATCHDOG_TICK_MS, TimeUnit.MILLISECONDS)

        try {
            return YoutubeDL.getInstance().execute(request, id) { progress, eta, line ->
                lastOutputAt[id] = SystemClock.elapsedRealtime()
                if (line.isNotBlank()) {
                    val lines = lastLines[id]
                    if (lines != null) {
                        synchronized(lines) {
                            lines.addLast(line.trim().take(200))
                            while (lines.size > 6) lines.removeFirst()
                        }
                    }
                }
                onProgress?.invoke(progress, eta, line)
            }
        } catch (e: YoutubeDL.CanceledException) {
            val idle = stalledFor[id]
            if (idle != null) {
                val tail = lastLines[id]?.let { lines ->
                    synchronized(lines) { lines.joinToString(" | ") }
                }
                throw IllegalStateException(
                    "The engine stopped responding: yt-dlp printed nothing for " +
                        "${idle / 1000}s, so it was stopped." +
                        if (tail.isNullOrBlank()) {
                            " It produced no output at all."
                        } else {
                            " Last output: $tail"
                        },
                )
            }
            throw e
        } finally {
            watchdog.cancel(false)
            lastOutputAt.remove(id)
            stalledFor.remove(id)
            lastLines.remove(id)
        }
    }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
        engineExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: YoutubeDL.CanceledException) {
                mainHandler.post { result.error("CANCELLED", "cancelled", null) }
            } catch (e: Throwable) {
                // Throwable, not Exception: an uncaught Error on a worker
                // thread terminates the whole process on Android, which is
                // how a failure here would show up as the app closing.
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

    private companion object {
        /** Shared preferences holding the launch marker. */
        const val LAUNCH_PREFS = "launch_state"
        const val LAUNCH_KEY = "launch_started_at"

        /**
         * No output for this long during a download = stuck. Long enough for
         * a slow YouTube challenge solve to finish, short enough that a dead
         * task cannot sit at 0% for minutes.
         */
        const val DOWNLOAD_STALL_MS = 180_000L

        /** Extraction alone should answer well inside this. */
        const val INFO_STALL_MS = 60_000L

        const val WATCHDOG_TICK_MS = 5_000L

        /**
         * Longest a download waits for an in-flight engine update. Short on
         * purpose: an update must never be what stalls a download.
         */
        const val UPDATE_WAIT_MS = 5_000L
    }
}
