# Flutter
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Firebase
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }

# Play Core (missing class workaround)
-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }

# アプリ独自クラス
-keep class com.externallock.external_lock.** { *; }
