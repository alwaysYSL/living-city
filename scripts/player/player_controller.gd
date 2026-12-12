class_name PlayerController
extends CharacterBody3D
## First-person controller. Input gerak berasal dari keyboard (InputMap)
## atau dari TouchControls lewat move_input, add_look(), request_jump(), interact().

@export_group("Movement")
@export var walk_speed: float = 1.8
@export var sprint_speed: float = 4.0
## Seberapa cepat kecepatan mendekati target (lebih besar = lebih responsif).
@export var acceleration: float = 10.0
@export var jump_enabled: bool = true
@export var jump_velocity: float = 3.5

@export_group("Camera")
## Derajat rotasi per piksel geser.
@export var look_sensitivity: float = 0.2
@export var head_bob_enabled: bool = true
@export var head_bob_amplitude: float = 0.025
## Radian fase bob per meter yang ditempuh.
@export var head_bob_frequency: float = 4.5

## Vektor joystick (-1..1). x = kanan, y = mundur. Diisi oleh TouchControls.
var move_input: Vector2 = Vector2.ZERO
var sprint_toggled: bool = false
## Interactable yang sedang dilihat pemain, atau null.
var current_target: Interactable = null

var _pitch_deg: float = 0.0
var _bob_phase: float = 0.0
var _head_base_y: float = 0.0
var _jump_requested: bool = false

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay


func _ready() -> void:
	_head_base_y = head.position.y


func add_look(delta_px: Vector2) -> void:
	rotate_y(deg_to_rad(-delta_px.x * look_sensitivity))
	_pitch_deg = clampf(_pitch_deg - delta_px.y * look_sensitivity, -85.0, 85.0)
	head.rotation.x = deg_to_rad(_pitch_deg)


func request_jump() -> void:
	_jump_requested = true


func interact() -> void:
	if current_target:
		current_target.interact(self)


func is_sprinting() -> bool:
	return sprint_toggled or Input.is_action_pressed("sprint")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		interact()


func _physics_process(delta: float) -> void:
	var wants_jump := _jump_requested or Input.is_action_just_pressed("jump")
	_jump_requested = false

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif wants_jump and jump_enabled:
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if move_input.length_squared() > input.length_squared():
		input = move_input

	var speed := sprint_speed if is_sprinting() else walk_speed
	var target := (transform.basis * Vector3(input.x, 0.0, input.y)) * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.lerp(target, 1.0 - exp(-acceleration * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()
	_update_head_bob(delta, horizontal.length())
	_update_target()


func _update_head_bob(delta: float, horizontal_speed: float) -> void:
	var offset := 0.0
	if head_bob_enabled and is_on_floor() and horizontal_speed > 0.2:
		_bob_phase = fmod(_bob_phase + horizontal_speed * delta * head_bob_frequency, TAU)
		offset = sin(_bob_phase) * head_bob_amplitude
	else:
		_bob_phase = 0.0
	head.position.y = lerpf(head.position.y, _head_base_y + offset, 1.0 - exp(-12.0 * delta))


func _update_target() -> void:
	var hit := interact_ray.get_collider() as Interactable
	current_target = hit if hit and hit.enabled else null
