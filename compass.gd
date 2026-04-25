extends Control

@onready var label = $CompassLabel
var camera: Camera3D

func _ready():
	await get_tree().root.ready
	camera = get_tree().root.find_child("Camera3D", true, false)

func _process(_delta):
	if not camera or not label:
		return
	var forward = -camera.global_transform.basis.z
	var angle = rad_to_deg(atan2(forward.x, forward.z))
	if angle < 0:
		angle += 360
	var direcao = ""
	if angle < 22.5 or angle >= 337.5: direcao = "Sul ▼"
	elif angle < 67.5: direcao = "Sudoeste ↙"
	elif angle < 112.5: direcao = "Oeste ◀"
	elif angle < 157.5: direcao = "Noroeste ↖"
	elif angle < 202.5: direcao = "Norte ▲"
	elif angle < 247.5: direcao = "Nordeste ↗"
	elif angle < 292.5: direcao = "Leste ▶"
	else: direcao = "Sudeste ↘"

	var tempo_str = ""
	if Engine.time_scale == 0.0:
		tempo_str = "⏸ PAUSADO"
	else:
		tempo_str = "⏩ " + str(Engine.time_scale) + "x"

	label.text = "📍 " + direcao + " %.0f°" % angle
	label.text += "\n" + tempo_str
	label.text += "\n< > tempo | SPACE pausa"
