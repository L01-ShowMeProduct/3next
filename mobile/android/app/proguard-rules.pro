# Room 2.6.1 constructs generated databases reflectively. AGP 9/R8 full mode
# requires explicitly keeping their no-argument constructors.
-keep class * extends androidx.room.RoomDatabase {
    void <init>();
}
