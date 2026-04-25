extends Node3D

@export var move_speed: float = 20.0
@export var mouse_sensitivity: float = 0.003
@export var zoom_speed: float = 2.0
@export var orbit_speed: float = 120.0

@onready var camera: Camera3D = $Camera3D

enum Modo { LIVRE, ORBITAL }
var modo: Modo = Modo.LIVRE

var mouse_captured: bool = false
var pitch: float = 0.0
var yaw: float = 0.0
var distancia_orbital: float = 25.0
var planeta: Node3D

var particula_selecionada: RigidBody3D = null
var hud_panel: Control = null
var timer_hover: float = 0.0

var seguir_sistema: bool = true
var velocidade_galatica: Vector3 = Vector3(0.5, 0.1, 0.2)

func _ready():
	await get_tree().root.ready
	planeta = get_tree().root.find_child("Planeta", true, false)
	if planeta:
		global_position = planeta.global_position + Vector3(0, 0, 25)
	_criar_hud()

func _input(event):
	# Clique direito — captura/solta mouse
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			if mouse_captured:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				mouse_captured = false
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				mouse_captured = true

	# Scroll — zoom
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if modo == Modo.ORBITAL:
				distancia_orbital = clamp(distancia_orbital - zoom_speed, 6.0, 100.0)
			else:
				_mover(camera.global_transform.basis.z * -zoom_speed)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if modo == Modo.ORBITAL:
				distancia_orbital = clamp(distancia_orbital + zoom_speed, 6.0, 100.0)
			else:
				_mover(camera.global_transform.basis.z * zoom_speed)

	# Mouse capturado — rotaciona
	if event is InputEventMouseMotion and mouse_captured:
		yaw -= event.relative.x * mouse_sensitivity
		pitch -= event.relative.y * mouse_sensitivity
		pitch = clamp(pitch, -1.5, 1.5)
		if modo == Modo.LIVRE:
			_aplicar_rotacao_livre()

	# Teclas
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_TAB:
				_alternar_modo()
			KEY_ESCAPE:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				mouse_captured = false
			KEY_PERIOD:
				Engine.time_scale = clamp(Engine.time_scale * 2.0, 0.125, 16.0)
				print("Tempo: ", Engine.time_scale, "x")
			KEY_COMMA:
				Engine.time_scale = clamp(Engine.time_scale * 0.5, 0.125, 16.0)
				print("Tempo: ", Engine.time_scale, "x")
			KEY_SPACE:
				Engine.time_scale = 0.0 if Engine.time_scale > 0 else 1.0
			KEY_T:
				_toggle_trilhas()
			KEY_EQUAL:
				if modo == Modo.ORBITAL:
					distancia_orbital = clamp(distancia_orbital - 2.0, 6.0, 100.0)
			KEY_MINUS:
				if modo == Modo.ORBITAL:
					distancia_orbital = clamp(distancia_orbital + 2.0, 6.0, 100.0)
			KEY_M:
				var minimap = get_tree().root.find_child("MinimapContainer", true, false)
				if minimap and minimap.has_method("toggle"):
					minimap.toggle()
					print("Minimapa: ", "ON" if minimap.ativo else "OFF")
			KEY_G:
				seguir_sistema = not seguir_sistema
				print("Seguir sistema galáctico: ", seguir_sistema)

func _process(delta):
	# Câmera acompanha o movimento galáctico
	if seguir_sistema:
		global_position += velocidade_galatica * delta
	
	# Movimento
	if modo == Modo.ORBITAL:
		_processar_orbital(delta)
	else:
		_processar_livre(delta)

	# HUD por hover — detecta partícula sob o mouse a cada 0.1s
	if not mouse_captured:
		timer_hover += delta
		if timer_hover >= 0.1:
			timer_hover = 0.0
			_detectar_hover()

	_atualizar_hud()

func _processar_livre(delta):
	var direcao = Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direcao -= camera.global_transform.basis.z
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direcao += camera.global_transform.basis.z
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direcao -= camera.global_transform.basis.x
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direcao += camera.global_transform.basis.x
	if Input.is_key_pressed(KEY_E):
		direcao += Vector3.UP
	if Input.is_key_pressed(KEY_Q):
		direcao += Vector3.DOWN
	if direcao.length() > 0:
		_mover(direcao.normalized() * move_speed * delta)

func _processar_orbital(delta):
	if not planeta:
		return
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		yaw += orbit_speed * delta * 0.01
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		yaw -= orbit_speed * delta * 0.01
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pitch -= orbit_speed * delta * 0.01
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pitch += orbit_speed * delta * 0.01
	pitch = clamp(pitch, -1.5, 1.5)

	var offset = Vector3(
		cos(pitch) * sin(yaw),
		sin(pitch),
		cos(pitch) * cos(yaw)
	) * distancia_orbital

	global_position = global_position.lerp(planeta.global_position + offset, 0.1)
	look_at(planeta.global_position, Vector3.UP)

func _alternar_modo():
	if modo == Modo.LIVRE:
		modo = Modo.ORBITAL
		if planeta:
			var offset = global_position - planeta.global_position
			distancia_orbital = offset.length()
			yaw = atan2(offset.x, offset.z)
			pitch = asin(clamp(offset.y / max(distancia_orbital, 0.1), -1.0, 1.0))
		print("Modo ORBITAL")
	else:
		modo = Modo.LIVRE
		_aplicar_rotacao_livre()
		print("Modo LIVRE")

func _mover(offset: Vector3):
	global_position += offset

func _aplicar_rotacao_livre():
	transform.basis = Basis()
	rotate_y(yaw)
	rotate_object_local(Vector3.RIGHT, pitch)

func _detectar_hover():
	var mouse_pos = get_viewport().get_mouse_position()
	var origem = camera.project_ray_origin(mouse_pos)
	var direcao = camera.project_ray_normal(mouse_pos)
	var destino = origem + direcao * 1000.0

	var espaco = get_viewport().world_3d.direct_space_state
	var query = PhysicsRayQueryParameters3D.create(origem, destino)
	query.collide_with_bodies = true
	query.collision_mask = 0xFFFFFFFF

	var planeta_node = get_tree().root.find_child("Planeta", true, false)
	var estrela_node = get_tree().root.find_child("Estrela", true, false)
	var exclusoes = []
	if planeta_node: exclusoes.append(planeta_node.get_rid())
	if estrela_node: exclusoes.append(estrela_node.get_rid())
	query.exclude = exclusoes

	var resultado = espaco.intersect_ray(query)
	if resultado and resultado.collider is RigidBody3D:
		var nova = resultado.collider
		# Desselecionada a anterior se for diferente
		if particula_selecionada and particula_selecionada != nova:
			if is_instance_valid(particula_selecionada) and particula_selecionada.has_method("desselecionar"):
				particula_selecionada.desselecionar()
		particula_selecionada = nova
		if particula_selecionada.has_method("selecionar"):
			particula_selecionada.selecionar()
		if hud_panel:
			hud_panel.visible = true

func _criar_hud():
	var canvas = get_tree().root.find_child("CanvasLayer", true, false)
	if not canvas:
		return

	hud_panel = PanelContainer.new()
	canvas.add_child(hud_panel)
	hud_panel.visible = false

	hud_panel.anchor_left = 1.0
	hud_panel.anchor_top = 1.0
	hud_panel.anchor_right = 1.0
	hud_panel.anchor_bottom = 1.0
	hud_panel.offset_left = -310.0
	hud_panel.offset_top = -230.0
	hud_panel.offset_right = -10.0
	hud_panel.offset_bottom = -10.0

	var vbox = VBoxContainer.new()
	hud_panel.add_child(vbox)

	# Header com título e botão fechar
	var header = HBoxContainer.new()
	vbox.add_child(header)

	var titulo = Label.new()
	titulo.name = "Titulo"
	titulo.text = "● Partícula"
	titulo.add_theme_font_size_override("font_size", 16)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titulo)

	var btn_fechar = Button.new()
	btn_fechar.text = "✕"
	btn_fechar.flat = true
	btn_fechar.pressed.connect(_fechar_hud)
	header.add_child(btn_fechar)

	vbox.add_child(HSeparator.new())
	for nome in ["Tipo", "Estado", "Massa", "Temperatura", "Velocidade", "Classificacao"]:
		var hbox = HBoxContainer.new()
		vbox.add_child(hbox)
		var label_nome = Label.new()
		label_nome.text = nome + ":"
		label_nome.custom_minimum_size = Vector2(120, 0)
		label_nome.add_theme_font_size_override("font_size", 13)
		hbox.add_child(label_nome)
		var label_valor = Label.new()
		label_valor.name = nome + "Valor"
		label_valor.add_theme_font_size_override("font_size", 13)
		hbox.add_child(label_valor)

func _fechar_hud():
	if particula_selecionada and is_instance_valid(particula_selecionada):
		if particula_selecionada.has_method("desselecionar"):
			particula_selecionada.desselecionar()
	particula_selecionada = null
	if hud_panel:
		hud_panel.visible = false

func _atualizar_hud():
	if not hud_panel or not hud_panel.visible:
		return

	# Partícula sumiu
	if not particula_selecionada or not is_instance_valid(particula_selecionada):
		var vbox = hud_panel.get_child(0)
		var titulo = vbox.find_child("Titulo", true, false)
		if titulo:
			titulo.text = "● Partícula — REMOVIDA ✕"
		_set_hud_valor(vbox, "Tipo", "—")
		_set_hud_valor(vbox, "Estado", "—")
		_set_hud_valor(vbox, "Massa", "—")
		_set_hud_valor(vbox, "Temperatura", "Partícula não existe mais")
		_set_hud_valor(vbox, "Velocidade", "—")
		_set_hud_valor(vbox, "Classificacao", "—")
		particula_selecionada = null
		return

	var p = particula_selecionada
	var vbox = hud_panel.get_child(0)

	var titulo = vbox.find_child("Titulo", true, false)
	if titulo:
		titulo.text = "● Partícula Selecionada"

	var tipos = ["Água", "Rocha", "Gás Nobre", "Hidrogênio", "Oxigênio", "CO₂"]
	_set_hud_valor(vbox, "Tipo", tipos[p.tipo] if p.tipo < tipos.size() else "?")

	var estados = ["Sólido ❄", "Líquido 💧", "Gás 💨"]
	_set_hud_valor(vbox, "Estado", estados[p.estado] if p.tipo == 0 else "—")

	_set_hud_valor(vbox, "Massa", "%.2f kg" % p.mass)

	var temp = p.temperatura
	var temp_str = "%.1f K" % temp
	if temp < 0: temp_str += " 🥶"
	elif temp < 100: temp_str += " 🌡"
	else: temp_str += " 🔥"
	_set_hud_valor(vbox, "Temperatura", temp_str)

	_set_hud_valor(vbox, "Velocidade", "%.2f m/s" % p.linear_velocity.length())

	var classificacoes = ["Partícula", "☄ Asteroide", "🪨 Planetoide", "🌑 Proto-lua"]
	_set_hud_valor(vbox, "Classificacao", classificacoes[p.classificacao] if p.classificacao < classificacoes.size() else "?")

func _set_hud_valor(vbox: Control, nome: String, valor: String):
	var node = vbox.find_child(nome + "Valor", true, false)
	if node:
		node.text = valor
		
func _toggle_trilhas():
	var universe = get_tree().root.find_child("Node3D", true, false)
	if not universe:
		return

	var todas = []
	for node in universe.get_children():
		if node is RigidBody3D and is_instance_valid(node):
			todas.append(node)

	if todas.size() == 0:
		return

	var estado_atual = todas[0].trilha_ativa
	var novo_estado = not estado_atual

	for p in todas:
		if not is_instance_valid(p):
			continue
		p.trilha_ativa = novo_estado
		p.posicoes_trilha.clear()
		if p.trilha:
			p.trilha.clear_surfaces()
		if not novo_estado and p.trilha_instance:
			p.trilha_instance.visible = false
		elif novo_estado and p.trilha_instance:
			p.trilha_instance.visible = true

	print("Trilhas: ", "ON" if novo_estado else "OFF")
