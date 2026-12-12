extends Node3D
## Scene blockout kawasan MVP Aurelia City (Master Plan V2).
## Membangun kawasan dari JSON, memasang UI, dan menyediakan tombol pindah lokasi untuk uji.

const DEFAULT_RENDER_SCALE := 0.75

## Lokasi teleport: [nama, x peta, z peta, arah hadap (derajat, 0 = utara), id landmark untuk atap atau -1]
const TELEPORTS := [
	["Depan apartemen", 165.5, 152.0, 0.0, -1],
	["Atap apartemen", 181.0, 142.0, 0.0, 1],
	["Simpang Y", 156.0, 128.0, -60.0, -1],
	["Plaza publik", 133.0, 116.0, 90.0, -1],
	["Kafe", 108.5, 121.5, 0.0, -1],
	["Kota tua", 93.0, 170.0, 135.0, -1],
	["Halaman buntu", 78.0, 275.0, 0.0, -1],
	["Tower CBD", 109.0, 64.0, 0.0, -1],
	["Pocket park timur", 221.0, 153.0, 180.0, -1],
]

var _teleport_index: int = 0
var _teleport_button: Button

@onready var builder: BlockoutBuilder = $Builder
@onready var sun: DirectionalLight3D = $Sun
@onready var player: PlayerController = $Player


func _ready() -> void:
	builder.build()

	var touch: TouchControls = $UI/TouchControls
	var hud: HUD = $UI/HUD
	touch.player = player
	hud.player = player
	hud.touch_controls = touch

	var panel: DebugPanel = $UI/DebugPanel
	panel.setup(sun, player)
	panel.set_render_scale(DEFAULT_RENDER_SCALE)
	_teleport_button = panel.add_button("", _teleport_next)
	panel.stats_provider = func() -> Array[String]:
		var p := player.global_position
		return ["Gedung %d | Posisi %d, %d | Elevasi %.1f m" % [builder.building_count, p.x, p.z, p.y]]

	_teleport_to(0)


func _teleport_next() -> void:
	_teleport_to((_teleport_index + 1) % TELEPORTS.size())


func _teleport_to(index: int) -> void:
	_teleport_index = index
	var t: Array = TELEPORTS[index]
	var pos := BlockoutBuilder.ground(t[1], t[2], 0.1)
	var landmark_id: int = t[4]
	if landmark_id != -1 and builder.landmarks.has(landmark_id):
		pos.y = builder.landmarks[landmark_id].top + 0.1
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.rotation.y = deg_to_rad(-t[3])
	var next: Array = TELEPORTS[(index + 1) % TELEPORTS.size()]
	_teleport_button.text = "Ke: %s" % next[0]
