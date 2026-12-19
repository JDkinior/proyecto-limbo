extends Node
class_name MenuNavegacionCtrl

var menu: Control
var _panel_tween: Tween = null

func init(p_menu: Control):
	menu = p_menu
	_configurar_btn_jugar_contenido()
	_conectar_senales()
	_conectar_top_right_bar()
	estilar_interfaz_general(menu)
	_inicializar_boton_reconectar()

func _configurar_btn_jugar_contenido():
	var btn_jugar := menu.get_node_or_null("PanelPrincipal/VBoxContainer/BtnJugar") as Button
	if not is_instance_valid(btn_jugar) or btn_jugar.has_node("ContenidoCTA"):
		return
	btn_jugar.text = ""
	var margin := MarginContainer.new()
	margin.name = "ContenidoCTA"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	btn_jugar.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 14)
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	margin.add_child(hbox)

	var icono_panel := PanelContainer.new()
	icono_panel.set_meta("estilo_personalizado", true)
	icono_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono_panel.custom_minimum_size = Vector2(44, 44)
	icono_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb_ico := StyleBoxFlat.new()
	sb_ico.bg_color = Color(0.24, 0.14, 0.02, 0.90)
	sb_ico.set_corner_radius_all(22)
	icono_panel.add_theme_stylebox_override(&"panel", sb_ico)
	hbox.add_child(icono_panel)

	var lbl_ico := Label.new()
	lbl_ico.set_meta("estilo_personalizado", true)
	lbl_ico.text = "▶"
	lbl_ico.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_ico.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_ico.add_theme_font_size_override(&"font_size", 18)
	lbl_ico.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.65, 1.0))
	icono_panel.add_child(lbl_ico)

	var vbox_txt := VBoxContainer.new()
	vbox_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vbox_txt.add_theme_constant_override("separation", 0)
	hbox.add_child(vbox_txt)

	var lbl_main := Label.new()
	lbl_main.set_meta("estilo_personalizado", true)
	lbl_main.text = "JUGAR PARTIDA"
	lbl_main.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_main.add_theme_font_size_override(&"font_size", 19)
	lbl_main.add_theme_color_override(&"font_color", EstiloMenuLimbo.COLOR_ORO_TEXTO)
	vbox_txt.add_child(lbl_main)

	var lbl_sub := Label.new()
	lbl_sub.set_meta("estilo_personalizado", true)
	lbl_sub.text = "COOPERATIVO · SOLITARIO"
	lbl_sub.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_sub.add_theme_font_size_override(&"font_size", 11)
	lbl_sub.add_theme_color_override(&"font_color", Color(0.32, 0.20, 0.04, 0.88))
	vbox_txt.add_child(lbl_sub)

func _conectar_top_right_bar():
	var btn_perfil := menu.get_node_or_null("TopRightBar/RowButtons/BtnPerfilTop") as Button
	if is_instance_valid(btn_perfil):
		btn_perfil.pressed.connect(func():
			if is_instance_valid(menu.amigos_opciones_ctrl):
				menu.amigos_opciones_ctrl._on_btn_perfil_pressed()
		)
	var btn_opc_top := menu.get_node_or_null("TopRightBar/RowButtons/BtnOpcionesTop") as Button
	if is_instance_valid(btn_opc_top):
		btn_opc_top.pressed.connect(_on_btn_opciones_pressed)

	var red_mgr := menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(red_mgr):
		if red_mgr.has_signal("config_red_actualizada"):
			red_mgr.config_red_actualizada.connect(_actualizar_top_right_bar)
	var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(eos_mgr):
		if eos_mgr.has_signal("login_completado"):
			eos_mgr.login_completado.connect(func(_ok): _actualizar_top_right_bar())
	_actualizar_top_right_bar()

func _actualizar_top_right_bar():
	var btn_perfil := menu.get_node_or_null("TopRightBar/RowButtons/BtnPerfilTop") as Button
	var red_mgr := menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(btn_perfil):
		var nom := "JUGADOR 1"
		if is_instance_valid(red_mgr) and not str(red_mgr.nombre_jugador_local).strip_edges().is_empty():
			nom = str(red_mgr.nombre_jugador_local).strip_edges().to_upper()
		btn_perfil.text = "👤  " + nom

	var lbl_coop := menu.get_node_or_null("TopRightBar/RowStatus/BadgeCoopTop/LabelCoopTop") as Label
	if is_instance_valid(lbl_coop):
		var eos_mgr := menu.get_tree().root.get_node_or_null("EosManager")
		if is_instance_valid(eos_mgr) and eos_mgr.is_logged_in:
			lbl_coop.text = "CO-OP: ONLINE"
			lbl_coop.add_theme_color_override(&"font_color", Color(0.72, 0.98, 0.82, 1.0))
		elif is_instance_valid(eos_mgr) and not eos_mgr.login_finished:
			lbl_coop.text = "CO-OP: CONECTANDO..."
			lbl_coop.add_theme_color_override(&"font_color", Color(1.0, 0.90, 0.55, 1.0))
		else:
			lbl_coop.text = "CO-OP: MODO LAN"
			lbl_coop.add_theme_color_override(&"font_color", Color(0.78, 0.88, 1.0, 0.95))

func _conectar_senales():
	menu.get_node("PanelPrincipal/VBoxContainer/BtnJugar").pressed.connect(_on_btn_jugar_pressed)
	menu.get_node("PanelPrincipal/VBoxContainer/BtnAmigos").pressed.connect(_on_btn_amigos_menu_pressed)
	menu.get_node("PanelPrincipal/VBoxContainer/BtnOpciones").pressed.connect(_on_btn_opciones_pressed)
	menu.get_node("PanelPrincipal/VBoxContainer/BtnSalir").pressed.connect(_on_btn_salir_pressed)

func estilar_interfaz_general(nodo: Node):
	# Estilar cabecera renovada y barra superior HUD si es la raíz del menú
	if nodo == menu:
		_estilar_header_y_hud_principal()
	EstiloMenuLimbo.estilar_arbol(nodo)

func _estilar_header_y_hud_principal():
	var title_top := menu.get_node_or_null("HeaderContainer/TitleTop") as Label
	if is_instance_valid(title_top):
		title_top.set_meta("estilo_personalizado", true)
		title_top.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	var title_main := menu.get_node_or_null("HeaderContainer/Title") as Label
	if is_instance_valid(title_main):
		title_main.set_meta("estilo_personalizado", true)
		title_main.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	var subtitle := menu.get_node_or_null("HeaderContainer/Subtitle") as Label
	if is_instance_valid(subtitle):
		subtitle.set_meta("estilo_personalizado", true)
		subtitle.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())

	for p_path in [
		"TopRightBar/RowButtons/BtnPerfilTop",
		"TopRightBar/RowButtons/BtnAmigosTop",
		"TopRightBar/RowButtons/BtnOpcionesTop",
		"TopRightBar/RowStatus/BadgeCoopTop"
	]:
		var ctrl := menu.get_node_or_null(p_path) as Control
		if is_instance_valid(ctrl):
			EstiloMenuLimbo.aplicar_pill_hud(ctrl, 22)

	# Fondo de vidrio esmerilado de capa única detrás de PanelPrincipal
	if is_instance_valid(menu.panel_principal) and not menu.panel_principal.has_node("VidrioBackdrop"):
		var sh_vidrio := load("res://shaders/ui/vidrio_hud.gdshader") as Shader
		if sh_vidrio:
			var backdrop := ColorRect.new()
			backdrop.name = "VidrioBackdrop"
			backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
			backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			backdrop.color = Color(0.10, 0.13, 0.20, 0.72)
			var sm := ShaderMaterial.new()
			sm.shader = sh_vidrio
			sm.set_shader_parameter("corner_radius", 30.0)
			sm.set_shader_parameter("panel_size", menu.panel_principal.size)
			var gfx = menu.get_node_or_null("/root/GraphicsConfigManager")
			var usar_blur: bool = gfx.esta_vidrio_blur_activo() if is_instance_valid(gfx) else true
			backdrop.material = sm if usar_blur else null
			menu.panel_principal.add_child(backdrop)
			menu.panel_principal.move_child(backdrop, 0)
			menu.panel_principal.resized.connect(func():
				if is_instance_valid(backdrop):
					sm.set_shader_parameter("panel_size", menu.panel_principal.size)
			)
			if is_instance_valid(gfx) and gfx.has_signal("configuracion_grafica_cambiada"):
				gfx.configuracion_grafica_cambiada.connect(func():
					if is_instance_valid(backdrop):
						backdrop.material = sm if gfx.esta_vidrio_blur_activo() else null
				)

func mostrar_panel(panel_activo: Panel):
	var es_principal: bool = (panel_activo == menu.panel_principal)
	menu.panel_principal.visible = es_principal
	if menu.has_node("HeaderContainer"):
		menu.get_node("HeaderContainer").visible = es_principal
	if menu.has_node("TopRightBar"):
		menu.get_node("TopRightBar").visible = es_principal
	if menu.has_node("FooterHint"):
		menu.get_node("FooterHint").visible = es_principal
	if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("set_submenu_dim"):
		var mantener_brillante: bool = es_principal or (panel_activo == menu.panel_un_jugador) or (panel_activo == menu.panel_lobby)
		menu.background_3d.set_submenu_dim(not mantener_brillante)
	if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("set_vivo_selector_offset"):
		var en_selector: bool = (panel_activo == menu.panel_un_jugador) or (panel_activo == menu.panel_lobby)
		menu.background_3d.set_vivo_selector_offset(2.15 if en_selector else 0.0, 0.40)
	menu.panel_jugar.visible = (panel_activo == menu.panel_jugar)
	menu.panel_lobby.visible = (panel_activo == menu.panel_lobby)
	menu.panel_amigos.visible = (panel_activo == menu.panel_amigos)
	menu.panel_opciones.visible = (panel_activo == menu.panel_opciones)
	if is_instance_valid(menu.panel_ajustes_controles):
		menu.panel_ajustes_controles.visible = (panel_activo == menu.panel_ajustes_controles)
	if is_instance_valid(menu.panel_ajustes_video):
		menu.panel_ajustes_video.visible = (panel_activo == menu.panel_ajustes_video)
	if is_instance_valid(menu.panel_grabacion_shorts):
		menu.panel_grabacion_shorts.visible = (panel_activo == menu.panel_grabacion_shorts)
	if is_instance_valid(menu.panel_ajustes_red):
		menu.panel_ajustes_red.visible = (panel_activo == menu.panel_ajustes_red)
	if is_instance_valid(menu.panel_ajustes_audio):
		menu.panel_ajustes_audio.visible = (panel_activo == menu.panel_ajustes_audio)
	if is_instance_valid(menu.panel_perfil):
		menu.panel_perfil.visible = (panel_activo == menu.panel_perfil)
	if is_instance_valid(menu.panel_desarrollador):
		menu.panel_desarrollador.visible = (panel_activo == menu.panel_desarrollador)
	if is_instance_valid(menu.panel_buzon):
		menu.panel_buzon.visible = (panel_activo == menu.panel_buzon)
	if is_instance_valid(menu.panel_onboarding):
		menu.panel_onboarding.visible = (panel_activo == menu.panel_onboarding)
	
	if is_instance_valid(menu.panel_modos):
		menu.panel_modos.visible = (panel_activo == menu.panel_modos)
	if is_instance_valid(menu.panel_salas):
		menu.panel_salas.visible = (panel_activo == menu.panel_salas)
	if is_instance_valid(menu.panel_un_jugador):
		menu.panel_un_jugador.visible = (panel_activo == menu.panel_un_jugador)
	if is_instance_valid(menu.panel_mapa_niveles):
		menu.panel_mapa_niveles.visible = (panel_activo == menu.panel_mapa_niveles)
		
	if panel_activo == menu.panel_un_jugador or panel_activo == menu.panel_mapa_niveles or panel_activo == menu.panel_lobby:
		if panel_activo == menu.panel_lobby and is_instance_valid(menu.lobby_ctrl) and menu.lobby_ctrl.has_method("actualizar_fondo_lobby"):
			menu.lobby_ctrl.actualizar_fondo_lobby()
		elif is_instance_valid(menu.matchmaking_ctrl) and menu.matchmaking_ctrl.has_method("_actualizar_seleccion_visual_un_jugador") and (panel_activo == menu.panel_un_jugador or not (is_instance_valid(menu.panel_mapa_niveles) and menu.panel_mapa_niveles.modo_multijugador)):
			menu.matchmaking_ctrl._actualizar_seleccion_visual_un_jugador()
		if panel_activo == menu.panel_mapa_niveles and menu.panel_mapa_niveles.has_method("desplazar_a_seleccion"):
			menu.panel_mapa_niveles.desplazar_a_seleccion()
	else:
		if menu.has_method("cambiar_color_ambiente"):
			menu.cambiar_color_ambiente(Color(0, 0, 0, 0), 0.35)
			
	if is_instance_valid(panel_activo):
		if is_instance_valid(_panel_tween) and _panel_tween.is_running():
			_panel_tween.kill()
		panel_activo.modulate.a = 0.0
		_panel_tween = menu.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_panel_tween.tween_property(panel_activo, "modulate:a", 1.0, 0.22)
		
	enfocar_primer_control_en_panel(panel_activo)

func enfocar_primer_control_en_panel(panel_activo: Panel) -> void:
	if not is_instance_valid(panel_activo) or not panel_activo.visible:
		return
		
	var control_a_enfocar: Control = null
	if panel_activo == menu.panel_principal:
		control_a_enfocar = menu.get_node_or_null("PanelPrincipal/VBoxContainer/BtnJugar")
	elif is_instance_valid(menu.panel_modos) and panel_activo == menu.panel_modos:
		control_a_enfocar = menu.btn_modo_solo if is_instance_valid(menu.btn_modo_solo) else menu.btn_modo_online
	elif is_instance_valid(menu.panel_mapa_niveles) and panel_activo == menu.panel_mapa_niveles:
		if menu.panel_mapa_niveles.has_method("obtener_boton_jugar"):
			control_a_enfocar = menu.panel_mapa_niveles.obtener_boton_jugar()
	elif is_instance_valid(menu.panel_un_jugador) and panel_activo == menu.panel_un_jugador:
		if is_instance_valid(menu.matchmaking_ctrl):
			if is_instance_valid(menu.matchmaking_ctrl.btn_iniciar_solo):
				control_a_enfocar = menu.matchmaking_ctrl.btn_iniciar_solo
			elif is_instance_valid(menu.matchmaking_ctrl.btn_card_vivo_solo):
				control_a_enfocar = menu.matchmaking_ctrl.btn_card_vivo_solo
	elif is_instance_valid(menu.panel_salas) and panel_activo == menu.panel_salas:
		control_a_enfocar = menu.btn_crear_sala if is_instance_valid(menu.btn_crear_sala) else menu.btn_refrescar_salas
	elif panel_activo == menu.panel_jugar:
		control_a_enfocar = menu.panel_jugar.find_child("BtnHost", true, false) as Control
	elif panel_activo == menu.panel_lobby:
		if is_instance_valid(menu.lobby_ctrl):
			if is_instance_valid(menu.lobby_ctrl.btn_iniciar_lobby_live) and menu.lobby_ctrl.btn_iniciar_lobby_live.visible and not menu.lobby_ctrl.btn_iniciar_lobby_live.disabled:
				control_a_enfocar = menu.lobby_ctrl.btn_iniciar_lobby_live
			elif is_instance_valid(menu.lobby_ctrl.btn_listo_lobby_live) and menu.lobby_ctrl.btn_listo_lobby_live.visible and not menu.lobby_ctrl.btn_listo_lobby_live.disabled:
				control_a_enfocar = menu.lobby_ctrl.btn_listo_lobby_live
			elif is_instance_valid(menu.lobby_ctrl.btn_zona_vivo_lobby):
				control_a_enfocar = menu.lobby_ctrl.btn_zona_vivo_lobby
	elif panel_activo == menu.panel_amigos:
		var btn_vol_am := menu.panel_amigos.find_child("BtnVolver", true, false) as Control
		control_a_enfocar = btn_vol_am
	elif panel_activo == menu.panel_opciones:
		control_a_enfocar = menu.btn_ajustes_controles if is_instance_valid(menu.btn_ajustes_controles) else menu.btn_vibracion
	elif is_instance_valid(menu.panel_perfil) and panel_activo == menu.panel_perfil:
		control_a_enfocar = _buscar_primer_boton_enfocable(menu.panel_perfil)
	elif is_instance_valid(menu.panel_ajustes_controles) and panel_activo == menu.panel_ajustes_controles:
		control_a_enfocar = menu.btn_mapear_control if is_instance_valid(menu.btn_mapear_control) else menu.btn_volver_controles
	elif is_instance_valid(menu.panel_ajustes_video) and panel_activo == menu.panel_ajustes_video:
		control_a_enfocar = menu.btn_fullscreen if (is_instance_valid(menu.btn_fullscreen) and menu.btn_fullscreen.visible) else menu.btn_escala_render
	elif is_instance_valid(menu.panel_grabacion_shorts) and panel_activo == menu.panel_grabacion_shorts:
		control_a_enfocar = menu.btn_guia_shorts if is_instance_valid(menu.btn_guia_shorts) else menu.btn_volver_grabacion
	elif is_instance_valid(menu.panel_ajustes_red) and panel_activo == menu.panel_ajustes_red:
		control_a_enfocar = _buscar_primer_boton_enfocable(menu.panel_ajustes_red)
	elif is_instance_valid(menu.panel_ajustes_audio) and panel_activo == menu.panel_ajustes_audio:
		control_a_enfocar = _buscar_primer_boton_enfocable(menu.panel_ajustes_audio)
	elif is_instance_valid(menu.panel_desarrollador) and panel_activo == menu.panel_desarrollador:
		control_a_enfocar = _buscar_primer_boton_enfocable(menu.panel_desarrollador)
	elif is_instance_valid(menu.panel_buzon) and panel_activo == menu.panel_buzon:
		control_a_enfocar = _buscar_primer_boton_enfocable(menu.panel_buzon)
	elif is_instance_valid(menu.panel_onboarding) and panel_activo == menu.panel_onboarding:
		control_a_enfocar = _buscar_primer_boton_enfocable(menu.panel_onboarding)
		
	if is_instance_valid(control_a_enfocar) and control_a_enfocar.is_visible_in_tree() and (not (control_a_enfocar is Button) or not control_a_enfocar.disabled):
		control_a_enfocar.grab_focus()
	else:
		var primer_btn = _buscar_primer_boton_enfocable(panel_activo)
		if is_instance_valid(primer_btn):
			primer_btn.grab_focus()

func _buscar_primer_boton_enfocable(nodo: Node) -> Button:
	if nodo is Button and nodo.is_visible_in_tree() and not nodo.disabled:
		return nodo
	for hijo in nodo.get_children():
		var res = _buscar_primer_boton_enfocable(hijo)
		if res != null:
			return res
	return null

func _inicializar_boton_reconectar():
	var red_mgr = menu.get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr) and red_mgr.puede_reconectarse:
		if not is_instance_valid(menu.btn_reconectar):
			menu.btn_reconectar = Button.new()
			menu.btn_reconectar.name = "BtnReconectar"
			var rol = " (Jugador Vivo)" if red_mgr.ultimo_personaje == "jugador" else (" (Fantasma)" if red_mgr.ultimo_personaje == "fantasma" else "")
			menu.btn_reconectar.text = "🔄 Reconectarse a Partida" + rol
			menu.btn_reconectar.custom_minimum_size = Vector2(0, 48)
			menu.btn_reconectar.add_theme_color_override("font_color", Color(0.3, 0.95, 0.5))
			menu.btn_reconectar.add_theme_font_size_override("font_size", 16)
			menu.btn_reconectar.pressed.connect(_on_btn_reconectar_pressed)
			var vbox = menu.panel_principal.get_node_or_null("VBoxContainer")
			if vbox:
				vbox.add_child(menu.btn_reconectar)
				vbox.move_child(menu.btn_reconectar, 3)
			estilar_interfaz_general(menu.btn_reconectar)

func _on_btn_reconectar_pressed():
	print("[MenuInicio] Botón Reconectarse presionado. Iniciando reconexión...")
	var red_mgr = menu.get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr):
		red_mgr.reconectar_a_partida()

func _on_btn_jugar_pressed():
	if is_instance_valid(menu.panel_modos):
		mostrar_panel(menu.panel_modos)
	elif menu.matchmaking_ctrl != null:
		menu.matchmaking_ctrl._on_btn_modo_online_pressed()

func _on_btn_amigos_menu_pressed():
	mostrar_panel(menu.panel_amigos)
	if menu.amigos_opciones_ctrl != null:
		menu.amigos_opciones_ctrl._actualizar_lista_amigos()
		menu.amigos_opciones_ctrl.buscar_amigos_activos()

func _on_btn_opciones_pressed():
	mostrar_panel(menu.panel_opciones)

func _on_btn_salir_pressed():
	menu.get_tree().quit()
