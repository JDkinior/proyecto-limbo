extends RefCounted
class_name AnimacionPersonajeHelper

## Helper compartido de parpadeo ocular, micro-animaciones de reposo (fidgets)
## y animaciones esqueléticas procedurales (salto, caída, planeo, aterrizaje)
## para El Vivo y El Fantasma.

const SHADER_OJOS_PARPADEO: Shader = preload("res://shaders/characters/ojos_parpadeo.gdshader")

const DURACION_CIERRE_PARPADEO: float = 0.055
const DURACION_MANTEN_PARPADEO: float = 0.030
const DURACION_APERTURA_PARPADEO: float = 0.085
const DURACION_TOTAL_PARPADEO: float = DURACION_CIERRE_PARPADEO + DURACION_MANTEN_PARPADEO + DURACION_APERTURA_PARPADEO
const PAUSA_DOBLE_PARPADEO: float = 0.10

const HUESOS_POSICION_ANIMADA: Array[String] = ["Cuerpo", "Brazo.L", "Brazo.R"]

const INTERACCIONES_PAREJA: Array[String] = [
	"pareja_saludo",
	"pareja_susto_risa",
	"pareja_baile",
	"pareja_reverencia",
	"pareja_particula_curiosa",
	"pareja_vueltas_mareo",
	"pareja_escondite_susto"
]

const DURACIONES_INTERACCION_PAREJA: Dictionary = {
	"corazon_inicio": 2.40,
	"pareja_saludo": 2.80,
	"pareja_susto_risa": 3.00,
	"pareja_baile": 3.20,
	"pareja_reverencia": 2.60,
	"pareja_particula_curiosa": 4.80,
	"pareja_vueltas_mareo": 5.20,
	"pareja_escondite_susto": 4.80
}

var factor_parpadeo: float = 0.0

var _modelo: Node3D = null
var _skeleton: Skeleton3D = null
var _mesh_personaje: MeshInstance3D = null

var _superficie_ojos: int = 0
var _centro_ojos_rest: Vector3 = Vector3(0.0, -0.075, 0.855)
var _separacion_media_ojos: float = 0.307
var _peso_cuerpo: float = 0.5
var _peso_cadera: float = 0.5
var _idx_cuerpo: int = -1
var _idx_cadera: int = -1
var _inv_rest_cuerpo: Transform3D = Transform3D.IDENTITY
var _inv_rest_cadera: Transform3D = Transform3D.IDENTITY

var _tiempo_proximo_parpadeo: float = 2.5
var _en_parpadeo: bool = false
var _tiempo_parpadeo: float = 0.0
var _parpadeo_doble_pendiente: bool = false
var _pausa_doble_restante: float = 0.0

var _fidgets_disponibles: Array[String] = []
var _bolsa_fidgets: Array[String] = []
var _fidget_actual: String = ""
var _ultimo_fidget: String = ""
var _tiempo_quieto_para_fidget: float = 4.5
var _ojos_cerrados_forzados: bool = false

# ─────────────────────────────────────────────────────────────────────────────
# PARPADEO OCULAR 3D (SHADER SINCRONIZADO CON ESQUELETO)
# ─────────────────────────────────────────────────────────────────────────────

func configurar_parpadeo(
	modelo: Node3D,
	superficie_ojos: int,
	centro_ojos_rest: Vector3,
	separacion_media: float,
	peso_cuerpo: float,
	peso_cadera: float
) -> void:
	_modelo = modelo
	_superficie_ojos = superficie_ojos
	_centro_ojos_rest = centro_ojos_rest
	_separacion_media_ojos = separacion_media
	_peso_cuerpo = peso_cuerpo
	_peso_cadera = peso_cadera
	_tiempo_proximo_parpadeo = randf_range(1.6, 3.8)
	_tiempo_quieto_para_fidget = randf_range(3.5, 6.2)

	if not is_instance_valid(_modelo):
		return

	_skeleton = _modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	if not is_instance_valid(_skeleton):
		return

	for hijo in _skeleton.get_children():
		if hijo is MeshInstance3D and hijo.mesh != null:
			_mesh_personaje = hijo as MeshInstance3D
			break
	if not is_instance_valid(_mesh_personaje):
		_mesh_personaje = _modelo.find_child("*", true, false) as MeshInstance3D

	_idx_cuerpo = _skeleton.find_bone("Cuerpo")
	_idx_cadera = _skeleton.find_bone("Cadera")
	if _idx_cuerpo >= 0:
		_inv_rest_cuerpo = _skeleton.get_bone_global_rest(_idx_cuerpo).affine_inverse()
	if _idx_cadera >= 0:
		_inv_rest_cadera = _skeleton.get_bone_global_rest(_idx_cadera).affine_inverse()

	if is_instance_valid(_mesh_personaje) and _mesh_personaje.mesh != null:
		if _superficie_ojos >= 0 and _superficie_ojos < _mesh_personaje.mesh.get_surface_count():
			var mat := ShaderMaterial.new()
			mat.shader = SHADER_OJOS_PARPADEO
			mat.set_shader_parameter("centro_ojos", _centro_ojos_rest)
			mat.set_shader_parameter("separacion_media_ojos", _separacion_media_ojos)
			mat.set_shader_parameter("eje_arriba_ojos", Vector3.UP)
			mat.set_shader_parameter("eje_derecho_ojos", Vector3.RIGHT)
			mat.set_shader_parameter("factor_parpadeo", 0.0)
			_mesh_personaje.set_surface_override_material(_superficie_ojos, mat)

func _obtener_material_ojos() -> ShaderMaterial:
	if not is_instance_valid(_mesh_personaje):
		return null
	var mat := _mesh_personaje.get_surface_override_material(_superficie_ojos)
	if mat is ShaderMaterial:
		return mat as ShaderMaterial
	return null

func forzar_parpadeo(doble: bool = false) -> void:
	_en_parpadeo = true
	_tiempo_parpadeo = 0.0
	_pausa_doble_restante = 0.0
	_parpadeo_doble_pendiente = doble

func establecer_ojos_cerrados(cerrados: bool) -> void:
	_ojos_cerrados_forzados = cerrados
	if cerrados:
		_en_parpadeo = false
		_pausa_doble_restante = 0.0
		_parpadeo_doble_pendiente = false

func resetear_parpadeo() -> void:
	_ojos_cerrados_forzados = false
	_en_parpadeo = false
	_tiempo_parpadeo = 0.0
	_parpadeo_doble_pendiente = false
	_pausa_doble_restante = 0.0
	factor_parpadeo = 0.0
	_tiempo_proximo_parpadeo = randf_range(1.6, 3.8)
	var mat := _obtener_material_ojos()
	if is_instance_valid(mat):
		mat.set_shader_parameter("factor_parpadeo", 0.0)

func actualizar_parpadeo(delta: float) -> void:
	if _ojos_cerrados_forzados:
		factor_parpadeo = move_toward(factor_parpadeo, 1.0, 5.5 * delta)
	elif _en_parpadeo:
		_tiempo_parpadeo += delta
		if _tiempo_parpadeo < DURACION_CIERRE_PARPADEO:
			factor_parpadeo = _tiempo_parpadeo / DURACION_CIERRE_PARPADEO
		elif _tiempo_parpadeo < (DURACION_CIERRE_PARPADEO + DURACION_MANTEN_PARPADEO):
			factor_parpadeo = 1.0
		elif _tiempo_parpadeo < DURACION_TOTAL_PARPADEO:
			var t_ap := (_tiempo_parpadeo - DURACION_CIERRE_PARPADEO - DURACION_MANTEN_PARPADEO) / DURACION_APERTURA_PARPADEO
			factor_parpadeo = 1.0 - t_ap
		else:
			factor_parpadeo = 0.0
			_en_parpadeo = false
			_tiempo_parpadeo = 0.0
			if _parpadeo_doble_pendiente:
				_parpadeo_doble_pendiente = false
				_pausa_doble_restante = PAUSA_DOBLE_PARPADEO
			else:
				_tiempo_proximo_parpadeo = randf_range(2.4, 5.2)
	elif _pausa_doble_restante > 0.0:
		_pausa_doble_restante -= delta
		factor_parpadeo = move_toward(factor_parpadeo, 0.0, 8.0 * delta)
		if _pausa_doble_restante <= 0.0:
			_pausa_doble_restante = 0.0
			_en_parpadeo = true
			_tiempo_parpadeo = 0.0
	else:
		factor_parpadeo = move_toward(factor_parpadeo, 0.0, 8.0 * delta)
		_tiempo_proximo_parpadeo -= delta
		if _tiempo_proximo_parpadeo <= 0.0:
			forzar_parpadeo(randf() < 0.22)

	var mat := _obtener_material_ojos()
	if not is_instance_valid(mat):
		return

	mat.set_shader_parameter("factor_parpadeo", factor_parpadeo)

	if is_instance_valid(_skeleton) and (_idx_cuerpo >= 0 or _idx_cadera >= 0):
		var m_cuerpo: Transform3D = (_skeleton.get_bone_global_pose(_idx_cuerpo) * _inv_rest_cuerpo) if _idx_cuerpo >= 0 else Transform3D.IDENTITY
		var m_cadera: Transform3D = (_skeleton.get_bone_global_pose(_idx_cadera) * _inv_rest_cadera) if _idx_cadera >= 0 else Transform3D.IDENTITY
		var centro: Vector3 = (m_cuerpo * _centro_ojos_rest) * _peso_cuerpo + (m_cadera * _centro_ojos_rest) * _peso_cadera
		var eje_arriba: Vector3 = ((m_cuerpo.basis * Vector3.UP) * _peso_cuerpo + (m_cadera.basis * Vector3.UP) * _peso_cadera)
		var eje_derecho: Vector3 = ((m_cuerpo.basis * Vector3.RIGHT) * _peso_cuerpo + (m_cadera.basis * Vector3.RIGHT) * _peso_cadera)
		if not eje_arriba.is_zero_approx():
			eje_arriba = eje_arriba.normalized()
		else:
			eje_arriba = Vector3.UP
		if not eje_derecho.is_zero_approx():
			eje_derecho = eje_derecho.normalized()
		else:
			eje_derecho = Vector3.RIGHT
		mat.set_shader_parameter("centro_ojos", centro)
		mat.set_shader_parameter("eje_arriba_ojos", eje_arriba)
		mat.set_shader_parameter("eje_derecho_ojos", eje_derecho)

# ─────────────────────────────────────────────────────────────────────────────
# MICRO-ANIMACIONES DE REPOSO (IDLE FIDGETS)
# ─────────────────────────────────────────────────────────────────────────────

func configurar_fidgets(nombres: Array[String]) -> void:
	_fidgets_disponibles = nombres.duplicate()
	_bolsa_fidgets.clear()
	_fidget_actual = ""
	_ultimo_fidget = ""
	_tiempo_quieto_para_fidget = randf_range(3.5, 6.2)

func esta_en_fidget() -> bool:
	return not _fidget_actual.is_empty()

func obtener_fidget_actual() -> String:
	return _fidget_actual

func cancelar_fidget() -> void:
	_fidget_actual = ""
	_tiempo_quieto_para_fidget = randf_range(3.5, 6.2)

func actualizar_fidget_idle(delta: float, anim_player: AnimationPlayer) -> String:
	if _fidgets_disponibles.is_empty() or not is_instance_valid(anim_player):
		return ""

	if not _fidget_actual.is_empty():
		if anim_player.current_animation == _fidget_actual and anim_player.is_playing():
			return _fidget_actual
		_fidget_actual = ""
		_tiempo_quieto_para_fidget = randf_range(3.8, 6.8)
		return ""

	_tiempo_quieto_para_fidget -= delta
	if _tiempo_quieto_para_fidget <= 0.0:
		if _bolsa_fidgets.is_empty():
			for nom in _fidgets_disponibles:
				if anim_player.has_animation(nom):
					_bolsa_fidgets.append(nom)
			_bolsa_fidgets.shuffle()
			if _bolsa_fidgets.size() > 1 and _bolsa_fidgets[0] == _ultimo_fidget:
				var idx_swap: int = randi_range(1, _bolsa_fidgets.size() - 1)
				var tmp: String = _bolsa_fidgets[0]
				_bolsa_fidgets[0] = _bolsa_fidgets[idx_swap]
				_bolsa_fidgets[idx_swap] = tmp
		if _bolsa_fidgets.is_empty():
			_tiempo_quieto_para_fidget = randf_range(3.8, 6.8)
			return ""

		var elegido: String = _bolsa_fidgets.pop_front()
		if not anim_player.has_animation(elegido):
			_tiempo_quieto_para_fidget = 0.0
			return ""
		_fidget_actual = elegido
		_ultimo_fidget = elegido
		if elegido == "idle_mirar":
			forzar_parpadeo(false)
		return _fidget_actual

	return ""

# ─────────────────────────────────────────────────────────────────────────────
# CONSTRUCCIÓN DE ANIMACIONES ESQUELÉTICAS EN ESPACIO DEL MODELO
# ─────────────────────────────────────────────────────────────────────────────

static func calcular_rotacion_hueso_modelo(skel: Skeleton3D, bone_idx: int, rot_deg: Vector3) -> Quaternion:
	var rest_local_q: Quaternion = skel.get_bone_rest(bone_idx).basis.get_rotation_quaternion()
	var rest_global_q: Quaternion = skel.get_bone_global_rest(bone_idx).basis.get_rotation_quaternion()
	var delta_model_q := Quaternion.from_euler(Vector3(
		deg_to_rad(rot_deg.x),
		deg_to_rad(rot_deg.y),
		deg_to_rad(rot_deg.z)
	))
	var delta_local_q: Quaternion = rest_global_q.inverse() * delta_model_q * rest_global_q
	return (rest_local_q * delta_local_q).normalized()

static func construir_animacion_huesos(
	anim_player: AnimationPlayer,
	skel: Skeleton3D,
	duracion: float,
	loop_mode: Animation.LoopMode,
	keyframes: Array[Dictionary]
) -> Animation:
	var anim := Animation.new()
	anim.length = duracion
	anim.loop_mode = loop_mode

	var root_node: Node = anim_player.get_node_or_null(anim_player.root_node)
	var skel_path: String = String(root_node.get_path_to(skel)) if is_instance_valid(root_node) else skel.name
	var scale_inv: float = (1.0 / skel.motion_scale) if skel.motion_scale != 0.0 else 1.0

	var bone_count: int = skel.get_bone_count()
	for i in range(bone_count):
		var bone_name: String = skel.get_bone_name(i)
		var track_idx: int = anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track_idx, NodePath("%s:%s" % [skel_path, bone_name]))
		anim.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)

		for kf in keyframes:
			var t: float = float(kf["t"])
			var rot_dict: Dictionary = kf.get("rot", {})
			var rot_deg: Vector3 = rot_dict.get(bone_name, Vector3.ZERO)
			var q: Quaternion = calcular_rotacion_hueso_modelo(skel, i, rot_deg)
			anim.rotation_track_insert_key(track_idx, t, q)

	for bone_name in HUESOS_POSICION_ANIMADA:
		var b_idx: int = skel.find_bone(bone_name)
		if b_idx < 0:
			continue
		var pos_track_idx: int = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(pos_track_idx, NodePath("%s:%s" % [skel_path, bone_name]))
		anim.track_set_interpolation_type(pos_track_idx, Animation.INTERPOLATION_CUBIC)
		var rest_origin: Vector3 = skel.get_bone_rest(b_idx).origin

		for kf in keyframes:
			var t: float = float(kf["t"])
			var pos_dict: Dictionary = kf.get("pos", {})
			var offset: Vector3 = pos_dict.get(bone_name, Vector3.ZERO)
			anim.position_track_insert_key(pos_track_idx, t, (rest_origin + offset) * scale_inv)

	return anim

static func _preparar_libreria_instancia(anim_player: AnimationPlayer) -> AnimationLibrary:
	var lib: AnimationLibrary
	if anim_player.has_animation_library(""):
		var existente := anim_player.get_animation_library("")
		lib = existente.duplicate(true) as AnimationLibrary
		anim_player.remove_animation_library("")
	else:
		lib = AnimationLibrary.new()
	anim_player.add_animation_library("", lib)
	return lib

static func _registrar_en_libreria(lib: AnimationLibrary, nombre: String, anim: Animation) -> void:
	if lib.has_animation(nombre):
		lib.remove_animation(nombre)
	lib.add_animation(nombre, anim)

# ─────────────────────────────────────────────────────────────────────────────
# CATÁLOGO DE ANIMACIONES DE EL VIVO
# ─────────────────────────────────────────────────────────────────────────────

static func registrar_animaciones_vivo(anim_player: AnimationPlayer, skel: Skeleton3D) -> void:
	if not is_instance_valid(anim_player) or not is_instance_valid(skel):
		return
	var lib := _preparar_libreria_instancia(anim_player)

	# 1. salto_subida: Impulso asimétrico con pierna izquierda arriba, derecha atrás y brazos en alto
	_registrar_en_libreria(lib, "salto_subida", construir_animacion_huesos(
		anim_player, skel, 0.42, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(8, 0, 0),
					"Antebrazo.L": Vector3(0, 12, -16),
					"Antebrazo.R": Vector3(0, -12, 16),
					"Pierna.L.001": Vector3(-28, 0, 6),
					"Pierna.R.001": Vector3(22, 0, -6),
					"Pelo": Vector3(14, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.05, 0)}
			},
			{
				"t": 0.14,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 0),
					"Antebrazo.L": Vector3(0, -20, 58),
					"Antebrazo.R": Vector3(0, 16, -48),
					"Pierna.L.001": Vector3(-60, 0, 8),
					"Pierna.R.001": Vector3(48, 0, -6),
					"Pelo": Vector3(-28, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 0.42,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Antebrazo.L": Vector3(0, -14, 52),
					"Antebrazo.R": Vector3(0, 14, -44),
					"Pierna.L.001": Vector3(-44, 0, 10),
					"Pierna.R.001": Vector3(32, 0, -10),
					"Pelo": Vector3(-12, 0, 0)
				}
			}
		]
	))

	# 2. doble_salto: Recogida aérea, apertura en V-estrella y tijera acrobática
	_registrar_en_libreria(lib, "doble_salto", construir_animacion_huesos(
		anim_player, skel, 0.48, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(14, 0, 0),
					"Antebrazo.L": Vector3(0, -34, 14),
					"Antebrazo.R": Vector3(0, 34, -14),
					"Pierna.L.001": Vector3(-56, 0, 6),
					"Pierna.R.001": Vector3(-56, 0, -6),
					"Pelo": Vector3(18, 0, 0)
				}
			},
			{
				"t": 0.14,
				"rot": {
					"Cuerpo": Vector3(-12, 0, 0),
					"Antebrazo.L": Vector3(0, -8, 68),
					"Antebrazo.R": Vector3(0, 8, -68),
					"Pierna.L.001": Vector3(-58, 0, 26),
					"Pierna.R.001": Vector3(52, 0, -26),
					"Pelo": Vector3(-40, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 0.28,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 8),
					"Antebrazo.L": Vector3(0, -10, 56),
					"Antebrazo.R": Vector3(0, 10, -70),
					"Pierna.L.001": Vector3(46, 0, 22),
					"Pierna.R.001": Vector3(-58, 0, -22),
					"Pelo": Vector3(-18, 0, 10)
				}
			},
			{
				"t": 0.48,
				"rot": {
					"Cuerpo": Vector3(2, 0, 0),
					"Antebrazo.L": Vector3(0, -10, 52),
					"Antebrazo.R": Vector3(0, 10, -52),
					"Pierna.L.001": Vector3(16, 0, 14),
					"Pierna.R.001": Vector3(-28, 0, -14),
					"Pelo": Vector3(14, 0, 0)
				}
			}
		]
	))

	# 3. salto_caida: Brazos arriba atajando aire y pataleo listo para aterrizar
	_registrar_en_libreria(lib, "salto_caida", construir_animacion_huesos(
		anim_player, skel, 0.56, Animation.LOOP_LINEAR, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(8, 0, 0),
					"Antebrazo.L": Vector3(0, -8, 52),
					"Antebrazo.R": Vector3(0, 8, -62),
					"Pierna.L.001": Vector3(-22, 0, 16),
					"Pierna.R.001": Vector3(12, 0, -16),
					"Pelo": Vector3(28, 0, 0)
				}
			},
			{
				"t": 0.28,
				"rot": {
					"Cuerpo": Vector3(8, 0, 0),
					"Antebrazo.L": Vector3(0, -8, 62),
					"Antebrazo.R": Vector3(0, 8, -52),
					"Pierna.L.001": Vector3(12, 0, 16),
					"Pierna.R.001": Vector3(-22, 0, -16),
					"Pelo": Vector3(38, 0, 0)
				}
			},
			{
				"t": 0.56,
				"rot": {
					"Cuerpo": Vector3(8, 0, 0),
					"Antebrazo.L": Vector3(0, -8, 52),
					"Antebrazo.R": Vector3(0, 8, -62),
					"Pierna.L.001": Vector3(-22, 0, 16),
					"Pierna.R.001": Vector3(12, 0, -16),
					"Pelo": Vector3(28, 0, 0)
				}
			}
		]
	))

	# 4. aterrizaje: Amortiguación rápida de rodillas, pies y brazos
	_registrar_en_libreria(lib, "aterrizaje", construir_animacion_huesos(
		anim_player, skel, 0.22, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Antebrazo.L": Vector3(0, 12, 20),
					"Antebrazo.R": Vector3(0, -12, -20),
					"Pierna.L.001": Vector3(-18, 0, 14),
					"Pierna.R.001": Vector3(-18, 0, -14),
					"Pelo": Vector3(22, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.06, 0)}
			},
			{
				"t": 0.22,
				"rot": {}
			}
		]
	))

	# 5. idle_mirar: Mira curioso a izquierda y derecha manteniendo los pies plantados
	_registrar_en_libreria(lib, "idle_mirar", construir_animacion_huesos(
		anim_player, skel, 2.20, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(0, 18, -6),
					"Cadera": Vector3(0, 14, 0),
					"Pierna.L.001": Vector3(0, -14, 0),
					"Pierna.R.001": Vector3(0, -14, 0),
					"Antebrazo.L": Vector3(0, -8, 12),
					"Antebrazo.R": Vector3(0, 10, -8),
					"Pelo": Vector3(0, 26, -6)
				}
			},
			{
				"t": 0.85,
				"rot": {
					"Cuerpo": Vector3(0, 18, -6),
					"Cadera": Vector3(0, 14, 0),
					"Pierna.L.001": Vector3(0, -14, 0),
					"Pierna.R.001": Vector3(0, -14, 0),
					"Antebrazo.L": Vector3(0, -8, 12),
					"Antebrazo.R": Vector3(0, 10, -8),
					"Pelo": Vector3(0, 22, -4)
				}
			},
			{
				"t": 1.40,
				"rot": {
					"Cuerpo": Vector3(0, -18, 6),
					"Cadera": Vector3(0, -14, 0),
					"Pierna.L.001": Vector3(0, 14, 0),
					"Pierna.R.001": Vector3(0, 14, 0),
					"Antebrazo.L": Vector3(0, -10, 8),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(0, -26, 6)
				}
			},
			{
				"t": 1.80,
				"rot": {
					"Cuerpo": Vector3(0, -18, 6),
					"Cadera": Vector3(0, -14, 0),
					"Pierna.L.001": Vector3(0, 14, 0),
					"Pierna.R.001": Vector3(0, 14, 0),
					"Antebrazo.L": Vector3(0, -10, 8),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(0, -22, 4)
				}
			},
			{"t": 2.20, "rot": {}}
		]
	))

	# 6. idle_pie: Golpecito rítmico con el pie derecho e inclinación simpática
	_registrar_en_libreria(lib, "idle_pie", construir_animacion_huesos(
		anim_player, skel, 1.80, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.30,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Antebrazo.L": Vector3(0, 0, 14),
					"Antebrazo.R": Vector3(0, 0, -8),
					"Pierna.R.001": Vector3(-30, 0, 0),
					"Pelo": Vector3(-8, 0, -10)
				}
			},
			{
				"t": 0.55,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Antebrazo.L": Vector3(0, 0, 12),
					"Antebrazo.R": Vector3(0, 0, -6),
					"Pierna.R.001": Vector3(0, 0, 0),
					"Pelo": Vector3(4, 0, -6)
				}
			},
			{
				"t": 0.85,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Antebrazo.L": Vector3(0, 0, 14),
					"Antebrazo.R": Vector3(0, 0, -8),
					"Pierna.R.001": Vector3(-30, 0, 0),
					"Pelo": Vector3(-8, 0, -10)
				}
			},
			{
				"t": 1.15,
				"rot": {
					"Cuerpo": Vector3(0, 0, -6),
					"Antebrazo.L": Vector3(0, 0, 10),
					"Antebrazo.R": Vector3(0, 0, -4),
					"Pierna.R.001": Vector3(0, 0, 0),
					"Pelo": Vector3(4, 0, -4)
				}
			},
			{"t": 1.80, "rot": {}}
		]
	))

	# 7. idle_estirar: Estiramiento alegre hacia arriba con brazos y copete
	_registrar_en_libreria(lib, "idle_estirar", construir_animacion_huesos(
		anim_player, skel, 2.00, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.55,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 0),
					"Antebrazo.L": Vector3(0, -10, 50),
					"Antebrazo.R": Vector3(0, 10, -50),
					"Pelo": Vector3(-16, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 1.00,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 5),
					"Antebrazo.L": Vector3(0, -10, 56),
					"Antebrazo.R": Vector3(0, 10, -46),
					"Pelo": Vector3(-16, 0, 8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 1.40,
				"rot": {
					"Cuerpo": Vector3(-8, 0, -5),
					"Antebrazo.L": Vector3(0, -10, 46),
					"Antebrazo.R": Vector3(0, 10, -56),
					"Pelo": Vector3(-16, 0, -8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{"t": 2.00, "rot": {}}
		]
	))

	# 8. corazon_inicio: Sorpresa feliz y balanceo cariñoso al empezar a sacar corazones
	_registrar_en_libreria(lib, "corazon_inicio", construir_animacion_huesos(
		anim_player, skel, 2.40, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(-4, 0, -8),
					"Antebrazo.L": Vector3(0, -24, 44),
					"Antebrazo.R": Vector3(0, 24, -44),
					"Pierna.L.001": Vector3(-24, 0, 4),
					"Pelo": Vector3(-12, 0, -10)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 8),
					"Antebrazo.L": Vector3(0, -24, 38),
					"Antebrazo.R": Vector3(0, 24, -48),
					"Pierna.R.001": Vector3(-24, 0, -4),
					"Pelo": Vector3(-12, 0, 10)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 1.70,
				"rot": {
					"Cuerpo": Vector3(-3, 0, -6),
					"Antebrazo.L": Vector3(0, -20, 42),
					"Antebrazo.R": Vector3(0, 20, -36),
					"Pierna.L.001": Vector3(-18, 0, 4),
					"Pelo": Vector3(-10, 0, -8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{"t": 2.40, "rot": {}}
		]
	))

	# 9. pareja_saludo: Vivo saluda primero con la mano derecha y luego asiente al saludo del Fantasma
	_registrar_en_libreria(lib, "pareja_saludo", construir_animacion_huesos(
		anim_player, skel, 2.80, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.30,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Antebrazo.R": Vector3(0, 20, -54),
					"Antebrazo.L": Vector3(0, -6, 12),
					"Pierna.L.001": Vector3(-20, 0, 4),
					"Pelo": Vector3(-8, 0, -10)
				}
			},
			{
				"t": 0.60,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Antebrazo.R": Vector3(0, 20, -34),
					"Antebrazo.L": Vector3(0, -6, 12),
					"Pierna.L.001": Vector3(-16, 0, 4),
					"Pelo": Vector3(-6, 0, -8)
				}
			},
			{
				"t": 0.90,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Antebrazo.R": Vector3(0, 20, -58),
					"Antebrazo.L": Vector3(0, -6, 12),
					"Pierna.L.001": Vector3(-20, 0, 4),
					"Pelo": Vector3(-8, 0, -10)
				}
			},
			{
				"t": 1.25,
				"rot": {
					"Cuerpo": Vector3(0, 0, -6),
					"Antebrazo.R": Vector3(0, 18, -34),
					"Pierna.L.001": Vector3(0, 0, 0),
					"Pelo": Vector3(-4, 0, -6)
				}
			},
			{
				"t": 1.70,
				"rot": {
					"Cuerpo": Vector3(10, 0, 4),
					"Antebrazo.L": Vector3(0, -10, 18),
					"Antebrazo.R": Vector3(0, 10, -18),
					"Pelo": Vector3(14, 0, 4)
				}
			},
			{
				"t": 2.15,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 2),
					"Antebrazo.L": Vector3(0, -8, 12),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(-10, 0, 2)
				}
			},
			{"t": 2.80, "rot": {}}
		]
	))

	# 10. pareja_susto_risa: Fantasma hace "BOO!" y Vivo da un saltito sorprendido y se ríe
	_registrar_en_libreria(lib, "pareja_susto_risa", construir_animacion_huesos(
		anim_player, skel, 3.00, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.50,
				"rot": {
					"Cuerpo": Vector3(4, 0, -4),
					"Pelo": Vector3(4, 0, -4)
				}
			},
			{
				"t": 0.72,
				"rot": {
					"Cuerpo": Vector3(-14, 0, 0),
					"Antebrazo.L": Vector3(0, -14, 58),
					"Antebrazo.R": Vector3(0, 14, -58),
					"Pierna.L.001": Vector3(-26, 0, 8),
					"Pierna.R.001": Vector3(-26, 0, -8),
					"Pelo": Vector3(-32, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.06, 0)}
			},
			{
				"t": 1.15,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Antebrazo.L": Vector3(0, -10, 24),
					"Antebrazo.R": Vector3(0, 10, -24),
					"Pelo": Vector3(12, 0, 0)
				}
			},
			{
				"t": 1.60,
				"rot": {
					"Cuerpo": Vector3(8, 0, -7),
					"Antebrazo.L": Vector3(0, -16, 32),
					"Antebrazo.R": Vector3(0, 16, -24),
					"Pierna.L.001": Vector3(-16, 0, 0),
					"Pelo": Vector3(-10, 0, -8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.05,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 7),
					"Antebrazo.L": Vector3(0, -16, 24),
					"Antebrazo.R": Vector3(0, 16, -32),
					"Pierna.R.001": Vector3(-16, 0, 0),
					"Pelo": Vector3(-10, 0, 8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.45,
				"rot": {
					"Cuerpo": Vector3(6, 0, -5),
					"Antebrazo.L": Vector3(0, -12, 26),
					"Antebrazo.R": Vector3(0, 12, -26),
					"Pelo": Vector3(8, 0, -5)
				}
			},
			{"t": 3.00, "rot": {}}
		]
	))

	# 11. pareja_baile: Baile sincronizado de 4 tiempos + festejo final
	_registrar_en_libreria(lib, "pareja_baile", construir_animacion_huesos(
		anim_player, skel, 3.20, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Antebrazo.L": Vector3(0, -10, 48),
					"Antebrazo.R": Vector3(0, 10, -14),
					"Pierna.R.001": Vector3(-24, 0, -6),
					"Pelo": Vector3(-8, 0, -14)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(0, 0, 10),
					"Antebrazo.L": Vector3(0, -10, 14),
					"Antebrazo.R": Vector3(0, 10, -48),
					"Pierna.L.001": Vector3(-24, 0, 6),
					"Pelo": Vector3(-8, 0, 14)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Antebrazo.L": Vector3(0, -10, 48),
					"Antebrazo.R": Vector3(0, 10, -14),
					"Pierna.R.001": Vector3(-24, 0, -6),
					"Pelo": Vector3(-8, 0, -14)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.30,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 0),
					"Antebrazo.L": Vector3(0, -12, 56),
					"Antebrazo.R": Vector3(0, 12, -56),
					"Pierna.L.001": Vector3(-16, 0, 8),
					"Pierna.R.001": Vector3(-16, 0, -8),
					"Pelo": Vector3(-20, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{"t": 3.20, "rot": {}}
		]
	))

	# 12. pareja_reverencia: Ladeo tierno de cabeza y reverencia amistosa sincronizada
	_registrar_en_libreria(lib, "pareja_reverencia", construir_animacion_huesos(
		anim_player, skel, 2.60, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Antebrazo.L": Vector3(0, -8, 18),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(0, 0, -14)
				}
			},
			{
				"t": 1.00,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Antebrazo.L": Vector3(0, -8, 18),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(0, 0, -14)
				}
			},
			{
				"t": 1.45,
				"rot": {
					"Cuerpo": Vector3(16, 0, 0),
					"Antebrazo.L": Vector3(0, 16, 12),
					"Antebrazo.R": Vector3(0, -16, -12),
					"Pelo": Vector3(20, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.03, 0)}
			},
			{
				"t": 1.95,
				"rot": {
					"Cuerpo": Vector3(16, 0, 0),
					"Antebrazo.L": Vector3(0, 16, 12),
					"Antebrazo.R": Vector3(0, -16, -12),
					"Pelo": Vector3(20, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.03, 0)}
			},
			{"t": 2.60, "rot": {}}
		]
	))

	# 12b. pareja_particula_curiosa: Vivo señala la partícula ambiental mientras ambos la siguen hasta que se va
	_registrar_en_libreria(lib, "pareja_particula_curiosa", construir_animacion_huesos(
		anim_player, skel, 4.80, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.75,
				"rot": {
					"Cuerpo": Vector3(-4, -10, -3),
					"Antebrazo.R": Vector3(0, -28, -56),
					"Antebrazo.L": Vector3(0, -8, 12),
					"Pelo": Vector3(-12, -12, -4)
				}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(-3, 12, 3),
					"Antebrazo.R": Vector3(0, 26, -52),
					"Antebrazo.L": Vector3(0, 8, 12),
					"Pelo": Vector3(-10, 14, 4)
				}
			},
			{
				"t": 2.65,
				"rot": {
					"Cuerpo": Vector3(-5, -14, -4),
					"Antebrazo.R": Vector3(0, -22, -62),
					"Antebrazo.L": Vector3(0, -10, 14),
					"Pelo": Vector3(-16, -14, -5)
				}
			},
			{
				"t": 3.65,
				"rot": {
					"Cuerpo": Vector3(-6, 6, 2),
					"Antebrazo.R": Vector3(0, 8, -68),
					"Antebrazo.L": Vector3(0, 6, 10),
					"Pelo": Vector3(-20, 8, 3)
				}
			},
			{
				"t": 4.25,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 0),
					"Antebrazo.R": Vector3(0, 0, -24),
					"Antebrazo.L": Vector3(0, 0, 8),
					"Pelo": Vector3(-14, 0, 0)
				}
			},
			{"t": 4.80, "rot": {}}
		]
	))

	# 12c. pareja_vueltas_mareo: Vivo da pasos girando más lento intentando seguir al Fantasma, pierde el equilibrio y cae sentado
	_registrar_en_libreria(lib, "pareja_vueltas_mareo", construir_animacion_huesos(
		anim_player, skel, 5.20, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.35,
				"rot": {
					"Cuerpo": Vector3(4, -6, -3),
					"Antebrazo.L": Vector3(0, -18, 22),
					"Antebrazo.R": Vector3(0, 18, -22),
					"Pierna.L.001": Vector3(36, 0, 4),
					"Pierna.R.001": Vector3(-34, 0, -4),
					"Pelo": Vector3(8, -8, -4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.025, 0)}
			},
			{
				"t": 0.70,
				"rot": {
					"Cuerpo": Vector3(4, 6, 3),
					"Antebrazo.L": Vector3(0, 18, 28),
					"Antebrazo.R": Vector3(0, -18, -28),
					"Pierna.L.001": Vector3(-34, 0, 4),
					"Pierna.R.001": Vector3(36, 0, -4),
					"Pelo": Vector3(8, 8, 5)
				},
				"pos": {"Cuerpo": Vector3(0, -0.01, 0)}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(5, -6, -4),
					"Antebrazo.L": Vector3(0, -20, 32),
					"Antebrazo.R": Vector3(0, 20, -32),
					"Pierna.L.001": Vector3(36, 0, 4),
					"Pierna.R.001": Vector3(-36, 0, -4),
					"Pelo": Vector3(10, -10, -6)
				},
				"pos": {"Cuerpo": Vector3(0, 0.025, 0)}
			},
			{
				"t": 1.40,
				"rot": {
					"Cuerpo": Vector3(5, 6, 4),
					"Antebrazo.L": Vector3(0, 22, 34),
					"Antebrazo.R": Vector3(0, -22, -34),
					"Pierna.L.001": Vector3(-36, 0, 5),
					"Pierna.R.001": Vector3(36, 0, -5),
					"Pelo": Vector3(12, 10, 6)
				},
				"pos": {"Cuerpo": Vector3(0, -0.01, 0)}
			},
			{
				"t": 1.75,
				"rot": {
					"Cuerpo": Vector3(5, -8, -5),
					"Antebrazo.L": Vector3(0, -22, 38),
					"Antebrazo.R": Vector3(0, 22, -38),
					"Pierna.L.001": Vector3(36, 0, 6),
					"Pierna.R.001": Vector3(-36, 0, -6),
					"Pelo": Vector3(14, -12, -8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.025, 0)}
			},
			{
				"t": 2.10,
				"rot": {
					"Cuerpo": Vector3(5, 8, 5),
					"Antebrazo.L": Vector3(0, 20, 42),
					"Antebrazo.R": Vector3(0, -20, -42),
					"Pierna.L.001": Vector3(-36, 0, 6),
					"Pierna.R.001": Vector3(36, 0, -6),
					"Pelo": Vector3(14, 12, 8)
				},
				"pos": {"Cuerpo": Vector3(0, -0.01, 0)}
			},
			{
				"t": 2.45,
				"rot": {
					"Cuerpo": Vector3(4, -6, -6),
					"Antebrazo.L": Vector3(0, -18, 48),
					"Antebrazo.R": Vector3(0, 18, -48),
					"Pierna.L.001": Vector3(28, 0, 8),
					"Pierna.R.001": Vector3(-28, 0, -8),
					"Pelo": Vector3(16, -14, -12)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.75,
				"rot": {
					"Cuerpo": Vector3(-5, 0, -6),
					"Antebrazo.L": Vector3(0, -12, 56),
					"Antebrazo.R": Vector3(0, 12, -56),
					"Pierna.L.001": Vector3(-42, 0, 14),
					"Pierna.R.001": Vector3(-42, 0, -14),
					"Pelo": Vector3(-14, 0, -10)
				}
			},
			{
				"t": 3.05,
				"rot": {
					"Cuerpo": Vector3(-6, 0, -5),
					"Antebrazo.L": Vector3(0, -8, -20),
					"Antebrazo.R": Vector3(0, 8, 20),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Pelo": Vector3(-18, 0, -14)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 3.55,
				"rot": {
					"Cuerpo": Vector3(-5, 6, 6),
					"Antebrazo.L": Vector3(0, 8, -26),
					"Antebrazo.R": Vector3(0, -8, 26),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Pelo": Vector3(-16, 12, 14)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 4.25,
				"rot": {
					"Cuerpo": Vector3(-4, -5, -5),
					"Antebrazo.L": Vector3(0, -8, -22),
					"Antebrazo.R": Vector3(0, 8, 22),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Pelo": Vector3(-12, -10, -12)
				}
			},
			{
				"t": 4.75,
				"rot": {
					"Cuerpo": Vector3(2, 0, 0),
					"Antebrazo.L": Vector3(0, 0, -12),
					"Antebrazo.R": Vector3(0, 0, 12),
					"Pelo": Vector3(4, 0, 0)
				}
			},
			{"t": 5.20, "rot": {}}
		]
	))

	# 12d. pareja_escondite_susto: Vivo busca dando pasos/mirando con el torso, procesa el susto un instante y salta
	_registrar_en_libreria(lib, "pareja_escondite_susto", construir_animacion_huesos(
		anim_player, skel, 4.80, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.50,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Antebrazo.L": Vector3(0, 0, 18),
					"Antebrazo.R": Vector3(0, 0, -18),
					"Pelo": Vector3(14, 0, 0)
				}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(2, 10, 3),
					"Antebrazo.L": Vector3(0, 12, 28),
					"Antebrazo.R": Vector3(0, -12, -28),
					"Pierna.L.001": Vector3(32, 0, 4),
					"Pierna.R.001": Vector3(-30, 0, -4),
					"Pelo": Vector3(4, 12, 5)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 1.38,
				"rot": {
					"Cuerpo": Vector3(2, 14, 4),
					"Antebrazo.L": Vector3(0, 14, 34),
					"Antebrazo.R": Vector3(0, -14, -34),
					"Pelo": Vector3(4, 18, 6)
				}
			},
			{
				"t": 1.70,
				"rot": {
					"Cuerpo": Vector3(2, -10, -3),
					"Antebrazo.L": Vector3(0, -12, 28),
					"Antebrazo.R": Vector3(0, 12, -28),
					"Pierna.L.001": Vector3(-30, 0, 4),
					"Pierna.R.001": Vector3(32, 0, -4),
					"Pelo": Vector3(4, -12, -5)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.02,
				"rot": {
					"Cuerpo": Vector3(2, -14, -4),
					"Antebrazo.L": Vector3(0, -14, 34),
					"Antebrazo.R": Vector3(0, 14, -34),
					"Pelo": Vector3(4, -18, -6)
				}
			},
			{
				"t": 2.32,
				"rot": {
					"Cuerpo": Vector3(3, 12, 3),
					"Antebrazo.L": Vector3(0, 10, 26),
					"Antebrazo.R": Vector3(0, -10, -26),
					"Pierna.L.001": Vector3(32, 0, 4),
					"Pierna.R.001": Vector3(-32, 0, -4),
					"Pelo": Vector3(6, 14, 4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.58,
				"rot": {
					"Cuerpo": Vector3(3, 14, 4),
					"Antebrazo.L": Vector3(0, 12, 26),
					"Antebrazo.R": Vector3(0, -12, -26),
					"Pelo": Vector3(6, 18, 5)
				}
			},
			{
				"t": 2.78,
				"rot": {
					"Cuerpo": Vector3(2, 0, 0),
					"Antebrazo.L": Vector3(0, 0, 16),
					"Antebrazo.R": Vector3(0, 0, -16),
					"Pierna.L.001": Vector3(-28, 0, 4),
					"Pierna.R.001": Vector3(28, 0, -4),
					"Pelo": Vector3(4, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 3.12,
				"rot": {
					"Cuerpo": Vector3(2, 0, 0),
					"Antebrazo.L": Vector3(0, 0, 12),
					"Antebrazo.R": Vector3(0, 0, -12),
					"Pelo": Vector3(2, 0, 0)
				}
			},
			{
				"t": 3.52,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 0),
					"Antebrazo.L": Vector3(0, -12, 68),
					"Antebrazo.R": Vector3(0, 12, -68),
					"Pierna.L.001": Vector3(38, 0, 14),
					"Pierna.R.001": Vector3(38, 0, -14),
					"Pelo": Vector3(-26, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 4.20,
				"rot": {
					"Cuerpo": Vector3(3, 0, 3),
					"Antebrazo.L": Vector3(0, -8, -16),
					"Antebrazo.R": Vector3(0, 8, 16),
					"Pelo": Vector3(8, 0, 4)
				}
			},
			{"t": 4.80, "rot": {}}
		]
	))

	# 14. choque_rebote: Impacto hacia atrás al chocar durante el dash/embate
	_registrar_en_libreria(lib, "choque_rebote", construir_animacion_huesos(
		anim_player, skel, 0.36, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(-16, 0, 0),
					"Antebrazo.L": Vector3(0, -14, 48),
					"Antebrazo.R": Vector3(0, 14, -48),
					"Pierna.L.001": Vector3(-28, 0, 10),
					"Pierna.R.001": Vector3(-28, 0, -10),
					"Pelo": Vector3(-20, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 0.14,
				"rot": {
					"Cuerpo": Vector3(-24, 0, 0),
					"Antebrazo.L": Vector3(0, -18, 58),
					"Antebrazo.R": Vector3(0, 18, -58),
					"Pierna.L.001": Vector3(-38, 0, 14),
					"Pierna.R.001": Vector3(-38, 0, -14),
					"Pelo": Vector3(-28, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 0.36,
				"rot": {
					"Cuerpo": Vector3(-10, 0, 0),
					"Antebrazo.L": Vector3(0, -10, 34),
					"Antebrazo.R": Vector3(0, 10, -34),
					"Pierna.L.001": Vector3(-18, 0, 8),
					"Pierna.R.001": Vector3(-18, 0, -8),
					"Pelo": Vector3(-12, 0, 0)
				}
			}
		]
	))

	# 15. choque_sacudirse_levantarse: Se sacude tras caer y se vuelve a levantar con agilidad
	_registrar_en_libreria(lib, "choque_sacudirse_levantarse", construir_animacion_huesos(
		anim_player, skel, 0.58, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(18, 0, 0),
					"Antebrazo.L": Vector3(0, 16, -24),
					"Antebrazo.R": Vector3(0, -16, 24),
					"Pierna.L.001": Vector3(-24, 0, 12),
					"Pierna.R.001": Vector3(-24, 0, -12),
					"Pelo": Vector3(16, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.10, 0)}
			},
			{
				"t": 0.14,
				"rot": {
					"Cuerpo": Vector3(10, -14, -10),
					"Antebrazo.L": Vector3(0, -12, 32),
					"Antebrazo.R": Vector3(0, 12, -20),
					"Pierna.L.001": Vector3(-14, 0, 8),
					"Pierna.R.001": Vector3(-14, 0, -8),
					"Pelo": Vector3(10, -24, -14)
				},
				"pos": {"Cuerpo": Vector3(0, -0.07, 0)}
			},
			{
				"t": 0.26,
				"rot": {
					"Cuerpo": Vector3(8, 14, 10),
					"Antebrazo.L": Vector3(0, -12, 20),
					"Antebrazo.R": Vector3(0, 12, -32),
					"Pierna.L.001": Vector3(-10, 0, 6),
					"Pierna.R.001": Vector3(-10, 0, -6),
					"Pelo": Vector3(8, 24, 14)
				},
				"pos": {"Cuerpo": Vector3(0, -0.05, 0)}
			},
			{
				"t": 0.38,
				"rot": {
					"Cuerpo": Vector3(4, -10, -7),
					"Antebrazo.L": Vector3(0, -8, 26),
					"Antebrazo.R": Vector3(0, 8, -26),
					"Pierna.L.001": Vector3(-6, 0, 4),
					"Pierna.R.001": Vector3(-6, 0, -4),
					"Pelo": Vector3(4, -18, -10)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 0.48,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 0),
					"Antebrazo.L": Vector3(0, -6, 36),
					"Antebrazo.R": Vector3(0, 6, -36),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{"t": 0.58, "rot": {}}
		]
	))

	# 16. caminar: Ciclo completo de 8 fases (Contact/Down/Passing/Up) con braceo opuesto real y postura erguida
	_registrar_en_libreria(lib, "caminar", construir_animacion_huesos(
		anim_player, skel, 0.72, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(3, 4, -2),
					"Pierna.L.001": Vector3(-54, 0, 4),
					"Pierna.R.001": Vector3(50, 0, -4),
					"Antebrazo.L": Vector3(0, 42, -22),
					"Antebrazo.R": Vector3(0, 42, 22),
					"Pelo": Vector3(-6, -4, 4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.00, 0)}
			},
			{
				"t": 0.09,
				"rot": {
					"Cuerpo": Vector3(4, 2, -3),
					"Pierna.L.001": Vector3(-18, 0, 4),
					"Pierna.R.001": Vector3(34, 0, -4),
					"Antebrazo.L": Vector3(0, 28, -26),
					"Antebrazo.R": Vector3(0, 28, 26),
					"Pelo": Vector3(10, -2, 6)
				},
				"pos": {"Cuerpo": Vector3(0, -0.035, 0)}
			},
			{
				"t": 0.18,
				"rot": {
					"Cuerpo": Vector3(2, 0, -1),
					"Pierna.L.001": Vector3(16, 0, 3),
					"Pierna.R.001": Vector3(-16, 0, -4),
					"Antebrazo.L": Vector3(0, 0, -18),
					"Antebrazo.R": Vector3(0, 0, 18),
					"Pelo": Vector3(2, 0, 2)
				},
				"pos": {"Cuerpo": Vector3(0, 0.015, 0)}
			},
			{
				"t": 0.27,
				"rot": {
					"Cuerpo": Vector3(2, -2, 2),
					"Pierna.L.001": Vector3(42, 0, 4),
					"Pierna.R.001": Vector3(-42, 0, -4),
					"Antebrazo.L": Vector3(0, -28, -16),
					"Antebrazo.R": Vector3(0, -28, 16),
					"Pelo": Vector3(-10, 2, -4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.035, 0)}
			},
			{
				"t": 0.36,
				"rot": {
					"Cuerpo": Vector3(3, -4, 2),
					"Pierna.L.001": Vector3(50, 0, 4),
					"Pierna.R.001": Vector3(-54, 0, -4),
					"Antebrazo.L": Vector3(0, -42, -22),
					"Antebrazo.R": Vector3(0, -42, 22),
					"Pelo": Vector3(-6, 4, -4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.00, 0)}
			},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(4, -2, 3),
					"Pierna.L.001": Vector3(34, 0, 4),
					"Pierna.R.001": Vector3(-18, 0, -4),
					"Antebrazo.L": Vector3(0, -28, -26),
					"Antebrazo.R": Vector3(0, -28, 26),
					"Pelo": Vector3(10, 2, -6)
				},
				"pos": {"Cuerpo": Vector3(0, -0.035, 0)}
			},
			{
				"t": 0.54,
				"rot": {
					"Cuerpo": Vector3(2, 0, 1),
					"Pierna.L.001": Vector3(-16, 0, 4),
					"Pierna.R.001": Vector3(16, 0, -3),
					"Antebrazo.L": Vector3(0, 0, -18),
					"Antebrazo.R": Vector3(0, 0, 18),
					"Pelo": Vector3(2, 0, -2)
				},
				"pos": {"Cuerpo": Vector3(0, 0.015, 0)}
			},
			{
				"t": 0.63,
				"rot": {
					"Cuerpo": Vector3(2, 2, -2),
					"Pierna.L.001": Vector3(-42, 0, 4),
					"Pierna.R.001": Vector3(42, 0, -4),
					"Antebrazo.L": Vector3(0, 28, -16),
					"Antebrazo.R": Vector3(0, 28, 16),
					"Pelo": Vector3(-10, -2, 4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.035, 0)}
			},
			{
				"t": 0.72,
				"rot": {
					"Cuerpo": Vector3(3, 4, -2),
					"Pierna.L.001": Vector3(-54, 0, 4),
					"Pierna.R.001": Vector3(50, 0, -4),
					"Antebrazo.L": Vector3(0, 42, -22),
					"Antebrazo.R": Vector3(0, 42, 22),
					"Pelo": Vector3(-6, -4, 4)
				},
				"pos": {"Cuerpo": Vector3(0, 0.00, 0)}
			}
		]
	))

	# 17. equilibrio_borde: Pies contrarrotados para apoyar planos, brazos en círculos hacia atrás y balanceo orgánico en Cuerpo (cero clipping de ojos)
	_registrar_en_libreria(lib, "equilibrio_borde", construir_animacion_huesos(
		anim_player, skel, 0.72, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(5, -3, -3),
					"Pierna.L.001": Vector3(-12, 0, 3),
					"Pierna.R.001": Vector3(-11, 0, -3),
					"Antebrazo.L": Vector3(0, -44, 4),
					"Antebrazo.R": Vector3(0, 44, -4),
					"Pelo": Vector3(24, -4, -8)
				},
				"pos": {"Cuerpo": Vector3(0, -0.014, 0)}
			},
			{
				"t": 0.18,
				"rot": {
					"Cuerpo": Vector3(6, 2, 2),
					"Pierna.L.001": Vector3(-14, 0, 3),
					"Pierna.R.001": Vector3(-13, 0, -3),
					"Antebrazo.L": Vector3(0, 0, 54),
					"Antebrazo.R": Vector3(0, 0, -54),
					"Pelo": Vector3(36, 4, 10)
				},
				"pos": {"Cuerpo": Vector3(0, 0.014, 0)}
			},
			{
				"t": 0.36,
				"rot": {
					"Cuerpo": Vector3(5, 3, 3),
					"Pierna.L.001": Vector3(-11, 0, 3),
					"Pierna.R.001": Vector3(-12, 0, -3),
					"Antebrazo.L": Vector3(0, 44, 4),
					"Antebrazo.R": Vector3(0, -44, -4),
					"Pelo": Vector3(22, 4, 10)
				},
				"pos": {"Cuerpo": Vector3(0, -0.018, 0)}
			},
			{
				"t": 0.54,
				"rot": {
					"Cuerpo": Vector3(6, -2, -2),
					"Pierna.L.001": Vector3(-13, 0, 3),
					"Pierna.R.001": Vector3(-14, 0, -3),
					"Antebrazo.L": Vector3(0, 0, -40),
					"Antebrazo.R": Vector3(0, 0, 40),
					"Pelo": Vector3(34, -4, -10)
				},
				"pos": {"Cuerpo": Vector3(0, 0.012, 0)}
			},
			{
				"t": 0.72,
				"rot": {
					"Cuerpo": Vector3(5, -3, -3),
					"Pierna.L.001": Vector3(-12, 0, 3),
					"Pierna.R.001": Vector3(-11, 0, -3),
					"Antebrazo.L": Vector3(0, -44, 4),
					"Antebrazo.R": Vector3(0, 44, -4),
					"Pelo": Vector3(24, -4, -8)
				},
				"pos": {"Cuerpo": Vector3(0, -0.014, 0)}
			}
		]
	))

	# 18. idle_mirar_particulas: Sigue partículas flotantes en el aire con curiosidad (sin clipping ocular)
	_registrar_en_libreria(lib, "idle_mirar_particulas", construir_animacion_huesos(
		anim_player, skel, 2.80, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.55,
				"rot": {
					"Cuerpo": Vector3(-6, 12, -5),
					"Antebrazo.L": Vector3(0, -14, 34),
					"Antebrazo.R": Vector3(0, 6, -12),
					"Pelo": Vector3(-16, 14, -8)
				}
			},
			{
				"t": 1.35,
				"rot": {
					"Cuerpo": Vector3(-8, -4, 4),
					"Antebrazo.L": Vector3(0, -10, 44),
					"Antebrazo.R": Vector3(0, 12, -26),
					"Pelo": Vector3(-22, -4, 6)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{
				"t": 2.10,
				"rot": {
					"Cuerpo": Vector3(-5, -14, 6),
					"Antebrazo.L": Vector3(0, -6, 14),
					"Antebrazo.R": Vector3(0, 16, -38),
					"Pelo": Vector3(-14, -14, 8)
				}
			},
			{"t": 2.80, "rot": {}}
		]
	))

	# 19. idle_sentarse: Transición orgánica inclinándose atrás con apoyo suave de brazos
	_registrar_en_libreria(lib, "idle_sentarse", construir_animacion_huesos(
		anim_player, skel, 0.95, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.28,
				"rot": {
					"Cuerpo": Vector3(4, 0, 0),
					"Pierna.L.001": Vector3(-28, 0, 10),
					"Pierna.R.001": Vector3(-28, 0, -10),
					"Antebrazo.L": Vector3(0, -18, -18),
					"Antebrazo.R": Vector3(0, 18, 18),
					"Pelo": Vector3(8, 0, 0)
				}
			},
			{
				"t": 0.65,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-80, 0, 18),
					"Pierna.R.001": Vector3(-80, 0, -18),
					"Antebrazo.L": Vector3(0, 18, -42),
					"Antebrazo.R": Vector3(0, -18, 42),
					"Pelo": Vector3(-8, 0, 0)
				}
			},
			{
				"t": 0.95,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, 18, -42),
					"Antebrazo.R": Vector3(0, -18, 42),
					"Pelo": Vector3(-6, 0, 0)
				}
			}
		]
	))

	# 20. idle_sentado: Sentado inclinado atrás con patadita alterna y suave respiración
	_registrar_en_libreria(lib, "idle_sentado", construir_animacion_huesos(
		anim_player, skel, 3.20, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, 18, -42),
					"Antebrazo.R": Vector3(0, -18, 42),
					"Pelo": Vector3(-6, 0, 0)
				}
			},
			{
				"t": 0.80,
				"rot": {
					"Cuerpo": Vector3(1, 5, 3),
					"Pierna.L.001": Vector3(-88, 0, 18),
					"Pierna.R.001": Vector3(-70, 0, -18),
					"Antebrazo.L": Vector3(0, 22, -37),
					"Antebrazo.R": Vector3(0, -14, 46),
					"Pelo": Vector3(-2, 6, 6)
				}
			},
			{
				"t": 1.60,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-78, 0, 18),
					"Pierna.R.001": Vector3(-84, 0, -18),
					"Antebrazo.L": Vector3(0, 18, -42),
					"Antebrazo.R": Vector3(0, -18, 42),
					"Pelo": Vector3(-6, 0, 0)
				}
			},
			{
				"t": 2.40,
				"rot": {
					"Cuerpo": Vector3(1, -5, -3),
					"Pierna.L.001": Vector3(-70, 0, 18),
					"Pierna.R.001": Vector3(-88, 0, -18),
					"Antebrazo.L": Vector3(0, 14, -46),
					"Antebrazo.R": Vector3(0, -22, 37),
					"Pelo": Vector3(-2, -6, -6)
				}
			},
			{
				"t": 3.20,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, 18, -42),
					"Antebrazo.R": Vector3(0, -18, 42),
					"Pelo": Vector3(-6, 0, 0)
				}
			}
		]
	))

	# 21. idle_acostarse: Transición suave de sentado a dormitar dejando fija la parte inferior
	_registrar_en_libreria(lib, "idle_acostarse", construir_animacion_huesos(
		anim_player, skel, 1.20, Animation.LOOP_NONE, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, 18, -42),
					"Antebrazo.R": Vector3(0, -18, 42),
					"Pelo": Vector3(-6, 0, 0)
				}
			},
			{
				"t": 0.55,
				"rot": {
					"Cuerpo": Vector3(0, 0, 1),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -14, -44),
					"Antebrazo.R": Vector3(0, 14, 44),
					"Pelo": Vector3(0, 0, 2)
				}
			},
			{
				"t": 1.20,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 1),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -22, -46),
					"Antebrazo.R": Vector3(0, 22, 46),
					"Pelo": Vector3(4, 0, 2)
				}
			}
		]
	))

	# 22. idle_dormir: Base sentada fija; solo la cabeza superior (Cuerpo y Pelo) cabecea con sobresalto tierno
	_registrar_en_libreria(lib, "idle_dormir", construir_animacion_huesos(
		anim_player, skel, 4.40, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 1),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -22, -46),
					"Antebrazo.R": Vector3(0, 22, 46),
					"Pelo": Vector3(4, 0, 2)
				}
			},
			{
				"t": 1.30,
				"rot": {
					"Cuerpo": Vector3(6, 0, 3),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -22, -46),
					"Antebrazo.R": Vector3(0, 22, 46),
					"Pelo": Vector3(24, 0, 6)
				}
			},
			{
				"t": 2.05,
				"rot": {
					"Cuerpo": Vector3(8, 0, 4),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -22, -46),
					"Antebrazo.R": Vector3(0, 22, 46),
					"Pelo": Vector3(30, 0, 8)
				}
			},
			{
				"t": 2.45,
				"rot": {
					"Cuerpo": Vector3(0, 0, 0),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -18, -42),
					"Antebrazo.R": Vector3(0, 18, 42),
					"Pelo": Vector3(-4, 0, 0)
				}
			},
			{
				"t": 3.30,
				"rot": {
					"Cuerpo": Vector3(3, 0, -4),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -22, -46),
					"Antebrazo.R": Vector3(0, 22, 46),
					"Pelo": Vector3(14, 0, -6)
				}
			},
			{
				"t": 4.40,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 1),
					"Pierna.L.001": Vector3(-82, 0, 18),
					"Pierna.R.001": Vector3(-82, 0, -18),
					"Antebrazo.L": Vector3(0, -22, -46),
					"Antebrazo.R": Vector3(0, 22, 46),
					"Pelo": Vector3(4, 0, 2)
				}
			}
		]
	))

	# 23. idle_dormir_arbol: Recostado de espaldas contra un árbol echando una siesta
	_registrar_en_libreria(lib, "idle_dormir_arbol", construir_animacion_huesos(
		anim_player, skel, 3.00, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(-3, 0, 2),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -16, -46),
					"Antebrazo.R": Vector3(0, 16, 46),
					"Pelo": Vector3(-10, 0, 8)
				}
			},
			{
				"t": 1.50,
				"rot": {
					"Cuerpo": Vector3(0, 0, 4),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -14, -43),
					"Antebrazo.R": Vector3(0, 14, 43),
					"Pelo": Vector3(-6, 0, 12)
				}
			},
			{
				"t": 3.00,
				"rot": {
					"Cuerpo": Vector3(-3, 0, 2),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -16, -46),
					"Antebrazo.R": Vector3(0, 16, 46),
					"Pelo": Vector3(-10, 0, 8)
				}
			}
		]
	))

	# 24. idle_preparar_dormir_arbol: Estiramiento somnoliento y acomodo gradual contra el árbol
	_registrar_en_libreria(lib, "idle_preparar_dormir_arbol", construir_animacion_huesos(
		anim_player, skel, 3.20, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.70,
				"rot": {
					"Cuerpo": Vector3(-5, 0, 0),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -14, 52),
					"Antebrazo.R": Vector3(0, 14, -52),
					"Pelo": Vector3(-14, 0, 0)
				}
			},
			{
				"t": 1.25,
				"rot": {
					"Cuerpo": Vector3(-5, 0, 0),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -14, 52),
					"Antebrazo.R": Vector3(0, 14, -52),
					"Pelo": Vector3(-14, 0, 0)
				}
			},
			{
				"t": 2.05,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -16, -46),
					"Antebrazo.R": Vector3(0, 16, 46),
					"Pelo": Vector3(-6, 0, 2)
				}
			},
			{
				"t": 2.60,
				"rot": {
					"Cuerpo": Vector3(-2, 0, -3),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -16, -46),
					"Antebrazo.R": Vector3(0, 16, 46),
					"Pelo": Vector3(-8, 0, -4)
				}
			},
			{
				"t": 2.90,
				"rot": {
					"Cuerpo": Vector3(-3, 0, 4),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -16, -46),
					"Antebrazo.R": Vector3(0, 16, 46),
					"Pelo": Vector3(-10, 0, 10)
				}
			},
			{
				"t": 3.20,
				"rot": {
					"Cuerpo": Vector3(-3, 0, 2),
					"Pierna.L.001": Vector3(-70, 0, 14),
					"Pierna.R.001": Vector3(-66, 0, -14),
					"Antebrazo.L": Vector3(0, -16, -46),
					"Antebrazo.R": Vector3(0, 16, 46),
					"Pelo": Vector3(-10, 0, 8)
				}
			}
		]
	))

# ─────────────────────────────────────────────────────────────────────────────
# CATÁLOGO DE ANIMACIONES DE EL FANTASMA
# ─────────────────────────────────────────────────────────────────────────────

static func registrar_animaciones_fantasma(anim_player: AnimationPlayer, skel: Skeleton3D) -> void:
	if not is_instance_valid(anim_player) or not is_instance_valid(skel):
		return
	var lib := _preparar_libreria_instancia(anim_player)

	# 1. salto_subida: Impulso etéreo con brazos arriba y cola ondulando hacia atrás
	_registrar_en_libreria(lib, "salto_subida", construir_animacion_huesos(
		anim_player, skel, 0.42, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Brazo.L": Vector3(0, 2, -2),
					"Antebrazo.L": Vector3(0, 10, -16),
					"Brazo.R": Vector3(0, -2, 2),
					"Antebrazo.R": Vector3(0, -10, 16),
					"Cadera": Vector3(-3, 0, 0),
					"Cadera.001": Vector3(-18, 0, 0),
					"Pelo": Vector3(12, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.04, 0)}
			},
			{
				"t": 0.16,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -18, 56),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 18, -56),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(34, 0, 0),
					"Pelo": Vector3(-24, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 0.42,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -12, 50),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 12, -50),
					"Cadera": Vector3(3, 0, 0),
					"Cadera.001": Vector3(18, 0, 0),
					"Pelo": Vector3(-10, 0, 0)
				}
			}
		]
	))

	# 2. salto_caida: Descenso flotante suave con brazos elevados y cola ondeando
	_registrar_en_libreria(lib, "salto_caida", construir_animacion_huesos(
		anim_player, skel, 0.60, Animation.LOOP_LINEAR, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -8, 46),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 8, -54),
					"Cadera": Vector3(2, 0, 0),
					"Cadera.001": Vector3(-14, 0, 8),
					"Pelo": Vector3(22, 0, 0)
				}
			},
			{
				"t": 0.15,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -8, 50),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 8, -50),
					"Cadera": Vector3(2, 0, 0),
					"Cadera.001": Vector3(-2, 0, 0),
					"Pelo": Vector3(26, 0, 0)
				}
			},
			{
				"t": 0.30,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -8, 54),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 8, -46),
					"Cadera": Vector3(2, 0, 0),
					"Cadera.001": Vector3(10, 0, -8),
					"Pelo": Vector3(28, 0, 0)
				}
			},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -8, 50),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 8, -50),
					"Cadera": Vector3(2, 0, 0),
					"Cadera.001": Vector3(-2, 0, 0),
					"Pelo": Vector3(26, 0, 0)
				}
			},
			{
				"t": 0.60,
				"rot": {
					"Cuerpo": Vector3(6, 0, 0),
					"Brazo.L": Vector3(0, -2, 4),
					"Antebrazo.L": Vector3(0, -8, 46),
					"Brazo.R": Vector3(0, 2, -4),
					"Antebrazo.R": Vector3(0, 8, -54),
					"Cadera": Vector3(2, 0, 0),
					"Cadera.001": Vector3(-14, 0, 8),
					"Pelo": Vector3(22, 0, 0)
				}
			}
		]
	))

	# 3. planeo: Levitación con brazos extendidos como alitas y cola flotando atrás
	_registrar_en_libreria(lib, "planeo", construir_animacion_huesos(
		anim_player, skel, 0.72, Animation.LOOP_LINEAR, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, 2, 4),
					"Antebrazo.L": Vector3(0, 6, 26),
					"Brazo.R": Vector3(0, -2, -4),
					"Antebrazo.R": Vector3(0, -6, -40),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, 8),
					"Pelo": Vector3(14, 0, 0)
				}
			},
			{
				"t": 0.18,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, 2, 4),
					"Antebrazo.L": Vector3(0, 6, 33),
					"Brazo.R": Vector3(0, -2, -4),
					"Antebrazo.R": Vector3(0, -6, -33),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(29, 0, 0),
					"Pelo": Vector3(17, 0, 0)
				}
			},
			{
				"t": 0.36,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, 2, 4),
					"Antebrazo.L": Vector3(0, 6, 40),
					"Brazo.R": Vector3(0, -2, -4),
					"Antebrazo.R": Vector3(0, -6, -26),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(34, 0, -8),
					"Pelo": Vector3(20, 0, 0)
				}
			},
			{
				"t": 0.54,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, 2, 4),
					"Antebrazo.L": Vector3(0, 6, 33),
					"Brazo.R": Vector3(0, -2, -4),
					"Antebrazo.R": Vector3(0, -6, -33),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(29, 0, 0),
					"Pelo": Vector3(17, 0, 0)
				}
			},
			{
				"t": 0.72,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, 2, 4),
					"Antebrazo.L": Vector3(0, 6, 26),
					"Brazo.R": Vector3(0, -2, -4),
					"Antebrazo.R": Vector3(0, -6, -40),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, 8),
					"Pelo": Vector3(14, 0, 0)
				}
			}
		]
	))

	# 4. idle_mirar: Vistazo curioso a ambos lados acompañado de cola suave
	_registrar_en_libreria(lib, "idle_mirar", construir_animacion_huesos(
		anim_player, skel, 2.30, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.50,
				"rot": {
					"Cuerpo": Vector3(0, 18, -7),
					"Cadera": Vector3(0, 16, 0),
					"Cadera.001": Vector3(6, 8, -12),
					"Antebrazo.L": Vector3(0, -8, 12),
					"Antebrazo.R": Vector3(0, 8, -8),
					"Pelo": Vector3(0, 24, -6)
				}
			},
			{
				"t": 0.90,
				"rot": {
					"Cuerpo": Vector3(0, 18, -7),
					"Cadera": Vector3(0, 16, 0),
					"Cadera.001": Vector3(4, 12, -8),
					"Antebrazo.L": Vector3(0, -8, 12),
					"Antebrazo.R": Vector3(0, 8, -8),
					"Pelo": Vector3(0, 20, -4)
				}
			},
			{
				"t": 1.45,
				"rot": {
					"Cuerpo": Vector3(0, -18, 7),
					"Cadera": Vector3(0, -16, 0),
					"Cadera.001": Vector3(6, -8, 12),
					"Antebrazo.L": Vector3(0, -8, 8),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(0, -24, 6)
				}
			},
			{
				"t": 1.85,
				"rot": {
					"Cuerpo": Vector3(0, -18, 7),
					"Cadera": Vector3(0, -16, 0),
					"Cadera.001": Vector3(4, -12, 8),
					"Antebrazo.L": Vector3(0, -8, 8),
					"Antebrazo.R": Vector3(0, 8, -12),
					"Pelo": Vector3(0, -20, 4)
				}
			},
			{"t": 2.30, "rot": {}}
		]
	))

	# 5. idle_saludo: Ladeo simpático y saludo alegre con la manita derecha
	_registrar_en_libreria(lib, "idle_saludo", construir_animacion_huesos(
		anim_player, skel, 1.90, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.35,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(0, 0, 16),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 18, -52),
					"Antebrazo.L": Vector3(0, 0, 8),
					"Pelo": Vector3(-8, 0, -12)
				}
			},
			{
				"t": 0.65,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(0, 0, 16),
					"Brazo.R": Vector3(0, 3, -3),
					"Antebrazo.R": Vector3(0, 18, -34),
					"Antebrazo.L": Vector3(0, 0, 8),
					"Pelo": Vector3(-8, 0, -10)
				}
			},
			{
				"t": 0.95,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(0, 0, 16),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 18, -56),
					"Antebrazo.L": Vector3(0, 0, 8),
					"Pelo": Vector3(-8, 0, -12)
				}
			},
			{
				"t": 1.25,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Cadera": Vector3(0, 0, -4),
					"Cadera.001": Vector3(0, 0, 12),
					"Brazo.R": Vector3(0, 3, -3),
					"Antebrazo.R": Vector3(0, 18, -36),
					"Antebrazo.L": Vector3(0, 0, 6),
					"Pelo": Vector3(-6, 0, -8)
				}
			},
			{"t": 1.90, "rot": {}}
		]
	))

	# 6. idle_bostezo_flote: Estiramiento flotante con giro suave de cola
	_registrar_en_libreria(lib, "idle_bostezo_flote", construir_animacion_huesos(
		anim_player, skel, 2.10, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.65,
				"rot": {
					"Cuerpo": Vector3(-10, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -14, 48),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 14, -48),
					"Cadera": Vector3(-4, 0, 0),
					"Cadera.001": Vector3(-22, 0, 12),
					"Pelo": Vector3(-18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.05, 0)}
			},
			{
				"t": 1.30,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -12, 40),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 12, -40),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, -12),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{"t": 2.10, "rot": {}}
		]
	))

	# 7. aura_activar: Impulso místico inicial al desplegar el aura espiritual
	_registrar_en_libreria(lib, "aura_activar", construir_animacion_huesos(
		anim_player, skel, 0.36, Animation.LOOP_NONE, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, -3, -2),
					"Antebrazo.L": Vector3(0, -34, 12),
					"Brazo.R": Vector3(0, 3, 2),
					"Antebrazo.R": Vector3(0, 34, -12),
					"Cadera": Vector3(-4, 0, 0),
					"Cadera.001": Vector3(-18, 0, 0),
					"Pelo": Vector3(14, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.05, 0)}
			},
			{
				"t": 0.18,
				"rot": {
					"Cuerpo": Vector3(-14, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -24, 50),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 24, -50),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(26, 0, 0),
					"Pelo": Vector3(-24, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.09, 0)}
			},
			{
				"t": 0.36,
				"rot": {
					"Cuerpo": Vector3(-12, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -24, 42),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 24, -42),
					"Cadera": Vector3(3, 0, -2),
					"Cadera.001": Vector3(18, 0, 10),
					"Pelo": Vector3(-18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.07, 0)}
			}
		]
	))

	# 8. aura_mantener: Canalización continua en levitación mientras el aura está activa
	_registrar_en_libreria(lib, "aura_mantener", construir_animacion_huesos(
		anim_player, skel, 1.00, Animation.LOOP_LINEAR, [
			{
				"t": 0.0,
				"rot": {
					"Cuerpo": Vector3(-10, 0, -4),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -22, 38),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 22, -50),
					"Cadera": Vector3(3, 0, -2),
					"Cadera.001": Vector3(14, 0, 14),
					"Pelo": Vector3(-14, 0, -6)
				},
				"pos": {"Cuerpo": Vector3(0, 0.06, 0)}
			},
			{
				"t": 0.50,
				"rot": {
					"Cuerpo": Vector3(-14, 0, 4),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -30, 50),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 30, -38),
					"Cadera": Vector3(3, 0, 2),
					"Cadera.001": Vector3(24, 0, -14),
					"Pelo": Vector3(-22, 0, 6)
				},
				"pos": {"Cuerpo": Vector3(0, 0.10, 0)}
			},
			{
				"t": 1.00,
				"rot": {
					"Cuerpo": Vector3(-10, 0, -4),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -22, 38),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 22, -50),
					"Cadera": Vector3(3, 0, -2),
					"Cadera.001": Vector3(14, 0, 14),
					"Pelo": Vector3(-14, 0, -6)
				},
				"pos": {"Cuerpo": Vector3(0, 0.06, 0)}
			}
		]
	))

	# 9. corazon_inicio: Balanceo tierno con cola alegre al empezar a sacar corazones
	_registrar_en_libreria(lib, "corazon_inicio", construir_animacion_huesos(
		anim_player, skel, 2.40, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 10),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(8, 0, -24),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -26, 38),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 26, -38),
					"Pelo": Vector3(-10, 0, 12)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(-4, 0, -10),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(8, 0, 24),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -26, 42),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 26, -34),
					"Pelo": Vector3(-10, 0, -12)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 1.70,
				"rot": {
					"Cuerpo": Vector3(-3, 0, 8),
					"Cadera": Vector3(0, 0, 4),
					"Cadera.001": Vector3(6, 0, -18),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -20, 34),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 20, -34),
					"Pelo": Vector3(-8, 0, 10)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{"t": 2.40, "rot": {}}
		]
	))

	# 10. pareja_saludo: Observa el saludo de Vivo y responde saludando con la mano izquierda
	_registrar_en_libreria(lib, "pareja_saludo", construir_animacion_huesos(
		anim_player, skel, 2.80, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(0, 0, -10),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(0, 0, 14),
					"Pelo": Vector3(-6, 0, -12)
				}
			},
			{
				"t": 1.00,
				"rot": {
					"Cuerpo": Vector3(0, 0, -8),
					"Cadera": Vector3(0, 0, -4),
					"Cadera.001": Vector3(0, 0, 10),
					"Pelo": Vector3(-4, 0, -10)
				}
			},
			{
				"t": 1.35,
				"rot": {
					"Cuerpo": Vector3(0, 0, 8),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(0, 0, -16),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -20, 52),
					"Antebrazo.R": Vector3(0, 0, -8),
					"Pelo": Vector3(-8, 0, 10)
				}
			},
			{
				"t": 1.70,
				"rot": {
					"Cuerpo": Vector3(0, 0, 8),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(0, 0, 14),
					"Brazo.L": Vector3(0, -3, 3),
					"Antebrazo.L": Vector3(0, -20, 32),
					"Antebrazo.R": Vector3(0, 0, -8),
					"Pelo": Vector3(-6, 0, 8)
				}
			},
			{
				"t": 2.05,
				"rot": {
					"Cuerpo": Vector3(0, 0, 8),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(0, 0, -16),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -20, 56),
					"Antebrazo.R": Vector3(0, 0, -8),
					"Pelo": Vector3(-8, 0, 10)
				}
			},
			{
				"t": 2.35,
				"rot": {
					"Cuerpo": Vector3(0, 0, 6),
					"Cadera": Vector3(0, 0, 4),
					"Cadera.001": Vector3(0, 0, 8),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -16, 34),
					"Pelo": Vector3(-4, 0, 6)
				}
			},
			{"t": 2.80, "rot": {}}
		]
	))

	# 11. pareja_susto_risa: Fantasma hace "BOO!" juguetón y luego ambos se ríen
	_registrar_en_libreria(lib, "pareja_susto_risa", construir_animacion_huesos(
		anim_player, skel, 3.00, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.28,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 0),
					"Brazo.L": Vector3(0, 2, -2),
					"Antebrazo.L": Vector3(0, 14, 12),
					"Brazo.R": Vector3(0, -2, 2),
					"Antebrazo.R": Vector3(0, -14, -12),
					"Cadera": Vector3(-6, 0, 0),
					"Cadera.001": Vector3(-16, 0, 0),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.04, 0)}
			},
			{
				"t": 0.60,
				"rot": {
					"Cuerpo": Vector3(14, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -28, 54),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 28, -54),
					"Cadera": Vector3(10, 0, 0),
					"Cadera.001": Vector3(26, 0, 0),
					"Pelo": Vector3(20, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.06, 0)}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -22, 46),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 22, -46),
					"Cadera": Vector3(8, 0, 0),
					"Cadera.001": Vector3(20, 0, 0),
					"Pelo": Vector3(14, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 1.60,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 8),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(8, 0, -22),
					"Antebrazo.L": Vector3(0, -12, 34),
					"Antebrazo.R": Vector3(0, 12, -26),
					"Pelo": Vector3(-10, 0, 8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 2.05,
				"rot": {
					"Cuerpo": Vector3(-6, 0, -8),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(8, 0, 22),
					"Antebrazo.L": Vector3(0, -12, 26),
					"Antebrazo.R": Vector3(0, 12, -34),
					"Pelo": Vector3(-10, 0, -8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 2.45,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 6),
					"Cadera.001": Vector3(6, 0, -14),
					"Antebrazo.L": Vector3(0, -8, 28),
					"Antebrazo.R": Vector3(0, 8, -28),
					"Pelo": Vector3(-6, 0, 6)
				}
			},
			{"t": 3.00, "rot": {}}
		]
	))

	# 12. pareja_baile: Baile en espejo de 4 tiempos + festejo flotante
	_registrar_en_libreria(lib, "pareja_baile", construir_animacion_huesos(
		anim_player, skel, 3.20, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(0, 0, 11),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(6, 0, -22),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 10, -48),
					"Antebrazo.L": Vector3(0, -8, 14),
					"Pelo": Vector3(-8, 0, 14)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(0, 0, -11),
					"Cadera": Vector3(0, 0, -6),
					"Cadera.001": Vector3(6, 0, 22),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -10, 48),
					"Antebrazo.R": Vector3(0, 8, -14),
					"Pelo": Vector3(-8, 0, -14)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(0, 0, 11),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(6, 0, -22),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 10, -48),
					"Antebrazo.L": Vector3(0, -8, 14),
					"Pelo": Vector3(-8, 0, 14)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 2.30,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 0),
					"Brazo.L": Vector3(0, -3, 4),
					"Antebrazo.L": Vector3(0, -14, 54),
					"Brazo.R": Vector3(0, 3, -4),
					"Antebrazo.R": Vector3(0, 14, -54),
					"Cadera": Vector3(6, 0, 0),
					"Cadera.001": Vector3(20, 0, 0),
					"Pelo": Vector3(-18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.06, 0)}
			},
			{"t": 3.20, "rot": {}}
		]
	))

	# 13. pareja_reverencia: Ladeo en espejo y reverencia elegante flotando
	_registrar_en_libreria(lib, "pareja_reverencia", construir_animacion_huesos(
		anim_player, skel, 2.60, Animation.LOOP_NONE, [
			{"t": 0.0, "rot": {}},
			{
				"t": 0.50,
				"rot": {
					"Cuerpo": Vector3(0, 0, 10),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(0, 0, -16),
					"Antebrazo.L": Vector3(0, -6, 12),
					"Antebrazo.R": Vector3(0, 6, -18),
					"Pelo": Vector3(0, 0, 14)
				}
			},
			{
				"t": 1.05,
				"rot": {
					"Cuerpo": Vector3(0, 0, 10),
					"Cadera": Vector3(0, 0, 6),
					"Cadera.001": Vector3(0, 0, -16),
					"Antebrazo.L": Vector3(0, -6, 12),
					"Antebrazo.R": Vector3(0, 6, -18),
					"Pelo": Vector3(0, 0, 14)
				}
			},
			{
				"t": 1.45,
				"rot": {
					"Cuerpo": Vector3(16, 0, 0),
					"Cadera": Vector3(-8, 0, 0),
					"Cadera.001": Vector3(22, 0, 0),
					"Antebrazo.L": Vector3(0, 14, 22),
					"Antebrazo.R": Vector3(0, -14, -22),
					"Pelo": Vector3(18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 1.95,
				"rot": {
					"Cuerpo": Vector3(16, 0, 0),
					"Cadera": Vector3(-8, 0, 0),
					"Cadera.001": Vector3(22, 0, 0),
					"Antebrazo.L": Vector3(0, 14, 22),
					"Antebrazo.R": Vector3(0, -14, -22),
					"Pelo": Vector3(18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{"t": 2.60, "rot": {}}
		]
	))

	# 13b. pareja_particula_curiosa: Fantasma sigue la partícula ambiental con curiosidad hasta que sube y se va
	_registrar_en_libreria(lib, "pareja_particula_curiosa", construir_animacion_huesos(
		anim_player, skel, 4.80, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.75,
				"rot": {
					"Cuerpo": Vector3(-6, 12, -4),
					"Cadera": Vector3(-4, 8, 0),
					"Cadera.001": Vector3(-12, 0, 10),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -14, 24),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 10, -16),
					"Pelo": Vector3(-14, 14, -6)
				}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(-5, -14, 4),
					"Cadera": Vector3(-4, -8, 0),
					"Cadera.001": Vector3(-10, 0, -12),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -10, 18),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 16, -26),
					"Pelo": Vector3(-12, -16, 6)
				}
			},
			{
				"t": 2.65,
				"rot": {
					"Cuerpo": Vector3(-8, 12, -4),
					"Cadera": Vector3(-4, 8, 0),
					"Cadera.001": Vector3(-14, 0, 10),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -18, 30),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 14, -22),
					"Pelo": Vector3(-18, 14, -6)
				}
			},
			{
				"t": 3.65,
				"rot": {
					"Cuerpo": Vector3(-10, -6, 2),
					"Cadera": Vector3(-6, 0, 0),
					"Cadera.001": Vector3(-16, 0, -8),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -12, 22),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 12, -22),
					"Pelo": Vector3(-22, -8, 4)
				}
			},
			{"t": 4.80, "rot": {}}
		]
	))

	# 13c. pareja_vueltas_mareo: Fantasma vuela juguetón dando vueltas al Vivo y luego se ríe
	_registrar_en_libreria(lib, "pareja_vueltas_mareo", construir_animacion_huesos(
		anim_player, skel, 5.20, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.45,
				"rot": {
					"Cuerpo": Vector3(12, 0, -10),
					"Cadera": Vector3(8, 0, -6),
					"Cadera.001": Vector3(28, 0, 18),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -32, 34),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 32, -34),
					"Pelo": Vector3(20, 0, -12)
				}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(12, 0, 10),
					"Cadera": Vector3(8, 0, 6),
					"Cadera.001": Vector3(28, 0, -18),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -32, 34),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 32, -34),
					"Pelo": Vector3(20, 0, 12)
				}
			},
			{
				"t": 2.50,
				"rot": {
					"Cuerpo": Vector3(8, 0, -6),
					"Cadera": Vector3(6, 0, 0),
					"Cadera.001": Vector3(20, 0, 10),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -24, 24),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 24, -24),
					"Pelo": Vector3(14, 0, -8)
				}
			},
			{
				"t": 2.95,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 8),
					"Cadera": Vector3(-4, 0, 4),
					"Cadera.001": Vector3(-14, 0, -12),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -18, 42),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 18, -42),
					"Pelo": Vector3(-16, 0, 12)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 3.45,
				"rot": {
					"Cuerpo": Vector3(6, 0, -8),
					"Cadera": Vector3(4, 0, -4),
					"Cadera.001": Vector3(14, 0, 12),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -18, 22),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 18, -22),
					"Pelo": Vector3(10, 0, -10)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 3.95,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 8),
					"Cadera": Vector3(-4, 0, 4),
					"Cadera.001": Vector3(-14, 0, -12),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -18, 42),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 18, -42),
					"Pelo": Vector3(-16, 0, 12)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 4.60,
				"rot": {
					"Cuerpo": Vector3(4, 0, 0),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -12, -16),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 12, 16),
					"Pelo": Vector3(6, 0, 0)
				}
			},
			{"t": 5.20, "rot": {}}
		]
	))

	# 13d. pareja_escondite_susto: Fantasma se esconde en la tierra y luego salta haciendo BOO!
	_registrar_en_libreria(lib, "pareja_escondite_susto", construir_animacion_huesos(
		anim_player, skel, 4.80, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.65,
				"rot": {
					"Cuerpo": Vector3(8, 0, 0),
					"Cadera": Vector3(6, 0, 0),
					"Cadera.001": Vector3(-14, 0, 0),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -20, -34),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 20, 34),
					"Pelo": Vector3(14, 0, 0)
				}
			},
			{
				"t": 2.95,
				"rot": {
					"Cuerpo": Vector3(8, 0, 0),
					"Cadera": Vector3(6, 0, 0),
					"Cadera.001": Vector3(-14, 0, 0),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -20, -34),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 20, 34),
					"Pelo": Vector3(14, 0, 0)
				}
			},
			{
				"t": 3.15,
				"rot": {
					"Cuerpo": Vector3(10, 0, 0),
					"Cadera": Vector3(-6, 0, 0),
					"Cadera.001": Vector3(-22, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -24, 66),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 24, -66),
					"Pelo": Vector3(-22, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 3.85,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 8),
					"Cadera": Vector3(-4, 0, 4),
					"Cadera.001": Vector3(-12, 0, -10),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -16, 36),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 16, -36),
					"Pelo": Vector3(-12, 0, 10)
				}
			},
			{
				"t": 4.40,
				"rot": {
					"Cuerpo": Vector3(4, 0, -6),
					"Cadera": Vector3(4, 0, -2),
					"Cadera.001": Vector3(12, 0, 8),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -14, 24),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 14, -24),
					"Pelo": Vector3(6, 0, -8)
				}
			},
			{"t": 4.80, "rot": {}}
		]
	))

	# 14. idle_mirar_particulas: Observa curioso las partículas flotantes alrededor
	_registrar_en_libreria(lib, "idle_mirar_particulas", construir_animacion_huesos(
		anim_player, skel, 2.80, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.60,
				"rot": {
					"Cuerpo": Vector3(-16, 16, -6),
					"Cadera": Vector3(0, 12, -4),
					"Cadera.001": Vector3(8, 10, 12),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -12, 32),
					"Pelo": Vector3(-18, 14, -8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.03, 0)}
			},
			{
				"t": 1.40,
				"rot": {
					"Cuerpo": Vector3(-22, -4, 4),
					"Cadera": Vector3(0, -4, 2),
					"Cadera.001": Vector3(12, -6, -12),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 12, -32),
					"Pelo": Vector3(-24, -4, 6)
				},
				"pos": {"Cuerpo": Vector3(0, 0.05, 0)}
			},
			{
				"t": 2.15,
				"rot": {
					"Cuerpo": Vector3(-14, -18, 6),
					"Cadera": Vector3(0, -12, 4),
					"Cadera.001": Vector3(6, -10, -10),
					"Pelo": Vector3(-16, -16, 8)
				},
				"pos": {"Cuerpo": Vector3(0, 0.02, 0)}
			},
			{"t": 2.80, "rot": {}}
		]
	))

	# 15. idle_dormir_flote: Siesta flotante simétrica y acurrucada con brazos relajados hacia abajo
	_registrar_en_libreria(lib, "idle_dormir_flote", construir_animacion_huesos(
		anim_player, skel, 2.80, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 0),
					"Brazo.L": Vector3(0, 0, -3),
					"Antebrazo.L": Vector3(0, -28, -36),
					"Brazo.R": Vector3(0, 0, 3),
					"Antebrazo.R": Vector3(0, 28, 36),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, 0),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 1.40,
				"rot": {
					"Cuerpo": Vector3(0, 0, 0),
					"Brazo.L": Vector3(0, 0, -3),
					"Antebrazo.L": Vector3(0, -24, -30),
					"Brazo.R": Vector3(0, 0, 3),
					"Antebrazo.R": Vector3(0, 24, 30),
					"Cadera": Vector3(6, 0, 0),
					"Cadera.001": Vector3(34, 0, 0),
					"Pelo": Vector3(-4, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.00, 0)}
			},
			{
				"t": 2.80,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 0),
					"Brazo.L": Vector3(0, 0, -3),
					"Antebrazo.L": Vector3(0, -28, -36),
					"Brazo.R": Vector3(0, 0, 3),
					"Antebrazo.R": Vector3(0, 28, 36),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, 0),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			}
		]
	))

	# 16. equilibrio_borde: Se asoma curioso por el borde mirando hacia el vacío con colita ondeando (inicio centrado)
	_registrar_en_libreria(lib, "equilibrio_borde", construir_animacion_huesos(
		anim_player, skel, 2.20, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(11, 0, 0),
					"Cadera": Vector3(9, 0, 0),
					"Cadera.001": Vector3(20, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -24, 20),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 24, -20),
					"Pelo": Vector3(18, 0, 0)
				}
			},
			{
				"t": 0.55,
				"rot": {
					"Cuerpo": Vector3(10, -10, -5),
					"Cadera": Vector3(8, -8, -3),
					"Cadera.001": Vector3(18, 0, 14),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -22, 16),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 22, -16),
					"Pelo": Vector3(16, -8, -6)
				}
			},
			{
				"t": 1.10,
				"rot": {
					"Cuerpo": Vector3(12, 0, 0),
					"Cadera": Vector3(10, 0, 0),
					"Cadera.001": Vector3(22, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -26, 22),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 26, -22),
					"Pelo": Vector3(20, 0, 0)
				}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(10, 10, 5),
					"Cadera": Vector3(8, 8, 3),
					"Cadera.001": Vector3(18, 0, -14),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -22, 16),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 22, -16),
					"Pelo": Vector3(16, 8, 6)
				}
			},
			{
				"t": 2.20,
				"rot": {
					"Cuerpo": Vector3(11, 0, 0),
					"Cadera": Vector3(9, 0, 0),
					"Cadera.001": Vector3(20, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -24, 20),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 24, -20),
					"Pelo": Vector3(18, 0, 0)
				}
			}
		]
	))

	# 17. idle_preparar_dormir_flote: Bostezo y estiramiento flotante antes de acostarse a dormir
	_registrar_en_libreria(lib, "idle_preparar_dormir_flote", construir_animacion_huesos(
		anim_player, skel, 3.20, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.75,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -14, 52),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 14, -52),
					"Cadera": Vector3(-4, 0, 0),
					"Cadera.001": Vector3(-20, 0, 0),
					"Pelo": Vector3(-18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 1.30,
				"rot": {
					"Cuerpo": Vector3(-8, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -14, 52),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 14, -52),
					"Cadera": Vector3(-4, 0, 0),
					"Cadera.001": Vector3(-20, 0, 0),
					"Pelo": Vector3(-18, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, 0.04, 0)}
			},
			{
				"t": 2.15,
				"rot": {
					"Cuerpo": Vector3(-3, 0, 0),
					"Brazo.L": Vector3(0, 0, -3),
					"Antebrazo.L": Vector3(0, -26, -34),
					"Brazo.R": Vector3(0, 0, 3),
					"Antebrazo.R": Vector3(0, 26, 34),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, 0),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			},
			{
				"t": 2.70,
				"rot": {
					"Cuerpo": Vector3(-2, 0, 0),
					"Brazo.L": Vector3(0, 0, -3),
					"Antebrazo.L": Vector3(0, -24, -30),
					"Brazo.R": Vector3(0, 0, 3),
					"Antebrazo.R": Vector3(0, 24, 30),
					"Cadera": Vector3(6, 0, 0),
					"Cadera.001": Vector3(30, 0, 0),
					"Pelo": Vector3(-6, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.01, 0)}
			},
			{
				"t": 3.20,
				"rot": {
					"Cuerpo": Vector3(-4, 0, 0),
					"Brazo.L": Vector3(0, 0, -3),
					"Antebrazo.L": Vector3(0, -28, -36),
					"Brazo.R": Vector3(0, 0, 3),
					"Antebrazo.R": Vector3(0, 28, 36),
					"Cadera": Vector3(4, 0, 0),
					"Cadera.001": Vector3(24, 0, 0),
					"Pelo": Vector3(-10, 0, 0)
				},
				"pos": {"Cuerpo": Vector3(0, -0.02, 0)}
			}
		]
	))

	# 18. idle_preparar_dormir_arbol: Bosteza, se estira y se apoya contra el tronco del árbol antes de dormir
	_registrar_en_libreria(lib, "idle_preparar_dormir_arbol", construir_animacion_huesos(
		anim_player, skel, 3.20, Animation.LOOP_NONE, [
			{"t": 0.00, "rot": {}},
			{
				"t": 0.75,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 0),
					"Brazo.L": Vector3(0, -2, 3),
					"Antebrazo.L": Vector3(0, -18, 42),
					"Brazo.R": Vector3(0, 2, -3),
					"Antebrazo.R": Vector3(0, 18, -42),
					"Cadera": Vector3(-4, 0, 0),
					"Cadera.001": Vector3(18, 0, 0),
					"Pelo": Vector3(-12, 0, 0)
				}
			},
			{
				"t": 1.65,
				"rot": {
					"Cuerpo": Vector3(-5, 0, 0),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -24, -40),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 24, 40),
					"Cadera": Vector3(-4, 0, 0),
					"Cadera.001": Vector3(-14, 0, 0),
					"Pelo": Vector3(-6, 0, 0)
				}
			},
			{
				"t": 2.55,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 4),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -26, -42),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 26, 42),
					"Cadera": Vector3(-4, 0, 2),
					"Cadera.001": Vector3(-18, 0, 4),
					"Pelo": Vector3(-8, 0, 8)
				}
			},
			{
				"t": 3.20,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 4),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -26, -42),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 26, 42),
					"Cadera": Vector3(-4, 0, 2),
					"Cadera.001": Vector3(-18, 0, 4),
					"Pelo": Vector3(-8, 0, 8)
				}
			}
		]
	))

	# 19. idle_dormir_arbol: Respiración suave apoyado en el tronco del árbol
	_registrar_en_libreria(lib, "idle_dormir_arbol", construir_animacion_huesos(
		anim_player, skel, 3.60, Animation.LOOP_LINEAR, [
			{
				"t": 0.00,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 4),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -26, -42),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 26, 42),
					"Cadera": Vector3(-4, 0, 2),
					"Cadera.001": Vector3(-18, 0, 4),
					"Pelo": Vector3(-8, 0, 8)
				}
			},
			{
				"t": 1.80,
				"rot": {
					"Cuerpo": Vector3(-7, 0, 6),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -26, -42),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 26, 42),
					"Cadera": Vector3(-4, 0, 2),
					"Cadera.001": Vector3(-14, 0, 2),
					"Pelo": Vector3(-11, 0, 10)
				}
			},
			{
				"t": 3.60,
				"rot": {
					"Cuerpo": Vector3(-6, 0, 4),
					"Brazo.L": Vector3(0, -2, -3),
					"Antebrazo.L": Vector3(0, -26, -42),
					"Brazo.R": Vector3(0, 2, 3),
					"Antebrazo.R": Vector3(0, 26, 42),
					"Cadera": Vector3(-4, 0, 2),
					"Cadera.001": Vector3(-18, 0, 4),
					"Pelo": Vector3(-8, 0, 8)
				}
			}
		]
	))
