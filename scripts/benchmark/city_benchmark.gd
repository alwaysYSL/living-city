extends Node3D
## Scene benchmark: kota prosedural dari gedung kotak untuk mengukur batas perangkat.
## Setiap blok kota = satu MultiMeshInstance3D (1 draw call) dan satu StaticBody3D,
## sehingga frustum culling tetap bekerja per blok.

const BLOCK_SIZE := 44.0
const ROAD_WIDTH := 12.0
const PITCH := BLOCK_SIZE + ROAD_WIDTH
const SIDEWALK_WIDTH := 3.0
const MIN_GRID_RADIUS := 1
const MAX_GRID_RADIUS := 8

## Jumlah blok ke setiap arah dari titik awal. Total blok = (2 * radius)^2.
@export_range(MIN_GRID_RADIUS, MAX_GRID_RADIUS) var grid_radius: int = 3
@export var city_seed: int = 20261212

var building_count: int = 0
var block_count: int = 0

var _box_mesh := BoxMesh.new()
var _building_material := StandardMaterial3D.new()

@onready var sun: DirectionalLight3D = $Sun
@onready var city_root: Node3D = $City
@onready var player: PlayerController = $Player


func _ready() -> void:
	_building_material.vertex_color_use_as_albedo = true
	_building_material.roughness = 0.9

	var touch: TouchControls = $UI/TouchControls
	var hud: HUD = $UI/HUD
	touch.player = player
	hud.player = player
	hud.touch_controls = touch
	var panel: DebugPanel = $UI/DebugPanel
	panel.setup(sun, player)
	panel.add_button("Blok −", func() -> void: set_grid_radius(grid_radius - 1))
	panel.add_button("Blok +", func() -> void: set_grid_radius(grid_radius + 1))
	panel.stats_provider = func() -> Array[String]:
		return ["Gedung %d | Blok %d" % [building_count, block_count]]

	player.rotation.y = deg_to_rad(-135.0)
	generate()


func set_grid_radius(value: int) -> void:
	grid_radius = clampi(value, MIN_GRID_RADIUS, MAX_GRID_RADIUS)
	generate()


func generate() -> void:
	for child in city_root.get_children():
		child.queue_free()
	building_count = 0
	block_count = 0

	var rng := RandomNumberGenerator.new()
	rng.seed = city_seed
	var sidewalks: Array[Transform3D] = []
	for bx in range(-grid_radius, grid_radius):
		for bz in range(-grid_radius, grid_radius):
			var center := Vector3((bx + 0.5) * PITCH, 0.0, (bz + 0.5) * PITCH)
			_build_block(center, rng)
			sidewalks.append(Transform3D(
				Basis.from_scale(Vector3(BLOCK_SIZE, 0.15, BLOCK_SIZE)), center + Vector3(0, 0.075, 0)))
	_add_multimesh("Sidewalks", sidewalks, [], Color(0.55, 0.55, 0.53))


func _build_block(center: Vector3, rng: RandomNumberGenerator) -> void:
	var inner := BLOCK_SIZE - SIDEWALK_WIDTH * 2.0
	var lots_x := rng.randi_range(2, 4)
	var lots_z := rng.randi_range(2, 4)
	var lot_w := inner / lots_x
	var lot_d := inner / lots_z
	var corner := center - Vector3(inner / 2.0, 0.0, inner / 2.0)

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var body := StaticBody3D.new()
	body.name = "Block_%d_%d" % [int(center.x), int(center.z)]

	for ix in lots_x:
		for iz in lots_z:
			var w := lot_w - rng.randf_range(0.5, 3.0)
			var d := lot_d - rng.randf_range(0.5, 3.0)
			var h := rng.randf_range(50.0, 110.0) if rng.randf() < 0.15 else rng.randf_range(10.0, 40.0)
			var pos := corner + Vector3((ix + 0.5) * lot_w, h / 2.0, (iz + 0.5) * lot_d)
			transforms.append(Transform3D(Basis.from_scale(Vector3(w, h, d)), pos))
			colors.append(Color.from_hsv(rng.randf_range(0.05, 0.6), rng.randf_range(0.05, 0.25),
				rng.randf_range(0.45, 0.85)))

			var shape := BoxShape3D.new()
			shape.size = Vector3(w, h, d)
			var collision := CollisionShape3D.new()
			collision.shape = shape
			collision.position = pos
			body.add_child(collision)

	city_root.add_child(body)
	_add_multimesh(body.name + "_Mesh", transforms, colors, Color.WHITE)
	building_count += transforms.size()
	block_count += 1


func _add_multimesh(node_name: String, transforms: Array[Transform3D], colors: Array[Color],
		default_color: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i] if i < colors.size() else default_color)
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = mm
	instance.material_override = _building_material
	city_root.add_child(instance)
