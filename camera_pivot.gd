extends Node3D

@export var orbit_speed_keyboard: float = 120.0
@export var zoom_speed: float = 15.0
@export var min_zoom: float = 8.0
@export var max_zoom: float = 80.0

@onready var camera: Camera3D = $Camera3D

var planeta: Node3D

func _ready():
	await get_tree().root.ready
	planeta = get_tree().root.find_child("Planeta", true, false)
	_update_position()

func _process(delta):
	if planeta:
		global_position = planeta.global_position

	if Input.is_key_pressed(KEY_LEFT):
		rotate_y(deg_to_rad(orbit_speed_keyboard * delta))
	if Input.is_key_pressed(KEY_RIGHT):
		rotate_y(deg_to_rad(-orbit_speed_keyboard * delta))
	if Input.is_key_pressed(KEY_UP):
		rotate_object_local(Vector3.RIGHT, deg_to_rad(-orbit_speed_keyboard * delta))
	if Input.is_key_pressed(KEY_DOWN):
		rotate_object_local(Vector3.RIGHT, deg_to_rad(orbit_speed_keyboard * delta))
	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
		_zoom(-zoom_speed * delta)
	if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
		_zoom(zoom_speed * delta)

func _unhandled_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(-2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(2.0)

func _zoom(amount: float):
	camera.position.z = clamp(camera.position.z + amount, min_zoom, max_zoom)

func _update_position():
	if planeta:
		global_position = planeta.global_position
