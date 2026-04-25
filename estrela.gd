extends StaticBody3D

@export var mass: float = 20000.0
@export var surface_temperature: float = 6500.0
@export var heat_radius: float = 120.0

var omni_light: OmniLight3D
var surface_material: StandardMaterial3D
var billboard: MeshInstance3D

func _ready():
	# Material da estrela
	surface_material = StandardMaterial3D.new()
	surface_material.emission_enabled = true
	$MeshInstance3D.material_override = surface_material

	# OmniLight — precisa existir antes de _update_visuals
	omni_light = OmniLight3D.new()
	add_child(omni_light)
	omni_light.omni_range = heat_radius * 0.5

	# Billboard circular
	billboard = MeshInstance3D.new()
	add_child(billboard)
	var quad = QuadMesh.new()
	quad.size = Vector2(20.0, 20.0)
	billboard.mesh = quad
	var bill_mat = StandardMaterial3D.new()
	bill_mat.emission_enabled = true
	bill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for x in range(64):
		for y in range(64):
			var dx = (x - 32.0) / 32.0
			var dy = (y - 32.0) / 32.0
			var dist = sqrt(dx*dx + dy*dy)
			var alpha = clamp(1.0 - dist, 0.0, 1.0)
			alpha = pow(alpha, 0.5)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	var tex = ImageTexture.create_from_image(img)
	bill_mat.albedo_texture = tex
	bill_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	billboard.material_override = bill_mat

	# Só chama após tudo criado
	_update_visuals()

func _process(_delta):
	_update_visuals()

func _update_visuals():
	var color = _temperature_to_color(surface_temperature)

	# Corpo da estrela
	surface_material.albedo_color = color
	surface_material.emission = color
	surface_material.emission_energy_multiplier = clamp(surface_temperature / 800.0, 1.0, 12.0)

	# Billboard com halo de brilho ao redor
	var bill_mat = billboard.material_override as StandardMaterial3D
	bill_mat.emission = color
	bill_mat.emission_energy_multiplier = clamp(surface_temperature / 1000.0, 0.5, 8.0)
	bill_mat.albedo_color = Color(color.r, color.g, color.b, 0.6)

	# Luz ambiente fraca — só para o espaço não ficar completamente preto
	omni_light.light_color = color
	omni_light.light_energy = clamp(surface_temperature / 3000.0, 0.2, 1.5)
	omni_light.omni_range = heat_radius * 0.5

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
