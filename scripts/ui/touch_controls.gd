class_name TouchControls
extends Control
## Kontrol layar sentuh multi-touch:
## - Joystick dinamis di sisi kiri layar (muncul di titik sentuh pertama).
## - Geser di sisi kanan untuk melihat.
## - Tombol Interaksi, Sprint (toggle), dan Lompat di kanan bawah.
## Sentuhan yang dimulai di atas Control dalam grup "touch_block" diabaikan.

const BTN_INTERACT := "interact"
const BTN_SPRINT := "sprint"
const BTN_JUMP := "jump"

@export var joystick_radius: float = 90.0
## Lebar zona joystick sebagai porsi lebar layar.
@export_range(0.2, 0.6) var joystick_zone: float = 0.4
@export_range(0.1, 1.0) var opacity: float = 0.5

var player: PlayerController
## Diatur oleh HUD saat ada objek interaktif di depan pemain.
var interact_available: bool = false:
	set(value):
		if value != interact_available:
			interact_available = value
			queue_redraw()

var _joy_index: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _look_index: int = -1
## touch index -> id tombol
var _button_touches: Dictionary = {}
## id -> {center: Vector2, radius: float, label: String}
var _buttons: Dictionary = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var s := size
	_buttons = {
		BTN_INTERACT: {"center": s - Vector2(130, 130), "radius": 62.0, "label": "Interaksi"},
		BTN_SPRINT: {"center": s - Vector2(290, 80), "radius": 46.0, "label": "Lari"},
		BTN_JUMP: {"center": s - Vector2(90, 290), "radius": 46.0, "label": "Lompat"},
	}
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not player:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_on_touch_down(touch.index, touch.position)
		else:
			_on_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_on_drag(drag.index, drag.position, drag.relative)


func _on_touch_down(index: int, pos: Vector2) -> void:
	var button := _button_at(pos)
	if button != "":
		_button_touches[index] = button
		_press_button(button)
		return
	if _is_blocked(pos):
		return
	if pos.x < size.x * joystick_zone:
		if _joy_index == -1:
			_joy_index = index
			_joy_origin = pos
			_joy_knob = pos
			queue_redraw()
	elif _look_index == -1:
		_look_index = index


func _on_touch_up(index: int) -> void:
	_button_touches.erase(index)
	if index == _joy_index:
		_joy_index = -1
		player.move_input = Vector2.ZERO
		queue_redraw()
	elif index == _look_index:
		_look_index = -1


func _on_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	if index == _joy_index:
		var offset := (pos - _joy_origin).limit_length(joystick_radius)
		_joy_knob = _joy_origin + offset
		player.move_input = offset / joystick_radius
		queue_redraw()
	elif index == _look_index:
		player.add_look(relative)


func _button_at(pos: Vector2) -> String:
	for id: String in _buttons:
		if id == BTN_INTERACT and not interact_available:
			continue
		var b: Dictionary = _buttons[id]
		if pos.distance_to(b.center) <= b.radius * 1.15:
			return id
	return ""


func _press_button(id: String) -> void:
	match id:
		BTN_INTERACT:
			player.interact()
		BTN_SPRINT:
			player.sprint_toggled = not player.sprint_toggled
			queue_redraw()
		BTN_JUMP:
			player.request_jump()


func _is_blocked(pos: Vector2) -> bool:
	for node in get_tree().get_nodes_in_group("touch_block"):
		var control := node as Control
		if control and control.is_visible_in_tree() and control.get_global_rect().has_point(pos):
			return true
	return false


func _draw() -> void:
	var base_color := Color(1, 1, 1, opacity * 0.35)
	var line_color := Color(1, 1, 1, opacity)

	# Joystick: tampil samar di posisi default saat tidak dipakai.
	var origin := _joy_origin if _joy_index != -1 else Vector2(170, size.y - 170)
	var knob := _joy_knob if _joy_index != -1 else origin
	var joy_alpha := 1.0 if _joy_index != -1 else 0.5
	draw_circle(origin, joystick_radius, base_color * Color(1, 1, 1, joy_alpha))
	draw_arc(origin, joystick_radius, 0, TAU, 48, line_color * Color(1, 1, 1, joy_alpha), 2.0)
	draw_circle(knob, joystick_radius * 0.4, line_color * Color(1, 1, 1, joy_alpha))

	var font := get_theme_default_font()
	for id: String in _buttons:
		if id == BTN_INTERACT and not interact_available:
			continue
		var b: Dictionary = _buttons[id]
		var active: bool = id == BTN_SPRINT and player != null and player.sprint_toggled
		var fill := Color(1.0, 0.8, 0.3, opacity * 0.8) if active else base_color
		draw_circle(b.center, b.radius, fill)
		draw_arc(b.center, b.radius, 0, TAU, 40, line_color, 2.0)
		var font_size := 20
		var text_size := font.get_string_size(b.label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, b.center + Vector2(-text_size.x / 2.0, font_size * 0.35), b.label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
