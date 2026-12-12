class_name TerrainHeight
extends RefCounted
## Fungsi elevasi kawasan MVP (meter). x = timur, z = selatan, sesuai Master Plan V2:
## jalan utama turun dari +8 m (barat) ke 0 m (timur), kota tua naik ke +12 m di barat daya,
## permukiman selatan naik ringan ke sekitar +4 m.


static func height_at(x: float, z: float) -> float:
	var base := 8.0 * (1.0 - smoothstep(0.0, 300.0, x))
	var old_town := 4.0 * smoothstep(160.0, 280.0, z) * (1.0 - smoothstep(60.0, 150.0, x))
	var south := 3.5 * smoothstep(220.0, 300.0, z) * smoothstep(150.0, 220.0, x)
	return base + old_town + south


static func normal_at(x: float, z: float) -> Vector3:
	const E := 0.5
	var dx := (height_at(x + E, z) - height_at(x - E, z)) / (2.0 * E)
	var dz := (height_at(x, z + E) - height_at(x, z - E)) / (2.0 * E)
	return Vector3(-dx, 1.0, -dz).normalized()
