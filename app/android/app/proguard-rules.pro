-keep class * extends androidx.room.RoomDatabase {
    void <init>();
}
-keep class androidx.work.** { *; }
-keep class androidx.startup.** { *; }
-keep class com.google.android.gms.ads.** { *; }
-keep class com.android.billingclient.** { *; }
-dontwarn com.google.errorprone.annotations.**
