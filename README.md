# Living City

First-person life simulator untuk Android. Godot 4.8, GDScript, renderer Compatibility (OpenGL ES 3.0), landscape, target 30 FPS di Realme Narzo 20.

## Status

Tahap setup. `scenes/smoke_test.tscn` hanya scene uji pipeline export (dua gedung kotak, overlay FPS dan draw calls).

## Build APK debug (headless)

Kebutuhan: Godot 4.8 + export templates 4.8, OpenJDK 17, Android SDK (`platform-tools`, `build-tools;36.1.0`, `platforms;android-36`), dan debug keystore yang diatur di Editor Settings (`export/android/*`).

```bash
godot --headless --path . --import
godot --headless --path . --export-debug "Android" build/living-city-debug.apk
```

Output: APK arm64-v8a, target SDK 36, orientasi landscape. Folder `build/` tidak di-commit.
