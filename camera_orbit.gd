extends Camera3D

var distance: float = 25.0
var yaw: float = 0.0
var pitch: float = 0.2
var dragging: bool = false
var last_mouse_pos: Vector2 = Vector2.ZERO
var target: Node3D

func _ready():
	await get_tree().root.ready
	target = get_tree().root.find_child("Planeta", true, false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_update_position()

func _process(delta):
	if Input.is_key_pressed(KEY_J):
		print("J pressionado!")
		yaw += 1.5 * delta
		_update_position()
	if Input.is_key_pressed(KEY_L):
		print("L pressionado!")
		yaw -= 1.5 * delta
		_update_position()
	if Input.is_key_pressed(KEY_I):
		print("I pressionado!")
		pitch += 1.0 * delta
		_update_position()
	if Input.is_key_pressed(KEY_K):
		print("K pressionado!")
		pitch -= 1.0 * delta
		_update_position()
func _unhandled_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clamp(distance - 2.0, 8.0, 80.0)
			_update_position()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clamp(distance + 2.0, 8.0, 80.0)
			_update_position()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			last_mouse_pos = event.position
	if event is InputEventMouseMotion and dragging:
		var d = event.position - last_mouse_pos
		yaw -= d.x * 0.008
		pitch -= d.y * 0.008
		pitch = clamp(pitch, -1.4, 1.4)
		last_mouse_pos = event.position
		_update_position()
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _update_position():
	if not target:
		return
	var offset = Vector3(
		cos(pitch) * sin(yaw),
		sin(pitch),
		cos(pitch) * cos(yaw)
	) * distance
	global_position = target.global_position + offset
	look_at(target.global_position, Vector3.UP)
