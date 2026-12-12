class_name BlockoutBuilder
extends Node3D
## Membangun blockout kawasan dari data peta JSON (Master Plan V2).
## Koordinat peta: x = timur, y = selatan (meter). Di Godot: x -> x, y -> z.
## Gedung dikelompokkan per chunk CHUNK_SIZE: 1 MultiMesh + 1 StaticBody per chunk.

const CHUNK_SIZE := 50.0
const FLOOR_HEIGHT := 3.2
const TERRAIN_STEP := 2.0
const DEFAULT_GROUND := Color(0.48, 0.46, 0.42)

# Offset vertikal lapisan permukaan agar tidak z-fighting.
const Y_SIDEWALK := 0.04
const Y_OPEN := 0.05
const Y_ALLEY := 0.06
const Y_ASPHALT := 0.08
const Y_MARKING := 0.10

@export_file("*.json") var map_path: String = "res://data/maps/aurelia_mvp_v2.json"

var building_count: int = 0
## id landmark -> {name, center: Vector3 (di tanah), top: float}
var landmarks: Dictionary = {}

var _map: Dictionary
var _district_polygons: Dictionary = {}
var _district_colors: Dictionary = {}
var _surface_material := StandardMaterial3D.new()
var _building_material := ShaderMaterial.new()


func build() -> void:
	var file := FileAccess.open(map_path, FileAccess.READ)
	if file == null:
		push_error("BlockoutBuilder: tidak bisa membuka %s" % map_path)
		return
	_map = JSON.parse_string(file.get_as_text())

	_surface_material.vertex_color_use_as_albedo = true
	_surface_material.vertex_color_is_srgb = true
	_surface_material.roughness = 1.0
	_surface_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_surface_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_building_material.shader = preload("res://shaders/blockout_building.gdshader")

	for key: String in _map.districts:
		var district: Dictionary = _map.districts[key]
		var poly := PackedVector2Array()
		for p: Array in district.polygon:
			poly.append(Vector2(p[0], p[1]))
		_district_polygons[key] = poly
		_district_colors[key] = Color.html(district.color)

	_build_terrain()
	_build_surfaces()
	_build_buildings()
	_build_landmarks()
	_build_trees()
	_build_boundary()


static func ground(x: float, z: float, offset: float = 0.0) -> Vector3:
	return Vector3(x, TerrainHeight.height_at(x, z) + offset, z)


# ---------------------------------------------------------------- Terrain

func _district_at(p: Vector2) -> String:
	for key: String in _district_polygons:
		if Geometry2D.is_point_in_polygon(p, _district_polygons[key]):
			return key
	return ""


func _ground_color(p: Vector2) -> Color:
	var key := _district_at(p)
	if key == "":
		return DEFAULT_GROUND
	return (_district_colors[key] as Color).lerp(Color(0.48, 0.46, 0.43), 0.6).darkened(0.1)


func _build_terrain() -> void:
	var width := int(_map.size[0])
	var depth := int(_map.size[1])
	var nx := int(width / TERRAIN_STEP)
	var nz := int(depth / TERRAIN_STEP)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz + 1:
		for ix in nx + 1:
			var x := ix * TERRAIN_STEP
			var z := iz * TERRAIN_STEP
			st.set_color(_ground_color(Vector2(x, z)))
			st.set_normal(TerrainHeight.normal_at(x, z))
			st.add_vertex(ground(x, z))
	for iz in nz:
		for ix in nx:
			var i := iz * (nx + 1) + ix
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + nx + 1)
			st.add_index(i + 1)
			st.add_index(i + nx + 2)
			st.add_index(i + nx + 1)
	var mesh := MeshInstance3D.new()
	mesh.name = "TerrainMesh"
	mesh.mesh = st.commit()
	mesh.material_override = _surface_material
	add_child(mesh)

	# Collision: heightmap resolusi 1 m.
	var shape := HeightMapShape3D.new()
	shape.map_width = width + 1
	shape.map_depth = depth + 1
	var data := PackedFloat32Array()
	data.resize(shape.map_width * shape.map_depth)
	for z in shape.map_depth:
		for x in shape.map_width:
			data[z * shape.map_width + x] = TerrainHeight.height_at(x, z)
	shape.map_data = data
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(width / 2.0, 0.0, depth / 2.0)
	body.add_child(collision)
	add_child(body)


# ---------------------------------------------------------------- Jalan, gang, ruang terbuka

static func _v2(p: Array) -> Vector2:
	return Vector2(p[0], p[1])


## Pita permukaan mengikuti polyline. Dibagi melintang agar mengikuti lengkung terrain.
func _ribbon(st: SurfaceTool, points: Array, half_width: float, y_offset: float, color: Color,
		segment_filter: Callable = Callable()) -> void:
	var n := points.size()
	if n < 2:
		return
	var across := maxi(1, ceili(half_width * 2.0 / 4.0))
	var rows: Array = []
	for i in n:
		var p := _v2(points[i])
		var dir: Vector2
		if i == 0:
			dir = _v2(points[1]) - p
		elif i == n - 1:
			dir = p - _v2(points[i - 1])
		else:
			dir = _v2(points[i + 1]) - _v2(points[i - 1])
		var normal := Vector2(-dir.y, dir.x).normalized()
		var row: Array[Vector3] = []
		for k in across + 1:
			var q := p + normal * lerpf(half_width, -half_width, float(k) / across)
			row.append(ground(q.x, q.y, y_offset))
		rows.append(row)
	st.set_color(color)
	st.set_normal(Vector3.UP)
	for i in n - 1:
		if segment_filter.is_valid() and not segment_filter.call(i):
			continue
		var a: Array[Vector3] = rows[i]
		var b: Array[Vector3] = rows[i + 1]
		for k in across:
			_quad(st, a[k], a[k + 1], b[k], b[k + 1])


static func _quad(st: SurfaceTool, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3) -> void:
	st.add_vertex(a0)
	st.add_vertex(a1)
	st.add_vertex(b0)
	st.add_vertex(a1)
	st.add_vertex(b1)
	st.add_vertex(b0)


## Persegi panjang datar mengikuti terrain, dibagi grid ~2 m.
func _patch(st: SurfaceTool, x: float, z: float, w: float, d: float, y_offset: float, color: Color) -> void:
	var cx := maxi(1, ceili(w / TERRAIN_STEP))
	var cz := maxi(1, ceili(d / TERRAIN_STEP))
	st.set_color(color)
	st.set_normal(Vector3.UP)
	for iz in cz:
		for ix in cx:
			var x0 := x + w * ix / cx
			var x1 := x + w * (ix + 1) / cx
			var z0 := z + d * iz / cz
			var z1 := z + d * (iz + 1) / cz
			_quad(st, ground(x0, z0, y_offset), ground(x1, z0, y_offset), ground(x0, z1, y_offset), ground(x1, z1, y_offset))


func _build_surfaces() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for road: Dictionary in _map.roads:
		_ribbon(st, road.points, road.width / 2.0 + road.sidewalk, Y_SIDEWALK, Color(0.50, 0.49, 0.46))
	for space: Dictionary in _map.open_spaces:
		_patch(st, space.x, space.y, space.w, space.d, Y_OPEN, Color.html(space.color).darkened(0.35))
	for alley: Dictionary in _map.alleys:
		var color := Color(0.36, 0.34, 0.31)
		match alley.kind:
			"pedestrian":
				color = Color(0.44, 0.42, 0.39)
			"pedestrian_path":
				color = Color(0.50, 0.49, 0.46)
		_ribbon(st, alley.points, alley.width / 2.0, Y_ALLEY, color)
	for road: Dictionary in _map.roads:
		_ribbon(st, road.points, road.width / 2.0, Y_ASPHALT, Color.html(road.color))
	for road: Dictionary in _map.roads:
		if road.center_line:
			_ribbon(st, road.points, 0.08, Y_MARKING, Color(0.91, 0.82, 0.48), func(i: int) -> bool: return i % 3 == 0)

	# Zebra cross
	st.set_color(Color(0.95, 0.94, 0.91))
	for c: Dictionary in _map.crossings:
		var rot := deg_to_rad(c.rotation_deg)
		var origin := Vector2(c.x, c.y)
		var stripes := int(c.stripes)
		for i in stripes:
			var y0 := -stripes * 1.3 + i * 2.6
			var local := [Vector2(-c.length / 2.0, y0), Vector2(c.length / 2.0, y0),
				Vector2(-c.length / 2.0, y0 + 1.3), Vector2(c.length / 2.0, y0 + 1.3)]
			var world: Array[Vector3] = []
			for l: Vector2 in local:
				var p := origin + l.rotated(rot)
				world.append(ground(p.x, p.y, Y_MARKING + 0.005))
			_quad(st, world[0], world[1], world[2], world[3])

	var mesh := MeshInstance3D.new()
	mesh.name = "Surfaces"
	mesh.mesh = st.commit()
	mesh.material_override = _surface_material
	add_child(mesh)


# ---------------------------------------------------------------- Gedung

static func _height_color(base: Color, floors: float) -> Color:
	var light := Color8(233, 227, 214)
	var dark := Color8(43, 47, 56)
	var tint := light.lerp(base, 0.55)
	return tint.lerp(dark, minf(1.0, floors / 30.0))


## Mengembalikan [transform visual (skala termasuk), transform collision, ukuran box].
static func _box_for(cx: float, cz: float, w: float, d: float, angle: float, floors: float) -> Array:
	var rot := Basis(Vector3.UP, -angle)
	var min_h := INF
	var max_h := -INF
	for corner: Vector2 in [Vector2(-w, -d), Vector2(w, -d), Vector2(w, d), Vector2(-w, d)]:
		var c := Vector2(cx, cz) + (corner / 2.0).rotated(angle)
		var h := TerrainHeight.height_at(c.x, c.y)
		min_h = minf(min_h, h)
		max_h = maxf(max_h, h)
	var base := min_h - 0.3
	var height := (max_h - base) + maxf(floors, 0.0) * FLOOR_HEIGHT
	var origin := Vector3(cx, base + height / 2.0, cz)
	var size := Vector3(w, height, d)
	return [Transform3D(rot * Basis.from_scale(size), origin), Transform3D(rot, origin), size]


func _build_buildings() -> void:
	var chunks: Dictionary = {}  # Vector2i -> Array[Dictionary]
	for b: Dictionary in _map.buildings:
		var key := Vector2i(floori(b.x / CHUNK_SIZE), floori(b.y / CHUNK_SIZE))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(b)

	for key: Vector2i in chunks:
		var list: Array = chunks[key]
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		var body := StaticBody3D.new()
		body.name = "Chunk_%d_%d" % [key.x, key.y]
		for b: Dictionary in list:
			var box := _box_for(b.x, b.y, b.w, b.d, b.angle, b.floors)
			transforms.append(box[0])
			colors.append(_height_color(_district_colors.get(b.district, DEFAULT_GROUND), b.floors))
			_add_box_collision(body, box[1], box[2])
		add_child(body)
		_add_multimesh(body.name + "_Mesh", transforms, colors)
		building_count += list.size()


func _add_box_collision(body: StaticBody3D, xform: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = xform
	body.add_child(collision)


func _add_multimesh(node_name: String, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = mm
	instance.material_override = _building_material
	add_child(instance)


# ---------------------------------------------------------------- Landmark

func _build_landmarks() -> void:
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var body := StaticBody3D.new()
	body.name = "Landmarks"
	add_child(body)
	for l: Dictionary in _map.landmarks:
		var cx: float = l.x + l.w / 2.0
		var cz: float = l.y + l.d / 2.0
		var top: float
		if int(l.floors) == 0:
			top = _build_shelter(body, l)
		else:
			var box := _box_for(cx, cz, l.w, l.d, 0.0, l.floors)
			transforms.append(box[0])
			colors.append(Color.html(l.color))
			_add_box_collision(body, box[1], box[2])
			top = (box[1] as Transform3D).origin.y + (box[2] as Vector3).y / 2.0
			if int(l.floors) >= 10:
				_build_parapet(body, cx, cz, l.w, l.d, top, Color.html(l.color))
		landmarks[int(l.id)] = {"name": l.name, "center": ground(cx, cz), "top": top}
		_add_label(l.name, ground(cx, cz), top)
	_add_multimesh("LandmarkMeshes", transforms, colors)

	for space: Dictionary in _map.open_spaces:
		if int(space.id) > 0:
			var c := ground(space.x + space.w / 2.0, space.y + space.d / 2.0)
			_add_label(space.name, c, c.y)


## Halte: atap, dinding belakang (sisi selatan), dan bangku. Mengembalikan tinggi atap.
func _build_shelter(body: StaticBody3D, l: Dictionary) -> float:
	var cx: float = l.x + l.w / 2.0
	var g := ground(cx, l.y + l.d / 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.html(l.color)
	var parts := [
		[Vector3(l.w, 0.15, l.d), Vector3(cx, g.y + 2.7, g.z)],                  # atap
		[Vector3(l.w, 2.6, 0.12), Vector3(cx, g.y + 1.3, l.y + l.d - 0.1)],      # dinding belakang
		[Vector3(l.w - 2.0, 0.45, 0.5), Vector3(cx, g.y + 0.22, l.y + l.d - 0.6)],  # bangku
	]
	for part: Array in parts:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mesh.mesh = box
		mesh.material_override = mat
		mesh.position = part[1]
		body.add_child(mesh)
	_add_box_collision(body, Transform3D(Basis(), parts[1][1]), parts[1][0])
	_add_box_collision(body, Transform3D(Basis(), parts[2][1]), parts[2][0])
	return g.y + 2.8


## Dinding pembatas atap setinggi 1.1 m agar pemain tidak jatuh.
func _build_parapet(body: StaticBody3D, cx: float, cz: float, w: float, d: float, top: float, color: Color) -> void:
	const H := 1.1
	const T := 0.25
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.darkened(0.2)
	for part: Array in [
		[Vector3(w, H, T), Vector3(cx, top + H / 2.0, cz - d / 2.0 + T / 2.0)],
		[Vector3(w, H, T), Vector3(cx, top + H / 2.0, cz + d / 2.0 - T / 2.0)],
		[Vector3(T, H, d), Vector3(cx - w / 2.0 + T / 2.0, top + H / 2.0, cz)],
		[Vector3(T, H, d), Vector3(cx + w / 2.0 - T / 2.0, top + H / 2.0, cz)],
	]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mesh.mesh = box
		mesh.material_override = mat
		mesh.position = part[1]
		body.add_child(mesh)
		_add_box_collision(body, Transform3D(Basis(), part[1]), part[0])


func _add_label(text: String, ground_point: Vector3, top: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 48
	label.outline_size = 12
	label.pixel_size = 0.02
	label.modulate = Color(1, 1, 1, 0.9)
	label.visibility_range_end = 140.0
	label.position = Vector3(ground_point.x, minf(top, ground_point.y + 12.0) + 2.0, ground_point.z)
	add_child(label)


# ---------------------------------------------------------------- Pohon & batas

func _build_trees() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.16
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := SphereMesh.new()
	crown.radial_segments = 8
	crown.rings = 4
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.27, 0.2)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color(0.33, 0.52, 0.27)

	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	for t: Array in _map.trees:
		var g := ground(t[0], t[1])
		var r: float = t[2] * 1.2
		trunks.append(Transform3D(Basis(), g + Vector3(0, 1.5, 0)))
		crowns.append(Transform3D(Basis.from_scale(Vector3(r, r * 0.85, r)), g + Vector3(0, 3.0 + r * 0.6, 0)))
	for pair: Array in [["TreeTrunks", trunk, trunk_mat, trunks], ["TreeCrowns", crown, crown_mat, crowns]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pair[1]
		var xforms: Array[Transform3D] = pair[3]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = pair[0]
		instance.multimesh = mm
		instance.material_override = pair[2]
		add_child(instance)


func _build_boundary() -> void:
	var w: float = _map.size[0]
	var d: float = _map.size[1]
	var body := StaticBody3D.new()
	body.name = "Boundary"
	for wall: Array in [
		[Vector3(w, 100, 1), Vector3(w / 2.0, 50, -0.5)],
		[Vector3(w, 100, 1), Vector3(w / 2.0, 50, d + 0.5)],
		[Vector3(1, 100, d), Vector3(-0.5, 50, d / 2.0)],
		[Vector3(1, 100, d), Vector3(w + 0.5, 50, d / 2.0)],
	]:
		_add_box_collision(body, Transform3D(Basis(), wall[1]), wall[0])
	add_child(body)
