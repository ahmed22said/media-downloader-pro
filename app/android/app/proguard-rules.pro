# Flutter embedding + plugins accessed via reflection / JNI
-keep class io.flutter.** { *; }
-keep class com.mediadownloader.pro.** { *; }
-dontwarn io.flutter.**
# WorkManager / notifications entry points
-keep class androidx.work.** { *; }
-keep class com.dexterous.** { *; }
-dontwarn androidx.work.**
