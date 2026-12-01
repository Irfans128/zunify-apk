# ZunifyG Native ProGuard / R8 Rules (Aggressive Shrinking)
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*

# Keep our Service & Activity entrypoints
-keep class com.fannz.zunifyg.ZunifyGApp { *; }
-keep class com.fannz.zunifyg.ui.MainActivity { *; }
-keep class com.fannz.zunifyg.player.PlaybackService { *; }

# Keep Media3 / ExoPlayer reflection hooks
-keep class androidx.media3.exoplayer.** { *; }
-keep class androidx.media3.session.** { *; }
-keep class androidx.media3.datasource.** { *; }

# Strip debug logs in release
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

-dontwarn javax.annotation.**
-dontwarn org.checkerframework.**
-dontwarn com.google.errorprone.annotations.**
