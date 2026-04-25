extends Node

@export var altura_visao: float = 120.0

var minimap_camera: Camera3D
var planeta: Node3D
var container: SubViewportContainer
var ativo: bool = true

var expandido: bool = false
var container_expandido: SubViewportContainer = null
var viewport_expandida: SubViewport = null

func _ready():
	await get_tree().root.ready
	planeta = get_tree().root.find_child("Planeta", true, false)
	container = get_tree().root.find_child("MinimapContainer", true, false)
	minimap_camera = get_tree().root.find_child("MinimapCamera", true, false)

	if not container or not minimap_camera:
		print("ERRO: Minimapa não encontrado")
		return

	container.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	container.offset_left = -210.0
	container.offset_top = -210.0
	container.offset_right = -10.0
	container.offset_bottom = -10.0
	container.stretch = true
	
	

	var viewport = get_tree().root.find_child("MinimapViewport", true, false)
	if viewport:
		viewport.size = Vector2(200, 200)
		viewport.transparent_bg = false
		viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS

	minimap_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	minimap_camera.size = altura_visao
	minimap_camera.position = Vector3(0, 200, 0)
	minimap_camera.rotation_degrees = Vector3(-90, 0, 0)
	minimap_camera.far = 1000.0
	minimap_camera.current = true
	
	# Borda visual para delimitar
	var panel = PanelContainer.new()
	container.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	
	# Borda — usa ColorRect como frame ao redor
	var borda = ColorRect.new()
	container.add_child(borda)
	borda.set_anchors_preset(Control.PRESET_FULL_RECT)
	borda.color = Color(0, 0, 0, 0)
	borda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# Cria borda com 4 retângulos nas bordas
	var espessura = 2
	var cor_borda = Color(0.3, 0.7, 1.0, 1.0)
	
	for lado in ["top", "bottom", "left", "right"]:
		var linha = ColorRect.new()
		container.add_child(linha)
		linha.color = cor_borda
		linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match lado:
			"top":
				linha.set_anchors_preset(Control.PRESET_TOP_WIDE)
				linha.custom_minimum_size = Vector2(0, espessura)
				linha.size = Vector2(200, espessura)
				linha.position = Vector2(0, 0)
			"bottom":
				linha.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
				linha.custom_minimum_size = Vector2(0, espessura)
				linha.size = Vector2(200, espessura)
				linha.position = Vector2(0, 200 - espessura)
			"left":
				linha.set_anchors_preset(Control.PRESET_LEFT_WIDE)
				linha.custom_minimum_size = Vector2(espessura, 0)
				linha.size = Vector2(espessura, 200)
				linha.position = Vector2(0, 0)
			"right":
				linha.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
				linha.custom_minimum_size = Vector2(espessura, 0)
				linha.size = Vector2(espessura, 200)
				linha.position = Vector2(200 - espessura, 0)

	
	# Label título
	var label = Label.new()
	label.text = "Vista Geral"
	label.add_theme_font_size_override("font_size", 10)
	label.modulate = Color(0.5, 0.8, 1.0)
	label.position = Vector2(6, 2)
	container.add_child(label)

	print("Minimapa iniciado! Tamanho: ", container.size)

func _process(_delta):
	if not minimap_camera:
		return
	var estrela = get_tree().root.find_child("Estrela", true, false)
	var centro = Vector3.ZERO
	if estrela and planeta:
		centro = (estrela.global_position + planeta.global_position) / 2.0
	elif planeta:
		centro = planeta.global_position
	
	if ativo:
		minimap_camera.position = Vector3(centro.x, 200, centro.z)
	
	# Atualiza câmera expandida também
	if expandido and viewport_expandida:
		var cam = viewport_expandida.get_child(0) if viewport_expandida.get_child_count() > 0 else null
		if cam and cam is Camera3D:
			cam.position = Vector3(centro.x, 200, centro.z)

func toggle():
	ativo = not ativo
	if container:
		container.visible = ativo

func _input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not expandido and container and container.get_global_rect().has_point(event.position):
			_expandir()
		
func _expandir():
	expandido = true
	var canvas = get_tree().root.find_child("CanvasLayer", true, false)
	if not canvas:
		return
	
	# Container expandido — modal sobreposto
	container_expandido = SubViewportContainer.new()
	canvas.add_child(container_expandido)
	container_expandido.stretch = true
	container_expandido.set_anchors_preset(Control.PRESET_CENTER)
	container_expandido.size = Vector2(600, 600)
	container_expandido.position = Vector2(-300, -300)
	container_expandido.anchor_left = 0.5
	container_expandido.anchor_top = 0.5
	container_expandido.anchor_right = 0.5
	container_expandido.anchor_bottom = 0.5
	container_expandido.offset_left = -300.0
	container_expandido.offset_top = -300.0
	container_expandido.offset_right = 300.0
	container_expandido.offset_bottom = 300.0

	# Viewport própria
	viewport_expandida = SubViewport.new()
	viewport_expandida.size = Vector2(600, 600)
	viewport_expandida.transparent_bg = false
	viewport_expandida.own_world_3d = false
	viewport_expandida.world_3d = get_viewport().world_3d
	container_expandido.add_child(viewport_expandida)

	# Câmera na viewport expandida
	var cam_exp = Camera3D.new()
	viewport_expandida.add_child(cam_exp)
	cam_exp.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam_exp.size = altura_visao * 0.8
	cam_exp.rotation_degrees = Vector3(-90, 0, 0)
	cam_exp.far = 1000.0
	cam_exp.current = true
	if planeta:
		var estrela = get_tree().root.find_child("Estrela", true, false)
		var centro = planeta.global_position
		if estrela:
			centro = (estrela.global_position + planeta.global_position) / 2.0
		cam_exp.position = Vector3(centro.x, 200, centro.z)

	# Borda do modal
	_adicionar_borda(container_expandido, 600, Color(0.3, 0.7, 1.0, 1.0), 3)

	# Título
	var titulo = Label.new()
	titulo.text = "Sistema Solar — Vista Geral"
	titulo.add_theme_font_size_override("font_size", 14)
	titulo.modulate = Color(0.5, 0.8, 1.0)
	titulo.position = Vector2(10, 6)
	container_expandido.add_child(titulo)

	# Botão fechar
	var btn = Button.new()
	btn.text = "✕"
	btn.flat = false
	btn.size = Vector2(30, 30)
	btn.position = Vector2(566, 4)
	btn.pressed.connect(_fechar_expandido)
	container_expandido.add_child(btn)

func _fechar_expandido():
	expandido = false
	if container_expandido:
		container_expandido.queue_free()
		container_expandido = null
		viewport_expandida = null

func _adicionar_borda(node: Control, tamanho: int, cor: Color, espessura: int):
	for lado in ["top", "bottom", "left", "right"]:
		var linha = ColorRect.new()
		node.add_child(linha)
		linha.color = cor
		linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match lado:
			"top":
				linha.size = Vector2(tamanho, espessura)
				linha.position = Vector2(0, 0)
			"bottom":
				linha.size = Vector2(tamanho, espessura)
				linha.position = Vector2(0, tamanho - espessura)
			"left":
				linha.size = Vector2(espessura, tamanho)
				linha.position = Vector2(0, 0)
			"right":
				linha.size = Vector2(espessura, tamanho)
				linha.position = Vector2(tamanho - espessura, 0)
