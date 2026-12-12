# Living City

First-person life simulator untuk Android. Godot 4.8, GDScript, renderer Compatibility (OpenGL ES 3.0), landscape, target 30 FPS di Realme Narzo 20.

## Status

Main scene: `scenes/world/aurelia_blockout.tscn`. Ini blockout kawasan MVP Aurelia City (Master Plan V2, ±300 × 300 m).

- **Data peta**: `data/maps/aurelia_mvp_v2.json` berisi distrik, jalan, gang, zebra cross, gedung, landmark, ruang terbuka, dan pohon. Koordinatnya dalam meter: x = timur, y = selatan (di Godot y peta menjadi z).
- **Builder** (`scripts/world/blockout_builder.gd`): membuat terrain dengan elevasi (`scripts/world/terrain_height.gd`), jalan dan gang, gedung dengan pola jendela per lantai (1 MultiMesh + 1 StaticBody per chunk 50 m), landmark berlabel, halte, parapet atap, pohon, dan dinding batas kawasan.
- **Panel debug**: tombol "Ke: …" untuk pindah ke titik penting, termasuk atap apartemen.

Scene benchmark Milestone 1 masih ada di `scenes/benchmark/city_benchmark.tscn`.

- **Benchmark kota**: gedung kotak prosedural, 1 MultiMesh + 1 StaticBody per blok (culling per blok). Panel kanan atas: statistik (FPS, draw calls, primitif, VRAM/RAM) serta tombol jumlah blok, bayangan, skala render (100/75/50%), head bob, dan batas 30 FPS.
- **First-person controller** (`scenes/player/player.tscn`): jalan 1.8 m/s, lari 5 m/s, lompat, head bob ringan, FOV 60° vertikal (sekitar 104° horizontal di layar 20:9).
- **Kontrol sentuh** (`scripts/ui/touch_controls.gd`): joystick dinamis di 40% kiri layar, geser kanan untuk melihat, tombol Interaksi / Lari (toggle) / Lompat. Keyboard WASD, Shift, Space, E untuk uji desktop.
- **Interaksi**: raycast 2.5 m dari kamera ke `Interactable` (physics layer 2). Contoh: lampu jalan di dekat titik awal.

Physics layer: 1 `world`, 2 `interactable`, 3 `player`.

Catatan: belum ada step-up untuk trotoar/tangga. Collision trotoar sengaja tidak dibuat.

## Build APK debug (headless)

Kebutuhan: Godot 4.8 + export templates 4.8, OpenJDK 17, Android SDK (`platform-tools`, `build-tools;36.1.0`, `platforms;android-36`), dan debug keystore yang diatur di Editor Settings (`export/android/*`).

```bash
godot --headless --path . --import
godot --headless --path . --export-debug "Android" build/living-city-debug.apk
```

Output: APK arm64-v8a, target SDK 36, orientasi landscape. Folder `build/` tidak di-commit.
