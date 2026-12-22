extends CharacterBase
class_name Fantasma

const MAT_FANTASMA_CUERPO = preload("res://assets/materiales/personajes/m_fantasma_cuerpo.tres")

signal aura_estado_actualizado(activo: bool, progreso_cooldown: float)

@onready var habilidad_aura: HabilidadAura = get_node_or_null("HabilidadAura")
@onready var habilidad_posesion: HabilidadPosesion = get_node_or_null("HabilidadPosesion")
@onready var modelo_fantasma: Node3D = get_node_or_null("fantasma")
@onready var anim_player: AnimationPlayer = get_node_or_null("fantasma/AnimationPlayer")
@onready var estela_fantasma: CPUParticles3D = get_node_or_null("EstelaFantasma")
@onready var particulas_impacto_fantasma: CPUParticles3D = get_node_or_null("ParticulasImpactoFantasma")
@onready var luz_fantasma: OmniLight3D = get_node_or_null("OmniLight3D")

var _pos_y_inicial_fantasma: float = 0.36
var _escala_base_fantasma: Vector3 = Vector3(0.5, 0.5, 0.5)
var _tiempo_flotacion: float = 0.0
var _vel_osc_actual: float = 2.2
var _tilt_espectral_pitch: float = 0.0
var _tilt_espectral_roll: float = 0.0
var _rotacion_y_anterior: float = 0.0
var _vel_horizontal_anterior: float = 0.0
var _rotacion_inicial_modelo_fantasma: Vector3 = Vector3(0.0, PI, 0.0)
var _pos_anterior_remoto: Vector3 = Vector3.ZERO

# ─────────────────────────────────────────────────────────────────────────────
# SQUASH & STRETCH Y RESPUESTA DINÁMICA (EL FANTASMA - ETÉREO Y FLUIDO)
# ─────────────────────────────────────────────────────────────────────────────
const ALTURA_BASE_FANTASMA: float = 0.686 # Distancia desde el pivote del modelo hasta la base de la túnica/manto
const ALTURA_CIMA_FANTASMA: float = 0.706 # Distancia desde el pivote del modelo hasta la coronilla de la cabeza
var _tiempo_squash_pisada_companero: float = 0.0
const DURACION_SQUASH_PISADA_COMPANERO: float = 0.32
const MOMENTO_MAXIMA_COMPRESION_PISADA: float = 0.12 # 0.12s para alcanzar la compresión máxima
var _en_compresion_pisada: bool = false
var _signo_escala_fantasma: Vector3 = Vector3(-1.0, 1.0, -1.0)

var _tiempo_impulso_salto_fantasma: float = 0.0
var _duracion_impulso_salto_fantasma: float = 0.16

var _tiempo_aterrizaje_fantasma: float = 0.0
var _duracion_aterrizaje_fantasma: float = 0.22
var _fuerza_impacto_aterrizaje_fantasma: float = 0.0

var _squash_stretch_fantasma: Vector3 = Vector3.ONE
var _offset_y_squash_fantasma: float = 0.0
var _pulso_luz_salto: float = 0.0
var _estaba_en_suelo_fantasma: bool = true
var _loop_planeo_activo: bool = false
var _loop_mover_activo: bool = false
var _vel_y_remoto_anterior_fantasma: float = 0.0

## Control de reproducción de animaciones del fantasma (Idle y flotar/movimiento).
@export var animaciones_activas: bool = true
@export var flotacion_procedural_activa: bool = true
var _anim_actual: String = ""
var _nombre_anim_idle: String = ""
var _nombre_anim_mover: String = ""
var _helper_anim: AnimacionPersonajeHelper = null
var _vel_y_remoto_actual_fantasma: float = 0.0
var _vel_horizontal_remoto: float = 0.0
var _tiempo_aura_activar: float = 0.0
var _tiempo_quieto_continuo: float = 0.0
var _durmiendo_flote: bool = false
var _en_borde_plataforma: bool = false
var _tiempo_borde_fantasma: float = 0.0
var _estado_sueno_fantasma: String = ""
var _tiempo_preparar_sueno: float = 0.0
var _paso_parpadeo_sueno: int = 0
var _silueta_desactivada_por_sueno: bool = false
var _silueta_original_sueno: bool = true
var _arbol_reposo_cercano: Node3D = null
var _pos_x_inicial_fantasma: float = 0.0
var _pos_z_inicial_fantasma: float = 0.0
var _oculto_por_escondite: bool = false
var _sin_silueta_por_escondite: bool = false
var _offset_z_arbol_fantasma: float = 0.24
var _pos_y_inicial_luz_fantasma: float = 0.35
var _pos_z_inicial_luz_fantasma: float = 0.0
var _modo_arbol_compartido: String = ""
var _signo_lado_arbol: float = 0.0
const DISTANCIA_ARBOL_DORMIR: float = 2.6
const TIEMPO_DORMIR_FANTASMA: float = 60.0
const TIEMPO_DORMIR_ARBOL_FANTASMA: float = 30.0
var sync_anim_estado: int = 0 # 0=idle, 1=mover, 2=salto_subida, 3=salto_caida, 4=planeo, 5=aura_activar, 6=aura_mantener

func _ready():
	# Configurar parámetros propios del Fantasma: movimiento etéreo, fluido y suavemente deslizante
	VELOCIDAD = 4.8
	ACELERACION_SUELO = 17.0
	DESACELERACION_SUELO = 21.0
	ACELERACION_AIRE = 21.0
	DESACELERACION_AIRE = 15.0
	VELOCIDAD_ROTACION_PERSONAJE = 11.0

	# Salto único elevado con suspensión en el ápice (Apex Float) y caída suave
	FUERZA_SALTO = 9.8
	MULTIPLICADOR_SEGUNDO_SALTO = 1.0
	MULTIPLICADOR_CAIDA = 0.65
	MULTIPLICADOR_CORTE_SALTO = 1.8
	MULTIPLICADOR_GRAVEDAD_APICE = 0.38
	UMBRAL_VELOCIDAD_APICE = 1.8
	VELOCIDAD_MAX_CAIDA = 9.5
	TIEMPO_COYOTE = 0.12
	TIEMPO_BUFFER_SALTO = 0.12
	MAX_SALTOS = 1

	# Habilidad de levitación espectral (Slow-Fall / Glide al mantener presionado el botón de salto)
	PUEDE_PLANEAR = true
	MULTIPLICADOR_CAIDA_PLANEO = 0.18
	VELOCIDAD_MAX_CAIDA_PLANEO = 1.85
	MULTIPLICADOR_VELOCIDAD_PLANEO = 1.20
	MULTIPLICADOR_ACELERACION_PLANEO = 1.35
	SUAVIDAD_FRENADO_PLANEO = 18.0

	# Silueta etérea cian/azul místico para el personaje espiritual (Fantasma)
	color_silueta = Color(0.2, 0.8, 1.0, 0.85)

	super()
	_rotacion_y_anterior = rotacion_inicial.y
	add_to_group("fantasmas")
	add_to_group("jugadores")
	# Fantasma pertenece solo a la capa 3 (Plano Espiritual)

	collision_layer = 1 << 2   # solo capa 3
	# Máscara: detecta capa 1 (entorno), capa 3 (plataformas espirituales), capa 4 (monedas/triggers)
	collision_mask = (1 << 0) | (1 << 2) | (1 << 3)

	var red_mgr = _get_red_manager()
	if is_instance_valid(red_mgr):
		red_mgr.registrar_jugador(self)

	if es_activo() and controles_tactiles:
		if controles_tactiles.has_method("configurar_personaje_local"):
			controles_tactiles.configurar_personaje_local(self)
		elif controles_tactiles.has_method("configurar_estilo_personaje"):
			controles_tactiles.configurar_estilo_personaje(true)

	if is_instance_valid(habilidad_aura):
		habilidad_aura.estado_cambiado.connect(_on_aura_estado_cambiado)

	if not is_instance_valid(habilidad_posesion):
		habilidad_posesion = get_node_or_null("HabilidadPosesion") as HabilidadPosesion
		if not habilidad_posesion:
			habilidad_posesion = HabilidadPosesion.new()
			habilidad_posesion.name = "HabilidadPosesion"
			add_child(habilidad_posesion)

	if is_instance_valid(modelo_fantasma):
		_pos_x_inicial_fantasma = modelo_fantasma.position.x
		_pos_y_inicial_fantasma = modelo_fantasma.position.y
		_pos_z_inicial_fantasma = modelo_fantasma.position.z
	if is_instance_valid(luz_fantasma):
		_pos_y_inicial_luz_fantasma = luz_fantasma.position.y
		_pos_z_inicial_luz_fantasma = luz_fantasma.position.z
		_escala_base_fantasma = modelo_fantasma.scale.abs()
		_rotacion_inicial_modelo_fantasma = modelo_fantasma.rotation
		_signo_escala_fantasma = Vector3(
			signf(modelo_fantasma.scale.x) if modelo_fantasma.scale.x != 0.0 else -1.0,
			signf(modelo_fantasma.scale.y) if modelo_fantasma.scale.y != 0.0 else 1.0,
			signf(modelo_fantasma.scale.z) if modelo_fantasma.scale.z != 0.0 else -1.0
		)
	_rotacion_y_anterior = rotation.y
	_pos_anterior_remoto = global_position

	if is_instance_valid(modelo_fantasma):
		_aplicar_material_cuerpo()
		_helper_anim = AnimacionPersonajeHelper.new()
		_helper_anim.configurar_parpadeo(modelo_fantasma, 1, Vector3(0.005, -0.080, 0.855), 0.275, 0.294, 0.706)
		actualizar_silueta_oclusion()

	_configurar_animaciones()
	_configurar_particulas_lowpoly_fantasma()
	
	aplicar_vista_camara_activa()

	var arm = obtener_spring_arm()
	if arm:
		arm.collision_mask = (1 << 0) | (1 << 2)

func _on_aura_estado_cambiado(activo: bool, progreso_cooldown: float):
	aura_estado_actualizado.emit(activo, progreso_cooldown)
	if activo:
		_tiempo_aura_activar = 0.36
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		detener_interaccion_pareja()
		if animaciones_activas and is_instance_valid(anim_player) and anim_player.has_animation("aura_activar") and is_on_floor():
			_anim_actual = "aura_activar"
			anim_player.play("aura_activar", 0.10)
			anim_player.seek(0.0, true)
			anim_player.speed_scale = 1.0
	else:
		_tiempo_aura_activar = 0.0

func esta_quieto_para_interaccion() -> bool:
	var poseyendo: bool = is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo()
	var con_aura: bool = is_instance_valid(habilidad_aura) and habilidad_aura.esta_activa()
	return super() and not poseyendo and not con_aura and not _en_compresion_pisada

func _al_iniciar_interaccion_pareja(nombre_anim: String) -> void:
	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
		if nombre_anim == "corazon_inicio" or nombre_anim == "pareja_reverencia" or nombre_anim == "pareja_saludo":
			_helper_anim.forzar_parpadeo(nombre_anim == "corazon_inicio")
	if animaciones_activas and is_instance_valid(anim_player) and anim_player.has_animation(nombre_anim):
		_anim_actual = nombre_anim
		anim_player.play(nombre_anim, 0.18)
		anim_player.seek(0.0, true)
		anim_player.speed_scale = 1.0

func _al_detener_interaccion_pareja() -> void:
	if is_instance_valid(modelo_fantasma):
		modelo_fantasma.visible = true
		modelo_fantasma.position.x = _pos_x_inicial_fantasma
	if _oculto_por_escondite or _sin_silueta_por_escondite:
		_oculto_por_escondite = false
		_sin_silueta_por_escondite = false
		if not _durmiendo_flote and _estado_sueno_fantasma != "preparar_arbol" and _estado_sueno_fantasma != "dormir_arbol":
			_establecer_silueta_sueno(false)

const ENTORNO_FANTASMA = preload("res://assets/materiales/entorno/entorno_fantasma.tres")

func obtener_entorno_personaje() -> Environment:
	return ENTORNO_FANTASMA

func obtener_cull_mask_personaje() -> int:
	# Ver todas las capas excepto la Capa 2 (aviso de silueta translúcida exclusivo para el Vivo)
	return 1048575 & ~(1 << 1)

func actualizar_visibilidad_local(preservar_rotacion_camara: bool = false):
	super(preservar_rotacion_camara)
	var arm = obtener_spring_arm()
	if arm:
		arm.collision_mask = (1 << 0) | (1 << 2)


func _physics_process(delta):
	if is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo():
		# El fantasma está fusionado en el objeto poseído
		return

	var vel_y_previa = velocity.y

	if not es_activo():
		var red_mgr = _get_red_manager()
		var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
		if es_offline_o_solo:
			procesar_salto_base(delta)
			aplicar_friccion_y_movimiento(Vector3.ZERO, delta)
			_comprobar_aterrizaje_fisico(vel_y_previa)
			_actualizar_animaciones(delta)
		return

	if entrada_bloqueada():
		procesar_salto_base(delta)
		aplicar_friccion_y_movimiento(Vector3.ZERO, delta)
		_comprobar_aterrizaje_fisico(vel_y_previa)
		_actualizar_animaciones(delta)
		return

	procesar_salto_base(delta)
	procesar_movimiento_base(delta)
	_comprobar_aterrizaje_fisico(vel_y_previa)
	_actualizar_animaciones(delta)

	if not esta_en_camara_libre() and (Input.is_action_just_pressed("interactuar") or (InputMap.has_action("habilidad_especial") and Input.is_action_just_pressed("habilidad_especial"))):
		activar_habilidad_especial()

func _comprobar_aterrizaje_fisico(vel_y_previa: float) -> void:
	var en_suelo = is_on_floor()
	if en_suelo and not _estaba_en_suelo_fantasma and vel_y_previa < -1.0:
		_iniciar_animacion_aterrizaje_fantasma(vel_y_previa)
		_emitir_rafaga_particulas_impacto_fantasma(vel_y_previa < -4.5)
	_estaba_en_suelo_fantasma = en_suelo

func debe_mostrar_sombra_aterrizaje() -> bool:
	return super() and not (is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo())

func _process(delta: float):
	if is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo():
		_pos_anterior_remoto = global_position
		if es_activo():
			procesar_camara_base(delta)
		actualizar_sombra_aterrizaje()
		return

	super(delta)

	var vel_total: float = 0.0
	var vel_horizontal: float = 0.0
	var red_mgr = _get_red_manager()
	var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if es_activo() or es_offline_o_solo:
		vel_total = velocity.length()
		vel_horizontal = Vector2(velocity.x, velocity.z).length()
		_vel_horizontal_remoto = vel_horizontal
	else:
		var desp = global_position - _pos_anterior_remoto
		if sync_velocity.length_squared() > 0.04:
			vel_total = sync_velocity.length()
			vel_horizontal = Vector2(sync_velocity.x, sync_velocity.z).length()
		elif desp.length_squared() > 0.0001:
			vel_total = desp.length() / maxf(delta, 0.001)
			vel_horizontal = Vector2(desp.x, desp.z).length() / maxf(delta, 0.001)
		else:
			vel_total = 0.0
			vel_horizontal = 0.0
		_vel_horizontal_remoto = vel_horizontal

		# Detección remota de salto y aterrizaje en multijugador para el fantasma
		var vel_y_remoto = sync_velocity.y if sync_velocity.length_squared() > 0.04 else (desp.y / maxf(delta, 0.001) if absf(desp.y) > 0.005 else 0.0)
		_vel_y_remoto_actual_fantasma = vel_y_remoto
		if vel_y_remoto > 3.0 and _tiempo_impulso_salto_fantasma <= 0.0:
			_iniciar_animacion_salto_fantasma()
		elif vel_y_remoto < -1.0:
			_vel_y_remoto_anterior_fantasma = vel_y_remoto
		elif absf(vel_y_remoto) < 0.4 and _vel_y_remoto_anterior_fantasma < -1.0:
			_iniciar_animacion_aterrizaje_fantasma(_vel_y_remoto_anterior_fantasma)
			_vel_y_remoto_anterior_fantasma = 0.0

		_actualizar_animaciones(delta)
		_pos_anterior_remoto = global_position

	if _helper_anim != null:
		_helper_anim.actualizar_parpadeo(delta)
	_actualizar_squash_stretch_fantasma(delta)
	_procesar_flotacion_visual(delta, vel_horizontal)
	_actualizar_estela(vel_total)

func obtener_distancia_camara_deseada() -> float:
	var cam_mgr = _get_camara_config_manager()
	if is_instance_valid(cam_mgr) and cam_mgr.has_method("esta_camara_estatica") and cam_mgr.esta_camara_estatica():
		return cam_mgr.obtener_distancia_camara()
	if is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo():
		var obj = habilidad_posesion.obtener_objeto_poseido()
		if is_instance_valid(obj):
			return obj.obtener_distancia_camara_adaptada()
	return super()

func obtener_altura_spring_arm_deseada() -> float:
	var cam_mgr = _get_camara_config_manager()
	if is_instance_valid(cam_mgr) and cam_mgr.has_method("esta_camara_estatica") and cam_mgr.esta_camara_estatica():
		return cam_mgr.obtener_altura_spring_arm()
	if is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo():
		var obj = habilidad_posesion.obtener_objeto_poseido()
		if is_instance_valid(obj):
			return obj.obtener_altura_camara_adaptada()
	return super()

func _procesar_flotacion_visual(delta: float, vel_horizontal: float):
	if not is_instance_valid(modelo_fantasma): return

	var planeando = esta_planeando()
	var en_vortice = esta_absorbido_en_vortice()
	if es_activo():
		var am_p = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
		if planeando and not _loop_planeo_activo:
			_loop_planeo_activo = true
			if is_instance_valid(am_p):
				am_p.iniciar_loop("fantasma_planeo", "loop_planeo", global_position, -12.5, 1.0)
		elif planeando and _loop_planeo_activo:
			if is_instance_valid(am_p):
				am_p.actualizar_loop("fantasma_planeo", 1.0, 1.0, global_position)
		elif not planeando and _loop_planeo_activo:
			_loop_planeo_activo = false
			if is_instance_valid(am_p):
				am_p.detener_loop("fantasma_planeo", 0.18)

		var moviendo_hum := (not planeando) and (not (is_instance_valid(habilidad_posesion) and habilidad_posesion.esta_poseyendo())) and vel_horizontal > 0.45
		if moviendo_hum:
			var factor_vel_m := clampf(vel_horizontal / VELOCIDAD, 0.25, 1.0)
			if not _loop_mover_activo:
				_loop_mover_activo = true
				if is_instance_valid(am_p):
					am_p.iniciar_loop("fantasma_mover", "loop_fantasma_mover", global_position, -15.5, 1.0)
			elif is_instance_valid(am_p):
				am_p.actualizar_loop("fantasma_mover", factor_vel_m, lerpf(0.95, 1.08, factor_vel_m), global_position)
		elif _loop_mover_activo:
			_loop_mover_activo = false
			if is_instance_valid(am_p):
				am_p.detener_loop("fantasma_mover", 0.18)
	var en_aura = is_instance_valid(habilidad_aura) and habilidad_aura.esta_activa()
	var factor_vel = clampf(vel_horizontal / VELOCIDAD, 0.0, 1.0)

	var en_sueno_prep: bool = _estado_sueno_fantasma == "preparar" and not _durmiendo_flote
	var u_prep: float = smoothstep(1.15, 2.85, _tiempo_preparar_sueno) if en_sueno_prep else 0.0
	var factor_sueno: float = 1.0 if _durmiendo_flote else u_prep
	var en_arbol_prep: bool = _estado_sueno_fantasma == "preparar_arbol"
	var en_arbol_dormir: bool = _estado_sueno_fantasma == "dormir_arbol"
	var en_arbol: bool = en_arbol_prep or en_arbol_dormir
	var u_arbol: float = 1.0 if en_arbol_dormir else (smoothstep(0.30, 2.20, _tiempo_preparar_sueno) if en_arbol_prep else 0.0)

	# 1. Transición continua de frecuencia y ondulación suave pura (sin cortes en los ápices)
	var vel_osc_objetivo = 6.0 if en_vortice else (1.25 if (_durmiendo_flote or en_arbol_dormir) else (3.6 if planeando else (2.8 if en_aura else (2.0 + factor_vel * 0.8))))
	_vel_osc_actual = lerpf(_vel_osc_actual, vel_osc_objetivo, 1.0 - exp(-4.0 * delta))
	_tiempo_flotacion += delta * _vel_osc_actual

	var amp_base: float = 0.08 if en_vortice else (0.048 if planeando else (0.040 if en_aura else (0.030 + factor_vel * 0.012)))
	var amplitud_objetivo = lerpf(amp_base, 0.012, u_arbol) if en_arbol else lerpf(amp_base, 0.008, factor_sueno)
	var off_sueno: float = (-0.26 * u_arbol) if en_arbol else (-0.38 * factor_sueno)
	var offset_flotacion = (sin(_tiempo_flotacion) * amplitud_objetivo + (0.045 if en_aura else 0.0) + off_sueno) if flotacion_procedural_activa else ((0.045 if en_aura else 0.0) + off_sueno)

	# 2. Inclinación en Curvas / Banking (Roll en Z al girar)
	var diff_ang = wrapf(rotation.y - _rotacion_y_anterior, -PI, PI)
	var vel_giro = diff_ang / maxf(delta, 0.001)
	_rotacion_y_anterior = rotation.y
	var objetivo_roll = 0.0
	if en_vortice:
		objetivo_roll = sin(_tiempo_flotacion * 2.0) * 0.35
	elif _durmiendo_flote:
		objetivo_roll = sin(_tiempo_flotacion * 0.55) * 0.07
	elif en_arbol:
		objetivo_roll = (-_signo_lado_arbol * 0.11 * u_arbol) if _modo_arbol_compartido == "juntos" else (-0.05 * u_arbol)
		if en_arbol_prep and _tiempo_preparar_sueno >= 2.20 and _tiempo_preparar_sueno <= 3.00:
			objetivo_roll += sin(smoothstep(2.20, 3.00, _tiempo_preparar_sueno) * TAU) * 0.05
	elif en_sueno_prep and _tiempo_preparar_sueno >= 2.35 and _tiempo_preparar_sueno <= 3.15:
		objetivo_roll = sin(smoothstep(2.35, 3.15, _tiempo_preparar_sueno) * TAU) * 0.08
	elif absf(diff_ang) >= 0.002 and vel_horizontal >= 0.20:
		objetivo_roll = clampf(-vel_giro * 0.045, -0.15, 0.15) * (0.35 + factor_vel * 0.65)
	_tilt_espectral_roll = lerpf(_tilt_espectral_roll, objetivo_roll, 1.0 - exp(-8.0 * delta))
	modelo_fantasma.rotation.z = _rotacion_inicial_modelo_fantasma.z + _tilt_espectral_roll

	# 3. Inercia de Aceleración y Frenado / Drag en X (Pitch)
	var acel_horizontal = (vel_horizontal - _vel_horizontal_anterior) / maxf(delta, 0.001)
	_vel_horizontal_anterior = vel_horizontal
	var inercia_freno = clampf(acel_horizontal * 0.008, -0.06, 0.06) if vel_horizontal >= 0.20 else 0.0
	var obj_pitch = 0.0
	if en_vortice:
		obj_pitch = 0.28
	elif _durmiendo_flote:
		obj_pitch = -1.42
	elif en_sueno_prep:
		obj_pitch = -1.42 * u_prep
	elif en_arbol:
		obj_pitch = -0.24 * u_arbol
	elif _en_borde_plataforma:
		obj_pitch = 0.14
	elif planeando:
		obj_pitch = 0.12
	elif esta_derrapando:
		obj_pitch = -0.10
	elif vel_horizontal > 0.2:
		obj_pitch = (factor_vel * 0.10) + inercia_freno
	else:
		obj_pitch = 0.0
	var offset_pareja := Vector3.ZERO
	var rot_y_pareja: float = 0.0
	var ocultar_bajo_tierra: bool = false
	var desactivar_silueta_escondite: bool = false
	if interaccion_pareja_actual == "pareja_vueltas_mareo":
		var tp_m: float = _tiempo_interaccion_pareja_transcurrido
		var dist_orb: float = clampf(Vector2(_companero_interaccion.global_position.x - global_position.x, _companero_interaccion.global_position.z - global_position.z).length(), 0.75, 1.5) if (is_instance_valid(_companero_interaccion) and _companero_interaccion.is_inside_tree()) else 1.0
		if tp_m < 2.65:
			var theta: float = smoothstep(0.0, 2.65, tp_m) * 2.0 * TAU
			var u_in: float = smoothstep(0.0, 0.25, tp_m)
			var u_out: float = 1.0 - smoothstep(2.40, 2.68, tp_m)
			var factor_vuelo: float = u_in * u_out
			offset_pareja = Vector3(dist_orb * sin(theta), sin(theta * 2.0) * 0.14, -dist_orb * (1.0 - cos(theta)))
			rot_y_pareja = theta - (PI * 0.5) * factor_vuelo
			obj_pitch = 0.20 * factor_vuelo
			objetivo_roll = -0.22 * factor_vuelo
			_tilt_espectral_roll = lerpf(_tilt_espectral_roll, objetivo_roll, 1.0 - exp(-8.0 * delta))
			modelo_fantasma.rotation.z = _rotacion_inicial_modelo_fantasma.z + _tilt_espectral_roll
		elif tp_m < 4.65:
			offset_pareja.y = absf(sin((tp_m - 2.65) * 11.0)) * 0.10
	elif interaccion_pareja_actual == "pareja_escondite_susto":
		var tp_e: float = _tiempo_interaccion_pareja_transcurrido
		desactivar_silueta_escondite = tp_e >= 0.02 and tp_e <= 3.35
		if tp_e < 0.72:
			offset_pareja.y = -1.15 * smoothstep(0.0, 0.72, tp_e)
		elif tp_e < 2.92:
			offset_pareja.y = -1.15
			ocultar_bajo_tierra = true
		elif tp_e < 3.35:
			var u_s: float = smoothstep(2.92, 3.35, tp_e)
			offset_pareja.y = lerpf(-0.95, 0.42, u_s)
			offset_pareja.z = -0.22 * u_s
		else:
			var u_r: float = smoothstep(3.35, 4.80, tp_e)
			offset_pareja.y = lerpf(0.42, 0.0, u_r) + sin(tp_e * 10.0) * 0.05 * (1.0 - u_r)
			offset_pareja.z = lerpf(-0.22, 0.0, u_r)

	if desactivar_silueta_escondite != _sin_silueta_por_escondite:
		_sin_silueta_por_escondite = desactivar_silueta_escondite
		if desactivar_silueta_escondite:
			_establecer_silueta_sueno(true)
		elif not _durmiendo_flote and _estado_sueno_fantasma != "preparar_arbol" and _estado_sueno_fantasma != "dormir_arbol":
			_establecer_silueta_sueno(false)

	if ocultar_bajo_tierra != _oculto_por_escondite:
		_oculto_por_escondite = ocultar_bajo_tierra
		modelo_fantasma.visible = not ocultar_bajo_tierra

	var vel_pitch: float = 3.2 if (_durmiendo_flote or en_sueno_prep or en_arbol or _en_borde_plataforma) else 8.0
	_tilt_espectral_pitch = lerpf(_tilt_espectral_pitch, obj_pitch, 1.0 - exp(-vel_pitch * delta))
	modelo_fantasma.rotation.x = _rotacion_inicial_modelo_fantasma.x + _tilt_espectral_pitch
	modelo_fantasma.rotation.y = _rotacion_inicial_modelo_fantasma.y + rot_y_pareja

	# 4. Squash & Stretch Espectral / Respiración elástica
	var target_scale = Vector3(
		_escala_base_fantasma.x * _squash_stretch_fantasma.x * _signo_escala_fantasma.x,
		_escala_base_fantasma.y * _squash_stretch_fantasma.y * _signo_escala_fantasma.y,
		_escala_base_fantasma.z * _squash_stretch_fantasma.z * _signo_escala_fantasma.z
	)
	modelo_fantasma.scale = modelo_fantasma.scale.lerp(target_scale, 1.0 - exp(-24.0 * delta))

	# 5. ANCLAJE MATEMÁTICO DIRECTO A LA BASE:
	# La base del manto se mantiene fija en el plano de flotación / reposo.
	# Toda compresión y estiramiento ocurre estrictamente desde la base (la cabeza y el cuerpo bajan hacia la base):
	var escala_y_actual = absf(modelo_fantasma.scale.y) / _escala_base_fantasma.y
	var y_base_fija = _pos_y_inicial_fantasma - ALTURA_BASE_FANTASMA + offset_flotacion + offset_pareja.y
	var y_pos_anclada = y_base_fija + (ALTURA_BASE_FANTASMA * escala_y_actual)
	modelo_fantasma.position.x = (_pos_x_inicial_fantasma + offset_pareja.x) if interaccion_pareja_actual == "pareja_vueltas_mareo" else lerpf(modelo_fantasma.position.x, _pos_x_inicial_fantasma, 1.0 - exp(-10.0 * delta))
	modelo_fantasma.position.y = lerpf(modelo_fantasma.position.y, y_pos_anclada, 1.0 - exp(-26.0 * delta))
	var z_obj_arbol: float = ((_pos_z_inicial_fantasma + _offset_z_arbol_fantasma * u_arbol) if en_arbol else _pos_z_inicial_fantasma) + offset_pareja.z
	modelo_fantasma.position.z = lerpf(modelo_fantasma.position.z, z_obj_arbol, 1.0 - exp(-10.0 * delta))

	# 6. Pulso de luminosidad espectral al moverse, saltar o levitar
	if is_instance_valid(luz_fantasma):
		var f_sueno_luz: float = maxf(factor_sueno, u_arbol)
		luz_fantasma.position.y = _pos_y_inicial_luz_fantasma + (modelo_fantasma.position.y - _pos_y_inicial_fantasma) - (0.16 * f_sueno_luz)
		luz_fantasma.position.z = _pos_z_inicial_luz_fantasma + (modelo_fantasma.position.z - _pos_z_inicial_fantasma)
		var energia_base: float = 0.0 if _oculto_por_escondite else lerpf(0.80 + factor_vel * 0.20, 0.26, f_sueno_luz)
		var energia_objetivo = 1.65 if en_vortice else (1.15 if planeando else (1.05 if en_aura else energia_base))
		luz_fantasma.light_energy = lerpf(luz_fantasma.light_energy, energia_objetivo + _pulso_luz_salto, 1.0 - exp(-6.0 * delta))
		_pulso_luz_salto = move_toward(_pulso_luz_salto, 0.0, 2.5 * delta)

	var dormido_burbujas: bool = _durmiendo_flote or en_arbol_dormir
	var pos_burbuja: Vector3 = Vector3(0.0, 0.54, 0.05) if en_arbol_dormir else Vector3(0.0, 0.38, 0.12)
	actualizar_burbujas_sueno(dormido_burbujas, pos_burbuja, delta)

func activar_habilidad_especial():
	if is_instance_valid(habilidad_posesion):
		if habilidad_posesion.esta_poseyendo():
			habilidad_posesion.desposeer()
			return
		elif habilidad_posesion.puede_poseer_algo():
			habilidad_posesion.intentar_poseer()
			return

	if is_instance_valid(habilidad_aura):
		habilidad_aura.intentar_activar()

func _actualizar_estela(vel_total: float):
	if is_instance_valid(estela_fantasma):
		var planeando = esta_planeando()
		var en_vortice = esta_absorbido_en_vortice()
		var tiene_input = false
		if es_activo():
			tiene_input = not entrada_bloqueada() and (obtener_direccion_movimiento() != Vector3.ZERO)

		var esta_moviendose = false
		if en_vortice or planeando:
			esta_moviendose = true
		elif es_activo():
			esta_moviendose = (tiene_input and vel_total > 0.25) or (vel_total > 0.85)
		else:
			esta_moviendose = vel_total > 0.55

		estela_fantasma.emitting = esta_moviendose
		
		if esta_moviendose:
			var factor = clampf((vel_total - 0.25) / maxf(VELOCIDAD - 0.25, 0.1), 0.0, 1.0)
			if en_vortice:
				factor = 1.0
			elif planeando:
				factor = maxf(factor, 0.85) # Emisión espectral potenciada durante levitación
			estela_fantasma.scale_amount_min = lerpf(0.5, 0.95 if en_vortice else 0.85, factor)
			estela_fantasma.scale_amount_max = lerpf(0.75, 1.60 if en_vortice else 1.30, factor)
			estela_fantasma.initial_velocity_min = lerpf(0.2, 0.85 if en_vortice else 0.55, factor)
			estela_fantasma.initial_velocity_max = lerpf(0.4, 1.45 if en_vortice else 1.05, factor)

# ─────────────────────────────────────────────────────────────────────────────
# GESTIÓN DE ANIMACIONES (Idle y flotar_001)
# ─────────────────────────────────────────────────────────────────────────────

func _configurar_animaciones():
	if not anim_player:
		anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not anim_player:
		return

	_nombre_anim_idle = _resolver_nombre_animacion(["Idle", "Idle_001", "Idle.001"])
	_nombre_anim_mover = _resolver_nombre_animacion(["flotar_001", "Flotar_001", "Flotar.001", "flotar.001", "caminar_001", "caminar.001"])

	var duracion_ciclo = 38.0 / 30.0 # Ajusta el ciclo a la duración real de los keyframes (1.25s) para un bucle continuo sin pausa
	for nombre_anim in [_nombre_anim_idle, _nombre_anim_mover]:
		if not nombre_anim.is_empty() and anim_player.has_animation(nombre_anim):
			var anim = anim_player.get_animation(nombre_anim)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
				anim.length = duracion_ciclo

	if not animaciones_activas:
		anim_player.stop()
		return

	if is_instance_valid(modelo_fantasma):
		var skel := modelo_fantasma.find_child("Skeleton3D", true, false) as Skeleton3D
		if is_instance_valid(skel):
			if _helper_anim == null:
				_helper_anim = AnimacionPersonajeHelper.new()
			_helper_anim.registrar_animaciones_fantasma(anim_player, skel)
			_helper_anim.configurar_fidgets(["idle_mirar", "idle_saludo", "idle_bostezo_flote", "idle_mirar_particulas"])

	if not _nombre_anim_idle.is_empty() and anim_player.has_animation(_nombre_anim_idle):
		anim_player.play(_nombre_anim_idle)
		_anim_actual = _nombre_anim_idle

func _resolver_nombre_animacion(candidatos: Array[String]) -> String:
	if not anim_player:
		return ""
	for c in candidatos:
		if anim_player.has_animation(c):
			return c
	var lista = anim_player.get_animation_list()
	for c in candidatos:
		var c_norm = c.to_lower().replace(".", "_").replace(" ", "_")
		for anim_nom in lista:
			var anim_norm = anim_nom.to_lower().replace(".", "_").replace(" ", "_")
			if anim_norm == c_norm:
				return anim_nom
	return ""

func _comprobar_borde_plataforma() -> bool:
	if not is_inside_tree() or not is_on_floor():
		return false
	var espacio := get_world_3d().direct_space_state
	if not espacio:
		return false
	var dir_frente: Vector3 = -global_transform.basis.z
	dir_frente.y = 0.0
	if dir_frente.length_squared() < 0.001:
		return false
	dir_frente = dir_frente.normalized()

	var excl: Array[RID] = [get_rid()]
	var mask: int = collision_mask
	var origen_frente: Vector3 = global_position + dir_frente * 0.48 + Vector3.UP * 0.10
	var q_frente := PhysicsRayQueryParameters3D.create(origen_frente, origen_frente + Vector3.DOWN * 0.95, mask, excl)
	if not espacio.intersect_ray(q_frente).is_empty():
		return false

	var origen_atras: Vector3 = global_position - dir_frente * 0.22 + Vector3.UP * 0.10
	var q_atras := PhysicsRayQueryParameters3D.create(origen_atras, origen_atras + Vector3.DOWN * 0.95, mask, excl)
	return not espacio.intersect_ray(q_atras).is_empty()

func _actualizar_animaciones(delta: float):
	if not is_instance_valid(anim_player):
		return

	if not animaciones_activas:
		if anim_player.is_playing():
			anim_player.stop()
			_anim_actual = ""
		return

	var vel_horizontal: float = 0.0
	var vel_y: float = 0.0
	var en_suelo: bool = true
	var red_mgr = _get_red_manager()
	var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

	if es_activo() or es_offline_o_solo:
		vel_horizontal = Vector2(velocity.x, velocity.z).length()
		vel_y = velocity.y
		en_suelo = is_on_floor()
	else:
		vel_horizontal = _vel_horizontal_remoto
		vel_y = _vel_y_remoto_actual_fantasma
		en_suelo = absf(vel_y) < 0.9 and _tiempo_impulso_salto_fantasma <= 0.0

	var planeando = esta_planeando()
	var tiene_input: bool = false
	if es_activo():
		tiene_input = not entrada_bloqueada() and (obtener_direccion_movimiento() != Vector3.ZERO)

	# Determinar si el fantasma está en movimiento:
	# - Si está planeando/levitando, mantiene animación de vuelo/flotación.
	# - Si es el jugador activo con input, basta vel_horizontal > 0.20 para moverse.
	# - Al soltar el stick/teclas, si venía a gran velocidad permite una breve y suave inercia (> 0.85)
	#   antes de transicionar, apagándose con fluidez sin cortes abruptos ni retrasos pesados.
	# - Si es remoto o inactivo, umbral reactivo de 0.55.
	var en_movimiento: bool = false
	if planeando:
		en_movimiento = true
	elif es_activo():
		en_movimiento = (tiene_input and vel_horizontal > 0.20) or (vel_horizontal > 0.85)
	else:
		en_movimiento = vel_horizontal > 0.55

	if _tiempo_aura_activar > 0.0:
		_tiempo_aura_activar = maxf(_tiempo_aura_activar - delta, 0.0)
	var aura_manteniendo: bool = is_instance_valid(habilidad_aura) and habilidad_aura.esta_activa() and not habilidad_aura._en_fase_retraccion_rapida and habilidad_aura.obtener_radio() > 0.0
	var quieto_base: bool = en_suelo and not planeando and not aura_manteniendo and not en_movimiento and not esta_derrapando
	if quieto_base and _comprobar_borde_plataforma():
		_tiempo_borde_fantasma += delta
		_en_borde_plataforma = _tiempo_borde_fantasma >= 0.25
	else:
		_tiempo_borde_fantasma = 0.0
		_en_borde_plataforma = false
	_arbol_reposo_cercano = _buscar_arbol_cercano_reposo() if (quieto_base and not _en_borde_plataforma) else null
	var quieto_reposo: bool = quieto_base and not _en_borde_plataforma and (is_instance_valid(_arbol_reposo_cercano) or (not en_modo_corazones and interaccion_pareja_actual.is_empty()))
	if quieto_reposo:
		_tiempo_quieto_continuo += delta
		if is_instance_valid(_arbol_reposo_cercano):
			var info_comp := _resolver_compartir_arbol(_arbol_reposo_cercano)
			var umbral_arbol: float = 3.0 if bool(info_comp["companero_en_arbol"]) else TIEMPO_DORMIR_ARBOL_FANTASMA
			if _tiempo_quieto_continuo >= umbral_arbol:
				if en_modo_corazones:
					detener_interaccion_pareja()
				_durmiendo_flote = false
				_modo_arbol_compartido = str(info_comp["modo"])
				_signo_lado_arbol = float(info_comp["signo"])
				var dir_obj: Vector3 = info_comp["dir_objetivo"]
				if dir_obj.length_squared() > 0.001:
					var ang_obj: float = atan2(-dir_obj.x, -dir_obj.z)
					rotation.y = lerp_angle(rotation.y, ang_obj, 5.0 * delta)
					var dist_tronco: float = Vector2(global_position.x - _arbol_reposo_cercano.global_position.x, global_position.z - _arbol_reposo_cercano.global_position.z).length() - 0.50
					if is_inside_tree():
						var espacio := get_world_3d().direct_space_state
						if espacio:
							var origen_ray: Vector3 = global_position + Vector3(0.0, -0.1, 0.0)
							var destino_ray: Vector3 = Vector3(_arbol_reposo_cercano.global_position.x, origen_ray.y, _arbol_reposo_cercano.global_position.z)
							var q_tronco := PhysicsRayQueryParameters3D.create(origen_ray, destino_ray, collision_mask | 1, [get_rid()])
							var hit := espacio.intersect_ray(q_tronco)
							if not hit.is_empty():
								dist_tronco = origen_ray.distance_to(hit["position"])
					var pos_obj_xz: Vector3 = _arbol_reposo_cercano.global_position + dir_obj * maxf(0.95, Vector2(global_position.x - _arbol_reposo_cercano.global_position.x, global_position.z - _arbol_reposo_cercano.global_position.z).length() - maxf(dist_tronco - 0.48, 0.0))
					var delta_mov := Vector3(pos_obj_xz.x - global_position.x, 0.0, pos_obj_xz.z - global_position.z)
					if delta_mov.length() > 0.04:
						move_and_collide(delta_mov.normalized() * minf(delta_mov.length(), 2.2 * delta))
					var d_centro: float = Vector2(global_position.x - _arbol_reposo_cercano.global_position.x, global_position.z - _arbol_reposo_cercano.global_position.z).length()
					_offset_z_arbol_fantasma = clampf(d_centro - 0.72, 0.16, 0.36)
				if _estado_sueno_fantasma != "preparar_arbol" and _estado_sueno_fantasma != "dormir_arbol":
					_estado_sueno_fantasma = "preparar_arbol"
					_tiempo_preparar_sueno = 0.0
					_paso_parpadeo_sueno = 0
				_establecer_silueta_sueno(true)
				if _estado_sueno_fantasma == "preparar_arbol":
					_tiempo_preparar_sueno += delta
					if _helper_anim != null:
						if _paso_parpadeo_sueno == 0 and _tiempo_preparar_sueno >= 0.45:
							_paso_parpadeo_sueno = 1
							_helper_anim.forzar_parpadeo(false)
						elif _paso_parpadeo_sueno == 1 and _tiempo_preparar_sueno >= 1.45:
							_paso_parpadeo_sueno = 2
							_helper_anim.forzar_parpadeo(false)
						elif _paso_parpadeo_sueno == 2 and _tiempo_preparar_sueno >= 2.15:
							_paso_parpadeo_sueno = 3
							_helper_anim.forzar_parpadeo(false)
						_helper_anim.establecer_ojos_cerrados(_tiempo_preparar_sueno >= 2.55)
					if _tiempo_preparar_sueno >= 3.20 or (anim_player.assigned_animation == "idle_preparar_dormir_arbol" and not anim_player.is_playing() and _tiempo_preparar_sueno >= 1.50):
						_estado_sueno_fantasma = "dormir_arbol"
				elif _helper_anim != null:
					_helper_anim.establecer_ojos_cerrados(true)
			else:
				_modo_arbol_compartido = ""
				_signo_lado_arbol = 0.0
				_estado_sueno_fantasma = ""
				_tiempo_preparar_sueno = 0.0
				_paso_parpadeo_sueno = 0
				_durmiendo_flote = false
				_establecer_silueta_sueno(false)
				if _helper_anim != null:
					_helper_anim.establecer_ojos_cerrados(false)
		elif not en_modo_corazones and interaccion_pareja_actual.is_empty():
			_modo_arbol_compartido = ""
			_signo_lado_arbol = 0.0
			if _tiempo_quieto_continuo >= TIEMPO_DORMIR_FANTASMA:
				if _estado_sueno_fantasma.is_empty() or _estado_sueno_fantasma == "preparar_arbol" or _estado_sueno_fantasma == "dormir_arbol":
					_estado_sueno_fantasma = "preparar"
					_tiempo_preparar_sueno = 0.0
					_paso_parpadeo_sueno = 0
					_durmiendo_flote = false
				if _estado_sueno_fantasma == "preparar":
					_tiempo_preparar_sueno += delta
					_establecer_silueta_sueno(_tiempo_preparar_sueno >= 1.15)
					if _helper_anim != null:
						if _paso_parpadeo_sueno == 0 and _tiempo_preparar_sueno >= 0.45:
							_paso_parpadeo_sueno = 1
							_helper_anim.forzar_parpadeo(false)
						elif _paso_parpadeo_sueno == 1 and _tiempo_preparar_sueno >= 1.45:
							_paso_parpadeo_sueno = 2
							_helper_anim.forzar_parpadeo(false)
						elif _paso_parpadeo_sueno == 2 and _tiempo_preparar_sueno >= 2.15:
							_paso_parpadeo_sueno = 3
							_helper_anim.forzar_parpadeo(false)
						_helper_anim.establecer_ojos_cerrados(_tiempo_preparar_sueno >= 2.55)
					if _tiempo_preparar_sueno >= 3.20 or (anim_player.assigned_animation == "idle_preparar_dormir_flote" and not anim_player.is_playing() and _tiempo_preparar_sueno >= 1.50):
						_estado_sueno_fantasma = "dormir"
						_durmiendo_flote = true
				elif _estado_sueno_fantasma == "dormir":
					_durmiendo_flote = true
					_establecer_silueta_sueno(true)
					if _helper_anim != null:
						_helper_anim.establecer_ojos_cerrados(true)
			else:
				_estado_sueno_fantasma = ""
				_tiempo_preparar_sueno = 0.0
				_paso_parpadeo_sueno = 0
				_durmiendo_flote = false
				_establecer_silueta_sueno(false)
				if _helper_anim != null:
					_helper_anim.establecer_ojos_cerrados(false)
		else:
			_modo_arbol_compartido = ""
			_signo_lado_arbol = 0.0
			_estado_sueno_fantasma = ""
			_tiempo_preparar_sueno = 0.0
			_paso_parpadeo_sueno = 0
			_durmiendo_flote = false
			_establecer_silueta_sueno(false)
			if _helper_anim != null:
				_helper_anim.establecer_ojos_cerrados(false)
	else:
		_tiempo_quieto_continuo = 0.0
		_estado_sueno_fantasma = ""
		_tiempo_preparar_sueno = 0.0
		_paso_parpadeo_sueno = 0
		_durmiendo_flote = false
		_arbol_reposo_cercano = null
		_modo_arbol_compartido = ""
		_signo_lado_arbol = 0.0
		_establecer_silueta_sueno(false)
		if _helper_anim != null:
			_helper_anim.establecer_ojos_cerrados(false)

	var anim_deseada = _nombre_anim_idle
	var blend_time = 0.20
	var speed = 0.75

	if not es_activo() and not es_offline_o_solo:
		# En multijugador remoto, obedecer el estado replicado por la autoridad del Fantasma
		match sync_anim_estado:
			4:
				if anim_player.has_animation("planeo"):
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = "planeo"
					blend_time = 0.16
					speed = 1.0
			5:
				if anim_player.has_animation("aura_activar") and aura_manteniendo:
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = "aura_activar"
					blend_time = 0.10
					speed = 1.0
			6:
				if anim_player.has_animation("aura_mantener") and aura_manteniendo:
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = "aura_mantener"
					blend_time = 0.18
					speed = 1.15 if en_movimiento else 1.0
			2:
				if anim_player.has_animation("salto_subida"):
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = "salto_subida"
					blend_time = 0.10
					speed = 1.10
			3:
				if anim_player.has_animation("salto_caida"):
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = "salto_caida"
					blend_time = 0.18
					speed = 1.0
			1:
				if _helper_anim != null: _helper_anim.cancelar_fidget()
				anim_deseada = _nombre_anim_mover if not _nombre_anim_mover.is_empty() else _nombre_anim_idle
				blend_time = 0.18
				speed = clampf((vel_horizontal / VELOCIDAD) * 0.90, 0.65, 1.10)
			_:
				if not interaccion_pareja_actual.is_empty() and anim_player.has_animation(interaccion_pareja_actual):
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = interaccion_pareja_actual
					blend_time = 0.18
					speed = 1.0
				elif en_modo_corazones:
					if _helper_anim != null: _helper_anim.cancelar_fidget()
					anim_deseada = _nombre_anim_idle
					blend_time = 0.22
					speed = 0.75
				else:
					var fidget_rem: String = _helper_anim.actualizar_fidget_idle(delta, anim_player) if _helper_anim != null else ""
					if not fidget_rem.is_empty():
						anim_deseada = fidget_rem
						blend_time = 0.22
						speed = 1.0
					else:
						anim_deseada = _nombre_anim_idle
						blend_time = 0.20
						speed = 0.75
	elif planeando and anim_player.has_animation("planeo"):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = "planeo"
		blend_time = 0.16
		speed = 1.0
		if es_activo(): sync_anim_estado = 4
	elif aura_manteniendo:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		if _tiempo_aura_activar > 0.0 and anim_player.has_animation("aura_activar"):
			anim_deseada = "aura_activar"
			blend_time = 0.10
			speed = 1.0
			if es_activo(): sync_anim_estado = 5
		elif anim_player.has_animation("aura_mantener"):
			anim_deseada = "aura_mantener"
			blend_time = 0.18
			speed = 1.15 if en_movimiento else 1.0
			if es_activo(): sync_anim_estado = 6
	elif not en_suelo:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		if (vel_y > 0.8 or _tiempo_impulso_salto_fantasma > 0.0) and anim_player.has_animation("salto_subida"):
			anim_deseada = "salto_subida"
			blend_time = 0.10
			speed = 1.10
			if es_activo(): sync_anim_estado = 2
		elif anim_player.has_animation("salto_caida"):
			anim_deseada = "salto_caida"
			blend_time = 0.18
			speed = 1.0
			if es_activo(): sync_anim_estado = 3
		else:
			anim_deseada = _nombre_anim_mover if not _nombre_anim_mover.is_empty() else _nombre_anim_idle
			blend_time = 0.18
			speed = 0.85
			if es_activo(): sync_anim_estado = 1
	elif en_movimiento:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = _nombre_anim_mover if not _nombre_anim_mover.is_empty() else _nombre_anim_idle
		blend_time = 0.18
		speed = clampf((vel_horizontal / VELOCIDAD) * 0.90, 0.65, 1.10)
		if es_activo(): sync_anim_estado = 1
	elif _en_borde_plataforma and anim_player.has_animation("equilibrio_borde"):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = "equilibrio_borde"
		blend_time = 0.55
		speed = 1.0
		if es_activo(): sync_anim_estado = 0
	elif not interaccion_pareja_actual.is_empty() and anim_player.has_animation(interaccion_pareja_actual):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = interaccion_pareja_actual
		blend_time = 0.18
		speed = 1.0
		if es_activo(): sync_anim_estado = 0
	elif en_modo_corazones:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = _nombre_anim_idle
		blend_time = 0.22
		speed = 0.75
	elif _estado_sueno_fantasma == "preparar_arbol" and anim_player.has_animation("idle_preparar_dormir_arbol"):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = "idle_preparar_dormir_arbol"
		blend_time = 0.28
		speed = 1.0
		if es_activo(): sync_anim_estado = 0
	elif _estado_sueno_fantasma == "dormir_arbol" and anim_player.has_animation("idle_dormir_arbol"):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = "idle_dormir_arbol"
		blend_time = 0.30
		speed = 1.0
		if es_activo(): sync_anim_estado = 0
	elif _estado_sueno_fantasma == "preparar" and anim_player.has_animation("idle_preparar_dormir_flote"):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = "idle_preparar_dormir_flote"
		blend_time = 0.22
		speed = 1.0
		if es_activo(): sync_anim_estado = 0
	elif _durmiendo_flote and anim_player.has_animation("idle_dormir_flote"):
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		anim_deseada = "idle_dormir_flote"
		blend_time = 0.28
		speed = 1.0
		if es_activo(): sync_anim_estado = 0
	else:
		if es_activo(): sync_anim_estado = 0
		var fidget: String = _helper_anim.actualizar_fidget_idle(delta, anim_player) if _helper_anim != null else ""
		if not fidget.is_empty():
			anim_deseada = fidget
			blend_time = 0.22
			speed = 1.0
		else:
			anim_deseada = _nombre_anim_idle
			blend_time = 0.38 if _anim_actual == "equilibrio_borde" else 0.20
			speed = 0.75

	if anim_deseada.is_empty() or not anim_player.has_animation(anim_deseada):
		return

	if _anim_actual != anim_deseada:
		_anim_actual = anim_deseada
		anim_player.play(anim_deseada, blend_time)

	anim_player.speed_scale = speed

# ─────────────────────────────────────────────────────────────────────────────
# CONTROL PROCEDURAL DE SQUASH & STRETCH ESPECTRAL (FANTASMA)
# ─────────────────────────────────────────────────────────────────────────────

func _actualizar_squash_stretch_fantasma(delta: float) -> void:
	if not is_instance_valid(modelo_fantasma):
		return

	var escala_y = 1.0
	var offset_y = 0.0
	var red_mgr = _get_red_manager()
	var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	var en_suelo = is_on_floor() if (es_activo() or es_offline_o_solo) else true
	var planeando = esta_planeando()
	var salto_mantenido = es_activo() and not entrada_bloqueada() and (Input.is_action_pressed("saltar") or Input.is_action_pressed("ui_accept"))
	var en_vortice = esta_absorbido_en_vortice()

	if en_vortice:
		_squash_stretch_fantasma = Vector3.ONE
		_offset_y_squash_fantasma = 0.0
		return

	# 0. Pisada de Compañero (Vivo saltando sobre la cabeza del Fantasma para impulsarse)
	if _tiempo_squash_pisada_companero > 0.0:
		_tiempo_squash_pisada_companero = maxf(_tiempo_squash_pisada_companero - delta, 0.0)
		var transcurrido = DURACION_SQUASH_PISADA_COMPANERO - _tiempo_squash_pisada_companero
		if transcurrido <= MOMENTO_MAXIMA_COMPRESION_PISADA:
			_en_compresion_pisada = true
			var t_sub = transcurrido / MOMENTO_MAXIMA_COMPRESION_PISADA
			escala_y = lerpf(1.0, 0.38, sin(t_sub * (PI * 0.5)))
		else:
			_en_compresion_pisada = false
			var t_reb = (transcurrido - MOMENTO_MAXIMA_COMPRESION_PISADA) / (DURACION_SQUASH_PISADA_COMPANERO - MOMENTO_MAXIMA_COMPRESION_PISADA)
			if t_reb < 0.45:
				var t_sub = t_reb / 0.45
				escala_y = lerpf(0.38, 1.24, sin(t_sub * (PI * 0.5)))
			else:
				var t_sub = (t_reb - 0.45) / 0.55
				escala_y = lerpf(1.24, 1.0, sin(t_sub * (PI * 0.5)))

	# 1. Impulso Instantáneo de Salto Espectral (Lanzamiento explosivo estirándose hacia arriba)
	if _tiempo_impulso_salto_fantasma > 0.0:
		_tiempo_impulso_salto_fantasma = maxf(_tiempo_impulso_salto_fantasma - delta, 0.0)
		var p = 1.0 - (_tiempo_impulso_salto_fantasma / _duracion_impulso_salto_fantasma)
		var factor_impulso = sin((1.0 - p) * (PI * 0.5))
		escala_y = lerpf(1.0, 1.14, factor_impulso)
		offset_y = 0.05 * factor_impulso

	# 2. Frenado / Derrape Espectral (Aplanamiento elástico en el plano de movimiento)
	elif esta_derrapando:
		escala_y = 0.88
		offset_y = -ALTURA_BASE_FANTASMA * (1.0 - escala_y) * 0.5

	# 3. Levitación / Planeo Espectral (Al mantener presionado salto en el aire: manto amplio y majestuoso)
	elif not en_suelo and (planeando or salto_mantenido):
		var respiracion_planeo = sin(_tiempo_flotacion * 2.8) * 0.02
		escala_y = 0.97 + respiracion_planeo
		offset_y = 0.03

	# 4. Flotación libre / Vuelo en el aire (sin mantener levitación)
	elif not en_suelo:
		var vel_y = velocity.y if (es_activo() or es_offline_o_solo) else 0.0
		if vel_y > 1.5:
			# Ascenso suave: alargamiento vertical
			var factor_subida = clampf(vel_y / FUERZA_SALTO, 0.0, 1.0)
			escala_y = 1.0 + (factor_subida * 0.07)
			offset_y = 0.02 * factor_subida
		elif absf(vel_y) <= 1.5:
			# Ápice: relajación flotante natural
			escala_y = 0.98 + sin(_tiempo_flotacion * 2.0) * 0.02
			offset_y = 0.01
		else:
			# Descenso suave en gravedad etérea: estirado hacia abajo
			var factor_caida = clampf(-vel_y / VELOCIDAD_MAX_CAIDA, 0.0, 1.0)
			escala_y = 1.0 + (factor_caida * 0.07)
			offset_y = 0.0

	# 5. Amortiguación de Aterrizaje Espectral (Pivote anclado a la base de la túnica/manto con rebote rápido de gelatina)
	elif _tiempo_aterrizaje_fantasma > 0.0:
		_tiempo_aterrizaje_fantasma = maxf(_tiempo_aterrizaje_fantasma - delta, 0.0)
		var t = 1.0 - (_tiempo_aterrizaje_fantasma / _duracion_aterrizaje_fantasma)
		var f = _fuerza_impacto_aterrizaje_fantasma

		if t < 0.25:
			# Amortiguación veloz tipo gelatina contra el piso con túnica anclada a la base
			var sub_t = t / 0.25
			var max_squash = 1.0 - (0.26 * f)
			escala_y = lerpf(1.0, max_squash, sin(sub_t * (PI * 0.5)))
			offset_y = -ALTURA_BASE_FANTASMA * (1.0 - escala_y)
		elif t < 0.62:
			# Rebote elástico overshoot inmediato
			var sub_t = (t - 0.25) / 0.37
			var max_squash = 1.0 - (0.26 * f)
			var overshoot = 1.0 + (0.14 * f)
			escala_y = lerpf(max_squash, overshoot, sin(sub_t * (PI * 0.5)))
			offset_y = -ALTURA_BASE_FANTASMA * (1.0 - escala_y)
		else:
			# Retorno elástico y fluido al reposo
			var sub_t = (t - 0.62) / 0.38
			var overshoot = 1.0 + (0.14 * f)
			escala_y = lerpf(overshoot, 1.0, sin(sub_t * (PI * 0.5)))
			offset_y = -ALTURA_BASE_FANTASMA * (1.0 - escala_y)
	else:
		# Reposo en el suelo / flotación neutral
		var respiracion_reposo = sin(_tiempo_flotacion * 2.0) * 0.015
		escala_y = 1.0 + respiracion_reposo
		offset_y = 0.0

	# Conservación elástica de volumen tipo gelatina espectral
	var delta_y = escala_y - 1.0
	var escala_xz = clampf(1.0 - (delta_y * 0.45), 0.82, 1.22)
	var escala_objetivo = Vector3(escala_xz, escala_y, escala_xz)

	_squash_stretch_fantasma = _squash_stretch_fantasma.lerp(escala_objetivo, 28.0 * delta)
	_offset_y_squash_fantasma = lerpf(_offset_y_squash_fantasma, offset_y, 28.0 * delta)

static var _malla_nube_lowpoly_fantasma_cache: ArrayMesh = null

## ─────────────────────────────────────────────────────────────────────────────
## INTERACCIÓN COOPERATIVA: PISADA Y SÚPER REBOTE DEL COMPAÑERO VIVO
## ─────────────────────────────────────────────────────────────────────────────

func recibir_pisada_de_companero() -> void:
	_tiempo_squash_pisada_companero = DURACION_SQUASH_PISADA_COMPANERO
	_en_compresion_pisada = true
	_pulso_luz_salto = 0.85
	_emitir_rafaga_particulas_impacto_fantasma(false)
	var am = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am):
		am.reproducir_3d("fantasma_squish", global_position, -2.5, 1.0, 0.05)

@rpc("any_peer", "call_local", "unreliable")
func rpc_recibir_pisada_de_companero() -> void:
	recibir_pisada_de_companero()

func esta_en_fase_compresion_pisada() -> bool:
	return _en_compresion_pisada and _tiempo_squash_pisada_companero > (DURACION_SQUASH_PISADA_COMPANERO - MOMENTO_MAXIMA_COMPRESION_PISADA)

func obtener_altura_cabeza_global() -> float:
	if not is_instance_valid(modelo_fantasma):
		return global_position.y + 0.90
	var escala_y_actual = absf(modelo_fantasma.scale.y) / _escala_base_fantasma.y
	return modelo_fantasma.global_position.y + (ALTURA_CIMA_FANTASMA * escala_y_actual)

static func _crear_malla_nube_lowpoly_fantasma(radio: float = 0.14) -> ArrayMesh:
	if _malla_nube_lowpoly_fantasma_cache != null:
		return _malla_nube_lowpoly_fantasma_cache

	# Construcción procedural de un icosaedro regular (20 caras triangulares) con sombreado flat-shaded
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var verts_raw: Array[Vector3] = [
		Vector3(-1,  t,  0), Vector3( 1,  t,  0), Vector3(-1, -t,  0), Vector3( 1, -t,  0),
		Vector3( 0, -1,  t), Vector3( 0,  1,  t), Vector3( 0, -1, -t), Vector3( 0,  1, -t),
		Vector3( t,  0, -1), Vector3( t,  0,  1), Vector3(-t,  0, -1), Vector3(-t,  0,  1)
	]
	var verts: Array[Vector3] = []
	for v in verts_raw:
		verts.append(v.normalized() * radio)

	var caras: Array[int] = [
		0, 11, 5,   0, 5, 1,    0, 1, 7,    0, 7, 10,   0, 10, 11,
		1, 5, 9,    5, 11, 4,   11, 10, 2,  10, 7, 6,   7, 1, 8,
		3, 9, 4,    3, 4, 2,    3, 2, 6,    3, 6, 8,    3, 8, 9,
		4, 9, 5,    2, 4, 11,   6, 2, 10,   8, 6, 7,    9, 8, 1
	]

	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(0, caras.size(), 3):
		var v0: Vector3 = verts[caras[i]]
		var v1: Vector3 = verts[caras[i + 1]]
		var v2: Vector3 = verts[caras[i + 2]]
		var normal: Vector3 = (v2 - v0).cross(v1 - v0).normalized()
		if normal.dot((v0 + v1 + v2) / 3.0) < 0.0:
			normal = -normal
			var tmp = v1
			v1 = v2
			v2 = tmp
		st.set_normal(normal)
		st.add_vertex(v0)
		st.set_normal(normal)
		st.add_vertex(v1)
		st.set_normal(normal)
		st.add_vertex(v2)

	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.50, 0.88, 1.0, 1.0) # Azul celeste/cian espiritual sólido y luminoso
	mat.roughness = 0.88
	mat.metallic = 0.0
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.65, 0.95)
	mat.emission_energy_multiplier = 0.22
	# Usar TRANSPARENCY_ALPHA con alpha = 1.0 y DEPTH_DRAW_ALWAYS evita activar el X-Ray cian del personaje
	# manteniendo el poliedro 100% sólido y facetado.
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	# Marca stencil (ref 1): el X-Ray del personaje no se dibuja sobre las partículas (solo Desktop)
	if not (OS.get_name() in ["Android", "iOS"]):
		mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
		mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
		mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
		mat.stencil_reference = 1
	st.set_material(mat)

	_malla_nube_lowpoly_fantasma_cache = st.commit()
	return _malla_nube_lowpoly_fantasma_cache

func _configurar_particulas_lowpoly_fantasma() -> void:
	var malla_lowpoly = _crear_malla_nube_lowpoly_fantasma(0.13)
	var curva_escala = Curve.new()
	curva_escala.add_point(Vector2(0.0, 0.40))
	curva_escala.add_point(Vector2(0.20, 1.15))
	curva_escala.add_point(Vector2(0.68, 0.85))
	curva_escala.add_point(Vector2(1.0, 0.0))

	if is_instance_valid(estela_fantasma):
		estela_fantasma.mesh = malla_lowpoly
		# A nivel de la base de la túnica/pies (-0.48) y ligeramente hacia atrás (z = 0.16)
		estela_fantasma.position = Vector3(0.0, -0.48, 0.16)
		estela_fantasma.amount = 10
		estela_fantasma.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		estela_fantasma.emission_box_extents = Vector3(0.15, 0.02, 0.08)
		estela_fantasma.direction = Vector3(0.0, 0.12, 0.85)
		estela_fantasma.spread = 28.0
		estela_fantasma.scale_amount_curve = curva_escala
		estela_fantasma.color_ramp = null
		estela_fantasma.color = Color(1.0, 1.0, 1.0, 1.0)
		estela_fantasma.gravity = Vector3(0.0, 0.12, 0.0)

	if not is_instance_valid(particulas_impacto_fantasma):
		particulas_impacto_fantasma = CPUParticles3D.new()
		particulas_impacto_fantasma.name = "ParticulasImpactoFantasma"
		add_child(particulas_impacto_fantasma)

	particulas_impacto_fantasma.emitting = false
	particulas_impacto_fantasma.one_shot = true
	particulas_impacto_fantasma.mesh = malla_lowpoly
	particulas_impacto_fantasma.position = Vector3(0.0, -0.50, 0.0)
	particulas_impacto_fantasma.amount = 16
	particulas_impacto_fantasma.lifetime = 0.42
	particulas_impacto_fantasma.explosiveness = 0.98
	particulas_impacto_fantasma.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	particulas_impacto_fantasma.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	particulas_impacto_fantasma.emission_ring_height = 0.02
	particulas_impacto_fantasma.emission_ring_radius = 0.28
	particulas_impacto_fantasma.emission_ring_inner_radius = 0.22
	# Expansión radial uniforme en círculo hacia afuera desde la base del fantasma
	particulas_impacto_fantasma.direction = Vector3(0.0, 0.18, 0.0)
	particulas_impacto_fantasma.spread = 15.0
	particulas_impacto_fantasma.flatness = 0.0
	particulas_impacto_fantasma.initial_velocity_min = 0.05
	particulas_impacto_fantasma.initial_velocity_max = 0.14
	particulas_impacto_fantasma.radial_accel_min = 11.0
	particulas_impacto_fantasma.radial_accel_max = 15.0
	particulas_impacto_fantasma.gravity = Vector3(0.0, 0.08, 0.0)
	particulas_impacto_fantasma.damping_min = 6.5
	particulas_impacto_fantasma.damping_max = 8.5
	particulas_impacto_fantasma.scale_amount_min = 0.80
	particulas_impacto_fantasma.scale_amount_max = 1.40
	particulas_impacto_fantasma.scale_amount_curve = curva_escala
	particulas_impacto_fantasma.color_ramp = null
	particulas_impacto_fantasma.color = Color(1.0, 1.0, 1.0, 1.0)

func _emitir_rafaga_particulas_impacto_fantasma(es_impacto_fuerte: bool = false) -> void:
	if not is_instance_valid(particulas_impacto_fantasma):
		return
	particulas_impacto_fantasma.position = Vector3(0.0, -0.50, 0.0)
	particulas_impacto_fantasma.emission_ring_radius = 0.32 if es_impacto_fuerte else 0.26
	particulas_impacto_fantasma.emission_ring_inner_radius = 0.25 if es_impacto_fuerte else 0.20
	particulas_impacto_fantasma.radial_accel_min = 14.5 if es_impacto_fuerte else 10.0
	particulas_impacto_fantasma.radial_accel_max = 19.5 if es_impacto_fuerte else 14.0
	particulas_impacto_fantasma.scale_amount_min = 0.95 if es_impacto_fuerte else 0.75
	particulas_impacto_fantasma.scale_amount_max = 1.60 if es_impacto_fuerte else 1.25
	particulas_impacto_fantasma.restart()
	particulas_impacto_fantasma.emitting = true

func _iniciar_animacion_salto_fantasma() -> void:
	_tiempo_impulso_salto_fantasma = _duracion_impulso_salto_fantasma
	_tiempo_aterrizaje_fantasma = 0.0
	_pulso_luz_salto = 0.75
	_emitir_rafaga_particulas_impacto_fantasma(false)
	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
	if animaciones_activas and is_instance_valid(anim_player) and anim_player.has_animation("salto_subida"):
		_anim_actual = "salto_subida"
		anim_player.play("salto_subida", 0.10)
		anim_player.seek(0.0, true)
		anim_player.speed_scale = 1.10

func _iniciar_animacion_aterrizaje_fantasma(vel_y: float) -> void:
	if _tiempo_aterrizaje_fantasma > (_duracion_aterrizaje_fantasma * 0.75):
		return
	var factor = clampf((abs(vel_y) - 1.0) / 7.0, 0.25, 1.0)
	_fuerza_impacto_aterrizaje_fantasma = factor
	_tiempo_aterrizaje_fantasma = _duracion_aterrizaje_fantasma
	_tiempo_impulso_salto_fantasma = 0.0
	_pulso_luz_salto = 0.3 * factor

func _al_realizar_salto(numero_salto: int):
	super(numero_salto)
	_iniciar_animacion_salto_fantasma()
	var am = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am):
		am.reproducir_3d("fantasma_salto", global_position, -3.5, 1.0, 0.05)

func _al_aterrizar(vel_y: float) -> void:
	super(vel_y)
	_iniciar_animacion_aterrizaje_fantasma(vel_y)
	_emitir_rafaga_particulas_impacto_fantasma(vel_y < -4.5)
	var am = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am):
		am.reproducir_3d("fantasma_aterrizar", global_position, -5.0, 1.0, 0.05)

func _exit_tree() -> void:
	var am = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if _loop_planeo_activo:
		_loop_planeo_activo = false
		if is_instance_valid(am):
			am.detener_loop("fantasma_planeo", 0.1)
	if _loop_mover_activo:
		_loop_mover_activo = false
		if is_instance_valid(am):
			am.detener_loop("fantasma_mover", 0.1)

func _al_iniciar_derrape(velocidad: float, direccion_input: Vector3) -> void:
	super(velocidad, direccion_input)
	_emitir_rafaga_particulas_impacto_fantasma(false)
	if is_instance_valid(estela_fantasma):
		estela_fantasma.emitting = true
		estela_fantasma.scale_amount_max = 1.45

func _al_procesar_derrape(delta: float, velocidad: float) -> void:
	super(delta, velocidad)
	if is_instance_valid(estela_fantasma):
		estela_fantasma.position = Vector3(0.0, -0.48, 0.0)
		estela_fantasma.emitting = true
		estela_fantasma.scale_amount_min = 0.85
		estela_fantasma.scale_amount_max = 1.40
		estela_fantasma.direction = Vector3(0.0, 0.15, -0.65)

func _al_finalizar_derrape() -> void:
	super()
	if is_instance_valid(estela_fantasma):
		estela_fantasma.position = Vector3(0.0, -0.48, 0.16)
		estela_fantasma.scale_amount_min = 0.60
		estela_fantasma.scale_amount_max = 1.15
		estela_fantasma.direction = Vector3(0.0, 0.12, 0.85)

func _al_realizar_salto_derrape() -> void:
	super()
	_iniciar_animacion_salto_fantasma()
	_emitir_rafaga_particulas_impacto_fantasma(true)

func _al_resetear_estados() -> void:
	_tilt_espectral_pitch = 0.0
	_tilt_espectral_roll = 0.0
	_rotacion_y_anterior = rotation.y
	_vel_horizontal_anterior = 0.0
	_pos_anterior_remoto = global_position
	_tiempo_flotacion = 0.0
	_vel_osc_actual = 2.0
	_tiempo_impulso_salto_fantasma = 0.0
	_tiempo_aterrizaje_fantasma = 0.0
	_tiempo_squash_pisada_companero = 0.0
	_en_compresion_pisada = false
	_squash_stretch_fantasma = Vector3.ONE
	_offset_y_squash_fantasma = 0.0
	_pulso_luz_salto = 0.0
	_vel_y_remoto_anterior_fantasma = 0.0
	_vel_y_remoto_actual_fantasma = 0.0
	_tiempo_aura_activar = 0.0
	_tiempo_quieto_continuo = 0.0
	_en_borde_plataforma = false
	_tiempo_borde_fantasma = 0.0
	_estado_sueno_fantasma = ""
	_tiempo_preparar_sueno = 0.0
	_paso_parpadeo_sueno = 0
	_durmiendo_flote = false
	_arbol_reposo_cercano = null
	_modo_arbol_compartido = ""
	_signo_lado_arbol = 0.0
	_oculto_por_escondite = false
	_sin_silueta_por_escondite = false
	_establecer_silueta_sueno(false)
	detener_interaccion_pareja()
	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
		_helper_anim.resetear_parpadeo()
	if is_instance_valid(luz_fantasma):
		luz_fantasma.position.y = _pos_y_inicial_luz_fantasma
		luz_fantasma.position.z = _pos_z_inicial_luz_fantasma
	if is_instance_valid(modelo_fantasma):
		modelo_fantasma.visible = true
		modelo_fantasma.rotation = _rotacion_inicial_modelo_fantasma
		modelo_fantasma.position.x = _pos_x_inicial_fantasma
		modelo_fantasma.position.y = _pos_y_inicial_fantasma
		modelo_fantasma.position.z = _pos_z_inicial_fantasma
		modelo_fantasma.scale = _escala_base_fantasma
		modelo_fantasma.reset_physics_interpolation()
	if is_instance_valid(estela_fantasma):
		estela_fantasma.emitting = false
		estela_fantasma.restart()
	if is_instance_valid(particulas_impacto_fantasma):
		particulas_impacto_fantasma.emitting = false
		particulas_impacto_fantasma.restart()

func esta_durmiendo_en_arbol() -> bool:
	return _estado_sueno_fantasma == "preparar_arbol" or _estado_sueno_fantasma == "dormir_arbol"

func _buscar_arbol_cercano_reposo() -> Node3D:
	if not is_inside_tree():
		return null
	var arboles := get_tree().get_nodes_in_group("arboles_interactivos")
	var mejor: Node3D = null
	var mejor_dist: float = DISTANCIA_ARBOL_DORMIR
	for nodo in arboles:
		if not is_instance_valid(nodo) or not (nodo is Node3D) or not nodo.is_inside_tree():
			continue
		var a := nodo as Node3D
		if absf(a.global_position.y - global_position.y) > 2.2:
			continue
		var d_xz: float = Vector2(a.global_position.x - global_position.x, a.global_position.z - global_position.z).length()
		if d_xz <= mejor_dist:
			mejor_dist = d_xz
			mejor = a
	return mejor

func _resolver_compartir_arbol(arbol: Node3D) -> Dictionary:
	var dir_propia: Vector3 = global_position - arbol.global_position
	dir_propia.y = 0.0
	if dir_propia.length_squared() < 0.001:
		dir_propia = Vector3.BACK
	else:
		dir_propia = dir_propia.normalized()
	var res := {"modo": "", "dir_objetivo": dir_propia, "signo": 0.0, "companero_en_arbol": false}
	var otro: Node3D = _buscar_otro_jugador()
	if not is_instance_valid(otro) or not otro.is_inside_tree():
		return res
	if absf(otro.global_position.y - arbol.global_position.y) > 2.2:
		return res
	var d_otro_xz: float = Vector2(otro.global_position.x - arbol.global_position.x, otro.global_position.z - arbol.global_position.z).length()
	if d_otro_xz > DISTANCIA_ARBOL_DORMIR + 0.4:
		return res
	var otro_en_arbol: bool = otro.has_method("esta_durmiendo_en_arbol") and otro.esta_durmiendo_en_arbol()
	var otro_quieto: bool = otro_en_arbol or (otro.has_method("esta_quieto_para_interaccion") and otro.esta_quieto_para_interaccion())
	if not otro_quieto:
		return res
	res["companero_en_arbol"] = otro_en_arbol
	var dir_otro: Vector3 = otro.global_position - arbol.global_position
	dir_otro.y = 0.0
	if dir_otro.length_squared() < 0.001:
		dir_otro = dir_propia
	else:
		dir_otro = dir_otro.normalized()
	if dir_propia.dot(dir_otro) >= 0.0:
		var dir_media: Vector3 = dir_propia + dir_otro
		dir_media.y = 0.0
		dir_media = dir_media.normalized() if dir_media.length_squared() > 0.001 else dir_propia
		var tangente := Vector3(-dir_media.z, 0.0, dir_media.x)
		var signo: float = 1.0 if dir_propia.dot(tangente) >= dir_otro.dot(tangente) else -1.0
		res["modo"] = "juntos"
		res["signo"] = signo
		res["dir_objetivo"] = dir_media.rotated(Vector3.UP, -signo * 0.42).normalized()
	else:
		res["modo"] = "espaldas"
		res["signo"] = 0.0
		res["dir_objetivo"] = (-dir_otro).normalized()
	return res

func _establecer_silueta_sueno(desactivar: bool) -> void:
	if desactivar and not _silueta_desactivada_por_sueno:
		_silueta_original_sueno = silueta_activa
		_silueta_desactivada_por_sueno = true
		silueta_activa = false
	elif not desactivar and _silueta_desactivada_por_sueno:
		_silueta_desactivada_por_sueno = false
		silueta_activa = _silueta_original_sueno

func _aplicar_material_cuerpo() -> void:
	if not is_instance_valid(modelo_fantasma):
		return
	var mesh_cuerpo: MeshInstance3D = modelo_fantasma.get_node_or_null("Esqueleto_002/Skeleton3D/Cubo_009")
	if not is_instance_valid(mesh_cuerpo):
		mesh_cuerpo = modelo_fantasma.find_child("Cubo*", true, false) as MeshInstance3D
	if is_instance_valid(mesh_cuerpo) and MAT_FANTASMA_CUERPO != null:
		mesh_cuerpo.set_surface_override_material(0, MAT_FANTASMA_CUERPO)
