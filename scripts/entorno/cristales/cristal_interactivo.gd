extends Node3D
class_name CristalInteractivo

## Radio adicional de detección para resonar cuando el aura del Fantasma se expande.
@export var radio_interaccion: float = 2.0

## Parámetros de iluminación (OmniLight3D)
@export var luz_energia_base: float = 0.9
@export var luz_energia_activa: float = 2.2
@export var luz_color_activa: Color = Color(0.4, 0.9, 1.0, 1.0)

## Parámetros de emisión del material del cristal
@export var emision_base: float = 0.45
@export var emision_activa: float = 1.15
@export var color_emision_base: Color = Color(0.25, 0.72, 0.95, 1.0)
@export var color_emision_activa: Color = Color(0.45, 0.92, 1.0, 1.0)

## Duraciones de transición
@export var duracion_activacion: float = 0.35
@export var duracion_retorno: float = 1.4

@onready var luz: OmniLight3D = get_node_or_null("OmniLight3D")
@onready var particulas: CPUParticles3D = get_node_or_null("ParticulasResonancia")

static var _malla_particula_compartida: QuadMesh = null
static var _rampa_particula_compartida: Gradient = null

var _mesh_node: MeshInstance3D = null
var _material_instancia: StandardMaterial3D = null
var _esta_resonando: bool = false
var _tween_brillo: Tween = null
var _escala_base_mesh: Vector3 = Vector3.ONE
var _fantasma_cache: Node = null
var _aura_ref: Node = null

func _ready() -> void:
	_buscar_mesh_recursivo(self)
	if is_instance_valid(particulas):
		particulas.emitting = false

	if is_instance_valid(luz):
		luz.light_energy = luz_energia_base

func _buscar_mesh_recursivo(nodo: Node) -> void:
	if _mesh_node != null:
		return
	if nodo != self and nodo is MeshInstance3D:
		_mesh_node = nodo
		_escala_base_mesh = _mesh_node.scale
		return
	for hijo in nodo.get_children():
		_buscar_mesh_recursivo(hijo)

func _configurar_material() -> void:
	if not is_instance_valid(_mesh_node):
		return
	
	# Usar material override si existe, o el material activo de la superficie 0
	var mat_original = _mesh_node.material_override
	if not mat_original and _mesh_node.mesh and _mesh_node.mesh.get_surface_count() > 0:
		mat_original = _mesh_node.get_active_material(0)
	
	if mat_original is StandardMaterial3D:
		_material_instancia = mat_original.duplicate() as StandardMaterial3D
	else:
		_material_instancia = StandardMaterial3D.new()
		_material_instancia.albedo_color = Color(0.48, 0.82, 0.98, 1)
		_material_instancia.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		_material_instancia.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material_instancia.roughness = 0.22
	
	_material_instancia.emission_enabled = true
	_material_instancia.emission = color_emision_base
	_material_instancia.emission_energy_multiplier = emision_base
	_mesh_node.material_override = _material_instancia

func _asegurar_particulas() -> void:
	if is_instance_valid(particulas):
		particulas.emitting = false
		return
	
	# Si la escena no tenía el nodo de partículas, lo generamos dinámicamente con recursos compartidos
	particulas = CPUParticles3D.new()
	particulas.name = "ParticulasResonancia"
	add_child(particulas)
	
	if _malla_particula_compartida == null:
		_malla_particula_compartida = QuadMesh.new()
		_malla_particula_compartida.size = Vector2(0.12, 0.12)
		var mat_part := StandardMaterial3D.new()
		mat_part.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_part.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat_part.albedo_color = Color(0.75, 0.95, 1.0, 0.9)
		mat_part.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_malla_particula_compartida.material = mat_part

	if _rampa_particula_compartida == null:
		_rampa_particula_compartida = Gradient.new()
		_rampa_particula_compartida.set_color(0, Color(0.5, 0.9, 1.0, 0.0))
		_rampa_particula_compartida.add_point(0.2, Color(0.8, 0.98, 1.0, 0.95))
		_rampa_particula_compartida.add_point(0.7, Color(0.4, 0.85, 1.0, 0.7))
		_rampa_particula_compartida.set_color(1, Color(0.2, 0.6, 1.0, 0.0))
	
	particulas.mesh = _malla_particula_compartida
	particulas.amount = 18
	particulas.lifetime = 1.3
	particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particulas.emission_box_extents = Vector3(0.55, 0.85, 0.55)
	particulas.transform.origin = Vector3(0, 0.9, 0)
	particulas.gravity = Vector3(0, 1.1, 0)
	particulas.radial_accel_min = 0.1
	particulas.radial_accel_max = 0.5
	particulas.scale_amount_min = 0.4
	particulas.scale_amount_max = 1.2
	particulas.color_ramp = _rampa_particula_compartida
	particulas.emitting = false

func _obtener_fantasma() -> Node:
	if not is_instance_valid(_fantasma_cache):
		if not is_inside_tree():
			return null
		var fantasmas := get_tree().get_nodes_in_group("fantasmas")
		_fantasma_cache = fantasmas[0] if fantasmas.size() > 0 else null
		_aura_ref = _fantasma_cache.get("habilidad_aura") if is_instance_valid(_fantasma_cache) else null
	return _fantasma_cache

func _process(_delta: float) -> void:
	var contacto_aura := _verificar_interaccion_aura()
	if contacto_aura and not _esta_resonando:
		_activar_resonancia()
	elif not contacto_aura and _esta_resonando:
		_desactivar_resonancia()

func _verificar_interaccion_aura() -> bool:
	var f := _obtener_fantasma()
	if not is_instance_valid(f):
		return false
	if not is_instance_valid(_aura_ref):
		_aura_ref = f.get("habilidad_aura")
	if is_instance_valid(_aura_ref) and _aura_ref.has_method("esta_activa") and _aura_ref.esta_activa():
		var diff_y: float = absf(global_position.y - f.global_position.y)
		if diff_y <= 3.5:
			var dx: float = global_position.x - f.global_position.x
			var dz: float = global_position.z - f.global_position.z
			var radio_total: float = float(_aura_ref.obtener_radio()) + radio_interaccion
			if (dx * dx + dz * dz) <= (radio_total * radio_total):
				return true
	return false

func _activar_resonancia() -> void:
	_esta_resonando = true
	if _material_instancia == null:
		_configurar_material()
	if not is_instance_valid(particulas):
		_asegurar_particulas()
	
	if is_instance_valid(_tween_brillo) and _tween_brillo.is_valid():
		_tween_brillo.kill()
	
	_tween_brillo = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	
	# Transición suave del brillo del material
	if is_instance_valid(_material_instancia):
		_tween_brillo.tween_property(_material_instancia, "emission_energy_multiplier", emision_activa, duracion_activacion)
		_tween_brillo.tween_property(_material_instancia, "emission", color_emision_activa, duracion_activacion)
	
	# Transición de la luz OmniLight3D
	if is_instance_valid(luz):
		_tween_brillo.tween_property(luz, "light_energy", luz_energia_activa, duracion_activacion)
		_tween_brillo.tween_property(luz, "light_color", luz_color_activa, duracion_activacion)
	
	# Pequeño pulso de vida en la escala de la malla (3%)
	if is_instance_valid(_mesh_node):
		_tween_brillo.tween_property(_mesh_node, "scale", _escala_base_mesh * 1.035, duracion_activacion)
	
	# Activar emisión de partículas
	if is_instance_valid(particulas):
		particulas.emitting = true
		particulas.restart()
	var am_cr = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_cr):
		am_cr.reproducir_3d("cristal_resonancia", global_position, -3.5, 1.0, 0.06, 26.0, 350)

func _desactivar_resonancia() -> void:
	_esta_resonando = false
	
	if is_instance_valid(_tween_brillo) and _tween_brillo.is_valid():
		_tween_brillo.kill()
	
	_tween_brillo = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	# Retorno progresivo y orgánico a los valores base
	if is_instance_valid(_material_instancia):
		_tween_brillo.tween_property(_material_instancia, "emission_energy_multiplier", emision_base, duracion_retorno)
		_tween_brillo.tween_property(_material_instancia, "emission", color_emision_base, duracion_retorno)
	
	if is_instance_valid(luz):
		_tween_brillo.tween_property(luz, "light_energy", luz_energia_base, duracion_retorno)
		_tween_brillo.tween_property(luz, "light_color", Color(0.35, 0.82, 1.0, 1), duracion_retorno)
	
	if is_instance_valid(_mesh_node):
		_tween_brillo.tween_property(_mesh_node, "scale", _escala_base_mesh, duracion_retorno * 0.75)
	
	# Detener emisión continua (las partículas en vuelo terminan su ciclo naturalmente)
	if is_instance_valid(particulas):
		particulas.emitting = false
