extends PanelContainer
## Panel statistik dan pengaturan benchmark. Sentuhan di panel tidak menggerakkan kamera
## karena panel masuk grup "touch_block".

const RENDER_SCALES: Array[float] = [1.0, 0.75, 0.5]
const STATS_INTERVAL := 0.5

var _benchmark: Node
var _player: PlayerController
var _scale_index: int = 0
var _stats_timer: float = 0.0

var _stats_label := Label.new()
var _controls := GridContainer.new()
var _btn_shadow := Button.new()
var _btn_scale := Button.new()
var _btn_bob := Button.new()
var _btn_fps_cap := Button.new()


func setup(benchmark: Node, player: PlayerController) -> void:
	_benchmark = benchmark
	_player = player
	_refresh_buttons()


func _ready() -> void:
	add_to_group("touch_block")
	var box := VBoxContainer.new()
	add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)
	_stats_label.add_theme_font_size_override("font_size", 16)
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_stats_label)
	var toggle := _make_button("Panel", func() -> void: _controls.visible = not _controls.visible)
	toggle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(toggle)

	_controls.columns = 2
	box.add_child(_controls)
	_controls.add_child(_make_button("Blok −", func() -> void: _change_grid(-1)))
	_controls.add_child(_make_button("Blok +", func() -> void: _change_grid(1)))
	_setup_button(_btn_shadow, _toggle_shadow)
	_setup_button(_btn_scale, _cycle_scale)
	_setup_button(_btn_bob, _toggle_bob)
	_setup_button(_btn_fps_cap, _toggle_fps_cap)


func _make_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	_setup_button(button, callback, false)
	return button


func _setup_button(button: Button, callback: Callable, add := true) -> void:
	button.custom_minimum_size = Vector2(150, 52)
	button.add_theme_font_size_override("font_size", 18)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	if add:
		_controls.add_child(button)


func _change_grid(step: int) -> void:
	_benchmark.set_grid_radius(_benchmark.grid_radius + step)


func _toggle_shadow() -> void:
	_benchmark.sun.shadow_enabled = not _benchmark.sun.shadow_enabled
	_refresh_buttons()


func _cycle_scale() -> void:
	_scale_index = (_scale_index + 1) % RENDER_SCALES.size()
	get_viewport().scaling_3d_scale = RENDER_SCALES[_scale_index]
	_refresh_buttons()


func _toggle_bob() -> void:
	_player.head_bob_enabled = not _player.head_bob_enabled
	_refresh_buttons()


func _toggle_fps_cap() -> void:
	Engine.max_fps = 0 if Engine.max_fps == 30 else 30
	_refresh_buttons()


func _refresh_buttons() -> void:
	if not _benchmark:
		return
	_btn_shadow.text = "Bayangan: %s" % ("On" if _benchmark.sun.shadow_enabled else "Off")
	_btn_scale.text = "Skala: %d%%" % roundi(RENDER_SCALES[_scale_index] * 100.0)
	_btn_bob.text = "Head bob: %s" % ("On" if _player.head_bob_enabled else "Off")
	_btn_fps_cap.text = "Batas FPS: %s" % ("30" if Engine.max_fps == 30 else "Off")


func _process(delta: float) -> void:
	_stats_timer -= delta
	if _stats_timer > 0.0 or not _benchmark:
		return
	_stats_timer = STATS_INTERVAL

	var fps := Engine.get_frames_per_second()
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	var render_size := Vector2(get_viewport().size) * get_viewport().scaling_3d_scale
	_stats_label.text = "\n".join([
		"FPS %d  (%.1f ms)" % [fps, 1000.0 / maxf(fps, 1.0)],
		"Draw calls %d | Objek %d" % [draws, objects],
		"Primitif %.1fk" % [prims / 1000.0],
		"Gedung %d | Blok %d" % [_benchmark.building_count, _benchmark.block_count],
		"Render %dx%d" % [render_size.x, render_size.y],
		"VRAM %.0f MB | RAM %.0f MB" % [vram / 1048576.0, OS.get_static_memory_usage() / 1048576.0],
	])
