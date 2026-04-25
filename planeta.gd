extends StaticBody3D

@export var mass: float = 1000.0
@export var surface_temperature: float = 6500.0
@export var heat_radius: float = 35.0

var omni_light: OmniLight3D
var surface_material: StandardMaterial3D

@export var angulo_orbital: float = 0.0
@export var velocidade_orbital: float = 6.3

func _ready():
	surface_material = StandardMaterial3D.new()
	surface_material.emission_enabled = true
	$MeshInstance3D.material_override = surface_material
	omni_light = OmniLight3D.new()
	add_child(omni_light)
	omni_light.omni_range = heat_radius * 2.0
	_update_visuals()

func _process(_delta):
	_update_visuals()

func _update_visuals():
	var color = _temperature_to_color(surface_temperature)
	surface_material.albedo_color = color
	surface_material.emission = color
	surface_material.emission_energy_multiplier = clamp(surface_temperature / 1000.0, 0.5, 10.0)
	omni_light.light_color = color
	omni_light.light_energy = clamp(surface_temperature / 800.0, 1.0, 12.0)
	omni_light.omni_range = heat_radius * 2.0

func _temperature_to_color(temp: float) -> Color:
	var t = temp / 100.0
	var r: float
	var g: float
	var b: float
	if t <= 66:
		r = 1.0
	else:
		r = clamp(329.698727 * pow(t - 60.0, -0.1332047) / 255.0, 0.0, 1.0)
	if t <= 66:
		g = clamp((99.4708025 * log(t) - 161.1195681) / 255.0, 0.0, 1.0)
	else:
		g = clamp(288.1221695 * pow(t - 60.0, -0.0755148) / 255.0, 0.0, 1.0)
	if t >= 66:
		b = 1.0
	elif t <= 19:
		b = 0.0
	else:
		b = clamp((138.5177312 * log(t - 10.0) - 305.0447927) / 255.0, 0.0, 1.0)
	return Color(r, g, b)

func get_temperature_at(pos: Vector3) -> float:
	var dist = global_position.distance_to(pos)
	if dist > heat_radius:
		return 2.7
	var ratio = 1.0 - (dist / heat_radius)
	return max(surface_temperature * ratio * ratio, 2.7)
