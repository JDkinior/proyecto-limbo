extends ArbolInteractivo
class_name ArbolCaidaProximidad

## Árbol con caída fluida por proximidad del Vivo.
## Al acercarse el Vivo, cruje suavemente, se inclina con aceleración natural,
## cae atravesando el camino, rebota con amortiguación y suelta polvo y hojas.

signal caida_iniciada
signal caida_impactada
signal caida_completada

enum EstadoCaida {
	DE_PIE,
	CAYENDO,
	REBOTE_ASENTAMIENTO,
	CAIDO,
}

const TEX_POLVO_PUFF = preload("res://assets/texturas/efectos/polvo_puff.png")
const SHADER_POLVO_PARTICULA: Shader = preload("res://shaders/efectos/polvo_particula.gdshader")

@export_group("Caída por Proximidad")
@export var caida_habilitada: bool = true
@export var offset_deteccion_mundo: Vector3 = Vector3(2.5, 0.0, 0.6)
@export var radio_activacion: float = 3.55
@export var altura_activacion: float = 3.5
@export var direccion_caida_mundo: Vector3 = Vector3(1.0, 0.0, -0.05)
@export var angulo_caida_grados: float = 87.5
@export var duracion_caida: float = 1.15
@export var duracion_rebote: float = 0.45
@export var amplitud_rebote_grados: float = 4.0
@export var hundimiento_base_final: float = -0.08
@export var ajustar_a_terreno: bool = true
@export var radio_tronco_reposo: float = 0.36

static var _malla_polvo_compartida: QuadMesh = null
static var _curva_polvo_compartida: Curve = null
static var _rampa_polvo_compartida: Gradient = null
static var _malla_hoja_fallback: QuadMesh = null

var _estado_caida: EstadoCaida = EstadoCaida.DE_PIE
var _tiempo_estado: float = 0.0
var _angulo_actual_grados: float = 0.0
var _brillo_sacudida_caida: float = 0.0

var _basis_inicial: Basis = Basis.IDENTITY
var _pos_inicial: Vector3 = Vector3.ZERO
var _altura_pivote_suelo: float = 0.0
var _angulo_objetivo_grados: float = 87.5
var _y_suelo_base: float = 0.0
var _y_suelo_camino: float = 0.0
var _vivo_cache: Node3D = null

var _particulas_polvo_base: CPUParticles3D = null
var _particulas_hojas_caida: CPUParticles3D = null
var _contenedor_impacto: Node3D = null
var _particulas_polvo_impacto: CPUParticles3D = null
var _particulas_hojas_impacto: CPUParticles3D = null

func _ready() -> void:
	super._ready()
	_basis_inicial = global_basis
	_pos_inicial = global_position
	_crear_particulas_caida()

static func _obtener_malla_polvo() -> QuadMesh:
	if _malla_polvo_compartida == null:
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_POLVO_PARTICULA
		mat.set_shader_parameter("textura_polvo", TEX_POLVO_PUFF)
		mat.set_shader_parameter("color_albedo", Color(0.96, 0.9, 0.76, 0.72))

		var malla := QuadMesh.new()
		malla.material = mat
		malla.size = Vector2(0.32, 0.32)
		_malla_polvo_compartida = malla
	return _malla_polvo_compartida

static func _obtener_curva_polvo() -> Curve:
	if _curva_polvo_compartida == null:
		var curva := Curve.new()
		curva.add_point(Vector2(0.0, 0.35))
		curva.add_point(Vector2(0.25, 1.05))
		curva.add_point(Vector2(0.7, 1.35))
		curva.add_point(Vector2(1.0, 1.55))
		_curva_polvo_compartida = curva
	return _curva_polvo_compartida

static func _obtener_rampa_polvo() -> Gradient:
	if _rampa_polvo_compartida == null:
		var rampa := Gradient.new()
		rampa.set_offset(0, 0.0)
		rampa.set_color(0, Color(0.96, 0.9, 0.78, 0.0))
		rampa.set_offset(1, 1.0)
		rampa.set_color(1, Color(0.86, 0.76, 0.6, 0.0))
		rampa.add_point(0.14, Color(0.96, 0.9, 0.76, 0.58))
		rampa.add_point(0.62, Color(0.92, 0.84, 0.68, 0.28))
		_rampa_polvo_compartida = rampa
	return _rampa_polvo_compartida

static func _obtener_malla_hoja_fallback() -> QuadMesh:
	if _malla_hoja_fallback == null:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(0.95, 0.76, 0.24, 1.0)
		var malla := QuadMesh.new()
		malla.material = mat
		malla.size = Vector2(0.32, 0.32)
		_malla_hoja_fallback = malla
	return _malla_hoja_fallback

func _obtener_dir_caida_horizontal() -> Vector3:
	var dir := Vector3(direccion_caida_mundo.x, 0.0, direccion_caida_mundo.z)
	if dir.length_squared() < 0.0001:
		return Vector3.RIGHT
	return dir.normalized()

func _obtener_eje_rotacion_caida() -> Vector3:
	var dir := _obtener_dir_caida_horizontal()
	var eje := Vector3.UP.cross(dir)
	if eje.length_squared() < 0.0001:
		return Vector3.FORWARD
	return eje.normalized()

func _crear_particulas_caida() -> void:
	var malla_polvo := _obtener_malla_polvo()
	var curva_polvo := _obtener_curva_polvo()
	var rampa_polvo := _obtener_rampa_polvo()
	var malla_hoja: Mesh = _hojas_cayendo.mesh if (is_instance_valid(_hojas_cayendo) and _hojas_cayendo.mesh != null) else _obtener_malla_hoja_fallback()
	var rampa_hoja: Gradient = _hojas_cayendo.color_ramp if is_instance_valid(_hojas_cayendo) else null

	# 1. Polvo sutil en la base cuando el árbol empieza a ceder
	_particulas_polvo_base = CPUParticles3D.new()
	_particulas_polvo_base.name = "ParticulasPolvoBase"
	_particulas_polvo_base.position = Vector3(0.0, 0.25, 0.0)
	_particulas_polvo_base.amount = 10
	_particulas_polvo_base.lifetime = 1.1
	_particulas_polvo_base.one_shot = true
	_particulas_polvo_base.explosiveness = 0.65
	_particulas_polvo_base.randomness = 0.45
	_particulas_polvo_base.emitting = false
	_particulas_polvo_base.visible = false
	_particulas_polvo_base.local_coords = false
	_particulas_polvo_base.extra_cull_margin = 3.0
	_particulas_polvo_base.ignore_occlusion_culling = true
	_particulas_polvo_base.mesh = malla_polvo
	_particulas_polvo_base.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_particulas_polvo_base.emission_sphere_radius = 0.55
	_particulas_polvo_base.direction = Vector3(0.0, 0.7, 0.0)
	_particulas_polvo_base.spread = 75.0
	_particulas_polvo_base.gravity = Vector3(0.0, 0.15, 0.0)
	_particulas_polvo_base.initial_velocity_min = 0.35
	_particulas_polvo_base.initial_velocity_max = 0.9
	_particulas_polvo_base.damping_min = 1.0
	_particulas_polvo_base.damping_max = 2.0
	_particulas_polvo_base.angle_max = 360.0
	_particulas_polvo_base.scale_amount_min = 0.85
	_particulas_polvo_base.scale_amount_max = 1.4
	_particulas_polvo_base.scale_amount_curve = curva_polvo
	_particulas_polvo_base.color_ramp = rampa_polvo
	_particulas_polvo_base.finished.connect(func():
		if is_instance_valid(_particulas_polvo_base) and not _particulas_polvo_base.emitting:
			_particulas_polvo_base.visible = false
	)
	add_child(_particulas_polvo_base)

	# 2. Hojas cayendo continuamente mientras la copa barre el aire
	_particulas_hojas_caida = CPUParticles3D.new()
	_particulas_hojas_caida.name = "ParticulasHojasCaida"
	_particulas_hojas_caida.position = _hojas_cayendo.position if is_instance_valid(_hojas_cayendo) else Vector3(0.0, 4.2, 0.0)
	_particulas_hojas_caida.amount = 24
	_particulas_hojas_caida.lifetime = 2.6
	_particulas_hojas_caida.one_shot = false
	_particulas_hojas_caida.emitting = false
	_particulas_hojas_caida.visible = false
	_particulas_hojas_caida.randomness = 0.5
	_particulas_hojas_caida.local_coords = false
	_particulas_hojas_caida.extra_cull_margin = 4.0
	_particulas_hojas_caida.ignore_occlusion_culling = true
	_particulas_hojas_caida.mesh = malla_hoja
	_particulas_hojas_caida.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas_hojas_caida.emission_box_extents = _hojas_cayendo.emission_box_extents if is_instance_valid(_hojas_cayendo) else Vector3(2.0, 0.7, 1.8)
	_particulas_hojas_caida.direction = Vector3(0.0, -0.35, 0.0)
	_particulas_hojas_caida.spread = 65.0
	_particulas_hojas_caida.gravity = Vector3(0.18, -0.95, 0.12)
	_particulas_hojas_caida.initial_velocity_min = 0.45
	_particulas_hojas_caida.initial_velocity_max = 1.35
	_particulas_hojas_caida.angular_velocity_min = -40.0
	_particulas_hojas_caida.angular_velocity_max = 40.0
	_particulas_hojas_caida.tangential_accel_min = -0.4
	_particulas_hojas_caida.tangential_accel_max = 0.4
	_particulas_hojas_caida.angle_max = 360.0
	_particulas_hojas_caida.scale_amount_min = 0.55
	_particulas_hojas_caida.scale_amount_max = 1.0
	if rampa_hoja != null:
		_particulas_hojas_caida.color_ramp = rampa_hoja
	_particulas_hojas_caida.finished.connect(func():
		if is_instance_valid(_particulas_hojas_caida) and not _particulas_hojas_caida.emitting:
			_particulas_hojas_caida.visible = false
	)
	add_child(_particulas_hojas_caida)

	# 3. Contenedor en espacio mundial para polvo y hojas del impacto contra el suelo
	_contenedor_impacto = Node3D.new()
	_contenedor_impacto.name = "ContenedorEfectosImpacto"
	_contenedor_impacto.top_level = true
	add_child(_contenedor_impacto)
	_contenedor_impacto.global_position = _pos_inicial
	_contenedor_impacto.global_basis = Basis.IDENTITY

	var dir_caida := _obtener_dir_caida_horizontal()
	var basis_tronco := Basis.looking_at(dir_caida, Vector3.UP)

	_particulas_polvo_impacto = CPUParticles3D.new()
	_particulas_polvo_impacto.name = "ParticulasPolvoImpacto"
	_particulas_polvo_impacto.position = dir_caida * 3.2 + Vector3(0.0, 0.35, 0.0)
	_particulas_polvo_impacto.basis = basis_tronco
	_particulas_polvo_impacto.amount = 28
	_particulas_polvo_impacto.lifetime = 1.45
	_particulas_polvo_impacto.one_shot = true
	_particulas_polvo_impacto.explosiveness = 0.88
	_particulas_polvo_impacto.randomness = 0.5
	_particulas_polvo_impacto.emitting = false
	_particulas_polvo_impacto.visible = false
	_particulas_polvo_impacto.local_coords = false
	_particulas_polvo_impacto.extra_cull_margin = 4.0
	_particulas_polvo_impacto.ignore_occlusion_culling = true
	_particulas_polvo_impacto.mesh = malla_polvo
	_particulas_polvo_impacto.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas_polvo_impacto.emission_box_extents = Vector3(0.9, 0.25, 2.2)
	_particulas_polvo_impacto.direction = Vector3(0.0, 1.0, 0.0)
	_particulas_polvo_impacto.spread = 68.0
	_particulas_polvo_impacto.gravity = Vector3(0.0, 0.18, 0.0)
	_particulas_polvo_impacto.initial_velocity_min = 0.7
	_particulas_polvo_impacto.initial_velocity_max = 1.9
	_particulas_polvo_impacto.damping_min = 1.2
	_particulas_polvo_impacto.damping_max = 2.4
	_particulas_polvo_impacto.angle_max = 360.0
	_particulas_polvo_impacto.scale_amount_min = 1.1
	_particulas_polvo_impacto.scale_amount_max = 2.1
	_particulas_polvo_impacto.scale_amount_curve = curva_polvo
	_particulas_polvo_impacto.color_ramp = rampa_polvo
	_particulas_polvo_impacto.finished.connect(func():
		if is_instance_valid(_particulas_polvo_impacto) and not _particulas_polvo_impacto.emitting:
			_particulas_polvo_impacto.visible = false
	)
	_contenedor_impacto.add_child(_particulas_polvo_impacto)

	_particulas_hojas_impacto = CPUParticles3D.new()
	_particulas_hojas_impacto.name = "ParticulasHojasImpacto"
	_particulas_hojas_impacto.position = dir_caida * 4.4 + Vector3(0.0, 1.0, 0.0)
	_particulas_hojas_impacto.amount = 42
	_particulas_hojas_impacto.lifetime = 3.4
	_particulas_hojas_impacto.one_shot = true
	_particulas_hojas_impacto.explosiveness = 0.82
	_particulas_hojas_impacto.randomness = 0.55
	_particulas_hojas_impacto.emitting = false
	_particulas_hojas_impacto.visible = false
	_particulas_hojas_impacto.local_coords = false
	_particulas_hojas_impacto.extra_cull_margin = 5.0
	_particulas_hojas_impacto.ignore_occlusion_culling = true
	_particulas_hojas_impacto.mesh = malla_hoja
	_particulas_hojas_impacto.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas_hojas_impacto.emission_box_extents = Vector3(1.8, 0.7, 1.8)
	_particulas_hojas_impacto.direction = Vector3(0.0, 0.8, 0.0)
	_particulas_hojas_impacto.spread = 85.0
	_particulas_hojas_impacto.gravity = Vector3(0.2, -1.05, 0.15)
	_particulas_hojas_impacto.initial_velocity_min = 1.2
	_particulas_hojas_impacto.initial_velocity_max = 3.2
	_particulas_hojas_impacto.angular_velocity_min = -55.0
	_particulas_hojas_impacto.angular_velocity_max = 55.0
	_particulas_hojas_impacto.damping_min = 0.2
	_particulas_hojas_impacto.damping_max = 0.5
	_particulas_hojas_impacto.angle_max = 360.0
	_particulas_hojas_impacto.scale_amount_min = 0.65
	_particulas_hojas_impacto.scale_amount_max = 1.15
	if rampa_hoja != null:
		_particulas_hojas_impacto.color_ramp = rampa_hoja
	_particulas_hojas_impacto.finished.connect(func():
		if is_instance_valid(_particulas_hojas_impacto) and not _particulas_hojas_impacto.emitting:
			_particulas_hojas_impacto.visible = false
	)
	_contenedor_impacto.add_child(_particulas_hojas_impacto)

func _obtener_vivo() -> Node3D:
	if is_instance_valid(_vivo_cache) and _vivo_cache.is_inside_tree():
		return _vivo_cache
	if not is_inside_tree():
		return null
	var vivos := get_tree().get_nodes_in_group("vivos")
	if vivos.size() > 0 and is_instance_valid(vivos[0]):
		_vivo_cache = vivos[0] as Node3D
		return _vivo_cache
	var red_mgr := get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr) and is_instance_valid(red_mgr.get("jugador_vivo")):
		_vivo_cache = red_mgr.jugador_vivo as Node3D
		return _vivo_cache
	return null

func _physics_process(delta: float) -> void:
	match _estado_caida:
		EstadoCaida.DE_PIE:
			if not caida_habilitada:
				return
			var vivo := _obtener_vivo()
			if is_instance_valid(vivo):
				var centro_zona := _pos_inicial + offset_deteccion_mundo
				var dist_xz := Vector2(vivo.global_position.x - centro_zona.x, vivo.global_position.z - centro_zona.z).length()
				var diff_y := absf(vivo.global_position.y - centro_zona.y)
				if dist_xz <= radio_activacion and diff_y <= altura_activacion:
					iniciar_caida()
		EstadoCaida.CAYENDO:
			_procesar_caida(delta)
		EstadoCaida.REBOTE_ASENTAMIENTO:
			_procesar_rebote(delta)
		EstadoCaida.CAIDO:
			pass

func iniciar_caida() -> void:
	if _estado_caida != EstadoCaida.DE_PIE:
		return
	if multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		rpc("rpc_iniciar_caida")
	else:
		_ejecutar_caida()

@rpc("any_peer", "call_local", "reliable")
func rpc_iniciar_caida() -> void:
	_ejecutar_caida()

func _recolectar_rids_propios(nodo: Node, salida: Array[RID]) -> void:
	if nodo is CollisionObject3D:
		salida.append((nodo as CollisionObject3D).get_rid())
	for hijo in nodo.get_children():
		_recolectar_rids_propios(hijo, salida)

func _calcular_parametros_terreno() -> void:
	_y_suelo_base = _pos_inicial.y
	_y_suelo_camino = _pos_inicial.y
	_altura_pivote_suelo = 0.0
	_angulo_objetivo_grados = angulo_caida_grados

	if not ajustar_a_terreno or not is_inside_tree() or get_world_3d() == null:
		return

	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return

	var rids_propios: Array[RID] = []
	_recolectar_rids_propios(self, rids_propios)

	var query1 := PhysicsRayQueryParameters3D.create(
		Vector3(_pos_inicial.x, _pos_inicial.y + 8.0, _pos_inicial.z),
		Vector3(_pos_inicial.x, _pos_inicial.y - 12.0, _pos_inicial.z),
		1,
		rids_propios
	)
	var hit1 := space_state.intersect_ray(query1)
	if not hit1.is_empty():
		_y_suelo_base = hit1.position.y

	var dir := _obtener_dir_caida_horizontal()
	var punto_camino := Vector3(_pos_inicial.x, _y_suelo_base, _pos_inicial.z) + dir * 3.2
	var query2 := PhysicsRayQueryParameters3D.create(
		Vector3(punto_camino.x, _y_suelo_base + 8.0, punto_camino.z),
		Vector3(punto_camino.x, _y_suelo_base - 12.0, punto_camino.z),
		1,
		rids_propios
	)
	var hit2 := space_state.intersect_ray(query2)
	if not hit2.is_empty():
		_y_suelo_camino = hit2.position.y
	else:
		_y_suelo_camino = _y_suelo_base

	_altura_pivote_suelo = maxf(_y_suelo_base - _pos_inicial.y, 0.0)
	if not hit1.is_empty() or not hit2.is_empty():
		var pendiente_grados := rad_to_deg(atan2(_y_suelo_camino - _y_suelo_base, 3.2))
		_angulo_objetivo_grados = clampf(90.0 - pendiente_grados, 72.0, 96.0)

func _ejecutar_caida() -> void:
	if _estado_caida != EstadoCaida.DE_PIE:
		return
	_calcular_parametros_terreno()
	_estado_caida = EstadoCaida.CAYENDO
	_tiempo_estado = 0.0
	_angulo_actual_grados = 0.0

	if is_instance_valid(_particulas_polvo_base):
		_particulas_polvo_base.position = Vector3(0.0, _altura_pivote_suelo + 0.25, 0.0)
		_particulas_polvo_base.visible = true
		_particulas_polvo_base.restart()
		_particulas_polvo_base.emitting = true
	if is_instance_valid(_particulas_hojas_caida):
		_particulas_hojas_caida.visible = true
		_particulas_hojas_caida.emitting = true

	caida_iniciada.emit()
	var am_ac = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_ac):
		am_ac.reproducir_3d("arbol_caer", global_position, 2.0, 1.0, 0.05, 48.0)

func _aplicar_transform_caida(angulo_grados: float, progreso_hundimiento: float) -> void:
	var rad := deg_to_rad(angulo_grados)
	var rot := Basis(_obtener_eje_rotacion_caida(), rad)
	var factor_elevacion := sin(clampf(rad, 0.0, PI * 0.5))
	var elevacion_total := (_altura_pivote_suelo + radio_tronco_reposo) * factor_elevacion
	global_basis = rot * _basis_inicial
	global_position = _pos_inicial + Vector3(0.0, elevacion_total + hundimiento_base_final * clampf(progreso_hundimiento, 0.0, 1.0), 0.0)

func _procesar_caida(delta: float) -> void:
	_tiempo_estado += delta
	var dur := maxf(duracion_caida, 0.05)
	var t := clampf(_tiempo_estado / dur, 0.0, 1.0)
	var progreso := pow(t, 2.8)

	var temblor := 0.0
	if t < 0.35:
		var env_temblor := 1.0 - (t / 0.35)
		temblor = sin(t * 28.0) * env_temblor * 0.65

	_angulo_actual_grados = clampf(_angulo_objetivo_grados * progreso + temblor, 0.0, _angulo_objetivo_grados)
	_aplicar_transform_caida(_angulo_actual_grados, progreso)

	if is_instance_valid(_mesh_arbol):
		var fuerza_hojas := clampf(0.25 + 0.55 * t, 0.0, 1.0)
		_mesh_arbol.set_instance_shader_parameter("sacudida_fuerza", fuerza_hojas)
		var dir := _obtener_dir_caida_horizontal()
		_mesh_arbol.set_instance_shader_parameter("sacudida_dir", Vector2(dir.x, dir.z))

	if t >= 1.0:
		_alcanzar_impacto()

func _alcanzar_impacto() -> void:
	_estado_caida = EstadoCaida.REBOTE_ASENTAMIENTO
	_tiempo_estado = 0.0
	_angulo_actual_grados = _angulo_objetivo_grados
	_brillo_sacudida_caida = 1.0
	_aplicar_transform_caida(_angulo_objetivo_grados, 1.0)

	if is_instance_valid(_particulas_hojas_caida):
		_particulas_hojas_caida.emitting = false
	if is_instance_valid(_hojas_cayendo):
		_hojas_cayendo.emitting = false

	if is_instance_valid(_contenedor_impacto):
		_contenedor_impacto.global_position = Vector3(_pos_inicial.x, _y_suelo_base, _pos_inicial.z)
		_contenedor_impacto.global_basis = Basis.IDENTITY
	var delta_suelo := _y_suelo_camino - _y_suelo_base
	if is_instance_valid(_particulas_polvo_impacto):
		_particulas_polvo_impacto.position.y = delta_suelo + 0.25
		_particulas_polvo_impacto.visible = true
		_particulas_polvo_impacto.restart()
		_particulas_polvo_impacto.emitting = true
	if is_instance_valid(_particulas_hojas_impacto):
		_particulas_hojas_impacto.position.y = delta_suelo + 0.9
		_particulas_hojas_impacto.visible = true
		_particulas_hojas_impacto.restart()
		_particulas_hojas_impacto.emitting = true

	var vib_mgr := get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vib_mgr) and vib_mgr.has_method("vibrar_aterrizaje"):
		var vivo := _obtener_vivo()
		if is_instance_valid(vivo) and vivo.global_position.distance_to(_pos_inicial) <= 12.0:
			vib_mgr.vibrar_aterrizaje(1.1)
	var am_ai = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_ai):
		am_ai.reproducir_3d("arbol_impacto", _pos_inicial, 2.5, 1.0, 0.05, 48.0)

	caida_impactada.emit()

func _procesar_rebote(delta: float) -> void:
	_tiempo_estado += delta
	var dur := maxf(duracion_rebote, 0.05)
	var tb := clampf(_tiempo_estado / dur, 0.0, 1.0)

	var rebote := absf(sin(tb * PI * 1.5)) * exp(-tb * 4.5) * amplitud_rebote_grados
	_angulo_actual_grados = _angulo_objetivo_grados - rebote
	_aplicar_transform_caida(_angulo_actual_grados, 1.0)

	if is_instance_valid(_mesh_arbol):
		_brillo_sacudida_caida = maxf(1.0 - tb, 0.0)
		_mesh_arbol.set_instance_shader_parameter("sacudida_fuerza", _brillo_sacudida_caida)

	if tb >= 1.0:
		_estado_caida = EstadoCaida.CAIDO
		_angulo_actual_grados = _angulo_objetivo_grados
		_aplicar_transform_caida(_angulo_objetivo_grados, 1.0)
		if is_instance_valid(_mesh_arbol):
			_mesh_arbol.set_instance_shader_parameter("sacudida_fuerza", 0.0)
		caida_completada.emit()

func reiniciar_arbol() -> void:
	_estado_caida = EstadoCaida.DE_PIE
	_tiempo_estado = 0.0
	_angulo_actual_grados = 0.0
	_brillo_sacudida_caida = 0.0
	global_basis = _basis_inicial
	global_position = _pos_inicial
	if is_instance_valid(_particulas_polvo_base):
		_particulas_polvo_base.emitting = false
		_particulas_polvo_base.visible = false
	if is_instance_valid(_particulas_hojas_caida):
		_particulas_hojas_caida.emitting = false
		_particulas_hojas_caida.visible = false
	if is_instance_valid(_particulas_polvo_impacto):
		_particulas_polvo_impacto.emitting = false
		_particulas_polvo_impacto.visible = false
	if is_instance_valid(_particulas_hojas_impacto):
		_particulas_hojas_impacto.emitting = false
		_particulas_hojas_impacto.visible = false
	if is_instance_valid(_hojas_cayendo):
		_hojas_cayendo.visible = true
		_hojas_cayendo.emitting = true
	if is_instance_valid(_mesh_arbol):
		_mesh_arbol.set_instance_shader_parameter("sacudida_fuerza", 0.0)

func _puede_emitir_hojas_ambiente() -> bool:
	return _estado_caida == EstadoCaida.DE_PIE

func obtener_estado_caida() -> int:
	return _estado_caida

func esta_caido() -> bool:
	return _estado_caida == EstadoCaida.CAIDO

func obtener_angulo_caida_actual_grados() -> float:
	return _angulo_actual_grados

func obtener_angulo_objetivo_grados() -> float:
	return _angulo_objetivo_grados
