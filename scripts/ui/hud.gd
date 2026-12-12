class_name HUD
extends Control
## Crosshair dan teks prompt interaksi.

var player: PlayerController
var touch_controls: TouchControls

@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var target: Interactable = player.current_target if player else null
	prompt_label.visible = target != null
	if target:
		prompt_label.text = target.prompt
	if touch_controls:
		touch_controls.interact_available = target != null


func _draw() -> void:
	draw_circle(size / 2.0, 3.0, Color(1, 1, 1, 0.8))
