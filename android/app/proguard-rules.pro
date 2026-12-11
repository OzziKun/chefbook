# ChefBook v1.2.0 ProGuard / R8 Keep Rules

# Flutter Engine & Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# ChefBook Native Channels & Activity
-keep class com.chefbook.** { *; }

# Google Sign-In & Google Play Services / Drive API
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**
-keep class com.google.api.** { *; }
-dontwarn com.google.api.**
-keep class com.google.auth.** { *; }
-dontwarn com.google.auth.**

# File Picker & Share Plus & Image Picker
-keep class com.mr.flutter.plugin.filepicker.** { *; }
-dontwarn com.mr.flutter.plugin.filepicker.**
-keep class dev.fluttercommunity.plus.share.** { *; }
-dontwarn dev.fluttercommunity.plus.share.**

# WakeLock Plus
-keep class dev.fluttercommunity.plus.wakelock.** { *; }
-dontwarn dev.fluttercommunity.plus.wakelock.**

# Preserve generic signatures & annotations for reflection
-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*
