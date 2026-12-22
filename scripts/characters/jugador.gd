extends CharacterBase
class_name Jugador

const MAT_VIVO_CUERPO = preload("res://assets/materiales/personajes/m_vivo_cuerpo.tres")
const SHADER_PARTICULA_AMBIENTE = preload("res://shaders/entorno/particula_ambiente_magica.gdshader")

# ─────────────────────────────────────────────────────────────────────────────
# JUGADOR VIVO — Habilidad Física: Accionar Mecanismos y Embate Rompedor
# ─────────────────────────────────────────────────────────────────────────────
# 1. Interactuar con mecanismos cercanos (Palancas, Manivelas continuas).
# 2. Si no hay mecanismos al alcance: Embate Físico hacia adelante que rompe
#    muros agrietados y da un impulso ágil de movimiento.

signal embate_realizado
signal choque_dash_realizado(objetivo: Node)
signal estado_interaccion_actualizado(puede_interactuar: bool)

@export_group("Habilidad de Embate")
@export var fuerza_embate: float = 7.5
@export var tiempo_cooldown_embate: float = 0.45

var _mecanismos_cercanos: Array[Node] = []
var _cooldown_embate_actual: float = 0.0
var _esta_haciendo_embate: bool = false
var _tiempo_embate: float = 0.0
var puede_accionar: bool = false

# ─────────────────────────────────────────────────────────────────────────────
# GROUND POUND & DIVE (ACROBACIAS TIPO ODYSSEY)
# ─────────────────────────────────────────────────────────────────────────────
var _en_ground_pound: bool = false
var _tiempo_pausa_ground_pound: float = 0.0
const DURACION_PAUSA_GROUND_POUND: float = 0.12
const VELOCIDAD_CAIDA_GROUND_POUND: float = -22.0
var _tiempo_ventana_salto_ground_pound: float = 0.0
const VENTANA_SALTO_GROUND_POUND: float = 0.35
var _tiempo_squash_ground_pound: float = 0.0
const DURACION_SQUASH_GROUND_POUND: float = 0.36

var _en_dive: bool = false
var _tiempo_dive: float = 0.0
const DURACION_DIVE: float = 0.32
const FUERZA_HORIZONTAL_DIVE: float = 8.5
const IMPULSO_VERTICAL_DIVE: float = 1.8
var _tiempo_recuperacion_dive: float = 0.0
const DURACION_RECUPERACION_DIVE: float = 0.18
var _dive_realizado_en_aire: bool = false
var _fuerza_despegue_especial: float = 0.0

# ─────────────────────────────────────────────────────────────────────────────
# CHOQUE DE DASH / EMBATE (REBOTE, SACUDIDA Y LEVANTARSE)
# ─────────────────────────────────────────────────────────────────────────────
var _en_choque_dash: bool = false
var _fase_choque_dash: int = 0
var _tiempo_choque_dash: float = 0.0
var _dir_avance_dash: Vector3 = Vector3.FORWARD
const DURACION_MAX_REBOTE_CHOQUE: float = 0.42
const DURACION_SACUDIDA_LEVANTARSE: float = 0.58
const FUERZA_REBOTE_HORIZONTAL_CHOQUE: float = 3.6
const FUERZA_REBOTE_VERTICAL_CHOQUE: float = 3.4

# ─────────────────────────────────────────────────────────────────────────────
# EQUILIBRIO EN BORDE Y REPOSO PROLONGADO (SENTARSE / DORMIR / ÁRBOL)
# ─────────────────────────────────────────────────────────────────────────────
var _en_borde_plataforma: bool = false
var _tiempo_quieto_continuo: float = 0.0
var _estado_reposo_largo: String = ""
var _arbol_reposo_cercano: Node3D = null
var _pos_z_inicial_vivo: float = 0.0
var _offset_reposo_vivo: Vector3 = Vector3.ZERO
var _rot_x_reposo_vivo: float = 0.0
var _rot_z_reposo_vivo: float = 0.0
var _tiempo_equilibrio_borde: float = 0.0
var _tiempo_transicion_reposo: float = 0.0
var _paso_parpadeo_sueno: int = 0
var _offset_z_arbol_vivo: float = 0.28
var _pos_y_inicial_luz_vivo: float = 0.45
var _pos_z_inicial_luz_vivo: float = 0.0
var _particula_pareja_curiosa: MeshInstance3D = null
var _mat_particula_pareja: ShaderMaterial = null
var _modo_arbol_compartido: String = ""
var _signo_lado_arbol: float = 0.0
var _silueta_desactivada_por_arbol: bool = false
var _silueta_original_arbol: bool = true
const TIEMPO_PARA_SENTARSE: float = 30.0
const TIEMPO_PARA_DORMIR_SUELO: float = 60.0
const TIEMPO_PARA_DORMIR_ARBOL: float = 30.0
const DISTANCIA_ARBOL_DORMIR: float = 2.4

var _estaba_en_suelo: bool = true
var _inclinacion_actual: float = 0.0
var _anim_actual: String = ""
var _pos_anterior_remoto: Vector3 = Vector3.ZERO
var _pos_y_inicial_vivo: float = 0.129
var _tiempo_paso_vivo: float = 0.0
var _indice_paso_previo: int = -1
var _silenciar_siguiente_sfx_salto: bool = false
var _balanceo_paso_actual: float = 0.0
## Desactivado por ahora: poner en true para reactivar el frontflip del doble salto
const HABILITAR_GIRO_DOBLE_SALTO: bool = false
const DURACION_GIRO_DOBLE_SALTO: float = 0.46
var _tiempo_giro_doble_salto: float = 0.0 # Giro (twirl) exclusivo del doble salto
const DURACION_TWIRL_DOBLE_SALTO: float = 0.42
var _tiempo_twirl_doble_salto: float = 0.0
var _pulso_paso_vivo: float = 0.0 # 0..1: impacto de cada pisada (para squash al caminar)
var _rotacion_inicial_modelo_vivo: Vector3 = Vector3(0.0, PI, 0.0)

# ─────────────────────────────────────────────────────────────────────────────
# SQUASH & STRETCH Y ANTICIPACIÓN (EL VIVO - FÍSICO, ENÉRGICO Y ELÁSTICO)
# ─────────────────────────────────────────────────────────────────────────────
const ALTURA_PIVOTE_A_SUELO_VIVO: float = 0.67
var _escala_base_vivo: Vector3 = Vector3(0.5, 0.5, 0.5)
var _signo_escala_vivo: Vector3 = Vector3(-1.0, 1.0, -1.0)

# ─────────────────────────────────────────────────────────────────────────────
# REBOTE COOPERATIVO SOBRE EL COMPAÑERO FANTASMA
# ─────────────────────────────────────────────────────────────────────────────
var _rebotando_sobre_fantasma: bool = false
var _fantasma_objetivo_rebote: Node3D = null
const ALTURA_PIES_VIVO_LOCAL: float = 0.54

# Estado de cañón espiritual
var en_canon: bool = false
var _factor_escala_canon: float = 1.0
var offset_vertical_canon: float = 0.11
var _offset_vertical_canon: float = 0.11
var _silueta_original_canon: bool = true

var _tiempo_anticipacion_salto_vivo: float = 0.0
var _duracion_anticipacion_vivo: float = 0.04
var _tiempo_despegue_salto_vivo: float = 0.0
var _duracion_despegue_vivo: float = 0.17
var _es_segundo_salto_vivo: bool = false

var _tiempo_aterrizaje_vivo: float = 0.0
var _duracion_aterrizaje_vivo: float = 0.22
var _fuerza_impacto_aterrizaje_vivo: float = 0.0

var _squash_stretch_vivo: Vector3 = Vector3.ONE
var _offset_y_squash_vivo: float = 0.0
var _vel_y_remoto_anterior_vivo: float = 0.0
var _vel_y_remoto_actual_vivo: float = 0.0
var _helper_anim: AnimacionPersonajeHelper = null
var _reproduciendo_aterrizaje: bool = false
var _tiempo_aterrizaje_anim: float = 0.0

var _eval_shape: SphereShape3D = null
var _eval_query: PhysicsShapeQueryParameters3D = null
var _impacto_shape: SphereShape3D = null
var _impacto_query: PhysicsShapeQueryParameters3D = null

@onready var modelo_vivo: Node3D = get_node_or_null("vivo")
@onready var anim_player: AnimationPlayer = get_node_or_null("vivo/AnimationPlayer")
@onready var particulas_polvo: CPUParticles3D = get_node_or_null("ParticulasPolvoCaminar")
@onready var particulas_aterrizaje: CPUParticles3D = get_node_or_null("ParticulasPolvoAterrizaje")
@onready var luz_vivo: OmniLight3D = get_node_or_null("OmniLight3D")
var _luz_energia_base: float = 0.3
var _luz_rango_base: float = 4.0

func _ready():
	# Configurar parámetros de movimiento ágil, reactivo y terrenal
	VELOCIDAD = 5.2
	ACELERACION_SUELO = 32.0
	DESACELERACION_SUELO = 36.0
	ACELERACION_AIRE = 17.0
	DESACELERACION_AIRE = 12.0
	VELOCIDAD_ROTACION_PERSONAJE = 15.5

	# Salto enérgico, doble salto y caída rápida con peso (altura fija y física ágil sin efecto lunar)
	FUERZA_SALTO = 9.8
	MULTIPLICADOR_SEGUNDO_SALTO = 0.95
	MULTIPLICADOR_GRAVEDAD_SUBIDA = 2.4
	MULTIPLICADOR_CAIDA = 3.4
	MULTIPLICADOR_CORTE_SALTO = 1.0 # Salto de altura fija: siempre salta lo mismo sin depender de mantener presionado el botón
	MULTIPLICADOR_GRAVEDAD_APICE = 1.0
	UMBRAL_VELOCIDAD_APICE = 1.6
	VELOCIDAD_MAX_CAIDA = 28.0
	TIEMPO_COYOTE = 0.12
	TIEMPO_BUFFER_SALTO = 0.12
	MAX_SALTOS = 2
	PUEDE_PLANEAR = false

	# Cachear formas y parámetros de consulta física para evitar GC stutter
	_eval_shape = SphereShape3D.new()
	_eval_shape.radius = 0.85
	_eval_query = PhysicsShapeQueryParameters3D.new()
	_eval_query.shape = _eval_shape
	_eval_query.collision_mask = 1 | 2
	_eval_query.exclude = [get_rid()]

	_impacto_shape = SphereShape3D.new()
	_impacto_shape.radius = 0.7
	_impacto_query = PhysicsShapeQueryParameters3D.new()
	_impacto_query.shape = _impacto_shape
	_impacto_query.collision_mask = 1 | 2
	_impacto_query.exclude = [get_rid()]

	if is_instance_valid(luz_vivo):
		_luz_energia_base = luz_vivo.light_energy
		_luz_rango_base = luz_vivo.omni_range
		_pos_y_inicial_luz_vivo = luz_vivo.position.y
		_pos_z_inicial_luz_vivo = luz_vivo.position.z

	# Silueta cálida ámbar/naranja para el personaje terrenal (Vivo)
	color_silueta = Color(1.0, 0.55, 0.12, 0.85)

	super()
	add_to_group("vivos")
	add_to_group("jugadores")

	# Jugador pertenece a Capa 2 (Plano Físico)
	collision_layer = 1 << 1
	# Máscara: Capa 1 (Entorno), Capa 2 (Plataformas físicas), Capa 4 (Monedas/Objetivos)
	collision_mask = (1 << 0) | (1 << 1) | (1 << 3)

	var red_mgr = _get_red_manager()
	if is_instance_valid(red_mgr):
		red_mgr.registrar_jugador(self)

	if es_activo() and controles_tactiles:
		if controles_tactiles.has_method("configurar_personaje_local"):
			controles_tactiles.configurar_personaje_local(self)
		elif controles_tactiles.has_method("configurar_estilo_personaje"):
			controles_tactiles.configurar_estilo_personaje(false)

	if is_instance_valid(modelo_vivo):
		_pos_y_inicial_vivo = modelo_vivo.position.y
		_pos_z_inicial_vivo = modelo_vivo.position.z
		_rotacion_inicial_modelo_vivo = modelo_vivo.rotation
		_escala_base_vivo = modelo_vivo.scale.abs()
		_signo_escala_vivo = Vector3(
			signf(modelo_vivo.scale.x) if modelo_vivo.scale.x != 0.0 else -1.0,
			signf(modelo_vivo.scale.y) if modelo_vivo.scale.y != 0.0 else 1.0,
			signf(modelo_vivo.scale.z) if modelo_vivo.scale.z != 0.0 else -1.0
		)
		_aplicar_material_cuerpo()
		_helper_anim = AnimacionPersonajeHelper.new()
		_helper_anim.configurar_parpadeo(modelo_vivo, 0, Vector3(0.0, -0.075, 0.855), 0.307, 0.50, 0.50)
		actualizar_silueta_oclusion()
	_pos_anterior_remoto = global_position

	_configurar_animaciones()
	_configurar_particulas_lowpoly()
	
	aplicar_vista_camara_activa()

	var arm = obtener_spring_arm()
	if arm:
		arm.collision_mask = (1 << 0) | (1 << 1)

# ─────────────────────────────────────────────────────────────────────────────
# GESTIÓN DE MECANISMOS CERCANOS
# ─────────────────────────────────────────────────────────────────────────────

func registrar_mecanismo_cercano(mecanismo: Node) -> void:
	if not mecanismo in _mecanismos_cercanos:
		_mecanismos_cercanos.append(mecanismo)

func desregistrar_mecanismo_cercano(mecanismo: Node) -> void:
	_mecanismos_cercanos.erase(mecanismo)

func _obtener_mecanismo_prioritario() -> Node:
	# Limpiar instancias destruidas
	_mecanismos_cercanos = _mecanismos_cercanos.filter(func(m): return is_instance_valid(m))
	if _mecanismos_cercanos.is_empty():
		return null
		
	var mejor_mecanismo: Node = null
	var menor_dist: float = 99999.0
	for m in _mecanismos_cercanos:
		var dist = global_position.distance_squared_to(m.global_position)
		if dist < menor_dist:
			menor_dist = dist
			mejor_mecanismo = m
	return mejor_mecanismo

# ─────────────────────────────────────────────────────────────────────────────
# CICLO DE FÍSICA Y HABILIDADES
# ─────────────────────────────────────────────────────────────────────────────

func puede_interactuar() -> bool:
	return puede_accionar or not is_on_floor()

func _actualizar_disponibilidad_interaccion() -> void:
	if not es_activo():
		return
	var previo = puede_accionar
	# El dash (embate en suelo / dive en aire) está siempre disponible, no solo al saltar
	puede_accionar = true
	if puede_accionar != previo:
		estado_interaccion_actualizado.emit(puede_accionar)
		if is_instance_valid(controles_tactiles) and controles_tactiles.has_method("actualizar_boton_vivo"):
			controles_tactiles.actualizar_boton_vivo(puede_accionar)

func _evaluar_objetos_interactuables_en_frente() -> bool:
	# 1. ¿Hay un mecanismo físico en el área de interacción? (Palanca, Manivela)
	var mecanismo = _obtener_mecanismo_prioritario()
	if is_instance_valid(mecanismo):
		return true

	# 2. ¿Hay un muro agrietado, caja empujable o mecanismo en frente?
	var espacio_fisica = get_world_3d().direct_space_state
	if not espacio_fisica:
		return false

	var dir_frente = -global_transform.basis.z
	dir_frente.y = 0.0
	if dir_frente.is_zero_approx():
		dir_frente = Vector3.FORWARD
	else:
		dir_frente = dir_frente.normalized()

	# Si el jugador está moviéndose con el stick, revisar hacia donde apunta el stick
	var dir_input = obtener_direccion_movimiento()
	if dir_input != Vector3.ZERO:
		dir_frente = dir_input.normalized()

	if _eval_query:
		_eval_query.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.6 + (dir_frente * 1.35))
		var resultados = espacio_fisica.intersect_shape(_eval_query, 6)
		for res in resultados:
			var col = res.get("collider")
			if is_instance_valid(col):
				if col.has_method("recibir_impacto") or col.is_in_group("muros_agrietados"):
					return true
				elif col is RigidBody3D or col.is_in_group("cajas_empujables"):
					return true
				elif col.is_in_group("mecanismos_interactivos"):
					return true

	return false

func _physics_process(delta: float):
	var vel_y_previa = velocity.y

	if _cooldown_embate_actual > 0.0:
		_cooldown_embate_actual = maxf(_cooldown_embate_actual - delta, 0.0)

	if _esta_haciendo_embate:
		_tiempo_embate -= delta
		if _tiempo_embate <= 0.0:
			_esta_haciendo_embate = false

	if _tiempo_recuperacion_dive > 0.0:
		_tiempo_recuperacion_dive = maxf(_tiempo_recuperacion_dive - delta, 0.0)

	# Resetear dive al tocar suelo
	if is_on_floor():
		_dive_realizado_en_aire = false

	# Ventana de rebote / salto acrobático potenciado tras Ground Pound
	if _tiempo_ventana_salto_ground_pound > 0.0:
		_tiempo_ventana_salto_ground_pound = maxf(_tiempo_ventana_salto_ground_pound - delta, 0.0)
		# Indicador visual dinámico: pulso de luz dorada enérgica que indica oportunidad de súper rebote
		if is_instance_valid(luz_vivo):
			var factor_pulso = sin(_tiempo_ventana_salto_ground_pound * 26.0) * 0.5 + 0.5
			luz_vivo.light_energy = lerpf(1.2, 2.8, factor_pulso)
			luz_vivo.omni_range = lerpf(4.5, 6.0, factor_pulso)

		if es_activo() and not entrada_bloqueada() and not esta_en_camara_libre() and (Input.is_action_just_pressed("saltar") or Input.is_action_just_pressed("ui_accept")):
			velocity.y = FUERZA_SALTO * 1.35 # Súper rebote acrobático potenciado
			saltos_realizados = 1
			tiempo_desde_salto = TIEMPO_BUFFER_SALTO + 0.1
			_tiempo_ventana_salto_ground_pound = 0.0
			_tiempo_squash_ground_pound = 0.0
			_silenciar_siguiente_sfx_salto = true
			_al_realizar_salto(1)
			_tiempo_despegue_salto_vivo = 0.22 # Despegue elástico estirado
			_fuerza_despegue_especial = 1.38 # Estiramiento vertical de gelatina suprema
			if is_instance_valid(luz_vivo):
				luz_vivo.light_energy = 3.6
			if is_instance_valid(particulas_aterrizaje):
				particulas_aterrizaje.restart()
				particulas_aterrizaje.emitting = true
			var vib_mgr = _get_vibration_manager()
			if es_activo() and is_instance_valid(vib_mgr):
				vib_mgr.vibrar_impacto_fuerte()
			var am_sup = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
			if is_instance_valid(am_sup):
				am_sup.reproducir_3d("vivo_super_salto", global_position, -1.0, 1.0, 0.03)
	else:
		if is_instance_valid(luz_vivo) and (not is_equal_approx(luz_vivo.light_energy, _luz_energia_base) or not is_equal_approx(luz_vivo.omni_range, _luz_rango_base)):
			var factor_suave: float = minf(8.0 * delta, 1.0)
			luz_vivo.light_energy = lerpf(luz_vivo.light_energy, _luz_energia_base, factor_suave)
			luz_vivo.omni_range = lerpf(luz_vivo.omni_range, _luz_rango_base, factor_suave)
			if absf(luz_vivo.light_energy - _luz_energia_base) < 0.01:
				luz_vivo.light_energy = _luz_energia_base
			if absf(luz_vivo.omni_range - _luz_rango_base) < 0.01:
				luz_vivo.omni_range = _luz_rango_base

	if en_canon:
		velocity = Vector3.ZERO
		_actualizar_squash_stretch_vivo(delta)
		_procesar_inclinacion_visual(delta)
		return

	# Estado de Rebote y sincronización de compresión sobre el Fantasma compañero o Enemigo
	if _rebotando_sobre_fantasma:
		if is_instance_valid(_fantasma_objetivo_rebote) and _fantasma_objetivo_rebote.has_method("esta_en_fase_compresion_pisada") and _fantasma_objetivo_rebote.esta_en_fase_compresion_pisada():
			var alt_cabeza = _fantasma_objetivo_rebote.obtener_altura_cabeza_global()
			# Atracción suave y ágil hacia el centro del enemigo
			var k_xz: float = 1.0 - exp(-22.0 * delta)
			var k_y: float = 1.0 - exp(-32.0 * delta)
			var objetivo_c: Vector3 = _fantasma_objetivo_rebote.global_position
			global_position.y = lerpf(global_position.y, alt_cabeza + ALTURA_PIES_VIVO_LOCAL, k_y)
			global_position.x = lerpf(global_position.x, objetivo_c.x, k_xz)
			global_position.z = lerpf(global_position.z, objetivo_c.z, k_xz)
			velocity = Vector3.ZERO
			_actualizar_disponibilidad_interaccion()
			_actualizar_squash_stretch_vivo(delta)
			_procesar_inclinacion_visual(delta)
			_actualizar_animaciones(delta)
			procesar_camara_base(delta)
			return
		else:
			# Fin de la fase de compresión -> rebote normal lanzado (fuerza de salto normal, sin salirse de cámara)
			_rebotando_sobre_fantasma = false
			var objetivo_previo = _fantasma_objetivo_rebote
			_fantasma_objetivo_rebote = null
			velocity.y = FUERZA_SALTO
			saltos_realizados = 1
			_silenciar_siguiente_sfx_salto = not (objetivo_previo != null and objetivo_previo.is_in_group("enemigos_espectrales"))
			_al_realizar_salto(1)
			_tiempo_despegue_salto_vivo = 0.17
			_fuerza_despegue_especial = 1.05
			# Si el objetivo es un enemigo espectral, no duplicamos el anillo de partículas en los pies de Vivo
			if not (objetivo_previo != null and objetivo_previo.is_in_group("enemigos_espectrales")):
				_emitir_rafaga_particulas_impacto(true)
				var am_reb = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
				if is_instance_valid(am_reb):
					am_reb.reproducir_3d("vivo_rebote_fantasma", global_position, -1.5, 1.0, 0.04)
			var vib_mgr = _get_vibration_manager()
			if es_activo() and is_instance_valid(vib_mgr):
				vib_mgr.vibrar_salto(1)

	if not es_activo():
		var red_mgr = _get_red_manager()
		var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
		if es_offline_o_solo:
			procesar_salto_base(delta)
			aplicar_friccion_y_movimiento(Vector3.ZERO, delta)
			_actualizar_particulas_polvo(vel_y_previa)
			_actualizar_squash_stretch_vivo(delta)
			_procesar_inclinacion_visual(delta)
			_actualizar_animaciones(delta)
		return

	if entrada_bloqueada():
		procesar_salto_base(delta)
		aplicar_friccion_y_movimiento(Vector3.ZERO, delta)
		_actualizar_particulas_polvo(vel_y_previa)
		_actualizar_squash_stretch_vivo(delta)
		_procesar_inclinacion_visual(delta)
		_actualizar_animaciones(delta)
		return

	# Estado de Choque tras Dash/Embate: rebote hacia atrás, caída, sacudida y levantarse
	if _en_choque_dash:
		_tiempo_choque_dash += delta
		var grav_choque: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * (MULTIPLICADOR_CAIDA if velocity.y < 0.0 else 1.3)
		velocity.y = maxf(velocity.y - grav_choque * delta, -VELOCIDAD_MAX_CAIDA)
		if _fase_choque_dash == 0:
			velocity.x = move_toward(velocity.x, 0.0, 4.5 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 4.5 * delta)
			move_and_slide()
			if (is_on_floor() and _tiempo_choque_dash >= 0.08) or _tiempo_choque_dash >= DURACION_MAX_REBOTE_CHOQUE:
				_fase_choque_dash = 1
				_tiempo_choque_dash = 0.0
				_emitir_rafaga_particulas_impacto(false)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 24.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 24.0 * delta)
			move_and_slide()
			if _tiempo_choque_dash >= DURACION_SACUDIDA_LEVANTARSE:
				_en_choque_dash = false
				_fase_choque_dash = 0
				_tiempo_choque_dash = 0.0
		_actualizar_disponibilidad_interaccion()
		_actualizar_squash_stretch_vivo(delta)
		_procesar_inclinacion_visual(delta)
		_actualizar_animaciones(delta)
		return

	# Estado de Ground Pound (Pisotón descendente bólido)
	if _en_ground_pound:
		if is_on_floor():
			_al_aterrizar_ground_pound(vel_y_previa)
		else:
			# Cancelación a Dive tipo Odyssey: si durante la pausa o caída el jugador acciona con dirección
			if not entrada_bloqueada() and not esta_en_camara_libre() and (Input.is_action_just_pressed("interactuar") or (InputMap.has_action("habilidad_especial") and Input.is_action_just_pressed("habilidad_especial"))):
				var dir_input = obtener_direccion_movimiento()
				if dir_input != Vector3.ZERO and not _dive_realizado_en_aire:
					_en_ground_pound = false
					_tiempo_pausa_ground_pound = 0.0
					ejecutar_dive(dir_input.normalized())
					_actualizar_squash_stretch_vivo(delta)
					_procesar_inclinacion_visual(delta)
					_actualizar_animaciones(delta)
					return

			if _tiempo_pausa_ground_pound > 0.0:
				_tiempo_pausa_ground_pound -= delta
				velocity = Vector3.ZERO
			else:
				velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
				velocity.y = VELOCIDAD_CAIDA_GROUND_POUND
			move_and_slide()
			_actualizar_disponibilidad_interaccion()
			_actualizar_squash_stretch_vivo(delta)
			_procesar_inclinacion_visual(delta)
			_actualizar_animaciones(delta)
			return

	# Estado de Dive aéreo (Lanzamiento horizontal tipo Odyssey)
	if _en_dive:
		if is_on_floor():
			_en_dive = false
			_dive_realizado_en_aire = false
			_tiempo_dive = 0.0
			_tiempo_recuperacion_dive = DURACION_RECUPERACION_DIVE
			_al_aterrizar(vel_y_previa)
		else:
			_tiempo_dive -= delta
			if _tiempo_dive <= 0.0:
				_en_dive = false

	procesar_salto_base(delta)
	_comprobar_contacto_companero_fantasma()
	_comprobar_pisoton_enemigos()
	procesar_movimiento_base(delta)
	_comprobar_choque_dash()
	_comprobar_colision_pisoton_enemigos()
	_actualizar_disponibilidad_interaccion()
	_procesar_input_habilidad()
	_actualizar_particulas_polvo(vel_y_previa)
	_actualizar_squash_stretch_vivo(delta)
	_procesar_inclinacion_visual(delta)
	_actualizar_animaciones(delta)

## ─────────────────────────────────────────────────────────────────────────────
## DETECCIÓN Y REBOTE COOPERATIVO SOBRE EL COMPAÑERO FANTASMA O ENEMIGOS
## ─────────────────────────────────────────────────────────────────────────────

func _comprobar_contacto_companero_fantasma() -> void:
	if _rebotando_sobre_fantasma or is_on_floor() or velocity.y > 0.5:
		return
	var fantasmas = get_tree().get_nodes_in_group("fantasmas")
	for f in fantasmas:
		if not is_instance_valid(f) or not f.is_inside_tree() or f == self:
			continue
		var dist_xz = Vector2(global_position.x - f.global_position.x, global_position.z - f.global_position.z).length()
		if dist_xz <= 0.85:
			var altura_cabeza = f.obtener_altura_cabeza_global() if f.has_method("obtener_altura_cabeza_global") else (f.global_position.y + 0.90)
			var mis_pies = global_position.y - ALTURA_PIES_VIVO_LOCAL
			if mis_pies <= (altura_cabeza + 0.32) and mis_pies >= (altura_cabeza - 0.50):
				_iniciar_rebote_sobre_fantasma(f)
				break

func _comprobar_pisoton_enemigos() -> void:
	if _rebotando_sobre_fantasma or velocity.y > 0.8:
		return
	var enemigos = get_tree().get_nodes_in_group("enemigos_espectrales")
	for e in enemigos:
		if not is_instance_valid(e) or not e.is_inside_tree():
			continue
		var est = e.get("estado_actual")
		if est != null and int(est) != 3 and int(est) != 4: # Solo ANTICIPANDO_ATAQUE o TANGIBLE_VULNERABLE (visibles)
			continue
		var dist_xz = Vector2(global_position.x - e.global_position.x, global_position.z - e.global_position.z).length()
		if dist_xz <= 0.85:
			var alt_cabeza = e.obtener_altura_cabeza_global() if e.has_method("obtener_altura_cabeza_global") else (e.global_position.y + 0.46)
			var mis_pies = global_position.y - ALTURA_PIES_VIVO_LOCAL
			var diff_c = mis_pies - alt_cabeza
			# Tolerancia amplia: contacto de pies con coronilla o cuerpo superior
			if diff_c <= 0.45 and diff_c >= -0.55:
				if e.has_method("recibir_impacto_pisoton"):
					e.recibir_impacto_pisoton(self)
					break

func _comprobar_colision_pisoton_enemigos() -> void:
	if _rebotando_sobre_fantasma:
		return
	for i in get_slide_collision_count():
		var col = get_slide_collision(i)
		var collider = col.get_collider()
		if collider != null and collider.is_in_group("enemigos_espectrales"):
			var est_c = collider.get("estado_actual")
			if est_c != null and int(est_c) != 3 and int(est_c) != 4:
				continue
			var mis_pies = global_position.y - ALTURA_PIES_VIVO_LOCAL
			# Si Vivo contacta al enemigo desde arriba (normal hacia arriba o pies en mitad superior del enemigo)
			if col.get_normal().y > 0.15 or mis_pies >= (collider.global_position.y - 0.25):
				if collider.has_method("recibir_impacto_pisoton"):
					collider.recibir_impacto_pisoton(self)
					break

func iniciar_rebote_sobre_entidad(entidad: Node3D) -> void:
	_iniciar_rebote_sobre_fantasma(entidad)

func _iniciar_rebote_sobre_fantasma(fantasma: Node3D) -> void:
	_rebotando_sobre_fantasma = true
	_fantasma_objetivo_rebote = fantasma
	if multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and fantasma.has_method("rpc_recibir_pisada_de_companero"):
		fantasma.rpc("rpc_recibir_pisada_de_companero")
	elif fantasma.has_method("recibir_pisada_de_companero"):
		fantasma.recibir_pisada_de_companero()
	velocity = Vector3.ZERO

func _procesar_input_habilidad() -> void:
	if movimiento_bloqueado or esta_en_camara_libre():
		return

	if Input.is_action_just_pressed("interactuar") or (InputMap.has_action("habilidad_especial") and Input.is_action_just_pressed("habilidad_especial")):
		# Aéreo: Si está en el aire, ejecuta Dive o Ground Pound según el stick
		if not is_on_floor():
			var dir_input = obtener_direccion_movimiento()
			if dir_input != Vector3.ZERO:
				if not _dive_realizado_en_aire:
					ejecutar_dive(dir_input.normalized())
			elif not _en_ground_pound:
				ejecutar_ground_pound()
			return

		# Terrestre: Si hay un mecanismo físico cercano (Palanca, Manivela), operarlo
		var mecanismo = _obtener_mecanismo_prioritario()
		if is_instance_valid(mecanismo):
			if mecanismo.has_method("intentar_interactuar"):
				if mecanismo.intentar_interactuar(self):
					var vib_mgr = _get_vibration_manager()
					if es_activo() and is_instance_valid(vib_mgr):
						vib_mgr.vibrar_mecanismo()
			return

		# Terrestre: Si no hay mecanismo pero hay un muro rompible o caja enfrente: Realizar Embate Rompedor
		if _cooldown_embate_actual <= 0.0 and puede_accionar:
			ejecutar_embate()

# ─────────────────────────────────────────────────────────────────────────────
# EMBATE FÍSICO (GOLPE / TACKLE / ROMPER MUROS)
# ─────────────────────────────────────────────────────────────────────────────

func ejecutar_embate() -> void:
	_cooldown_embate_actual = tiempo_cooldown_embate
	_esta_haciendo_embate = true
	_tiempo_embate = 0.22
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_embate()
	var am_emb = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_emb):
		am_emb.reproducir_3d("vivo_embate" if is_on_floor() else "vivo_dive", global_position, -4.0, 1.0, 0.05)

	# 1. Obtener la dirección deseada (Input del joystick/teclado relativo a la cámara)
	var dir_input = obtener_direccion_movimiento()
	var dir_impulso = Vector3.ZERO

	if dir_input != Vector3.ZERO:
		# Se impulsa hacia donde apunta el joystick en 360 grados
		dir_impulso = dir_input.normalized()
		# Orientar inmediatamente al personaje hacia la dirección del embate
		var target_angle = atan2(-dir_impulso.x, -dir_impulso.z)
		rotation.y = target_angle
	else:
		# Si está quieto (sin input), impulsarse exactamente hacia donde está mirando el modelo del personaje
		dir_impulso = -global_transform.basis.z
		dir_impulso.y = 0.0
		if dir_impulso.is_zero_approx():
			dir_impulso = Vector3.FORWARD
		else:
			dir_impulso = dir_impulso.normalized()

	# 2. Impulso físico en los ejes X y Z según la orientación real 360°
	_dir_avance_dash = dir_impulso
	velocity.x = dir_impulso.x * fuerza_embate
	velocity.z = dir_impulso.z * fuerza_embate
	if is_on_floor():
		velocity.y = 1.8 # Pequeño saltito de impulso atlético

	_comprobar_impacto_frontal(dir_impulso)
	_emitir_efectos_embate()
	
	if multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		rpc("rpc_reproducir_embate")

	embate_realizado.emit()
	print("[Jugador] ¡Embate físico en 360° ejecutado!")

func _aplicar_impulso_rigidbody(cuerpo: RigidBody3D, impulso: Vector3) -> void:
	if not is_instance_valid(cuerpo):
		return
	if multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and cuerpo.has_method("rpc_aplicar_impulso"):
		cuerpo.rpc("rpc_aplicar_impulso", impulso)
	else:
		cuerpo.apply_central_impulse(impulso)

func _comprobar_impacto_frontal(direccion: Vector3) -> void:
	var espacio_fisica = get_world_3d().direct_space_state
	if not espacio_fisica:
		return

	if _impacto_query:
		_impacto_query.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.6 + (direccion * 1.3))
		var resultados = espacio_fisica.intersect_shape(_impacto_query, 8)
		for res in resultados:
			var colisionador = res.get("collider")
			if is_instance_valid(colisionador):
				if colisionador.has_method("recibir_impacto"):
					colisionador.recibir_impacto(self)
					var vib_mgr = _get_vibration_manager()
					if es_activo() and is_instance_valid(vib_mgr):
						vib_mgr.vibrar_impacto_fuerte()
				elif colisionador is RigidBody3D:
					_aplicar_impulso_rigidbody(colisionador, direccion * 7.0)
					var vib_mgr = _get_vibration_manager()
					if es_activo() and is_instance_valid(vib_mgr):
						vib_mgr.vibrar_embate()

func ejecutar_ground_pound() -> void:
	if _en_ground_pound or is_on_floor():
		return
	_en_ground_pound = true
	_tiempo_pausa_ground_pound = DURACION_PAUSA_GROUND_POUND
	_en_dive = false
	_tiempo_dive = 0.0
	velocity = Vector3.ZERO
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_salto(1)
	var am_gp = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_gp):
		am_gp.reproducir_3d("vivo_ground_pound_inicio", global_position, -4.5, 1.0, 0.04, 34.0)

func ejecutar_dive(dir_impulso: Vector3) -> void:
	if is_on_floor() or _dive_realizado_en_aire:
		return
	_dive_realizado_en_aire = true
	_en_dive = true
	_tiempo_dive = DURACION_DIVE
	_en_ground_pound = false
	_tiempo_pausa_ground_pound = 0.0

	var target_angle = atan2(-dir_impulso.x, -dir_impulso.z)
	rotation.y = target_angle
	_dir_avance_dash = dir_impulso

	velocity.x = dir_impulso.x * FUERZA_HORIZONTAL_DIVE
	velocity.z = dir_impulso.z * FUERZA_HORIZONTAL_DIVE
	velocity.y = IMPULSO_VERTICAL_DIVE

	_comprobar_impacto_frontal(dir_impulso)
	_emitir_efectos_embate()
	var am_dive = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_dive):
		am_dive.reproducir_3d("vivo_dive", global_position, -4.5, 1.0, 0.05)
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_embate()

func _al_aterrizar_ground_pound(_vel_y: float) -> void:
	_en_ground_pound = false
	_tiempo_pausa_ground_pound = 0.0
	_tiempo_ventana_salto_ground_pound = VENTANA_SALTO_GROUND_POUND
	_tiempo_squash_ground_pound = DURACION_SQUASH_GROUND_POUND
	_tiempo_aterrizaje_vivo = 0.0 # Se prioriza el rebote rápido de gelatina del ground pound
	_estaba_en_suelo = true # Evitar que _actualizar_particulas_polvo dispare un segundo aterrizaje encima
	_comprobar_impacto_ground_pound()
	_emitir_rafaga_particulas_impacto(true)
	var am_gpi = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_gpi):
		am_gpi.reproducir_3d("vivo_ground_pound_impacto", global_position, -3.5, 1.0, 0.04, 38.0)
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_impacto_fuerte()

func _comprobar_impacto_ground_pound() -> void:
	var espacio_fisica = get_world_3d().direct_space_state
	if not espacio_fisica or not _impacto_query:
		return

	_impacto_query.transform = Transform3D(Basis(), global_position + Vector3.DOWN * 0.2)
	var resultados = espacio_fisica.intersect_shape(_impacto_query, 8)
	for res in resultados:
		var colisionador = res.get("collider")
		if is_instance_valid(colisionador):
			if colisionador.has_method("recibir_impacto"):
				colisionador.recibir_impacto(self)
			elif colisionador.has_method("activar"):
				colisionador.activar(self)
			elif colisionador is RigidBody3D:
				_aplicar_impulso_rigidbody(colisionador, Vector3.DOWN * 6.0)

@rpc("any_peer", "call_remote", "unreliable")
func rpc_reproducir_embate() -> void:
	_emitir_efectos_embate()

func _resolver_objetivo_choque(colisionador: Object) -> Node:
	var actual: Node = colisionador as Node
	for _i in range(3):
		if not is_instance_valid(actual):
			break
		if actual.has_method("recibir_choque_dash") or actual.has_method("recibir_impacto"):
			return actual
		actual = actual.get_parent()
	return null

func _comprobar_choque_dash() -> bool:
	if _en_choque_dash or (not _en_dive and not _esta_haciendo_embate):
		return false
	var count: int = get_slide_collision_count()
	for i in range(count):
		var col: KinematicCollision3D = get_slide_collision(i)
		if col == null:
			continue
		var n: Vector3 = col.get_normal()
		if absf(n.y) >= 0.45:
			continue
		var n_h: Vector3 = Vector3(n.x, 0.0, n.z)
		if n_h.length_squared() < 0.001:
			continue
		n_h = n_h.normalized()
		if _dir_avance_dash.dot(n_h) > -0.35:
			continue
		var colisionador: Object = col.get_collider()
		var objetivo: Node = _resolver_objetivo_choque(colisionador)
		if is_instance_valid(objetivo):
			if objetivo.has_method("recibir_choque_dash"):
				objetivo.recibir_choque_dash(self, col.get_position(), n)
			elif objetivo.has_method("recibir_impacto"):
				objetivo.recibir_impacto(self)
		elif colisionador is RigidBody3D:
			_aplicar_impulso_rigidbody(colisionador as RigidBody3D, _dir_avance_dash * 7.0)
		_iniciar_choque_dash(n_h, objetivo if is_instance_valid(objetivo) else (colisionador as Node))
		return true
	return false

func _iniciar_choque_dash(normal_choque: Vector3, objetivo: Node) -> void:
	_en_dive = false
	_tiempo_dive = 0.0
	_esta_haciendo_embate = false
	_tiempo_embate = 0.0
	_en_choque_dash = true
	_fase_choque_dash = 0
	_tiempo_choque_dash = 0.0

	var dir_rebote := Vector3(normal_choque.x, 0.0, normal_choque.z)
	if dir_rebote.length_squared() < 0.001:
		dir_rebote = -_dir_avance_dash
	dir_rebote = dir_rebote.normalized()
	velocity = Vector3(
		dir_rebote.x * FUERZA_REBOTE_HORIZONTAL_CHOQUE,
		FUERZA_REBOTE_VERTICAL_CHOQUE,
		dir_rebote.z * FUERZA_REBOTE_HORIZONTAL_CHOQUE
	)

	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
		_helper_anim.forzar_parpadeo(true)
	_emitir_rafaga_particulas_impacto(true)
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_impacto_fuerte()
	var am_ch = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_ch):
		am_ch.reproducir_3d("vivo_choque_dash", global_position, -1.0, 1.0, 0.05)
	choque_dash_realizado.emit(objetivo)

func _emitir_efectos_embate() -> void:
	if is_instance_valid(particulas_aterrizaje):
		particulas_aterrizaje.restart()
		particulas_aterrizaje.emitting = true

# ─────────────────────────────────────────────────────────────────────────────
# ENTORNO VISUAL Y CULL MASK
# ─────────────────────────────────────────────────────────────────────────────

func obtener_entorno_personaje() -> Environment:
	# Vivo hereda el WorldEnvironment de la escena actual
	return null

func obtener_cull_mask_personaje() -> int:
	return 1048575 & ~(1 << 2)

func actualizar_visibilidad_local(preservar_rotacion_camara: bool = false):
	super(preservar_rotacion_camara)
	var arm = obtener_spring_arm()
	if arm:
		arm.collision_mask = (1 << 0) | (1 << 1)

# ─────────────────────────────────────────────────────────────────────────────
# ANIMACIONES E INCLINACIÓN
# ─────────────────────────────────────────────────────────────────────────────

func _configurar_animaciones():
	if not anim_player:
		anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not anim_player:
		return
	
	var duracion_ciclo = 38.0 / 30.0
	for nombre_anim in ["Idle", "Idle_002"]:
		if anim_player.has_animation(nombre_anim):
			var anim = anim_player.get_animation(nombre_anim)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
				anim.length = duracion_ciclo
				
	if anim_player.has_animation("caminar"):
		var anim_walk = anim_player.get_animation("caminar")
		if anim_walk:
			anim_walk.loop_mode = Animation.LOOP_LINEAR
			anim_walk.length = duracion_ciclo

	if is_instance_valid(modelo_vivo):
		var skel := modelo_vivo.find_child("Skeleton3D", true, false) as Skeleton3D
		if is_instance_valid(skel):
			if _helper_anim == null:
				_helper_anim = AnimacionPersonajeHelper.new()
			_helper_anim.registrar_animaciones_vivo(anim_player, skel)
			_helper_anim.configurar_fidgets(["idle_mirar", "idle_pie", "idle_estirar", "idle_mirar_particulas"])
	
	if anim_player.has_animation("Idle"):
		anim_player.play("Idle")
		_anim_actual = "Idle"

func debe_mostrar_sombra_aterrizaje() -> bool:
	return super() and not en_canon

func _process(delta: float):
	super(delta)
	if _helper_anim != null:
		_helper_anim.actualizar_parpadeo(delta)
	if en_canon:
		return
	if not es_activo():
		var red_mgr = _get_red_manager()
		var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
		if not es_offline_o_solo:
			# Detección remota de salto y aterrizaje en multijugador para peers sincronizados
			var desp_y = global_position.y - _pos_anterior_remoto.y
			var vel_y_remoto = desp_y / maxf(delta, 0.001)
			_vel_y_remoto_actual_vivo = vel_y_remoto
			if vel_y_remoto > 3.6 and _tiempo_anticipacion_salto_vivo <= 0.0 and _tiempo_despegue_salto_vivo <= 0.0:
				_iniciar_animacion_salto_vivo(1)
			elif vel_y_remoto < -1.8:
				_vel_y_remoto_anterior_vivo = vel_y_remoto
			elif absf(vel_y_remoto) < 0.6 and _vel_y_remoto_anterior_vivo < -1.8:
				_iniciar_animacion_aterrizaje_vivo(_vel_y_remoto_anterior_vivo)
				_vel_y_remoto_anterior_vivo = 0.0

			_actualizar_squash_stretch_vivo(delta)
			_actualizar_animaciones(delta)
			_procesar_inclinacion_visual(delta)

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
		if absf(a.global_position.y - global_position.y) > 1.8:
			continue
		var d_xz: float = Vector2(a.global_position.x - global_position.x, a.global_position.z - global_position.z).length()
		if d_xz <= mejor_dist:
			mejor_dist = d_xz
			mejor = a
	return mejor

func esta_durmiendo_en_arbol() -> bool:
	return _estado_reposo_largo == "preparar_dormir_arbol" or _estado_reposo_largo == "dormir_arbol"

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
		var signo: float = 1.0 if dir_propia.dot(tangente) > dir_otro.dot(tangente) else -1.0
		res["modo"] = "juntos"
		res["signo"] = signo
		res["dir_objetivo"] = dir_media.rotated(Vector3.UP, -signo * 0.42).normalized()
	else:
		res["modo"] = "espaldas"
		res["signo"] = 0.0
		res["dir_objetivo"] = dir_propia
	return res

func _establecer_silueta_arbol(desactivar: bool) -> void:
	if desactivar and not _silueta_desactivada_por_arbol:
		_silueta_original_arbol = silueta_activa
		_silueta_desactivada_por_arbol = true
		silueta_activa = false
	elif not desactivar and _silueta_desactivada_por_arbol:
		_silueta_desactivada_por_arbol = false
		if not en_canon:
			silueta_activa = _silueta_original_arbol

func _actualizar_reposo_contextual(delta: float, puede_reposar: bool) -> void:
	if not puede_reposar:
		_establecer_silueta_arbol(false)
		_tiempo_quieto_continuo = 0.0
		_tiempo_transicion_reposo = 0.0
		_paso_parpadeo_sueno = 0
		_estado_reposo_largo = ""
		_arbol_reposo_cercano = null
		_modo_arbol_compartido = ""
		_signo_lado_arbol = 0.0
		if _helper_anim != null:
			_helper_anim.establecer_ojos_cerrados(false)
		return

	_tiempo_quieto_continuo += delta
	_arbol_reposo_cercano = _buscar_arbol_cercano_reposo()

	if is_instance_valid(_arbol_reposo_cercano):
		var info_comp := _resolver_compartir_arbol(_arbol_reposo_cercano)
		var umbral_arbol: float = 3.0 if bool(info_comp["companero_en_arbol"]) else TIEMPO_PARA_DORMIR_ARBOL
		if _tiempo_quieto_continuo >= umbral_arbol:
			if en_modo_corazones:
				detener_interaccion_pareja()
			_modo_arbol_compartido = str(info_comp["modo"])
			_signo_lado_arbol = float(info_comp["signo"])
			if _estado_reposo_largo != "preparar_dormir_arbol" and _estado_reposo_largo != "dormir_arbol":
				_estado_reposo_largo = "preparar_dormir_arbol"
				_tiempo_transicion_reposo = 0.0
				_paso_parpadeo_sueno = 0
			_establecer_silueta_arbol(true)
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
					move_and_collide(delta_mov.normalized() * minf(delta_mov.length(), 2.4 * delta))
				var d_centro: float = Vector2(global_position.x - _arbol_reposo_cercano.global_position.x, global_position.z - _arbol_reposo_cercano.global_position.z).length()
				_offset_z_arbol_vivo = clampf(d_centro - 0.72, 0.22, 0.44)
			if _estado_reposo_largo == "preparar_dormir_arbol":
				_tiempo_transicion_reposo += delta
				if _helper_anim != null:
					if _paso_parpadeo_sueno == 0 and _tiempo_transicion_reposo >= 0.45:
						_paso_parpadeo_sueno = 1
						_helper_anim.forzar_parpadeo(false)
					elif _paso_parpadeo_sueno == 1 and _tiempo_transicion_reposo >= 1.45:
						_paso_parpadeo_sueno = 2
						_helper_anim.forzar_parpadeo(false)
					elif _paso_parpadeo_sueno == 2 and _tiempo_transicion_reposo >= 2.15:
						_paso_parpadeo_sueno = 3
						_helper_anim.forzar_parpadeo(false)
					_helper_anim.establecer_ojos_cerrados(_tiempo_transicion_reposo >= 2.55)
				if _tiempo_transicion_reposo >= 3.20 or (is_instance_valid(anim_player) and anim_player.assigned_animation == "idle_preparar_dormir_arbol" and not anim_player.is_playing() and _tiempo_transicion_reposo >= 1.50):
					_estado_reposo_largo = "dormir_arbol"
			elif _helper_anim != null:
				_helper_anim.establecer_ojos_cerrados(true)
			return
		elif _estado_reposo_largo == "dormir_arbol" or _estado_reposo_largo == "preparar_dormir_arbol":
			_establecer_silueta_arbol(false)
			_estado_reposo_largo = ""
			_tiempo_transicion_reposo = 0.0
			_paso_parpadeo_sueno = 0
			_modo_arbol_compartido = ""
			_signo_lado_arbol = 0.0

	if _estado_reposo_largo == "dormir_arbol" or _estado_reposo_largo == "preparar_dormir_arbol":
		_establecer_silueta_arbol(false)
		_estado_reposo_largo = ""
		_tiempo_transicion_reposo = 0.0
		_paso_parpadeo_sueno = 0
		_modo_arbol_compartido = ""
		_signo_lado_arbol = 0.0

	if en_modo_corazones or not interaccion_pareja_actual.is_empty():
		return

	if _tiempo_quieto_continuo >= TIEMPO_PARA_DORMIR_SUELO:
		if _estado_reposo_largo != "acostarse" and _estado_reposo_largo != "dormir":
			_estado_reposo_largo = "acostarse"
			_tiempo_transicion_reposo = 0.0
		_establecer_silueta_arbol(true)
		if _estado_reposo_largo == "acostarse":
			_tiempo_transicion_reposo += delta
			if _tiempo_transicion_reposo >= 1.20 or (is_instance_valid(anim_player) and anim_player.assigned_animation == "idle_acostarse" and not anim_player.is_playing() and _tiempo_transicion_reposo >= 0.5):
				_estado_reposo_largo = "dormir"
		if _helper_anim != null:
			_helper_anim.establecer_ojos_cerrados(_estado_reposo_largo == "dormir" or (_estado_reposo_largo == "acostarse" and _tiempo_transicion_reposo >= 0.65))
	elif _tiempo_quieto_continuo >= TIEMPO_PARA_SENTARSE:
		if _estado_reposo_largo != "sentarse" and _estado_reposo_largo != "sentado":
			_estado_reposo_largo = "sentarse"
			_tiempo_transicion_reposo = 0.0
		_establecer_silueta_arbol(true)
		if _estado_reposo_largo == "sentarse":
			_tiempo_transicion_reposo += delta
			if _tiempo_transicion_reposo >= 0.95 or (is_instance_valid(anim_player) and anim_player.assigned_animation == "idle_sentarse" and not anim_player.is_playing() and _tiempo_transicion_reposo >= 0.4):
				_estado_reposo_largo = "sentado"
		if _helper_anim != null:
			_helper_anim.establecer_ojos_cerrados(false)
	else:
		_establecer_silueta_arbol(false)
		_estado_reposo_largo = ""
		_tiempo_transicion_reposo = 0.0
		if _helper_anim != null:
			_helper_anim.establecer_ojos_cerrados(false)

func _actualizar_animaciones(delta: float):
	if not is_instance_valid(anim_player):
		return

	if _tiempo_aterrizaje_anim > 0.0:
		_tiempo_aterrizaje_anim = maxf(_tiempo_aterrizaje_anim - delta, 0.0)
		if _tiempo_aterrizaje_anim <= 0.0:
			_reproduciendo_aterrizaje = false
		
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
		var dist = Vector2(global_position.x - _pos_anterior_remoto.x, global_position.z - _pos_anterior_remoto.z).length()
		vel_horizontal = dist / maxf(delta, 0.001)
		vel_y = _vel_y_remoto_actual_vivo
		en_suelo = absf(vel_y) < 0.6 and _tiempo_despegue_salto_vivo <= 0.0
		_pos_anterior_remoto = global_position
		
	var anim_deseada = "Idle"
	var blend_time = 0.22
	var speed = 1.0
	
	var quieto_base: bool = en_suelo and vel_horizontal <= 0.35 and not esta_derrapando and not _reproduciendo_aterrizaje and not en_canon and not _rebotando_sobre_fantasma and not _en_choque_dash and not _en_ground_pound and not _en_dive and not _esta_haciendo_embate
	_en_borde_plataforma = _comprobar_borde_plataforma() if quieto_base else false
	_actualizar_reposo_contextual(delta, quieto_base and not _en_borde_plataforma and (is_instance_valid(_buscar_arbol_cercano_reposo()) or (not en_modo_corazones and interaccion_pareja_actual.is_empty())))

	if en_canon or _rebotando_sobre_fantasma:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		_reproduciendo_aterrizaje = false
		anim_deseada = "Idle"
		blend_time = 0.16
		speed = 1.0
	elif _en_choque_dash:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		_reproduciendo_aterrizaje = false
		if _fase_choque_dash == 0:
			anim_deseada = "choque_rebote" if anim_player.has_animation("choque_rebote") else "salto_caida"
			blend_time = 0.06
			speed = 1.0
		else:
			anim_deseada = "choque_sacudirse_levantarse" if anim_player.has_animation("choque_sacudirse_levantarse") else "Idle"
			blend_time = 0.08
			speed = 1.0
	elif _en_ground_pound:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		_reproduciendo_aterrizaje = false
		anim_deseada = "salto_caida" if anim_player.has_animation("salto_caida") else "Idle"
		blend_time = 0.08
		speed = 1.25
	elif _en_dive or _esta_haciendo_embate:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		_reproduciendo_aterrizaje = false
		anim_deseada = "salto_subida" if anim_player.has_animation("salto_subida") else "Idle"
		blend_time = 0.08
		speed = 1.3
	elif not en_suelo:
		if _helper_anim != null:
			_helper_anim.cancelar_fidget()
		_reproduciendo_aterrizaje = false
		if _es_segundo_salto_vivo and (vel_y > -2.0 or _tiempo_twirl_doble_salto > 0.0) and anim_player.has_animation("doble_salto"):
			anim_deseada = "doble_salto"
			blend_time = 0.06
			speed = 1.05
		elif (vel_y > 0.8 or _tiempo_despegue_salto_vivo > 0.0) and anim_player.has_animation("salto_subida"):
			anim_deseada = "salto_subida"
			blend_time = 0.09
			speed = 1.15
		elif anim_player.has_animation("salto_caida"):
			anim_deseada = "salto_caida"
			blend_time = 0.16
			speed = 1.0
		else:
			anim_deseada = "Idle"
			blend_time = 0.20
			speed = 1.10
	else:
		if esta_derrapando:
			if _helper_anim != null:
				_helper_anim.cancelar_fidget()
			_reproduciendo_aterrizaje = false
			# Durante el derrape, amortiguar la animación de caminar con fluidez (sin cortar bruscamente a Idle)
			anim_deseada = "caminar"
			blend_time = 0.22
			speed = clampf((vel_horizontal / VELOCIDAD) * 1.6, 0.35, 1.2)
		elif vel_horizontal > 0.35:
			if _helper_anim != null:
				_helper_anim.cancelar_fidget()
			_reproduciendo_aterrizaje = false
			anim_deseada = "caminar"
			blend_time = 0.16
			speed = clampf((vel_horizontal / VELOCIDAD) * 1.55, 0.65, 1.85)
		elif _reproduciendo_aterrizaje and anim_player.has_animation("aterrizaje"):
			anim_deseada = "aterrizaje"
			blend_time = 0.08
			speed = 1.0
		elif _en_borde_plataforma and anim_player.has_animation("equilibrio_borde"):
			if _helper_anim != null:
				_helper_anim.cancelar_fidget()
			anim_deseada = "equilibrio_borde"
			blend_time = 0.14
			speed = 1.0
		elif not interaccion_pareja_actual.is_empty() and anim_player.has_animation(interaccion_pareja_actual):
			if _helper_anim != null:
				_helper_anim.cancelar_fidget()
			anim_deseada = interaccion_pareja_actual
			blend_time = 0.18
			speed = 1.0
		elif en_modo_corazones:
			if _helper_anim != null:
				_helper_anim.cancelar_fidget()
			anim_deseada = "Idle"
			blend_time = 0.24
			speed = 1.10
		elif not _estado_reposo_largo.is_empty() and anim_player.has_animation("idle_" + _estado_reposo_largo):
			if _helper_anim != null:
				_helper_anim.cancelar_fidget()
			anim_deseada = "idle_" + _estado_reposo_largo
			blend_time = 0.25
			speed = 1.0
		else:
			var fidget: String = _helper_anim.actualizar_fidget_idle(delta, anim_player) if _helper_anim != null else ""
			if not fidget.is_empty():
				anim_deseada = fidget
				blend_time = 0.22
				speed = 1.0
			else:
				anim_deseada = "Idle"
				blend_time = 0.26
				speed = 1.25
			
	if not anim_player.has_animation(anim_deseada):
		return
		
	if _anim_actual != anim_deseada:
		_anim_actual = anim_deseada
		anim_player.play(anim_deseada, blend_time)
		
	anim_player.speed_scale = speed

func _procesar_inclinacion_visual(delta: float):
	if not is_instance_valid(modelo_vivo): return

	if en_canon:
		modelo_vivo.rotation = _rotacion_inicial_modelo_vivo
		var t_aplastamiento = clampf((1.0 - _factor_escala_canon) / maxf(1.0 - 0.82, 0.001), 0.0, 1.0)
		var offset_y = lerpf(0.0, offset_vertical_canon, t_aplastamiento)
		modelo_vivo.position.y = _pos_y_inicial_vivo - offset_y
		return

	var vel_horizontal: float = 0.0
	var en_suelo: bool = true
	var red_mgr = _get_red_manager()
	var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

	if es_activo() or es_offline_o_solo:
		vel_horizontal = Vector2(velocity.x, velocity.z).length()
		en_suelo = is_on_floor()
	else:
		var dist = Vector2(global_position.x - _pos_anterior_remoto.x, global_position.z - _pos_anterior_remoto.z).length()
		vel_horizontal = dist / maxf(delta, 0.001)
		en_suelo = true

	var factor_vel = clampf(vel_horizontal / VELOCIDAD, 0.0, 1.0)

	# 1. Inclinación frontal (pitch) al correr, embestir, derrapar o realizar dive/ground pound
	var objetivo_inclinacion = 0.0
	if esta_derrapando:
		objetivo_inclinacion = -0.12 # Inclinación suave y controlada hacia atrás
	elif _en_dive:
		objetivo_inclinacion = 0.42 # Misma inclinación que el dash del suelo de clavado frontal en el aire
	elif _en_ground_pound:
		objetivo_inclinacion = 0.0 # Posición erguida de bólido vertical
	elif _esta_haciendo_embate:
		objetivo_inclinacion = 0.42 # Inclinación frontal al hacer tackle
	elif en_suelo and vel_horizontal > 0.5:
		objetivo_inclinacion = factor_vel * 0.06 # Inclinación sutil hacia adelante al correr
	var vel_lerp_inclinacion = 16.0 if (_en_dive or _esta_haciendo_embate) else 11.0
	_inclinacion_actual = lerpf(_inclinacion_actual, objetivo_inclinacion, vel_lerp_inclinacion * delta)

	# Postura de cuerpo entero sobre modelo_vivo (evita clipping de ojos al no inclinar de más el hueso Cuerpo)
	var obj_offset_reposo := Vector3.ZERO
	var obj_rx_reposo: float = 0.0
	var obj_rz_reposo: float = 0.0
	if _en_borde_plataforma:
		_tiempo_equilibrio_borde += delta
		var ola_borde: float = sin(_tiempo_equilibrio_borde * 3.4) * 0.65 + sin(_tiempo_equilibrio_borde * 6.8 + 0.6) * 0.35
		obj_rx_reposo = 0.14 + ola_borde * 0.06
		obj_rz_reposo = sin(_tiempo_equilibrio_borde * 2.6) * 0.04
	else:
		_tiempo_equilibrio_borde = 0.0
		if _estado_reposo_largo == "sentarse":
			var p_s: float = clampf(_tiempo_transicion_reposo / 0.95, 0.0, 1.0)
			if p_s < 0.30:
				var u_s: float = smoothstep(0.0, 0.30, p_s)
				obj_offset_reposo = Vector3(0.0, lerpf(0.0, -0.05, u_s), 0.0)
				obj_rx_reposo = lerpf(0.0, 0.08, u_s)
			elif p_s < 0.72:
				var u_s: float = smoothstep(0.30, 0.72, p_s)
				obj_offset_reposo = Vector3(0.0, lerpf(-0.05, -0.185, u_s), 0.0)
				obj_rx_reposo = lerpf(0.08, -0.44, u_s)
			else:
				var u_s: float = smoothstep(0.72, 1.0, p_s)
				obj_offset_reposo = Vector3(0.0, lerpf(-0.185, -0.175, u_s), 0.0)
				obj_rx_reposo = lerpf(-0.44, -0.42, u_s)
		elif _estado_reposo_largo == "sentado" or _estado_reposo_largo == "acostarse" or _estado_reposo_largo == "dormir":
			obj_offset_reposo = Vector3(0.0, -0.175, 0.0)
			obj_rx_reposo = -0.42
			obj_rz_reposo = 0.0
		elif _estado_reposo_largo == "preparar_dormir_arbol":
			var u_t: float = smoothstep(0.30, 2.20, _tiempo_transicion_reposo)
			var rz_obj_arbol: float = (-_signo_lado_arbol * 0.10) if _modo_arbol_compartido == "juntos" else 0.06
			obj_offset_reposo = Vector3(0.0, lerpf(0.0, -0.07, u_t), lerpf(0.0, _offset_z_arbol_vivo, u_t))
			obj_rx_reposo = lerpf(0.0, -0.22, u_t)
			var acomodo_rz: float = sin(smoothstep(2.20, 3.00, _tiempo_transicion_reposo) * TAU) * 0.05 if (_tiempo_transicion_reposo >= 2.20 and _tiempo_transicion_reposo <= 3.00) else 0.0
			obj_rz_reposo = lerpf(0.0, rz_obj_arbol, u_t) + acomodo_rz
		elif _estado_reposo_largo == "dormir_arbol":
			obj_offset_reposo = Vector3(0.0, -0.07, _offset_z_arbol_vivo)
			obj_rx_reposo = -0.22
			obj_rz_reposo = (-_signo_lado_arbol * 0.10) if _modo_arbol_compartido == "juntos" else 0.06
	var rot_y_pareja: float = 0.0
	if interaccion_pareja_actual == "pareja_vueltas_mareo":
		var tp_m: float = _tiempo_interaccion_pareja_transcurrido
		if tp_m < 2.70:
			rot_y_pareja = smoothstep(0.15, 2.70, tp_m) * TAU
			obj_rz_reposo = sin(tp_m * 7.5) * 0.08 * smoothstep(0.5, 2.5, tp_m)
		elif tp_m < 4.35:
			var u_caida: float = smoothstep(2.70, 3.10, tp_m)
			obj_rx_reposo = lerpf(0.0, -0.44, u_caida)
			obj_offset_reposo = Vector3(0.0, lerpf(0.0, -0.18, u_caida), 0.0)
			obj_rz_reposo = sin(tp_m * 6.5) * 0.11
		else:
			var u_rec: float = smoothstep(4.35, 5.15, tp_m)
			obj_rx_reposo = lerpf(-0.44, 0.0, u_rec)
			obj_offset_reposo = Vector3(0.0, lerpf(-0.18, 0.0, u_rec), 0.0)
			obj_rz_reposo = 0.0
	elif interaccion_pareja_actual == "pareja_escondite_susto":
		var tp_e: float = _tiempo_interaccion_pareja_transcurrido
		if tp_e < 0.85:
			obj_rx_reposo = 0.10 * sin(smoothstep(0.0, 0.85, tp_e) * PI)
		elif tp_e < 2.92:
			if tp_e < 1.25:
				rot_y_pareja = lerpf(0.0, 0.65, smoothstep(0.85, 1.25, tp_e))
			elif tp_e < 1.55:
				rot_y_pareja = 0.65
			elif tp_e < 1.90:
				rot_y_pareja = lerpf(0.65, -0.70, smoothstep(1.55, 1.90, tp_e))
			elif tp_e < 2.15:
				rot_y_pareja = -0.70
			elif tp_e < 2.50:
				rot_y_pareja = lerpf(-0.70, 1.65, smoothstep(2.15, 2.50, tp_e))
			elif tp_e < 2.65:
				rot_y_pareja = 1.65
			else:
				rot_y_pareja = lerpf(1.65, 0.0, smoothstep(2.65, 2.92, tp_e))
		elif tp_e >= 3.28 and tp_e <= 3.78:
			var p_salto: float = (tp_e - 3.28) / 0.50
			var arco: float = sin(p_salto * PI)
			obj_offset_reposo = Vector3(0.0, arco * 0.34, arco * 0.16)
			obj_rx_reposo = -0.18 * arco
	var k_reposo: float = minf(12.0 * delta, 1.0)
	_offset_reposo_vivo = _offset_reposo_vivo.lerp(obj_offset_reposo, k_reposo)
	_rot_x_reposo_vivo = lerpf(_rot_x_reposo_vivo, obj_rx_reposo, k_reposo)
	_rot_z_reposo_vivo = lerpf(_rot_z_reposo_vivo, obj_rz_reposo, k_reposo)

	modelo_vivo.rotation.x = _rotacion_inicial_modelo_vivo.x + _inclinacion_actual + _rot_x_reposo_vivo
	modelo_vivo.rotation.y = _rotacion_inicial_modelo_vivo.y + rot_y_pareja
	# Pirueta de 360° en Y para el segundo salto acrobático
	if _tiempo_twirl_doble_salto > 0.0:
		_tiempo_twirl_doble_salto = maxf(_tiempo_twirl_doble_salto - delta, 0.0)
		var p_twirl: float = 1.0 - (_tiempo_twirl_doble_salto / DURACION_TWIRL_DOBLE_SALTO)
		modelo_vivo.rotation.y += TAU * (1.0 - pow(1.0 - p_twirl, 2.5))
	# Frontflip de 360° exclusivo del doble salto (arranca rápido y frena suave)
	if _tiempo_giro_doble_salto > 0.0:
		_tiempo_giro_doble_salto = maxf(_tiempo_giro_doble_salto - delta, 0.0)
		var p_giro: float = 1.0 - (_tiempo_giro_doble_salto / DURACION_GIRO_DOBLE_SALTO)
		modelo_vivo.rotation.x += TAU * (1.0 - pow(1.0 - p_giro, 3.0)) # Frontflip (giro vertical hacia adelante)

	# Compensación de pivote en los pies cuando se inclina hacia el frente en el borde
	var pivote_y: float = 0.0
	var pivote_z: float = 0.0
	if _en_borde_plataforma or _rot_x_reposo_vivo > 0.001:
		pivote_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - cos(_rot_x_reposo_vivo))
		pivote_z = -ALTURA_PIVOTE_A_SUELO_VIVO * sin(_rot_x_reposo_vivo)

	# 2. Amortiguación, caminata y desplazamiento vertical por Squash & Stretch
	if en_suelo and vel_horizontal > 0.35:
		var dur: float = 0.72 # Duración del ciclo completo de 2 pasos
		var t_anim = 0.0
		if is_instance_valid(anim_player) and anim_player.current_animation == "caminar":
			if anim_player.current_animation_length > 0.05:
				dur = anim_player.current_animation_length
			t_anim = anim_player.current_animation_position
		else:
			_tiempo_paso_vivo += delta * (anim_player.speed_scale if is_instance_valid(anim_player) else 2.0)
			t_anim = fmod(_tiempo_paso_vivo, dur)

		# Curva suave y continua (sin impactos abruptos en los extremos)
		var fase_paso_continua = (t_anim / dur) * 2.0
		var idx_paso_actual = int(floor(fase_paso_continua))
		if idx_paso_actual != _indice_paso_previo and vel_horizontal > 0.8:
			_indice_paso_previo = idx_paso_actual
			var am_paso = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
			if is_instance_valid(am_paso):
				am_paso.reproducir_3d("vivo_paso", global_position, lerpf(-14.0, -9.5, factor_vel), lerpf(0.92, 1.08, factor_vel), 0.07, 16.0, 120)
		var fase_paso = fmod(fase_paso_continua, 1.0)
		var curva_suave = (1.0 - cos(fase_paso * TAU)) * 0.5
		var rebote_y = curva_suave * 0.045 * factor_vel # Rebote de paso más notorio
		_pulso_paso_vivo = lerpf(_pulso_paso_vivo, 1.0 - curva_suave, 20.0 * delta) * factor_vel
		
		# Sumar rebote de paso + compresión/extensión de squash & stretch + postura de reposo
		var target_y = _pos_y_inicial_vivo + rebote_y + _offset_y_squash_vivo + _offset_reposo_vivo.y + pivote_y
		modelo_vivo.position.y = lerpf(modelo_vivo.position.y, target_y, 18.0 * delta) if (_rot_x_reposo_vivo <= 0.001) else target_y
		modelo_vivo.position.z = _pos_z_inicial_vivo + _offset_reposo_vivo.z + pivote_z
		
		# Balanceo lateral mínimo y orgánico
		var balanceo_objetivo = sin((t_anim / dur) * TAU) * 0.018 * factor_vel # Bamboleo lateral sutil
		_balanceo_paso_actual = lerpf(_balanceo_paso_actual, balanceo_objetivo, 14.0 * delta)
		modelo_vivo.rotation.z = _rotacion_inicial_modelo_vivo.z + _balanceo_paso_actual + _rot_z_reposo_vivo
	else:
		# Regreso suave a la postura y altura con offset de squash & stretch + postura de reposo
		var target_y = _pos_y_inicial_vivo + _offset_y_squash_vivo + _offset_reposo_vivo.y + pivote_y
		modelo_vivo.position.y = target_y if (_en_borde_plataforma or _rot_x_reposo_vivo > 0.001) else lerpf(modelo_vivo.position.y, target_y, 18.0 * delta)
		modelo_vivo.position.z = _pos_z_inicial_vivo + _offset_reposo_vivo.z + pivote_z
		_balanceo_paso_actual = lerpf(_balanceo_paso_actual, 0.0, 12.0 * delta)
		_pulso_paso_vivo = lerpf(_pulso_paso_vivo, 0.0, 14.0 * delta)
		modelo_vivo.rotation.z = _rotacion_inicial_modelo_vivo.z + _balanceo_paso_actual + _rot_z_reposo_vivo

	if is_instance_valid(luz_vivo):
		var en_reposo_luz: bool = _estado_reposo_largo in ["sentarse", "sentado", "acostarse", "dormir", "preparar_dormir_arbol", "dormir_arbol"]
		var obj_luz_y: float = _pos_y_inicial_luz_vivo + _offset_reposo_vivo.y - (0.28 if en_reposo_luz else 0.0)
		var obj_luz_z: float = _pos_z_inicial_luz_vivo + _offset_reposo_vivo.z
		var k_luz: float = minf(10.0 * delta, 1.0)
		luz_vivo.position.y = lerpf(luz_vivo.position.y, obj_luz_y, k_luz)
		luz_vivo.position.z = lerpf(luz_vivo.position.z, obj_luz_z, k_luz)

	var dormido_vivo: bool = _estado_reposo_largo == "dormir" or _estado_reposo_largo == "dormir_arbol"
	var pos_burbuja_vivo := Vector3(0.0, 0.56, -0.10) if _estado_reposo_largo == "dormir" else Vector3(0.0, 0.64, 0.05)
	actualizar_burbujas_sueno(dormido_vivo, pos_burbuja_vivo, delta)
	_actualizar_particula_pareja_curiosa(delta)

# ─────────────────────────────────────────────────────────────────────────────
# CONTROL PROCEDURAL DE SQUASH & STRETCH (EL VIVO - GELATINA ELÁSTICA Y REACTIVA)
# ─────────────────────────────────────────────────────────────────────────────

func _actualizar_squash_stretch_vivo(delta: float) -> void:
	if not is_instance_valid(modelo_vivo):
		return

	if en_canon:
		ajustar_factor_escala_canon(_factor_escala_canon)
		return

	var escala_y = 1.0
	var offset_y = 0.0
	var red_mgr = _get_red_manager()
	var es_offline_o_solo = is_instance_valid(red_mgr) and (red_mgr.es_un_jugador or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	var en_suelo = is_on_floor() if (es_activo() or es_offline_o_solo) else true

	# 0. Pisotón sobre un enemigo: compresión elástica con los pies anclados en su cabeza
	if _rebotando_sobre_fantasma:
		escala_y = 0.58
		offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
	# 1. Fase de Impacto y Resorte de Salto Bomba (Ground Pound - Rebote rápido de gelatina sin pausa estática)
	elif _tiempo_squash_ground_pound > 0.0:
		_tiempo_squash_ground_pound = maxf(_tiempo_squash_ground_pound - delta, 0.0)
		var p = 1.0 - (_tiempo_squash_ground_pound / DURACION_SQUASH_GROUND_POUND)
		if p < 0.22:
			# Sub-fase A: Impact Squash elástico y veloz contra el suelo (pies anclados a la base)
			var sub_p = p / 0.22
			escala_y = lerpf(1.0, 0.40, sin(sub_p * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
		elif p < 0.55:
			# Sub-fase B: Rebote inmediato de gelatina hacia arriba (Overshoot Stretch)
			var sub_p = (p - 0.22) / 0.33
			escala_y = lerpf(0.40, 1.48, sin(sub_p * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
		elif p < 0.80:
			# Sub-fase C: Segundo mini-rebote elástico de compresión
			var sub_p = (p - 0.55) / 0.25
			escala_y = lerpf(1.48, 0.80, sin(sub_p * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
		else:
			# Sub-fase D: Asentamiento final al reposo
			var sub_p = (p - 0.80) / 0.20
			escala_y = lerpf(0.80, 1.0, sin(sub_p * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)

	# 1b. Dash (embate): compresión de anticipación y estirón explosivo de gelatina
	elif _en_choque_dash:
		if _fase_choque_dash == 0:
			var t_imp := clampf(_tiempo_choque_dash / 0.18, 0.0, 1.0)
			escala_y = lerpf(0.78, 1.04, sin(t_imp * (PI * 0.5)))
			offset_y = 0.0
		else:
			var t_rec := clampf(_tiempo_choque_dash / DURACION_SACUDIDA_LEVANTARSE, 0.0, 1.0)
			escala_y = lerpf(0.84, 1.0, sin(t_rec * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)

	elif _esta_haciendo_embate or _en_dive:
		# El dash aéreo (dive) usa exactamente la misma animación y velocidad que el del suelo
		var t_trans: float = (0.22 - _tiempo_embate) if _esta_haciendo_embate else (DURACION_DIVE - _tiempo_dive)
		var p_e = clampf(t_trans / 0.22, 0.0, 1.0)
		if p_e < 0.25:
			escala_y = lerpf(1.0, 0.72, sin((p_e / 0.25) * (PI * 0.5)))
		elif p_e < 0.6:
			escala_y = lerpf(0.72, 1.20, sin(((p_e - 0.25) / 0.35) * (PI * 0.5)))
		else:
			escala_y = lerpf(1.20, 1.0, sin(((p_e - 0.6) / 0.4) * (PI * 0.5)))
		offset_y = ALTURA_PIVOTE_A_SUELO_VIVO * (escala_y - 1.0)

	# 2. Fase de Derrape / Frenado en el Suelo (Aplanamiento elástico en la dirección de inercia)
	elif esta_derrapando:
		escala_y = 0.88 # Aplanándose como gelatina elástica contra el suelo
		offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)

	# 3. Fase de Anticipación de Salto (Agazapado elástico rápido reuniendo fuerza con base en los pies)
	elif _tiempo_anticipacion_salto_vivo > 0.0:
		_tiempo_anticipacion_salto_vivo = maxf(_tiempo_anticipacion_salto_vivo - delta, 0.0)
		var p = 1.0 - (_tiempo_anticipacion_salto_vivo / _duracion_anticipacion_vivo)
		var factor_curva = sin(p * PI)
		if _es_segundo_salto_vivo:
			# Doble salto aéreo: encogimiento atlético en el aire (tuck)
			escala_y = lerpf(1.0, 0.60, factor_curva) # Doble salto: se enrolla como bolita en el aire
			offset_y = 0.0
		else:
			# Salto desde el suelo: compresión contra el piso con plantas de los pies ancladas
			escala_y = lerpf(1.0, 0.64, factor_curva) # Salto simple: agazapado profundo cargando impulso
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)

	# 4. Fase de Despegue Explosivo (Salto estirándose hacia arriba y estrechándose en los lados)
	elif _tiempo_despegue_salto_vivo > 0.0:
		_tiempo_despegue_salto_vivo = maxf(_tiempo_despegue_salto_vivo - delta, 0.0)
		var p = 1.0 - (_tiempo_despegue_salto_vivo / _duracion_despegue_vivo)
		var factor_estiramiento = sin(clampf(p * 1.4, 0.0, 1.0) * PI)
		var stretch_max = _fuerza_despegue_especial if _fuerza_despegue_especial > 1.0 else (1.24 if _es_segundo_salto_vivo else 1.18)
		escala_y = lerpf(1.0, stretch_max, factor_estiramiento)
		if not _es_segundo_salto_vivo:
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y) * (1.0 - p)

	# 5. Fase Aérea (Deformación aerodinámica según velocidad vertical, dive o ground pound)
	elif not en_suelo:
		if _en_ground_pound:
			if _tiempo_pausa_ground_pound > 0.0:
				escala_y = 0.58 # Encogido como resorte muy concentrado
			else:
				escala_y = 1.75 # ¡Alargarse exageradamente al caer como una gota de gelatina!
			# Pies anclados: al estirarse el modelo se eleva para que los pies no atraviesen el suelo
			offset_y = ALTURA_PIVOTE_A_SUELO_VIVO * (escala_y - 1.0)
		elif _en_dive:
			escala_y = 0.76 # Perfil de torpedo aerodinámico alargado hacia el frente
			offset_y = 0.0
		else:
			var vel_y = velocity.y if (es_activo() or es_offline_o_solo) else 0.0
			if vel_y > 1.5:
				# Ascenso: alargamiento sostenido proporcional a la velocidad
				var factor_subida = clampf(vel_y / FUERZA_SALTO, 0.0, 1.0)
				escala_y = 1.0 + (factor_subida * (0.12 if _es_segundo_salto_vivo else 0.08))
				offset_y = 0.0
			elif absf(vel_y) <= 1.5:
				# Ápice: normalización suave con relajación momentánea
				escala_y = 1.0
				offset_y = 0.0
			else:
				# Caída rápida: estiramiento descendente hacia el suelo anticipando el impacto
				var factor_caida = clampf(-vel_y / VELOCIDAD_MAX_CAIDA, 0.0, 1.0)
				escala_y = 1.0 + (factor_caida * 0.10)
				offset_y = ALTURA_PIVOTE_A_SUELO_VIVO * (escala_y - 1.0)

	# 6. Fase de Aterrizaje Normal (Impacto rápido, rebote de gelatina y asentamiento con pies en la base)
	elif _tiempo_aterrizaje_vivo > 0.0:
		_tiempo_aterrizaje_vivo = maxf(_tiempo_aterrizaje_vivo - delta, 0.0)
		var t = 1.0 - (_tiempo_aterrizaje_vivo / _duracion_aterrizaje_vivo)
		var f = _fuerza_impacto_aterrizaje_vivo

		if t < 0.25:
			# Sub-fase A: Impact Squash veloz con base anclada a los pies
			var sub_t = t / 0.25
			var max_squash = 1.0 - (0.30 * f) # Hasta 0.70 en caídas rápidas
			escala_y = lerpf(1.0, max_squash, sin(sub_t * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
		elif t < 0.62:
			# Sub-fase B: Rebound Overshoot (Rebote de gelatina superando altura normal)
			var sub_t = (t - 0.25) / 0.37
			var max_squash = 1.0 - (0.30 * f)
			var overshoot = 1.0 + (0.16 * f) # Hasta 1.16
			escala_y = lerpf(max_squash, overshoot, sin(sub_t * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
		else:
			# Sub-fase C: Asentamiento elástico fluido de regreso al reposo
			var sub_t = (t - 0.62) / 0.38
			var overshoot = 1.0 + (0.16 * f)
			escala_y = lerpf(overshoot, 1.0, sin(sub_t * (PI * 0.5)))
			offset_y = -ALTURA_PIVOTE_A_SUELO_VIVO * (1.0 - escala_y)
	else:
		if _estado_reposo_largo == "sentado":
			escala_y = 0.98
			offset_y = 0.0
		elif _estado_reposo_largo == "dormir":
			escala_y = 0.97 + sin(Time.get_ticks_msec() * 0.0020) * 0.012
			offset_y = 0.0
		elif _en_borde_plataforma:
			var pulso_borde: float = sin(_tiempo_equilibrio_borde * 3.4)
			escala_y = 1.0 + pulso_borde * 0.045
			offset_y = ALTURA_PIVOTE_A_SUELO_VIVO * (escala_y - 1.0)
		else:
			# Squash sutil en cada pisada al caminar (gelatina que se asienta en cada paso)
			escala_y = 1.0 - 0.05 * _pulso_paso_vivo
			offset_y = ALTURA_PIVOTE_A_SUELO_VIVO * (escala_y - 1.0)
		_fuerza_despegue_especial = 0.0

	# Principio de conservación elástica tipo gelatina:
	# Al comprimirse verticalmente se ensancha lateralmente, y al estirarse verticalmente se estrecha en los lados
	var delta_y = escala_y - 1.0
	var escala_xz = clampf(1.0 - (delta_y * 0.55), 0.62, 1.55)
	var escala_objetivo = Vector3(escala_xz, escala_y, escala_xz)

	_squash_stretch_vivo = _squash_stretch_vivo.lerp(escala_objetivo, 32.0 * delta)
	_offset_y_squash_vivo = lerpf(_offset_y_squash_vivo, offset_y, 32.0 * delta)

	# Aplicar escala al modelo respetando la escala base y orientación
	modelo_vivo.scale = Vector3(
		_escala_base_vivo.x * _squash_stretch_vivo.x * _signo_escala_vivo.x,
		_escala_base_vivo.y * _squash_stretch_vivo.y * _signo_escala_vivo.y,
		_escala_base_vivo.z * _squash_stretch_vivo.z * _signo_escala_vivo.z
	)

func esta_quieto_para_interaccion() -> bool:
	return super() and not en_canon and not _en_ground_pound and not _en_dive and not _esta_haciendo_embate and not _rebotando_sobre_fantasma and not _en_choque_dash

func _al_iniciar_interaccion_pareja(nombre_anim: String) -> void:
	_reproduciendo_aterrizaje = false
	_tiempo_aterrizaje_anim = 0.0
	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
		if nombre_anim == "corazon_inicio" or nombre_anim == "pareja_reverencia" or nombre_anim == "pareja_susto_risa":
			_helper_anim.forzar_parpadeo(nombre_anim == "corazon_inicio")
	if is_instance_valid(anim_player) and anim_player.has_animation(nombre_anim):
		_anim_actual = nombre_anim
		anim_player.play(nombre_anim, 0.18)
		anim_player.seek(0.0, true)
		anim_player.speed_scale = 1.0

func _al_detener_interaccion_pareja() -> void:
	if is_instance_valid(_particula_pareja_curiosa):
		_particula_pareja_curiosa.visible = false

func _asegurar_particula_pareja() -> void:
	if is_instance_valid(_particula_pareja_curiosa):
		return
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.32, 0.32)
	_mat_particula_pareja = ShaderMaterial.new()
	_mat_particula_pareja.shader = SHADER_PARTICULA_AMBIENTE
	_mat_particula_pareja.set_shader_parameter("intensidad", 1.55)
	mesh.material = _mat_particula_pareja
	_particula_pareja_curiosa = MeshInstance3D.new()
	_particula_pareja_curiosa.name = "ParticulaParejaCuriosa"
	_particula_pareja_curiosa.mesh = mesh
	_particula_pareja_curiosa.top_level = true
	_particula_pareja_curiosa.visible = false
	_particula_pareja_curiosa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_particula_pareja_curiosa)

func _actualizar_particula_pareja_curiosa(_delta: float) -> void:
	if interaccion_pareja_actual != "pareja_particula_curiosa" or not is_instance_valid(_companero_interaccion):
		if is_instance_valid(_particula_pareja_curiosa):
			_particula_pareja_curiosa.visible = false
		return
	_asegurar_particula_pareja()
	if not is_instance_valid(_particula_pareja_curiosa):
		return
	_particula_pareja_curiosa.visible = true
	var centro: Vector3 = (global_position + _companero_interaccion.global_position) * 0.5
	var t: float = _tiempo_interaccion_pareja_transcurrido
	var pos: Vector3 = centro
	var esc: float = 1.0
	var inten: float = 1.55
	if t < 0.90:
		var u: float = smoothstep(0.0, 0.90, t)
		var inicio: Vector3 = centro + Vector3(0.8, 2.4, 0.4)
		var entrada_orb: Vector3 = centro + Vector3(0.95, 0.72, 0.0)
		pos = inicio.lerp(entrada_orb, u)
		esc = lerpf(0.15, 1.0, u)
		inten = lerpf(0.0, 1.55, u)
	elif t < 3.80:
		var u: float = (t - 0.90) / 2.90
		var ang: float = u * 1.75 * TAU
		pos = centro + Vector3(cos(ang) * 0.95, 0.72 + sin(t * 4.5) * 0.22, sin(ang) * 0.95)
		esc = 0.95 + sin(t * 5.2) * 0.12
		inten = 1.55
	else:
		var u: float = clampf((t - 3.80) / 1.00, 0.0, 1.0)
		var ang_fin: float = 1.75 * TAU + u * 2.4
		pos = centro + Vector3(cos(ang_fin) * (0.95 + u * 0.6), 0.72 + u * u * 2.4, sin(ang_fin) * (0.95 + u * 0.6))
		esc = lerpf(1.0, 0.0, u)
		inten = lerpf(1.55, 0.0, u)
	_particula_pareja_curiosa.global_position = pos
	_particula_pareja_curiosa.scale = Vector3.ONE * maxf(esc, 0.01)
	if is_instance_valid(_mat_particula_pareja):
		_mat_particula_pareja.set_shader_parameter("intensidad", inten)

func _iniciar_animacion_salto_vivo(numero_salto: int) -> void:
	_es_segundo_salto_vivo = (numero_salto > 1)
	_tiempo_giro_doble_salto = DURACION_GIRO_DOBLE_SALTO if (HABILITAR_GIRO_DOBLE_SALTO and numero_salto > 1) else 0.0
	_tiempo_twirl_doble_salto = DURACION_TWIRL_DOBLE_SALTO if numero_salto > 1 else 0.0
	_tiempo_anticipacion_salto_vivo = _duracion_anticipacion_vivo
	_tiempo_despegue_salto_vivo = _duracion_despegue_vivo
	_tiempo_aterrizaje_vivo = 0.0
	_reproduciendo_aterrizaje = false
	_tiempo_aterrizaje_anim = 0.0
	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
	if is_instance_valid(anim_player):
		var nombre_salto := "doble_salto" if _es_segundo_salto_vivo else "salto_subida"
		if anim_player.has_animation(nombre_salto):
			_anim_actual = nombre_salto
			anim_player.play(nombre_salto, 0.06 if _es_segundo_salto_vivo else 0.08)
			anim_player.seek(0.0, true)
			anim_player.speed_scale = 1.05 if _es_segundo_salto_vivo else 1.15

func _iniciar_animacion_aterrizaje_vivo(vel_y: float) -> void:
	_tiempo_twirl_doble_salto = 0.0
	if _tiempo_squash_ground_pound > 0.0:
		return
	if _tiempo_aterrizaje_vivo > (_duracion_aterrizaje_vivo * 0.75):
		return
	var factor = clampf((abs(vel_y) - 1.8) / 12.0, 0.25, 1.0)
	_fuerza_impacto_aterrizaje_vivo = factor
	_tiempo_aterrizaje_vivo = _duracion_aterrizaje_vivo
	_tiempo_anticipacion_salto_vivo = 0.0
	_tiempo_despegue_salto_vivo = 0.0
	if Vector2(velocity.x, velocity.z).length() <= 0.45 and is_instance_valid(anim_player) and anim_player.has_animation("aterrizaje"):
		_reproduciendo_aterrizaje = true
		_tiempo_aterrizaje_anim = 0.22
		_anim_actual = "aterrizaje"
		anim_player.play("aterrizaje", 0.08)
		anim_player.seek(0.0, true)
		anim_player.speed_scale = 1.0
	if vel_y < -8.0 and _helper_anim != null:
		_helper_anim.forzar_parpadeo(false)

func _al_realizar_salto(numero_salto: int):
	super(numero_salto)
	_iniciar_animacion_salto_vivo(numero_salto)
	_emitir_rafaga_particulas_impacto(false)
	if _silenciar_siguiente_sfx_salto:
		_silenciar_siguiente_sfx_salto = false
		return
	var am_s = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_s):
		am_s.reproducir_3d("vivo_doble_salto" if numero_salto >= 2 else "vivo_salto", global_position, -4.0, 1.0, 0.05)

func _al_aterrizar(vel_y: float) -> void:
	super(vel_y)
	_iniciar_animacion_aterrizaje_vivo(vel_y)

static var _malla_nube_lowpoly_cache: ArrayMesh = null

static func _crear_malla_nube_lowpoly(radio: float = 0.16) -> ArrayMesh:
	if _malla_nube_lowpoly_cache != null:
		return _malla_nube_lowpoly_cache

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
		# En Godot, el orden horario/antihorario para normal exterior:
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
	mat.albedo_color = Color(0.97, 0.95, 0.91, 1.0) # Crema/blanco cálido sólido mate
	mat.roughness = 0.92
	mat.metallic = 0.0
	# Usar TRANSPARENCY_ALPHA con alpha = 1.0 y DEPTH_DRAW_ALWAYS hace que las partículas se dibujen
	# después de la silueta X-Ray del personaje (sin activar el stencil naranja a través de ellas),
	# pero manteniendo su volumen 100% sólido y opaco con escritura en el buffer de profundidad.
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

	_malla_nube_lowpoly_cache = st.commit()
	return _malla_nube_lowpoly_cache

func _configurar_particulas_lowpoly() -> void:
	var malla_lowpoly = _crear_malla_nube_lowpoly(0.14)
	var curva_escala = Curve.new()
	curva_escala.add_point(Vector2(0.0, 0.40))
	curva_escala.add_point(Vector2(0.20, 1.15))
	curva_escala.add_point(Vector2(0.68, 0.85))
	curva_escala.add_point(Vector2(1.0, 0.0))

	if is_instance_valid(particulas_polvo):
		particulas_polvo.mesh = malla_lowpoly
		# Nivel de los pies en la base de la cápsula (-0.52) y ligeramente detrás de los talones (z = 0.16)
		particulas_polvo.position = Vector3(0.0, -0.52, 0.16)
		particulas_polvo.amount = 10
		particulas_polvo.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particulas_polvo.emission_box_extents = Vector3(0.16, 0.02, 0.08)
		particulas_polvo.direction = Vector3(0.0, 0.12, 0.85) # En espacio local del personaje, +Z es hacia atrás de los pies
		particulas_polvo.spread = 28.0
		particulas_polvo.scale_amount_curve = curva_escala
		particulas_polvo.color_ramp = null
		particulas_polvo.color = Color(1.0, 1.0, 1.0, 1.0)
		particulas_polvo.gravity = Vector3(0.0, 0.12, 0.0)

	if is_instance_valid(particulas_aterrizaje):
		particulas_aterrizaje.mesh = malla_lowpoly
		# Justo a ras de los pies (-0.52)
		particulas_aterrizaje.position = Vector3(0.0, -0.52, 0.0)
		particulas_aterrizaje.amount = 16
		particulas_aterrizaje.lifetime = 0.42
		particulas_aterrizaje.explosiveness = 0.98
		particulas_aterrizaje.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		particulas_aterrizaje.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
		particulas_aterrizaje.emission_ring_height = 0.02
		particulas_aterrizaje.emission_ring_radius = 0.28
		particulas_aterrizaje.emission_ring_inner_radius = 0.22
		# Velocidad inicial baja y aceleración radial positiva para que nazcan en círculo alrededor de los pies
		# y se expandan radialmente hacia afuera en 360° de forma uniforme
		particulas_aterrizaje.direction = Vector3(0.0, 0.18, 0.0)
		particulas_aterrizaje.spread = 15.0
		particulas_aterrizaje.flatness = 0.0
		particulas_aterrizaje.initial_velocity_min = 0.05
		particulas_aterrizaje.initial_velocity_max = 0.14
		particulas_aterrizaje.radial_accel_min = 12.0
		particulas_aterrizaje.radial_accel_max = 16.0
		particulas_aterrizaje.gravity = Vector3(0.0, 0.08, 0.0)
		particulas_aterrizaje.damping_min = 6.5
		particulas_aterrizaje.damping_max = 8.5
		particulas_aterrizaje.scale_amount_min = 0.85
		particulas_aterrizaje.scale_amount_max = 1.45
		particulas_aterrizaje.scale_amount_curve = curva_escala
		particulas_aterrizaje.color_ramp = null
		particulas_aterrizaje.color = Color(1.0, 1.0, 1.0, 1.0)

func _emitir_rafaga_particulas_impacto(es_impacto_fuerte: bool = false) -> void:
	if not is_instance_valid(particulas_aterrizaje):
		return
	particulas_aterrizaje.position = Vector3(0.0, -0.52, 0.0)
	particulas_aterrizaje.emission_ring_radius = 0.34 if es_impacto_fuerte else 0.26
	particulas_aterrizaje.emission_ring_inner_radius = 0.26 if es_impacto_fuerte else 0.20
	particulas_aterrizaje.radial_accel_min = 16.0 if es_impacto_fuerte else 10.5
	particulas_aterrizaje.radial_accel_max = 22.0 if es_impacto_fuerte else 14.5
	particulas_aterrizaje.scale_amount_min = 1.05 if es_impacto_fuerte else 0.78
	particulas_aterrizaje.scale_amount_max = 1.75 if es_impacto_fuerte else 1.25
	particulas_aterrizaje.restart()
	particulas_aterrizaje.emitting = true

func _actualizar_particulas_polvo(vel_y_previa: float = 0.0):
	if esta_derrapando:
		return

	var en_suelo = is_on_floor()
	var vel_horizontal = Vector2(velocity.x, velocity.z).length()
	
	if en_suelo and not _estaba_en_suelo and vel_y_previa < -1.8:
		var es_fuerte = vel_y_previa < -11.0
		_emitir_impacto_aterrizaje(es_fuerte)
		_iniciar_animacion_aterrizaje_vivo(vel_y_previa)
		
	_estaba_en_suelo = en_suelo
	
	if is_instance_valid(particulas_polvo):
		var se_mueve = vel_horizontal > 0.35 and en_suelo
		particulas_polvo.emitting = se_mueve
		
		if se_mueve:
			particulas_polvo.position = Vector3(0.0, -0.52, 0.16)
			var factor = clampf((vel_horizontal - 0.35) / maxf(VELOCIDAD - 0.35, 0.1), 0.0, 1.0)
			particulas_polvo.scale_amount_min = lerpf(0.60, 0.90, factor)
			particulas_polvo.scale_amount_max = lerpf(0.85, 1.25, factor)
			particulas_polvo.initial_velocity_min = lerpf(0.5, 1.1, factor)
			particulas_polvo.initial_velocity_max = lerpf(0.9, 1.8, factor)
			particulas_polvo.lifetime = lerpf(0.26, 0.36, factor)
			particulas_polvo.direction = Vector3(0.0, 0.12, 0.85) # Siempre hacia atrás desde los talones en espacio local

func _emitir_impacto_aterrizaje(es_fuerte: bool = false):
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_aterrizaje(1.5 if es_fuerte else 1.1)
	var am_at = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_at):
		am_at.reproducir_3d("vivo_aterrizar_fuerte" if es_fuerte else "vivo_aterrizar_suave", global_position, -2.0 if es_fuerte else -6.5, 1.0, 0.06)
	_emitir_rafaga_particulas_impacto(es_fuerte)

func _al_iniciar_derrape(velocidad: float, direccion_input: Vector3) -> void:
	super(velocidad, direccion_input)
	# Transición suave gestionada continuamente por _procesar_inclinacion_visual y _actualizar_squash_stretch_vivo
	_emitir_rafaga_particulas_impacto(false)
	var am_d = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_d):
		am_d.reproducir_3d("vivo_derrape", global_position, -4.0, 1.0, 0.06)
		
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		if vib_mgr.has_method("vibrar_derrape"):
			vib_mgr.vibrar_derrape(0.9)
		elif vib_mgr.has_method("vibrar"):
			vib_mgr.vibrar(45, 0.40, 0.20, 0.08)

func _al_procesar_derrape(delta: float, velocidad: float) -> void:
	super(delta, velocidad)
	if is_instance_valid(particulas_polvo):
		particulas_polvo.position = Vector3(0.0, -0.52, 0.0) # En los pies durante el derrape
		particulas_polvo.emitting = true
		particulas_polvo.scale_amount_min = 0.85
		particulas_polvo.scale_amount_max = 1.40
		particulas_polvo.direction = Vector3(0.0, 0.15, -0.65)

func _al_finalizar_derrape() -> void:
	super()
	if is_instance_valid(particulas_polvo):
		particulas_polvo.position = Vector3(0.0, -0.52, 0.16)
		particulas_polvo.scale_amount_min = 0.60
		particulas_polvo.scale_amount_max = 1.10
	if is_instance_valid(particulas_aterrizaje):
		particulas_aterrizaje.position = Vector3(0.0, -0.52, 0.0)

func _al_realizar_salto_derrape() -> void:
	super()
	_iniciar_animacion_salto_vivo(1)
	_emitir_rafaga_particulas_impacto(true)
	var vib_mgr = _get_vibration_manager()
	if es_activo() and is_instance_valid(vib_mgr):
		vib_mgr.vibrar_embate()

func _al_resetear_estados() -> void:
	_esta_haciendo_embate = false
	_tiempo_embate = 0.0
	_rebotando_sobre_fantasma = false
	_fantasma_objetivo_rebote = null
	_en_ground_pound = false
	_tiempo_pausa_ground_pound = 0.0
	_tiempo_ventana_salto_ground_pound = 0.0
	_tiempo_squash_ground_pound = 0.0
	_en_dive = false
	_tiempo_dive = 0.0
	_tiempo_recuperacion_dive = 0.0
	_dive_realizado_en_aire = false
	_fuerza_despegue_especial = 0.0
	_inclinacion_actual = 0.0
	_balanceo_paso_actual = 0.0
	_offset_reposo_vivo = Vector3.ZERO
	_rot_x_reposo_vivo = 0.0
	_rot_z_reposo_vivo = 0.0
	_tiempo_equilibrio_borde = 0.0
	_tiempo_transicion_reposo = 0.0
	_establecer_silueta_arbol(false)
	_estado_reposo_largo = ""
	_tiempo_quieto_continuo = 0.0
	_arbol_reposo_cercano = null
	_modo_arbol_compartido = ""
	_signo_lado_arbol = 0.0
	_en_borde_plataforma = false
	_tiempo_anticipacion_salto_vivo = 0.0
	_tiempo_despegue_salto_vivo = 0.0
	_tiempo_aterrizaje_vivo = 0.0
	_squash_stretch_vivo = Vector3.ONE
	_offset_y_squash_vivo = 0.0
	_vel_y_remoto_anterior_vivo = 0.0
	_vel_y_remoto_actual_vivo = 0.0
	_tiempo_twirl_doble_salto = 0.0
	_reproduciendo_aterrizaje = false
	_tiempo_aterrizaje_anim = 0.0
	detener_interaccion_pareja()
	if _helper_anim != null:
		_helper_anim.cancelar_fidget()
		_helper_anim.resetear_parpadeo()
	if is_instance_valid(luz_vivo):
		luz_vivo.light_energy = _luz_energia_base
		luz_vivo.omni_range = _luz_rango_base
		luz_vivo.position.y = _pos_y_inicial_luz_vivo
		luz_vivo.position.z = _pos_z_inicial_luz_vivo
	if is_instance_valid(modelo_vivo):
		modelo_vivo.rotation = _rotacion_inicial_modelo_vivo
		modelo_vivo.position.y = _pos_y_inicial_vivo
		modelo_vivo.position.z = _pos_z_inicial_vivo
		modelo_vivo.scale = Vector3(
			_escala_base_vivo.x * _signo_escala_vivo.x,
			_escala_base_vivo.y * _signo_escala_vivo.y,
			_escala_base_vivo.z * _signo_escala_vivo.z
		)

# ─────────────────────────────────────────────────────────────────────────────
# GESTIÓN DE FORMA Y ESTADO EN CAÑÓN ESPIRITUAL
# ─────────────────────────────────────────────────────────────────────────────

func entrar_en_canon(factor_escala: float = 0.82) -> void:
	if not en_canon:
		if _silueta_desactivada_por_arbol:
			_silueta_original_canon = _silueta_original_arbol
			_silueta_desactivada_por_arbol = false
		else:
			_silueta_original_canon = silueta_activa
	en_canon = true
	_factor_escala_canon = factor_escala
	movimiento_bloqueado = true
	silueta_activa = false
	velocity = Vector3.ZERO
	_offset_reposo_vivo = Vector3.ZERO
	_rot_x_reposo_vivo = 0.0
	_rot_z_reposo_vivo = 0.0
	_tiempo_equilibrio_borde = 0.0
	_tiempo_transicion_reposo = 0.0
	if is_instance_valid(modelo_vivo):
		modelo_vivo.rotation = _rotacion_inicial_modelo_vivo
		modelo_vivo.position.z = _pos_z_inicial_vivo
	ajustar_factor_escala_canon(factor_escala)

func salir_de_canon() -> void:
	en_canon = false
	_factor_escala_canon = 1.0
	offset_vertical_canon = 0.11
	_offset_vertical_canon = 0.11
	movimiento_bloqueado = false
	silueta_activa = true
	rotation.x = 0.0
	rotation.z = 0.0
	_offset_reposo_vivo = Vector3.ZERO
	_rot_x_reposo_vivo = 0.0
	_rot_z_reposo_vivo = 0.0
	_tiempo_equilibrio_borde = 0.0
	_tiempo_transicion_reposo = 0.0
	if is_instance_valid(modelo_vivo):
		modelo_vivo.rotation = _rotacion_inicial_modelo_vivo
		modelo_vivo.position.y = _pos_y_inicial_vivo
		modelo_vivo.position.z = _pos_z_inicial_vivo
		modelo_vivo.scale = Vector3(
			_escala_base_vivo.x * _signo_escala_vivo.x,
			_escala_base_vivo.y * _signo_escala_vivo.y,
			_escala_base_vivo.z * _signo_escala_vivo.z
		)

func ajustar_factor_escala_canon(factor: float) -> void:
	_factor_escala_canon = factor
	if is_instance_valid(modelo_vivo):
		var t_aplastamiento = clampf((1.0 - factor) / maxf(1.0 - 0.82, 0.001), 0.0, 1.0)
		# Tucking lateral ligero para que las manos se mantengan cómodamente dentro del cilindro
		var squash_x = lerpf(1.0, 0.92, t_aplastamiento)
		# Ligera compresión vertical
		var squash_y = lerpf(1.0, 0.90, t_aplastamiento)
		var squash_z = lerpf(1.0, 0.98, t_aplastamiento)
		# Descenso vertical para que los pies queden completamente ocultos dentro del cañón
		var offset_y = lerpf(0.0, offset_vertical_canon, t_aplastamiento)
		modelo_vivo.position.y = _pos_y_inicial_vivo - offset_y
		modelo_vivo.scale = Vector3(
			_escala_base_vivo.x * factor * squash_x * _signo_escala_vivo.x,
			_escala_base_vivo.y * factor * squash_y * _signo_escala_vivo.y,
			_escala_base_vivo.z * factor * squash_z * _signo_escala_vivo.z
		)

func _aplicar_material_cuerpo() -> void:
	if not is_instance_valid(modelo_vivo):
		return
	var mesh_cuerpo: MeshInstance3D = modelo_vivo.get_node_or_null("Esqueleto/Skeleton3D/Cubo_024")
	if not is_instance_valid(mesh_cuerpo):
		mesh_cuerpo = modelo_vivo.find_child("Cubo*", true, false)
	if is_instance_valid(mesh_cuerpo) and MAT_VIVO_CUERPO != null:
		mesh_cuerpo.set_surface_override_material(1, MAT_VIVO_CUERPO.duplicate())
