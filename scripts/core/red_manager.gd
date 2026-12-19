extends Node # Configurar como Autoload con nombre 'RedManager'

signal personajes_actualizados(peer_personajes: Dictionary)
signal ready_estados_actualizados(peer_listos: Dictionary)
signal modo_juego_actualizado(modo: String)
signal nivel_actualizado(index: int)
signal nombres_actualizados(peer_nombres: Dictionary)
signal sala_info_actualizada(nombre_sala: String, codigo_sala: String, es_privada: bool)
signal companero_desconectado(peer_id: int, nombre: String)
signal companero_reconectado(peer_id: int, nombre: String)
signal config_red_actualizada()
signal conexion_establecida()
signal conexion_perdida()
signal ping_actualizado(ms: int)
signal status_webrtc_changed(msg: String)
signal lan_server_found(ip: String, port: int, name: String)
signal lan_servers_updated(servers: Dictionary)
signal personaje_solo_cambiado(nuevo_personaje: String)
signal transicion_camara_iniciada(origen: String, destino: String, duracion: float)
signal transicion_camara_completada(nuevo_personaje: String)
signal reino_cambiado(es_fantasma: bool)
signal vista_reino_modo_cambiado(modo: String)

const PORT = 7000
const EOS_P2P_SOCKET_ID = "limbop2pv1"
const ONLINE_CONNECTION_TIMEOUT_SECONDS := 45.0
const ONLINE_DIRECT_ATTEMPT_TIMEOUT_SECONDS := 14.0
const LAN_CONNECTION_TIMEOUT_SECONDS := 12.0
const P2P_REQUEST_AUTHORIZATION_TIMEOUT_SECONDS := 12.0
const P2P_RELAY_COORDINATION_WAIT_SECONDS := 3.0
const OPCIONES_CFG_PATH := "user://opciones.cfg"
const CODIGO_SALA_ALFABETO := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const DURACION_TRANSICION_CAMARA := 0.65
const VISTA_REINO_AUTO := "auto"
const VISTA_REINO_VIVO := "vivo"
const VISTA_REINO_FANTASMA := "fantasma"
const ENTORNO_FANTASMA_RECURSO: Environment = preload("res://assets/materiales/entorno/entorno_fantasma.tres")
const CatalogoNiveles = preload("res://scripts/core/catalogo_niveles.gd")
const ChatVozManagerScript = preload("res://scripts/core/chat_voz_manager.gd")
const MAT_ARBOL_TRONCO: Material = preload("res://assets/materiales/entorno/m_arbol_tronco.tres")
const MAT_FOLLAJE_BASE: Material = preload("res://assets/materiales/entorno/m_follaje_base.tres")
const MAT_FOLLAJE_HOJAS: Material = preload("res://assets/materiales/entorno/m_follaje_hojas.tres")
const MAT_HOJAS_PARTICULA: Material = preload("res://assets/materiales/entorno/m_hojas_particula.tres")

var NIVELES: Array[String]:
	get:
		return CatalogoNiveles.obtener_rutas_todos_los_niveles()

var NIVELES_HISTORIA_COUNT: int:
	get:
		return CatalogoNiveles.total_niveles_historia()

var jugador_vivo: CharacterBase
var fantasma: CharacterBase
var chat_voz: Node = null

# Estado del Lobby y Modo Un Jugador
var peer_personajes: Dictionary = {}  # {peer_id: "jugador" | "fantasma" | ""}
var peer_listos: Dictionary = {}      # {peer_id: listo}
var peer_nombres: Dictionary = {}     # {peer_id: String}
var peer_puids: Dictionary = {}       # {peer_id: String}
var modo_juego: String = "historia"    # "historia" | "libre"
var nivel_actual_index: int = 0

var nombre_jugador_local: String = ""
var nombre_sala_actual: String = ""
var codigo_sala_actual: String = ""
var sala_es_privada: bool = false
var ruta_conexion_actual: String = ""
var sync_rate_hz: int = 20
var mostrar_ping_hud: bool = true
var relay_mode_preferido: int = 1
var eos_verbose_logs_preferido: bool = false
var _usando_fallback_relay_temporal: bool = false

var es_un_jugador: bool = false
var personaje_activo_solo: String = "jugador" # "jugador" | "fantasma"
var reino_espiritual_activo: bool = false
var vista_reino_modo: String = VISTA_REINO_AUTO # "auto" | "vivo" | "fantasma"
var _siguiente_vista_ciclo_pendiente: String = ""
var transicion_en_progreso: bool = false
var _paso_mitad_transicion: bool = false
var _camara_transicion: Camera3D = null
var _tween_transicion: Tween = null

var _nivel_objetivo_red: String = ""
var _forzar_recarga_nivel_red: bool = false
var _carga_nivel_en_curso_path: String = ""
var _peers_confirmaron_carga: Dictionary = {}
var _timer_resync_carga: float = 0.0
var _intentos_resync_carga: int = 0
var _avanzando_nivel: bool = false
var _barrera_activa: bool = false
var _barrera_path: String = ""
var _barrera_timeout: float = 0.0
var _yo_listo_barrera: bool = false
var _peers_escena_lista: Dictionary = {}

func _es_fantasma_controlado_local() -> bool:
	if es_un_jugador:
		return personaje_activo_solo == "fantasma"
	var mi_id := get_mi_peer_id()
	if peer_personajes.has(mi_id):
		return peer_personajes[mi_id] == "fantasma"
	return false

func _es_personaje_fantasma(personaje: Node) -> bool:
	if not is_instance_valid(personaje):
		return _es_fantasma_controlado_local()
	return personaje.is_in_group("fantasmas") or personaje.name.to_lower().contains("fantasma")

func tiene_vista_reino_fija() -> bool:
	return vista_reino_modo != VISTA_REINO_AUTO

func calcular_reino_espiritual_visual(es_fantasma_controlado: bool) -> bool:
	match vista_reino_modo:
		VISTA_REINO_FANTASMA:
			return true
		VISTA_REINO_VIVO:
			return false
		_:
			return es_fantasma_controlado

func es_reino_espiritual_activo() -> bool:
	if vista_reino_modo == VISTA_REINO_FANTASMA:
		return true
	if vista_reino_modo == VISTA_REINO_VIVO:
		return false
	if es_un_jugador:
		return reino_espiritual_activo
	var mi_id := get_mi_peer_id()
	if peer_personajes.has(mi_id):
		return peer_personajes[mi_id] == "fantasma"
	return false

func obtener_entorno_visual_actual(personaje_ref: Node = null) -> Environment:
	var es_fant_visual := calcular_reino_espiritual_visual(_es_personaje_fantasma(personaje_ref))
	return ENTORNO_FANTASMA_RECURSO if es_fant_visual else null

func obtener_cull_mask_visual_actual(personaje_ref: Node = null) -> int:
	var es_fant_visual := calcular_reino_espiritual_visual(_es_personaje_fantasma(personaje_ref))
	return (1048575 & ~(1 << 1)) if es_fant_visual else (1048575 & ~(1 << 2))

func configurar_camara_segun_vista(cam: Camera3D, personaje_ref: Node = null) -> void:
	if not is_instance_valid(cam):
		return
	cam.environment = obtener_entorno_visual_actual(personaje_ref)
	cam.cull_mask = obtener_cull_mask_visual_actual(personaje_ref)

func aplicar_vista_reino_visual() -> void:
	var es_fant_visual := calcular_reino_espiritual_visual(_es_fantasma_controlado_local())
	reino_espiritual_activo = es_fant_visual

	if transicion_en_progreso and is_instance_valid(_camara_transicion) and _camara_transicion.current:
		var origen_trans := jugador_vivo if personaje_activo_solo == "jugador" else fantasma
		var destino_trans := fantasma if personaje_activo_solo == "jugador" else jugador_vivo
		configurar_camara_segun_vista(_camara_transicion, destino_trans if _paso_mitad_transicion else origen_trans)
	else:
		if is_instance_valid(jugador_vivo):
			configurar_camara_segun_vista(jugador_vivo.obtener_camara(), jugador_vivo)
		if is_instance_valid(fantasma):
			configurar_camara_segun_vista(fantasma.obtener_camara(), fantasma)
		if (not is_instance_valid(jugador_vivo) or not jugador_vivo.es_activo()) and (not is_instance_valid(fantasma) or not fantasma.es_activo()):
			var vp := get_viewport() if is_inside_tree() else null
			var cam_vp := vp.get_camera_3d() if vp else null
			if is_instance_valid(cam_vp) and cam_vp.name != "CamaraModoFoto":
				configurar_camara_segun_vista(cam_vp, null)

	reino_cambiado.emit(es_fant_visual)

func establecer_vista_reino_modo(nuevo_modo: String, limpiar_pendiente: bool = true) -> void:
	var modo_normalizado := nuevo_modo.strip_edges().to_lower()
	if modo_normalizado not in [VISTA_REINO_AUTO, VISTA_REINO_VIVO, VISTA_REINO_FANTASMA]:
		modo_normalizado = VISTA_REINO_AUTO
	if limpiar_pendiente:
		_siguiente_vista_ciclo_pendiente = ""
	vista_reino_modo = modo_normalizado
	aplicar_vista_reino_visual()
	vista_reino_modo_cambiado.emit(vista_reino_modo)
	print("[RedManager] Vista visual del escenario: ", vista_reino_modo)

func alternar_vista_reino_independiente() -> String:
	if vista_reino_modo == VISTA_REINO_AUTO:
		var es_fant_actual := _es_fantasma_controlado_local()
		var vista_actual := VISTA_REINO_FANTASMA if es_fant_actual else VISTA_REINO_VIVO
		var otra_vista := VISTA_REINO_VIVO if es_fant_actual else VISTA_REINO_FANTASMA
		_siguiente_vista_ciclo_pendiente = otra_vista
		establecer_vista_reino_modo(vista_actual, false)
	elif not _siguiente_vista_ciclo_pendiente.is_empty():
		var siguiente := _siguiente_vista_ciclo_pendiente
		_siguiente_vista_ciclo_pendiente = ""
		establecer_vista_reino_modo(siguiente, false)
	else:
		establecer_vista_reino_modo(VISTA_REINO_AUTO, true)
	return vista_reino_modo

func restablecer_vista_reino_automatica() -> void:
	if vista_reino_modo == VISTA_REINO_AUTO and _siguiente_vista_ciclo_pendiente.is_empty():
		return
	establecer_vista_reino_modo(VISTA_REINO_AUTO, true)

func obtener_etiqueta_vista_reino() -> String:
	match vista_reino_modo:
		VISTA_REINO_VIVO:
			return "FIJA: VIVO (Colores mundo vivo)"
		VISTA_REINO_FANTASMA:
			return "FIJA: FANTASMA (Colores espectrales)"
		_:
			return "AUTOMÁTICA (Según personaje)"

var ultima_conexion_ip: String = ""
var ultimo_personaje: String = ""
var ultimo_nivel_path: String = ""
var es_host_previo: bool = false
var puede_reconectarse: bool = false
var es_lan_previo: bool = false
var _manejando_fallo_conexion := false

var _timer_conexion: Timer

var _conectando: bool = false
var _tiempo_conexion: int = 0

var mi_sala_actual: String = ""
var mi_peer_id: int = 1
var ip_publica: String = ""
var upnp_active: bool = false

func get_mi_peer_id() -> int:
	if is_inside_tree() and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		var uid := multiplayer.get_unique_id()
		if uid > 0:
			mi_peer_id = uid
	return mi_peer_id

var iniciar_directo_p2p: bool = false
var p2p_modo_inicial: String = "historia"
var p2p_nivel_inicial: int = 0
var p2p_personaje_elegido: String = ""

var last_ping_time: int = 0
var current_ping_ms: int = -1
var current_jitter_ms: int = 0
var _ping_pendiente: bool = false
var _pings_perdidos: int = 0
var ping_timer: Timer = null
var lan_servers_discovered: Dictionary = {} 

var eos_peer # EOSGMultiplayerPeer o ENetMultiplayerPeer en fallback

func _crear_interfaz_ping():
	ping_timer = Timer.new()
	ping_timer.wait_time = 1.0
	ping_timer.autostart = true
	ping_timer.timeout.connect(_on_ping_timer)
	add_child(ping_timer)

func _on_ping_timer():
	var tiene_peer_red := multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not tiene_peer_red or multiplayer.get_peers().is_empty():
		_ping_pendiente = false
		_pings_perdidos = 0
		current_jitter_ms = 0
		if current_ping_ms != -1:
			current_ping_ms = -1
			ping_actualizado.emit(-1)
		return

	if _ping_pendiente:
		_pings_perdidos += 1
		if _pings_perdidos >= 3:
			current_ping_ms = 999
			ping_actualizado.emit(current_ping_ms)

	var target_id = multiplayer.get_peers()[0]
	last_ping_time = Time.get_ticks_msec()
	_ping_pendiente = true
	rpc_id(target_id, "_rpc_ping_request")
	_tick_eos_inmediato()

@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping_request():
	var sender = multiplayer.get_remote_sender_id()
	rpc_id(sender, "_rpc_ping_response")
	_tick_eos_inmediato()

@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping_response():
	_ping_pendiente = false
	_pings_perdidos = 0
	var rtt := maxi(0, Time.get_ticks_msec() - last_ping_time)
	if current_ping_ms < 0 or current_ping_ms >= 999:
		current_ping_ms = rtt
		current_jitter_ms = 0
	else:
		current_jitter_ms = absi(rtt - current_ping_ms)
		current_ping_ms = int(round(lerpf(float(current_ping_ms), float(rtt), 0.35)))
	ping_actualizado.emit(current_ping_ms)


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	cargar_config_red()
	_crear_interfaz_ping()

	chat_voz = ChatVozManagerScript.new()
	chat_voz.name = "ChatVozManager"
	add_child(chat_voz)
	
	var lan = LanDiscovery.new()
	lan.name = "LanDiscovery"
	add_child(lan)
	lan.servidor_encontrado.connect(func(ip, port, server_name):
		lan_servers_discovered = lan.servidores_descubiertos.duplicate()
		lan_server_found.emit(ip, port, server_name)
	)
	lan.servidores_actualizados.connect(func(servidores: Dictionary):
		lan_servers_discovered = servidores.duplicate()
		lan_servers_updated.emit(lan_servers_discovered)
	)
	
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		
	_timer_conexion = Timer.new()
	_timer_conexion.one_shot = true
	_timer_conexion.wait_time = ONLINE_CONNECTION_TIMEOUT_SECONDS
	_timer_conexion.timeout.connect(_on_timeout_conexion)
	add_child(_timer_conexion)
	
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	
	# Pre-instanciar la cámara de transición persistente para evitar pausas de instanciación en runtime
	if not is_instance_valid(_camara_transicion):
		_camara_transicion = Camera3D.new()
		_camara_transicion.name = "CamaraTransicionSuave"
		_camara_transicion.top_level = true
		_camara_transicion.current = false
		_camara_transicion.cull_mask = 1048575 & ~(1 << 2)
		add_child(_camara_transicion)

	if not reino_cambiado.is_connected(_actualizar_materiales_arboles):
		reino_cambiado.connect(_actualizar_materiales_arboles)
	_actualizar_materiales_arboles(es_reino_espiritual_activo())


func _actualizar_materiales_arboles(es_fantasma: bool) -> void:
	var factor: float = 1.0 if es_fantasma else 0.0
	for mat in [MAT_ARBOL_TRONCO, MAT_FOLLAJE_BASE, MAT_FOLLAJE_HOJAS, MAT_HOJAS_PARTICULA]:
		if is_instance_valid(mat) and mat is ShaderMaterial:
			mat.set_shader_parameter("factor_fantasma", factor)

func _puede_procesar_input_juego_solo() -> bool:
	if not is_inside_tree():
		return false
	var tree := get_tree()
	if not tree or tree.paused or not tree.current_scene:
		return false
	if tree.current_scene.name == "MenuInicio" or tree.current_scene.name.to_lower().contains("menu"):
		return false
	if tree.current_scene.has_node("CanvasResultados") or tree.current_scene.has_node("PantallaResultados"):
		return false
	if tree.current_scene is NivelBase and tree.current_scene.intro_en_curso:
		return false
	var score_mgr := tree.root.get_node_or_null("ScoreManager") if tree.root else null
	if is_instance_valid(score_mgr) and not score_mgr.cronometro_activo and score_mgr.tiempo_transcurrido > 0.0:
		return false
	for ui in tree.get_nodes_in_group("ui_tactil"):
		if is_instance_valid(ui) and ui.has_method("esta_bloqueado_para_juego") and ui.esta_bloqueado_para_juego():
			return false
	return true

func _boton_libre_para_vista_reino(boton: JoyButton) -> bool:
	var tree := get_tree() if is_inside_tree() else null
	if tree and tree.root and tree.root.has_node("GamepadManager"):
		var gm := tree.root.get_node("GamepadManager")
		if gm.get("mapeos_actuales") is Dictionary:
			for id_act in gm.mapeos_actuales.keys():
				if str(id_act) == "alternar_vista_reino":
					continue
				var data = gm.mapeos_actuales[id_act]
				if data is Dictionary and data.get("tipo") == "button" and int(data.get("indice", -1)) == int(boton):
					return false
			var map_vista = gm.mapeos_actuales.get("alternar_vista_reino", {})
			if map_vista is Dictionary and (map_vista.get("tipo") != "button" or int(map_vista.get("indice", -1)) != int(boton)):
				return false
	return true

func _es_evento_alternar_vista_reino(event: InputEvent) -> bool:
	if InputMap.has_action("alternar_vista_reino") and event.is_action_pressed("alternar_vista_reino"):
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_RIGHT_STICK:
		return _boton_libre_para_vista_reino(JOY_BUTTON_RIGHT_STICK)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		return not InputMap.has_action("alternar_vista_reino")
	return false

func _input(event: InputEvent) -> void:
	var vp := get_viewport() if is_inside_tree() else null
	if is_instance_valid(vp):
		var foco := vp.gui_get_focus_owner()
		if foco is LineEdit or foco is TextEdit:
			return
	var es_offline = (multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if es_un_jugador or es_offline:
		if (event.is_action_pressed("cambiar_personaje") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_TAB or event.keycode == KEY_C or event.keycode == KEY_T))) and _puede_procesar_input_juego_solo():
			if not transicion_en_progreso:
				alternar_personaje_un_jugador()
			get_viewport().set_input_as_handled()
		elif _es_evento_alternar_vista_reino(event) and _puede_procesar_input_juego_solo():
			alternar_vista_reino_independiente()
			var tree_notif := get_tree() if is_inside_tree() else null
			var cam_mgr_notif := tree_notif.root.get_node_or_null("CamaraConfigManager") if (tree_notif and tree_notif.root) else null
			if is_instance_valid(cam_mgr_notif) and cam_mgr_notif.has_method("mostrar_notificacion_camara"):
				cam_mgr_notif.mostrar_notificacion_camara("🎨 Vista del Escenario: " + obtener_etiqueta_vista_reino())
			get_viewport().set_input_as_handled()

func _es_sesion_online_activa() -> bool:
	return not es_un_jugador and multiplayer.has_multiplayer_peer() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not multiplayer.get_peers().is_empty()

func _liberar_barrera_nivel() -> void:
	var habia_barrera := _barrera_activa
	_barrera_activa = false
	_barrera_path = ""
	_yo_listo_barrera = false
	_peers_escena_lista.clear()
	var tree := get_tree()
	if tree:
		var tm := tree.root.get_node_or_null("TransitionManager")
		var tenia_retencion := is_instance_valid(tm) and bool(tm.get("retener_transicion"))
		if habia_barrera:
			tree.paused = false
		if (habia_barrera or tenia_retencion) and is_instance_valid(tm) and tm.has_method("liberar_transicion"):
			tm.liberar_transicion()

@rpc("authority", "call_remote", "reliable")
func rpc_liberar_barrera_nivel(path: String) -> void:
	if _barrera_activa and (_barrera_path == path or _barrera_path.is_empty()):
		_liberar_barrera_nivel()

func _procesar_barrera_nivel(delta: float) -> void:
	if not _barrera_activa:
		return
	_barrera_timeout -= delta
	if not _es_sesion_online_activa():
		_liberar_barrera_nivel()
		return
	if not multiplayer.is_server():
		if _barrera_timeout <= 0.0:
			_liberar_barrera_nivel()
		return
	if not _yo_listo_barrera:
		if _barrera_timeout <= 0.0:
			_liberar_barrera_nivel()
		return
	var todos := true
	for pid in multiplayer.get_peers():
		if str(_peers_escena_lista.get(pid, "")) != _barrera_path:
			todos = false
			break
	if todos or _barrera_timeout <= 0.0:
		var p := _barrera_path
		rpc_liberar_barrera_nivel.rpc(p)
		_tick_eos_inmediato()
		_liberar_barrera_nivel()

func _process(delta: float) -> void:
	_procesar_barrera_nivel(delta)
	if _nivel_objetivo_red.is_empty():
		return
	if es_un_jugador or not multiplayer.has_multiplayer_peer() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_nivel_objetivo_red = ""
		return
	if not multiplayer.is_server():
		return

	var peers := multiplayer.get_peers()
	if peers.is_empty():
		_nivel_objetivo_red = ""
		return

	var faltantes: Array[int] = []
	for pid in peers:
		if str(_peers_confirmaron_carga.get(pid, "")) != _nivel_objetivo_red:
			faltantes.append(pid)

	if faltantes.is_empty():
		_nivel_objetivo_red = ""
		return

	_timer_resync_carga -= delta
	if _timer_resync_carga <= 0.0:
		if _intentos_resync_carga >= 5:
			_nivel_objetivo_red = ""
			return
		_intentos_resync_carga += 1
		_timer_resync_carga = 2.5
		for pid in faltantes:
			print("[RedManager] Reenviando carga de nivel a peer ", pid, " (intento ", _intentos_resync_carga, "): ", _nivel_objetivo_red)
			rpc_cargar_nivel.rpc_id(pid, _nivel_objetivo_red, _forzar_recarga_nivel_red)
		_tick_eos_inmediato()


func _physics_process(_delta: float) -> void:
	_tick_eos_inmediato()


func _tick_eos_inmediato() -> void:
	if not es_lan_previo and eos_peer != null and Engine.has_singleton("IEOS"):
		var ieos: Object = Engine.get_singleton("IEOS")
		if ieos != null and ieos.has_method("tick"):
			ieos.tick()


func _obtener_relay_control_actual() -> int:
	var hp2p := get_tree().root.get_node_or_null("HP2P") if is_inside_tree() else null
	if is_instance_valid(hp2p) and hp2p.has_method("get_relay_control"):
		var rc: Variant = hp2p.get_relay_control()
		if typeof(rc) == TYPE_DICTIONARY:
			return int(rc.get("relay_control", relay_mode_preferido))
		if typeof(rc) == TYPE_INT:
			return int(rc)
	return relay_mode_preferido


func cargar_config_red() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(OPCIONES_CFG_PATH)
	if err == OK:
		nombre_jugador_local = str(cfg.get_value("red", "nombre_jugador", "")).strip_edges()
		relay_mode_preferido = int(cfg.get_value("red", "relay_mode", 1))
		sync_rate_hz = int(cfg.get_value("red", "sync_rate_hz", 20))
		mostrar_ping_hud = bool(cfg.get_value("red", "mostrar_ping_hud", true))
		eos_verbose_logs_preferido = bool(cfg.get_value("red", "eos_verbose_logs", false))
	if nombre_jugador_local.is_empty():
		nombre_jugador_local = "Jugador_%03d" % randi_range(100, 999)
		guardar_config_red()
	if relay_mode_preferido not in [1, 2]:
		relay_mode_preferido = 1
	if sync_rate_hz not in [15, 20, 30]:
		sync_rate_hz = 20


func guardar_config_red() -> void:
	var cfg := ConfigFile.new()
	var _err := cfg.load(OPCIONES_CFG_PATH)
	cfg.set_value("red", "nombre_jugador", nombre_jugador_local)
	cfg.set_value("red", "relay_mode", relay_mode_preferido)
	cfg.set_value("red", "sync_rate_hz", sync_rate_hz)
	cfg.set_value("red", "mostrar_ping_hud", mostrar_ping_hud)
	cfg.set_value("red", "eos_verbose_logs", eos_verbose_logs_preferido)
	cfg.save(OPCIONES_CFG_PATH)
	config_red_actualizada.emit()


func obtener_intervalo_sincronizacion() -> float:
	return 1.0 / float(clampi(sync_rate_hz, 10, 60))


func generar_codigo_sala(longitud: int = 5) -> String:
	var code := ""
	for _i in range(longitud):
		var idx := randi() % CODIGO_SALA_ALFABETO.length()
		code += CODIGO_SALA_ALFABETO[idx]
	return code


func obtener_nombre_peer(peer_id: int) -> String:
	if peer_nombres.has(peer_id) and not str(peer_nombres[peer_id]).is_empty():
		return str(peer_nombres[peer_id])
	return "Tú" if peer_id == get_mi_peer_id() else "Compañero"


func obtener_puid_companero() -> String:
	var mi_id := get_mi_peer_id()
	for pid in peer_puids.keys():
		if int(pid) != mi_id and not str(peer_puids[pid]).is_empty():
			return str(peer_puids[pid])
	return ""


func obtener_nombre_companero() -> String:
	var mi_id := get_mi_peer_id()
	for pid in peer_nombres.keys():
		if int(pid) != mi_id and not str(peer_nombres[pid]).is_empty():
			return str(peer_nombres[pid])
	return ""

func buscar_personajes_en_escena() -> void:
	var tree = get_tree()
	if not tree: return
	for node in tree.get_nodes_in_group("jugadores"):
		if node is CharacterBase:
			if node.is_in_group("fantasmas") or node.name.to_lower().contains("fantasma"):
				fantasma = node
			else:
				jugador_vivo = node
	for node in tree.get_nodes_in_group("vivos"):
		if node is CharacterBase:
			jugador_vivo = node
	for node in tree.get_nodes_in_group("fantasmas"):
		if node is CharacterBase:
			fantasma = node

func registrar_jugador(p: CharacterBase):
	if p.is_in_group("fantasmas") or p.name.to_lower().contains("fantasma"): 
		fantasma = p
	else:
		jugador_vivo = p
	
	_intentar_asignar_autoridades()

func _intentar_asignar_autoridades(preservar_rotacion: bool = false):
	if not is_instance_valid(jugador_vivo) or not is_instance_valid(fantasma):
		buscar_personajes_en_escena()
	if not is_instance_valid(jugador_vivo) or not is_instance_valid(fantasma):
		return
	
	var sync_vivo = jugador_vivo.get_node_or_null("MultiplayerSynchronizer")
	var sync_fant = fantasma.get_node_or_null("MultiplayerSynchronizer")
	
	var es_offline = (multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if es_un_jugador or es_offline:
		es_un_jugador = true
		var es_jugador_activo = (personaje_activo_solo == "jugador")
		var auth_vivo = 1 if es_jugador_activo else 9999
		var auth_fant = 1 if not es_jugador_activo else 9999
		
		jugador_vivo.set_multiplayer_authority(auth_vivo)
		fantasma.set_multiplayer_authority(auth_fant)
		
		if not es_jugador_activo:
			jugador_vivo.sync_position = jugador_vivo.global_position
			jugador_vivo.sync_rotation = jugador_vivo.rotation
		else:
			fantasma.sync_position = fantasma.global_position
			fantasma.sync_rotation = fantasma.rotation
			
		if sync_vivo: sync_vivo.set_multiplayer_authority(auth_vivo)
		if sync_fant: sync_fant.set_multiplayer_authority(auth_fant)
		
		jugador_vivo.actualizar_visibilidad_local(preservar_rotacion)
		fantasma.actualizar_visibilidad_local(preservar_rotacion)
		_actualizar_interfaz_local()
		reino_espiritual_activo = calcular_reino_espiritual_visual(not es_jugador_activo)
		reino_cambiado.emit(reino_espiritual_activo)
		personaje_solo_cambiado.emit(personaje_activo_solo)
		print("[RedManager] Modo Un Jugador - Controlando: ", personaje_activo_solo)
		return
		
	var id_jugador = 1
	var id_fantasma = 1
	
	for peer_id in peer_personajes:
		if peer_personajes[peer_id] == "jugador":
			id_jugador = peer_id
		elif peer_personajes[peer_id] == "fantasma":
			id_fantasma = peer_id
			
	jugador_vivo.set_multiplayer_authority(id_jugador)
	fantasma.set_multiplayer_authority(id_fantasma)

	if sync_vivo:
		sync_vivo.set_multiplayer_authority(id_jugador)
		
	if sync_fant:
		sync_fant.set_multiplayer_authority(id_fantasma)

	for hab_nombre in ["HabilidadAura", "HabilidadPosesion"]:
		var hab_node := fantasma.get_node_or_null(hab_nombre)
		if is_instance_valid(hab_node):
			hab_node.set_multiplayer_authority(id_fantasma)
	
	jugador_vivo.actualizar_visibilidad_local()
	fantasma.actualizar_visibilidad_local()
	_actualizar_interfaz_local()
	reino_espiritual_activo = calcular_reino_espiritual_visual(_es_fantasma_controlado_local())
	reino_cambiado.emit(reino_espiritual_activo)
	
	print("[RedManager] Autoridades asignadas - Jugador: ", id_jugador, ", Fantasma: ", id_fantasma)


func _actualizar_interfaz_local():
	var escena_actual = get_tree().current_scene
	if not escena_actual:
		return

	var controles = escena_actual.get_node_or_null("Controles_Tactiles")
	if not controles:
		var nodos_ui = get_tree().get_nodes_in_group("ui_tactil")
		if nodos_ui.size() > 0:
			controles = nodos_ui[0]

	if not controles or not controles.has_method("configurar_personaje_local"):
		return

	if es_un_jugador:
		if personaje_activo_solo == "fantasma" and is_instance_valid(fantasma):
			controles.configurar_personaje_local(fantasma)
		elif is_instance_valid(jugador_vivo):
			controles.configurar_personaje_local(jugador_vivo)
		return

	if jugador_vivo and jugador_vivo.is_multiplayer_authority():
		controles.configurar_personaje_local(jugador_vivo)
	elif fantasma and fantasma.is_multiplayer_authority():
		controles.configurar_personaje_local(fantasma)

# --- CREAR Y UNIRSE P2P (EOS) ---

func get_eos_p2p_socket_id() -> String:
	return EOS_P2P_SOCKET_ID


func _esperar_eos_para_online() -> bool:
	var eos_manager = get_tree().root.get_node_or_null("EosManager")
	if not eos_manager or not eos_manager.has_method("esperar_login_async"):
		status_webrtc_changed.emit("EOS no está disponible en esta compilación.")
		return false

	status_webrtc_changed.emit("Iniciando sesión en EOS...")
	if not (await eos_manager.esperar_login_async()):
		status_webrtc_changed.emit("EOS no pudo iniciar sesión. Revisa el log de conexión.")
		return false
	return true


func _conectar_eventos_peer_eos(peer) -> void:
	# El plugin EOSG auto-acepta conexiones por defecto. Dejamos este
	# comportamiento activo para evitar condiciones de carrera con callbacks
	# manuales que producían ClosedRemotely en pruebas anteriores.
	peer.peer_connection_established.connect(_on_eos_peer_connection_established)
	peer.peer_connection_interrupted.connect(_on_eos_peer_connection_interrupted)
	peer.peer_connection_closed.connect(_on_eos_peer_connection_closed)


func crear_partida(es_lan: bool = false) -> bool:
	await desconectar(true)
	mi_peer_id = 1
	es_lan_previo = es_lan
	_manejando_fallo_conexion = false

	if not es_lan:
		if not await _esperar_eos_para_online():
			return false
		if not ClassDB.class_exists("EOSGMultiplayerPeer"):
			status_webrtc_changed.emit("El transporte EOS P2P no está incluido en esta compilación.")
			return false

	var relay_actual: int = _obtener_relay_control_actual()
	var relay_str: String = "ForceRelays" if relay_actual == 2 else "AllowRelays"
	
	if not es_lan:
		# El relay está en AllowRelays (por defecto) o ForceRelays si se alternó en la UI.
		eos_peer = ClassDB.instantiate("EOSGMultiplayerPeer")
		var eos_error = eos_peer.create_server(EOS_P2P_SOCKET_ID)
		if eos_error != OK:
			print("[RedManager ERROR] Error al crear servidor EOS P2P. Código de error de Godot: ", eos_error)
			status_webrtc_changed.emit("No se pudo abrir el servidor EOS P2P.")
			eos_peer = null
			return false
		_conectar_eventos_peer_eos(eos_peer)
		var eos_m = get_tree().root.get_node_or_null("EosManager")
		if eos_m and eos_m.has_method("log_diagnostic"):
			eos_m.log_diagnostic("[RedManager] Servidor EOS P2P creado (" + relay_str + "). Socket: " + EOS_P2P_SOCKET_ID)
		else:
			print("[RedManager] Servidor EOS P2P creado (" + relay_str + "). Socket: ", EOS_P2P_SOCKET_ID)
		ruta_conexion_actual = "EOS Relay" if relay_str == "ForceRelays" else "EOS P2P"
	else:
		print("[RedManager] Creando servidor ENet para LAN.")
		eos_peer = ENetMultiplayerPeer.new()
		var lan_error = eos_peer.create_server(PORT, 2)
		if lan_error != OK:
			print("[RedManager ERROR] Error al crear servidor LAN: ", lan_error)
			status_webrtc_changed.emit("No se pudo abrir el servidor LAN.")
			eos_peer = null
			return false
		if eos_peer.host != null:
			eos_peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
		ruta_conexion_actual = "LAN"
		if nombre_sala_actual.is_empty():
			nombre_sala_actual = "Sala de " + nombre_jugador_local
		iniciar_lan_broadcaster()

	multiplayer.multiplayer_peer = eos_peer
	peer_personajes.clear()
	peer_listos.clear()
	peer_nombres.clear()
	peer_puids.clear()
	modo_juego = "historia"
	nivel_actual_index = 0
	es_host_previo = true
	ultima_conexion_ip = "eos_host" if not es_lan else get_local_ip()
	peer_personajes[1] = ""
	peer_listos[1] = false
	var eos_host := get_tree().root.get_node_or_null("EosManager")
	var mi_puid := str(eos_host.local_product_user_id) if (is_instance_valid(eos_host) and "local_product_user_id" in eos_host) else ""
	peer_nombres[1] = nombre_jugador_local
	peer_puids[1] = mi_puid
	conexion_establecida.emit()
	if is_instance_valid(chat_voz):
		chat_voz.actualizar_estado_conexion()
	status_webrtc_changed.emit("Servidor listo. Esperando al jugador...")

	if iniciar_directo_p2p:
		await get_tree().process_frame
		rpc_seleccionar_personaje.rpc(p2p_personaje_elegido)
	return true


func unirse_a_partida(host_puid_or_ip: String, es_lan: bool = false, _es_reintento: bool = false) -> bool:
	if host_puid_or_ip.strip_edges().is_empty():
		status_webrtc_changed.emit("No se recibió la dirección del host.")
		return false
	if not es_lan and not await _esperar_eos_para_online():
		return false
	if not es_lan and not ClassDB.class_exists("EOSGMultiplayerPeer"):
		status_webrtc_changed.emit("El transporte EOS P2P no está incluido en esta compilación.")
		return false

	# Conservamos el lobby durante un reintento: el host nos autoriza porque ya somos miembros.
	await desconectar(false)
	es_host_previo = false
	ultima_conexion_ip = host_puid_or_ip.strip_edges()
	mi_peer_id = randi_range(1000, 90999)
	es_lan_previo = es_lan
	_manejando_fallo_conexion = false
	if not _es_reintento:
		_usando_fallback_relay_temporal = false

	var relay_actual: int = _obtener_relay_control_actual()
	var relay_str: String = "ForceRelays" if relay_actual == 2 else "AllowRelays"
	
	if not es_lan:
		# El relay está en AllowRelays (por defecto) o ForceRelays si se alternó en la UI.
		eos_peer = ClassDB.instantiate("EOSGMultiplayerPeer")
		var eos_error = eos_peer.create_client(EOS_P2P_SOCKET_ID, ultima_conexion_ip)
		if eos_error != OK:
			print("[RedManager ERROR] Error al iniciar cliente EOS P2P. Código de error de Godot: ", eos_error)
			status_webrtc_changed.emit("No se pudo iniciar el cliente EOS P2P.")
			eos_peer = null
			return false
		_conectar_eventos_peer_eos(eos_peer)
		var eos_m = get_tree().root.get_node_or_null("EosManager")
		if eos_m and eos_m.has_method("log_diagnostic"):
			eos_m.log_diagnostic("[RedManager] Cliente EOS P2P iniciado (" + relay_str + "). Host PUID: " + _id_puid_corto(ultima_conexion_ip))
		else:
			print("[RedManager] Cliente EOS P2P iniciado (" + relay_str + "). Host PUID: ", _id_puid_corto(ultima_conexion_ip))
		ruta_conexion_actual = "EOS Relay" if relay_str == "ForceRelays" else "EOS P2P"
	else:
		eos_peer = ENetMultiplayerPeer.new()
		var lan_error = eos_peer.create_client(ultima_conexion_ip, PORT)
		if lan_error != OK:
			print("[RedManager ERROR] Error al iniciar cliente LAN: ", lan_error)
			status_webrtc_changed.emit("No se pudo iniciar el cliente LAN.")
			eos_peer = null
			return false
		if eos_peer.host != null:
			eos_peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
		ruta_conexion_actual = "LAN"

	multiplayer.multiplayer_peer = eos_peer
	_conectando = true
	_tiempo_conexion = 0
	if es_lan:
		_timer_conexion.wait_time = LAN_CONNECTION_TIMEOUT_SECONDS
	elif relay_actual == 1 and not _es_reintento:
		_timer_conexion.wait_time = ONLINE_DIRECT_ATTEMPT_TIMEOUT_SECONDS
	else:
		_timer_conexion.wait_time = ONLINE_CONNECTION_TIMEOUT_SECONDS
	_timer_conexion.start()
	_actualizar_ui_conexion_loop()
	return true

func _actualizar_ui_conexion_loop():
	while _conectando and is_inside_tree():
		if es_lan_previo:
			status_webrtc_changed.emit("Estableciendo conexión (LAN)... " + str(_tiempo_conexion) + "s")
		else:
			status_webrtc_changed.emit("Estableciendo conexión P2P (EOS)... " + str(_tiempo_conexion) + "s")
		
		await get_tree().create_timer(1.0).timeout
		_tiempo_conexion += 1

func reconectar_a_partida():
	if ultima_conexion_ip.is_empty():
		return
	if es_host_previo:
		crear_partida(es_lan_previo)
	else:
		unirse_a_partida(ultima_conexion_ip, es_lan_previo)

func desconectar(leave_lobby = true, limpiar_reconexion: bool = false):
	print("[RedManager] Desconectando red...")
	if _tween_transicion and _tween_transicion.is_running():
		_tween_transicion.kill()
		_tween_transicion = null
	if is_instance_valid(_camara_transicion):
		_camara_transicion.current = false
		_camara_transicion.environment = null
	transicion_en_progreso = false

	es_un_jugador = false
	personaje_activo_solo = "jugador"
	reino_espiritual_activo = false
	_actualizar_materiales_arboles(false)
	vista_reino_modo = VISTA_REINO_AUTO
	_siguiente_vista_ciclo_pendiente = ""
	_nivel_objetivo_red = ""
	_carga_nivel_en_curso_path = ""
	_peers_confirmaron_carga.clear()
	_avanzando_nivel = false
	_liberar_barrera_nivel()
	vista_reino_modo_cambiado.emit(vista_reino_modo)
	_conectando = false
	_ping_pendiente = false
	_pings_perdidos = 0
	current_ping_ms = -1
	current_jitter_ms = 0
	_timer_conexion.stop()
	detener_lan_broadcaster()
	detener_lan_listener()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	
	if leave_lobby:
		var EosManager = get_tree().root.get_node_or_null("EosManager")
		if is_instance_valid(EosManager) and EosManager.has_method("leave_current_lobby"):
			await EosManager.leave_current_lobby()
	
	eos_peer = null
	peer_personajes.clear()
	peer_listos.clear()
	peer_nombres.clear()
	peer_puids.clear()
	nombre_sala_actual = ""
	codigo_sala_actual = ""
	sala_es_privada = false
	ruta_conexion_actual = ""
	if limpiar_reconexion:
		puede_reconectarse = false
	if _usando_fallback_relay_temporal:
		_usando_fallback_relay_temporal = false
		var eos_m_rest := get_tree().root.get_node_or_null("EosManager") if is_inside_tree() else null
		if is_instance_valid(eos_m_rest) and eos_m_rest.has_method("set_relay_mode"):
			eos_m_rest.set_relay_mode(relay_mode_preferido)
	if is_instance_valid(chat_voz):
		chat_voz.detener_y_limpiar()

func iniciar_un_jugador(nivel_idx: int = 0, personaje_inicial: String = "jugador") -> void:
	await desconectar(true)
	es_un_jugador = true
	personaje_activo_solo = personaje_inicial
	peer_personajes = {1: personaje_inicial}
	peer_listos = {1: true}
	mi_peer_id = 1
	modo_juego = "historia" if nivel_idx < NIVELES_HISTORIA_COUNT else "libre"
	nivel_actual_index = nivel_idx
	
	print("[RedManager] Iniciando Modo Un Jugador en nivel index: ", nivel_idx, " con personaje: ", personaje_inicial)
	if nivel_idx >= 0 and nivel_idx < NIVELES.size():
		_cargar_nivel_todos(NIVELES[nivel_idx])
	else:
		_cargar_nivel_todos(NIVELES[0])

func alternar_personaje_un_jugador() -> void:
	if not es_un_jugador or transicion_en_progreso:
		return

	if is_instance_valid(VibrationManager):
		VibrationManager.vibrar_cambio_personaje()

	if not is_instance_valid(jugador_vivo) or not is_instance_valid(fantasma):
		buscar_personajes_en_escena()

	if not is_instance_valid(jugador_vivo) or not is_instance_valid(fantasma):
		# Fallback si falta algún personaje
		if personaje_activo_solo == "jugador":
			personaje_activo_solo = "fantasma"
		else:
			personaje_activo_solo = "jugador"
		_intentar_asignar_autoridades()
		return

	_ejecutar_transicion_camara_un_jugador()

func _ejecutar_transicion_camara_un_jugador() -> void:
	var es_vivo_activo = (personaje_activo_solo == "jugador")
	var origen_char: CharacterBase = jugador_vivo if es_vivo_activo else fantasma
	var destino_char: CharacterBase = fantasma if es_vivo_activo else jugador_vivo
	var nuevo_personaje_str: String = "fantasma" if es_vivo_activo else "jugador"

	var cam_origen: Camera3D = origen_char.obtener_camara()
	var cam_destino: Camera3D = destino_char.obtener_camara()

	if not is_instance_valid(cam_origen) or not is_instance_valid(cam_destino):
		personaje_activo_solo = nuevo_personaje_str
		_intentar_asignar_autoridades()
		return

	# Si la cámara está congelada/estática para tomas de Shorts, no ejecutar vuelo ni reposicionar el pivote detrás del personaje
	var cam_mgr = CamaraConfigManager if is_instance_valid(CamaraConfigManager) else (origen_char._get_camara_config_manager() if origen_char else null)
	if is_instance_valid(cam_mgr) and cam_mgr.has_method("esta_camara_estatica") and cam_mgr.esta_camara_estatica():
		personaje_activo_solo = nuevo_personaje_str
		reino_espiritual_activo = calcular_reino_espiritual_visual(nuevo_personaje_str == "fantasma")

		# Asignar posición y orientación estática al pivote de destino sin ningún movimiento relativo
		if destino_char.has_method("_aplicar_pose_camara_estatica_base"):
			destino_char._aplicar_pose_camara_estatica_base(cam_mgr, true)
		elif is_instance_valid(destino_char.pivote_camara):
			destino_char.pivote_camara.top_level = true
			destino_char.pivote_camara.global_position = cam_mgr.obtener_posicion_camara_estatica()
			destino_char.pivote_camara.rotation = Vector3(0.0, cam_mgr.obtener_rotacion_camara_estatica().y, 0.0)
			destino_char.pivote_camara.force_update_transform()
			destino_char.pivote_camara.propagate_call("reset_physics_interpolation")
		var arm_dest = destino_char.obtener_spring_arm()
		if is_instance_valid(arm_dest):
			arm_dest.add_excluded_object(destino_char.get_rid())
		var cam_dest_pre = destino_char.obtener_camara()
		if is_instance_valid(cam_dest_pre):
			cam_dest_pre.v_offset = destino_char.obtener_v_offset_deseado()

		_intentar_asignar_autoridades(true)

		cam_destino.current = true
		cam_origen.current = false
		if is_instance_valid(_camara_transicion):
			_camara_transicion.current = false

		reino_cambiado.emit(reino_espiritual_activo)
		personaje_solo_cambiado.emit(personaje_activo_solo)
		transicion_camara_completada.emit(nuevo_personaje_str)
		print("[RedManager] Cambio de personaje instantáneo manteniendo cámara estática fija en: ", cam_mgr.obtener_posicion_camara_estatica())
		return

	# Preparar pivote del personaje destino (cámara inteligente del jefe si está en arena, o detrás del personaje)
	if destino_char.has_method("preparar_pose_camara_transicion"):
		destino_char.preparar_pose_camara_transicion(origen_char.objetivo_rotacion_x)

	var transform_inicio: Transform3D = cam_origen.global_transform
	var fov_inicio: float = cam_origen.fov

	# Usar cámara de vuelo de transición persistente sin instanciación/destrucción repetida
	if not is_instance_valid(_camara_transicion):
		_camara_transicion = Camera3D.new()
		_camara_transicion.name = "CamaraTransicionSuave"
		add_child(_camara_transicion)

	_camara_transicion.top_level = true
	_camara_transicion.global_transform = transform_inicio
	_camara_transicion.fov = fov_inicio
	_camara_transicion.near = cam_origen.near
	_camara_transicion.far = cam_origen.far
	_camara_transicion.cull_mask = cam_origen.cull_mask
	_camara_transicion.environment = cam_origen.environment
	_camara_transicion.v_offset = cam_origen.v_offset

	_camara_transicion.current = true
	cam_origen.current = false
	cam_destino.current = false

	transicion_en_progreso = true
	_paso_mitad_transicion = false
	reino_espiritual_activo = calcular_reino_espiritual_visual(personaje_activo_solo == "fantasma")
	transicion_camara_iniciada.emit(personaje_activo_solo, nuevo_personaje_str, DURACION_TRANSICION_CAMARA)

	if _tween_transicion and _tween_transicion.is_running():
		_tween_transicion.kill()

	_tween_transicion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween_transicion.tween_method(
		func(progreso: float):
			_interpolar_transicion_camara(progreso, transform_inicio, fov_inicio, origen_char, destino_char),
		0.0,
		1.0,
		DURACION_TRANSICION_CAMARA
	)
	_tween_transicion.finished.connect(
		func():
			_completar_transicion_camara(nuevo_personaje_str, destino_char)
	)

func _interpolar_transicion_camara(progreso: float, trans_inicio: Transform3D, fov_inicio: float, _origen: CharacterBase, destino: CharacterBase) -> void:
	if not is_instance_valid(_camara_transicion) or not is_instance_valid(destino):
		return

	if is_instance_valid(destino.pivote_camara) and destino.pivote_camara.top_level:
		if destino.has_method("_calcular_pos_pivote_seguimiento"):
			destino.pivote_camara.global_position = destino._calcular_pos_pivote_seguimiento()
		else:
			var limite_y = destino.LIMITE_CAIDA_Y + 4.0
			if destino.global_position.y >= limite_y:
				destino.pivote_camara.global_position = destino.global_position
			else:
				destino.pivote_camara.global_position = Vector3(destino.global_position.x, limite_y, destino.global_position.z)
		destino.pivote_camara.rotation.y = destino.objetivo_rotacion_y
		var arm = destino.obtener_spring_arm()
		if is_instance_valid(arm):
			arm.rotation.x = destino.objetivo_rotacion_x
			arm.position.y = destino.obtener_altura_spring_arm_deseada()
			arm.spring_length = destino.obtener_distancia_camara_deseada()

	var cam_dest: Camera3D = destino.obtener_camara()
	if not is_instance_valid(cam_dest):
		return

	if is_instance_valid(_camara_transicion) and is_instance_valid(_origen):
		var cam_orig = _origen.obtener_camara()
		if is_instance_valid(cam_orig):
			_camara_transicion.v_offset = lerpf(cam_orig.v_offset, cam_dest.v_offset, progreso)

	var trans_fin: Transform3D = cam_dest.global_transform
	var fov_fin: float = cam_dest.fov

	# Vuelo en arco suave tridimensional
	var p_start: Vector3 = trans_inicio.origin
	var p_end: Vector3 = trans_fin.origin
	var distancia: float = p_start.distance_to(p_end)
	var altura_arco: float = clampf(distancia * 0.12, 0.4, 3.2)
	var elevacion_arco: float = sin(progreso * PI) * altura_arco

	var pos_interpolada: Vector3 = p_start.lerp(p_end, progreso) + Vector3.UP * elevacion_arco

	# Interpolación de rotación mediante cuaterniones (Slerp) asegurando el camino más corto
	var q_start: Quaternion = trans_inicio.basis.get_rotation_quaternion().normalized()
	var q_end: Quaternion = trans_fin.basis.get_rotation_quaternion().normalized()
	if q_start.dot(q_end) < 0.0:
		q_end = -q_end
	var q_interpolada: Quaternion = q_start.slerp(q_end, progreso).normalized()

	_camara_transicion.global_transform = Transform3D(Basis(q_interpolada), pos_interpolada)

	# Pulso dinámico de FOV (+5.5° en el ápice)
	var fov_base: float = lerpf(fov_inicio, fov_fin, progreso)
	_camara_transicion.fov = fov_base + sin(progreso * PI) * 5.5

	# Cambio de dimensiones / plano a mitad de trayecto exacto (respetando vista fija si está activa)
	if progreso >= 0.5 and not _paso_mitad_transicion:
		_paso_mitad_transicion = true
		var es_fant_dest = destino.is_in_group("fantasmas") or destino.name.to_lower().contains("fantasma")
		var es_fant_visual = calcular_reino_espiritual_visual(es_fant_dest)
		var cambio_reino_visual = (reino_espiritual_activo != es_fant_visual)
		reino_espiritual_activo = es_fant_visual
		configurar_camara_segun_vista(_camara_transicion, destino)
		if cambio_reino_visual:
			reino_cambiado.emit(es_fant_visual)

func _completar_transicion_camara(nuevo_personaje: String, destino: CharacterBase) -> void:
	personaje_activo_solo = nuevo_personaje
	reino_espiritual_activo = calcular_reino_espiritual_visual(nuevo_personaje == "fantasma")
	transicion_en_progreso = false

	# Asignar autoridades de red / locales y actualizar HUD PRESERVANDO la rotación de cámara calculada
	_intentar_asignar_autoridades(true)

	if is_instance_valid(destino):
		var cam_dest: Camera3D = destino.obtener_camara()
		if is_instance_valid(cam_dest):
			cam_dest.current = true

	if is_instance_valid(_camara_transicion):
		_camara_transicion.current = false
		_camara_transicion.environment = null

	var am_sw = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_sw):
		var es_fant_sw := (nuevo_personaje == "fantasma")
		am_sw.reproducir_sfx("cambio_a_fantasma" if es_fant_sw else "cambio_a_vivo", -4.5, 1.0, 0.02)
		am_sw.establecer_ambiente_reino(es_fant_sw)

	transicion_camara_completada.emit(nuevo_personaje)
	print("[RedManager] Transición de cámara completada sin saltos angulares. Controlando: ", nuevo_personaje)

func iniciar_juego():
	if not multiplayer.is_server(): return
	if modo_juego == "historia":
		nivel_actual_index = 0
		_cargar_nivel_todos(NIVELES[0])
	else:
		if nivel_actual_index >= 0 and nivel_actual_index < NIVELES.size():
			_cargar_nivel_todos(NIVELES[nivel_actual_index])
		else:
			_cargar_nivel_todos(NIVELES[0])

func cargar_nivel_libre(path: String):
	if not multiplayer.is_server(): return
	_cargar_nivel_todos(path)

func completar_nivel():
	if not es_un_jugador and not multiplayer.is_server(): return
	if _avanzando_nivel:
		return
	_avanzando_nivel = true

	var siguiente_path: String = ""
	var escena_actual := get_tree().current_scene if is_inside_tree() else null
	var ruta_actual := escena_actual.scene_file_path if is_instance_valid(escena_actual) else ""
	if not ruta_actual.is_empty():
		siguiente_path = CatalogoNiveles.obtener_siguiente_nivel_path(ruta_actual)

	if siguiente_path.is_empty():
		if modo_juego == "historia":
			nivel_actual_index += 1
			if nivel_actual_index < NIVELES_HISTORIA_COUNT:
				siguiente_path = NIVELES[nivel_actual_index]
			else:
				siguiente_path = "res://scenes/ui/menu_inicio.tscn"
		else:
			siguiente_path = "res://scenes/ui/menu_inicio.tscn"
	else:
		var idx_nuevo := NIVELES.find(siguiente_path)
		if idx_nuevo >= 0:
			nivel_actual_index = idx_nuevo

	await _cargar_nivel_todos(siguiente_path)
	_avanzando_nivel = false

func reintentar_nivel_actual():
	if not es_un_jugador and multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		if not multiplayer.is_server():
			rpc_id(1, "rpc_solicitar_reintentar_nivel")
			return
			
	var ruta_recargar: String = ""
	var escena = get_tree().current_scene
	if escena and escena.scene_file_path != "" and not "menu_inicio" in escena.scene_file_path:
		ruta_recargar = escena.scene_file_path
	elif nivel_actual_index >= 0 and nivel_actual_index < NIVELES.size():
		ruta_recargar = NIVELES[nivel_actual_index]
	elif ultimo_nivel_path != "":
		ruta_recargar = ultimo_nivel_path
	else:
		ruta_recargar = NIVELES[0]
		
	_avanzando_nivel = false
	transicion_en_progreso = false
	if is_inside_tree() and get_tree():
		get_tree().paused = false
	_cargar_nivel_todos(ruta_recargar, true)

@rpc("any_peer", "call_local", "reliable")
func rpc_solicitar_reintentar_nivel():
	if not multiplayer.is_server(): return
	reintentar_nivel_actual()

func mostrar_pantalla_resultados():
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		rpc_mostrar_pantalla_resultados.rpc()
	else:
		rpc_mostrar_pantalla_resultados()

@rpc("any_peer", "call_local", "reliable")
func rpc_mostrar_pantalla_resultados():
	var escena_res = load("res://scenes/ui/pantalla_resultados.tscn")
	if not escena_res:
		return
	var tree = get_tree()
	if not tree or not tree.current_scene:
		return
	var root_escena = tree.current_scene
	if root_escena.has_node("CanvasResultados") or root_escena.has_node("PantallaResultados"):
		return

	var canvas = CanvasLayer.new()
	canvas.name = "CanvasResultados"
	canvas.layer = 100
	var inst = escena_res.instantiate()
	canvas.add_child(inst)
	root_escena.add_child(canvas)
	print("[RedManager] Pantalla de resultados añadida en CanvasLayer (Capa 100).")

func _cargar_nivel_todos(path: String, forzar_recarga: bool = false) -> void:
	if path.ends_with(".tscn") and not "menu_inicio" in path:
		ultimo_nivel_path = path
		puede_reconectarse = not es_un_jugador
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_nivel_objetivo_red = path
		_forzar_recarga_nivel_red = forzar_recarga
		_peers_confirmaron_carga.clear()
		_peers_escena_lista.clear()
		_intentos_resync_carga = 0
		_timer_resync_carga = 2.5
		rpc_cargar_nivel.rpc(path, forzar_recarga)
		_tick_eos_inmediato()
		# Ceder 2 frames para que EOS P2P / ENet despache el paquete antes de instanciar la escena localmente
		if is_inside_tree():
			await get_tree().process_frame
			_tick_eos_inmediato()
			await get_tree().process_frame
			_tick_eos_inmediato()
	await rpc_cargar_nivel(path, forzar_recarga)

@rpc("reliable")
func rpc_cargar_nivel(path: String, forzar_recarga: bool = false):
	var tree := get_tree()
	if not tree or path.is_empty():
		return

	if not es_un_jugador and multiplayer.has_multiplayer_peer() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not multiplayer.is_server():
		rpc_confirmar_carga_nivel.rpc_id(1, path)

	var escena_actual := tree.current_scene
	if not forzar_recarga and is_instance_valid(escena_actual) and escena_actual.scene_file_path == path:
		return
	if _carga_nivel_en_curso_path == path:
		return

	# Barrera de sincronización: ambos jugadores esperan en la pantalla de carga hasta que los dos tengan el nivel listo
	var usa_barrera := _es_sesion_online_activa() or (multiplayer.has_multiplayer_peer() and not es_un_jugador and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not "menu_inicio" in path)
	var tm0 := tree.root.get_node_or_null("TransitionManager")
	if usa_barrera and not "menu_inicio" in path:
		_barrera_activa = true
		_barrera_path = path
		_barrera_timeout = 30.0
		_yo_listo_barrera = false
		if not multiplayer.is_server():
			_peers_escena_lista.clear()
		if is_instance_valid(tm0):
			tm0.retener_transicion = true
	else:
		usa_barrera = false

	_carga_nivel_en_curso_path = path
	var escena_cambiada := false
	var on_scene_changed := func():
		escena_cambiada = true
	tree.scene_changed.connect(on_scene_changed, CONNECT_ONE_SHOT)
	var tm := tree.root.get_node_or_null("TransitionManager")
	if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
		tm.cambiar_escena_async(path)
	else:
		tree.change_scene_to_file(path)
	var frames_espera := 0
	while not escena_cambiada and frames_espera < 600 and is_inside_tree():
		await tree.process_frame
		frames_espera += 1
	_carga_nivel_en_curso_path = ""
	await tree.process_frame
	_intentar_asignar_autoridades()
	if usa_barrera:
		if is_instance_valid(tree.current_scene):
			tree.paused = true
		if multiplayer.is_server():
			_yo_listo_barrera = true
		else:
			_barrera_timeout = 30.0
			rpc_escena_lista.rpc_id(1, path)
	elif not es_un_jugador and multiplayer.has_multiplayer_peer() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not multiplayer.is_server():
		rpc_escena_lista.rpc_id(1, path)

@rpc("any_peer", "call_remote", "reliable")
func rpc_confirmar_carga_nivel(path: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id > 0:
		_peers_confirmaron_carga[sender_id] = path

@rpc("any_peer", "call_remote", "reliable")
func rpc_escena_lista(path: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id > 0:
		_peers_confirmaron_carga[sender_id] = path
		_peers_escena_lista[sender_id] = path
		_intentar_asignar_autoridades()

@rpc("any_peer", "call_local", "reliable")
func rpc_seleccionar_personaje(personaje: String):
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	
	# Permitir deseleccionar si vuelve a pulsar el personaje ya elegido
	var personaje_final := personaje
	if peer_personajes.get(sender_id, "") == personaje and personaje != "":
		personaje_final = ""
	
	if sender_id == multiplayer.get_unique_id():
		ultimo_personaje = personaje_final
		
	for peer in peer_personajes:
		if peer != sender_id and peer_personajes[peer] == personaje_final and personaje_final != "":
			return
			
	peer_personajes[sender_id] = personaje_final
	personajes_actualizados.emit(peer_personajes)

	# Si el jugador cambió o quitó personaje, reiniciar su estado de listo
	if peer_listos.get(sender_id, false):
		peer_listos[sender_id] = false
		ready_estados_actualizados.emit(peer_listos)
		if multiplayer.is_server():
			rpc("rpc_sincronizar_listos", peer_listos)
	
	if multiplayer.is_server():
		rpc("rpc_sincronizar_personajes", peer_personajes)
		if es_lan_previo:
			iniciar_lan_broadcaster()

@rpc("any_peer", "call_local", "reliable")
func rpc_solicitar_reconexion(personaje_solicitado: String):
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
		
	if not multiplayer.is_server():
		return
		
	for p in peer_personajes.keys():
		if peer_personajes[p] == personaje_solicitado:
			peer_personajes.erase(p)
			
	peer_personajes[sender_id] = personaje_solicitado
	peer_listos[sender_id] = true
	
	rpc("rpc_sincronizar_personajes", peer_personajes)
	_intentar_asignar_autoridades()
	
	var escena_actual = get_tree().current_scene
	if escena_actual and escena_actual.scene_file_path.ends_with(".tscn") and not "menu_inicio" in escena_actual.scene_file_path:
		rpc_cargar_nivel.rpc_id(sender_id, escena_actual.scene_file_path)

@rpc("any_peer", "call_local", "reliable")
func rpc_establecer_listo(listo: bool):
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	
	peer_listos[sender_id] = listo
	ready_estados_actualizados.emit(peer_listos)
	
	if multiplayer.is_server():
		rpc("rpc_sincronizar_listos", peer_listos)

@rpc("any_peer", "call_local", "reliable")
func rpc_establecer_modo(modo: String):
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
		
	if sender_id == get_lider_peer_id():
		modo_juego = modo
		modo_juego_actualizado.emit(modo)
		if multiplayer.is_server():
			rpc("rpc_sincronizar_modo", modo)

@rpc("any_peer", "call_local", "reliable")
func rpc_establecer_nivel(index: int):
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
		
	if sender_id == get_lider_peer_id():
		nivel_actual_index = index
		if multiplayer.is_server():
			rpc("rpc_sincronizar_nivel", index)

@rpc("any_peer", "call_local", "reliable")
func rpc_solicitar_inicio(sync_modo: String, idx_nivel: int):
	var sender_id = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
		
	if sender_id == get_lider_peer_id() and multiplayer.is_server():
		modo_juego = sync_modo
		nivel_actual_index = idx_nivel
		if modo_juego == "libre":
			if idx_nivel >= 0 and idx_nivel < NIVELES.size():
				_cargar_nivel_todos(NIVELES[idx_nivel])
			else:
				_cargar_nivel_todos(NIVELES[0])
		else:
			_cargar_nivel_todos(NIVELES[0])

@rpc("reliable")
func rpc_sincronizar_estado_inicial(
	sync_personajes: Dictionary,
	sync_modo: String,
	sync_listos: Dictionary,
	sync_nivel: int = 0,
	sync_nombres: Dictionary = {},
	sync_puids: Dictionary = {},
	sync_sala_nombre: String = "",
	sync_sala_codigo: String = "",
	sync_sala_privada: bool = false
):
	peer_personajes = sync_personajes
	modo_juego = sync_modo
	peer_listos = sync_listos
	nivel_actual_index = sync_nivel
	if not sync_nombres.is_empty():
		peer_nombres = sync_nombres
		nombres_actualizados.emit(peer_nombres)
	if not sync_puids.is_empty():
		peer_puids = sync_puids
	if not sync_sala_nombre.is_empty() or not sync_sala_codigo.is_empty():
		nombre_sala_actual = sync_sala_nombre
		codigo_sala_actual = sync_sala_codigo
		sala_es_privada = sync_sala_privada
		sala_info_actualizada.emit(nombre_sala_actual, codigo_sala_actual, sala_es_privada)
	personajes_actualizados.emit(peer_personajes)
	modo_juego_actualizado.emit(modo_juego)
	nivel_actualizado.emit(nivel_actual_index)
	ready_estados_actualizados.emit(peer_listos)

@rpc("any_peer", "call_local", "reliable")
func rpc_registrar_identidad(nombre: String, puid: String = ""):
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	var nombre_limpio := nombre.strip_edges().left(24)
	if nombre_limpio.is_empty():
		nombre_limpio = "Jugador %d" % sender_id
	peer_nombres[sender_id] = nombre_limpio
	if not puid.strip_edges().is_empty():
		peer_puids[sender_id] = puid.strip_edges()
	nombres_actualizados.emit(peer_nombres)
	if multiplayer.is_server():
		rpc("rpc_sincronizar_identidades", peer_nombres, peer_puids)

@rpc("reliable")
func rpc_sincronizar_identidades(sync_nombres: Dictionary, sync_puids: Dictionary):
	peer_nombres = sync_nombres
	peer_puids = sync_puids
	nombres_actualizados.emit(peer_nombres)

@rpc("reliable")
func rpc_sincronizar_personajes(sync_personajes: Dictionary):
	peer_personajes = sync_personajes
	personajes_actualizados.emit(peer_personajes)
	_intentar_asignar_autoridades()

@rpc("reliable")
func rpc_sincronizar_listos(sync_listos: Dictionary):
	peer_listos = sync_listos
	ready_estados_actualizados.emit(peer_listos)

@rpc("reliable")
func rpc_sincronizar_modo(sync_modo: String):
	modo_juego = sync_modo
	modo_juego_actualizado.emit(sync_modo)

@rpc("reliable")
func rpc_sincronizar_nivel(index: int):
	nivel_actual_index = index
	nivel_actualizado.emit(index)

func _on_peer_connected(id):
	status_webrtc_changed.emit("¡Conexión establecida!")
	if multiplayer.is_server():
		peer_personajes[id] = ""
		peer_listos[id] = false
		rpc_sincronizar_estado_inicial.rpc_id(
			id,
			peer_personajes,
			modo_juego,
			peer_listos,
			nivel_actual_index,
			peer_nombres,
			peer_puids,
			nombre_sala_actual,
			codigo_sala_actual,
			sala_es_privada
		)
		rpc("rpc_sincronizar_personajes", peer_personajes)
		rpc("rpc_sincronizar_listos", peer_listos)
		if es_lan_previo:
			iniciar_lan_broadcaster()
		
		if iniciar_directo_p2p:
			await get_tree().create_timer(1.0).timeout
			if peer_personajes.size() >= 2:
				modo_juego = p2p_modo_inicial
				nivel_actual_index = p2p_nivel_inicial
				iniciar_directo_p2p = false
				rpc_solicitar_inicio(modo_juego, nivel_actual_index)
	var escena := get_tree().current_scene
	if is_instance_valid(escena) and not "menu_inicio" in escena.scene_file_path:
		companero_reconectado.emit(id, obtener_nombre_peer(id))
	if is_instance_valid(chat_voz):
		chat_voz.actualizar_estado_conexion()
		chat_voz.agregar_mensaje_sistema("Compañero conectado a la sala.")

func _on_peer_disconnected(id):
	var nombre_desc := obtener_nombre_peer(id)
	if peer_personajes.has(id):
		peer_personajes.erase(id)
	if peer_listos.has(id):
		peer_listos.erase(id)
	if peer_nombres.has(id):
		peer_nombres.erase(id)
	if peer_puids.has(id):
		peer_puids.erase(id)
	if _peers_confirmaron_carga.has(id):
		_peers_confirmaron_carga.erase(id)
	personajes_actualizados.emit(peer_personajes)
	ready_estados_actualizados.emit(peer_listos)
	nombres_actualizados.emit(peer_nombres)
	companero_desconectado.emit(id, nombre_desc)
	if is_instance_valid(chat_voz):
		chat_voz.agregar_mensaje_sistema("%s se desconectó." % nombre_desc)
	
	if multiplayer.is_server():
		rpc("rpc_sincronizar_personajes", peer_personajes)
		rpc("rpc_sincronizar_listos", peer_listos)
		rpc("rpc_sincronizar_identidades", peer_nombres, peer_puids)
		if es_lan_previo:
			iniciar_lan_broadcaster()

func _on_connected_to_server():
	print("[RedManager] Conectado al servidor con éxito.")
	_conectando = false
	_timer_conexion.stop()
	mi_peer_id = multiplayer.get_unique_id()
	var eos_m := get_tree().root.get_node_or_null("EosManager")
	var mi_puid := str(eos_m.local_product_user_id) if (is_instance_valid(eos_m) and "local_product_user_id" in eos_m) else ""
	rpc_id(1, "rpc_registrar_identidad", nombre_jugador_local, mi_puid)
	conexion_establecida.emit()
	if is_instance_valid(chat_voz):
		chat_voz.actualizar_estado_conexion()
	status_webrtc_changed.emit("¡Conectado!")
	
	if puede_reconectarse and not ultimo_personaje.is_empty():
		rpc_solicitar_reconexion.rpc(ultimo_personaje)
	elif iniciar_directo_p2p:
		rpc_seleccionar_personaje.rpc(p2p_personaje_elegido)
		rpc_establecer_listo.rpc(true)

func _on_connection_failed():
	if _manejando_fallo_conexion:
		return
	_manejando_fallo_conexion = true
	print("[RedManager] Falló la conexión. Host PUID: ", _id_puid_corto(ultima_conexion_ip), " | es_host: ", es_host_previo, " | es_lan: ", es_lan_previo)
	_conectando = false
	_timer_conexion.stop()

	if not es_lan_previo and not es_host_previo and not _usando_fallback_relay_temporal and _obtener_relay_control_actual() == 1 and not ultima_conexion_ip.is_empty():
		_usando_fallback_relay_temporal = true
		var eos_m_fb := get_tree().root.get_node_or_null("EosManager") if is_inside_tree() else null
		if is_instance_valid(eos_m_fb) and eos_m_fb.has_method("set_relay_mode"):
			eos_m_fb.set_relay_mode(2)
		status_webrtc_changed.emit("Ruta directa bloqueada; reintentando por Epic Relay...")
		_manejando_fallo_conexion = false
		call_deferred("unirse_a_partida", ultima_conexion_ip, false, true)
		return

	await desconectar(true)
	_manejando_fallo_conexion = false
	conexion_perdida.emit()
	status_webrtc_changed.emit("No se pudo establecer la conexión. Revisa el log de EOS.")

func _on_timeout_conexion():
	if not _conectando:
		return
	print("[RedManager] Timeout de conexión. LAN: ", es_lan_previo)
	_on_connection_failed()

func _on_server_disconnected():
	if _manejando_fallo_conexion:
		return
	desconectar(true)
	conexion_perdida.emit()

func _on_eos_peer_connection_established(data: Dictionary) -> void:
	var network_type: int = int(data.get("network_type", 0))
	var route_name := "Epic Relay" if network_type == 2 else "ruta directa"
	ruta_conexion_actual = "EOS Relay" if network_type == 2 else "EOS Directo"
	
	var msg = "[RedManager] Transporte EOS establecido por " + route_name + ". Datos: " + str(data)
	var eos_m = get_tree().root.get_node_or_null("EosManager")
	if eos_m and eos_m.has_method("log_diagnostic"):
		eos_m.log_diagnostic(msg)
	else:
		print(msg)
		
	status_webrtc_changed.emit("Transporte EOS listo (" + route_name + ").")
	ping_actualizado.emit(current_ping_ms)


func _on_eos_peer_connection_interrupted(data: Dictionary) -> void:
	print("[RedManager] Conexión EOS interrumpida: ", data)
	status_webrtc_changed.emit("La conexión EOS se interrumpió; esperando recuperación...")


func _on_eos_peer_connection_closed(data: Dictionary) -> void:
	print("[RedManager] Conexión EOS cerrada: ", data)


func _id_puid_corto(product_user_id: String) -> String:
	return product_user_id.left(8) + "…" if product_user_id.length() > 8 else product_user_id

func get_local_ip() -> String:
	var ips = IP.get_local_addresses()
	var valid_ip = ""
	for ip in ips:
		# Ignorar IPv6, localhost y APIPA
		if not ":" in ip and ip != "127.0.0.1" and not ip.begins_with("169.254."):
			valid_ip = ip
			# Preferir fuertemente IPs privadas estándar (LAN)
			if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
				return ip
	return valid_ip if valid_ip != "" else "127.0.0.1"

func get_lider_peer_id() -> int:
	return 1

func iniciar_lan_broadcaster():
	var lan = get_node_or_null("LanDiscovery")
	if lan:
		var nombre_sala = nombre_sala_actual if not nombre_sala_actual.is_empty() else ("Sala de " + nombre_jugador_local)
		lan.configurar_broadcast(get_local_ip(), PORT, nombre_sala, modo_juego, maxi(1, peer_personajes.size()))
		lan.iniciar_broadcaster()

func detener_lan_broadcaster():
	var lan = get_node_or_null("LanDiscovery")
	if lan:
		lan.detener_broadcaster()

func iniciar_lan_listener():
	var lan = get_node_or_null("LanDiscovery")
	if lan:
		lan.iniciar_listener()

func detener_lan_listener():
	var lan = get_node_or_null("LanDiscovery")
	if lan:
		lan.detener_listener()

# --- Sistema de Amigos Persistente (delegado a AmigosManager) ---

func cargar_amigos() -> Dictionary:
	return AmigosManager.cargar()

func guardar_amigos(amigos: Dictionary):
	AmigosManager.guardar(amigos)

func agregar_amigo(nombre: String, ip: String):
	AmigosManager.agregar(nombre, ip)

func eliminar_amigo(nombre: String):
	AmigosManager.eliminar(nombre)
