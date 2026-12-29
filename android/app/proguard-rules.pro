# NoteHaven release R8 / ProGuard keep rules

# App Kotlin entrypoints and capture protection bridge
-keep class com.xenaquas.notehaven.** { *; }

# Flutter engine & plugins reflection safety
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# flutter_local_notifications (scheduled alarms & Gson serialization)
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# Secure storage & AndroidX Biometric / Crypto
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }
-keep class androidx.biometric.** { *; }
-dontwarn com.google.crypto.tink.**

# open_file / file_picker / audioplayers
-keep class com.crazecoder.openfile.** { *; }
-keep class xyz.luan.audioplayers.** { *; }

# Optional Play Core deferred-components classes referenced by Flutter embedding
-dontwarn com.google.android.play.core.**

# Suppress harmless optional desktop/annotation warnings
-dontwarn java.awt.**
-dontwarn javax.annotation.**
-dontwarn org.slf4j.**
-dontwarn com.google.errorprone.annotations.**
