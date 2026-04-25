extends StaticBody3D

@export var mass: float = 1000.0
@export var distancia_orbital: float = 40.0
@export var velocidade_orbital: float = 6.3
@export var inclinacao_eixo: float = 23.5
@export var velocidade_rotacao: float = 30.0

# Emissão atmosférica
@export var taxa_emissao_gas: float = 0.8
@export var velocidade_emissao_min: float = 1.0
@export var velocidade_emissao_max: float = 6.0
@export var max_particulas_atmosfera: int = 80

@export var angulo_orbital: float = 0.0
@export var velocidade_orbital_export: float = 6.3
@export var raio_superficie: float = 5.0
@export var atrito_superficie: float = 0.3
@export var coeficiente_retencao: float = 0.15

var particulas_na_superficie: Array = []
var estrela: Node3D
var surface_material: StandardMaterial3D
var timer_emissao: float = 0.0
var total_gas_emitido: int = 0
var cena_particula = preload("res://particula.tscn")
var oceano_mesh: MeshInstance3D = null
var quantidade_agua_superficie: int = 0
const AGUA_PARA_OCEANO: int = 5

func _ready():
	surface_material = StandardMaterial3D.new()
	surface_material.roughness = 0.9
	surface_material.metallic = 0.0

	# Textura procedural do planeta
	var noise_tex = NoiseTexture2D.new()
	var noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.8
	noise.fractal_octaves = 5
	noise_tex.noise = noise
	noise_tex.width = 512
	noise_tex.height = 512

	var gradient = Gradient.new()
	gradient.add_point(0.0,  Color(0.05, 0.15, 0.5))
	gradient.add_point(0.35, Color(0.1,  0.3,  0.7))
	gradient.add_point(0.45, Color(0.85, 0.78, 0.55))
	gradient.add_point(0.5,  Color(0.2,  0.55, 0.15))
	gradient.add_point(0.7,  Color(0.35, 0.28, 0.2))
	gradient.add_point(0.85, Color(0.55, 0.48, 0.42))
	gradient.add_point(1.0,  Color(0.95, 0.95, 0.95))

	var grad_tex = GradientTexture1D.new()
	grad_tex.gradient = gradient
	noise_tex.color_ramp = grad_tex
	surface_material.albedo_texture = noise_tex
	$MeshInstance3D.material_override = surface_material

	# Atmosfera visual — halo translúcido
	# Representa visualmente a camada de gás
	# A física real vem das partículas emitidas
	var atmo_mesh = MeshInstance3D.new()
	add_child(atmo_mesh)
	var sphere = SphereMesh.new()
	sphere.radius = 5.4
	sphere.height = 10.8
	atmo_mesh.mesh = sphere
	var atmo_mat = StandardMaterial3D.new()
	atmo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	atmo_mat.albedo_color = Color(0.3, 0.6, 1.0, 0.08)
	atmo_mat.emission_enabled = true
	atmo_mat.emission = Color(0.2, 0.5, 1.0)
	atmo_mat.emission_energy_multiplier = 0.15
	atmo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	atmo_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	atmo_mesh.material_override = atmo_mat

	# Inclinação do eixo — como a Terra
	rotation_degrees.z = inclinacao_eixo

	estrela = get_tree().root.find_child("Estrela", true, false)
	position = Vector3(distancia_orbital, 0.0, 0.0)

func _process(delta):
	if not estrela:
		return

	# Órbita ao redor da estrela
	angulo_orbital += delta * velocidade_orbital / distancia_orbital
	position = Vector3(
		cos(angulo_orbital) * distancia_orbital,
		0.0,
		sin(angulo_orbital) * distancia_orbital
	)

	# Rotação própria — dia e noite
	rotate_object_local(Vector3.UP, deg_to_rad(velocidade_rotacao * delta))

	# Emissão de atmosfera
	timer_emissao += delta
	if timer_emissao >= taxa_emissao_gas and total_gas_emitido < max_particulas_atmosfera:
		timer_emissao = 0.0
		_emitir_gas()

func _physics_process(delta):
	_verificar_superficie(delta)

func _verificar_superficie(delta: float):
	particulas_na_superficie.clear()
	quantidade_agua_superficie = 0
	var universe = get_tree().root.find_child("Node3D", true, false)
	if not universe:
		return

	for node in universe.get_children():
		if not node is RigidBody3D or not is_instance_valid(node):
			continue

		var dist = node.global_position.distance_to(global_position)
		var na_superficie = dist <= raio_superficie + 1.2

		if na_superficie:
			node.na_superficie = true
			particulas_na_superficie.append(node)

			if node.get("tipo") == 0 and node.get("estado") == 1:
				quantidade_agua_superficie += 1

			var normal = (node.global_position - global_position).normalized()
			var vel_radial = node.linear_velocity.dot(normal)

			if vel_radial < 0:
				node.linear_velocity -= normal * vel_radial * 1.5

			var vel_tangencial = node.linear_velocity - normal * vel_radial
			node.linear_velocity -= vel_tangencial * atrito_superficie * delta * 60.0

			if node.get("estado") == 1:
				var forca_retencao = -normal * coeficiente_retencao * node.mass * 60.0
				node.apply_central_force(forca_retencao)
		else:
			node.na_superficie = false

	_atualizar_oceano()


func _emitir_gas():
	var particula = cena_particula.instantiate()
	get_parent().add_child(particula)
	total_gas_emitido += 1

	# Sorteia o que emitir
	var sorteio = randf()
	if sorteio < 0.5:
		particula.tipo = 2   # gás nobre
	elif sorteio < 0.7:
		particula.tipo = 3   # hidrogênio
	elif sorteio < 0.85:
		particula.tipo = 4   # oxigênio
	else:
		particula.tipo = 6   # lipídio — vulcanismo orgânico!

	var direcao_emissao = Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	).normalized()

	particula.position = global_position + direcao_emissao * (raio_superficie + 0.5)

	var v_planeta = Vector3(
		-sin(angulo_orbital) * velocidade_orbital,
		0.0,
		cos(angulo_orbital) * velocidade_orbital
	)

	# Lipídios saem mais devagar — tendem a ficar na superfície
	var v_max = velocidade_emissao_max
	if particula.tipo == 6:
		v_max = 2.0

	var v_emissao = randf_range(velocidade_emissao_min, v_max)
	particula.linear_velocity = v_planeta + direcao_emissao * v_emissao

func get_temperature_at(pos: Vector3) -> float:
	var estrela_node = get_tree().root.find_child("Estrela", true, false)
	if estrela_node:
		return estrela_node.get_temperature_at(pos)
	return 2.7

func _atualizar_oceano():
	if quantidade_agua_superficie >= AGUA_PARA_OCEANO:
		if not oceano_mesh:
			_criar_oceano()
		# Opacidade aumenta com quantidade de água
		var opacidade = clamp(float(quantidade_agua_superficie) / 20.0, 0.1, 0.6)
		var mat = oceano_mesh.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = Color(0.0, 0.3, 0.8, opacidade)
	else:
		if oceano_mesh:
			oceano_mesh.queue_free()
			oceano_mesh = null

func _criar_oceano():
	oceano_mesh = MeshInstance3D.new()
	add_child(oceano_mesh)
	var sphere = SphereMesh.new()
	sphere.radius = raio_superficie + 0.1
	sphere.height = (raio_superficie + 0.1) * 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	oceano_mesh.mesh = sphere
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.3, 0.8, 0.3)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.0
	mat.metallic = 0.2
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.1, 0.4)
	mat.emission_energy_multiplier = 0.2
	oceano_mesh.material_override = mat
	print("Oceano primitivo formado!")
