# WorkManager makes these by their names. Its own rules keep the classes but not the constructors,
# and without them the release build closes as soon as it opens.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }
