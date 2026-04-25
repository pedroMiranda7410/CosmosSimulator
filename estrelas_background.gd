extends MeshInstance3D

@export var quantidade: int = 2000
@export var raio: float = 500.0

func _ready():
	_gerar_estrelas()

func _gerar_estrelas():
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_POINTS)

	for i in range(quantidade):
		# Distribuição uniforme na esfera — método de Marsaglia
		var theta = randf() * TAU
		var phi = acos(2.0 * randf() - 1.0)
		var pos = Vector3(
			raio * sin(phi) * cos(theta),
			raio * sin(phi) * sin(theta),
			raio * cos(phi)
		)

		# Cor variada — estrelas têm temperaturas diferentes
		var tipo_estrela = randf()
		var cor: Color
		if tipo_estrela < 0.1:
			cor = Color(0.6, 0.7, 1.0)      # azul — estrela jovem quente
		elif tipo_estrela < 0.3:
			cor = Color(1.0, 1.0, 1.0)      # branca
		elif tipo_estrela < 0.6:
			cor = Color(1.0, 0.95, 0.8)     # amarela — tipo Sol
		elif tipo_estrela < 0.8:
			cor = Color(1.0, 0.7, 0.3)      # laranja
		else:
			cor = Color(1.0, 0.3, 0.2)      # vermelha — gigante vermelha

		# Brilho variado
		cor *= randf_range(0.4, 1.0)
		surface.set_color(cor)
		surface.add_vertex(pos)

	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.use_point_size = true
	mat.point_size = randf_range(1.0, 3.0)

	mesh = surface.commit()
	mesh.surface_set_material(0, mat)
