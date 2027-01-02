plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.mediadownloader.pro"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    packaging {
        // youtubedl-android loads its bundled Python/FFmpeg from extracted
        // .so files at runtime, so the libraries must not stay compressed
        // inside the APK.
        jniLibs {
            useLegacyPackaging = true
        }
    }


    defaultConfig {
        applicationId = "com.mediadownloader.pro"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    lint {
        // Android Lint itself crashes (NoSuchMethodError inside its JavaDoc
        // parser) while analysing in_app_purchase_android for a release
        // build, which fails the build before packaging. That is a tooling
        // bug, not a finding, so the release lint gate is off; `flutter
        // analyze` and the Dart tests still run in CI.
        checkReleaseBuilds = false
        abortOnError = false
    }

    buildTypes {
        release {
            // TODO(release): create a real signing keystore and a key.properties
            // file, then wire signingConfigs.release here. Debug signing is
            // only so local release builds run; Play will reject it for upload
            // unless Play App Signing re-signs an AAB signed with your upload key.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
            // Explicit, because the release build has been shrunk anyway and
            // that broke the download engine (see proguard-rules.pro).
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

    // On-device download engine: yt-dlp + FFmpeg with a bundled Python
    // runtime (Maven Central, maintained by the Seal project). Nothing is
    // downloaded from a server of ours; yt-dlp updates itself in place.
    implementation("io.github.junkfood02.youtubedl-android:library:0.18.1")
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:0.18.1")
}
