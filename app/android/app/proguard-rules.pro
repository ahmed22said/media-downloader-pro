# Release build rules.
#
# The release build has started running R8 on this project even though the
# build type asks for no minification, and R8 renames everything it is not
# told to keep. That silently broke the download engine: youtubedl-android
# and Jackson resolve classes and META-INF/services entries by name, so an
# obfuscated build produces an app that launches but cannot download from any
# site. These rules are the safety net that makes a release build usable
# whatever the shrinker decides to do.
#
# No obfuscation at all: this app ships a Java download engine and a bundled
# Python process, and none of that benefits from renamed classes.
-dontobfuscate

# The on-device engine (yt-dlp wrapper, updater, FFmpeg helper).
-keep class com.yausername.** { *; }

# Jackson is used by the engine's updater and resolves its own classes by
# name; obfuscating it makes ObjectMapper fail at class init.
-keep class com.fasterxml.jackson.** { *; }
-dontwarn com.fasterxml.jackson.**

# Coroutines and the yt-dlp library ship META-INF/services entries that are
# looked up by class name at runtime.
-keep class kotlinx.coroutines.** { *; }
-dontwarn kotlinx.coroutines.**

# Keep annotations and signatures: Jackson and Kotlin metadata need them.
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keep class kotlin.Metadata { *; }
