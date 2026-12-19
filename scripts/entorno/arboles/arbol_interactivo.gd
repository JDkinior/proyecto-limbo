extends Node3D
class_name ArbolInteractivo

## Árbol interactivo para Proyecto Limbo:
## - Al recibir choque de dash del Vivo: se sacude y suelta una ráfaga extra de hojas.
## - Cuando el Fantasma activa su aura cerca: sus hojas brillan y suelta partículas hacia arriba.

signal arbol_sacudido(atacante: Node3D)
signal aura_arbol_cambiada(activa: bool)

const DURACION_SACUDIDA: float = 0.75

@export var radio_deteccion_aura: float = 2.2
@export var altura_deteccion_aura: float = 4.5
@export var cantidad_hojas_choque: int = 22

static var _malla_particula_aura: SphereMesh = null
static var _curva_aura_compartida: Curve = null
static var _rampa_aura_compartida: Gradient = null

var _mesh_arbol: MeshInstance3D = null
var _rot_base_mesh: Vector3 = Vector3.ZERO
var _hojas_cayendo: CPUParticles3D = null
var _particulas_choque: CPUParticles3D = null
var _particulas_aura: CPUParticles3D = null
var _fantasma_cache: Node = null
var _aura_ref: Node = null

var _tiempo_sacudida: float = 0.0
var _dir_sacudida: Vector2 = Vector2(1.0, 0.0)
var _aura_activa: bool = false
var _aura_brillo_actual: float = 0.0

func _puede_emitir_hojas_ambiente() -> bool:
	return true

func _ready() -> void:
	add_to_group("arboles_interactivos")
	_mesh_arbol = _buscar_primer_mesh(self)
	if is_instance_valid(_mesh_arbol):
		_rot_base_mesh = _mesh_arbol.rotation

	_hojas_cayendo = get_node_or_null("HojasCayendo") as CPUParticles3D
	if is_instance_valid(_hojas_cayendo) and not Engine.is_editor_hint():
		var vis := VisibleOnScreenNotifier3D.new()
		vis.name = "VisibilidadHojas"
		vis.aabb = AABB(Vector3(-5.0, -1.0, -5.0), Vector3(10.0, 9.5, 10.0))
		vis.screen_entered.connect(func():
			if is_instance_valid(_hojas_cayendo) and _puede_emitir_hojas_ambiente():
				_hojas_cayendo.emitting = true
		)
		vis.screen_exited.connect(func():
			if is_instance_valid(_hojas_cayendo):
				_hojas_cayendo.emitting = false
		)
		add_child(vis)

func _buscar_primer_mesh(nodo: Node) -> MeshInstance3D:
	for hijo in nodo.get_children():
		if hijo is MeshInstance3D:
			return hijo as MeshInstance3D
	for hijo in nodo.get_children():
		var encontrado := _buscar_primer_mesh(hijo)
		if is_instance_valid(encontrado):
			return encontrado
	return null

func _crear_particulas_choque() -> void:
	_particulas_choque = CPUParticles3D.new()
	_particulas_choque.name = "HojasRafagaChoque"
	_particulas_choque.amount = cantidad_hojas_choque
	_particulas_choque.lifetime = 3.2
	_particulas_choque.one_shot = true
	_particulas_choque.explosiveness = 0.78
	_particulas_choque.randomness = 0.55
	_particulas_choque.emitting = false
	_particulas_choque.visible = false
	_particulas_choque.extra_cull_margin = 3.0
	_particulas_choque.ignore_occlusion_culling = true

	if is_instance_valid(_hojas_cayendo):
		_particulas_choque.position = _hojas_cayendo.position
		_particulas_choque.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_particulas_choque.emission_box_extents = _hojas_cayendo.emission_box_extents
		_particulas_choque.mesh = _hojas_cayendo.mesh
		_particulas_choque.color_ramp = _hojas_cayendo.color_ramp
	else:
		_particulas_choque.position = Vector3(0.0, 3.4, 0.0)
		_particulas_choque.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_particulas_choque.emission_box_extents = Vector3(1.8, 0.6, 1.6)

	_particulas_choque.direction = Vector3(0.0, -0.35, 0.0)
	_particulas_choque.spread = 75.0
	_particulas_choque.initial_velocity_min = 0.7
	_particulas_choque.initial_velocity_max = 1.9
	_particulas_choque.gravity = Vector3(0.25, -1.15, 0.15)
	_particulas_choque.angular_velocity_min = -45.0
	_particulas_choque.angular_velocity_max = 45.0
	_particulas_choque.tangential_accel_min = -0.5
	_particulas_choque.tangential_accel_max = 0.5
	_particulas_choque.scale_amount_min = 0.55
	_particulas_choque.scale_amount_max = 1.05
	_particulas_choque.finished.connect(func():
		if is_instance_valid(_particulas_choque) and not _particulas_choque.emitting:
			_particulas_choque.visible = false
	)
	add_child(_particulas_choque)

func _obtener_malla_particula_aura() -> SphereMesh:
	if _malla_particula_aura == null:
		var malla := SphereMesh.new()
		malla.radius = 0.08
		malla.height = 0.16
		malla.radial_segments = 8
		malla.rings = 4
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(0.55, 0.95, 1.0, 1.0)
		malla.material = mat
		_malla_particula_aura = malla
	return _malla_particula_aura

func _crear_particulas_aura() -> void:
	_particulas_aura = CPUParticles3D.new()
	_particulas_aura.name = "ParticulasAuraHojas"
	_particulas_aura.amount = 20
	_particulas_aura.lifetime = 2.1
	_particulas_aura.one_shot = false
	_particulas_aura.emitting = false
	_particulas_aura.visible = false
	_particulas_aura.randomness = 0.4
	_particulas_aura.extra_cull_margin = 3.0
	_particulas_aura.ignore_occlusion_culling = true
	_particulas_aura.mesh = _obtener_malla_particula_aura()

	if is_instance_valid(_hojas_cayendo):
		_particulas_aura.position = _hojas_cayendo.position
		_particulas_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_particulas_aura.emission_box_extents = _hojas_cayendo.emission_box_extents
	else:
		_particulas_aura.position = Vector3(0.0, 3.4, 0.0)
		_particulas_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_particulas_aura.emission_box_extents = Vector3(1.8, 0.6, 1.6)

	if _curva_aura_compartida == null:
		_curva_aura_compartida = Curve.new()
		_curva_aura_compartida.add_point(Vector2(0.0, 0.0))
		_curva_aura_compartida.add_point(Vector2(0.20, 1.0))
		_curva_aura_compartida.add_point(Vector2(0.75, 0.85))
		_curva_aura_compartida.add_point(Vector2(1.0, 0.0))

	if _rampa_aura_compartida == null:
		_rampa_aura_compartida = Gradient.new()
		_rampa_aura_compartida.set_offset(0, 0.0)
		_rampa_aura_compartida.set_color(0, Color(0.45, 0.92, 1.0, 0.0))
		_rampa_aura_compartida.set_offset(1, 1.0)
		_rampa_aura_compartida.set_color(1, Color(0.65, 0.98, 1.0, 0.0))
		_rampa_aura_compartida.add_point(0.18, Color(0.45, 0.94, 1.0, 0.92))
		_rampa_aura_compartida.add_point(0.72, Color(0.60, 0.98, 1.0, 0.70))

	_particulas_aura.direction = Vector3(0.0, 1.0, 0.0)
	_particulas_aura.spread = 22.0
	_particulas_aura.gravity = Vector3(0.0, 0.45, 0.0)
	_particulas_aura.initial_velocity_min = 0.55
	_particulas_aura.initial_velocity_max = 1.25
	_particulas_aura.tangential_accel_min = -0.3
	_particulas_aura.tangential_accel_max = 0.3
	_particulas_aura.scale_amount_min = 0.65
	_particulas_aura.scale_amount_max = 1.25
	_particulas_aura.scale_amount_curve = _curva_aura_compartida
	_particulas_aura.color_ramp = _rampa_aura_compartida
	_particulas_aura.finished.connect(func():
		if is_instance_valid(_particulas_aura) and not _particulas_aura.emitting:
			_particulas_aura.visible = false
	)
	add_child(_particulas_aura)

func recibir_choque_dash(atacante: Node3D, _punto: Vector3 = Vector3.ZERO, normal: Vector3 = Vector3.ZERO) -> void:
	_tiempo_sacudida = DURACION_SACUDIDA
	var dir_h := Vector2(-normal.x, -normal.z)
	if dir_h.length_squared() < 0.001 and is_instance_valid(atacante):
		var diff: Vector3 = global_position - atacante.global_position
		dir_h = Vector2(diff.x, diff.z)
	if dir_h.length_squared() < 0.001:
		dir_h = Vector2(1.0, 0.0)
	_dir_sacudida = dir_h.normalized()

	if not is_instance_valid(_particulas_choque):
		_crear_particulas_choque()
	if is_instance_valid(_particulas_choque):
		_particulas_choque.visible = true
		_particulas_choque.restart()
		_particulas_choque.emitting = true

	arbol_sacudido.emit(atacante)
	var am_ar = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_ar):
		am_ar.reproducir_3d("arbol_sacudida", global_position, -2.5, 1.0, 0.07)

func obtener_aura_brillo() -> float:
	return _aura_brillo_actual

func _obtener_fantasma() -> Node:
	if not is_instance_valid(_fantasma_cache):
		if not is_inside_tree():
			return null
		var fantasmas := get_tree().get_nodes_in_group("fantasmas")
		_fantasma_cache = fantasmas[0] if fantasmas.size() > 0 else null
		_aura_ref = _fantasma_cache.get("habilidad_aura") if is_instance_valid(_fantasma_cache) else null
	return _fantasma_cache

func _process(delta: float) -> void:
	var f := _obtener_fantasma()
	if not is_instance_valid(_aura_ref) and is_instance_valid(f):
		_aura_ref = f.get("habilidad_aura")
	var aura_encendida: bool = is_instance_valid(_aura_ref) and _aura_ref.esta_activa()

	if _tiempo_sacudida <= 0.0 and not aura_encendida and not _aura_activa and _aura_brillo_actual <= 0.0:
		return

	# 1. Sacudida amortiguada por choque de dash
	if _tiempo_sacudida > 0.0:
		_tiempo_sacudida = maxf(_tiempo_sacudida - delta, 0.0)
		var fuerza: float = clampf(_tiempo_sacudida / DURACION_SACUDIDA, 0.0, 1.0)
		var env: float = fuerza * fuerza
		var osc: float = sin((DURACION_SACUDIDA - _tiempo_sacudida) * 34.0) * env
		if is_instance_valid(_mesh_arbol):
			_mesh_arbol.rotation = _rot_base_mesh + Vector3(
				_dir_sacudida.y * osc * 0.055,
				0.0,
				-_dir_sacudida.x * osc * 0.055
			)
			_mesh_arbol.set_instance_shader_parameter("sacudida_fuerza", env)
			_mesh_arbol.set_instance_shader_parameter("sacudida_dir", _dir_sacudida)
		if _tiempo_sacudida <= 0.0 and is_instance_valid(_mesh_arbol):
			_mesh_arbol.rotation = _rot_base_mesh
			_mesh_arbol.set_instance_shader_parameter("sacudida_fuerza", 0.0)

	# 2. Detección de aura del Fantasma (distancia cuadrática sin allocations)
	var aura_tocando: bool = false
	if aura_encendida and is_instance_valid(f):
		var diff_y: float = absf(global_position.y - f.global_position.y)
		if diff_y <= altura_deteccion_aura:
			var dx: float = global_position.x - f.global_position.x
			var dz: float = global_position.z - f.global_position.z
			var r_tot: float = _aura_ref.obtener_radio() + radio_deteccion_aura
			if (dx * dx + dz * dz) <= (r_tot * r_tot):
				aura_tocando = true

	if aura_tocando != _aura_activa:
		_aura_activa = aura_tocando
		if _aura_activa and not is_instance_valid(_particulas_aura):
			_crear_particulas_aura()
		if is_instance_valid(_particulas_aura):
			if _aura_activa:
				_particulas_aura.visible = true
			_particulas_aura.emitting = _aura_activa
		aura_arbol_cambiada.emit(_aura_activa)

	var objetivo_brillo: float = 1.0 if _aura_activa else 0.0
	if not is_equal_approx(_aura_brillo_actual, objetivo_brillo):
		_aura_brillo_actual = move_toward(_aura_brillo_actual, objetivo_brillo, 5.5 * delta)
		if is_instance_valid(_mesh_arbol):
			_mesh_arbol.set_instance_shader_parameter("aura_brillo", _aura_brillo_actual)
