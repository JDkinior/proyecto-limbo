@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

const AmigosManagerScript = preload("res://scripts/core/amigos_manager.gd")
const RedManagerScript = preload("res://scripts/core/red_manager.gd")
const MenuLobbyCtrlScript = preload("res://scripts/ui/menu_ctrls/menu_lobby_ctrl.gd")
const ChatVozManagerScript = preload("res://scripts/core/chat_voz_manager.gd")

const TEST_AMIGOS_FILE := "user://test_amigos_multijugador.json"
const TEST_CHAT_VOZ_CFG := "user://test_chat_voz.cfg"


func suite_name() -> String:
	return "multijugador_sistema"


func _limpiar_archivo_test() -> void:
	if FileAccess.file_exists(TEST_AMIGOS_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_AMIGOS_FILE))


func test_amigos_migracion_v1_y_fusion_v2() -> void:
	_limpiar_archivo_test()

	# Simular archivo antiguo v1 { nombre: ip_o_puid }
	var f := FileAccess.open(TEST_AMIGOS_FILE, FileAccess.WRITE)
	assert_true(f != null, "Debe poder crear archivo temporal de amigos")
	f.store_string(JSON.stringify({
		"Ana": "192.168.1.25",
		"Carlos": "0002aabbccddeeff1122334455667788"
	}))
	f.close()

	var cargados := AmigosManagerScript.cargar(TEST_AMIGOS_FILE)
	assert_true(cargados.has("Ana"), "Debe conservar a Ana tras migrar")
	assert_true(cargados["Ana"]["ip"] == "192.168.1.25", "Ana debe tener su IP LAN")
	assert_true(cargados["Carlos"]["puid"] == "0002aabbccddeeff1122334455667788", "Carlos debe tener su PUID EOS")

	# Fusionar IP LAN a Carlos sin perder su PUID
	AmigosManagerScript.agregar_o_actualizar("Carlos", "192.168.1.40", "", TEST_AMIGOS_FILE)
	var actualizados := AmigosManagerScript.cargar(TEST_AMIGOS_FILE)
	assert_true(actualizados["Carlos"]["puid"] == "0002aabbccddeeff1122334455667788", "No debe perder el PUID al agregar IP")
	assert_true(actualizados["Carlos"]["ip"] == "192.168.1.40", "Debe actualizar la IP LAN")

	# Favoritos y ordenamiento
	var fav := AmigosManagerScript.alternar_favorito("Carlos", TEST_AMIGOS_FILE)
	assert_true(fav, "Carlos debe quedar como favorito")
	var lista := AmigosManagerScript.obtener_lista_ordenada(TEST_AMIGOS_FILE)
	assert_true(lista.size() == 2 and lista[0]["nombre"] == "Carlos", "Favoritos deben ordenarse primero")
	assert_true(AmigosManagerScript.buscar_por_puid("0002aabbccddeeff1122334455667788", TEST_AMIGOS_FILE) == "Carlos", "Debe encontrar amigo por PUID")

	_limpiar_archivo_test()


func test_red_manager_codigos_y_seleccion() -> void:
	var rm := track(RedManagerScript.new()) as Node
	var codigo: String = rm.generar_codigo_sala(5)
	assert_true(codigo.length() == 5, "El código de sala debe tener 5 caracteres")
	assert_false("0" in codigo or "O" in codigo or "1" in codigo or "I" in codigo, "El código no debe usar caracteres ambiguos")

	rm.sync_rate_hz = 20
	assert_true(absf(rm.obtener_intervalo_sincronizacion() - 0.05) < 0.001, "20 Hz debe equivaler a 0.05s")
	rm.sync_rate_hz = 30
	assert_true(absf(rm.obtener_intervalo_sincronizacion() - (1.0 / 30.0)) < 0.001, "30 Hz debe equivaler a ~0.033s")
	assert_true(rm.relay_mode_preferido == 1, "El modo Relay por defecto debe ser Auto (AllowRelays = 1)")
	assert_true(ChatVozManagerScript.VOICE_FRAME_SAMPLES == 960 and ChatVozManagerScript.VOICE_FRAME_SAMPLES <= 1170, "Los paquetes de voz deben ser de 60ms (960 B <= MTU EOS)")


func test_escenas_multiplayer_synchronizer_optimizado() -> void:
	var rutas := [
		"res://scenes/characters/jugador.tscn",
		"res://scenes/characters/fantasma.tscn",
		"res://scenes/components/mecanismos/caja_empujable.tscn"
	]
	for ruta in rutas:
		var packed := load(ruta) as PackedScene
		assert_true(packed != null, "Debe cargar la escena " + ruta)
		var inst := track(packed.instantiate())
		var sync := inst.get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
		assert_true(sync != null, ruta + " debe tener MultiplayerSynchronizer")
		assert_true(sync.replication_interval > 0.0, ruta + " debe tener replication_interval > 0")
		var cfg := sync.replication_config
		assert_true(cfg != null, ruta + " debe tener SceneReplicationConfig")
		for prop in cfg.get_properties():
			assert_true(
				cfg.property_get_replication_mode(prop) == SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE,
				ruta + " propiedad " + str(prop) + " debe replicar ON_CHANGE"
			)


func test_menu_lobby_tiene_volver_y_menu_inicio_carga() -> void:
	var lobby_ctrl := track(MenuLobbyCtrlScript.new())
	assert_true(lobby_ctrl.has_method("_on_btn_volver_lobby_pressed"), "MenuLobbyCtrl debe exponer _on_btn_volver_lobby_pressed")
	assert_true(lobby_ctrl.has_method("_on_btn_desconectar_pressed"), "MenuLobbyCtrl debe exponer _on_btn_desconectar_pressed")

	var menu_packed := load("res://scenes/ui/menu_inicio.tscn") as PackedScene
	assert_true(menu_packed != null, "menu_inicio.tscn debe cargar correctamente")
	var menu_inst := track(menu_packed.instantiate()) as Control
	assert_true(menu_inst != null, "menu_inicio.tscn debe instanciarse como Control")
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(menu_inst)
		assert_true(is_instance_valid(menu_inst.get("background_3d")), "background_3d debe inicializarse en _ready")
		assert_true(is_instance_valid(menu_inst.get("panel_lobby")), "panel_lobby debe inicializarse en _ready")
		assert_true(is_instance_valid(menu_inst.get("panel_ajustes_red")), "panel_ajustes_red debe inicializarse en _ready")


func test_fantasma_sync_anim_y_aura_limpieza() -> void:
	var fant_packed := load("res://scenes/characters/fantasma.tscn") as PackedScene
	var fant := track(fant_packed.instantiate()) as Node
	var sync := fant.get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	var props := sync.replication_config.get_properties()
	assert_true(props.has(NodePath(".:sync_anim_estado")), "Fantasma debe replicar sync_anim_estado")

	var aura := fant.get_node_or_null("HabilidadAura")
	assert_true(aura != null and aura.has_method("_finalizar_aura_local"), "HabilidadAura debe tener _finalizar_aura_local")
	aura.activa = true
	aura.radio_actual = 0.0
	aura._finalizar_aura_local()
	assert_false(aura.esta_activa(), "_finalizar_aura_local debe dejar activa=false para evitar bucle aura_mantener")


func test_chat_voz_mulaw_codec_y_rms() -> void:
	var muestras := PackedFloat32Array([0.0, 0.05, -0.05, 0.35, -0.45, 0.9, -0.9])
	var codificado: PackedByteArray = ChatVozManagerScript.codificar_mulaw(muestras)
	assert_true(codificado.size() == muestras.size(), "El códec μ-law debe conservar el número de muestras")

	var decodificado: PackedFloat32Array = ChatVozManagerScript.decodificar_mulaw(codificado)
	assert_true(decodificado.size() == muestras.size(), "El decodificador μ-law debe devolver el mismo tamaño")
	assert_true(absf(decodificado[0]) < 0.01, "El silencio en μ-law debe mantenerse cerca de 0")
	for i in range(1, muestras.size()):
		assert_true(absf(decodificado[i] - muestras[i]) < 0.08, "Error μ-law fuera de tolerancia en índice %d" % i)

	var rms_silencio: float = ChatVozManagerScript.calcular_rms(PackedFloat32Array([0.0, 0.0, 0.0]))
	assert_true(rms_silencio == 0.0, "RMS de silencio debe ser 0")
	var rms_senial: float = ChatVozManagerScript.calcular_rms(PackedFloat32Array([0.5, -0.5, 0.5, -0.5]))
	assert_true(absf(rms_senial - 0.5) < 0.001, "RMS de onda cuadrada ±0.5 debe ser 0.5")

	var stereo := PackedVector2Array()
	stereo.resize(480)
	for i in range(480):
		stereo[i] = Vector2(0.4, 0.2)
	var remuestreado: PackedFloat32Array = ChatVozManagerScript.remuestrear_mono(stereo, 48000.0, 16000.0)
	assert_true(remuestreado.size() == 160, "48kHz -> 16kHz de 480 frames debe producir 160 muestras")
	assert_true(absf(remuestreado[0] - 0.3) < 0.01, "El downmix stereo a mono debe promediar canales")

	var mono_izq := PackedVector2Array()
	mono_izq.resize(160)
	for i in range(160):
		mono_izq[i] = Vector2(0.4, 0.0)
	var rem_izq: PackedFloat32Array = ChatVozManagerScript.remuestrear_mono(mono_izq, 16000.0, 16000.0)
	assert_true(absf(rem_izq[0] - 0.4) < 0.001, "Un micrófono mono en canal izquierdo debe conservar su amplitud completa sin dividirse a la mitad")

	var gan_baja: PackedFloat32Array = ChatVozManagerScript.aplicar_ganancia_suave(PackedFloat32Array([0.01, 0.8]), 2.0)
	assert_true(absf(gan_baja[0] - 0.02) < 0.001, "aplicar_ganancia_suave debe amplificar señales bajas")
	assert_true(gan_baja[1] <= 1.0 and gan_baja[1] > 0.8, "aplicar_ganancia_suave debe limitar picos suavemente dentro de [-1, 1]")

	var u_100: float = ChatVozManagerScript.sensibilidad_a_umbral(100.0)
	var u_50: float = ChatVozManagerScript.sensibilidad_a_umbral(50.0)
	var u_0: float = ChatVozManagerScript.sensibilidad_a_umbral(0.0)
	assert_true(u_100 < u_50 and u_50 < u_0, "Mayor sensibilidad debe corresponder a menor umbral VAD")
	assert_true(absf(ChatVozManagerScript.umbral_a_sensibilidad(u_50) - 50.0) < 0.1, "umbral_a_sensibilidad debe ser inversa de sensibilidad_a_umbral")

	var b_100: float = ChatVozManagerScript.nivel_a_barra_pct(u_100)
	var b_50: float = ChatVozManagerScript.nivel_a_barra_pct(u_50)
	var b_0: float = ChatVozManagerScript.nivel_a_barra_pct(u_0)
	assert_true(b_100 < b_50 and b_50 < b_0, "nivel_a_barra_pct debe mantener alineación monotónica con los umbrales")

	var dc_ruido := PackedFloat32Array()
	dc_ruido.resize(320)
	for i in range(320):
		dc_ruido[i] = 0.25
	var dc_filtrado: PackedFloat32Array = ChatVozManagerScript.filtrar_pasa_altos(dc_ruido)
	assert_true(absf(dc_filtrado[319]) < 0.01, "El filtro pasa-altos debe eliminar offset DC / zumbido constante")


func test_chat_voz_jitter_y_resampler_continuo() -> void:
	var voz := track(ChatVozManagerScript.new()) as Node
	var bloque := PackedVector2Array()
	bloque.resize(100)
	for i in range(100):
		bloque[i] = Vector2(0.25, 0.25)
	var total_out: int = 0
	for _k in range(3):
		var out: PackedFloat32Array = voz.call("_remuestrear_continuo", bloque, 48000.0, 16000.0)
		total_out += out.size()
	assert_eq(total_out, 100, "3 bloques de 100 frames a 48kHz->16kHz deben sumar 100 muestras exactas sin perder fase")

	var cola: Array = voz.get("_jitter_queue")
	for _i in range(8):
		cola.append(PackedFloat32Array([0.1, 0.2]))
	voz.call("detener_y_limpiar")
	assert_eq((voz.get("_jitter_queue") as Array).size(), 0, "detener_y_limpiar debe vaciar _jitter_queue")
	assert_false(bool(voz.get("_jitter_reproduciendo")), "detener_y_limpiar debe reiniciar _jitter_reproduciendo")

	var voz_500hz := PackedFloat32Array()
	voz_500hz.resize(320)
	for i in range(320):
		voz_500hz[i] = 0.3 * sin(TAU * 500.0 * float(i) / 16000.0)
	var voz_filtrada: PackedFloat32Array = ChatVozManagerScript.filtrar_pasa_altos(voz_500hz)
	assert_true(ChatVozManagerScript.calcular_rms(voz_filtrada) > 0.15, "El filtro pasa-altos debe dejar pasar frecuencias de voz (500 Hz)")


func test_chat_texto_sanitizacion_historial_y_bbcode() -> void:
	var sucio: String = "  Hola\nque\ttal\r[color=red]hack[/color]  "
	var limpio: String = ChatVozManagerScript.sanitizar_mensaje(sucio)
	assert_false("\n" in limpio or "\r" in limpio or "\t" in limpio, "Sanitizar debe eliminar saltos de línea y tabulaciones")
	var largo: String = "a".repeat(220)
	assert_true(ChatVozManagerScript.sanitizar_mensaje(largo).length() == ChatVozManagerScript.MAX_LONGITUD_MENSAJE, "Debe truncar al máximo permitido")

	var escapado: String = ChatVozManagerScript.escapar_bbcode("[color=red]hola[/color]")
	assert_false("[color" in escapado, "Debe escapar corchetes para evitar inyección BBCode")
	assert_true("[lb]color=red]" in escapado, "Debe reemplazar '[' con '[lb]'")

	var cv: Node = track(ChatVozManagerScript.new())
	for i in range(ChatVozManagerScript.MAX_HISTORIAL_MENSAJES + 10):
		cv.agregar_mensaje_sistema("Aviso %d" % i)
	assert_true(cv.obtener_historial().size() == ChatVozManagerScript.MAX_HISTORIAL_MENSAJES, "El historial debe limitarse a MAX_HISTORIAL_MENSAJES")
	cv.limpiar_historial()
	assert_true(cv.obtener_historial().is_empty(), "limpiar_historial debe vaciar los mensajes")


func test_chat_voz_opcional_y_persistencia() -> void:
	if FileAccess.file_exists(TEST_CHAT_VOZ_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CHAT_VOZ_CFG))

	var cv: Node = track(ChatVozManagerScript.new())
	assert_false(cv.voz_habilitada, "El chat de voz debe ser opcional y venir desactivado por defecto")
	cv.voz_habilitada = true
	cv.voz_modo = "ptt"
	cv.voz_volumen_remoto = 0.75
	cv.voz_umbral_vad = 0.04
	cv.voz_ganancia_mic = 2.4
	cv.chat_visible_hud = false
	cv.guardar_config(TEST_CHAT_VOZ_CFG)

	var cv2: Node = track(ChatVozManagerScript.new())
	cv2.cargar_config(TEST_CHAT_VOZ_CFG)
	assert_true(cv2.voz_habilitada, "Debe persistir voz_habilitada")
	assert_true(cv2.voz_modo == "ptt", "Debe persistir voz_modo")
	assert_true(absf(cv2.voz_volumen_remoto - 0.75) < 0.001, "Debe persistir voz_volumen_remoto")
	assert_true(absf(cv2.voz_umbral_vad - 0.04) < 0.001, "Debe persistir voz_umbral_vad")
	assert_true(absf(cv2.voz_ganancia_mic - 2.4) < 0.001, "Debe persistir voz_ganancia_mic")
	assert_false(cv2.chat_visible_hud, "Debe persistir chat_visible_hud")

	cv2.detener_y_limpiar()
	assert_false(cv2.hablando_local, "detener_y_limpiar debe limpiar estado de voz local")

	if FileAccess.file_exists(TEST_CHAT_VOZ_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CHAT_VOZ_CFG))


func test_ui_lobby_y_hud_chat_voz_instanciacion() -> void:
	var menu_packed := load("res://scenes/ui/menu_inicio.tscn") as PackedScene
	var menu_inst := track(menu_packed.instantiate()) as Control
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(menu_inst)
		var lobby_ctrl: Node = menu_inst.get("lobby_ctrl") as Node
		var amigos_ctrl: Node = menu_inst.get("amigos_opciones_ctrl") as Node
		assert_true(is_instance_valid(lobby_ctrl), "lobby_ctrl debe existir")
		assert_true(is_instance_valid(lobby_ctrl.get("panel_chat_lobby")), "panel_chat_lobby debe crearse en el lobby")
		assert_true(is_instance_valid(lobby_ctrl.get("btn_voz_toggle_lobby")), "btn_voz_toggle_lobby debe crearse en el lobby")
		assert_true(is_instance_valid(amigos_ctrl.get("chk_voz_habilitada_red")), "chk_voz_habilitada_red debe crearse en Ajustes de Red")
		assert_true(is_instance_valid(amigos_ctrl.get("slider_voz_ganancia_red")), "slider_voz_ganancia_red debe crearse en Ajustes de Red")
		assert_true(is_instance_valid(amigos_ctrl.get("btn_probar_mic_red")), "btn_probar_mic_red debe crearse en Ajustes de Red")
		assert_true(is_instance_valid(amigos_ctrl.get("marcador_umbral_mic_red")), "marcador_umbral_mic_red debe crearse en Ajustes de Red")

	var hud_packed := load("res://scenes/ui/controles_tactiles.tscn") as PackedScene
	assert_true(hud_packed != null, "controles_tactiles.tscn debe cargar")
	var hud_inst := track(hud_packed.instantiate()) as Control
	if tree and tree.root:
		tree.root.add_child(hud_inst)
		assert_true(is_instance_valid(hud_inst.get_node_or_null("HUD_ChatVoz_Botones")), "HUD_ChatVoz_Botones debe crearse en Controles_Tactiles")
		var panel_chat: Control = hud_inst.get_node_or_null("Panel_Chat_Juego") as Control
		assert_true(is_instance_valid(panel_chat), "Panel_Chat_Juego debe crearse en Controles_Tactiles")
		assert_false(panel_chat.visible, "Panel_Chat_Juego debe iniciar oculto")
		panel_chat.visible = true
		assert_true(hud_inst.esta_bloqueado_para_juego(), "esta_bloqueado_para_juego debe devolver true cuando Panel_Chat_Juego está abierto")


func test_social_notificaciones_dm_y_solicitudes_globales() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var sm: Node = tree.root.get_node_or_null("SocialNotificacionesManager") if tree and tree.root else null
	assert_true(is_instance_valid(sm), "SocialNotificacionesManager debe estar registrado como Autoload global")
	if not is_instance_valid(sm):
		return

	var dm_limpio := str(sm.call("sanitizar_texto_dm", "  Hola\n amigo \r "))
	assert_eq(dm_limpio, "Hola  amigo", "sanitizar_texto_dm debe limpiar saltos de línea y espacios")

	var arr_reqs: Array[Dictionary] = [{"from_puid": "puid_test_1", "from_name": "Alex"}]
	var arr_invs: Array[Dictionary] = [{"from_puid": "puid_test_2", "from_name": "Sam", "host_puid": "puid_test_2", "clave": "k1"}]
	var arr_dms: Array[Dictionary] = [{"id": "dm1", "from_puid": "puid_test_3", "from_name": "Eli", "texto": "Vamos al nivel 2"}]
	sm.set("solicitudes_entrantes", arr_reqs)
	sm.set("invitaciones_entrantes", arr_invs)
	sm.set("mensajes_directos_entrantes", arr_dms)
	assert_eq(int(sm.call("obtener_total_pendientes")), 3, "Debe sumar solicitudes + invitaciones + DMs pendientes")

	sm.call("descartar_mensaje_directo", "dm1")
	assert_eq(int(sm.call("obtener_total_pendientes")), 2, "Al descartar DM debe bajar el contador")

	sm.set("_invitacion_pendiente_puid", "host_puid_999")
	assert_eq(str(sm.call("consumir_invitacion_pendiente_puid")), "host_puid_999", "consumir_invitacion_pendiente_puid debe devolver el PUID guardado")
	assert_eq(str(sm.call("consumir_invitacion_pendiente_puid")), "", "consumir_invitacion_pendiente_puid debe limpiar tras consumir")

	var vacio: Array[Dictionary] = []
	sm.set("solicitudes_entrantes", vacio.duplicate())
	sm.set("invitaciones_entrantes", vacio.duplicate())
	sm.set("mensajes_directos_entrantes", vacio.duplicate())


func test_red_manager_carga_nivel_idempotencia_y_siguiente() -> void:
	var Cat := preload("res://scripts/core/catalogo_niveles.gd")
	assert_eq(Cat.total_niveles_historia(), 12, "La campaña debe tener 12 niveles")
	var sig_n1 := Cat.obtener_siguiente_nivel_path("res://scenes/levels/Nivel 1 _ El Despertar Separado.tscn")
	assert_eq(sig_n1, "res://scenes/levels/nivel 2.tscn", "Después de Nivel 1 debe venir Nivel 2")

	var sh_grietas := load("res://shaders/components/peligros/grietas_espectrales.gdshader")
	assert_true(sh_grietas != null, "grietas_espectrales.gdshader debe compilar sin errores")

	var tree := Engine.get_main_loop() as SceneTree
	var rm: Node = tree.root.get_node_or_null("RedManager") if tree and tree.root else null
	assert_true(is_instance_valid(rm), "RedManager debe existir")
	if is_instance_valid(rm):
		rm.set("_nivel_objetivo_red", "res://scenes/levels/nivel 2.tscn")
		rm.set("_carga_nivel_en_curso_path", "res://scenes/levels/nivel 2.tscn")
		rm.call("desconectar", false, true)
		assert_eq(str(rm.get("_nivel_objetivo_red")), "", "desconectar debe limpiar _nivel_objetivo_red")
		assert_eq(str(rm.get("_carga_nivel_en_curso_path")), "", "desconectar debe limpiar _carga_nivel_en_curso_path")
