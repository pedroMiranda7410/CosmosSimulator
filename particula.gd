extends RigidBody3D

enum Tipo { AGUA, ROCHA, GAS_NOBRE, HIDROGENIO, OXIGENIO, CO2, LIPIDIO }
enum Estado { SOLIDO, LIQUIDO, GAS }

@export var tipo: Tipo = Tipo.AGUA
@export var mass_value: float = 1.0
@export var distancia_maxima: float = 120.0

enum Classificacao { PARTICULA, ASTEROIDE, PLANETOIDE, PROTO_LUA }
var classificacao: Classificacao = Classificacao.PARTICULA
var classificacao_anterior: Classificacao = Classificacao.PARTICULA
var estado: Estado = Estado.LIQUIDO
var estado_anterior: Estado = Estado.LIQUIDO
var temperatura: float = 20.0
var planeta: Node3D
var mesh_instance: MeshInstance3D
var material: StandardMaterial3D
var label_3d: Label3D = null
var material_borda: StandardMaterial3D = null
var mesh_borda: MeshInstance3D = null
var selecionada: bool = false
var mesh_selecao: MeshInstance3D = null
var material_selecao: StandardMaterial3D = null

# Membrana 
var orientacao: Vector3 = Vector3.UP
var mesh_cabeca: MeshInstance3D = null
var mesh_cauda: MeshInstance3D = null

# Trilha Orbita
var trilha: ImmediateMesh = null
var trilha_instance: MeshInstance3D = null
var trilha_material: StandardMaterial3D = null
var posicoes_trilha: Array = []
const MAX_PONTOS_TRILHA: int = 80
var trilha_ativa: bool = true

const VELOCIDADE_AGREGACAO: float = 3.0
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
var estrela: Node3D
var na_superficie: bool = false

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
	estrela = get_tree().root.find_child("Estrela", true, false)
	_configurar_tipo()
	_atualizar_mesh()
	_atualizar_visual(1.0)
	_criar_trilha()
	
	if tipo == Tipo.LIPIDIO:
		_criar_visual_lipidio()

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
		Tipo.HIDROGENIO:
			mass = 0.1
			temperatura = 50.0
			estado = Estado.GAS
		Tipo.OXIGENIO:
			mass = 0.3
			temperatura = 50.0
			estado = Estado.GAS
		Tipo.CO2:
			mass = 0.5
			temperatura = 100.0
			estado = Estado.GAS
		Tipo.LIPIDIO:
			mass = 0.8
			temperatura = 30.0
			estado = Estado.LIQUIDO
			# Orientação aleatória inicial
			orientacao = Vector3(
				randf_range(-1.0, 1.0),
				randf_range(-1.0, 1.0),
				randf_range(-1.0, 1.0)
			).normalized()

func _physics_process(delta):
	if not na_superficie:
		if global_position.length() > distancia_maxima:
			_remover()
			return
	if global_position.length() > distancia_maxima:
		_remover()
		return
	if planeta and estrela:
		var temp_ambiente = _calcular_temperatura_real()
		_trocar_calor(temp_ambiente, delta)
	elif planeta:
		var temp_ambiente = planeta.get_temperature_at(global_position)
		_trocar_calor(temp_ambiente, delta)
	
	if tipo == Tipo.LIPIDIO:
		_atualizar_lipidio(delta)
	_atualizar_estado()
	_atualizar_visual(delta)
	_atualizar_visibilidade_luz()
	_aplicar_agitacao_termica(delta)
	_aplicar_comportamento(delta)
	_atualizar_trilha()
	
	# Atualiza label com massa atual
	if label_3d and classificacao != Classificacao.PARTICULA:
		var nome = ""
		match classificacao:
			Classificacao.ASTEROIDE:  nome = "☄ Asteroide"
			Classificacao.PLANETOIDE: nome = "🪨 Planetoide"
			Classificacao.PROTO_LUA:  nome = "🌑 Proto-lua"
		label_3d.text = nome + "\n%.1f kg" % mass
		
	# Pulso da borda de seleção
	if selecionada and mesh_selecao and material_selecao:
		var pulso = (sin(Time.get_ticks_msec() * 0.005) + 1.0) * 0.5
		material_selecao.albedo_color = Color(0.2, 0.8, 1.0, 0.15 + pulso * 0.25)
		material_selecao.emission_energy_multiplier = 0.8 + pulso * 1.2
		# Tamanho da borda baseado na escala atual
		var sphere = SphereMesh.new()
		var raio = escala_atual.x * 0.6
		sphere.radius = raio
		sphere.height = raio * 2.0
		mesh_selecao.mesh = sphere

func _remover():
	_remover_trilha()
	var universe = get_tree().root.find_child("Node3D", true, false)
	if universe and universe.has_method("_particula_removida"):
		universe._particula_removida()
	queue_free()
	
func _calcular_temperatura_real() -> float:
	if not estrela:
		return 2.7
	var base_temp = estrela.get_temperature_at(global_position)
	# Normal da partícula = direção do planeta para a partícula
	var normal = (global_position - planeta.global_position).normalized()
	var dir_luz = (estrela.global_position - global_position).normalized()
	var incidencia = max(0.0, normal.dot(dir_luz))
	# Lado iluminado = temperatura total
	# Lado noturno = 15% (condução e radiação infravermelha)
	return base_temp * lerp(0.15, 1.0, incidencia)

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
			# Rocha — esfera low-poly (irregular)
			var sphere = SphereMesh.new()
			sphere.radius = 0.6
			sphere.height = 1.2
			sphere.radial_segments = 5   # poucos segmentos = irregular
			sphere.rings = 3
			mesh_instance.mesh = sphere
			material.roughness = 1.0
			material.metallic = 0.0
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
			material.roughness = 0.0
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.25
				collision.shape = s
			return

		Tipo.LIPIDIO:
			if not mesh_cabeca:
				_criar_visual_lipidio()
			return

		Tipo.HIDROGENIO, Tipo.OXIGENIO, Tipo.CO2:
			var sphere = SphereMesh.new()
			sphere.radius = 0.2
			sphere.height = 0.4
			mesh_instance.mesh = sphere
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.2
				collision.shape = s
			return

	# ÁGUA — forma muda completamente com o estado
	match estado:
		Estado.SOLIDO:
			# Gelo — cristal hexagonal (aproximado com cilindro achatado)
			var hex = CylinderMesh.new()
			hex.top_radius = 0.55
			hex.bottom_radius = 0.55
			hex.height = 0.35
			hex.radial_segments = 6   # hexágono!
			mesh_instance.mesh = hex
			material.roughness = 0.1
			material.metallic = 0.3
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.5
				collision.shape = s

		Estado.LIQUIDO:
			# Água — esfera suave e brilhante
			var sphere = SphereMesh.new()
			sphere.radius = 0.4
			sphere.height = 0.8
			sphere.radial_segments = 16  # muitos segmentos = suave
			sphere.rings = 8
			mesh_instance.mesh = sphere
			material.roughness = 0.0
			material.metallic = 0.1
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.4
				collision.shape = s

		Estado.GAS:
			# Vapor — esfera grande e difusa
			var sphere = SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 8
			mesh_instance.mesh = sphere
			material.roughness = 0.0
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if collision:
				var s = SphereShape3D.new()
				s.radius = 0.3
				collision.shape = s

func _atualizar_visual(delta: float):
	var cor_alvo: Color
	var emissao_alvo: Color
	var energia_alvo: float
	var escala_alvo: Vector3 = Vector3.ONE
	var t_norm = clamp(temperatura / 150.0, 0.0, 1.0)

	match tipo:
		Tipo.HIDROGENIO:
			# Hidrogênio — rosa/vermelho translúcido
			cor_alvo = Color(1.0, 0.4, 0.6, 0.6)
			emissao_alvo = Color(0.8, 0.2, 0.4)
			energia_alvo = 0.8
			escala_alvo = Vector3.ONE * 0.6
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		Tipo.OXIGENIO:
			# Oxigênio — azul claro translúcido
			cor_alvo = Color(0.4, 0.7, 1.0, 0.6)
			emissao_alvo = Color(0.2, 0.5, 0.9)
			energia_alvo = 0.7
			escala_alvo = Vector3.ONE * 0.7
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

		Tipo.CO2:
			# CO₂ — cinza translúcido
			cor_alvo = Color(0.7, 0.7, 0.7, 0.5)
			emissao_alvo = Color(0.3, 0.3, 0.3)
			energia_alvo = 0.3
			escala_alvo = Vector3.ONE * 0.8
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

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
		Tipo.LIPIDIO:
			cor_alvo = Color(0.5, 0.3, 0.8)
			emissao_alvo = Color(0.3, 0.1, 0.6)
			energia_alvo = 0.6
			escala_alvo = Vector3.ONE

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
	
	# Verifica reação química primeiro
	_verificar_reacao(other_body)
	
	var vel_relativa = (linear_velocity - other_body.linear_velocity).length()
	var energia_impacto = 0.5 * mass * vel_relativa * vel_relativa
	temperatura += energia_impacto * 0.1
	temperatura = clamp(temperatura, -50.0, 500.0)

	if vel_relativa < VELOCIDADE_AGREGACAO and other_body.has_method("absorver"):
		var pode_agregar = false
		if tipo == other_body.tipo:
			pode_agregar = true
		if pode_agregar and mass >= other_body.mass:
			absorver(other_body)
			return

	var restituicao: float
	match tipo:
		Tipo.ROCHA:     restituicao = 0.7
		Tipo.GAS_NOBRE: restituicao = 0.05
		Tipo.HIDROGENIO: restituicao = 0.1
		Tipo.OXIGENIO:  restituicao = 0.1
		Tipo.CO2:       restituicao = 0.05
		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:  restituicao = 0.6
				Estado.LIQUIDO: restituicao = 0.2
				Estado.GAS:     restituicao = 0.05
	linear_velocity *= restituicao + 0.2

func absorver(other: RigidBody3D):
	if not is_instance_valid(other):
		return

	var momento_total = linear_velocity * mass + other.linear_velocity * other.mass
	var massa_total = mass + other.mass
	linear_velocity = momento_total / massa_total
	mass = massa_total
	mass_value = massa_total

	#var novo_raio = 0.5 * pow(massa_total, 0.333)
	#novo_raio = clamp(novo_raio, 0.3, 8.0)
	#escala_atual = Vector3.ONE * (novo_raio / 0.5)
	
	# Escala mais agressiva — visualmente impactante
	var novo_raio = 0.4 * pow(massa_total, 0.5)
	novo_raio = clamp(novo_raio, 0.3, 10.0)
	escala_atual = Vector3.ONE * (novo_raio / 0.5)

	if other.get("temperatura") != null:
		temperatura = (temperatura * (mass - other.mass) + other.temperatura * other.mass) / mass

	cor_atual = Color(1.0, 1.0, 1.0)
	other.queue_free()

	var collision = get_node_or_null("CollisionShape3D")
	if collision and collision.shape is SphereShape3D:
		collision.shape.radius = novo_raio

	# Avisa o universo que uma vaga abriu
	var universe = get_tree().root.find_child("Node3D", true, false)
	if universe and universe.has_method("_particula_removida"):
		universe._particula_removida()

	_atualizar_classificacao()

func _aplicar_agitacao_termica(_delta: float):
	# No vácuo partículas não zigzagueiam
	# Temperatura só afeta velocidade inicial — não trajetória contínua
	# Agitação só ocorre quando há atmosfera densa (muitas colisões)
	
	# Verifica densidade local — quantas partículas estão próximas
	var espaco = get_world_3d().direct_space_state
	var query = PhysicsShapeQueryParameters3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 3.0
	query.shape = sphere
	query.transform = global_transform
	query.collision_mask = 0xFFFFFFFF
	var vizinhos = espaco.intersect_shape(query, 8)
	
	# Só aplica agitação se houver vizinhos próximos — simula pressão
	var densidade = vizinhos.size()
	if densidade < 2:
		return  # Vácuo — sem agitação
	
	# Em região densa — agitação proporcional à temperatura e densidade
	var v_termica = sqrt(max(temperatura, 0.0)) * 0.02 / sqrt(mass)
	v_termica *= min(densidade, 6) / 6.0  # mais vizinhos = mais agitação
	
	match tipo:
		Tipo.ROCHA:      v_termica *= 0.1
		Tipo.GAS_NOBRE:  v_termica *= 2.0
		Tipo.HIDROGENIO: v_termica *= 3.0
		Tipo.OXIGENIO:   v_termica *= 2.0
		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:  v_termica *= 0.2
				Estado.LIQUIDO: v_termica *= 1.0
				Estado.GAS:     v_termica *= 2.5

	var direcao = Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	).normalized()
	linear_velocity += direcao * v_termica
	
	# Limita velocidade máxima
	var dist = global_position.length()
	var v_escape = sqrt(2.0 * 2.0 * 1000.0 / max(dist, 1.0))
	var v_max = v_escape * 0.9
	if tipo == Tipo.GAS_NOBRE or tipo == Tipo.HIDROGENIO:
		v_max = v_escape * 1.2
	if linear_velocity.length() > v_max:
		linear_velocity = linear_velocity.normalized() * v_max

func _atualizar_classificacao():
	classificacao_anterior = classificacao
	if mass < 8.0:
		classificacao = Classificacao.PARTICULA
	elif mass < 20.0:
		classificacao = Classificacao.ASTEROIDE
	elif mass < 50.0:
		classificacao = Classificacao.PLANETOIDE
	else:
		classificacao = Classificacao.PROTO_LUA
	if classificacao != classificacao_anterior:
		_on_classificacao_mudou()

func _on_classificacao_mudou():
	match classificacao:
		Classificacao.PARTICULA:
			_remover_label()

		Classificacao.ASTEROIDE:
			print("Asteroide formado! Massa: ", mass)
			cor_atual = Color(0.4, 0.35, 0.3)
			_criar_label("☄ Asteroide\n%.1f kg" % mass)
			label_3d.modulate = Color(0.8, 0.8, 0.8)

		Classificacao.PLANETOIDE:
			print("Planetoide formado! Massa: ", mass)
			cor_atual = Color(0.55, 0.3, 0.2)
			material.emission_enabled = true
			material.emission = Color(0.3, 0.1, 0.0)
			material.emission_energy_multiplier = 0.4
			_criar_label("🪨 Planetoide\n%.1f kg" % mass)
			label_3d.modulate = Color(1.0, 0.6, 0.3)

		Classificacao.PROTO_LUA:
			print("Proto-lua formada! Massa: ", mass)
			cor_atual = Color(0.6, 0.5, 0.4)
			material.emission = Color(0.5, 0.2, 0.05)
			material.emission_energy_multiplier = 1.0
			_criar_label("🌑 Proto-lua\n%.1f kg" % mass)
			label_3d.modulate = Color(1.0, 0.9, 0.6)
			_ativar_gravidade_propria()

func _ativar_gravidade_propria():
	# Adiciona ao grupo de corpos gravitacionais
	add_to_group("corpos_gravitacionais")
	print("Proto-lua com gravidade própria ativa!")
	
func _verificar_reacao(other: RigidBody3D):
	if not other.has_method("get") or other.get("tipo") == null:
		return
	
	var outro_tipo = other.tipo
	var vel_relativa = (linear_velocity - other.linear_velocity).length()
	
	# Reações só ocorrem em velocidade moderada
	# Muito rápido = colisão destrutiva
	# Muito lento = sem energia para reagir
	if vel_relativa < 1.0 or vel_relativa > 15.0:
		return
	
	# H + H + O → H₂O
	# Simplificado: H colide com O na temperatura certa → vira água
	if tipo == Tipo.HIDROGENIO and outro_tipo == Tipo.OXIGENIO:
		if temperatura > 50.0 and temperatura < 500.0:
			_reagir_para_agua(other)
			return
	if tipo == Tipo.OXIGENIO and outro_tipo == Tipo.HIDROGENIO:
		if temperatura > 50.0 and temperatura < 500.0:
			other._reagir_para_agua(self)
			return

	# C + O → CO₂ quando muito quente
	if tipo == Tipo.ROCHA and outro_tipo == Tipo.OXIGENIO:
		if temperatura > 300.0:
			_reagir_para_co2(other)
			return

func _reagir_para_agua(other: RigidBody3D):
	if not is_instance_valid(other):
		return
	# Conserva momento
	var momento = linear_velocity * mass + other.linear_velocity * other.mass
	var massa_total = mass + other.mass
	
	# Transforma em água
	tipo = Tipo.AGUA
	mass = massa_total
	linear_velocity = momento / massa_total
	temperatura = 100.0  # reação exotérmica — libera calor
	
	# Flash amarelo — reação química
	cor_atual = Color(1.0, 1.0, 0.0)
	print("Reação: H + O → H₂O!")
	other.queue_free()
	
	var universe = get_tree().root.find_child("Node3D", true, false)
	if universe and universe.has_method("_particula_removida"):
		universe._particula_removida()
	
	_configurar_tipo()
	_atualizar_mesh()

func _reagir_para_co2(other: RigidBody3D):
	if not is_instance_valid(other):
		return
	var momento = linear_velocity * mass + other.linear_velocity * other.mass
	var massa_total = mass + other.mass
	
	tipo = Tipo.CO2
	mass = massa_total
	linear_velocity = momento / massa_total
	temperatura = 200.0
	
	cor_atual = Color(0.8, 0.8, 0.8)
	print("Reação: C + O → CO₂!")
	other.queue_free()
	
	var universe = get_tree().root.find_child("Node3D", true, false)
	if universe and universe.has_method("_particula_removida"):
		universe._particula_removida()

func _criar_label(texto: String):
	if label_3d:
		label_3d.queue_free()
	label_3d = Label3D.new()
	add_child(label_3d)
	label_3d.text = texto
	label_3d.position = Vector3(0, 1.5, 0)
	label_3d.font_size = 32
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label_3d.no_depth_test = true
	label_3d.modulate = Color(1.0, 1.0, 1.0, 1.0)

func _remover_label():
	if label_3d:
		label_3d.queue_free()
		label_3d = null


func _criar_borda():
	if mesh_borda:
		return
	mesh_borda = MeshInstance3D.new()
	add_child(mesh_borda)
	var sphere = SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 1.4
	mesh_borda.mesh = sphere
	material_borda = StandardMaterial3D.new()
	material_borda.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_borda.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_borda.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	material_borda.cull_mode = BaseMaterial3D.CULL_FRONT
	mesh_borda.material_override = material_borda

func _remover_borda():
	if mesh_borda:
		mesh_borda.queue_free()
		mesh_borda = null
		material_borda = null

func _atualizar_visibilidade_luz():
	if not estrela:
		material.albedo_color = cor_atual
		return

	# Direção da luz chegando na partícula
	var dir_luz = (estrela.global_position - global_position).normalized()
	
	# Distância da estrela — lei do inverso do quadrado
	var dist = global_position.distance_to(estrela.global_position)
	var fator_distancia = clamp(1.0 - (dist / 150.0), 0.05, 1.0)

	# Fator de luz simples — está a estrela visível daqui?
	# Usa apenas a distância e não a normal (partículas são pequenas)
	var fator_luz = fator_distancia

	# Aplica ao material
	var cor_iluminada = Color(
		cor_atual.r * fator_luz,
		cor_atual.g * fator_luz,
		cor_atual.b * fator_luz,
		cor_atual.a
	)
	material.albedo_color = cor_iluminada

	# Borda só para transformados E somente se muito escuro
	if classificacao != Classificacao.PARTICULA:
		if fator_luz < 0.15:
			if not mesh_borda:
				_criar_borda()
			var raio_borda = escala_atual.x * 0.55
			var sphere = SphereMesh.new()
			sphere.radius = raio_borda
			sphere.height = raio_borda * 2.0
			mesh_borda.mesh = sphere
			material_borda.albedo_color = Color(0.2, 0.4, 0.8, 0.5)
			material_borda.emission_enabled = true
			material_borda.emission = Color(0.1, 0.2, 0.5)
			material_borda.emission_energy_multiplier = 0.4
			if label_3d:
				label_3d.modulate.a = 0.4
		else:
			_remover_borda()
			if label_3d:
				label_3d.modulate.a = 1.0

func selecionar():
	selecionada = true
	if mesh_selecao:
		return
	mesh_selecao = MeshInstance3D.new()
	add_child(mesh_selecao)
	var sphere = SphereMesh.new()
	sphere.radius = 0.8
	sphere.height = 1.6
	mesh_selecao.mesh = sphere
	material_selecao = StandardMaterial3D.new()
	material_selecao.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_selecao.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_selecao.albedo_color = Color(0.2, 0.8, 1.0, 0.25)
	material_selecao.emission_enabled = true
	material_selecao.emission = Color(0.2, 0.8, 1.0)
	material_selecao.emission_energy_multiplier = 1.5
	material_selecao.cull_mode = BaseMaterial3D.CULL_FRONT
	mesh_selecao.material_override = material_selecao

func desselecionar():
	selecionada = false
	if mesh_selecao:
		mesh_selecao.queue_free()
		mesh_selecao = null
		material_selecao = null


# Metodos para Trilha Orbita
func _criar_trilha():
	trilha_instance = MeshInstance3D.new()
	get_parent().add_child(trilha_instance)
	trilha = ImmediateMesh.new()
	trilha_instance.mesh = trilha
	trilha_material = StandardMaterial3D.new()
	trilha_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trilha_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trilha_material.vertex_color_use_as_albedo = true
	trilha_instance.material_override = trilha_material

func _atualizar_trilha():
	if not trilha_ativa or not trilha_instance:
		return

	posicoes_trilha.append(global_position)
	if posicoes_trilha.size() > MAX_PONTOS_TRILHA:
		posicoes_trilha.pop_front()

	if posicoes_trilha.size() < 2:
		return

	# Cor base da trilha por tipo
	var cor_base: Color
	match tipo:
		Tipo.AGUA:
			match estado:
				Estado.SOLIDO:  cor_base = Color(0.7, 0.9, 1.0)
				Estado.LIQUIDO: cor_base = Color(0.0, 0.4, 1.0)
				Estado.GAS:     cor_base = Color(0.8, 0.9, 1.0)
		Tipo.ROCHA:     cor_base = Color(0.5, 0.4, 0.3)
		Tipo.GAS_NOBRE: cor_base = Color(0.3, 1.0, 0.6)
		Tipo.HIDROGENIO: cor_base = Color(1.0, 0.4, 0.6)
		Tipo.OXIGENIO:   cor_base = Color(0.4, 0.7, 1.0)
		Tipo.CO2:        cor_base = Color(0.7, 0.7, 0.7)
		_: cor_base = Color(1.0, 1.0, 1.0)

	# Corpo transformado tem trilha mais brilhante
	if classificacao != Classificacao.PARTICULA:
		cor_base = cor_base.lightened(0.3)

	trilha.clear_surfaces()
	trilha.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)

	for i in range(posicoes_trilha.size()):
		# Fade — começa transparente, termina opaco
		var alpha = float(i) / float(posicoes_trilha.size() - 1)
		alpha = pow(alpha, 2.0)
		var cor = Color(cor_base.r, cor_base.g, cor_base.b, alpha * 0.7)
		trilha.surface_set_color(cor)
		trilha.surface_add_vertex(posicoes_trilha[i])

	trilha.surface_end()

func _remover_trilha():
	if trilha_instance:
		trilha_instance.queue_free()
		trilha_instance = null
		trilha = null

func _criar_visual_lipidio():
	if mesh_cabeca:
		return
	
	# Cabeça — esfera azul (hidrofílica)
	mesh_cabeca = MeshInstance3D.new()
	add_child(mesh_cabeca)
	var sphere_cab = SphereMesh.new()
	sphere_cab.radius = 0.3
	sphere_cab.height = 0.6
	mesh_cabeca.mesh = sphere_cab
	var mat_cab = StandardMaterial3D.new()
	mat_cab.albedo_color = Color(0.2, 0.5, 1.0)
	mat_cab.emission_enabled = true
	mat_cab.emission = Color(0.1, 0.3, 0.8)
	mat_cab.emission_energy_multiplier = 0.8
	mesh_cabeca.material_override = mat_cab

	# Cauda — cilindro laranja (hidrofóbica)
	mesh_cauda = MeshInstance3D.new()
	add_child(mesh_cauda)
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.1
	cyl.height = 0.8
	mesh_cauda.mesh = cyl
	var mat_cau = StandardMaterial3D.new()
	mat_cau.albedo_color = Color(1.0, 0.5, 0.1)
	mat_cau.emission_enabled = true
	mat_cau.emission = Color(0.8, 0.3, 0.0)
	mat_cau.emission_energy_multiplier = 0.5
	mesh_cauda.material_override = mat_cau

	# Esconde mesh principal
	mesh_instance.visible = false
	
func _atualizar_lipidio(delta: float):
	if not mesh_cabeca or not mesh_cauda:
		_criar_visual_lipidio()
		return

	# Posiciona cabeça e cauda baseado na orientação
	mesh_cabeca.position = orientacao * 0.5
	mesh_cauda.position = -orientacao * 0.5

	# Rotaciona o cilindro para apontar na direção certa
	mesh_cauda.look_at(global_position + orientacao, Vector3.UP)
	mesh_cauda.rotation_degrees.x += 90

	# Busca vizinhos para aplicar forças de membrana
	var espaco = get_world_3d().direct_space_state
	var query = PhysicsShapeQueryParameters3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 4.0
	query.shape = sphere
	query.transform = global_transform
	query.collision_mask = 0xFFFFFFFF
	var vizinhos = espaco.intersect_shape(query, 12)

	var forca_total = Vector3.ZERO
	var torque_total = Vector3.ZERO

	for v in vizinhos:
		var outro = v.collider
		if outro == self or not outro is RigidBody3D:
			continue

		var dir = (outro.global_position - global_position)
		var dist = dir.length()
		if dist < 0.1:
			continue
		dir = dir.normalized()

		if outro.get("tipo") == Tipo.LIPIDIO:
			# Outro lipídio — alinha orientações
			var outro_orient = outro.get("orientacao") if outro.get("orientacao") != null else Vector3.UP
			
			# Cabeça com cabeça — atrai se orientadas igual
			var alinhamento = orientacao.dot(outro_orient)
			
			if alinhamento > 0.3:
				# Bem alinhados — atrai lateralmente, forma camada
				var forca = dir * (2.0 / (dist * dist))
				forca_total += forca * 0.8
				# Alinha orientação gradualmente
				orientacao = orientacao.lerp(outro_orient, 0.01 * delta * 60.0).normalized()
			else:
				# Mal alinhados — repele levemente
				forca_total -= dir * (0.5 / (dist * dist))

		elif outro.get("tipo") == Tipo.AGUA:
			# Água atrai cabeça — empurra cabeça para a água
			var pos_cabeca = global_position + orientacao * 0.5
			var dir_agua = (outro.global_position - pos_cabeca).normalized()
			# Rotaciona orientação para cabeça apontar para a água
			orientacao = orientacao.lerp(dir_agua, 0.005 * delta * 60.0).normalized()

	# Aplica força de membrana
	if forca_total.length() > 0.01:
		apply_central_force(forca_total * delta * 60.0)

	# Mantém orientação normalizada
	orientacao = orientacao.normalized()
