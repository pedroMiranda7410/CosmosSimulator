extends Node3D

const G: float = 2.0
const EPSILON: float = 1.5

@export var max_particulas: int = 30
@export var intervalo_emissao: float = 1.5
@export var distancia_min: float = 7.0
@export var distancia_max: float = 18.0
@export var velocidade_galatica: Vector3 = Vector3(0.5, 0.1, 0.2)

var estrela: Node3D
var planeta: Node3D
var cena_particula = preload("res://particula.tscn")
var timer_emissao: float = 0.0
var total_spawned: int = 0

func _ready():
	await get_tree().root.ready
	estrela = get_node_or_null("Estrela")
	planeta = get_node_or_null("Planeta")
	await get_tree().create_timer(1.5).timeout

func _process(delta):
	# Movimento galáctico — sistema inteiro deriva pelo espaço
	var estrela_node = get_node_or_null("Estrela")
	if estrela_node:
		estrela_node.global_position += velocidade_galatica * delta
		
	timer_emissao += delta
	if timer_emissao >= intervalo_emissao and total_spawned < max_particulas:
		timer_emissao = 0.0
		_spawnar_particula()

func _spawnar_particula():
	if not planeta:
		return
	var particula = cena_particula.instantiate()
	add_child(particula)
	total_spawned += 1

	var sorteio = randf()
	if sorteio < 0.25:
		particula.tipo = 0       # 25% água
	elif sorteio < 0.35:
		particula.tipo = 2       # 10% gás nobre
	elif sorteio < 0.50:
		particula.tipo = 1       # 15% rocha
	elif sorteio < 0.60:
		particula.tipo = 3       # 10% hidrogênio
	elif sorteio < 0.70:
		particula.tipo = 4       # 10% oxigênio
	else:
		particula.tipo = 6       # 30% lipídio — muitos para auto-organizar

	var distancia: float
	if particula.tipo == 2:
		distancia = randf_range(6.0, 9.0)
	else:
		distancia = randf_range(distancia_min, distancia_max)

	var angulo = randf() * TAU
	var altura = randf_range(-3.0, 3.0)

	# Posição relativa ao planeta no momento do spawn
	var pos_relativa = Vector3(
		cos(angulo) * distancia,
		altura,
		sin(angulo) * distancia
	)
	particula.position = planeta.global_position + pos_relativa

	# Velocidade orbital ao redor do planeta
	var v_orbital = sqrt(G * 1000.0 / max(distancia, 1.0))
	var variacao = randf_range(0.8, 1.2)
	v_orbital *= variacao
	var dir_orbital = Vector3(-sin(angulo), randf_range(-0.1, 0.1), cos(angulo))

	# Calcula velocidade atual do planeta pela derivada da órbita
	var v_planeta_x = -sin(planeta.angulo_orbital) * planeta.velocidade_orbital
	var v_planeta_z = cos(planeta.angulo_orbital) * planeta.velocidade_orbital
	var v_planeta = Vector3(v_planeta_x, 0.0, v_planeta_z)

	particula.linear_velocity = dir_orbital.normalized() * v_orbital + v_planeta

	if particula.tipo == 2:
		particula.linear_velocity += Vector3(
			randf_range(-0.5, 0.5),
			randf_range(0.2, 1.0),
			randf_range(-0.5, 0.5)
		)
func _physics_process(_delta):
	var corpos_gravitacionais = get_tree().get_nodes_in_group("corpos_gravitacionais")
	
	for node in get_children():
		if node is RigidBody3D:
			if estrela:
				_apply_gravity(node, estrela, G * 0.1)
			if planeta:
				_apply_gravity(node, planeta, G)
			# Proto-luas atraem partículas menores
			for corpo in corpos_gravitacionais:
				if corpo != node and is_instance_valid(corpo):
					_apply_gravity(node, corpo, G * 0.5)

func _apply_gravity(body: RigidBody3D, attractor: Node3D, g_const: float):
	var attractor_mass: float = 1000.0
	if attractor.get("mass") != null:
		attractor_mass = attractor.mass
	var dir = attractor.global_position - body.global_position
	var dist_sq = dir.length_squared()
	var softened = dist_sq + (EPSILON * EPSILON)
	var force = g_const * body.mass * attractor_mass / softened
	body.apply_central_force(dir.normalized() * force)
	
func _particula_removida():
	total_spawned = max(0, total_spawned - 1)
