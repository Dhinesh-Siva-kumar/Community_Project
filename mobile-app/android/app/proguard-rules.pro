# R8 rules for release builds. Flutter and its plugins ship their own consumer
# rules; add keeps here only for classes reached via reflection.

# Google Play Core is referenced by the Flutter engine (deferred components) but not bundled.
-dontwarn com.google.android.play.core.**
