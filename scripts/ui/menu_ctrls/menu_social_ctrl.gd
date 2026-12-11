extends Node
class_name MenuSocialCtrl

const AmigosManagerScript = preload("res://scripts/core/amigos_manager.gd")

const EOS_SOCIAL_BUCKET_ID := "limbosocialv1"
const INVITE_TTL_SECONDS := 300 # 5 minutos
const SOCIAL_OWNER_READY_TIMEOUT_S := 5.0

var menu: Control
var panel_buzon: Panel = null

var _social_lobby = null
var _creando_social_lobby: bool = false
var _poll_timer: Timer = null
var _sincronizando: bool = false

# UI TopRightBar (Botón de correo ✉)
var _btn_buzon_top: Button = null
var _badge_buzon: Label = null

# UI Toast flotante de invitación a partida
var _toast_invitacion: PanelContainer = null
var _lbl_toast_invitacion: Label = null
var _invitacion_toast_actual: Dictionary = {}

# UI PanelBuzon
var _input_buscar_jugador: LineEdit = null
var _lbl_estado_buzon: Label = null
var _vbox_resultados_busqueda: VBoxContainer = null
var _vbox_invitaciones: VBoxContainer = null
var _vbox_solicitudes: VBoxContainer = null

# Estado social en memoria
var _jugadores_activos: Array[Dictionary] = []
var _solicitudes_entrantes: Array[Dictionary] = []
var _invitaciones_entrantes: Array[Dictionary] = []
var _solicitudes_enviadas: Array[Dictionary] = []
var _acks_enviados: Array[Dictionary] = []
var _invitacion_saliente: Dictionary = {}
var _rechazados_reqs: Dictionary = {}
var _rechazados_invs: Dictionary = {}


func init(p_menu: Control) -> void:
	menu = p_menu
	_configurar_boton_buzon_top()
	_inicializar_panel_buzon()
	_inicializar_toast_invitacion()

	_poll_timer = Timer.new()
	_poll_timer.wait_time = 6.0
	_poll_timer.autostart = true
	_poll_timer.timeout.connect(func(): sincronizar_social(false))
	menu.add_child(_poll_timer)

	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(eos_mgr):
		if eos_mgr.has_signal("login_completado"):
			eos_mgr.login_completado.connect(func(ok: bool):
				if ok:
					sincronizar_social(true)
			)
		if eos_mgr.is_logged_in:
			call_deferred("sincronizar_social", true)

	var red_mgr := menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(red_mgr) and red_mgr.has_signal("config_red_actualizada"):
		red_mgr.config_red_actualizada.connect(func(): _actualizar_atributos_social_lobby())


func _configurar_boton_buzon_top() -> void:
	_btn_buzon_top = menu.get_node_or_null("TopRightBar/RowButtons/BtnAmigosTop") as Button
	if not is_instance_valid(_btn_buzon_top):
		return
	_btn_buzon_top.text = "✉"
	_btn_buzon_top.tooltip_text = "Buzón de Correo, Solicitudes y Buscar Jugadores"
	_btn_buzon_top.pressed.connect(abrir_buzon)

	_badge_buzon = Label.new()
	_badge_buzon.set_meta("estilo_personalizado", true)
	_badge_buzon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_buzon.visible = false
	_badge_buzon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_buzon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_buzon.anchor_left = 1.0
	_badge_buzon.anchor_top = 0.0
	_badge_buzon.anchor_right = 1.0
	_badge_buzon.anchor_bottom = 0.0
	_badge_buzon.offset_left = -16
	_badge_buzon.offset_top = -4
	_badge_buzon.offset_right = 4
	_badge_buzon.offset_bottom = 16
	_badge_buzon.add_theme_font_size_override(&"font_size", 11)
	_badge_buzon.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.85))
	var sb_badge := StyleBoxFlat.new()
	sb_badge.bg_color = Color(0.92, 0.24, 0.22, 0.95)
	sb_badge.set_corner_radius_all(10)
	_badge_buzon.add_theme_stylebox_override(&"normal", sb_badge)
	_btn_buzon_top.add_child(_badge_buzon)


func _inicializar_panel_buzon() -> void:
	panel_buzon = Panel.new()
	panel_buzon.name = "PanelBuzon"
	panel_buzon.visible = false
	panel_buzon.anchor_left = 0.5
	panel_buzon.anchor_right = 0.5
	panel_buzon.anchor_top = 0.5
	panel_buzon.anchor_bottom = 0.5
	panel_buzon.offset_left = -340
	panel_buzon.offset_top = -280
	panel_buzon.offset_right = 340
	panel_buzon.offset_bottom = 280
	panel_buzon.custom_minimum_size = Vector2(680, 560)
	panel_buzon.size = Vector2(680, 560)
	menu.add_child(panel_buzon)
	menu.panel_buzon = panel_buzon

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_top = 18
	vbox.offset_right = -24
	vbox.offset_bottom = -18
	vbox.add_theme_constant_override("separation", 10)
	panel_buzon.add_child(vbox)

	var hbox_top := HBoxContainer.new()
	hbox_top.add_theme_constant_override("separation", 10)
	vbox.add_child(hbox_top)

	var title := Label.new()
	title.text = "✉  Buzón y Jugadores"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	hbox_top.add_child(title)

	var btn_refrescar := Button.new()
	btn_refrescar.text = "🔄 Actualizar"
	btn_refrescar.custom_minimum_size = Vector2(125, 38)
	btn_refrescar.add_theme_font_size_override("font_size", 13)
	btn_refrescar.pressed.connect(func(): sincronizar_social(true))
	hbox_top.add_child(btn_refrescar)

	_lbl_estado_buzon = Label.new()
	_lbl_estado_buzon.text = "Busca jugadores activos por nombre o revisa tus solicitudes."
	_lbl_estado_buzon.add_theme_font_size_override("font_size", 12)
	_lbl_estado_buzon.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0, 0.92))
	vbox.add_child(_lbl_estado_buzon)

	# Buscador de jugadores por nombre
	var hbox_search := HBoxContainer.new()
	hbox_search.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_search)

	_input_buscar_jugador = LineEdit.new()
	_input_buscar_jugador.placeholder_text = "Buscar jugador por nombre..."
	_input_buscar_jugador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_buscar_jugador.custom_minimum_size = Vector2(0, 42)
	_input_buscar_jugador.add_theme_font_size_override("font_size", 14)
	_input_buscar_jugador.text_changed.connect(func(_t: String): _renderizar_busqueda())
	_input_buscar_jugador.text_submitted.connect(func(_t: String): sincronizar_social(true))
	hbox_search.add_child(_input_buscar_jugador)

	var btn_buscar := Button.new()
	btn_buscar.text = "🔍 Buscar"
	btn_buscar.custom_minimum_size = Vector2(115, 42)
	btn_buscar.add_theme_font_size_override("font_size", 14)
	btn_buscar.pressed.connect(func(): sincronizar_social(true))
	hbox_search.add_child(btn_buscar)

	# Scroll con secciones: Invitaciones, Solicitudes, Jugadores encontrados
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var vbox_scroll := VBoxContainer.new()
	vbox_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_scroll.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox_scroll)

	var lbl_sec_inv := Label.new()
	lbl_sec_inv.text = "🎮 Invitaciones a Partida"
	lbl_sec_inv.add_theme_font_size_override("font_size", 15)
	lbl_sec_inv.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40))
	vbox_scroll.add_child(lbl_sec_inv)

	_vbox_invitaciones = VBoxContainer.new()
	_vbox_invitaciones.add_theme_constant_override("separation", 6)
	vbox_scroll.add_child(_vbox_invitaciones)

	var lbl_sec_req := Label.new()
	lbl_sec_req.text = "👋 Solicitudes de Amistad"
	lbl_sec_req.add_theme_font_size_override("font_size", 15)
	lbl_sec_req.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	vbox_scroll.add_child(lbl_sec_req)

	_vbox_solicitudes = VBoxContainer.new()
	_vbox_solicitudes.add_theme_constant_override("separation", 6)
	vbox_scroll.add_child(_vbox_solicitudes)

	var lbl_sec_busq := Label.new()
	lbl_sec_busq.text = "🌐 Jugadores Activos"
	lbl_sec_busq.add_theme_font_size_override("font_size", 15)
	lbl_sec_busq.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	vbox_scroll.add_child(lbl_sec_busq)

	_vbox_resultados_busqueda = VBoxContainer.new()
	_vbox_resultados_busqueda.add_theme_constant_override("separation", 6)
	vbox_scroll.add_child(_vbox_resultados_busqueda)

	var btn_volver := Button.new()
	btn_volver.text = "← Volver"
	btn_volver.custom_minimum_size = Vector2(0, 44)
	btn_volver.add_theme_font_size_override("font_size", 14)
	btn_volver.pressed.connect(func():
		menu.mostrar_panel(menu.panel_principal)
	)
	vbox.add_child(btn_volver)

	_renderizar_buzon()


func _inicializar_toast_invitacion() -> void:
	_toast_invitacion = PanelContainer.new()
	_toast_invitacion.name = "ToastInvitacionPartida"
	_toast_invitacion.set_meta("estilo_personalizado", true)
	_toast_invitacion.visible = false
	_toast_invitacion.anchor_left = 1.0
	_toast_invitacion.anchor_top = 0.0
	_toast_invitacion.anchor_right = 1.0
	_toast_invitacion.anchor_bottom = 0.0
	_toast_invitacion.offset_left = -390
	_toast_invitacion.offset_top = 112
	_toast_invitacion.offset_right = -24
	_toast_invitacion.offset_bottom = 204
	_toast_invitacion.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(18, 0.88, Color(0.06, 0.10, 0.18), Color(1.0, 0.84, 0.30, 0.85), 2))
	menu.add_child(_toast_invitacion)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_toast_invitacion.add_child(vbox)

	_lbl_toast_invitacion = Label.new()
	_lbl_toast_invitacion.set_meta("estilo_personalizado", true)
	_lbl_toast_invitacion.text = "📨 Invitación de partida"
	_lbl_toast_invitacion.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_lbl_toast_invitacion.add_theme_font_size_override(&"font_size", 14)
	_lbl_toast_invitacion.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.84))
	vbox.add_child(_lbl_toast_invitacion)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox)

	var btn_aceptar := Button.new()
	btn_aceptar.set_meta("estilo_personalizado", true)
	btn_aceptar.text = "✓ Aceptar"
	btn_aceptar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_aceptar.custom_minimum_size = Vector2(0, 34)
	EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_aceptar, 12)
	btn_aceptar.pressed.connect(func():
		if not _invitacion_toast_actual.is_empty():
			_aceptar_invitacion(_invitacion_toast_actual)
	)
	hbox.add_child(btn_aceptar)

	var btn_rechazar := Button.new()
	btn_rechazar.set_meta("estilo_personalizado", true)
	btn_rechazar.text = "✕ Rechazar"
	btn_rechazar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rechazar.custom_minimum_size = Vector2(0, 34)
	EstiloMenuLimbo.aplicar_pill_hud(btn_rechazar, 12)
	btn_rechazar.pressed.connect(func():
		if not _invitacion_toast_actual.is_empty():
			_rechazar_invitacion(_invitacion_toast_actual)
	)
	hbox.add_child(btn_rechazar)


func abrir_buzon() -> void:
	if is_instance_valid(panel_buzon):
		menu.mostrar_panel(panel_buzon)
		sincronizar_social(true)


func _mi_nombre_local() -> String:
	var red_mgr := menu.get_tree().root.get_node_or_null("RedManager")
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
		await menu.get_tree().create_timer(0.1).timeout
	return false


func _asegurar_social_lobby() -> bool:
	if is_instance_valid(_social_lobby):
		return true
	if _creando_social_lobby:
		return false

	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	var hlobbies := menu.get_tree().root.get_node_or_null("HLobbies")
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
		print("[Social ERROR] Lobby social creado sin propietario confirmado.")
		if lobby.has_method("leave_async"):
			await lobby.leave_async()
		return false

	_social_lobby = lobby
	eos_mgr.social_lobby = _social_lobby
	var ok_attr: bool = await _actualizar_atributos_social_lobby()
	if not ok_attr:
		print("[Social ERROR] No se pudieron publicar los atributos iniciales del lobby social.")
	return ok_attr


func _actualizar_atributos_social_lobby() -> bool:
	if not is_instance_valid(_social_lobby):
		return false
	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	if not is_instance_valid(eos_mgr) or str(eos_mgr.local_product_user_id).is_empty():
		return false
	var nombre := _mi_nombre_local().left(24)
	_social_lobby.add_attribute("PLAYER_NAME", nombre, EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("PLAYER_NAME_LOWER", nombre.to_lower(), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("PUID", str(eos_mgr.local_product_user_id), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_REQS", JSON.stringify(_solicitudes_enviadas.slice(0, 6)), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_ACKS", JSON.stringify(_acks_enviados.slice(0, 6)), EOS.Lobby.LobbyAttributeVisibility.Public)
	_social_lobby.add_attribute("OUT_INV", JSON.stringify(_invitacion_saliente), EOS.Lobby.LobbyAttributeVisibility.Public)
	var ok_upd: bool = await _social_lobby.update_async()
	if ok_upd:
		print("[Social] Atributos publicados: name=%s reqs=%d inv=%s" % [nombre, _solicitudes_enviadas.size(), str(not _invitacion_saliente.is_empty())])
	else:
		print("[Social ERROR] Falló update_async() en lobby social.")
	return ok_upd


func sincronizar_social(forzar_ui: bool = false) -> void:
	if _sincronizando or not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	var hlobbies := menu.get_tree().root.get_node_or_null("HLobbies")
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
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		_sincronizando = false
		return

	var mi_puid := str(eos_mgr.local_product_user_id)
	var ahora: int = int(Time.get_unix_time_from_system())
	var nuevos_jugadores: Array[Dictionary] = []
	var nuevas_reqs: Array[Dictionary] = []
	var nuevas_invs: Array[Dictionary] = []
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

			# Leer solicitudes entrantes
			var reqs_json := _attr(lobby, "OUT_REQS")
			if not reqs_json.is_empty():
				var parsed = JSON.parse_string(reqs_json)
				if typeof(parsed) == TYPE_ARRAY:
					for r in parsed:
						if typeof(r) == TYPE_DICTIONARY and str(r.get("to", "")) == mi_puid:
							if not _rechazados_reqs.has(puid) and AmigosManagerScript.buscar_por_puid(puid).is_empty():
								nuevas_reqs.append({
									"from_puid": puid,
									"from_name": str(r.get("from_name", p_name))
								})

			# Leer aceptaciones de amistad (OUT_ACKS) -> agregar automáticamente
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

			# Leer invitación a partida
			var inv_json := _attr(lobby, "OUT_INV")
			if not inv_json.is_empty():
				var parsed_inv = JSON.parse_string(inv_json)
				if typeof(parsed_inv) == TYPE_DICTIONARY and str(parsed_inv.get("to", "")) == mi_puid:
					var host_puid := str(parsed_inv.get("host_puid", puid))
					var inv_ts := int(parsed_inv.get("ts", 0))
					var clave_inv := host_puid + "_" + str(inv_ts)
					if not _rechazados_invs.has(clave_inv) and (inv_ts == 0 or absi(ahora - inv_ts) <= INVITE_TTL_SECONDS):
						nuevas_invs.append({
							"from_puid": puid,
							"from_name": str(parsed_inv.get("from_name", p_name)),
							"host_puid": host_puid,
							"ts": inv_ts,
							"clave": clave_inv
						})

	_jugadores_activos = nuevos_jugadores
	_solicitudes_entrantes = nuevas_reqs
	_invitaciones_entrantes = nuevas_invs

	if amigos_actualizados and is_instance_valid(menu.amigos_opciones_ctrl):
		menu.amigos_opciones_ctrl._actualizar_lista_amigos()

	_actualizar_badge_y_toast()
	if forzar_ui or (is_instance_valid(panel_buzon) and panel_buzon.visible):
		_renderizar_buzon()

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


func _actualizar_badge_y_toast() -> void:
	var total := _solicitudes_entrantes.size() + _invitaciones_entrantes.size()
	if is_instance_valid(_badge_buzon):
		_badge_buzon.visible = total > 0
		_badge_buzon.text = str(total)

	if is_instance_valid(_toast_invitacion):
		var en_lobby: bool = is_instance_valid(menu.panel_lobby) and menu.panel_lobby.visible
		if not _invitaciones_entrantes.is_empty() and not en_lobby:
			_invitacion_toast_actual = _invitaciones_entrantes[0]
			if is_instance_valid(_lbl_toast_invitacion):
				_lbl_toast_invitacion.text = "📨 %s te invitó a jugar" % str(_invitacion_toast_actual.get("from_name", "Un amigo"))
			_toast_invitacion.visible = true
		else:
			_toast_invitacion.visible = false


func _renderizar_buzon() -> void:
	_renderizar_invitaciones()
	_renderizar_solicitudes()
	_renderizar_busqueda()
	if is_instance_valid(_lbl_estado_buzon):
		_lbl_estado_buzon.text = "Jugadores activos: %d  ·  Invitaciones: %d  ·  Solicitudes: %d" % [_jugadores_activos.size(), _invitaciones_entrantes.size(), _solicitudes_entrantes.size()]


func _limpiar_hijos(cont: Node) -> void:
	if not is_instance_valid(cont):
		return
	for c in cont.get_children():
		c.queue_free()


func _renderizar_invitaciones() -> void:
	_limpiar_hijos(_vbox_invitaciones)
	if _invitaciones_entrantes.is_empty():
		var lbl := Label.new()
		lbl.text = "Sin invitaciones pendientes."
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.8))
		_vbox_invitaciones.add_child(lbl)
		return

	for inv in _invitaciones_entrantes:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_vbox_invitaciones.add_child(hbox)

		var lbl := Label.new()
		lbl.text = "🎮 %s te invita a jugar" % str(inv.get("from_name", "Jugador"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(lbl)

		var inv_copia: Dictionary = inv
		var btn_ok := Button.new()
		btn_ok.text = "✓ Aceptar"
		btn_ok.custom_minimum_size = Vector2(105, 34)
		btn_ok.pressed.connect(func(): _aceptar_invitacion(inv_copia))
		hbox.add_child(btn_ok)

		var btn_no := Button.new()
		btn_no.text = "✕ Rechazar"
		btn_no.custom_minimum_size = Vector2(105, 34)
		btn_no.pressed.connect(func(): _rechazar_invitacion(inv_copia))
		hbox.add_child(btn_no)


func _renderizar_solicitudes() -> void:
	_limpiar_hijos(_vbox_solicitudes)
	if _solicitudes_entrantes.is_empty():
		var lbl := Label.new()
		lbl.text = "Sin solicitudes de amistad pendientes."
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.8))
		_vbox_solicitudes.add_child(lbl)
		return

	for req in _solicitudes_entrantes:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_vbox_solicitudes.add_child(hbox)

		var lbl := Label.new()
		lbl.text = "👋 %s quiere ser tu amigo" % str(req.get("from_name", "Jugador"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(lbl)

		var req_copia: Dictionary = req
		var btn_ok := Button.new()
		btn_ok.text = "✓ Aceptar"
		btn_ok.custom_minimum_size = Vector2(105, 34)
		btn_ok.pressed.connect(func(): _aceptar_solicitud_amistad(req_copia))
		hbox.add_child(btn_ok)

		var btn_no := Button.new()
		btn_no.text = "✕ Rechazar"
		btn_no.custom_minimum_size = Vector2(105, 34)
		btn_no.pressed.connect(func(): _rechazar_solicitud_amistad(req_copia))
		hbox.add_child(btn_no)


func _renderizar_busqueda() -> void:
	_limpiar_hijos(_vbox_resultados_busqueda)
	var filtro := _input_buscar_jugador.text.strip_edges().to_lower() if is_instance_valid(_input_buscar_jugador) else ""
	var filtrados: Array[Dictionary] = []
	for j in _jugadores_activos:
		var nom_low := str(j.get("nombre", "")).to_lower()
		if filtro.is_empty() or nom_low.contains(filtro):
			filtrados.append(j)

	if filtrados.is_empty():
		var lbl := Label.new()
		lbl.text = "No se encontraron jugadores activos con ese nombre." if not filtro.is_empty() else "No hay otros jugadores activos conectados en este momento."
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.8))
		_vbox_resultados_busqueda.add_child(lbl)
		return

	for j in filtrados:
		var puid := str(j.get("puid", ""))
		var nombre := str(j.get("nombre", "Jugador"))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_vbox_resultados_busqueda.add_child(hbox)

		var lbl := Label.new()
		lbl.text = "👤 " + nombre
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(lbl)

		var ya_amigo := not AmigosManagerScript.buscar_por_puid(puid).is_empty()
		var ya_enviada := false
		for s in _solicitudes_enviadas:
			if str(s.get("to", "")) == puid:
				ya_enviada = true
				break

		var btn_add := Button.new()
		btn_add.custom_minimum_size = Vector2(130, 34)
		if ya_amigo:
			btn_add.text = "✓ Amigo"
			btn_add.disabled = true
		elif ya_enviada:
			btn_add.text = "⏳ Enviada"
			btn_add.disabled = true
		else:
			btn_add.text = "➕ Agregar"
			btn_add.pressed.connect(func():
				_enviar_solicitud_amistad(puid, nombre)
				btn_add.text = "⏳ Enviada"
				btn_add.disabled = true
			)
		hbox.add_child(btn_add)


func _enviar_solicitud_amistad(target_puid: String, target_name: String) -> void:
	for s in _solicitudes_enviadas:
		if str(s.get("to", "")) == target_puid:
			return
	_solicitudes_enviadas.append({
		"to": target_puid,
		"from_name": _mi_nombre_local(),
		"ts": int(Time.get_unix_time_from_system())
	})
	await _actualizar_atributos_social_lobby()
	if is_instance_valid(_lbl_estado_buzon):
		_lbl_estado_buzon.text = "✓ Solicitud enviada a " + target_name


func _aceptar_solicitud_amistad(req: Dictionary) -> void:
	var from_puid := str(req.get("from_puid", ""))
	var from_name := str(req.get("from_name", "Amigo"))
	if from_puid.is_empty():
		return
	AmigosManagerScript.agregar_o_actualizar(from_name, from_puid)
	if is_instance_valid(menu.amigos_opciones_ctrl):
		menu.amigos_opciones_ctrl._actualizar_lista_amigos()

	var ya_ack := false
	for a in _acks_enviados:
		if str(a.get("to", "")) == from_puid:
			ya_ack = true
			break
	if not ya_ack:
		_acks_enviados.append({"to": from_puid, "from_name": _mi_nombre_local()})
	await _actualizar_atributos_social_lobby()

	_solicitudes_entrantes = _solicitudes_entrantes.filter(func(r): return str(r.get("from_puid", "")) != from_puid)
	_actualizar_badge_y_toast()
	_renderizar_buzon()


func _rechazar_solicitud_amistad(req: Dictionary) -> void:
	var from_puid := str(req.get("from_puid", ""))
	if not from_puid.is_empty():
		_rechazados_reqs[from_puid] = true
	_solicitudes_entrantes = _solicitudes_entrantes.filter(func(r): return str(r.get("from_puid", "")) != from_puid)
	_actualizar_badge_y_toast()
	_renderizar_buzon()


func invitar_amigo_a_partida(target_puid: String, target_name: String) -> void:
	if target_puid.is_empty() or not is_instance_valid(menu.matchmaking_ctrl):
		return
	await _asegurar_social_lobby()

	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	var mi_puid := str(eos_mgr.local_product_user_id) if is_instance_valid(eos_mgr) else ""

	# Crear sala privada si aún no estamos en una sala activa
	var ya_en_sala: bool = is_instance_valid(menu.panel_lobby) and menu.panel_lobby.visible and is_instance_valid(eos_mgr) and is_instance_valid(eos_mgr.current_lobby)
	if not ya_en_sala:
		var ok: bool = await menu.matchmaking_ctrl.crear_sala_eos_programatica("Sala de " + _mi_nombre_local(), true)
		if not ok:
			return

	_invitacion_saliente = {
		"to": target_puid,
		"from_name": _mi_nombre_local(),
		"host_puid": mi_puid,
		"ts": int(Time.get_unix_time_from_system())
	}
	var ok_pub: bool = await _actualizar_atributos_social_lobby()
	if is_instance_valid(menu.lobby_ctrl) and is_instance_valid(menu.lobby_ctrl.lbl_estado_lobby_live):
		if ok_pub:
			menu.lobby_ctrl.lbl_estado_lobby_live.text = "📨 Invitación enviada a %s. Esperando respuesta..." % target_name
		else:
			menu.lobby_ctrl.lbl_estado_lobby_live.text = "⚠️ No se pudo enviar la invitación por EOS. Intenta de nuevo."


func _aceptar_invitacion(inv: Dictionary) -> void:
	var host_puid := str(inv.get("host_puid", ""))
	var clave := str(inv.get("clave", ""))
	if not clave.is_empty():
		_rechazados_invs[clave] = true
	if is_instance_valid(_toast_invitacion):
		_toast_invitacion.visible = false
	_invitaciones_entrantes = _invitaciones_entrantes.filter(func(i): return str(i.get("clave", "")) != clave)
	_actualizar_badge_y_toast()
	if not host_puid.is_empty() and is_instance_valid(menu.matchmaking_ctrl):
		await menu.matchmaking_ctrl.unirse_a_lobby_por_puid(host_puid)


func _rechazar_invitacion(inv: Dictionary) -> void:
	var clave := str(inv.get("clave", ""))
	if not clave.is_empty():
		_rechazados_invs[clave] = true
	_invitaciones_entrantes = _invitaciones_entrantes.filter(func(i): return str(i.get("clave", "")) != clave)
	_actualizar_badge_y_toast()
	_renderizar_buzon()
