extends DirectionalLight3D

var estrela: Node3D
var planeta: Node3D

func _ready():
	await get_tree().root.ready
	estrela = get_tree().root.find_child("Estrela", true, false)
	planeta = get_tree().root.find_child("Planeta", true, false)
	shadow_enabled = true
	directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	directional_shadow_max_distance = 200.0
	light_energy = 1.8

func _process(_delta):
	if not estrela or not planeta:
		return
	var direcao = (planeta.global_position - estrela.global_position).normalized()
	look_at(global_position + direcao, Vector3.UP)
	global_position = estrela.global_position
	light_color = estrela._temperature_to_color(estrela.surface_temperature)
	light_energy = clamp(estrela.surface_temperature / 3500.0, 0.8, 3.0)

# Calcula temperatura num ponto considerando ângulo de incidência solar
func get_temperature_solar_at(pos: Vector3, normal: Vector3) -> float:
	if not estrela:
		return 2.7
	var base_temp = estrela.get_temperature_at(pos)
	# Ângulo entre a normal da superfície e a direção da luz
	var dir_luz = (estrela.global_position - pos).normalized()
	var incidencia = max(0.0, normal.dot(dir_luz))
	# Lado iluminado recebe temperatura total
	# Lado noturno recebe só 15% — condução interna do planeta
	var fator = lerp(0.15, 1.0, incidencia)
	return base_temp * fator
