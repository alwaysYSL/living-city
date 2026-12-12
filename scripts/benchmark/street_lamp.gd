extends Node3D
## Lampu jalan uji: contoh objek interaktif yang bisa dinyalakan/dimatikan.

@onready var light: OmniLight3D = $Light
@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	_refresh()


func _on_interacted(_by: Node) -> void:
	light.visible = not light.visible
	_refresh()


func _refresh() -> void:
	interactable.prompt = "Matikan lampu" if light.visible else "Nyalakan lampu"
