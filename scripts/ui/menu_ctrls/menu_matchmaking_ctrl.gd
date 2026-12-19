extends Node
class_name MenuMatchmakingCtrl

const CatalogoNiveles = preload("res://scripts/core/catalogo_niveles.gd")
const AmigosManagerScript = preload("res://scripts/core/amigos_manager.gd")

var menu: Control
var _firebase_sala_ids: Array = []
var _eos_lobbies: Array = []
var _eos_refresh_timer: Timer
var _buscando_salas: bool = false
var _uniendose_a_sala: bool = false

var lbl_estado_eos_salas: Label
var btn_reintentar_eos_salas: Button
var chk_sala_privada: CheckButton
var codigo_sala_input: LineEdit
var btn_unirse_codigo: Button
var chk_relay_salas: CheckButton
var lbl_estado_lan: Label
var btn_partida_rapida_modos: Button
var btn_partida_rapida_salas: Button
var btn_host_lan: Button
var btn_conectar_lan: Button
var btn_volver_jugar: Button
var _buscando_partida_rapida: bool = false

# Variables para Modo Un Jugador (Selección 3D en Vivo y Mapa de Niveles)
var personaje_seleccionado_solo: String = ""
var _tiempo_anim_flecha_solo: float = 0.0

var flecha_vivo_solo: Label
var flecha_fantasma_solo: Label
var lbl_subtitulo_solo: Label
var btn_card_vivo_solo: Button
var btn_card_fantasma_solo: Button
var btn_iniciar_solo: Button

# El bucket se fija en CreateLobbyOptions, antes de cualquier actualización de
# metadatos. Es la fuente de verdad de compatibilidad entre builds.
const EOS_LOBBY_BUCKET_ID := "limbop2pv1"
const LOBBY_OWNER_READY_TIMEOUT_SECONDS := 5.0

func init(p_menu: Control):
	menu = p_menu
	_eos_refresh_timer = Timer.new()
	_eos_refresh_timer.wait_time = 5.0
	_eos_refresh_timer.timeout.connect(_on_eos_refresh_timeout)
	menu.add_child(_eos_refresh_timer)
	
	_inicializar_nuevos_paneles()
	_conectar_senales()

func _conectar_senales():
	if is_instance_valid(btn_host_lan):
		btn_host_lan.pressed.connect(_on_btn_host_pressed)
	if is_instance_valid(btn_conectar_lan):
		btn_conectar_lan.pressed.connect(_on_btn_conectar_pressed)
	if is_instance_valid(menu.quick_join_option):
		menu.quick_join_option.item_selected.connect(_on_quick_join_option_item_selected)
	if is_instance_valid(btn_volver_jugar):
		btn_volver_jugar.pressed.connect(_on_btn_volver_jugar_pressed)
	
	if is_instance_valid(menu.get_tree().root.get_node_or_null("RedManager")):
		var RedManager = menu.get_tree().root.get_node("RedManager")
		RedManager.lan_server_found.connect(_on_lan_server_found)
		if RedManager.has_signal("lan_servers_updated"):
			RedManager.lan_servers_updated.connect(func(_s): _actualizar_servidores_lan())
		if RedManager.has_signal("config_red_actualizada"):
			RedManager.config_red_actualizada.connect(_actualizar_estado_eos_salas)

	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(EosManager):
		if EosManager.has_signal("login_completado"):
			EosManager.login_completado.connect(func(_ok): _actualizar_estado_eos_salas())
		if EosManager.has_signal("relay_mode_cambiado"):
			EosManager.relay_mode_cambiado.connect(func(mode: int):
				if is_instance_valid(chk_relay_salas):
					chk_relay_salas.set_pressed_no_signal(mode == 2)
				_actualizar_estado_eos_salas()
			)

func _inicializar_nuevos_paneles():
	var style_panel = menu.panel_principal.get_theme_stylebox("panel")
	var sample_btn = menu.get_node("PanelPrincipal/VBoxContainer/BtnJugar")
	var style_btn_normal = sample_btn.get_theme_stylebox("normal")
	var style_btn_hover = sample_btn.get_theme_stylebox("hover")
	var style_btn_pressed = sample_btn.get_theme_stylebox("pressed")
	var style_btn_disabled = sample_btn.get_theme_stylebox("disabled")
	var style_input = menu.get_node("PanelAmigos/VBoxContainer/HBoxAdd/AmigoNombreInput").get_theme_stylebox("normal")
	
	# 1. PANEL SELECCIÓN DE MODOS (UN JUGADOR VS MULTIJUGADOR)
	menu.panel_modos = Panel.new()
	menu.panel_modos.name = "PanelModos"
	menu.panel_modos.visible = false
	menu.panel_modos.clip_contents = true
	menu.panel_modos.add_theme_stylebox_override("panel", style_panel)
	menu.add_child(menu.panel_modos)
	
	menu.panel_modos.anchor_left = 0.04
	menu.panel_modos.anchor_right = 0.96
	menu.panel_modos.anchor_top = 0.05
	menu.panel_modos.anchor_bottom = 0.95
	menu.panel_modos.offset_left = 0
	menu.panel_modos.offset_top = 0
	menu.panel_modos.offset_bottom = 0
	menu.panel_modos.offset_right = 0
	
	var vbox_modos = VBoxContainer.new()
	vbox_modos.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_modos.offset_left = 26
	vbox_modos.offset_top = 20
	vbox_modos.offset_right = -26
	vbox_modos.offset_bottom = -20
	vbox_modos.add_theme_constant_override("separation", 12)
	vbox_modos.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.panel_modos.add_child(vbox_modos)
	
	var title_modos = Label.new()
	title_modos.text = "✦ SELECCIONAR MODO DE JUEGO ✦"
	title_modos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_modos.add_theme_font_size_override("font_size", 32)
	vbox_modos.add_child(title_modos)
	
	var subt_modos = Label.new()
	subt_modos.text = "Elige la modalidad para adentrarte en el mundo de Limbo"
	subt_modos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subt_modos.add_theme_color_override("font_color", Color(0.75, 0.8, 0.95))
	subt_modos.add_theme_font_size_override("font_size", 18)
	vbox_modos.add_child(subt_modos)
	
	var sep_modos = HSeparator.new()
	vbox_modos.add_child(sep_modos)
	
	# Contenedor Horizontal con dos tarjetas (Un Jugador & Multijugador)
	var hbox_cards = HBoxContainer.new()
	hbox_cards.add_theme_constant_override("separation", 16)
	hbox_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox_modos.add_child(hbox_cards)
	
	# --- TARJETA 1: UN JUGADOR ---
	var card_solo = PanelContainer.new()
	card_solo.set_meta("estilo_personalizado", true)
	card_solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_solo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style_card_solo = EstiloMenuLimbo.crear_panel_vidrio(20, 0.45, Color(0.06, 0.11, 0.20), Color(0.35, 0.80, 1.0, 0.72), 2)
	card_solo.add_theme_stylebox_override("panel", style_card_solo)
	hbox_cards.add_child(card_solo)
	
	var vbox_card_solo = VBoxContainer.new()
	vbox_card_solo.add_theme_constant_override("separation", 10)
	vbox_card_solo.alignment = BoxContainer.ALIGNMENT_CENTER
	card_solo.add_child(vbox_card_solo)
	
	var lbl_solo_title = Label.new()
	lbl_solo_title.text = "🎮 UN JUGADOR"
	lbl_solo_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_solo_title.add_theme_font_size_override("font_size", 24)
	lbl_solo_title.add_theme_color_override("font_color", Color(0.35, 0.85, 1.0))
	vbox_card_solo.add_child(lbl_solo_title)
	
	var lbl_solo_tag = Label.new()
	lbl_solo_tag.text = "(Modo Solitario / Pruebas)"
	lbl_solo_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_solo_tag.add_theme_font_size_override("font_size", 15)
	lbl_solo_tag.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0, 0.85))
	vbox_card_solo.add_child(lbl_solo_tag)
	
	var lbl_solo_desc = Label.new()
	lbl_solo_desc.text = "Limbo está concebido como una experiencia cooperativa para dos personas. Este modo te permite explorar y superar los niveles controlando ambos planos en solitario, aunque la aventura alcanza su mayor esplendor jugando en pareja."
	lbl_solo_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_solo_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_solo_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_solo_desc.add_theme_font_size_override("font_size", 17)
	lbl_solo_desc.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	vbox_card_solo.add_child(lbl_solo_desc)
	
	menu.btn_modo_solo = Button.new()
	menu.btn_modo_solo.text = "Jugar en Solitario →"
	menu.btn_modo_solo.custom_minimum_size = Vector2(0, 54)
	menu.btn_modo_solo.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_modo_solo.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_modo_solo.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_modo_solo.add_theme_font_size_override("font_size", 20)
	menu.btn_modo_solo.pressed.connect(_on_btn_modo_solo_pressed)
	vbox_card_solo.add_child(menu.btn_modo_solo)
	
	# --- TARJETA 2: MULTIJUGADOR ---
	var card_multi = PanelContainer.new()
	card_multi.set_meta("estilo_personalizado", true)
	card_multi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_multi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style_card_multi = EstiloMenuLimbo.crear_panel_vidrio(20, 0.45, Color(0.12, 0.10, 0.06), Color(1.0, 0.80, 0.30, 0.78), 2)
	card_multi.add_theme_stylebox_override("panel", style_card_multi)
	hbox_cards.add_child(card_multi)
	
	var vbox_card_multi = VBoxContainer.new()
	vbox_card_multi.add_theme_constant_override("separation", 10)
	vbox_card_multi.alignment = BoxContainer.ALIGNMENT_CENTER
	card_multi.add_child(vbox_card_multi)
	
	var lbl_multi_title = Label.new()
	lbl_multi_title.text = "👥 MULTIJUGADOR"
	lbl_multi_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_multi_title.add_theme_font_size_override("font_size", 24)
	lbl_multi_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vbox_card_multi.add_child(lbl_multi_title)
	
	var lbl_multi_tag = Label.new()
	lbl_multi_tag.text = "(Cooperativo 2 Jugadores)"
	lbl_multi_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_multi_tag.add_theme_font_size_override("font_size", 15)
	lbl_multi_tag.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6, 0.85))
	vbox_card_multi.add_child(lbl_multi_tag)
	
	var lbl_multi_desc = Label.new()
	lbl_multi_desc.text = "Disfruta la experiencia cooperativa definitiva sincronizando tus habilidades con otro jugador en tiempo real. Conéctate con tu compañero mediante Red Local (LAN) o a través de Internet (Online P2P con salas personalizadas)."
	lbl_multi_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_multi_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_multi_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_multi_desc.add_theme_font_size_override("font_size", 17)
	lbl_multi_desc.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	vbox_card_multi.add_child(lbl_multi_desc)
	
	btn_partida_rapida_modos = Button.new()
	btn_partida_rapida_modos.name = "BtnPartidaRapidaModos"
	btn_partida_rapida_modos.set_meta("estilo_personalizado", true)
	btn_partida_rapida_modos.text = "⚡  Partida Rápida"
	btn_partida_rapida_modos.custom_minimum_size = Vector2(0, 46)
	btn_partida_rapida_modos.add_theme_font_size_override("font_size", 20)
	EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_partida_rapida_modos, 18)
	btn_partida_rapida_modos.pressed.connect(iniciar_partida_rapida)
	vbox_card_multi.add_child(btn_partida_rapida_modos)

	menu.btn_modo_online = Button.new()
	menu.btn_modo_online.name = "BtnModoOnline"
	menu.btn_modo_online.text = "Conectar Multijugador →"
	menu.btn_modo_online.custom_minimum_size = Vector2(0, 54)
	menu.btn_modo_online.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_modo_online.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_modo_online.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_modo_online.add_theme_font_size_override("font_size", 20)
	menu.btn_modo_online.pressed.connect(_on_btn_modo_online_pressed)
	vbox_card_multi.add_child(menu.btn_modo_online)
	
	# Botón Volver al Menú Principal
	menu.btn_volver_modos = Button.new()
	menu.btn_volver_modos.text = "← Volver al Menú Principal"
	menu.btn_volver_modos.custom_minimum_size = Vector2(0, 44)
	menu.btn_volver_modos.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_volver_modos.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_volver_modos.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_volver_modos.add_theme_font_size_override("font_size", 19)
	menu.btn_volver_modos.pressed.connect(_on_btn_volver_modos_pressed)
	vbox_modos.add_child(menu.btn_volver_modos)
	
	# 1.5 PANEL UN JUGADOR (SELECCIÓN EN VIVO SOBRE EL FONDO 3D PRINCIPAL)
	menu.panel_un_jugador = Panel.new()
	menu.panel_un_jugador.name = "PanelUnJugador"
	menu.panel_un_jugador.visible = false
	menu.panel_un_jugador.set_meta("estilo_personalizado", true)
	menu.panel_un_jugador.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.panel_un_jugador.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	menu.add_child(menu.panel_un_jugador)

	var style_empty_solo := StyleBoxEmpty.new()

	# Zonas clicables izquierda (Vivo) y derecha (Fantasma)
	btn_card_vivo_solo = Button.new()
	btn_card_vivo_solo.name = "BtnZonaVivoSolo"
	btn_card_vivo_solo.set_meta("estilo_personalizado", true)
	btn_card_vivo_solo.flat = true
	btn_card_vivo_solo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_card_vivo_solo.anchor_left = 0.0
	btn_card_vivo_solo.anchor_top = 0.0
	btn_card_vivo_solo.anchor_right = 0.50
	btn_card_vivo_solo.anchor_bottom = 1.0
	for st in ["normal", "hover", "pressed", "focus"]:
		btn_card_vivo_solo.add_theme_stylebox_override(st, style_empty_solo)
	btn_card_vivo_solo.pressed.connect(func(): _seleccionar_personaje_solo("jugador"))
	menu.panel_un_jugador.add_child(btn_card_vivo_solo)

	btn_card_fantasma_solo = Button.new()
	btn_card_fantasma_solo.name = "BtnZonaFantasmaSolo"
	btn_card_fantasma_solo.set_meta("estilo_personalizado", true)
	btn_card_fantasma_solo.flat = true
	btn_card_fantasma_solo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_card_fantasma_solo.anchor_left = 0.50
	btn_card_fantasma_solo.anchor_top = 0.0
	btn_card_fantasma_solo.anchor_right = 1.0
	btn_card_fantasma_solo.anchor_bottom = 1.0
	for st in ["normal", "hover", "pressed", "focus"]:
		btn_card_fantasma_solo.add_theme_stylebox_override(st, style_empty_solo)
	btn_card_fantasma_solo.pressed.connect(func(): _seleccionar_personaje_solo("fantasma"))
	menu.panel_un_jugador.add_child(btn_card_fantasma_solo)

	# Título superior centrado ("Elige un personaje")
	var vbox_header_solo := VBoxContainer.new()
	vbox_header_solo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_header_solo.set_anchors_preset(Control.PRESET_TOP_WIDE)
	vbox_header_solo.offset_top = 28
	vbox_header_solo.offset_bottom = 128
	vbox_header_solo.add_theme_constant_override("separation", 4)
	menu.panel_un_jugador.add_child(vbox_header_solo)

	var title_solo := Label.new()
	title_solo.set_meta("estilo_personalizado", true)
	title_solo.text = "Elige un personaje"
	title_solo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_solo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	title_solo.add_theme_font_size_override(&"font_size", 42)
	title_solo.add_theme_color_override(&"font_color", Color(1.0, 0.97, 0.88, 1.0))
	title_solo.add_theme_color_override(&"font_outline_color", Color(0.06, 0.04, 0.02, 0.92))
	title_solo.add_theme_constant_override(&"outline_size", 7)
	title_solo.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	title_solo.add_theme_constant_override(&"shadow_offset_y", 3)
	vbox_header_solo.add_child(title_solo)

	lbl_subtitulo_solo = Label.new()
	lbl_subtitulo_solo.set_meta("estilo_personalizado", true)
	lbl_subtitulo_solo.text = "☀  JUGADOR VIVO · Plano Físico"
	lbl_subtitulo_solo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_subtitulo_solo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_subtitulo_solo.add_theme_font_size_override(&"font_size", 20)
	lbl_subtitulo_solo.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.08, 0.88))
	lbl_subtitulo_solo.add_theme_constant_override(&"outline_size", 4)
	vbox_header_solo.add_child(lbl_subtitulo_solo)

	# Flechas ▼ flotantes sobre cada personaje
	flecha_vivo_solo = Label.new()
	flecha_vivo_solo.set_meta("estilo_personalizado", true)
	flecha_vivo_solo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flecha_vivo_solo.text = "▼"
	flecha_vivo_solo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flecha_vivo_solo.anchor_left = 0.26
	flecha_vivo_solo.anchor_right = 0.26
	flecha_vivo_solo.anchor_top = 0.36
	flecha_vivo_solo.anchor_bottom = 0.36
	flecha_vivo_solo.offset_left = -24
	flecha_vivo_solo.offset_right = 24
	flecha_vivo_solo.offset_top = -24
	flecha_vivo_solo.offset_bottom = 24
	flecha_vivo_solo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	flecha_vivo_solo.add_theme_font_size_override(&"font_size", 42)
	flecha_vivo_solo.add_theme_color_override(&"font_outline_color", Color(0.08, 0.04, 0.0, 0.92))
	flecha_vivo_solo.add_theme_constant_override(&"outline_size", 6)
	menu.panel_un_jugador.add_child(flecha_vivo_solo)

	flecha_fantasma_solo = Label.new()
	flecha_fantasma_solo.set_meta("estilo_personalizado", true)
	flecha_fantasma_solo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flecha_fantasma_solo.text = "▼"
	flecha_fantasma_solo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flecha_fantasma_solo.anchor_left = 0.77
	flecha_fantasma_solo.anchor_right = 0.77
	flecha_fantasma_solo.anchor_top = 0.36
	flecha_fantasma_solo.anchor_bottom = 0.36
	flecha_fantasma_solo.offset_left = -24
	flecha_fantasma_solo.offset_right = 24
	flecha_fantasma_solo.offset_top = -24
	flecha_fantasma_solo.offset_bottom = 24
	flecha_fantasma_solo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	flecha_fantasma_solo.add_theme_font_size_override(&"font_size", 42)
	flecha_fantasma_solo.add_theme_color_override(&"font_outline_color", Color(0.02, 0.06, 0.14, 0.92))
	flecha_fantasma_solo.add_theme_constant_override(&"outline_size", 6)
	menu.panel_un_jugador.add_child(flecha_fantasma_solo)

	# Botón Volver (Esquina inferior izquierda)
	var btn_volver_solo := Button.new()
	btn_volver_solo.name = "BtnVolverSolo"
	btn_volver_solo.set_meta("estilo_personalizado", true)
	btn_volver_solo.text = "←"
	btn_volver_solo.tooltip_text = "Volver a Selección de Modos"
	btn_volver_solo.custom_minimum_size = Vector2(88, 88)
	btn_volver_solo.anchor_left = 0.0
	btn_volver_solo.anchor_top = 1.0
	btn_volver_solo.anchor_bottom = 1.0
	btn_volver_solo.offset_left = 32
	btn_volver_solo.offset_top = -120
	btn_volver_solo.offset_right = 120
	btn_volver_solo.offset_bottom = -32
	btn_volver_solo.add_theme_font_size_override(&"font_size", 36)
	EstiloMenuLimbo.aplicar_pill_hud(btn_volver_solo, 30)
	btn_volver_solo.pressed.connect(_on_btn_volver_un_jugador_pressed)
	menu.panel_un_jugador.add_child(btn_volver_solo)

	# Botón Continuar al Mapa de Niveles (Esquina inferior derecha)
	btn_iniciar_solo = Button.new()
	btn_iniciar_solo.name = "BtnContinuarSolo"
	btn_iniciar_solo.set_meta("estilo_personalizado", true)
	btn_iniciar_solo.text = "▶"
	btn_iniciar_solo.tooltip_text = "Elegir Nivel en el Mapa"
	btn_iniciar_solo.custom_minimum_size = Vector2(96, 96)
	btn_iniciar_solo.anchor_left = 1.0
	btn_iniciar_solo.anchor_top = 1.0
	btn_iniciar_solo.anchor_right = 1.0
	btn_iniciar_solo.anchor_bottom = 1.0
	btn_iniciar_solo.offset_left = -128
	btn_iniciar_solo.offset_top = -128
	btn_iniciar_solo.offset_right = -32
	btn_iniciar_solo.offset_bottom = -32
	btn_iniciar_solo.add_theme_font_size_override(&"font_size", 38)
	btn_iniciar_solo.pressed.connect(func():
		if personaje_seleccionado_solo.is_empty():
			return
		if is_instance_valid(menu.panel_mapa_niveles):
			menu.panel_mapa_niveles.configurar_personaje(personaje_seleccionado_solo)
			menu.panel_mapa_niveles.configurar_modo(false)
			menu.mostrar_panel(menu.panel_mapa_niveles)
	)
	menu.panel_un_jugador.add_child(btn_iniciar_solo)

	menu.btn_card_vivo_solo = btn_card_vivo_solo
	menu.btn_card_fantasma_solo = btn_card_fantasma_solo
	menu.btn_iniciar_solo = btn_iniciar_solo
	menu.btn_volver_un_jugador = btn_volver_solo

	# 1.6 PANEL MAPA DE NIVELES (SOLO Y MULTIJUGADOR)
	menu.panel_mapa_niveles = MapaNivelesPanel.new()
	menu.add_child(menu.panel_mapa_niveles)
	menu.panel_mapa_niveles.volver_solicitado.connect(func():
		if menu.panel_mapa_niveles.modo_multijugador:
			menu.mostrar_panel(menu.panel_lobby)
		else:
			menu.mostrar_panel(menu.panel_un_jugador)
	)
	menu.panel_mapa_niveles.personaje_cambiado.connect(func(nuevo_p: String):
		_seleccionar_personaje_solo(nuevo_p)
	)
	menu.panel_mapa_niveles.nivel_iniciado.connect(func(nivel_idx: int):
		if menu.panel_mapa_niveles.modo_multijugador:
			if is_instance_valid(menu.lobby_ctrl) and menu.lobby_ctrl.has_method("aplicar_nivel_desde_mapa"):
				menu.lobby_ctrl.aplicar_nivel_desde_mapa(nivel_idx)
			return
		var red_mgr = menu.get_tree().root.get_node_or_null("RedManager")
		var tm = menu.get_tree().root.get_node_or_null("TransitionManager")
		if is_instance_valid(red_mgr):
			var p_inicial := personaje_seleccionado_solo
			if is_instance_valid(tm):
				tm.iniciar_con_transicion(p_inicial, func():
					red_mgr.iniciar_un_jugador(nivel_idx, p_inicial)
				)
			else:
				red_mgr.iniciar_un_jugador(nivel_idx, p_inicial)
	)

	_actualizar_seleccion_visual_un_jugador()
	
	# 2. PANEL SALAS (ROOM MATCHMAKING DEDICADO - REDISEÑO MÓVIL 2 COLUMNAS)
	menu.panel_salas = Panel.new()
	menu.panel_salas.name = "PanelSalas"
	menu.panel_salas.visible = false
	menu.panel_salas.clip_contents = true
	menu.panel_salas.add_theme_stylebox_override("panel", style_panel)
	menu.add_child(menu.panel_salas)

	menu.panel_salas.anchor_left = 0.04
	menu.panel_salas.anchor_right = 0.96
	menu.panel_salas.anchor_top = 0.05
	menu.panel_salas.anchor_bottom = 0.95
	menu.panel_salas.offset_left = 0
	menu.panel_salas.offset_top = 0
	menu.panel_salas.offset_right = 0
	menu.panel_salas.offset_bottom = 0

	var vbox_salas = VBoxContainer.new()
	vbox_salas.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_salas.offset_left = 24
	vbox_salas.offset_top = 18
	vbox_salas.offset_right = -24
	vbox_salas.offset_bottom = -18
	vbox_salas.add_theme_constant_override("separation", 12)
	vbox_salas.alignment = BoxContainer.ALIGNMENT_BEGIN
	menu.panel_salas.add_child(vbox_salas)

	# Cabecera Salas
	var hbox_salas_head = HBoxContainer.new()
	hbox_salas_head.add_theme_constant_override("separation", 14)
	vbox_salas.add_child(hbox_salas_head)

	var title_salas = Label.new()
	title_salas.text = "🌐 Salas Online (Internet)"
	title_salas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_salas.add_theme_font_size_override("font_size", 36)
	hbox_salas_head.add_child(title_salas)

	lbl_estado_eos_salas = Label.new()
	lbl_estado_eos_salas.text = "⏳ Conectando a EOS..."
	lbl_estado_eos_salas.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_estado_eos_salas.add_theme_font_size_override("font_size", 19)
	lbl_estado_eos_salas.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	hbox_salas_head.add_child(lbl_estado_eos_salas)

	btn_reintentar_eos_salas = Button.new()
	btn_reintentar_eos_salas.text = "🔄 Reintentar EOS"
	btn_reintentar_eos_salas.visible = false
	btn_reintentar_eos_salas.custom_minimum_size = Vector2(190, 52)
	btn_reintentar_eos_salas.add_theme_font_size_override("font_size", 19)
	btn_reintentar_eos_salas.pressed.connect(_on_btn_reintentar_eos_pressed)
	hbox_salas_head.add_child(btn_reintentar_eos_salas)

	vbox_salas.add_child(HSeparator.new())

	# Cuerpo 2 columnas
	var hbox_salas_cuerpo = HBoxContainer.new()
	hbox_salas_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_salas_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_salas_cuerpo.add_theme_constant_override("separation", 18)
	vbox_salas.add_child(hbox_salas_cuerpo)

	# --- Columna Izquierda: Lista de Salas + Unirse/Refrescar ---
	var col_salas_izq = VBoxContainer.new()
	col_salas_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_salas_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_salas_izq.size_flags_stretch_ratio = 1.25
	col_salas_izq.add_theme_constant_override("separation", 10)
	hbox_salas_cuerpo.add_child(col_salas_izq)

	var lbl_salas_desc = Label.new()
	lbl_salas_desc.text = "Salas públicas activas:"
	lbl_salas_desc.add_theme_font_size_override("font_size", 20)
	lbl_salas_desc.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_salas_izq.add_child(lbl_salas_desc)

	menu.lista_salas = ItemList.new()
	menu.lista_salas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.lista_salas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.lista_salas.custom_minimum_size = Vector2(0, 180)
	menu.lista_salas.add_theme_stylebox_override("panel", style_input)
	menu.lista_salas.add_theme_font_size_override("font_size", 24)
	menu.lista_salas.add_theme_constant_override("v_separation", 14)
	menu.lista_salas.fixed_icon_size = Vector2i(24, 24)
	menu.lista_salas.item_selected.connect(func(_idx): _actualizar_estado_boton_unirse())
	menu.lista_salas.item_activated.connect(func(_idx): _on_btn_unirse_sala_pressed())
	col_salas_izq.add_child(menu.lista_salas)

	var hbox_actions = HBoxContainer.new()
	hbox_actions.add_theme_constant_override("separation", 12)
	col_salas_izq.add_child(hbox_actions)

	menu.btn_unirse_sala = Button.new()
	menu.btn_unirse_sala.text = "Unirse a Sala"
	menu.btn_unirse_sala.custom_minimum_size = Vector2(0, 60)
	menu.btn_unirse_sala.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.btn_unirse_sala.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_unirse_sala.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_unirse_sala.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_unirse_sala.add_theme_stylebox_override("disabled", style_btn_disabled)
	menu.btn_unirse_sala.add_theme_font_size_override("font_size", 22)
	menu.btn_unirse_sala.pressed.connect(_on_btn_unirse_sala_pressed)
	hbox_actions.add_child(menu.btn_unirse_sala)

	menu.btn_refrescar_salas = Button.new()
	menu.btn_refrescar_salas.text = "🔄 Refrescar"
	menu.btn_refrescar_salas.custom_minimum_size = Vector2(185, 58)
	menu.btn_refrescar_salas.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_refrescar_salas.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_refrescar_salas.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_refrescar_salas.add_theme_stylebox_override("disabled", style_btn_disabled)
	menu.btn_refrescar_salas.add_theme_font_size_override("font_size", 20)
	menu.btn_refrescar_salas.pressed.connect(_on_btn_refrescar_salas_pressed)
	hbox_actions.add_child(menu.btn_refrescar_salas)

	# --- Columna Derecha: Partida Rápida, Crear Sala, Código, LAN ---
	var col_salas_der = VBoxContainer.new()
	col_salas_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_salas_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_salas_der.size_flags_stretch_ratio = 1.0
	col_salas_der.add_theme_constant_override("separation", 10)
	hbox_salas_cuerpo.add_child(col_salas_der)

	btn_partida_rapida_salas = Button.new()
	btn_partida_rapida_salas.name = "BtnPartidaRapidaSalas"
	btn_partida_rapida_salas.set_meta("estilo_personalizado", true)
	btn_partida_rapida_salas.text = "⚡  Partida Rápida"
	btn_partida_rapida_salas.custom_minimum_size = Vector2(0, 62)
	btn_partida_rapida_salas.add_theme_font_size_override("font_size", 22)
	EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_partida_rapida_salas, 18)
	btn_partida_rapida_salas.pressed.connect(iniciar_partida_rapida)
	col_salas_der.add_child(btn_partida_rapida_salas)

	col_salas_der.add_child(HSeparator.new())

	var lbl_crear_sec = Label.new()
	lbl_crear_sec.text = "➕ Crear Sala"
	lbl_crear_sec.add_theme_font_size_override("font_size", 20)
	lbl_crear_sec.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_salas_der.add_child(lbl_crear_sec)

	menu.sala_nombre_input = LineEdit.new()
	menu.sala_nombre_input.placeholder_text = "Nombre de la sala (opcional)..."
	menu.sala_nombre_input.custom_minimum_size = Vector2(0, 54)
	menu.sala_nombre_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.sala_nombre_input.add_theme_stylebox_override("normal", style_input)
	menu.sala_nombre_input.add_theme_font_size_override("font_size", 20)
	col_salas_der.add_child(menu.sala_nombre_input)

	var hbox_create = HBoxContainer.new()
	hbox_create.add_theme_constant_override("separation", 10)
	col_salas_der.add_child(hbox_create)

	chk_sala_privada = CheckButton.new()
	chk_sala_privada.text = "🔒 Privada"
	chk_sala_privada.tooltip_text = "Solo accesible mediante código o desde Amigos"
	chk_sala_privada.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chk_sala_privada.custom_minimum_size = Vector2(0, 54)
	chk_sala_privada.add_theme_font_size_override("font_size", 20)
	hbox_create.add_child(chk_sala_privada)

	menu.btn_crear_sala = Button.new()
	menu.btn_crear_sala.text = "➕ Crear"
	menu.btn_crear_sala.custom_minimum_size = Vector2(170, 54)
	menu.btn_crear_sala.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_crear_sala.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_crear_sala.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_crear_sala.add_theme_stylebox_override("disabled", style_btn_disabled)
	menu.btn_crear_sala.add_theme_font_size_override("font_size", 21)
	menu.btn_crear_sala.pressed.connect(_on_btn_crear_sala_pressed)
	hbox_create.add_child(menu.btn_crear_sala)

	col_salas_der.add_child(HSeparator.new())

	var lbl_cod_sec = Label.new()
	lbl_cod_sec.text = "🔑 Unirse por Código"
	lbl_cod_sec.add_theme_font_size_override("font_size", 20)
	lbl_cod_sec.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_salas_der.add_child(lbl_cod_sec)

	var hbox_codigo = HBoxContainer.new()
	hbox_codigo.add_theme_constant_override("separation", 8)
	col_salas_der.add_child(hbox_codigo)

	codigo_sala_input = LineEdit.new()
	codigo_sala_input.placeholder_text = "Ej. K7M2P"
	codigo_sala_input.max_length = 8
	codigo_sala_input.custom_minimum_size = Vector2(0, 54)
	codigo_sala_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codigo_sala_input.add_theme_stylebox_override("normal", style_input)
	codigo_sala_input.add_theme_font_size_override("font_size", 20)
	hbox_codigo.add_child(codigo_sala_input)

	btn_unirse_codigo = Button.new()
	btn_unirse_codigo.text = "Entrar"
	btn_unirse_codigo.custom_minimum_size = Vector2(170, 54)
	btn_unirse_codigo.add_theme_stylebox_override("normal", style_btn_normal)
	btn_unirse_codigo.add_theme_stylebox_override("hover", style_btn_hover)
	btn_unirse_codigo.add_theme_stylebox_override("pressed", style_btn_pressed)
	btn_unirse_codigo.add_theme_stylebox_override("disabled", style_btn_disabled)
	btn_unirse_codigo.add_theme_font_size_override("font_size", 20)
	btn_unirse_codigo.pressed.connect(_on_btn_unirse_codigo_pressed)
	hbox_codigo.add_child(btn_unirse_codigo)

	col_salas_der.add_child(HSeparator.new())

	var hbox_extra = HBoxContainer.new()
	hbox_extra.add_theme_constant_override("separation", 10)
	col_salas_der.add_child(hbox_extra)

	var btn_lan_alt = Button.new()
	btn_lan_alt.text = "📡 Conexión LAN"
	btn_lan_alt.custom_minimum_size = Vector2(0, 56)
	btn_lan_alt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lan_alt.add_theme_stylebox_override("normal", style_btn_normal)
	btn_lan_alt.add_theme_stylebox_override("hover", style_btn_hover)
	btn_lan_alt.add_theme_font_size_override("font_size", 20)
	btn_lan_alt.pressed.connect(_on_btn_modo_local_pressed)
	hbox_extra.add_child(btn_lan_alt)

	chk_relay_salas = CheckButton.new()
	chk_relay_salas.text = "Relay EOS"
	chk_relay_salas.custom_minimum_size = Vector2(0, 54)
	chk_relay_salas.add_theme_font_size_override("font_size", 19)
	var EosManager_init = menu.get_tree().root.get_node_or_null("EosManager")
	var relay_activo := true
	if is_instance_valid(EosManager_init) and EosManager_init.has_method("get_relay_mode"):
		relay_activo = (EosManager_init.get_relay_mode() == 2)
	chk_relay_salas.button_pressed = relay_activo
	chk_relay_salas.toggled.connect(func(toggled_on):
		var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
		var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
		var nuevo_modo := 2 if toggled_on else 1
		if EosManager and EosManager.has_method("set_relay_mode"):
			EosManager.set_relay_mode(nuevo_modo)
		if is_instance_valid(RedManager):
			RedManager.relay_mode_preferido = nuevo_modo
			RedManager.guardar_config_red()
	)
	hbox_extra.add_child(chk_relay_salas)

	# Pie Salas
	menu.btn_volver_salas = Button.new()
	menu.btn_volver_salas.text = "← Volver al Menú"
	menu.btn_volver_salas.custom_minimum_size = Vector2(0, 58)
	menu.btn_volver_salas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.btn_volver_salas.add_theme_stylebox_override("normal", style_btn_normal)
	menu.btn_volver_salas.add_theme_stylebox_override("hover", style_btn_hover)
	menu.btn_volver_salas.add_theme_stylebox_override("pressed", style_btn_pressed)
	menu.btn_volver_salas.add_theme_stylebox_override("disabled", style_btn_disabled)
	menu.btn_volver_salas.add_theme_font_size_override("font_size", 22)
	menu.btn_volver_salas.pressed.connect(_on_btn_volver_salas_pressed)
	vbox_salas.add_child(menu.btn_volver_salas)

	# 3. LAN DISCOVERY EN PANEL JUGAR (REDISEÑO MÓVIL 2 COLUMNAS)
	var panel_jugar := menu.panel_jugar as Panel
	var vbox_jugar = menu.get_node("PanelJugar/VBoxContainer") as VBoxContainer
	panel_jugar.clip_contents = true
	panel_jugar.anchor_left = 0.04
	panel_jugar.anchor_top = 0.05
	panel_jugar.anchor_right = 0.96
	panel_jugar.anchor_bottom = 0.95
	panel_jugar.offset_left = 0
	panel_jugar.offset_top = 0
	panel_jugar.offset_right = 0
	panel_jugar.offset_bottom = 0

	vbox_jugar.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_jugar.offset_left = 24
	vbox_jugar.offset_top = 18
	vbox_jugar.offset_right = -24
	vbox_jugar.offset_bottom = -18
	vbox_jugar.add_theme_constant_override("separation", 12)
	vbox_jugar.alignment = BoxContainer.ALIGNMENT_BEGIN

	var tit_lan = vbox_jugar.get_node_or_null("Title") as Label
	var lbl_unirse_lan = vbox_jugar.get_node_or_null("LabelUnirse") as Label
	var hbox_ip_orig = vbox_jugar.get_node_or_null("HBoxContainer") as HBoxContainer
	var sep_orig_lan = vbox_jugar.get_node_or_null("HSeparator")
	btn_host_lan = vbox_jugar.get_node_or_null("BtnHost") as Button
	btn_conectar_lan = vbox_jugar.get_node_or_null("HBoxContainer/BtnConectar") as Button
	btn_volver_jugar = vbox_jugar.get_node_or_null("BtnVolver") as Button

	for n in [tit_lan, menu.local_ip_label, btn_host_lan, sep_orig_lan, lbl_unirse_lan, hbox_ip_orig, menu.quick_join_option, btn_volver_jugar]:
		if is_instance_valid(n) and n.get_parent() == vbox_jugar:
			vbox_jugar.remove_child(n)
	if is_instance_valid(hbox_ip_orig):
		for ch in [menu.ip_input, btn_conectar_lan]:
			if is_instance_valid(ch) and ch.get_parent() == hbox_ip_orig:
				hbox_ip_orig.remove_child(ch)
		hbox_ip_orig.queue_free()
	if is_instance_valid(sep_orig_lan):
		sep_orig_lan.queue_free()

	# Cabecera LAN
	var hbox_lan_head := HBoxContainer.new()
	hbox_lan_head.add_theme_constant_override("separation", 14)
	vbox_jugar.add_child(hbox_lan_head)

	if is_instance_valid(tit_lan):
		tit_lan.text = "📡 Conexión Local (LAN / WiFi)"
		tit_lan.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tit_lan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tit_lan.add_theme_font_size_override("font_size", 36)
		hbox_lan_head.add_child(tit_lan)

	if is_instance_valid(menu.local_ip_label):
		menu.local_ip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		menu.local_ip_label.add_theme_font_size_override("font_size", 19)
		hbox_lan_head.add_child(menu.local_ip_label)

	var btn_copiar_ip_lan := Button.new()
	btn_copiar_ip_lan.text = "📋 Copiar IP"
	btn_copiar_ip_lan.custom_minimum_size = Vector2(180, 54)
	btn_copiar_ip_lan.add_theme_font_size_override("font_size", 20)
	btn_copiar_ip_lan.pressed.connect(func():
		var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
		if is_instance_valid(RedManager):
			var ip_loc: String = RedManager.get_local_ip()
			DisplayServer.clipboard_set(ip_loc)
			if is_instance_valid(lbl_estado_lan):
				lbl_estado_lan.text = "✅ IP copiada: " + ip_loc
	)
	hbox_lan_head.add_child(btn_copiar_ip_lan)

	vbox_jugar.add_child(HSeparator.new())

	# Cuerpo 2 columnas LAN
	var hbox_lan_cuerpo := HBoxContainer.new()
	hbox_lan_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_lan_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_lan_cuerpo.add_theme_constant_override("separation", 18)
	vbox_jugar.add_child(hbox_lan_cuerpo)

	# --- Columna Izquierda: Servidores LAN + Hostear ---
	var col_lan_izq := VBoxContainer.new()
	col_lan_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_lan_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_lan_izq.size_flags_stretch_ratio = 1.25
	col_lan_izq.add_theme_constant_override("separation", 10)
	hbox_lan_cuerpo.add_child(col_lan_izq)

	menu.label_servidores_lan = Label.new()
	menu.label_servidores_lan.text = "Partidas en Red Local (LAN):"
	menu.label_servidores_lan.add_theme_font_size_override("font_size", 21)
	menu.label_servidores_lan.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_lan_izq.add_child(menu.label_servidores_lan)

	menu.lista_servidores_lan = ItemList.new()
	menu.lista_servidores_lan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.lista_servidores_lan.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.lista_servidores_lan.custom_minimum_size = Vector2(0, 180)
	menu.lista_servidores_lan.add_theme_font_size_override("font_size", 24)
	menu.lista_servidores_lan.add_theme_constant_override("v_separation", 14)
	var style_input_jugar = menu.amigo_nombre_input.get_theme_stylebox("normal") if is_instance_valid(menu.amigo_nombre_input) else style_input
	menu.lista_servidores_lan.add_theme_stylebox_override("panel", style_input_jugar)
	menu.lista_servidores_lan.item_selected.connect(_on_lan_server_selected)
	menu.lista_servidores_lan.item_activated.connect(func(idx):
		_on_lan_server_selected(idx)
		_on_btn_conectar_pressed()
	)
	col_lan_izq.add_child(menu.lista_servidores_lan)

	lbl_estado_lan = Label.new()
	lbl_estado_lan.text = ""
	lbl_estado_lan.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl_estado_lan.add_theme_font_size_override("font_size", 19)
	lbl_estado_lan.add_theme_color_override("font_color", Color(0.6, 0.95, 0.7))
	col_lan_izq.add_child(lbl_estado_lan)

	if is_instance_valid(btn_host_lan):
		btn_host_lan.text = "🏠 Hostear Partida (Crear)"
		btn_host_lan.custom_minimum_size = Vector2(0, 62)
		btn_host_lan.add_theme_font_size_override("font_size", 22)
		col_lan_izq.add_child(btn_host_lan)

	# --- Columna Derecha: Conectar por IP + Amigo Rápido + Online ---
	var col_lan_der := VBoxContainer.new()
	col_lan_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_lan_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_lan_der.size_flags_stretch_ratio = 1.0
	col_lan_der.add_theme_constant_override("separation", 12)
	hbox_lan_cuerpo.add_child(col_lan_der)

	if is_instance_valid(lbl_unirse_lan):
		lbl_unirse_lan.text = "Unirse por dirección IP:"
		lbl_unirse_lan.add_theme_font_size_override("font_size", 21)
		lbl_unirse_lan.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
		col_lan_der.add_child(lbl_unirse_lan)

	if is_instance_valid(menu.ip_input):
		menu.ip_input.custom_minimum_size = Vector2(0, 56)
		menu.ip_input.add_theme_font_size_override("font_size", 21)
		col_lan_der.add_child(menu.ip_input)

	if is_instance_valid(btn_conectar_lan):
		btn_conectar_lan.text = "🔌 Conectar a IP"
		btn_conectar_lan.custom_minimum_size = Vector2(0, 60)
		btn_conectar_lan.add_theme_font_size_override("font_size", 22)
		col_lan_der.add_child(btn_conectar_lan)

	col_lan_der.add_child(HSeparator.new())

	var lbl_amigo_lan := Label.new()
	lbl_amigo_lan.text = "👥 Amigo Rápido (LAN):"
	lbl_amigo_lan.add_theme_font_size_override("font_size", 20)
	lbl_amigo_lan.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_lan_der.add_child(lbl_amigo_lan)

	if is_instance_valid(menu.quick_join_option):
		menu.quick_join_option.custom_minimum_size = Vector2(0, 56)
		menu.quick_join_option.add_theme_font_size_override("font_size", 20)
		col_lan_der.add_child(menu.quick_join_option)

	col_lan_der.add_child(HSeparator.new())

	var btn_ir_online := Button.new()
	btn_ir_online.text = "🌐 Ir a Salas Online"
	btn_ir_online.custom_minimum_size = Vector2(0, 56)
	btn_ir_online.add_theme_font_size_override("font_size", 20)
	btn_ir_online.add_theme_stylebox_override("normal", style_btn_normal)
	btn_ir_online.add_theme_stylebox_override("hover", style_btn_hover)
	btn_ir_online.add_theme_stylebox_override("pressed", style_btn_pressed)
	btn_ir_online.pressed.connect(_on_btn_modo_online_pressed)
	col_lan_der.add_child(btn_ir_online)

	# Pie LAN
	if is_instance_valid(btn_volver_jugar):
		btn_volver_jugar.text = "← Volver al Menú"
		btn_volver_jugar.custom_minimum_size = Vector2(0, 58)
		btn_volver_jugar.add_theme_font_size_override("font_size", 22)
		vbox_jugar.add_child(btn_volver_jugar)

func _on_btn_modo_local_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.iniciar_lan_listener()
	
	menu.mostrar_panel(menu.panel_jugar)
	if is_instance_valid(RedManager):
		menu.local_ip_label.text = "Tu IP local para WiFi: " + RedManager.get_local_ip()
	_actualizar_servidores_lan()

func _on_btn_modo_online_pressed():
	menu.mostrar_panel(menu.panel_salas)
	menu.btn_crear_sala.disabled = false
	menu.btn_crear_sala.text = "➕ Crear"
	_actualizar_estado_eos_salas()
	_eos_refresh_timer.start()
	_actualizar_lista_salas_eos()


func _actualizar_estado_eos_salas() -> void:
	if not is_instance_valid(lbl_estado_eos_salas):
		return
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if not is_instance_valid(EosManager):
		lbl_estado_eos_salas.text = "🔴 EOS no disponible"
		if is_instance_valid(btn_reintentar_eos_salas):
			btn_reintentar_eos_salas.visible = false
		return
	if EosManager.is_logged_in:
		var nat_str: String = EosManager.obtener_nombre_nat() if EosManager.has_method("obtener_nombre_nat") else "Desconocido"
		var relay_str := "Relay" if (EosManager.has_method("get_relay_mode") and EosManager.get_relay_mode() == 2) else "Auto P2P"
		lbl_estado_eos_salas.text = "🟢 EOS Listo · NAT: %s · Modo: %s" % [nat_str, relay_str]
		lbl_estado_eos_salas.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
		if is_instance_valid(btn_reintentar_eos_salas):
			btn_reintentar_eos_salas.visible = false
	elif EosManager.login_finished:
		lbl_estado_eos_salas.text = "🔴 Sin conexión EOS"
		lbl_estado_eos_salas.add_theme_color_override("font_color", Color(1.0, 0.5, 0.5))
		if is_instance_valid(btn_reintentar_eos_salas):
			btn_reintentar_eos_salas.visible = true
	else:
		lbl_estado_eos_salas.text = "🟡 Iniciando sesión en EOS..."
		lbl_estado_eos_salas.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		if is_instance_valid(btn_reintentar_eos_salas):
			btn_reintentar_eos_salas.visible = false


func _on_btn_reintentar_eos_pressed() -> void:
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if not is_instance_valid(EosManager) or not EosManager.has_method("reintentar_login_async"):
		return
	if is_instance_valid(btn_reintentar_eos_salas):
		btn_reintentar_eos_salas.disabled = true
	lbl_estado_eos_salas.text = "🟡 Reconectando a EOS..."
	await EosManager.reintentar_login_async()
	if is_instance_valid(btn_reintentar_eos_salas):
		btn_reintentar_eos_salas.disabled = false
	_actualizar_estado_eos_salas()
	_actualizar_lista_salas_eos()

func _on_btn_volver_modos_pressed():
	menu.mostrar_panel(menu.panel_principal)

func _on_btn_modo_solo_pressed():
	personaje_seleccionado_solo = ""
	if is_instance_valid(menu.panel_un_jugador):
		menu.mostrar_panel(menu.panel_un_jugador)
		_actualizar_seleccion_visual_un_jugador()

func _on_btn_volver_un_jugador_pressed():
	if menu.has_method("cambiar_color_ambiente"):
		menu.cambiar_color_ambiente(Color(0, 0, 0, 0), 0.35)
	menu.mostrar_panel(menu.panel_modos)

func _on_btn_host_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		await RedManager.crear_partida(true)

func _on_btn_conectar_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		var target_ip = menu.ip_input.text.strip_edges()
		if target_ip.is_empty():
			target_ip = "127.0.0.1"
		elif not AmigosManagerScript.es_ip_valida(target_ip):
			if is_instance_valid(lbl_estado_lan):
				lbl_estado_lan.text = "⚠️ IP inválida. Ej: 192.168.1.15"
			return
		if is_instance_valid(lbl_estado_lan):
			lbl_estado_lan.text = "Conectando a " + target_ip + "..."
		if await RedManager.unirse_a_partida(target_ip, true):
			menu.lobby_status_label.text = "Conectando a " + target_ip + "..."
			menu.mostrar_panel(menu.panel_lobby)

func _on_quick_join_option_item_selected(index):
	if index > 0:
		var nombre_amigo = menu.quick_join_option.get_item_text(index)
		var entry = menu.amigos_dict.get(nombre_amigo, {})
		var ip_amigo := ""
		if typeof(entry) == TYPE_DICTIONARY:
			ip_amigo = str(entry.get("ip", ""))
		else:
			ip_amigo = str(entry)
		if not ip_amigo.is_empty():
			menu.ip_input.text = ip_amigo

func _on_btn_volver_jugar_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.detener_lan_listener()
	menu.mostrar_panel(menu.panel_modos)

func _on_lan_server_found(_ip, _port, _name):
	_actualizar_servidores_lan()

func _actualizar_servidores_lan():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(menu.lista_servidores_lan) or not is_instance_valid(RedManager):
		return
	menu.lista_servidores_lan.clear()
	for ip in RedManager.lan_servers_discovered:
		var s = RedManager.lan_servers_discovered[ip]
		var modo_txt := "Historia" if str(s.get("modo", "historia")) == "historia" else "Libre"
		var jug_txt := "%d/2" % int(s.get("jugadores", 1))
		menu.lista_servidores_lan.add_item("%s · %s · %s (%s)" % [s["name"], modo_txt, jug_txt, ip])
	
	if menu.lista_servidores_lan.item_count == 0:
		menu.lista_servidores_lan.add_item("Buscando partidas en red local...")

func _on_lan_server_selected(index):
	if menu.lista_servidores_lan.item_count > 0:
		var text = menu.lista_servidores_lan.get_item_text(index)
		if "(" in text:
			var ip = text.split(" (")[1].replace(")", "").strip_edges()
			menu.ip_input.text = ip

func _on_eos_salas_actualizadas(salas: Array):
	if menu.panel_salas.visible:
		_actualizar_lista_salas_eos()

func _on_eos_refresh_timeout():
	if menu.panel_salas.visible:
		_actualizar_lista_salas_eos(true)

func _actualizar_estado_boton_unirse() -> void:
	if not is_instance_valid(menu.btn_unirse_sala) or not is_instance_valid(menu.lista_salas):
		return
	var sel: PackedInt32Array = menu.lista_salas.get_selected_items()
	var valido: bool = (not _uniendose_a_sala) and sel.size() > 0 and sel[0] >= 0 and sel[0] < _firebase_sala_ids.size()
	menu.btn_unirse_sala.disabled = not valido


func _actualizar_lista_salas_eos(es_auto_refresh = false):
	if not menu.panel_salas.visible or _buscando_salas:
		return
	_buscando_salas = true
	_actualizar_estado_eos_salas()

	var puid_previo := ""
	var sel_prev: PackedInt32Array = menu.lista_salas.get_selected_items()
	if sel_prev.size() > 0 and sel_prev[0] >= 0 and sel_prev[0] < _firebase_sala_ids.size():
		puid_previo = str(_firebase_sala_ids[sel_prev[0]])
	
	if not es_auto_refresh:
		menu.lista_salas.clear()
		menu.lista_salas.add_item("Buscando salas...")
		_actualizar_estado_boton_unirse()
	
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		_buscando_salas = false
		return
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(EosManager) or not EosManager.has_method("esperar_login_async"):
		menu.lista_salas.clear()
		menu.lista_salas.add_item("EOS no está disponible en esta compilación.")
		_buscando_salas = false
		_actualizar_estado_boton_unirse()
		return
	if not EosManager.is_logged_in:
		if not es_auto_refresh:
			menu.lista_salas.clear()
			menu.lista_salas.add_item("Iniciando sesión en EOS...")
		if not (await EosManager.esperar_login_async(10.0)):
			if not es_auto_refresh:
				menu.lista_salas.clear()
				menu.lista_salas.add_item("Error de inicio de sesión EOS. Pulsa Reintentar.")
			_actualizar_estado_eos_salas()
			_buscando_salas = false
			_actualizar_estado_boton_unirse()
			return
	_actualizar_estado_eos_salas()
	
	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")
	if is_instance_valid(HLobbies_node) and HLobbies_node.has_method("search_by_bucket_id_async") and is_instance_valid(RedManager):
		HLobbies_node.presence_enabled = false
		var lobbies = await HLobbies_node.search_by_bucket_id_async(EOS_LOBBY_BUCKET_ID)
		if not menu.panel_salas.visible:
			_buscando_salas = false
			return
		
		menu.lista_salas.clear()
		_firebase_sala_ids.clear()
		_eos_lobbies.clear()
		
		if lobbies != null and typeof(lobbies) == TYPE_ARRAY:
			print("[Matchmaking] EOS devolvió ", lobbies.size(), " lobby(s) del bucket ", EOS_LOBBY_BUCKET_ID, ".")
			for lobby in lobbies:
				if lobby.available_slots <= 0:
					continue
				if _valor_atributo_lobby(lobby, "is_private") == "1":
					continue
				var protocol = _valor_atributo_lobby(lobby, "protocol")
				if not protocol.is_empty() and protocol != RedManager.EOS_P2P_SOCKET_ID:
					print("[Matchmaking] Advertencia: protocolo de metadata inesperado: ", protocol)
				var room_name = _valor_atributo_lobby(lobby, "room_name")
				if room_name.is_empty():
					room_name = "Sala de Juego"
				var host_name = _valor_atributo_lobby(lobby, "host_name")
				var game_mode = _valor_atributo_lobby(lobby, "game_mode")
				var modo_lbl := "Historia" if game_mode != "libre" else "Libre"
				var detalle := "%s · %s" % [host_name, modo_lbl] if not host_name.is_empty() else modo_lbl
				menu.lista_salas.add_item("%s  ·  %s  ·  %d/2" % [room_name, detalle, lobby.max_members - lobby.available_slots])
				_firebase_sala_ids.append(str(lobby.owner_product_user_id))
				_eos_lobbies.append(lobby)
				if not puid_previo.is_empty() and str(lobby.owner_product_user_id) == puid_previo:
					menu.lista_salas.select(menu.lista_salas.item_count - 1)
	
	if menu.lista_salas.item_count == 0:
		menu.lista_salas.add_item("No hay salas públicas activas. ¡Crea una o usa un código!")
	_buscando_salas = false
	_actualizar_estado_boton_unirse()


func _valor_atributo_lobby(lobby, key: String) -> String:
	if lobby == null or not is_instance_valid(lobby):
		return ""
	var key_up := key.to_upper()
	if "attributes" in lobby and typeof(lobby.attributes) == TYPE_ARRAY:
		for attr in lobby.attributes:
			if typeof(attr) == TYPE_DICTIONARY and str(attr.get("key", "")).to_upper() == key_up:
				var v = attr.get("value", "")
				return "" if v == null else str(v)
	var attribute = lobby.get_attribute(key)
	if typeof(attribute) == TYPE_DICTIONARY and not attribute.is_empty():
		return str(attribute.get("value", ""))
	attribute = lobby.get_attribute(key_up)
	if typeof(attribute) == TYPE_DICTIONARY and not attribute.is_empty():
		return str(attribute.get("value", ""))
	return ""


func _esperar_lobby_con_propietario_async(lobby, local_product_user_id: String) -> bool:
	var deadline := Time.get_ticks_msec() + int(LOBBY_OWNER_READY_TIMEOUT_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if str(lobby.owner_product_user_id) == local_product_user_id:
			return true
		await menu.get_tree().create_timer(0.1).timeout
	print("[Matchmaking ERROR] Lobby creado sin propietario disponible. Local: ", local_product_user_id.left(8), "… | owner: ", str(lobby.owner_product_user_id).left(8), "…")
	return false

func _on_btn_crear_sala_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager):
		return
	var nombre: String = menu.sala_nombre_input.text.strip_edges()
	if nombre.is_empty():
		nombre = "Sala de " + RedManager.nombre_jugador_local
	var es_privada := is_instance_valid(chk_sala_privada) and chk_sala_privada.button_pressed
	menu.btn_crear_sala.disabled = true
	menu.btn_crear_sala.text = "Creando..."
	var ok := await crear_sala_eos_programatica(nombre, es_privada)
	menu.btn_crear_sala.disabled = false
	menu.btn_crear_sala.text = "➕ Crear"
	if ok:
		menu.sala_nombre_input.clear()

func crear_sala_eos_programatica(nombre_sala: String, es_privada: bool = false) -> bool:
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return false
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if not is_instance_valid(RedManager):
		return false

	var nombre := nombre_sala.strip_edges()
	if nombre.is_empty():
		nombre = "Sala de " + RedManager.nombre_jugador_local
	var codigo_sala: String = RedManager.generar_codigo_sala(5)

	if not is_instance_valid(EosManager) or not (await EosManager.esperar_login_async()):
		if is_instance_valid(menu.lista_salas):
			menu.lista_salas.clear()
			menu.lista_salas.add_item("No se pudo iniciar sesión en EOS.")
		return false

	RedManager.nombre_sala_actual = nombre.left(40)
	RedManager.codigo_sala_actual = codigo_sala
	RedManager.sala_es_privada = es_privada

	if not (await RedManager.crear_partida(false)):
		return false

	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")
	var lobby = null
	if is_instance_valid(HLobbies_node) and HLobbies_node.has_method("create_lobby_async"):
		HLobbies_node.presence_enabled = false
		var create_opts = EOS.Lobby.CreateLobbyOptions.new()
		create_opts.max_lobby_members = 2
		create_opts.permission_level = EOS.Lobby.LobbyPermissionLevel.PublicAdvertised
		create_opts.presence_enabled = false
		create_opts.bucket_id = EOS_LOBBY_BUCKET_ID
		lobby = await HLobbies_node.create_lobby_async(create_opts)

	if lobby == null or not is_instance_valid(lobby):
		await RedManager.desconectar(false)
		if is_instance_valid(menu.lista_salas):
			menu.lista_salas.clear()
			menu.lista_salas.add_item("No se pudo crear la sala de EOS.")
		return false

	EosManager.current_lobby = lobby
	if not (await _esperar_lobby_con_propietario_async(lobby, EosManager.local_product_user_id)):
		await RedManager.desconectar(true)
		if is_instance_valid(menu.lista_salas):
			menu.lista_salas.clear()
			menu.lista_salas.add_item("EOS no confirmó el propietario de la sala. Intenta de nuevo.")
		return false

	var protocol_added: bool = lobby.add_attribute("protocol", RedManager.get_eos_p2p_socket_id(), EOS.Lobby.LobbyAttributeVisibility.Public)
	var name_added: bool = lobby.add_attribute("room_name", nombre.left(40), EOS.Lobby.LobbyAttributeVisibility.Public)
	var build_added: bool = lobby.add_attribute("build", "1", EOS.Lobby.LobbyAttributeVisibility.Public)
	var code_added: bool = lobby.add_attribute("room_code", codigo_sala, EOS.Lobby.LobbyAttributeVisibility.Public)
	var priv_added: bool = lobby.add_attribute("is_private", "1" if es_privada else "0", EOS.Lobby.LobbyAttributeVisibility.Public)
	var host_added: bool = lobby.add_attribute("host_name", RedManager.nombre_jugador_local.left(24), EOS.Lobby.LobbyAttributeVisibility.Public)
	var mode_added: bool = lobby.add_attribute("game_mode", RedManager.modo_juego, EOS.Lobby.LobbyAttributeVisibility.Public)
	if not protocol_added or not name_added or not build_added or not code_added or not priv_added or not host_added or not mode_added:
		print("[Matchmaking ERROR] No se pudieron preparar los atributos del lobby.")
		await RedManager.desconectar(true)
		return false
	if not (await lobby.update_async()):
		await RedManager.desconectar(true)
		if is_instance_valid(menu.lista_salas):
			menu.lista_salas.clear()
			menu.lista_salas.add_item("No se pudo publicar la sala de EOS.")
		return false

	print("[Matchmaking] Sala publicada. owner=", EosManager.local_product_user_id.left(8), "… | code=", codigo_sala, " | privada=", es_privada)
	RedManager.sala_info_actualizada.emit(RedManager.nombre_sala_actual, RedManager.codigo_sala_actual, RedManager.sala_es_privada)
	menu.mostrar_panel(menu.panel_lobby)
	if menu.lobby_ctrl != null:
		menu.lobby_ctrl._actualizar_ui_lobby()
		menu.lobby_ctrl._actualizar_lobby_3d()
	menu.lobby_status_label.text = "Sala creada (%s). Esperando al otro jugador..." % codigo_sala
	return true

func iniciar_partida_rapida() -> void:
	if _buscando_partida_rapida or not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	_buscando_partida_rapida = true
	for btn in [btn_partida_rapida_modos, btn_partida_rapida_salas]:
		if is_instance_valid(btn):
			btn.disabled = true
			btn.text = "⏳ Buscando partida..."

	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")

	var conectado := false
	if is_instance_valid(EosManager) and is_instance_valid(RedManager) and is_instance_valid(HLobbies_node):
		if await EosManager.esperar_login_async(10.0):
			HLobbies_node.presence_enabled = false
			var lobbies = await HLobbies_node.search_by_bucket_id_async(EOS_LOBBY_BUCKET_ID)
			var mi_puid := str(EosManager.local_product_user_id)
			if lobbies != null and typeof(lobbies) == TYPE_ARRAY:
				for lobby in lobbies:
					if lobby == null or not is_instance_valid(lobby):
						continue
					if lobby.available_slots <= 0:
						continue
					if _valor_atributo_lobby(lobby, "is_private") == "1":
						continue
					if str(lobby.owner_product_user_id) == mi_puid:
						continue
					if await _unirse_a_lobby_eos(lobby):
						conectado = true
						break
			if not conectado and is_instance_valid(menu) and menu.is_inside_tree():
				var nom_sala := "Partida Rápida · " + str(RedManager.nombre_jugador_local)
				conectado = await crear_sala_eos_programatica(nom_sala, false)

	for btn in [btn_partida_rapida_modos, btn_partida_rapida_salas]:
		if is_instance_valid(btn):
			btn.disabled = false
			btn.text = "⚡  Partida Rápida" if btn == btn_partida_rapida_modos else "⚡  Partida Rápida (Emparejamiento Automático)"
	_buscando_partida_rapida = false

func _on_btn_unirse_sala_pressed():
	if _uniendose_a_sala:
		return
	var items = menu.lista_salas.get_selected_items()
	if items.size() > 0:
		var index = items[0]
		if index >= 0 and index < _firebase_sala_ids.size() and _eos_lobbies.size() > index:
			await _unirse_a_lobby_eos(_eos_lobbies[index])


func _on_btn_unirse_codigo_pressed() -> void:
	if _uniendose_a_sala or not is_instance_valid(codigo_sala_input):
		return
	var codigo := codigo_sala_input.text.strip_edges().to_upper()
	if codigo.is_empty():
		return
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")
	if not is_instance_valid(EosManager) or not (await EosManager.esperar_login_async(10.0)):
		menu.lista_salas.clear()
		menu.lista_salas.add_item("EOS no está conectado.")
		return
	if not is_instance_valid(HLobbies_node) or not HLobbies_node.has_method("search_by_bucket_id_async"):
		return
	btn_unirse_codigo.disabled = true
	btn_unirse_codigo.text = "Buscando..."
	HLobbies_node.presence_enabled = false
	var lobbies = await HLobbies_node.search_by_bucket_id_async(EOS_LOBBY_BUCKET_ID)
	var lobby_encontrado = null
	if lobbies != null and typeof(lobbies) == TYPE_ARRAY:
		for lobby in lobbies:
			if lobby.available_slots <= 0:
				continue
			if _valor_atributo_lobby(lobby, "room_code").to_upper() == codigo:
				lobby_encontrado = lobby
				break
	btn_unirse_codigo.disabled = false
	btn_unirse_codigo.text = "Entrar por Código"
	if lobby_encontrado == null:
		menu.lista_salas.clear()
		menu.lista_salas.add_item("❌ No se encontró ninguna sala con el código " + codigo)
		return
	codigo_sala_input.clear()
	await _unirse_a_lobby_eos(lobby_encontrado)


func unirse_a_lobby_por_puid(target_puid: String) -> bool:
	var puid_limpio := target_puid.strip_edges()
	if puid_limpio.is_empty() or _uniendose_a_sala:
		return false
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")
	if not is_instance_valid(EosManager) or not (await EosManager.esperar_login_async(10.0)):
		return false
	if not is_instance_valid(HLobbies_node) or not HLobbies_node.has_method("search_by_bucket_id_async"):
		return false
	HLobbies_node.presence_enabled = false
	var lobbies = await HLobbies_node.search_by_bucket_id_async(EOS_LOBBY_BUCKET_ID)
	if lobbies != null and typeof(lobbies) == TYPE_ARRAY:
		for lobby in lobbies:
			if lobby.available_slots > 0 and str(lobby.owner_product_user_id) == puid_limpio:
				return await _unirse_a_lobby_eos(lobby)
	return false


func _unirse_a_lobby_eos(lobby_objetivo) -> bool:
	if _uniendose_a_sala or lobby_objetivo == null or not is_instance_valid(lobby_objetivo):
		return false
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return false
	_uniendose_a_sala = true
	_actualizar_estado_boton_unirse()

	var host_puid := str(lobby_objetivo.owner_product_user_id)
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")
	if not is_instance_valid(RedManager) or not is_instance_valid(HLobbies_node):
		_uniendose_a_sala = false
		_actualizar_estado_boton_unirse()
		return false

	menu.lobby_status_label.text = "Uniéndose al lobby de EOS..."
	var lobby = await HLobbies_node.join_async(lobby_objetivo)
	if lobby == null or not is_instance_valid(lobby):
		menu.lista_salas.clear()
		menu.lista_salas.add_item("No se pudo entrar a la sala; actualiza la lista.")
		_uniendose_a_sala = false
		_actualizar_estado_boton_unirse()
		return false
	if is_instance_valid(EosManager):
		EosManager.current_lobby = lobby

	RedManager.nombre_sala_actual = _valor_atributo_lobby(lobby, "room_name")
	RedManager.codigo_sala_actual = _valor_atributo_lobby(lobby, "room_code")
	RedManager.sala_es_privada = (_valor_atributo_lobby(lobby, "is_private") == "1")

	# Da tiempo al host para recibir la actualización de miembros antes de
	# enviar la solicitud P2P, que el host valida contra el lobby.
	await menu.get_tree().create_timer(0.35).timeout
	if not (await RedManager.unirse_a_partida(host_puid, false)):
		await RedManager.desconectar(true)
		_uniendose_a_sala = false
		_actualizar_estado_boton_unirse()
		return false

	_uniendose_a_sala = false
	menu.mostrar_panel(menu.panel_lobby)
	menu.lobby_status_label.text = "Conectando al host P2P..."
	menu.btn_jugador.disabled = true
	menu.btn_fantasma.disabled = true
	menu.btn_listo.disabled = true
	menu.host_controls_container.visible = false
	menu.client_status_container.visible = false
	menu.autoconectando = true
	return true

func _on_btn_refrescar_salas_pressed():
	menu.lista_salas.clear()
	menu.lista_salas.add_item("Buscando salas...")
	await _actualizar_lista_salas_eos()

func _on_btn_volver_salas_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	_eos_refresh_timer.stop()
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.desconectar()
	
	menu.btn_crear_sala.disabled = false
	menu.btn_crear_sala.text = "Crear"
		
	menu.mostrar_panel(menu.panel_modos)

func process(delta: float):
	_tiempo_anim_flecha_solo += delta
	var rebote_a := sin(_tiempo_anim_flecha_solo * 5.2) * 7.0
	var rebote_b := sin(_tiempo_anim_flecha_solo * 5.2 + PI * 0.65) * 7.0
	var sin_sel := personaje_seleccionado_solo.is_empty()
	var es_vivo := (personaje_seleccionado_solo == "jugador")
	if is_instance_valid(flecha_vivo_solo):
		var dy_v := rebote_a if (sin_sel or es_vivo) else 0.0
		flecha_vivo_solo.offset_top = -24.0 + dy_v
		flecha_vivo_solo.offset_bottom = 24.0 + dy_v
	if is_instance_valid(flecha_fantasma_solo):
		var dy_f := rebote_b if sin_sel else (rebote_a if not es_vivo else 0.0)
		flecha_fantasma_solo.offset_top = -24.0 + dy_f
		flecha_fantasma_solo.offset_bottom = 24.0 + dy_f

func _seleccionar_personaje_solo(nuevo_personaje: String):
	personaje_seleccionado_solo = nuevo_personaje
	_actualizar_seleccion_visual_un_jugador()
	if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("reproducir_animacion_seleccion"):
		menu.background_3d.reproducir_animacion_seleccion(nuevo_personaje)
	if is_instance_valid(btn_iniciar_solo):
		btn_iniciar_solo.pivot_offset = btn_iniciar_solo.size * 0.5
		var tw := menu.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn_iniciar_solo, "scale", Vector2(1.12, 1.12), 0.14)
		tw.tween_property(btn_iniciar_solo, "scale", Vector2.ONE, 0.14)

func _actualizar_seleccion_visual_un_jugador():
	var sin_sel := personaje_seleccionado_solo.is_empty()
	var es_vivo := (personaje_seleccionado_solo == "jugador")

	if is_instance_valid(flecha_vivo_solo):
		flecha_vivo_solo.modulate = Color(1.0, 0.90, 0.30, 1.0) if (sin_sel or es_vivo) else Color(1.0, 1.0, 1.0, 0.22)
	if is_instance_valid(flecha_fantasma_solo):
		flecha_fantasma_solo.modulate = Color(0.40, 0.90, 1.0, 1.0) if (sin_sel or not es_vivo) else Color(1.0, 1.0, 1.0, 0.22)

	if is_instance_valid(lbl_subtitulo_solo):
		if sin_sel:
			lbl_subtitulo_solo.text = "Toca un lado para elegir tu personaje"
			lbl_subtitulo_solo.add_theme_color_override(&"font_color", Color(0.92, 0.95, 1.0, 0.92))
		elif es_vivo:
			lbl_subtitulo_solo.text = "☀  JUGADOR VIVO · Plano Físico"
			lbl_subtitulo_solo.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.55, 1.0))
		else:
			lbl_subtitulo_solo.text = "🌙  FANTASMA · Plano Espiritual"
			lbl_subtitulo_solo.add_theme_color_override(&"font_color", Color(0.55, 0.92, 1.0, 1.0))

	if is_instance_valid(btn_iniciar_solo):
		btn_iniciar_solo.disabled = sin_sel
		if sin_sel:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn_iniciar_solo, 32, Color(0.75, 0.80, 0.90, 0.35), Color(0.10, 0.13, 0.20, 0.45))
		elif es_vivo:
			EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_iniciar_solo, 32)
		else:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn_iniciar_solo, 32, Color(0.50, 0.92, 1.0, 0.96), Color(0.10, 0.42, 0.65, 0.92))

	if not sin_sel and is_instance_valid(menu.panel_mapa_niveles):
		menu.panel_mapa_niveles.configurar_personaje(personaje_seleccionado_solo)

	if is_instance_valid(menu) and menu.has_method("cambiar_color_ambiente"):
		if sin_sel:
			menu.cambiar_color_ambiente(Color(0, 0, 0, 0), 0.35)
			if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("set_rift_focus"):
				menu.background_3d.set_rift_focus(0.50, 0.35)
		elif es_vivo:
			menu.cambiar_color_ambiente(Color(1.0, 0.72, 0.18, 0.14), 0.45)
		else:
			menu.cambiar_color_ambiente(Color(0.12, 0.55, 1.0, 0.16), 0.45)
