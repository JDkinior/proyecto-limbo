@tool
extends Node3D
class_name AmbientacionNivel

## ==============================================================================
## AMBIENTACIÓN MÁGICA Y NATURAL DEL NIVEL - PROYECTO LIMBO
## Genera de forma procedural (sin inflar la escena .tscn):
## 1. Partículas flotantes (polen / polvo mágico dorado o cian en Reino Fantasma)
## 2. Luciérnagas mágicas con parpadeo orgánico asíncrono
## 3. Hojas caídas en el suelo (agrupadas alrededor de árboles y dispersas)
## 4. Parches aterciopelados de musgo junto a árboles, rocas, faroles y bordes
## ==============================================================================

const MAT_PARTICULA_AMBIENTE: ShaderMaterial = preload("res://assets/materiales/entorno/m_particula_ambiente.tres")
const MAT_LUCIERNAGA: ShaderMaterial = preload("res://assets/materiales/entorno/m_luciernaga_magica.tres")
const MAT_HOJAS_SUELO: ShaderMaterial = preload("res://assets/materiales/entorno/m_hojas_suelo.tres")
const MAT_MUSGO: ShaderMaterial = preload("res://assets/materiales/entorno/m_musgo_estilizado.tres")

@export_group("Configuración General")
@export var semilla: int = 104729:
	set(valor):
		semilla = valor
		_solicitar_regeneracion()
@export var ruta_islas: NodePath = NodePath("../Islas")
@export var ruta_arboles: NodePath = NodePath("../Decoraciones/Arboles")
@export var ruta_rocas: NodePath = NodePath("../Decoraciones/Rocas")
@export var ruta_faroles: NodePath = NodePath("../Decoraciones/Faroles")

@export_group("Partículas Flotantes")
@export var habilitar_particulas_flotantes: bool = true:
	set(valor):
		habilitar_particulas_flotantes = valor
		_solicitar_regeneracion()
@export_range(10, 300, 1) var cantidad_particulas_flotantes: int = 80:
	set(valor):
		cantidad_particulas_flotantes = valor
		_solicitar_regeneracion()

@export_group("Luciérnagas Mágicas")
@export var habilitar_luciernagas: bool = true:
	set(valor):
		habilitar_luciernagas = valor
		_solicitar_regeneracion()
@export_range(8, 200, 1) var cantidad_luciernagas: int = 42:
	set(valor):
		cantidad_luciernagas = valor
		_solicitar_regeneracion()

@export_group("Hojas en el Suelo")
@export var habilitar_hojas_suelo: bool = true:
	set(valor):
		habilitar_hojas_suelo = valor
		_solicitar_regeneracion()
@export_range(0, 60, 1) var cantidad_hojas_por_arbol: int = 24:
	set(valor):
		cantidad_hojas_por_arbol = valor
		_solicitar_regeneracion()
@export_range(0, 500, 1) var cantidad_hojas_dispersas: int = 180:
	set(valor):
		cantidad_hojas_dispersas = valor
		_solicitar_regeneracion()

@export_group("Musgo Natural")
@export var habilitar_musgo: bool = true:
	set(valor):
		habilitar_musgo = valor
		_solicitar_regeneracion()
@export_range(0, 400, 1) var cantidad_parches_musgo: int = 160:
	set(valor):
		cantidad_parches_musgo = valor
		_solicitar_regeneracion()

@export_group("Acciones")
@export var regenerar_ambientacion: bool = false:
	set(valor):
		if valor:
			generar()
			regenerar_ambientacion = false

var _motes: CPUParticles3D = null
var _luciernagas: CPUParticles3D = null
var _hojas_mm: MultiMeshInstance3D = null
var _musgo_mm: MultiMeshInstance3D = null
var _mat_particula_inst: ShaderMaterial = null
var _mat_luciernaga_inst: ShaderMaterial = null
var _mat_hojas_inst: ShaderMaterial = null
var _mat_musgo_inst: ShaderMaterial = null
var _regen_pendiente: bool = false
var _factor_calidad_particulas: float = 1.0

static var _mesh_musgo_cache: ArrayMesh = null

func _ready() -> void:
	_duplicar_materiales()

	if not Engine.is_editor_hint() and is_inside_tree():
		var gfx := get_node_or_null("/root/GraphicsConfigManager")
		if is_instance_valid(gfx):
			if gfx.has_signal("calidad_particulas_cambiada") and not gfx.calidad_particulas_cambiada.is_connected(_on_calidad_particulas_cambiada):
				gfx.calidad_particulas_cambiada.connect(_on_calidad_particulas_cambiada)
			if gfx.has_method("obtener_factor_particulas"):
				_factor_calidad_particulas = clampf(float(gfx.obtener_factor_particulas()), 0.3, 1.0)
		var red_mgr := get_node_or_null("/root/RedManager")
		if is_instance_valid(red_mgr):
			if red_mgr.has_signal("reino_cambiado") and not red_mgr.reino_cambiado.is_connected(_on_reino_cambiado):
				red_mgr.reino_cambiado.connect(_on_reino_cambiado)
			if red_mgr.has_method("es_reino_espiritual_activo"):
				_aplicar_factor_fantasma(1.0 if red_mgr.es_reino_espiritual_activo() else 0.0)

	# Iniciar y pre-calentar partículas inmediatamente (sin esperar deferred) para que
	# ya estén flotando en pantalla desde el primer frame visible del nivel.
	var centro_ini: Vector3 = global_position if Engine.is_editor_hint() else _obtener_centro_seguimiento()
	_configurar_motes(centro_ini)
	_configurar_luciernagas(centro_ini)

	# Hojas y musgo se construyen en deferred cuando las islas ya terminaron su _ready().
	_generar_decoraciones_suelo.call_deferred()

func _duplicar_materiales() -> void:
	if _mat_particula_inst == null:
		_mat_particula_inst = MAT_PARTICULA_AMBIENTE.duplicate() as ShaderMaterial
	if _mat_luciernaga_inst == null:
		_mat_luciernaga_inst = MAT_LUCIERNAGA.duplicate() as ShaderMaterial
	if _mat_hojas_inst == null:
		_mat_hojas_inst = MAT_HOJAS_SUELO.duplicate() as ShaderMaterial
	if _mat_musgo_inst == null:
		_mat_musgo_inst = MAT_MUSGO.duplicate() as ShaderMaterial

func _on_reino_cambiado(es_fantasma: bool) -> void:
	_aplicar_factor_fantasma(1.0 if es_fantasma else 0.0)

func _on_calidad_particulas_cambiada(factor: float) -> void:
	_factor_calidad_particulas = clampf(factor, 0.3, 1.0)
	_aplicar_calidad_emisores()

func _aplicar_calidad_emisores() -> void:
	var target_motes: int = maxi(6, int(round(float(cantidad_particulas_flotantes) * _factor_calidad_particulas)))
	if is_instance_valid(_motes) and _motes.amount != target_motes:
		_motes.amount = target_motes
	var target_luc: int = maxi(4, int(round(float(cantidad_luciernagas) * _factor_calidad_particulas)))
	if is_instance_valid(_luciernagas) and _luciernagas.amount != target_luc:
		_luciernagas.amount = target_luc

func _aplicar_factor_fantasma(factor: float) -> void:
	for mat in [_mat_particula_inst, _mat_luciernaga_inst, _mat_hojas_inst, _mat_musgo_inst]:
		if is_instance_valid(mat):
			mat.set_shader_parameter("factor_fantasma", factor)

func _solicitar_regeneracion() -> void:
	if not is_inside_tree() or not is_node_ready() or _regen_pendiente:
		return
	_regen_pendiente = true
	_ejecutar_regeneracion_diferida.call_deferred()

func _ejecutar_regeneracion_diferida() -> void:
	_regen_pendiente = false
	if is_inside_tree():
		generar()

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var objetivo: Vector3 = _obtener_centro_seguimiento()
	var peso: float = clampf(delta * 4.5, 0.0, 1.0)
	if is_instance_valid(_motes):
		_motes.global_position = _motes.global_position.lerp(objetivo + Vector3(0.0, 3.2, 0.0), peso)
	if is_instance_valid(_luciernagas):
		_luciernagas.global_position = _luciernagas.global_position.lerp(objetivo + Vector3(0.0, 1.5, 0.0), peso)

func _obtener_centro_seguimiento() -> Vector3:
	var red_mgr := get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr):
		var es_fant: bool = red_mgr.has_method("es_reino_espiritual_activo") and red_mgr.es_reino_espiritual_activo()
		if es_fant and is_instance_valid(red_mgr.get("fantasma")):
			return (red_mgr.get("fantasma") as Node3D).global_position
		if not es_fant and is_instance_valid(red_mgr.get("jugador_vivo")):
			return (red_mgr.get("jugador_vivo") as Node3D).global_position
	if get_tree():
		var vivos := get_tree().get_nodes_in_group("vivos")
		if not vivos.is_empty() and vivos[0] is Node3D:
			return (vivos[0] as Node3D).global_position
		var jugadores := get_tree().get_nodes_in_group("jugadores")
		if not jugadores.is_empty() and jugadores[0] is Node3D:
			return (jugadores[0] as Node3D).global_position
		var escena := get_tree().current_scene
		if is_instance_valid(escena):
			var jug := escena.get_node_or_null("Jugador")
			if jug is Node3D:
				return (jug as Node3D).global_position
	var padre := get_parent()
	if is_instance_valid(padre):
		var jug_p := padre.get_node_or_null("Jugador")
		if jug_p is Node3D:
			return (jug_p as Node3D).global_position
	var cam := get_viewport().get_camera_3d()
	if is_instance_valid(cam):
		return cam.global_position + (-cam.global_transform.basis.z * 8.0)
	return global_position

func _generar_decoraciones_suelo() -> void:
	if not is_inside_tree():
		return
	var islas: Array[Node3D] = _recolectar_islas()
	var arboles: Array[Node3D] = _recolectar_hijos_3d(ruta_arboles)
	var rocas: Array[Node3D] = _recolectar_hijos_3d(ruta_rocas)
	var faroles: Array[Node3D] = _recolectar_hijos_3d(ruta_faroles)

	_configurar_hojas_suelo(islas, arboles)
	_configurar_musgo(islas, arboles, rocas, faroles)
	_hacer_rocas_mate(rocas)

	if not Engine.is_editor_hint():
		var red_mgr := get_node_or_null("/root/RedManager")
		if is_instance_valid(red_mgr) and red_mgr.has_method("es_reino_espiritual_activo"):
			_aplicar_factor_fantasma(1.0 if red_mgr.es_reino_espiritual_activo() else 0.0)

func generar() -> void:
	if not is_inside_tree():
		return
	_duplicar_materiales()

	var centro_ini: Vector3 = global_position if Engine.is_editor_hint() else _obtener_centro_seguimiento()
	_configurar_motes(centro_ini)
	_configurar_luciernagas(centro_ini)
	_generar_decoraciones_suelo()

func _obtener_o_crear_particulas(nombre: String) -> CPUParticles3D:
	var existente := get_node_or_null(nombre)
	if existente is CPUParticles3D:
		(existente as CPUParticles3D).owner = null
		return existente as CPUParticles3D
	var cp := CPUParticles3D.new()
	cp.name = nombre
	add_child(cp)
	cp.owner = null
	return cp

func _obtener_o_crear_multimesh(nombre: String) -> MultiMeshInstance3D:
	var existente := get_node_or_null(nombre)
	if existente is MultiMeshInstance3D:
		(existente as MultiMeshInstance3D).owner = null
		return existente as MultiMeshInstance3D
	var mm := MultiMeshInstance3D.new()
	mm.name = nombre
	add_child(mm)
	mm.owner = null
	return mm

func _crear_curva_escala_suave() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.0))
	c.add_point(Vector2(0.22, 1.0))
	c.add_point(Vector2(0.70, 1.0))
	c.add_point(Vector2(0.96, 0.0))
	c.add_point(Vector2(1.0, 0.0))
	return c

func _configurar_motes(centro_ini: Vector3) -> void:
	_motes = _obtener_o_crear_particulas("MotesAmbientales")
	_motes.emitting = false
	_motes.top_level = true
	_motes.global_position = centro_ini + Vector3(0.0, 3.2, 0.0)
	_motes.local_coords = false
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.ignore_occlusion_culling = true
	_motes.visibility_range_end = 0.0
	_motes.extra_cull_margin = 32.0
	if not _motes.is_in_group("sin_culling_distancia"):
		_motes.add_to_group("sin_culling_distancia")
	_motes.visibility_aabb = AABB(Vector3(-26, -12, -26), Vector3(52, 24, 52))
	_motes.amount = maxi(6, int(round(float(cantidad_particulas_flotantes) * _factor_calidad_particulas)))
	_motes.lifetime = 8.5
	_motes.preprocess = 8.5
	_motes.randomness = 0.65
	_motes.lifetime_randomness = 0.15

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.24, 0.66, 0.94, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 0),
		Color(1, 1, 1, 0.85),
		Color(1, 1, 1, 0.85),
		Color(1, 1, 1, 0),
		Color(1, 1, 1, 0),
	])
	_motes.color_ramp = grad
	_motes.scale_amount_curve = _crear_curva_escala_suave()

	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	qm.material = _mat_particula_inst
	_motes.mesh = qm

	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(14.0, 4.8, 14.0)
	_motes.direction = Vector3(0.4, 0.25, 0.2)
	_motes.spread = 110.0
	_motes.gravity = Vector3(0.05, 0.04, 0.03)
	_motes.initial_velocity_min = 0.12
	_motes.initial_velocity_max = 0.42
	_motes.tangential_accel_min = -0.18
	_motes.tangential_accel_max = 0.18
	_motes.damping_min = 0.05
	_motes.damping_max = 0.15
	_motes.scale_amount_min = 0.55
	_motes.scale_amount_max = 1.45
	_motes.visible = habilitar_particulas_flotantes
	if habilitar_particulas_flotantes:
		_motes.restart()
		_motes.emitting = true

func _configurar_luciernagas(centro_ini: Vector3) -> void:
	_luciernagas = _obtener_o_crear_particulas("LuciernagasMagicas")
	_luciernagas.emitting = false
	_luciernagas.top_level = true
	_luciernagas.global_position = centro_ini + Vector3(0.0, 1.5, 0.0)
	_luciernagas.local_coords = false
	_luciernagas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_luciernagas.ignore_occlusion_culling = true
	_luciernagas.visibility_range_end = 0.0
	_luciernagas.extra_cull_margin = 32.0
	if not _luciernagas.is_in_group("sin_culling_distancia"):
		_luciernagas.add_to_group("sin_culling_distancia")
	_luciernagas.visibility_aabb = AABB(Vector3(-22, -8, -22), Vector3(44, 16, 44))
	_luciernagas.amount = maxi(4, int(round(float(cantidad_luciernagas) * _factor_calidad_particulas)))
	_luciernagas.lifetime = 6.5
	_luciernagas.preprocess = 6.5
	_luciernagas.randomness = 0.8
	_luciernagas.lifetime_randomness = 0.15

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.24, 0.66, 0.94, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 0),
		Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 1.0),
		Color(1, 1, 1, 0),
		Color(1, 1, 1, 0),
	])
	_luciernagas.color_ramp = grad
	_luciernagas.scale_amount_curve = _crear_curva_escala_suave()

	var qm := QuadMesh.new()
	qm.size = Vector2(0.34, 0.34)
	qm.material = _mat_luciernaga_inst
	_luciernagas.mesh = qm

	_luciernagas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_luciernagas.emission_box_extents = Vector3(12.0, 2.3, 12.0)
	_luciernagas.direction = Vector3(0.0, 0.35, 0.0)
	_luciernagas.spread = 180.0
	_luciernagas.gravity = Vector3(0.0, 0.02, 0.0)
	_luciernagas.initial_velocity_min = 0.18
	_luciernagas.initial_velocity_max = 0.55
	_luciernagas.tangential_accel_min = -0.55
	_luciernagas.tangential_accel_max = 0.55
	_luciernagas.damping_min = 0.15
	_luciernagas.damping_max = 0.35
	_luciernagas.scale_amount_min = 0.65
	_luciernagas.scale_amount_max = 1.35
	_luciernagas.visible = habilitar_luciernagas
	if habilitar_luciernagas:
		_luciernagas.restart()
		_luciernagas.emitting = true

func _es_isla_estandar(isla: Node3D) -> bool:
	if isla.name.to_lower().contains("espiritual"):
		return false
	if "tipo_comportamiento" in isla and int(isla.tipo_comportamiento) != 0:
		return false
	if "disparador_objetivo" in isla and isla.disparador_objetivo != null:
		return false
	return true

func _recolectar_islas() -> Array[Node3D]:
	var resultado: Array[Node3D] = []
	var cont := get_node_or_null(ruta_islas)
	if is_instance_valid(cont):
		for hijo in cont.get_children():
			if hijo is Node3D and hijo.has_method("calcular_altura_en") and _es_isla_estandar(hijo as Node3D):
				resultado.append(hijo as Node3D)
	if resultado.is_empty() and get_tree():
		for nodo in get_tree().get_nodes_in_group("islas"):
			if nodo is Node3D and nodo.has_method("calcular_altura_en") and _es_isla_estandar(nodo as Node3D):
				resultado.append(nodo as Node3D)
	return resultado

func _recolectar_hijos_3d(ruta: NodePath) -> Array[Node3D]:
	var resultado: Array[Node3D] = []
	if ruta.is_empty():
		return resultado
	var cont := get_node_or_null(ruta)
	if is_instance_valid(cont):
		for hijo in cont.get_children():
			if hijo is Node3D:
				resultado.append(hijo as Node3D)
	return resultado

func _encontrar_isla_bajo(pos_mundo: Vector3, islas: Array[Node3D], max_r_elipse: float = 0.80) -> Dictionary:
	var mejor: Dictionary = {}
	var mejor_dist_elipse: float = INF
	for isla in islas:
		if not ("ancho" in isla and "largo" in isla):
			continue
		var p_loc: Vector3 = isla.to_local(pos_mundo)
		var rx: float = maxf(float(isla.ancho) * 0.5, 0.5)
		var rz: float = maxf(float(isla.largo) * 0.5, 0.5)
		var d_el: Vector2 = Vector2(p_loc.x / rx, p_loc.z / rz)
		var r_el: float = d_el.length()
		if r_el > max_r_elipse:
			continue
		if r_el < mejor_dist_elipse:
			var h_loc: float = float(isla.calcular_altura_en(Vector2(p_loc.x, p_loc.z)))
			var p_sup_mundo: Vector3 = isla.to_global(Vector3(p_loc.x, h_loc, p_loc.z))
			if absf(p_sup_mundo.y - pos_mundo.y) > 4.5:
				continue
			var n_loc: Vector3 = isla.calcular_normal_superficie_en(Vector2(p_loc.x, p_loc.z)) if isla.has_method("calcular_normal_superficie_en") else Vector3.UP
			var n_mundo: Vector3 = (isla.global_transform.basis * n_loc).normalized()
			if n_mundo.y < 0.72:
				continue
			mejor_dist_elipse = r_el
			mejor = {"isla": isla, "pos": p_sup_mundo, "normal": n_mundo, "r_elipse": r_el}
	return mejor

func _construir_basis_alineada(normal_mundo: Vector3, rot_y: float, escala: Vector3) -> Basis:
	var up_dir: Vector3 = normal_mundo.normalized()
	if up_dir.length_squared() < 0.001:
		up_dir = Vector3.UP
	var ref_vec: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var right_dir: Vector3 = ref_vec.cross(up_dir).normalized()
	var fwd_dir: Vector3 = up_dir.cross(right_dir).normalized()
	return (Basis(right_dir, up_dir, fwd_dir) * Basis(Vector3.UP, rot_y)).scaled(escala)

func _crear_malla_hoja_suelo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = 0.14
	var hl: float = 0.16
	# Hoja ligeramente curvada en Y para evitar z-fighting y darle volumen pictórico
	var v0 := Vector3(-hw, 0.004, -hl)
	var v1 := Vector3(hw, 0.010, -hl)
	var v2 := Vector3(hw, 0.002, hl)
	var v3 := Vector3(-hw, 0.014, hl)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(v1)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(v2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(v2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(v3)
	st.generate_normals()
	return st.commit()

func _crear_malla_musgo() -> ArrayMesh:
	if _mesh_musgo_cache != null:
		return _mesh_musgo_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Grupo orgánico de 3 pequeñas almohadillas redondeadas suaves (sin picos ni bordes duros)
	var almohadillas := [
		{"off": Vector3(0.0, 0.0, 0.0), "r": 0.24, "h": 0.055},
		{"off": Vector3(0.18, 0.0, 0.08), "r": 0.16, "h": 0.042},
		{"off": Vector3(-0.14, 0.0, 0.11), "r": 0.15, "h": 0.038},
	]
	var segs: int = 12
	for pad in almohadillas:
		var off: Vector3 = pad["off"]
		var r_ext: float = float(pad["r"])
		var r_mid: float = r_ext * 0.62
		var h_apex: float = float(pad["h"])
		var h_mid: float = h_apex * 0.72
		var apex := off + Vector3(0.0, h_apex, 0.0)
		for i in range(segs):
			var a0: float = float(i) * (TAU / float(segs))
			var a1: float = float(i + 1) * (TAU / float(segs))
			var wob0: float = 0.90 + 0.12 * sin(a0 * 3.0 + off.x * 5.0)
			var wob1: float = 0.90 + 0.12 * sin(a1 * 3.0 + off.x * 5.0)
			var m0 := off + Vector3(cos(a0) * r_mid * wob0, h_mid, sin(a0) * r_mid * wob0)
			var m1 := off + Vector3(cos(a1) * r_mid * wob1, h_mid, sin(a1) * r_mid * wob1)
			var e0 := off + Vector3(cos(a0) * r_ext * wob0, -0.02, sin(a0) * r_ext * wob0)
			var e1 := off + Vector3(cos(a1) * r_ext * wob1, -0.02, sin(a1) * r_ext * wob1)
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(apex)
			st.set_uv(Vector2(0.2, 0.60)); st.add_vertex(m1)
			st.set_uv(Vector2(0.8, 0.60)); st.add_vertex(m0)
			st.set_uv(Vector2(0.8, 0.60)); st.add_vertex(m0)
			st.set_uv(Vector2(0.2, 0.60)); st.add_vertex(m1)
			st.set_uv(Vector2(0.1, 0.0)); st.add_vertex(e1)
			st.set_uv(Vector2(0.8, 0.60)); st.add_vertex(m0)
			st.set_uv(Vector2(0.1, 0.0)); st.add_vertex(e1)
			st.set_uv(Vector2(0.9, 0.0)); st.add_vertex(e0)
	st.generate_normals()
	_mesh_musgo_cache = st.commit()
	return _mesh_musgo_cache

func _configurar_hojas_suelo(islas: Array[Node3D], arboles: Array[Node3D]) -> void:
	_hojas_mm = _obtener_o_crear_multimesh("HojasSueloMultiMesh")
	_hojas_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hojas_mm.material_override = _mat_hojas_inst
	_hojas_mm.ignore_occlusion_culling = true
	_hojas_mm.visibility_range_end = 0.0
	_hojas_mm.extra_cull_margin = 24.0
	if not _hojas_mm.is_in_group("sin_culling_distancia"):
		_hojas_mm.add_to_group("sin_culling_distancia")

	if not habilitar_hojas_suelo or islas.is_empty():
		_hojas_mm.visible = false
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla + 313

	var transforms: Array[Transform3D] = []
	var customs: Array[Color] = []

	# 1. Hojas agrupadas bajo cada árbol
	for arbol in arboles:
		var pos_a: Vector3 = arbol.global_position
		for _i in range(cantidad_hojas_por_arbol):
			var ang: float = rng.randf_range(0.0, TAU)
			var radio: float = lerpf(0.65, 3.85, pow(rng.randf(), 0.72))
			var cand := pos_a + Vector3(cos(ang) * radio, 0.0, sin(ang) * radio)
			var hit := _encontrar_isla_bajo(cand, islas)
			if hit.is_empty():
				continue
			var pos_final: Vector3 = (hit["pos"] as Vector3) + (hit["normal"] as Vector3) * rng.randf_range(0.018, 0.042)
			var esc: float = rng.randf_range(0.75, 1.42)
			var b := _construir_basis_alineada(hit["normal"] as Vector3, rng.randf_range(0.0, TAU), Vector3(esc, esc, esc))
			transforms.append(Transform3D(b, to_local(pos_final)))
			customs.append(Color(rng.randf(), rng.randf(), 0.0, 1.0))

	# 2. Hojas dispersas por la superficie de las islas
	var intentos_max: int = cantidad_hojas_dispersas * 3
	var colocadas: int = 0
	var intentos: int = 0
	while colocadas < cantidad_hojas_dispersas and intentos < intentos_max:
		intentos += 1
		var isla: Node3D = islas[rng.randi_range(0, islas.size() - 1)]
		if not ("ancho" in isla and "largo" in isla):
			continue
		var rx: float = maxf(float(isla.ancho) * 0.40, 0.5)
		var rz: float = maxf(float(isla.largo) * 0.40, 0.5)
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = sqrt(rng.randf())
		var p_loc_xz := Vector2(cos(ang) * rx * rad, sin(ang) * rz * rad)
		var h_loc: float = float(isla.calcular_altura_en(p_loc_xz))
		var n_loc: Vector3 = isla.calcular_normal_superficie_en(p_loc_xz) if isla.has_method("calcular_normal_superficie_en") else Vector3.UP
		var n_mundo: Vector3 = (isla.global_transform.basis * n_loc).normalized()
		if n_mundo.y < 0.78:
			continue
		var pos_w: Vector3 = isla.to_global(Vector3(p_loc_xz.x, h_loc, p_loc_xz.y)) + n_mundo * rng.randf_range(0.018, 0.04)
		var esc: float = rng.randf_range(0.68, 1.32)
		var b := _construir_basis_alineada(n_mundo, rng.randf_range(0.0, TAU), Vector3(esc, esc, esc))
		transforms.append(Transform3D(b, to_local(pos_w)))
		customs.append(Color(rng.randf(), rng.randf(), 0.0, 1.0))
		colocadas += 1

	_poblar_multimesh(_hojas_mm, _crear_malla_hoja_suelo(), transforms, customs)

func _configurar_musgo(islas: Array[Node3D], arboles: Array[Node3D], rocas: Array[Node3D], faroles: Array[Node3D]) -> void:
	_musgo_mm = _obtener_o_crear_multimesh("MusgoMultiMesh")
	_musgo_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_musgo_mm.material_override = _mat_musgo_inst
	_musgo_mm.ignore_occlusion_culling = true
	_musgo_mm.visibility_range_end = 0.0
	_musgo_mm.extra_cull_margin = 24.0
	if not _musgo_mm.is_in_group("sin_culling_distancia"):
		_musgo_mm.add_to_group("sin_culling_distancia")

	if not habilitar_musgo or islas.is_empty():
		_musgo_mm.visible = false
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla + 733

	var transforms: Array[Transform3D] = []
	var customs: Array[Color] = []

	var fuentes_sombra: Array[Dictionary] = []
	for a in arboles:
		fuentes_sombra.append({"pos": a.global_position, "r_min": 0.45, "r_max": 1.65, "cantidad": 2})
	for r in rocas:
		fuentes_sombra.append({"pos": r.global_position, "r_min": 0.35, "r_max": 1.25, "cantidad": 2})
	for f in faroles:
		fuentes_sombra.append({"pos": f.global_position, "r_min": 0.35, "r_max": 1.10, "cantidad": 1})

	for src in fuentes_sombra:
		var pos_s: Vector3 = src["pos"]
		var n_items: int = int(src["cantidad"])
		for _i in range(n_items):
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(float(src["r_min"]), float(src["r_max"]))
			var cand := pos_s + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
			var hit := _encontrar_isla_bajo(cand, islas, 0.74)
			if hit.is_empty():
				continue
			var isla_hit: Node3D = hit["isla"]
			if float(isla_hit.ancho) < 4.5 or float(isla_hit.largo) < 4.5:
				continue
			var pos_w: Vector3 = hit["pos"]
			if isla_hit.has_method("calcular_peso_camino_en") and float(isla_hit.calcular_peso_camino_en(pos_w)) > 0.20:
				continue
			var sx: float = rng.randf_range(0.55, 1.05)
			var sz: float = sx * rng.randf_range(0.80, 1.18)
			var sy: float = rng.randf_range(0.55, 0.95)
			var b := _construir_basis_alineada(hit["normal"] as Vector3, rng.randf_range(0.0, TAU), Vector3(sx, sy, sz))
			transforms.append(Transform3D(b, to_local(pos_w - (hit["normal"] as Vector3) * 0.012)))
			customs.append(Color(rng.randf(), 0.0, 0.0, 1.0))

	# Parches adicionales cerca de los bordes seguros y claros de las islas
	var intentos_m: int = cantidad_parches_musgo * 3
	var colocados: int = 0
	var intentos: int = 0
	while colocados < cantidad_parches_musgo and intentos < intentos_m:
		intentos += 1
		var isla: Node3D = islas[rng.randi_range(0, islas.size() - 1)]
		if not ("ancho" in isla and "largo" in isla):
			continue
		if float(isla.ancho) < 4.5 or float(isla.largo) < 4.5:
			continue
		var rx: float = maxf(float(isla.ancho) * 0.37, 0.5)
		var rz: float = maxf(float(isla.largo) * 0.37, 0.5)
		var ang: float = rng.randf_range(0.0, TAU)
		# Margen interior estricto (r_elipse <= 0.74) para que nunca cuelgue del borde
		var rad: float = lerpf(0.28, 1.0, pow(rng.randf(), 0.65))
		var p_loc_xz := Vector2(cos(ang) * rx * rad, sin(ang) * rz * rad)
		var h_loc: float = float(isla.calcular_altura_en(p_loc_xz))
		var pos_w: Vector3 = isla.to_global(Vector3(p_loc_xz.x, h_loc, p_loc_xz.y))
		if isla.has_method("calcular_peso_camino_en") and float(isla.calcular_peso_camino_en(pos_w)) > 0.20:
			continue
		var n_loc: Vector3 = isla.calcular_normal_superficie_en(p_loc_xz) if isla.has_method("calcular_normal_superficie_en") else Vector3.UP
		var n_mundo: Vector3 = (isla.global_transform.basis * n_loc).normalized()
		if n_mundo.y < 0.78:
			continue
		var sx: float = rng.randf_range(0.50, 0.98)
		var sz: float = sx * rng.randf_range(0.80, 1.18)
		var sy: float = rng.randf_range(0.50, 0.90)
		var b := _construir_basis_alineada(n_mundo, rng.randf_range(0.0, TAU), Vector3(sx, sy, sz))
		transforms.append(Transform3D(b, to_local(pos_w - n_mundo * 0.012)))
		customs.append(Color(rng.randf(), 0.0, 0.0, 1.0))
		colocados += 1

	_poblar_multimesh(_musgo_mm, _crear_malla_musgo(), transforms, customs)

func _hacer_rocas_mate(rocas: Array[Node3D]) -> void:
	var cache_mats: Dictionary = {}
	for roca in rocas:
		if not is_instance_valid(roca):
			continue
		for nodo in roca.find_children("*", "MeshInstance3D", true, false):
			var mi := nodo as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is BaseMaterial3D:
					var bm := mat as BaseMaterial3D
					var clave: int = bm.get_instance_id()
					if not cache_mats.has(clave):
						var dup := bm.duplicate() as BaseMaterial3D
						dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
						dup.metallic_specular = 0.0
						dup.roughness = 1.0
						dup.metallic = 0.0
						cache_mats[clave] = dup
					mi.set_surface_override_material(s, cache_mats[clave] as Material)

func _poblar_multimesh(nodo_mm: MultiMeshInstance3D, malla: Mesh, transforms: Array[Transform3D], customs: Array[Color]) -> void:
	if malla == null or transforms.is_empty():
		nodo_mm.visible = false
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = malla
	mm.instance_count = transforms.size()
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	for i in range(transforms.size()):
		var tf: Transform3D = transforms[i]
		mm.set_instance_transform(i, tf)
		mm.set_instance_custom_data(i, customs[i])
		var o: Vector3 = tf.origin
		min_p.x = minf(min_p.x, o.x)
		min_p.y = minf(min_p.y, o.y)
		min_p.z = minf(min_p.z, o.z)
		max_p.x = maxf(max_p.x, o.x)
		max_p.y = maxf(max_p.y, o.y)
		max_p.z = maxf(max_p.z, o.z)
	var aabb := AABB(min_p - Vector3(1.0, 0.5, 1.0), (max_p - min_p) + Vector3(2.0, 1.5, 2.0))
	mm.custom_aabb = aabb
	nodo_mm.custom_aabb = aabb
	nodo_mm.multimesh = mm
	nodo_mm.visible = true
