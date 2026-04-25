extends RigidBody3D

enum Tipo { AGUA, ROCHA, GAS_NOBRE }
enum Estado { SOLIDO, LIQUIDO, GAS }

@export var tipo: Tipo = Tipo.AGUA
@export var mass_value: float = 1.0

var estado: Estado = Estado.LIQUIDO
var estado_anterior: Estado = Estado.LIQUIDO
var temperatura: float = 20.0
var planeta: Node3D
var mesh_instance: MeshInstance3D
var material: StandardMaterial3D

const TEMP_CONGELAMENTO: float = 0.0
const TEMP_FUSAO: float = 5.0
const TEMP_EVAPORACAO: float = 100.0
const TEMP_CONDENSACAO: float = 90.0
const CALOR_LATENTE_FUSAO: float = 5.0
const CALOR_LATENTE_EVAPORACAO: float = 12.0
var energia_latente_acumulada: float = 0.0

var cor_atual: Color = Color(0.0, 0.4, 1.0)
var emissao_atual: Color = Color(0.0, 0.2, 0.8)
var energia_emissao_atual: float = 0.5
var escala_atual: Vector3 = Vector3.ONE
var mesh_atual: String = "sphere_med"
var tempo_vibracao: float = 0.0

func _ready():
	gravity_scale = 0
	mass = mass_value
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_collision)
	mesh_instance = $MeshInstance3D
	material = StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission_energy_multiplier = 0.5
	mesh_instance.material_override = material
	planeta = get_tree().root.find_child("Planeta", true, false)
	_configurar_tipo()
	_atualizar_mesh()
	_atualizar_visual(1.0)

func _configurar_tipo():
	match tipo:
		Tipo.AGUA:
			mass = 1.0
			temperatura = 20.0
		Tipo.ROCHA:
			mass = 4.0
			temperatura = 200.0
			estado = Estado.SOLIDO
		Tipo.GAS_NOBRE:
			mass = 0.2
			temperatura = 80.0
			estado = Estado.GAS

func _physics_process(delta):
	if planeta:
		var temp_ambiente = planeta.get_temperature_at(global_position)
		_trocar_calor(temp_ambiente, delta)
	_atualizar_estado()
	_atualizar_visual(delta)
	_aplicar_agitacao_termica(delta)
	_aplicar_comportamento(delta)

func _trocar_calor(temp_ambiente: float, delta: float):
	if tipo == Tipo.ROCHA or tipo == Tipo.GAS_NOBRE:
		# Rocha e gás nobre não mudam de estado — só temperatura
		var capacidade = 0.005 if tipo == Tipo.ROCHA else 0.06
		temperatura = lerp(temperatura, temp_ambiente, capacidade)
		return

	var em_transicao = false
	if estado == Estado.SOLIDO and temperatura >= TEMP_FUSAO - 1.0:
		em_transicao = true
		energia_latente_acumulada += abs(temp_ambiente - temperatura) * delta
		if energia_latente_acumulada >= CALOR_LATENTE_FUSAO:
			energia_latente_acumulada = 0.0
			em_transicao = false
	elif estado == Estado.LIQUIDO and temperatura >= TEMP_EVAPORACAO - 1.0 and temp_ambiente > TEMP_EVAPORACAO:
		em_transicao = true
		energia_latente_acumulada += abs(temp_ambiente - temperatura) * delta
		if energia_latente_acumulada >= CALOR_LATENTE_EVAPORACAO:
			energia_latente_acumulada = 0.0
			em_transicao = false
	elif estado == Estado.GAS and temperatura <= TEMP_CONDENSACAO + 1.0 and temp_ambiente < TEMP_CONDENSACAO:
		em_transicao = true
		energia_latente_acumulada += abs(temperatura - temp_ambiente) * delta
		if energia_latente_acumulada >= CALOR_LATENTE_EVAPORACAO:
			energia_latente_acumulada = 0.0
			em_transicao = false
	elif estado == Estado.LIQUIDO and temperatura <= TEMP_CONGELAMENTO + 1.0 and temp_ambiente < TEMP_CONGELAMENTO:
		em_transicao = true
		energia_latente_acumulada += abs(temperatura - temp_ambiente) * delta
		if energia_latente_acumulada >= CALOR_LATENTE_FUSAO:
			energia_latente_acumulada = 0.0
			em_transicao = false

	var capacidade: float
	match estado:
		Estado.SOLIDO:  capacidade = 0.008
		Estado.LIQUIDO: capacidade = 0.015
		Estado.GAS:     capacidade = 0.04

	if not em_transicao:
		temperatura = lerp(temperatura, temp_ambiente, capacidade)

func _atualizar_estado():
	if tipo != Tipo.AGUA:
		return
	estado_anterior = estado
	match estado:
		Estado.SOLIDO:
			if temperatura >= TEMP_FUSAO:
				estado = Estado.LIQUIDO
				energia_latente_acumulada = 0.0
		Estado.LIQUIDO:
			if temperatura <= TEMP_CONGELAMENTO:
				estado = Estado.SOLIDO
				energia_latente_acumulada = 0.0
			elif temperatura >= TEMP_EVAPORACAO:
				estado = Estado.GAS
				energia_latente_acumulada = 0.0
		Estado.GAS:
			if temperatura <= TEMP_CONDENSACAO:
				estado = Estado.LIQUIDO
				energia_latente_acumulada = 0.0
	if estado != estado_anterior:
		_atualizar_mesh()

func _atualizar_mesh():
	var collision = get_node_or_null("CollisionShape3D")
	match tipo:
		Tipo.ROCHA:
			var sphere = SphereMesh.new()
			sphere.radius = 0.6
			sphere.height = 1.2
			mesh_instance.mesh = sphere
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.6
				collision.shape = s
			return
		Tipo.GAS_NOBRE:
			var sphere = SphereMesh.new()
			sphere.radius = 0.25
			sphere.height = 0.5
			mesh_instance.mesh = sphere
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.25
				collision.shape = s
			return

	# Água — muda com estado
	match estado:
		Estado.SOLIDO:
			var cube = BoxMesh.new()
			cube.size = Vector3(0.8, 0.8, 0.8)
			mesh_instance.mesh = cube
			if collision:
				var b = BoxShape3D.new()
				b.size = Vector3(0.8, 0.8, 0.8)
				collision.shape = b
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		Estado.LIQUIDO:
			var sphere = SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			mesh_instance.mesh = sphere
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.5
				collision.shape = s
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		Estado.GAS:
			var sphere = SphereMesh.new()
			sphere.radius = 0.3
			sphere.height = 0.6
			mesh_instance.mesh = sphere
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.3
				collision.shape = s
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _atualizar_visual(delta: float):
	var cor_alvo: Color
	var emissao_alvo: Color
	var energia_alvo: float
	var escala_alvo: Vector3 = Vector3.ONE
	var t_norm = clamp(temperatura / 150.0, 0.0, 1.0)

	match tipo:
		Tipo.ROCHA:
			# Rocha — cinza escuro, fica vermelha quando quente
			cor_alvo = Color(0.35 + t_norm * 0.4, 0.25 + t_norm * 0.1, 0.2)
			emissao_alvo = Color(0.2 + t_norm * 0.8, 0.05 + t_norm * 0.1, 0.0)
			energia_alvo = t_norm * 1.5
			escala_alvo = Vector3.ONE

		Tipo.GAS_NOBRE:
			# Hélio — verde azulado translúcido, pulsa
			tempo_vibracao += delta * 5.0
			var pulso = sin(tempo_vibracao) * 0.08
			escala_alvo = Vector3.ONE * (1.0 + pulso)
			cor_alvo = Color(0.4, 1.0, 0.7, 0.4)
			emissao_alvo = Color(0.2, 0.8, 0.5)
			energia_alvo = 0.6 + t_norm * 0.4
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:
					tempo_vibracao += delta * 8.0
					var vibracao = sin(tempo_vibracao) * 0.03
					escala_alvo = Vector3.ONE * (1.0 + vibracao)
					cor_alvo = Color(0.75 + t_norm * 0.1, 0.9 + t_norm * 0.05, 1.0)
					emissao_alvo = Color(0.3, 0.55, 0.9)
					energia_alvo = 0.2 + t_norm * 0.3
				Estado.LIQUIDO:
					cor_alvo = Color(0.0 + t_norm * 0.3, 0.3 + t_norm * 0.3, 1.0 - t_norm * 0.2)
					emissao_alvo = Color(0.0, 0.15 + t_norm * 0.3, 0.8)
					energia_alvo = 0.4 + t_norm * 0.6
				Estado.GAS:
					var t_gas = clamp((temperatura - 100.0) / 200.0, 0.0, 1.0)
					escala_alvo = Vector3.ONE * (1.0 + t_gas * 0.5)
					cor_alvo = Color(0.85, 0.92, 1.0, 0.15 + t_gas * 0.1)
					emissao_alvo = Color(0.6, 0.8, 1.0)
					energia_alvo = 0.8 + t_gas * 1.5

	var velocidade = clamp(delta * 3.0, 0.01, 0.08)
	cor_atual = cor_atual.lerp(cor_alvo, velocidade)
	emissao_atual = emissao_atual.lerp(emissao_alvo, velocidade)
	energia_emissao_atual = lerp(energia_emissao_atual, energia_alvo, velocidade)
	escala_atual = escala_atual.lerp(escala_alvo, velocidade * 2.0)

	material.albedo_color = cor_atual
	material.emission = emissao_atual
	material.emission_energy_multiplier = energia_emissao_atual
	mesh_instance.scale = escala_atual

func _aplicar_comportamento(delta: float):
	match tipo:
		Tipo.ROCHA:
			# Rocha — muito inercial, quase sem amortecimento
			pass
		Tipo.GAS_NOBRE:
			# Hélio — movimento errático, leve, tende a escapar
			var intensidade = clamp(temperatura / 200.0, 0.1, 1.0)
			var ruido = Vector3(
				randf_range(-1.0, 1.0),
				randf_range(-1.0, 1.0),
				randf_range(-1.0, 1.0)
			) * intensidade * 0.5
			apply_central_force(ruido)
		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:
					linear_velocity *= 0.97
					angular_velocity = Vector3.ZERO
				Estado.LIQUIDO:
					linear_velocity *= 0.999
				Estado.GAS:
					var intensidade = clamp((temperatura - 100.0) / 500.0, 0.0, 1.0)
					var ruido = Vector3(
						randf_range(-1.0, 1.0),
						randf_range(-1.0, 1.0),
						randf_range(-1.0, 1.0)
					) * intensidade * 2.0
					apply_central_force(ruido)

func _on_collision(other_body: Node):
	if not other_body is RigidBody3D:
		return
	var vel_relativa = (linear_velocity - other_body.linear_velocity).length()
	var energia_impacto = 0.5 * mass * vel_relativa * vel_relativa
	temperatura += energia_impacto * 0.1
	temperatura = clamp(temperatura, -50.0, 500.0)
	var restituicao: float
	match tipo:
		Tipo.ROCHA:     restituicao = 0.8
		Tipo.GAS_NOBRE: restituicao = 0.05
		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:  restituicao = 0.7
				Estado.LIQUIDO: restituicao = 0.2
				Estado.GAS:     restituicao = 0.05
	linear_velocity *= restituicao + 0.3
	
func _aplicar_agitacao_termica(_delta: float):
	if temperatura < 10.0:
		return

	# Velocidade cinética real — proporcional à raiz da temperatura
	var v_termica = sqrt(temperatura) * 0.08 / sqrt(mass)

	match tipo:
		Tipo.ROCHA:
			v_termica *= 0.2
		Tipo.GAS_NOBRE:
			v_termica *= 3.0
		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:  v_termica *= 0.3
				Estado.LIQUIDO: v_termica *= 1.0
				Estado.GAS:     v_termica *= 2.5

	# A temperatura adiciona velocidade aleatória à velocidade atual
	# Não substitui — soma, como agitação molecular real
	var direcao = Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	).normalized()

	linear_velocity += direcao * v_termica

	# Limita velocidade máxima para não explodir a simulação
	var v_max = 50.0 + sqrt(temperatura) * 0.5
	if linear_velocity.length() > v_max:
		linear_velocity = linear_velocity.normalized() * v_max
