extends RefCounted
class_name ExpresionEspectralHelper

## Helper compartido de expresiones faciales (cejas, ojos, boca emisiva, copete)
## y micro-animaciones idle para EnemigoEspectral y BossEspectral.

enum Expresion {
	NEUTRAL_IDLE,
	CURIOSO,
	RISITA_MALVADA,
	ACECHO,
	ANTICIPANDO_ATAQUE,
	RUGIDO_ATAQUE,
	PANICO_VULNERABLE,
	DOLOR_IMPACTO,
	FURIA_TOTAL,
	RITUAL_INVOCACION,
	DESPERTANDO
}

const SHADER_BOCA: Shader = preload("res://shaders/components/peligros/boca_espectral.gdshader")
const SHADER_OJOS: Shader = preload("res://shaders/components/peligros/ojos_espectrales.gdshader")
const FIDGETS_IDLE: Array[String] = ["mirar_lado", "risita", "mueca_bostezo"]

const DURACION_CIERRE_PARPADEO: float = 0.05
const DURACION_MANTEN_PARPADEO: float = 0.025
const DURACION_APERTURA_PARPADEO: float = 0.08
const DURACION_TOTAL_PARPADEO: float = DURACION_CIERRE_PARPADEO + DURACION_MANTEN_PARPADEO + DURACION_APERTURA_PARPADEO

var _es_boss: bool = false
var _modelo_raiz: Node3D = null
var _nodo_cejas: MeshInstance3D = null
var _nodo_ojos: Node3D = null
var _nodo_copete: Node3D = null
var _nodo_cuerpo: MeshInstance3D = null

var _mat_cejas: ShaderMaterial = null
var _mat_boca: ShaderMaterial = null
var _mat_cuerpo_rostro: ShaderMaterial = null
var _mat_ojos: ShaderMaterial = null

var _pos_base_ojos: Vector3 = Vector3.ZERO
var _escala_base_ojos: Vector3 = Vector3.ONE
var _rot_base_copete: Vector3 = Vector3.ZERO
var _centro_ojo_y_comp: float = 0.0

var _tiempo: float = 0.0
var _expresion_actual: Expresion = Expresion.NEUTRAL_IDLE

# Parpadeo
var factor_parpadeo: float = 0.0
var _tiempo_proximo_parpadeo: float = 3.0
var _en_parpadeo: bool = false
var _tiempo_parpadeo: float = 0.0
var _parpadeo_doble_pendiente: bool = false
var _pausa_doble: float = 0.0

# Fidgets idle
var _fidget_actual: String = ""
var _ultimo_fidget: String = ""
var _tiempo_fidget_restante: float = 0.0
var _tiempo_para_fidget: float = 3.5

# Estado interpolado de expresión
var _ceja_ang_izq: float = 0.0
var _ceja_ang_der: float = 0.0
var _ceja_alt_izq: float = 0.0
var _ceja_alt_der: float = 0.0
var _ojo_escala_y: float = 1.0
var _ojo_offset_x: float = 0.0
var _boca_apertura: float = 1.0
var _boca_ancho: float = 1.0
var _boca_curvatura: float = 0.0
var _boca_offset_y: float = 0.0
var _copete_rot_x: float = 0.0
var _copete_rot_z: float = 0.0

func configurar(
	modelo_raiz: Node3D,
	mat_cuerpo_base: Material,
	mat_rojo_base: StandardMaterial3D,
	es_boss: bool
) -> void:
	_modelo_raiz = modelo_raiz
	_es_boss = es_boss
	_centro_ojo_y_comp = -0.020 if es_boss else 0.0
	_tiempo_proximo_parpadeo = randf_range(2.8, 5.6) if es_boss else randf_range(2.1, 4.5)
	_tiempo_para_fidget = randf_range(2.6, 5.2)

	if not is_instance_valid(_modelo_raiz):
		return

	var prefijo: String = "Boss_" if es_boss else "Enemigo_"
	_nodo_cejas = _modelo_raiz.get_node_or_null(prefijo + "Cejas") as MeshInstance3D
	_nodo_ojos = _modelo_raiz.get_node_or_null(prefijo + "Ojos") as Node3D
	_nodo_copete = _modelo_raiz.get_node_or_null(prefijo + "Copete") as Node3D
	_nodo_cuerpo = _modelo_raiz.get_node_or_null(prefijo + "Cuerpo") as MeshInstance3D

	if is_instance_valid(_nodo_ojos):
		_pos_base_ojos = _nodo_ojos.position
		_escala_base_ojos = _nodo_ojos.scale
	if is_instance_valid(_nodo_copete):
		_rot_base_copete = _nodo_copete.rotation

	var centro_ceja_der: Vector3 = Vector3(0.25, 0.19, 0.81) if es_boss else Vector3(0.24, 0.12, 0.84)
	var centro_boca_vec: Vector3 = Vector3(0.0, -0.413, 0.988) if es_boss else Vector3(0.0, -0.445, 0.872)

	if is_instance_valid(_nodo_cejas) and mat_cuerpo_base is ShaderMaterial:
		_mat_cejas = (mat_cuerpo_base as ShaderMaterial).duplicate() as ShaderMaterial
		_mat_cejas.render_priority = -5
		_mat_cejas.set_shader_parameter("ceja_activa", 1.0)
		_mat_cejas.set_shader_parameter("ceja_centro_der", centro_ceja_der)
		_nodo_cejas.set_surface_override_material(0, _mat_cejas)

	if is_instance_valid(_nodo_cuerpo) and mat_cuerpo_base is ShaderMaterial:
		_mat_cuerpo_rostro = (mat_cuerpo_base as ShaderMaterial).duplicate() as ShaderMaterial
		_mat_cuerpo_rostro.set_shader_parameter("boca_activa", 1.0)
		_mat_cuerpo_rostro.set_shader_parameter("centro_boca", centro_boca_vec)
		_nodo_cuerpo.set_surface_override_material(0, _mat_cuerpo_rostro)

	if is_instance_valid(_nodo_cuerpo) and _nodo_cuerpo.mesh != null and _nodo_cuerpo.mesh.get_surface_count() > 1:
		_mat_boca = ShaderMaterial.new()
		_mat_boca.shader = SHADER_BOCA
		_mat_boca.render_priority = -5
		_mat_boca.set_shader_parameter("centro_boca", centro_boca_vec)
		if is_instance_valid(mat_rojo_base):
			_mat_boca.set_shader_parameter("color_boca", mat_rojo_base.albedo_color)
			_mat_boca.set_shader_parameter("color_emision", mat_rojo_base.emission)
			_mat_boca.set_shader_parameter("energia_emision", mat_rojo_base.emission_energy_multiplier)
		_nodo_cuerpo.set_surface_override_material(1, _mat_boca)

	if _nodo_ojos is MeshInstance3D:
		var mesh_ojos: MeshInstance3D = _nodo_ojos as MeshInstance3D
		_mat_ojos = ShaderMaterial.new()
		_mat_ojos.shader = SHADER_OJOS
		_mat_ojos.render_priority = -5
		var xf_ojos: Transform3D = _nodo_ojos.transform
		_mat_ojos.set_shader_parameter("ojos_a_modelo", xf_ojos)
		_mat_ojos.set_shader_parameter("modelo_a_ojos", xf_ojos.affine_inverse())
		_mat_ojos.set_shader_parameter("ojo_centro_y", -0.015 if es_boss else -0.082)
		_mat_ojos.set_shader_parameter("ceja_centro_der", centro_ceja_der)
		_mat_ojos.set_shader_parameter("ceja_angulo_base", 0.536 if es_boss else 0.311)
		_mat_ojos.set_shader_parameter("ceja_grosor_inf", 0.036 if es_boss else 0.030)
		_mat_ojos.set_shader_parameter("ceja_margen_ojo", 0.012)
		if is_instance_valid(mat_rojo_base):
			_mat_ojos.set_shader_parameter("color_ojo", mat_rojo_base.albedo_color)
			_mat_ojos.set_shader_parameter("color_emision", mat_rojo_base.emission)
			_mat_ojos.set_shader_parameter("energia_emision", mat_rojo_base.emission_energy_multiplier)
		mesh_ojos.set_surface_override_material(0, _mat_ojos)

func obtener_expresion_actual() -> Expresion:
	return _expresion_actual

func obtener_mat_cejas() -> ShaderMaterial:
	return _mat_cejas

func obtener_mat_boca() -> ShaderMaterial:
	return _mat_boca

func obtener_mat_cuerpo_rostro() -> ShaderMaterial:
	return _mat_cuerpo_rostro

func obtener_mat_ojos() -> ShaderMaterial:
	return _mat_ojos

func obtener_nodo_ojos() -> Node3D:
	return _nodo_ojos

func forzar_parpadeo(doble: bool = false) -> void:
	_en_parpadeo = true
	_tiempo_parpadeo = 0.0
	_pausa_doble = 0.0
	_parpadeo_doble_pendiente = doble

func forzar_fidget(nombre: String) -> void:
	_fidget_actual = nombre
	_ultimo_fidget = nombre
	_tiempo_fidget_restante = 1.9
	if nombre == "mirar_lado":
		forzar_parpadeo(false)

func cancelar_fidget() -> void:
	_fidget_actual = ""
	_tiempo_fidget_restante = 0.0
	_tiempo_para_fidget = randf_range(2.6, 5.2)

func resetear() -> void:
	cancelar_fidget()
	_en_parpadeo = false
	_tiempo_parpadeo = 0.0
	_parpadeo_doble_pendiente = false
	_pausa_doble = 0.0
	factor_parpadeo = 0.0
	_expresion_actual = Expresion.NEUTRAL_IDLE
	_ceja_ang_izq = 0.0
	_ceja_ang_der = 0.0
	_ceja_alt_izq = 0.0
	_ceja_alt_der = 0.0
	_ojo_escala_y = 1.0
	_ojo_offset_x = 0.0
	_boca_apertura = 1.0
	_boca_ancho = 1.0
	_boca_curvatura = 0.0
	_boca_offset_y = 0.0
	_copete_rot_x = 0.0
	_copete_rot_z = 0.0
	_aplicar_a_nodos()

func sincronizar_materiales(fade: float, factor_tangible: float, mat_rojo: StandardMaterial3D) -> void:
	if is_instance_valid(_mat_cejas):
		_mat_cejas.set_shader_parameter("fade", fade)
		_mat_cejas.set_shader_parameter("factor_tangible", factor_tangible)
	if is_instance_valid(_mat_cuerpo_rostro):
		_mat_cuerpo_rostro.set_shader_parameter("fade", fade)
		_mat_cuerpo_rostro.set_shader_parameter("factor_tangible", factor_tangible)
	if is_instance_valid(_mat_boca):
		_mat_boca.set_shader_parameter("fade", fade)
		if is_instance_valid(mat_rojo):
			_mat_boca.set_shader_parameter("color_boca", mat_rojo.albedo_color)
			_mat_boca.set_shader_parameter("color_emision", mat_rojo.emission)
			_mat_boca.set_shader_parameter("energia_emision", mat_rojo.emission_energy_multiplier)
	if is_instance_valid(_mat_ojos):
		_mat_ojos.set_shader_parameter("fade", fade)
		if is_instance_valid(mat_rojo):
			_mat_ojos.set_shader_parameter("color_ojo", mat_rojo.albedo_color)
			_mat_ojos.set_shader_parameter("color_emision", mat_rojo.emission)
			_mat_ojos.set_shader_parameter("energia_emision", mat_rojo.emission_energy_multiplier)

func actualizar(delta: float, expresion_base: Expresion, permitir_fidget_idle: bool) -> Dictionary:
	delta = maxf(delta, 0.0)
	_tiempo += delta

	# 1. Gestión de micro-expresiones idle
	if not permitir_fidget_idle:
		if not _fidget_actual.is_empty():
			cancelar_fidget()
	else:
		if not _fidget_actual.is_empty():
			_tiempo_fidget_restante -= delta
			if _tiempo_fidget_restante <= 0.0:
				_fidget_actual = ""
				_tiempo_para_fidget = randf_range(2.6, 5.2)
		else:
			_tiempo_para_fidget -= delta
			if _tiempo_para_fidget <= 0.0:
				var opciones: Array[String] = []
				for f in FIDGETS_IDLE:
					if f != _ultimo_fidget:
						opciones.append(f)
				var elegido: String = opciones[randi() % opciones.size()]
				forzar_fidget(elegido)

	var expresion_efectiva: Expresion = expresion_base
	if permitir_fidget_idle and not _fidget_actual.is_empty():
		if _fidget_actual == "mirar_lado":
			expresion_efectiva = Expresion.CURIOSO
		elif _fidget_actual == "risita":
			expresion_efectiva = Expresion.RISITA_MALVADA
	_expresion_actual = expresion_efectiva

	# 2. Gestión de parpadeo
	var suprimir_parpadeo: bool = expresion_efectiva == Expresion.DOLOR_IMPACTO or expresion_efectiva == Expresion.FURIA_TOTAL
	if suprimir_parpadeo:
		_en_parpadeo = false
		_pausa_doble = 0.0
		factor_parpadeo = 0.0
	else:
		_actualizar_parpadeo(delta, expresion_efectiva == Expresion.PANICO_VULNERABLE)

	# 3. Objetivos faciales y offsets de cuerpo/manos según expresión
	var t_ang_izq: float = 0.0
	var t_ang_der: float = 0.0
	var t_alt_izq: float = 0.0
	var t_alt_der: float = 0.0
	var t_ojo_y: float = 1.0
	var t_ojo_x: float = 0.0
	var t_boca_ap: float = 1.0
	var t_boca_an: float = 1.0
	var t_boca_curv: float = 0.0
	var t_boca_y: float = 0.0
	var t_cop_x: float = sin(_tiempo * 2.2) * 0.04
	var t_cop_z: float = cos(_tiempo * 1.8) * 0.04

	var fx := {
		"offset_y": 0.0,
		"pitch": 0.0,
		"roll": 0.0,
		"yaw": 0.0,
		"mano_y_izq": 0.0,
		"mano_y_der": 0.0,
		"mano_z_izq": 0.0,
		"mano_z_der": 0.0,
		"escala_resp": 1.0 + sin(_tiempo * 2.4) * 0.025
	}

	if permitir_fidget_idle and _fidget_actual == "mueca_bostezo":
		var fase: float = clampf(1.0 - (_tiempo_fidget_restante / 1.9), 0.0, 1.0)
		var pico: float = sin(fase * PI)
		t_alt_izq = 0.055 * pico
		t_alt_der = 0.055 * pico
		t_ang_izq = 0.24 * pico
		t_ang_der = -0.24 * pico
		t_ojo_y = lerpf(1.0, 0.58, pico)
		t_boca_ap = lerpf(1.0, 1.36, pico)
		t_boca_an = lerpf(1.0, 0.86, pico)
		t_boca_curv = -0.04 * pico
		t_cop_x = -0.10 * pico
		fx["pitch"] = -0.10 * pico
		fx["offset_y"] = 0.05 * pico
		fx["mano_y_izq"] = 0.10 * pico
		fx["mano_y_der"] = 0.10 * pico
		fx["mano_z_izq"] = -0.08 * pico
		fx["mano_z_der"] = -0.08 * pico
	else:
		match expresion_efectiva:
			Expresion.NEUTRAL_IDLE:
				var resp: float = sin(_tiempo * 2.4)
				t_alt_izq = resp * 0.010
				t_alt_der = resp * 0.010
				t_boca_ap = 0.98 + resp * 0.05
				t_boca_curv = 0.02
			Expresion.CURIOSO:
				var mirada: float = sin(_tiempo * 2.6)
				t_ojo_x = mirada * (0.040 if _es_boss else 0.032)
				t_ang_izq = -0.06
				t_ang_der = -0.18
				t_alt_izq = -0.008
				t_alt_der = 0.045
				t_ojo_y = 1.04
				t_boca_ap = 0.82
				t_boca_an = 0.86
				t_boca_curv = 0.03
				t_cop_z = mirada * 0.10
				fx["yaw"] = mirada * 0.22
				fx["roll"] = mirada * 0.08
			Expresion.RISITA_MALVADA:
				var risa: float = absf(sin(_tiempo * 14.0))
				t_ang_izq = -0.08
				t_ang_der = 0.08
				t_alt_izq = 0.015 + risa * 0.015
				t_alt_der = 0.015 + risa * 0.015
				t_ojo_y = 0.54
				t_boca_ap = 1.02 + risa * 0.26
				t_boca_an = 1.14
				t_boca_curv = 0.075
				t_cop_x = -0.08 - risa * 0.05
				fx["offset_y"] = risa * 0.06
				fx["pitch"] = -0.06 + risa * 0.05
				fx["mano_y_izq"] = 0.10 + risa * 0.08
				fx["mano_y_der"] = 0.10 + (1.0 - risa) * 0.08
				fx["mano_z_izq"] = 0.12
				fx["mano_z_der"] = 0.12
			Expresion.ACECHO:
				var ang_acecho: float = 0.08 if _es_boss else 0.12
				t_ang_izq = -ang_acecho
				t_ang_der = ang_acecho
				t_alt_izq = -0.015
				t_alt_der = -0.015
				t_ojo_y = 0.85
				t_boca_ap = 0.90
				t_boca_an = 1.10
				t_boca_curv = 0.05
				t_cop_x = 0.10
			Expresion.ANTICIPANDO_ATAQUE:
				var ang_ant: float = 0.11 if _es_boss else 0.16
				t_ang_izq = -ang_ant
				t_ang_der = ang_ant
				t_alt_izq = -0.024
				t_alt_der = -0.024
				t_ojo_y = 0.82
				t_boca_ap = 1.24 + sin(_tiempo * 18.0) * 0.07
				t_boca_an = 1.08
				t_boca_curv = -0.035
				t_cop_x = -0.12
			Expresion.RUGIDO_ATAQUE:
				var ang_rug: float = 0.14 if _es_boss else 0.20
				t_ang_izq = -ang_rug
				t_ang_der = ang_rug
				t_alt_izq = -0.028
				t_alt_der = -0.028
				t_ojo_y = 1.05
				t_boca_ap = 1.38 + sin(_tiempo * 26.0) * 0.08
				t_boca_an = 1.14
				t_boca_curv = -0.055
				t_cop_x = 0.13
			Expresion.PANICO_VULNERABLE:
				var temblor: float = sin(_tiempo * 34.0)
				var ang_pan: float = 0.42 if _es_boss else 0.34
				t_ang_izq = ang_pan
				t_ang_der = -ang_pan
				t_alt_izq = 0.055
				t_alt_der = 0.055
				t_ojo_y = 1.18
				t_ojo_x = temblor * (0.032 if _es_boss else 0.024)
				t_boca_ap = 1.26 + absf(temblor) * 0.10
				t_boca_an = 0.80
				t_boca_curv = -0.065
				t_cop_z = temblor * 0.12
				t_cop_x = -0.11
			Expresion.DOLOR_IMPACTO:
				var ang_dol: float = 0.32 if _es_boss else 0.26
				t_ang_izq = ang_dol
				t_ang_der = -ang_dol
				t_alt_izq = 0.030
				t_alt_der = 0.030
				t_ojo_y = 0.22
				t_boca_ap = 1.34
				t_boca_an = 1.12
				t_boca_curv = -0.065
				t_cop_x = -0.13
			Expresion.FURIA_TOTAL:
				var pulso_f: float = sin(_tiempo * 28.0)
				var ang_fur: float = 0.15 if _es_boss else 0.22
				t_ang_izq = -ang_fur
				t_ang_der = ang_fur
				t_alt_izq = -0.032
				t_alt_der = -0.032
				t_ojo_y = 0.88 + pulso_f * 0.06
				t_boca_ap = 1.42 + pulso_f * 0.08
				t_boca_an = 1.18
				t_boca_curv = -0.060
				t_cop_x = -0.13
				t_cop_z = pulso_f * 0.10
			Expresion.RITUAL_INVOCACION:
				t_ang_izq = -0.10
				t_ang_der = 0.10
				t_alt_izq = 0.025
				t_alt_der = 0.025
				t_ojo_y = 1.06
				t_boca_ap = 1.22 + sin(_tiempo * 14.0) * 0.10
				t_boca_an = 0.94
				t_boca_curv = 0.04
				t_cop_x = -0.11
				t_cop_z = sin(_tiempo * 6.0) * 0.10
			Expresion.DESPERTANDO:
				t_ang_izq = -0.08
				t_ang_der = 0.08
				t_alt_izq = 0.015
				t_alt_der = 0.015
				t_ojo_y = 1.05
				t_boca_ap = 1.15
				t_boca_an = 1.04
				t_cop_x = -0.08

	var k: float = clampf(12.0 * delta, 0.0, 1.0)
	_ceja_ang_izq = lerpf(_ceja_ang_izq, t_ang_izq, k)
	_ceja_ang_der = lerpf(_ceja_ang_der, t_ang_der, k)
	_ceja_alt_izq = lerpf(_ceja_alt_izq, t_alt_izq, k)
	_ceja_alt_der = lerpf(_ceja_alt_der, t_alt_der, k)
	_ojo_escala_y = lerpf(_ojo_escala_y, t_ojo_y, k)
	_ojo_offset_x = lerpf(_ojo_offset_x, t_ojo_x, k)
	_boca_apertura = lerpf(_boca_apertura, t_boca_ap, k)
	_boca_ancho = lerpf(_boca_ancho, t_boca_an, k)
	_boca_curvatura = lerpf(_boca_curvatura, t_boca_curv, k)
	_boca_offset_y = lerpf(_boca_offset_y, t_boca_y, k)
	_copete_rot_x = lerpf(_copete_rot_x, t_cop_x, k)
	_copete_rot_z = lerpf(_copete_rot_z, t_cop_z, k)

	_aplicar_a_nodos()
	return fx

func _actualizar_parpadeo(delta: float, nervioso: bool) -> void:
	if _en_parpadeo:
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
				_pausa_doble = 0.09
			else:
				_tiempo_proximo_parpadeo = randf_range(0.8, 1.8) if nervioso else (randf_range(2.8, 5.6) if _es_boss else randf_range(2.1, 4.5))
	elif _pausa_doble > 0.0:
		_pausa_doble -= delta
		factor_parpadeo = 0.0
		if _pausa_doble <= 0.0:
			_pausa_doble = 0.0
			_en_parpadeo = true
			_tiempo_parpadeo = 0.0
	else:
		factor_parpadeo = 0.0
		_tiempo_proximo_parpadeo -= delta
		if _tiempo_proximo_parpadeo <= 0.0:
			forzar_parpadeo(randf() < 0.20)

func _aplicar_a_nodos() -> void:
	if is_instance_valid(_mat_cejas):
		_mat_cejas.set_shader_parameter("ceja_angulo_izq", _ceja_ang_izq)
		_mat_cejas.set_shader_parameter("ceja_angulo_der", _ceja_ang_der)
		_mat_cejas.set_shader_parameter("ceja_altura_izq", _ceja_alt_izq)
		_mat_cejas.set_shader_parameter("ceja_altura_der", _ceja_alt_der)

	for mat_b in [_mat_boca, _mat_cuerpo_rostro]:
		if is_instance_valid(mat_b):
			mat_b.set_shader_parameter("apertura_boca", _boca_apertura)
			mat_b.set_shader_parameter("ancho_boca", _boca_ancho)
			mat_b.set_shader_parameter("curvatura_boca", _boca_curvatura)
			mat_b.set_shader_parameter("desplazamiento_y_boca", _boca_offset_y)

	if is_instance_valid(_mat_ojos):
		_mat_ojos.set_shader_parameter("ojo_escala_y", _ojo_escala_y)
		_mat_ojos.set_shader_parameter("factor_parpadeo", factor_parpadeo)
		_mat_ojos.set_shader_parameter("ojo_offset_x", _ojo_offset_x)
		_mat_ojos.set_shader_parameter("ceja_angulo_izq", _ceja_ang_izq)
		_mat_ojos.set_shader_parameter("ceja_angulo_der", _ceja_ang_der)
		_mat_ojos.set_shader_parameter("ceja_altura_izq", _ceja_alt_izq)
		_mat_ojos.set_shader_parameter("ceja_altura_der", _ceja_alt_der)

	if is_instance_valid(_nodo_ojos):
		_nodo_ojos.scale = _escala_base_ojos
		_nodo_ojos.position = _pos_base_ojos

	if is_instance_valid(_nodo_copete):
		_nodo_copete.rotation = Vector3(
			_rot_base_copete.x + _copete_rot_x,
			_rot_base_copete.y,
			_rot_base_copete.z + _copete_rot_z
		)
