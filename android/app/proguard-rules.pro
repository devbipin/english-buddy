# ML Kit on-device translation (used by MainActivity's englishbuddy/translate channel)
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_translate.** { *; }
-keep class com.google.android.gms.internal.mlkit_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_language_id_common.** { *; }
-dontwarn com.google.mlkit.**
