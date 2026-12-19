extends CanvasLayer

## Gestor global de notificaciones sociales (solicitudes de amistad, invitaciones a partida
## y mensajes directos) visible en cualquier pantalla del juego (menús, lobby, niveles, resultados).

const AmigosManagerScript = preload("res://scripts/core/amigos_manager.gd")
const EstiloMenuLimboScript = preload("res://scripts/ui/estilo_menu_limbo.gd")

const EOS_SOCIAL_BUCKET_ID := "limbosocialv1"
const INVITE_TTL_SECONDS := 300
const DM_TTL_SECONDS := 600
const SOCIAL_OWNER_READY_TIMEOUT_S := 5.0
const MAX_MENSAJE_DM_LEN := 160

signal social_actualizado
signal invitacion_aceptada_en_menu(host_puid: String)
signal amigos_actualizados_social

var _social_lobby = null
var _creando_social_lobby: bool = false
var _sincronizando: bool = false
var _poll_timer: Timer = null
var _auto_hide_timer: Timer = null

var jugadores_activos: Array[Dictionary] = []
var solicitudes_entrantes: Array[Dictionary] = []
var invitaciones_entrantes: Array[Dictionary] = []
var mensajes_directos_entrantes: Array[Dictionary] = []
var solicitudes_enviadas: Array[Dictionary] = []
var acks_enviados: Array[Dictionary] = []
var invitacion_saliente: Dictionary = {}
var mensajes_directos_enviados: Array[Dictionary] = []

var _rechazados_reqs: Dictionary = {}
var _rechazados_invs: Dictionary = {}
var _dms_vistos: Dictionary = {}
var _acks_notificados: Dictionary = {}
var _reqs_notificadas: Dictionary = {}
var _invs_notificadas: Dictionary = {}

var _invitacion_pendiente_puid: String = ""
var _cola_notificaciones: Array[Dictionary] = []
var _notificacion_actual: Dictionary = {}

# UI Global
var _toast_panel: PanelContainer = null
var _style_panel: StyleBoxFlat = null
var _lbl_titulo: Label = null
var _lbl_cuerpo: Label = null
var _hbox_acciones: HBoxContainer = null
var _btn_primario: Button = null
var _btn_secundario: Button = null
var _hbox_respuesta: HBoxContainer = null
var _input_respuesta: LineEdit = null
var _btn_enviar_respuesta: Button = null


func _ready() -> void:
	layer = 190
	process_mode = Node.PROCESS_MODE_ALWAYS
	_construir_ui_toast()

	_poll_timer = Timer.new()
	_poll_timer.wait_time = 6.0
	_poll_timer.autostart = true
	_poll_timer.timeout.connect(func(): sincronizar_social(false))
	add_child(_poll_timer)

	_auto_hide_timer = Timer.new()
	_auto_hide_timer.one_shot = true
	_auto_hide_timer.timeout.connect(_on_auto_hide_timeout)
	add_child(_auto_hide_timer)

	var eos_mgr := get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(eos_mgr):
		if eos_mgr.has_signal("login_completado"):
			eos_mgr.login_completado.connect(func(ok: bool):
				if ok:
					sincronizar_social(true)
			)
		if eos_mgr.is_logged_in:
			call_deferred("sincronizar_social", true)

	var red_mgr := get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(red_mgr):
		if red_mgr.has_signal("config_red_actualizada"):
			red_mgr.config_red_actualizada.connect(func(): _actualizar_atributos_social_lobby())
		if red_mgr.has_signal("mensaje_chat_recibido"):
			red_mgr.mensaje_chat_recibido.connect(_on_mensaje_chat_partida)


func _construir_ui_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastSocialGlobal"
	_toast_panel.visible = false
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_top = 0.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_bottom = 0.0
	_toast_panel.offset_left = -410
	_toast_panel.offset_top = 18
	_toast_panel.offset_right = -18
	_toast_panel.offset_bottom = 148
	_style_panel = EstiloMenuLimboScript.crear_panel_vidrio(
		18,
		0.92,
		Color(0.06, 0.10, 0.18),
		Color(0.55, 0.85, 1.0, 0.85),
		2
	)
	_toast_panel.add_theme_stylebox_override(&"panel", _style_panel)
	add_child(_toast_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 7)
	_toast_panel.add_child(vbox)

	_lbl_titulo = Label.new()
	_lbl_titulo.add_theme_font_override(&"font", EstiloMenuLimboScript.obtener_fuente_ui_bold())
	_lbl_titulo.add_theme_font_size_override(&"font_size", 14)
	_lbl_titulo.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.84))
	_lbl_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lbl_titulo)

	_lbl_cuerpo = Label.new()
	_lbl_cuerpo.visible = false
	_lbl_cuerpo.add_theme_font_size_override(&"font_size", 13)
	_lbl_cuerpo.add_theme_color_override(&"font_color", Color(0.86, 0.93, 1.0, 0.96))
	_lbl_cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_lbl_cuerpo)

	_hbox_acciones = HBoxContainer.new()
	_hbox_acciones.add_theme_constant_override(&"separation", 8)
	vbox.add_child(_hbox_acciones)

	_btn_primario = Button.new()
	_btn_primario.text = "✓ Aceptar"
	_btn_primario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_primario.custom_minimum_size = Vector2(0, 32)
	EstiloMenuLimboScript.aplicar_boton_primario_dorado(_btn_primario, 12)
	_btn_primario.pressed.connect(_on_btn_primario_pressed)
	_hbox_acciones.add_child(_btn_primario)

	_btn_secundario = Button.new()
	_btn_secundario.text = "✕ Cerrar"
	_btn_secundario.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_secundario.custom_minimum_size = Vector2(0, 32)
	EstiloMenuLimboScript.aplicar_pill_hud(_btn_secundario, 12)
	_btn_secundario.pressed.connect(_on_btn_secundario_pressed)
	_hbox_acciones.add_child(_btn_secundario)

	_hbox_respuesta = HBoxContainer.new()
	_hbox_respuesta.visible = false
	_hbox_respuesta.add_theme_constant_override(&"separation", 6)
	vbox.add_child(_hbox_respuesta)

	_input_respuesta = LineEdit.new()
	_input_respuesta.placeholder_text = "Escribe tu respuesta..."
	_input_respuesta.max_length = MAX_MENSAJE_DM_LEN
	_input_respuesta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_respuesta.custom_minimum_size = Vector2(0, 32)
	_input_respuesta.text_submitted.connect(func(_t: String): _enviar_respuesta_inline())
	_hbox_respuesta.add_child(_input_respuesta)

	_btn_enviar_respuesta = Button.new()
	_btn_enviar_respuesta.text = "Enviar"
	_btn_enviar_respuesta.custom_minimum_size = Vector2(78, 32)
	EstiloMenuLimboScript.aplicar_boton_primario_dorado(_btn_enviar_respuesta, 12)
	_btn_enviar_respuesta.pressed.connect(_enviar_respuesta_inline)
	_hbox_respuesta.add_child(_btn_enviar_respuesta)


func _mi_nombre_local() -> String:
	var red_mgr := get_tree().root.get_node_or_null("RedManager") if is_inside_tree() else null
	if is_instance_valid(red_mgr) and not str(red_mgr.nombre_jugador_local).strip_edges().is_empty():
		return str(red_mgr.nombre_jugador_local).strip_edges()
	return "Jugador"


func _esperar_lobby_con_propietario_async(lobby, local_puid: String) -> bool:
	var deadline := Time.get_ticks_msec() + int(SOCIAL_OWNER_READY_TIMEOUT_S * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if not is_instance_valid(lobby):
			return false
		if str(lobby.owner_product_user_id) == local_puid:
			return true
		await get_tree().create_timer(0.1).timeout
	return false


func _asegurar_social_lobby() -> bool:
	if is_instance_valid(_social_lobby):
		return true
	if _creando_social_lobby:
		return false

	var eos_mgr := get_tree().root.get_node_or_null("EosManager")
	var hlobbies := get_tree().root.get_node_or_null("HLobbies")
	if not is_instance_valid(eos_mgr) or not eos_mgr.is_logged_in or not is_instance_valid(hlobbies):
		return false

	_creando_social_lobby = true
	hlobbies.presence_enabled = false
	var create_opts := EOS.Lobby.CreateLobbyOptions.new()
	create_opts.max_lobby_members = 2
	create_opts.permission_level = EOS.Lobby.LobbyPermissionLevel.PublicAdvertised
	create_opts.presence_enabled = false
	create_opts.bucket_id = EOS_SOCIAL_BUCKET_ID

	var lobby = await hlobbies.create_lobby_async(create_opts)
	if lobby == null or not is_instance_valid(lobby):
		_creando_social_lobby = false
		return false

	var es_prop: bool = await _esperar_lobby_con_propietario_async(lobby, str(eos_mgr.local_product_user_id))
	_creando_social_lobby = false
	if not es_prop:
		if lobby.has_method("leave_async"):
			await lobby.leave_async()
		return false

	_social_lobby = lobby
	eos_mgr.social_lobby = _social_lobby
	return await _actualizar_atributos_social_lobby()


func _actualizar_atributos_social_lobby() -> bool:
	if not is_instance_valid(_social_lobby):
		return false
	var eos_mgr := get_tree().root.get_node_or_null("EosManager")
	if not is_instance_valid(eos_mgr) or str(eos_mgr.local_product_user_id).is_empty():
		return false
	var nombre := _mi_nombre_local().left(24)
	_social_lobby.add_attribute("PLAYER_NAME", nombre, EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("PLAYER_NAME_LOWER", nombre.to_lower(), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("PUID", str(eos_mgr.local_product_user_id), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_REQS", JSON.stringify(solicitudes_enviadas.slice(0, 6)), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_ACKS", JSON.stringify(acks_enviados.slice(0, 6)), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_INV", JSON.stringify(invitacion_saliente), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_DMS", JSON.stringify(mensajes_directos_enviados.slice(0, 6)), EOS.Lobby.LobbyAttributeVisibility.Public)
	return await _social_lobby.update_async()


func sincronizar_social(_forzar_ui: bool = false) -> void:
	if _sincronizando or not is_inside_tree():
		return
	var eos_mgr := get_tree().root.get_node_or_null("EosManager")
	var hlobbies := get_tree().root.get_node_or_null("HLobbies")
	if not is_instance_valid(eos_mgr) or not eos_mgr.is_logged_in or not is_instance_valid(hlobbies):
		return

	_sincronizando = true
	await _asegurar_social_lobby()
	if is_instance_valid(_social_lobby):
		var nom_pub: String = _attr(_social_lobby, "PLAYER_NAME")
		if nom_pub.is_empty() or nom_pub != _mi_nombre_local().left(24):
			await _actualizar_atributos_social_lobby()

	hlobbies.presence_enabled = false
	var lobbies = await hlobbies.search_by_bucket_id_async(EOS_SOCIAL_BUCKET_ID)
	if not is_inside_tree():
		_sincronizando = false
		return

	var mi_puid := str(eos_mgr.local_product_user_id)
	var ahora: int = int(Time.get_unix_time_from_system())
	var nuevos_jugadores: Array[Dictionary] = []
	var nuevas_reqs: Array[Dictionary] = []
	var nuevas_invs: Array[Dictionary] = []
	var nuevos_dms: Array[Dictionary] = []
	var amigos_actualizados := false

	if lobbies != null and typeof(lobbies) == TYPE_ARRAY:
		var vistos_puid: Dictionary = {}
		for lobby in lobbies:
			if lobby == null or not is_instance_valid(lobby):
				continue
			var puid := _attr(lobby, "PUID")
			if puid.is_empty():
				puid = str(lobby.owner_product_user_id)
			if puid.is_empty() or puid == mi_puid or vistos_puid.has(puid):
				continue
			vistos_puid[puid] = true

			var p_name := _attr(lobby, "PLAYER_NAME")
			if p_name.is_empty():
				p_name = "Jugador " + puid.left(5)
			nuevos_jugadores.append({"puid": puid, "nombre": p_name})

			# 1. Solicitudes de amistad entrantes
			var reqs_json := _attr(lobby, "OUT_REQS")
			if not reqs_json.is_empty():
				var parsed = JSON.parse_string(reqs_json)
				if typeof(parsed) == TYPE_ARRAY:
					for r in parsed:
						if typeof(r) == TYPE_DICTIONARY and str(r.get("to", "")) == mi_puid:
							if not _rechazados_reqs.has(puid) and AmigosManagerScript.buscar_por_puid(puid).is_empty():
								var req_item := {
									"from_puid": puid,
									"from_name": str(r.get("from_name", p_name))
								}
								nuevas_reqs.append(req_item)
								if not _reqs_notificadas.has(puid):
									_reqs_notificadas[puid] = true
									_encolar_notificacion({
										"tipo": "solicitud_amistad",
										"titulo": "👋 Solicitud de amistad",
										"cuerpo": "%s quiere ser tu amigo." % str(req_item["from_name"]),
										"datos": req_item
									})

			# 2. Aceptaciones de amistad (OUT_ACKS)
			var acks_json := _attr(lobby, "OUT_ACKS")
			if not acks_json.is_empty():
				var parsed_acks = JSON.parse_string(acks_json)
				if typeof(parsed_acks) == TYPE_ARRAY:
					for a in parsed_acks:
						if typeof(a) == TYPE_DICTIONARY and str(a.get("to", "")) == mi_puid:
							if AmigosManagerScript.buscar_por_puid(puid).is_empty():
								var nom_nuevo := str(a.get("from_name", p_name))
								AmigosManagerScript.agregar_o_actualizar(nom_nuevo, puid)
								amigos_actualizados = true
								if not _acks_notificados.has(puid):
									_acks_notificados[puid] = true
									mostrar_aviso_rapido("🤝 %s aceptó tu solicitud de amistad" % nom_nuevo, Color(0.42, 0.92, 0.62, 0.90))

			# 3. Invitaciones a partida (OUT_INV)
			var inv_json := _attr(lobby, "OUT_INV")
			if not inv_json.is_empty():
				var parsed_inv = JSON.parse_string(inv_json)
				if typeof(parsed_inv) == TYPE_DICTIONARY and str(parsed_inv.get("to", "")) == mi_puid:
					var host_puid := str(parsed_inv.get("host_puid", puid))
					var inv_ts := int(parsed_inv.get("ts", 0))
					var clave_inv := host_puid + "_" + str(inv_ts)
					if not _rechazados_invs.has(clave_inv) and (inv_ts == 0 or absi(ahora - inv_ts) <= INVITE_TTL_SECONDS):
						var inv_item := {
							"from_puid": puid,
							"from_name": str(parsed_inv.get("from_name", p_name)),
							"host_puid": host_puid,
							"ts": inv_ts,
							"clave": clave_inv
						}
						nuevas_invs.append(inv_item)
						if not _invs_notificadas.has(clave_inv):
							_invs_notificadas[clave_inv] = true
							_encolar_notificacion({
								"tipo": "invitacion_partida",
								"titulo": "🎮 Invitación a partida",
								"cuerpo": "%s te invitó a jugar." % str(inv_item["from_name"]),
								"datos": inv_item
							})

			# 4. Mensajes directos (OUT_DMS)
			var dms_json := _attr(lobby, "OUT_DMS")
			if not dms_json.is_empty():
				var parsed_dms = JSON.parse_string(dms_json)
				if typeof(parsed_dms) == TYPE_ARRAY:
					for dm in parsed_dms:
						if typeof(dm) == TYPE_DICTIONARY and str(dm.get("to", "")) == mi_puid:
							var dm_ts := int(dm.get("ts", 0))
							if dm_ts > 0 and absi(ahora - dm_ts) > DM_TTL_SECONDS:
								continue
							var dm_id := str(dm.get("id", puid + "_" + str(dm_ts)))
							var dm_texto := sanitizar_texto_dm(str(dm.get("texto", "")))
							if dm_texto.is_empty():
								continue
							var dm_item := {
								"id": dm_id,
								"from_puid": puid,
								"from_name": str(dm.get("from_name", p_name)),
								"texto": dm_texto,
								"ts": dm_ts
							}
							nuevos_dms.append(dm_item)
							if not _dms_vistos.has(dm_id):
								_dms_vistos[dm_id] = true
								_encolar_notificacion({
									"tipo": "mensaje_directo",
									"titulo": "💬 %s" % str(dm_item["from_name"]),
									"cuerpo": dm_texto,
									"datos": dm_item
								})

	jugadores_activos = nuevos_jugadores
	solicitudes_entrantes = nuevas_reqs
	invitaciones_entrantes = nuevas_invs
	mensajes_directos_entrantes = nuevos_dms

	if amigos_actualizados:
		amigos_actualizados_social.emit()
	social_actualizado.emit()
	_sincronizando = false


func _attr(lobby, key: String) -> String:
	if lobby == null or not is_instance_valid(lobby):
		return ""
	var key_up := key.to_upper()
	if "attributes" in lobby and typeof(lobby.attributes) == TYPE_ARRAY:
		for attr in lobby.attributes:
			if typeof(attr) == TYPE_DICTIONARY and str(attr.get("key", "")).to_upper() == key_up:
				var v = attr.get("value", "")
				return "" if v == null else str(v)
	var val = lobby.get_attribute(key_up)
	if typeof(val) == TYPE_DICTIONARY and not val.is_empty():
		return str(val.get("value", ""))
	val = lobby.get_attribute(key)
	if typeof(val) == TYPE_DICTIONARY and not val.is_empty():
		return str(val.get("value", ""))
	return ""


static func sanitizar_texto_dm(texto: String) -> String:
	var limpio := texto.replace("\n", " ").replace("\r", " ").strip_edges()
	if limpio.length() > MAX_MENSAJE_DM_LEN:
		limpio = limpio.left(MAX_MENSAJE_DM_LEN)
	return limpio


func obtener_total_pendientes() -> int:
	return solicitudes_entrantes.size() + invitaciones_entrantes.size() + mensajes_directos_entrantes.size()


func enviar_solicitud_amistad(target_puid: String, target_name: String) -> bool:
	if target_puid.is_empty():
		return false
	for s in solicitudes_enviadas:
		if str(s.get("to", "")) == target_puid:
			return true
	solicitudes_enviadas.append({
		"to": target_puid,
		"from_name": _mi_nombre_local(),
		"ts": int(Time.get_unix_time_from_system())
	})
	var ok: bool = await _actualizar_atributos_social_lobby()
	if ok:
		mostrar_aviso_rapido("👋 Solicitud de amistad enviada a %s" % target_name, Color(0.45, 0.85, 1.0, 0.88))
	social_actualizado.emit()
	return ok


func aceptar_solicitud_amistad(req: Dictionary) -> void:
	var from_puid := str(req.get("from_puid", ""))
	var from_name := str(req.get("from_name", "Amigo"))
	if from_puid.is_empty():
		return
	AmigosManagerScript.agregar_o_actualizar(from_name, from_puid)
	amigos_actualizados_social.emit()

	var ya_ack := false
	for a in acks_enviados:
		if str(a.get("to", "")) == from_puid:
			ya_ack = true
			break
	if not ya_ack:
		acks_enviados.append({"to": from_puid, "from_name": _mi_nombre_local()})
	await _actualizar_atributos_social_lobby()

	solicitudes_entrantes = solicitudes_entrantes.filter(func(r): return str(r.get("from_puid", "")) != from_puid)
	mostrar_aviso_rapido("🤝 Ahora %s está en tu lista de amigos" % from_name, Color(0.42, 0.92, 0.62, 0.90))
	social_actualizado.emit()


func rechazar_solicitud_amistad(req: Dictionary) -> void:
	var from_puid := str(req.get("from_puid", ""))
	if not from_puid.is_empty():
		_rechazados_reqs[from_puid] = true
	solicitudes_entrantes = solicitudes_entrantes.filter(func(r): return str(r.get("from_puid", "")) != from_puid)
	social_actualizado.emit()


func publicar_invitacion_partida(target_puid: String, target_name: String, host_puid: String) -> bool:
	if target_puid.is_empty() or host_puid.is_empty():
		return false
	await _asegurar_social_lobby()
	invitacion_saliente = {
		"to": target_puid,
		"from_name": _mi_nombre_local(),
		"host_puid": host_puid,
		"ts": int(Time.get_unix_time_from_system())
	}
	var ok_pub: bool = await _actualizar_atributos_social_lobby()
	if ok_pub:
		mostrar_aviso_rapido("📨 Invitación enviada a %s" % target_name, Color(1.0, 0.84, 0.30, 0.90))
	return ok_pub


func aceptar_invitacion(inv: Dictionary) -> void:
	var host_puid := str(inv.get("host_puid", ""))
	var clave := str(inv.get("clave", ""))
	if not clave.is_empty():
		_rechazados_invs[clave] = true
	invitaciones_entrantes = invitaciones_entrantes.filter(func(i): return str(i.get("clave", "")) != clave)
	social_actualizado.emit()
	if host_puid.is_empty():
		return

	var escena := get_tree().current_scene if is_inside_tree() else null
	var en_menu: bool = is_instance_valid(escena) and "menu_inicio" in escena.scene_file_path
	if en_menu:
		invitacion_aceptada_en_menu.emit(host_puid)
	else:
		_invitacion_pendiente_puid = host_puid
		var red_mgr := get_tree().root.get_node_or_null("RedManager")
		if is_instance_valid(red_mgr) and red_mgr.has_method("desconectar"):
			await red_mgr.desconectar(true, true)
		if is_inside_tree():
			var tm := get_tree().root.get_node_or_null("TransitionManager")
			if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
				tm.cambiar_escena_async("res://scenes/ui/menu_inicio.tscn")
			else:
				get_tree().change_scene_to_file("res://scenes/ui/menu_inicio.tscn")


func rechazar_invitacion(inv: Dictionary) -> void:
	var clave := str(inv.get("clave", ""))
	if not clave.is_empty():
		_rechazados_invs[clave] = true
	invitaciones_entrantes = invitaciones_entrantes.filter(func(i): return str(i.get("clave", "")) != clave)
	social_actualizado.emit()


func enviar_mensaje_directo(target_puid: String, target_name: String, texto: String) -> bool:
	var limpio := sanitizar_texto_dm(texto)
	if target_puid.is_empty() or limpio.is_empty():
		return false
	var ts := int(Time.get_unix_time_from_system())
	var dm := {
		"id": "%s_%d_%d" % [target_puid.left(6), ts, randi() % 1000],
		"to": target_puid,
		"from_name": _mi_nombre_local(),
		"texto": limpio,
		"ts": ts
	}
	mensajes_directos_enviados.insert(0, dm)
	if mensajes_directos_enviados.size() > 6:
		mensajes_directos_enviados = mensajes_directos_enviados.slice(0, 6)

	var ok: bool = await _actualizar_atributos_social_lobby()
	if ok:
		mostrar_aviso_rapido("💬 Mensaje enviado a %s" % target_name, Color(0.45, 0.85, 1.0, 0.88))
	return ok


func descartar_mensaje_directo(dm_id: String) -> void:
	if not dm_id.is_empty():
		_dms_vistos[dm_id] = true
	mensajes_directos_entrantes = mensajes_directos_entrantes.filter(func(d): return str(d.get("id", "")) != dm_id)
	social_actualizado.emit()


func consumir_invitacion_pendiente_puid() -> String:
	var p := _invitacion_pendiente_puid
	_invitacion_pendiente_puid = ""
	return p


func mostrar_aviso_rapido(texto: String, color_borde: Color = Color(0.55, 0.85, 1.0, 0.85)) -> void:
	if texto.strip_edges().is_empty():
		return
	_encolar_notificacion({
		"tipo": "aviso",
		"titulo": texto,
		"cuerpo": "",
		"color_borde": color_borde,
		"datos": {}
	})


func _on_mensaje_chat_partida(_peer_id: int, remitente: String, texto: String, es_propio: bool, es_sistema: bool) -> void:
	if es_propio or es_sistema:
		return
	var tree := get_tree() if is_inside_tree() else null
	if not tree:
		return
	var escena := tree.current_scene
	if is_instance_valid(escena) and "menu_inicio" in escena.scene_file_path:
		return
	for n in tree.get_nodes_in_group("ui_tactil"):
		if is_instance_valid(n) and n.get("_panel_chat_juego") != null:
			var panel_chat = n.get("_panel_chat_juego")
			if is_instance_valid(panel_chat) and panel_chat.visible:
				return
	mostrar_aviso_rapido("💬 %s: %s" % [remitente, texto], Color(0.55, 0.85, 1.0, 0.88))


func _encolar_notificacion(item: Dictionary) -> void:
	_cola_notificaciones.append(item)
	if not is_instance_valid(_toast_panel) or not _toast_panel.visible:
		_mostrar_siguiente_notificacion()


func _mostrar_siguiente_notificacion() -> void:
	if _cola_notificaciones.is_empty():
		_notificacion_actual = {}
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		if is_instance_valid(_auto_hide_timer):
			_auto_hide_timer.stop()
		return

	_notificacion_actual = _cola_notificaciones.pop_front()
	var tipo := str(_notificacion_actual.get("tipo", "aviso"))
	if not is_instance_valid(_toast_panel):
		return

	_lbl_titulo.text = str(_notificacion_actual.get("titulo", ""))
	var cuerpo := str(_notificacion_actual.get("cuerpo", ""))
	_lbl_cuerpo.text = cuerpo
	_lbl_cuerpo.visible = not cuerpo.is_empty()
	_hbox_respuesta.visible = false
	_input_respuesta.text = ""

	var color_borde: Color = _notificacion_actual.get("color_borde", Color(0.55, 0.85, 1.0, 0.85))
	match tipo:
		"invitacion_partida":
			color_borde = Color(1.0, 0.84, 0.30, 0.90)
			_btn_primario.text = "✓ Aceptar"
			_btn_secundario.text = "✕ Rechazar"
			_hbox_acciones.visible = true
			_auto_hide_timer.start(18.0)
		"solicitud_amistad":
			color_borde = Color(0.45, 0.88, 1.0, 0.90)
			_btn_primario.text = "✓ Aceptar"
			_btn_secundario.text = "✕ Rechazar"
			_hbox_acciones.visible = true
			_auto_hide_timer.start(18.0)
		"mensaje_directo":
			color_borde = Color(0.55, 0.85, 1.0, 0.90)
			_btn_primario.text = "↩ Responder"
			_btn_secundario.text = "✕ Cerrar"
			_hbox_acciones.visible = true
			_auto_hide_timer.start(12.0)
		_:
			_hbox_acciones.visible = false
			_auto_hide_timer.start(4.2)

	if is_instance_valid(_style_panel):
		_style_panel.border_color = color_borde
	_toast_panel.visible = true
	var am_sn = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_sn):
		am_sn.reproducir_ui("ui_notificacion", -5.0)


func _on_auto_hide_timeout() -> void:
	if is_instance_valid(_hbox_respuesta) and _hbox_respuesta.visible:
		return
	_mostrar_siguiente_notificacion()


func _on_btn_primario_pressed() -> void:
	var tipo := str(_notificacion_actual.get("tipo", ""))
	var datos: Dictionary = _notificacion_actual.get("datos", {})
	match tipo:
		"invitacion_partida":
			_toast_panel.visible = false
			aceptar_invitacion(datos)
			_mostrar_siguiente_notificacion()
		"solicitud_amistad":
			_toast_panel.visible = false
			aceptar_solicitud_amistad(datos)
			_mostrar_siguiente_notificacion()
		"mensaje_directo":
			_auto_hide_timer.stop()
			_hbox_respuesta.visible = true
			_input_respuesta.grab_focus()


func _on_btn_secundario_pressed() -> void:
	var tipo := str(_notificacion_actual.get("tipo", ""))
	var datos: Dictionary = _notificacion_actual.get("datos", {})
	match tipo:
		"invitacion_partida":
			rechazar_invitacion(datos)
		"solicitud_amistad":
			rechazar_solicitud_amistad(datos)
		"mensaje_directo":
			descartar_mensaje_directo(str(datos.get("id", "")))
	_mostrar_siguiente_notificacion()


func _enviar_respuesta_inline() -> void:
	if not is_instance_valid(_input_respuesta):
		return
	var texto := _input_respuesta.text.strip_edges()
	if texto.is_empty():
		return
	var datos: Dictionary = _notificacion_actual.get("datos", {})
	var target_puid := str(datos.get("from_puid", ""))
	var target_name := str(datos.get("from_name", "Jugador"))
	var dm_id := str(datos.get("id", ""))
	descartar_mensaje_directo(dm_id)
	_mostrar_siguiente_notificacion()
	if not target_puid.is_empty():
		await enviar_mensaje_directo(target_puid, target_name, texto)
