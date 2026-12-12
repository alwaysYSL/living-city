class_name DebugPanel
extends PanelContainer
## Panel statistik dan pengaturan untuk uji di perangkat. Scene pemakai memanggil setup(),
## lalu bisa menambah tombol sendiri lewat add_button() dan baris statistik lewat stats_provider.
## Sentuhan di panel tidak menggerakkan kamera karena panel masuk grup "touch_block".

const RENDER_SCALES: Array[float] = [1.0, 0.75, 0.5]
const STATS_INTERVAL := 0.5

## Callable tanpa argumen yang mengembalikan Array[String] tambahan untuk statistik.
var stats_provider: Callable

var _sun: DirectionalLight3D
var _player: PlayerController
var _scale_index: int = 0
var _stats_timer: float = 0.0

var _stats_label := Label.new()
var _controls := GridContainer.new()
var _btn_shadow := Button.new()
var _btn_scale := Button.new()
var _btn_bob := Button.new()
var _btn_fps_cap := Button.new()


func _ready() -> void:
	add_to_group("touch_block")
	var box := VBoxContainer.new()
	add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)
	_stats_label.add_theme_font_size_override("font_size", 16)
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_stats_label)
	var toggle := _configure(Button.new(), "Panel", func() -> void: _controls.visible = not _controls.visible)
	toggle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(toggle)

	_controls.columns = 2
	box.add_child(_controls)
	_controls.add_child(_configure(_btn_shadow, "", _toggle_shadow))
	_controls.add_child(_configure(_btn_scale, "", _cycle_scale))
	_controls.add_child(_configure(_btn_bob, "", _toggle_bob))
	_controls.add_child(_configure(_btn_fps_cap, "", _toggle_fps_cap))


func setup(sun: DirectionalLight3D, player: PlayerController) -> void:
	_sun = sun
	_player = player
	_refresh_buttons()


## Menambah tombol ke grid panel. Mengembalikan Button agar teksnya bisa diubah.
func add_button(text: String, callback: Callable) -> Button:
	var button := _configure(Button.new(), text, callback)
	_controls.add_child(button)
	return button


## Mengatur skala render awal (salah satu nilai RENDER_SCALES).
func set_render_scale(value: float) -> void:
	var index := RENDER_SCALES.find(value)
	if index != -1:
		_scale_index = index
		get_viewport().scaling_3d_scale = value
		_refresh_buttons()


func _configure(button: Button, text: String, callback: Callable) -> Button:
	button.text = text
	button.custom_minimum_size = Vector2(150, 52)
	button.add_theme_font_size_override("font_size", 18)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	return button


func _toggle_shadow() -> void:
	_sun.shadow_enabled = not _sun.shadow_enabled
	_refresh_buttons()


func _cycle_scale() -> void:
	set_render_scale(RENDER_SCALES[(_scale_index + 1) % RENDER_SCALES.size()])


func _toggle_bob() -> void:
	_player.head_bob_enabled = not _player.head_bob_enabled
	_refresh_buttons()


func _toggle_fps_cap() -> void:
	Engine.max_fps = 0 if Engine.max_fps == 30 else 30
	_refresh_buttons()


func _refresh_buttons() -> void:
	if not _sun:
		return
	_btn_shadow.text = "Bayangan: %s" % ("On" if _sun.shadow_enabled else "Off")
	_btn_scale.text = "Skala: %d%%" % roundi(RENDER_SCALES[_scale_index] * 100.0)
	_btn_bob.text = "Head bob: %s" % ("On" if _player.head_bob_enabled else "Off")
	_btn_fps_cap.text = "Batas FPS: %s" % ("30" if Engine.max_fps == 30 else "Off")


func _process(delta: float) -> void:
	_stats_timer -= delta
	if _stats_timer > 0.0 or not _sun:
		return
	_stats_timer = STATS_INTERVAL

	var fps := Engine.get_frames_per_second()
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	var render_size := Vector2(get_viewport().size) * get_viewport().scaling_3d_scale
	var lines: Array[String] = [
		"FPS %d  (%.1f ms)" % [fps, 1000.0 / maxf(fps, 1.0)],
		"Draw calls %d | Objek %d" % [draws, objects],
		"Primitif %.1fk" % [prims / 1000.0],
		"Render %dx%d" % [render_size.x, render_size.y],
		"VRAM %.0f MB | RAM %.0f MB" % [vram / 1048576.0, OS.get_static_memory_usage() / 1048576.0],
	]
	if stats_provider.is_valid():
		lines.append_array(stats_provider.call())
	_stats_label.text = "\n".join(lines)
