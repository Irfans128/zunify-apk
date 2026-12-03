# Zunify v3.0.0 Native Kotlin + Jetpack Compose + Media3 R8 Rules
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*

# Keep entrypoints & components declared in AndroidManifest.xml
-keep class com.fannz.zunify.ZunifyApp { *; }
-keep class com.fannz.zunify.ui.MainActivity { *; }
-keep class com.fannz.zunify.audio.ZunifyPlaybackService { *; }
-keep class com.fannz.zunify.system.ZunifyFcmService { *; }

# Keep Media3 / ExoPlayer reflection hooks
-keep class androidx.media3.exoplayer.** { *; }
-keep class androidx.media3.session.** { *; }
-keep class androidx.media3.datasource.** { *; }

# Keep Firebase Messaging & MediaRouter receivers
-keep class androidx.mediarouter.** { *; }
-keep class com.google.firebase.messaging.** { *; }

# Strip verbose debug logs in release
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

-dontwarn javax.annotation.**
-dontwarn org.checkerframework.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn okhttp3.internal.platform.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
