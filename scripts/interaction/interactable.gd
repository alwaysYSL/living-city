class_name Interactable
extends Area3D
## Objek yang bisa dipilih lewat raycast kamera pemain.
## Tambahkan CollisionShape3D sebagai child. Berada di physics layer 2 ("interactable").

signal interacted(by: Node)

@export var prompt: String = "Interaksi"
@export var enabled: bool = true


func _init() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false


func interact(by: Node) -> void:
	if enabled:
		interacted.emit(by)
