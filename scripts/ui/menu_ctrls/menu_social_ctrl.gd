extends Node
class_name MenuSocialCtrl

const AmigosManagerScript = preload("res://scripts/core/amigos_manager.gd")
const ScrollTactilMobileScript = preload("res://scripts/ui/scroll_tactil_mobile.gd")

var menu: Control
var panel_buzon: Panel = null

# UI TopRightBar (Botón de correo ✉)
var _btn_buzon_top: Button = null
var _badge_buzon: Label = null

# UI PanelBuzon
var _input_buscar_jugador: LineEdit = null
var _lbl_estado_buzon: Label = null
var _hbox_dm_rapido: HBoxContainer = null
var _lbl_dm_destino: Label = null
var _input_dm_texto: LineEdit = null
var _dm_target_puid: String = ""
var _dm_target_name: String = ""

var _vbox_mensajes_directos: VBoxContainer = null
var _vbox_resultados_busqueda: VBoxContainer = null
var _vbox_invitaciones: VBoxContainer = null
var _vbox_solicitudes: VBoxContainer = null


func _social_mgr() -> Node:
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return null
	return menu.get_tree().root.get_node_or_null("SocialNotificacionesManager")


func init(p_menu: Control) -> void:
	menu = p_menu
	_configurar_boton_buzon_top()
	_inicializar_panel_buzon()

	var sm := _social_mgr()
	if is_instance_valid(sm):
		if sm.has_signal("social_actualizado") and not sm.social_actualizado.is_connected(_on_social_actualizado):
			sm.social_actualizado.connect(_on_social_actualizado)
		if sm.has_signal("amigos_actualizados_social") and not sm.amigos_actualizados_social.is_connected(_on_amigos_actualizados):
			sm.amigos_actualizados_social.connect(_on_amigos_actualizados)
		if sm.has_signal("invitacion_aceptada_en_menu") and not sm.invitacion_aceptada_en_menu.is_connected(_on_invitacion_aceptada):
			sm.invitacion_aceptada_en_menu.connect(_on_invitacion_aceptada)

		_actualizar_badge()
		_renderizar_buzon()

		if sm.has_method("consumir_invitacion_pendiente_puid"):
			var puid_pendiente: String = str(sm.consumir_invitacion_pendiente_puid())
			if not puid_pendiente.is_empty():
				call_deferred("_on_invitacion_aceptada", puid_pendiente)

		if sm.has_method("sincronizar_social"):
			sm.call_deferred("sincronizar_social", true)


func _on_social_actualizado() -> void:
	_actualizar_badge()
	if is_instance_valid(panel_buzon) and panel_buzon.visible:
		_renderizar_buzon()


func _on_amigos_actualizados() -> void:
	if is_instance_valid(menu) and is_instance_valid(menu.amigos_opciones_ctrl):
		menu.amigos_opciones_ctrl._actualizar_lista_amigos()


func _on_invitacion_aceptada(host_puid: String) -> void:
	if not host_puid.is_empty() and is_instance_valid(menu) and is_instance_valid(menu.matchmaking_ctrl):
		await menu.matchmaking_ctrl.unirse_a_lobby_por_puid(host_puid)


func _configurar_boton_buzon_top() -> void:
	_btn_buzon_top = menu.get_node_or_null("TopRightBar/RowButtons/BtnAmigosTop") as Button
	if not is_instance_valid(_btn_buzon_top):
		return
	_btn_buzon_top.text = "✉"
	_btn_buzon_top.tooltip_text = "Buzón de Correo, Mensajes, Solicitudes y Buscar Jugadores"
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
	_badge_buzon.add_theme_font_size_override(&"font_size", 14)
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
	panel_buzon.clip_contents = true
	panel_buzon.anchor_left = 0.04
	panel_buzon.anchor_top = 0.05
	panel_buzon.anchor_right = 0.96
	panel_buzon.anchor_bottom = 0.95
	panel_buzon.offset_left = 0
	panel_buzon.offset_top = 0
	panel_buzon.offset_right = 0
	panel_buzon.offset_bottom = 0
	menu.add_child(panel_buzon)
	menu.panel_buzon = panel_buzon

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_top = 18
	vbox.offset_right = -24
	vbox.offset_bottom = -18
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel_buzon.add_child(vbox)

	# 1. Cabecera: Título + Buscador + Actualizar
	var hbox_top := HBoxContainer.new()
	hbox_top.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox_top)

	var title := Label.new()
	title.text = "✉  Buzón y Jugadores"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 36)
	hbox_top.add_child(title)

	_input_buscar_jugador = LineEdit.new()
	_input_buscar_jugador.placeholder_text = "Buscar jugador..."
	_input_buscar_jugador.custom_minimum_size = Vector2(260, 54)
	_input_buscar_jugador.add_theme_font_size_override("font_size", 20)
	_input_buscar_jugador.text_changed.connect(func(_t: String): _renderizar_busqueda())
	_input_buscar_jugador.text_submitted.connect(func(_t: String): sincronizar_social(true))
	hbox_top.add_child(_input_buscar_jugador)

	var btn_buscar := Button.new()
	btn_buscar.text = "🔍 Buscar"
	btn_buscar.custom_minimum_size = Vector2(140, 54)
	btn_buscar.add_theme_font_size_override("font_size", 20)
	btn_buscar.pressed.connect(func(): sincronizar_social(true))
	hbox_top.add_child(btn_buscar)

	var btn_refrescar := Button.new()
	btn_refrescar.text = "🔄 Actualizar"
	btn_refrescar.custom_minimum_size = Vector2(185, 54)
	btn_refrescar.add_theme_font_size_override("font_size", 20)
	btn_refrescar.pressed.connect(func(): sincronizar_social(true))
	hbox_top.add_child(btn_refrescar)

	_lbl_estado_buzon = Label.new()
	_lbl_estado_buzon.text = "Busca jugadores activos, lee mensajes directos o revisa tus solicitudes."
	_lbl_estado_buzon.add_theme_font_size_override("font_size", 19)
	_lbl_estado_buzon.add_theme_color_override("font_color", Color(0.75, 0.88, 1.0, 0.92))
	vbox.add_child(_lbl_estado_buzon)

	# Fila rápida de envío de DM dentro del buzón
	_hbox_dm_rapido = HBoxContainer.new()
	_hbox_dm_rapido.visible = false
	_hbox_dm_rapido.add_theme_constant_override("separation", 8)
	vbox.add_child(_hbox_dm_rapido)

	_lbl_dm_destino = Label.new()
	_lbl_dm_destino.text = "Para:"
	_lbl_dm_destino.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_dm_destino.add_theme_font_size_override("font_size", 19)
	_hbox_dm_rapido.add_child(_lbl_dm_destino)

	_input_dm_texto = LineEdit.new()
	_input_dm_texto.placeholder_text = "Escribe un mensaje directo..."
	_input_dm_texto.max_length = 160
	_input_dm_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_dm_texto.custom_minimum_size = Vector2(0, 56)
	_input_dm_texto.add_theme_font_size_override("font_size", 20)
	_input_dm_texto.text_submitted.connect(func(_t: String): _enviar_dm_desde_buzon())
	_hbox_dm_rapido.add_child(_input_dm_texto)

	var btn_dm_ok := Button.new()
	btn_dm_ok.text = "Enviar"
	btn_dm_ok.custom_minimum_size = Vector2(135, 56)
	btn_dm_ok.add_theme_font_size_override("font_size", 20)
	btn_dm_ok.pressed.connect(_enviar_dm_desde_buzon)
	_hbox_dm_rapido.add_child(btn_dm_ok)

	var btn_dm_cancel := Button.new()
	btn_dm_cancel.text = "✕"
	btn_dm_cancel.custom_minimum_size = Vector2(56, 56)
	btn_dm_cancel.add_theme_font_size_override("font_size", 22)
	btn_dm_cancel.pressed.connect(func(): _hbox_dm_rapido.visible = false)
	_hbox_dm_rapido.add_child(btn_dm_cancel)

	var sep_top := HSeparator.new()
	vbox.add_child(sep_top)

	# 2. Cuerpo en 2 columnas
	var hbox_cuerpo := HBoxContainer.new()
	hbox_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.add_theme_constant_override("separation", 18)
	vbox.add_child(hbox_cuerpo)

	# --- Columna Izquierda: Invitaciones, Solicitudes, Mensajes Directos ---
	var scroll_izq: ScrollContainer = ScrollTactilMobileScript.new()
	scroll_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_izq.size_flags_stretch_ratio = 1.15
	scroll_izq.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hbox_cuerpo.add_child(scroll_izq)

	var vbox_izq := VBoxContainer.new()
	vbox_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_izq.add_theme_constant_override("separation", 12)
	scroll_izq.add_child(vbox_izq)

	var lbl_sec_inv := Label.new()
	lbl_sec_inv.text = "🎮 Invitaciones a Partida"
	lbl_sec_inv.add_theme_font_size_override("font_size", 21)
	lbl_sec_inv.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40))
	vbox_izq.add_child(lbl_sec_inv)

	_vbox_invitaciones = VBoxContainer.new()
	_vbox_invitaciones.add_theme_constant_override("separation", 8)
	vbox_izq.add_child(_vbox_invitaciones)

	var lbl_sec_req := Label.new()
	lbl_sec_req.text = "👋 Solicitudes de Amistad"
	lbl_sec_req.add_theme_font_size_override("font_size", 21)
	lbl_sec_req.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	vbox_izq.add_child(lbl_sec_req)

	_vbox_solicitudes = VBoxContainer.new()
	_vbox_solicitudes.add_theme_constant_override("separation", 8)
	vbox_izq.add_child(_vbox_solicitudes)

	var lbl_sec_dm := Label.new()
	lbl_sec_dm.text = "💬 Mensajes Directos"
	lbl_sec_dm.add_theme_font_size_override("font_size", 21)
	lbl_sec_dm.add_theme_color_override("font_color", Color(0.65, 0.95, 0.85))
	vbox_izq.add_child(lbl_sec_dm)

	_vbox_mensajes_directos = VBoxContainer.new()
	_vbox_mensajes_directos.add_theme_constant_override("separation", 8)
	vbox_izq.add_child(_vbox_mensajes_directos)

	# --- Columna Derecha: Jugadores Activos y Buscador ---
	var col_der := VBoxContainer.new()
	col_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_der.size_flags_stretch_ratio = 1.0
	col_der.add_theme_constant_override("separation", 10)
	hbox_cuerpo.add_child(col_der)

	var lbl_sec_busq := Label.new()
	lbl_sec_busq.text = "🌐 Jugadores Activos"
	lbl_sec_busq.add_theme_font_size_override("font_size", 21)
	lbl_sec_busq.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	col_der.add_child(lbl_sec_busq)

	var scroll_der: ScrollContainer = ScrollTactilMobileScript.new()
	scroll_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_der.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col_der.add_child(scroll_der)

	_vbox_resultados_busqueda = VBoxContainer.new()
	_vbox_resultados_busqueda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vbox_resultados_busqueda.add_theme_constant_override("separation", 8)
	scroll_der.add_child(_vbox_resultados_busqueda)

	# 3. Pie
	var btn_volver := Button.new()
	btn_volver.text = "← Volver al Menú"
	btn_volver.custom_minimum_size = Vector2(0, 58)
	btn_volver.add_theme_font_size_override("font_size", 22)
	btn_volver.pressed.connect(func():
		menu.mostrar_panel(menu.panel_principal)
	)
	vbox.add_child(btn_volver)

	_renderizar_buzon()


func abrir_buzon() -> void:
	if is_instance_valid(panel_buzon):
		menu.mostrar_panel(panel_buzon)
		sincronizar_social(true)


func sincronizar_social(forzar_ui: bool = false) -> void:
	var sm := _social_mgr()
	if is_instance_valid(sm) and sm.has_method("sincronizar_social"):
		await sm.sincronizar_social(forzar_ui)
	_actualizar_badge()
	if forzar_ui or (is_instance_valid(panel_buzon) and panel_buzon.visible):
		_renderizar_buzon()


func _actualizar_badge() -> void:
	var sm := _social_mgr()
	var total: int = sm.obtener_total_pendientes() if is_instance_valid(sm) and sm.has_method("obtener_total_pendientes") else 0
	if is_instance_valid(_badge_buzon):
		_badge_buzon.visible = total > 0
		_badge_buzon.text = str(total)


func _renderizar_buzon() -> void:
	_renderizar_invitaciones()
	_renderizar_solicitudes()
	_renderizar_mensajes_directos()
	_renderizar_busqueda()
	var sm := _social_mgr()
	if is_instance_valid(_lbl_estado_buzon) and is_instance_valid(sm):
		_lbl_estado_buzon.text = "Activos: %d  ·  Invitaciones: %d  ·  Solicitudes: %d  ·  Mensajes: %d" % [
			sm.jugadores_activos.size(),
			sm.invitaciones_entrantes.size(),
			sm.solicitudes_entrantes.size(),
			sm.mensajes_directos_entrantes.size()
		]


func _limpiar_hijos(cont: Node) -> void:
	if not is_instance_valid(cont):
		return
	for c in cont.get_children():
		c.queue_free()


func _renderizar_invitaciones() -> void:
	_limpiar_hijos(_vbox_invitaciones)
	var sm := _social_mgr()
	var invs: Array = sm.invitaciones_entrantes if is_instance_valid(sm) else []
	if invs.is_empty():
		var lbl := Label.new()
		lbl.text = "Sin invitaciones pendientes."
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.8))
		_vbox_invitaciones.add_child(lbl)
		return

	for inv in invs:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_vbox_invitaciones.add_child(hbox)

		var lbl := Label.new()
		lbl.text = "🎮 %s te invita a jugar" % str(inv.get("from_name", "Jugador"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 20)
		hbox.add_child(lbl)

		var inv_copia: Dictionary = inv
		var btn_ok := Button.new()
		btn_ok.text = "✓ Aceptar"
		btn_ok.custom_minimum_size = Vector2(145, 52)
		btn_ok.add_theme_font_size_override("font_size", 19)
		btn_ok.pressed.connect(func():
			if is_instance_valid(sm):
				sm.aceptar_invitacion(inv_copia)
		)
		hbox.add_child(btn_ok)

		var btn_no := Button.new()
		btn_no.text = "✕ Rechazar"
		btn_no.custom_minimum_size = Vector2(145, 52)
		btn_no.add_theme_font_size_override("font_size", 19)
		btn_no.pressed.connect(func():
			if is_instance_valid(sm):
				sm.rechazar_invitacion(inv_copia)
		)
		hbox.add_child(btn_no)


func _renderizar_solicitudes() -> void:
	_limpiar_hijos(_vbox_solicitudes)
	var sm := _social_mgr()
	var reqs: Array = sm.solicitudes_entrantes if is_instance_valid(sm) else []
	if reqs.is_empty():
		var lbl := Label.new()
		lbl.text = "Sin solicitudes de amistad pendientes."
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.8))
		_vbox_solicitudes.add_child(lbl)
		return

	for req in reqs:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_vbox_solicitudes.add_child(hbox)

		var lbl := Label.new()
		lbl.text = "👋 %s quiere ser tu amigo" % str(req.get("from_name", "Jugador"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 20)
		hbox.add_child(lbl)

		var req_copia: Dictionary = req
		var btn_ok := Button.new()
		btn_ok.text = "✓ Aceptar"
		btn_ok.custom_minimum_size = Vector2(145, 52)
		btn_ok.add_theme_font_size_override("font_size", 19)
		btn_ok.pressed.connect(func():
			if is_instance_valid(sm):
				sm.aceptar_solicitud_amistad(req_copia)
		)
		hbox.add_child(btn_ok)

		var btn_no := Button.new()
		btn_no.text = "✕ Rechazar"
		btn_no.custom_minimum_size = Vector2(145, 52)
		btn_no.add_theme_font_size_override("font_size", 19)
		btn_no.pressed.connect(func():
			if is_instance_valid(sm):
				sm.rechazar_solicitud_amistad(req_copia)
		)
		hbox.add_child(btn_no)


func _renderizar_mensajes_directos() -> void:
	_limpiar_hijos(_vbox_mensajes_directos)
	var sm := _social_mgr()
	var dms: Array = sm.mensajes_directos_entrantes if is_instance_valid(sm) else []
	if dms.is_empty():
		var lbl := Label.new()
		lbl.text = "Sin mensajes directos recientes."
		lbl.add_theme_font_size_override("font_size", 19)
		lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.8))
		_vbox_mensajes_directos.add_child(lbl)
		return

	for dm in dms:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_vbox_mensajes_directos.add_child(hbox)

		var lbl := Label.new()
		lbl.text = "💬 %s: %s" % [str(dm.get("from_name", "Jugador")), str(dm.get("texto", ""))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 19)
		hbox.add_child(lbl)

		var from_puid := str(dm.get("from_puid", ""))
		var from_name := str(dm.get("from_name", "Jugador"))
		var dm_id := str(dm.get("id", ""))
		var btn_resp := Button.new()
		btn_resp.text = "↩"
		btn_resp.tooltip_text = "Responder a " + from_name
		btn_resp.custom_minimum_size = Vector2(56, 52)
		btn_resp.add_theme_font_size_override("font_size", 21)
		btn_resp.pressed.connect(func(): _abrir_compositor_dm(from_puid, from_name))
		hbox.add_child(btn_resp)

		var btn_del := Button.new()
		btn_del.text = "✕"
		btn_del.custom_minimum_size = Vector2(56, 52)
		btn_del.add_theme_font_size_override("font_size", 21)
		btn_del.pressed.connect(func():
			if is_instance_valid(sm):
				sm.descartar_mensaje_directo(dm_id)
		)
		hbox.add_child(btn_del)


func _renderizar_busqueda() -> void:
	_limpiar_hijos(_vbox_resultados_busqueda)
	var sm := _social_mgr()
	var activos: Array = sm.jugadores_activos if is_instance_valid(sm) else []
	var enviadas: Array = sm.solicitudes_enviadas if is_instance_valid(sm) else []

	var filtro := _input_buscar_jugador.text.strip_edges().to_lower() if is_instance_valid(_input_buscar_jugador) else ""
	var filtrados: Array[Dictionary] = []
	for j in activos:
		var nom_low := str(j.get("nombre", "")).to_lower()
		if filtro.is_empty() or nom_low.contains(filtro):
			filtrados.append(j)

	if filtrados.is_empty():
		var lbl := Label.new()
		lbl.text = "No se encontraron jugadores activos con ese nombre." if not filtro.is_empty() else "No hay otros jugadores activos conectados en este momento."
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 19)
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
		lbl.add_theme_font_size_override("font_size", 20)
		hbox.add_child(lbl)

		var btn_msg := Button.new()
		btn_msg.text = "💬"
		btn_msg.tooltip_text = "Enviar mensaje directo a " + nombre
		btn_msg.custom_minimum_size = Vector2(56, 52)
		btn_msg.add_theme_font_size_override("font_size", 21)
		btn_msg.pressed.connect(func(): _abrir_compositor_dm(puid, nombre))
		hbox.add_child(btn_msg)

		var ya_amigo := not AmigosManagerScript.buscar_por_puid(puid).is_empty()
		var ya_enviada := false
		for s in enviadas:
			if str(s.get("to", "")) == puid:
				ya_enviada = true
				break

		var btn_add := Button.new()
		btn_add.custom_minimum_size = Vector2(160, 52)
		btn_add.add_theme_font_size_override("font_size", 19)
		if ya_amigo:
			btn_add.text = "✓ Amigo"
			btn_add.disabled = true
		elif ya_enviada:
			btn_add.text = "⏳ Enviada"
			btn_add.disabled = true
		else:
			btn_add.text = "➕ Agregar"
			btn_add.pressed.connect(func():
				if is_instance_valid(sm):
					sm.enviar_solicitud_amistad(puid, nombre)
				btn_add.text = "⏳ Enviada"
				btn_add.disabled = true
			)
		hbox.add_child(btn_add)


func _abrir_compositor_dm(target_puid: String, target_name: String) -> void:
	_dm_target_puid = target_puid
	_dm_target_name = target_name
	if is_instance_valid(_lbl_dm_destino):
		_lbl_dm_destino.text = "Para %s:" % target_name
	if is_instance_valid(_hbox_dm_rapido):
		_hbox_dm_rapido.visible = true
	if is_instance_valid(_input_dm_texto):
		_input_dm_texto.text = ""
		_input_dm_texto.grab_focus()


func _enviar_dm_desde_buzon() -> void:
	if not is_instance_valid(_input_dm_texto) or _dm_target_puid.is_empty():
		return
	var texto := _input_dm_texto.text.strip_edges()
	if texto.is_empty():
		return
	var sm := _social_mgr()
	if is_instance_valid(sm):
		var ok: bool = await sm.enviar_mensaje_directo(_dm_target_puid, _dm_target_name, texto)
		if is_instance_valid(_lbl_estado_buzon):
			_lbl_estado_buzon.text = ("✓ Mensaje enviado a " + _dm_target_name) if ok else "⚠️ No se pudo enviar el mensaje."
	_hbox_dm_rapido.visible = false
	_input_dm_texto.text = ""


func invitar_amigo_a_partida(target_puid: String, target_name: String) -> void:
	if target_puid.is_empty() or not is_instance_valid(menu.matchmaking_ctrl):
		return
	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	var mi_puid := str(eos_mgr.local_product_user_id) if is_instance_valid(eos_mgr) else ""
	var red_mgr := menu.get_tree().root.get_node_or_null("RedManager")
	var mi_nom: String = str(red_mgr.nombre_jugador_local).strip_edges() if is_instance_valid(red_mgr) else "Jugador"
	if mi_nom.is_empty():
		mi_nom = "Jugador"

	var ya_en_sala: bool = is_instance_valid(menu.panel_lobby) and menu.panel_lobby.visible and is_instance_valid(eos_mgr) and is_instance_valid(eos_mgr.current_lobby)
	if not ya_en_sala:
		var ok: bool = await menu.matchmaking_ctrl.crear_sala_eos_programatica("Sala de " + mi_nom, true)
		if not ok:
			return

	var sm := _social_mgr()
	var ok_pub: bool = false
	if is_instance_valid(sm) and sm.has_method("publicar_invitacion_partida"):
		ok_pub = await sm.publicar_invitacion_partida(target_puid, target_name, mi_puid)
	if is_instance_valid(menu.lobby_ctrl) and is_instance_valid(menu.lobby_ctrl.lbl_estado_lobby_live):
		if ok_pub:
			menu.lobby_ctrl.lbl_estado_lobby_live.text = "📨 Invitación enviada a %s. Esperando respuesta..." % target_name
		else:
			menu.lobby_ctrl.lbl_estado_lobby_live.text = "⚠️ No se pudo enviar la invitación por EOS. Intenta de nuevo."
