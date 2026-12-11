extends Node
class_name MenuLobbyCtrl

const CatalogoNiveles = preload("res://scripts/core/catalogo_niveles.gd")
const AmigosManagerScript = preload("res://scripts/core/amigos_manager.gd")
const ChatVozManagerScript = preload("res://scripts/core/chat_voz_manager.gd")

var menu: Control
var _mat_unselected: StandardMaterial3D
var _tiempo_anim_lobby: float = 0.0

var hbox_info_sala: HBoxContainer
var lbl_info_sala: Label
var btn_copiar_codigo_lobby: Button
var lbl_ping_lobby: Label
var btn_agregar_amigo_lobby: Button

# UI En Vivo Fullscreen (Multijugador)
var btn_zona_vivo_lobby: Button
var btn_zona_fantasma_lobby: Button
var lbl_estado_lobby_live: Label
var flecha_vivo_lobby: Label
var flecha_fantasma_lobby: Label
var lbl_tag_vivo_lobby: Label
var lbl_tag_fantasma_lobby: Label
var btn_volver_lobby_live: Button
var lbl_nivel_lobby_live: Label
var btn_mapa_lobby_live: Button
var btn_iniciar_lobby_live: Button
var btn_listo_lobby_live: Button

var _ultimo_pj_vivo_peer: int = 0
var _ultimo_pj_fantasma_peer: int = 0

# Chat de Sala y Voz (Lobby)
var btn_voz_toggle_lobby: Button
var btn_mute_lobby: Button
var btn_ptt_lobby: Button
var lbl_voz_estado_lobby: Label
var panel_chat_lobby: PanelContainer
var vbox_chat_cuerpo: VBoxContainer
var btn_toggle_chat_lobby: Button
var lbl_titulo_chat_lobby: Label
var rich_chat_lobby: RichTextLabel
var input_chat_lobby: LineEdit
var btn_enviar_chat_lobby: Button
var _chat_lobby_colapsado: bool = false
var _mensajes_no_leidos_lobby: int = 0


func _init():
	pass


func init(p_menu: Control):
	menu = p_menu
	_mat_unselected = StandardMaterial3D.new()
	_mat_unselected.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_unselected.albedo_color = Color(0.2, 0.2, 0.2, 0.4)

	_inicializar_ui_lobby_en_vivo()
	_conectar_senales()
	_configurar_selector_niveles()
	_estilar_botones_personaje_lobby()

func _estilar_botones_personaje_lobby() -> void:
	if is_instance_valid(menu.btn_jugador):
		menu.btn_jugador.set_meta("estilo_personalizado", true)
		EstiloMenuLimbo.aplicar_boton_vidrio(
			menu.btn_jugador,
			18,
			Color(1.0, 0.80, 0.28, 0.85),
			Color(0.24, 0.16, 0.06, 0.56)
		)
	if is_instance_valid(menu.btn_fantasma):
		menu.btn_fantasma.set_meta("estilo_personalizado", true)
		EstiloMenuLimbo.aplicar_boton_vidrio(
			menu.btn_fantasma,
			18,
			Color(0.32, 0.84, 1.0, 0.85),
			Color(0.06, 0.16, 0.26, 0.56)
		)


func _inicializar_ui_lobby_en_vivo() -> void:
	if not is_instance_valid(menu.panel_lobby):
		return

	menu.panel_lobby.set_meta("estilo_personalizado", true)
	menu.panel_lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.panel_lobby.offset_left = 0
	menu.panel_lobby.offset_top = 0
	menu.panel_lobby.offset_right = 0
	menu.panel_lobby.offset_bottom = 0
	menu.panel_lobby.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())

	var vbox_legacy := menu.panel_lobby.get_node_or_null("VBoxContainer") as Control
	if is_instance_valid(vbox_legacy):
		vbox_legacy.visible = false

	var style_empty := StyleBoxEmpty.new()

	# Zonas clicables izquierda (Vivo) y derecha (Fantasma)
	btn_zona_vivo_lobby = Button.new()
	btn_zona_vivo_lobby.name = "BtnZonaVivoLobby"
	btn_zona_vivo_lobby.set_meta("estilo_personalizado", true)
	btn_zona_vivo_lobby.flat = true
	btn_zona_vivo_lobby.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_zona_vivo_lobby.anchor_left = 0.0
	btn_zona_vivo_lobby.anchor_top = 0.0
	btn_zona_vivo_lobby.anchor_right = 0.50
	btn_zona_vivo_lobby.anchor_bottom = 1.0
	for st in ["normal", "hover", "pressed", "focus"]:
		btn_zona_vivo_lobby.add_theme_stylebox_override(st, style_empty)
	btn_zona_vivo_lobby.pressed.connect(_on_btn_jugador_pressed)
	menu.panel_lobby.add_child(btn_zona_vivo_lobby)

	btn_zona_fantasma_lobby = Button.new()
	btn_zona_fantasma_lobby.name = "BtnZonaFantasmaLobby"
	btn_zona_fantasma_lobby.set_meta("estilo_personalizado", true)
	btn_zona_fantasma_lobby.flat = true
	btn_zona_fantasma_lobby.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn_zona_fantasma_lobby.anchor_left = 0.50
	btn_zona_fantasma_lobby.anchor_top = 0.0
	btn_zona_fantasma_lobby.anchor_right = 1.0
	btn_zona_fantasma_lobby.anchor_bottom = 1.0
	for st in ["normal", "hover", "pressed", "focus"]:
		btn_zona_fantasma_lobby.add_theme_stylebox_override(st, style_empty)
	btn_zona_fantasma_lobby.pressed.connect(_on_btn_fantasma_pressed)
	menu.panel_lobby.add_child(btn_zona_fantasma_lobby)

	# Encabezado superior centrado
	var vbox_header := VBoxContainer.new()
	vbox_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	vbox_header.offset_top = 20
	vbox_header.offset_bottom = 186
	vbox_header.add_theme_constant_override("separation", 4)
	menu.panel_lobby.add_child(vbox_header)

	var title_lobby := Label.new()
	title_lobby.set_meta("estilo_personalizado", true)
	title_lobby.text = "Sala Cooperativa"
	title_lobby.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	title_lobby.add_theme_font_size_override(&"font_size", 38)
	title_lobby.add_theme_color_override(&"font_color", Color(1.0, 0.97, 0.88, 1.0))
	title_lobby.add_theme_color_override(&"font_outline_color", Color(0.06, 0.04, 0.02, 0.92))
	title_lobby.add_theme_constant_override(&"outline_size", 7)
	title_lobby.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	title_lobby.add_theme_constant_override(&"shadow_offset_y", 3)
	vbox_header.add_child(title_lobby)

	lbl_estado_lobby_live = Label.new()
	lbl_estado_lobby_live.set_meta("estilo_personalizado", true)
	lbl_estado_lobby_live.text = "Toca un lado para elegir tu personaje"
	lbl_estado_lobby_live.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_estado_lobby_live.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_estado_lobby_live.add_theme_font_size_override(&"font_size", 15)
	lbl_estado_lobby_live.add_theme_color_override(&"font_color", Color(0.92, 0.95, 1.0, 0.94))
	lbl_estado_lobby_live.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.08, 0.90))
	lbl_estado_lobby_live.add_theme_constant_override(&"outline_size", 4)
	vbox_header.add_child(lbl_estado_lobby_live)

	var center_info := CenterContainer.new()
	center_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_header.add_child(center_info)

	var pill_info := PanelContainer.new()
	pill_info.set_meta("estilo_personalizado", true)
	pill_info.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(18, 0.52, Color(0.07, 0.10, 0.17), Color(1.0, 1.0, 1.0, 0.34), 1))
	center_info.add_child(pill_info)

	hbox_info_sala = HBoxContainer.new()
	hbox_info_sala.name = "HBoxInfoSala"
	hbox_info_sala.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_info_sala.add_theme_constant_override("separation", 10)
	pill_info.add_child(hbox_info_sala)

	lbl_info_sala = Label.new()
	lbl_info_sala.set_meta("estilo_personalizado", true)
	lbl_info_sala.text = ""
	lbl_info_sala.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_info_sala.add_theme_font_size_override(&"font_size", 13)
	lbl_info_sala.add_theme_color_override(&"font_color", Color(0.82, 0.92, 1.0))
	hbox_info_sala.add_child(lbl_info_sala)

	btn_copiar_codigo_lobby = Button.new()
	btn_copiar_codigo_lobby.set_meta("estilo_personalizado", true)
	btn_copiar_codigo_lobby.text = "📋 Copiar"
	btn_copiar_codigo_lobby.custom_minimum_size = Vector2(92, 28)
	btn_copiar_codigo_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_copiar_codigo_lobby, 14)
	btn_copiar_codigo_lobby.pressed.connect(_on_btn_copiar_codigo_lobby_pressed)
	hbox_info_sala.add_child(btn_copiar_codigo_lobby)

	lbl_ping_lobby = Label.new()
	lbl_ping_lobby.set_meta("estilo_personalizado", true)
	lbl_ping_lobby.text = "Ping: -- ms"
	lbl_ping_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_ping_lobby.add_theme_font_size_override(&"font_size", 13)
	lbl_ping_lobby.add_theme_color_override(&"font_color", Color(0.65, 0.85, 0.7))
	hbox_info_sala.add_child(lbl_ping_lobby)

	btn_agregar_amigo_lobby = Button.new()
	btn_agregar_amigo_lobby.set_meta("estilo_personalizado", true)
	btn_agregar_amigo_lobby.text = "➕ Amigo"
	btn_agregar_amigo_lobby.visible = false
	btn_agregar_amigo_lobby.custom_minimum_size = Vector2(92, 28)
	btn_agregar_amigo_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_agregar_amigo_lobby, 14)
	btn_agregar_amigo_lobby.pressed.connect(_on_btn_agregar_amigo_lobby_pressed)
	hbox_info_sala.add_child(btn_agregar_amigo_lobby)

	# Barra compacta de Chat de Voz (opcional)
	var center_voz := CenterContainer.new()
	center_voz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox_header.add_child(center_voz)

	var pill_voz := PanelContainer.new()
	pill_voz.set_meta("estilo_personalizado", true)
	pill_voz.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(16, 0.50, Color(0.06, 0.10, 0.17), Color(0.75, 0.88, 1.0, 0.30), 1))
	center_voz.add_child(pill_voz)

	var hbox_voz := HBoxContainer.new()
	hbox_voz.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_voz.add_theme_constant_override("separation", 8)
	pill_voz.add_child(hbox_voz)

	btn_voz_toggle_lobby = Button.new()
	btn_voz_toggle_lobby.name = "BtnVozToggleLobby"
	btn_voz_toggle_lobby.set_meta("estilo_personalizado", true)
	btn_voz_toggle_lobby.text = "🎙️ Voz: OFF"
	btn_voz_toggle_lobby.custom_minimum_size = Vector2(108, 28)
	btn_voz_toggle_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_voz_toggle_lobby, 14)
	btn_voz_toggle_lobby.pressed.connect(_on_btn_voz_toggle_lobby_pressed)
	hbox_voz.add_child(btn_voz_toggle_lobby)

	btn_mute_lobby = Button.new()
	btn_mute_lobby.name = "BtnMuteLobby"
	btn_mute_lobby.set_meta("estilo_personalizado", true)
	btn_mute_lobby.text = "🎤 Activo"
	btn_mute_lobby.visible = false
	btn_mute_lobby.custom_minimum_size = Vector2(102, 28)
	btn_mute_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_mute_lobby, 14)
	btn_mute_lobby.pressed.connect(_on_btn_mute_lobby_pressed)
	hbox_voz.add_child(btn_mute_lobby)

	btn_ptt_lobby = Button.new()
	btn_ptt_lobby.name = "BtnPTTLobby"
	btn_ptt_lobby.set_meta("estilo_personalizado", true)
	btn_ptt_lobby.text = "🗣️ Mantener"
	btn_ptt_lobby.visible = false
	btn_ptt_lobby.custom_minimum_size = Vector2(106, 28)
	btn_ptt_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_ptt_lobby, 14)
	btn_ptt_lobby.button_down.connect(func(): _set_ptt_lobby(true))
	btn_ptt_lobby.button_up.connect(func(): _set_ptt_lobby(false))
	hbox_voz.add_child(btn_ptt_lobby)

	lbl_voz_estado_lobby = Label.new()
	lbl_voz_estado_lobby.set_meta("estilo_personalizado", true)
	lbl_voz_estado_lobby.text = ""
	lbl_voz_estado_lobby.visible = false
	lbl_voz_estado_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_voz_estado_lobby.add_theme_font_size_override(&"font_size", 12)
	lbl_voz_estado_lobby.add_theme_color_override(&"font_color", Color(0.55, 0.96, 0.72))
	hbox_voz.add_child(lbl_voz_estado_lobby)

	# Flechas ▼ y etiquetas de jugador sobre cada personaje
	flecha_vivo_lobby = Label.new()
	flecha_vivo_lobby.set_meta("estilo_personalizado", true)
	flecha_vivo_lobby.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flecha_vivo_lobby.text = "▼"
	flecha_vivo_lobby.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flecha_vivo_lobby.anchor_left = 0.26
	flecha_vivo_lobby.anchor_right = 0.26
	flecha_vivo_lobby.anchor_top = 0.34
	flecha_vivo_lobby.anchor_bottom = 0.34
	flecha_vivo_lobby.offset_left = -24
	flecha_vivo_lobby.offset_right = 24
	flecha_vivo_lobby.offset_top = -24
	flecha_vivo_lobby.offset_bottom = 24
	flecha_vivo_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	flecha_vivo_lobby.add_theme_font_size_override(&"font_size", 42)
	flecha_vivo_lobby.add_theme_color_override(&"font_outline_color", Color(0.08, 0.04, 0.0, 0.92))
	flecha_vivo_lobby.add_theme_constant_override(&"outline_size", 6)
	menu.panel_lobby.add_child(flecha_vivo_lobby)

	lbl_tag_vivo_lobby = Label.new()
	lbl_tag_vivo_lobby.set_meta("estilo_personalizado", true)
	lbl_tag_vivo_lobby.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_tag_vivo_lobby.text = "LIBRE"
	lbl_tag_vivo_lobby.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tag_vivo_lobby.anchor_left = 0.26
	lbl_tag_vivo_lobby.anchor_right = 0.26
	lbl_tag_vivo_lobby.anchor_top = 0.34
	lbl_tag_vivo_lobby.anchor_bottom = 0.34
	lbl_tag_vivo_lobby.offset_left = -140
	lbl_tag_vivo_lobby.offset_right = 140
	lbl_tag_vivo_lobby.offset_top = -54
	lbl_tag_vivo_lobby.offset_bottom = -26
	lbl_tag_vivo_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_tag_vivo_lobby.add_theme_font_size_override(&"font_size", 15)
	lbl_tag_vivo_lobby.add_theme_color_override(&"font_color", Color(1.0, 0.93, 0.65, 0.95))
	lbl_tag_vivo_lobby.add_theme_color_override(&"font_outline_color", Color(0.06, 0.04, 0.01, 0.94))
	lbl_tag_vivo_lobby.add_theme_constant_override(&"outline_size", 5)
	menu.panel_lobby.add_child(lbl_tag_vivo_lobby)

	flecha_fantasma_lobby = Label.new()
	flecha_fantasma_lobby.set_meta("estilo_personalizado", true)
	flecha_fantasma_lobby.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flecha_fantasma_lobby.text = "▼"
	flecha_fantasma_lobby.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flecha_fantasma_lobby.anchor_left = 0.77
	flecha_fantasma_lobby.anchor_right = 0.77
	flecha_fantasma_lobby.anchor_top = 0.34
	flecha_fantasma_lobby.anchor_bottom = 0.34
	flecha_fantasma_lobby.offset_left = -24
	flecha_fantasma_lobby.offset_right = 24
	flecha_fantasma_lobby.offset_top = -24
	flecha_fantasma_lobby.offset_bottom = 24
	flecha_fantasma_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	flecha_fantasma_lobby.add_theme_font_size_override(&"font_size", 42)
	flecha_fantasma_lobby.add_theme_color_override(&"font_outline_color", Color(0.02, 0.06, 0.14, 0.92))
	flecha_fantasma_lobby.add_theme_constant_override(&"outline_size", 6)
	menu.panel_lobby.add_child(flecha_fantasma_lobby)

	lbl_tag_fantasma_lobby = Label.new()
	lbl_tag_fantasma_lobby.set_meta("estilo_personalizado", true)
	lbl_tag_fantasma_lobby.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_tag_fantasma_lobby.text = "LIBRE"
	lbl_tag_fantasma_lobby.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tag_fantasma_lobby.anchor_left = 0.77
	lbl_tag_fantasma_lobby.anchor_right = 0.77
	lbl_tag_fantasma_lobby.anchor_top = 0.34
	lbl_tag_fantasma_lobby.anchor_bottom = 0.34
	lbl_tag_fantasma_lobby.offset_left = -140
	lbl_tag_fantasma_lobby.offset_right = 140
	lbl_tag_fantasma_lobby.offset_top = -54
	lbl_tag_fantasma_lobby.offset_bottom = -26
	lbl_tag_fantasma_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_tag_fantasma_lobby.add_theme_font_size_override(&"font_size", 15)
	lbl_tag_fantasma_lobby.add_theme_color_override(&"font_color", Color(0.65, 0.93, 1.0, 0.95))
	lbl_tag_fantasma_lobby.add_theme_color_override(&"font_outline_color", Color(0.01, 0.04, 0.10, 0.94))
	lbl_tag_fantasma_lobby.add_theme_constant_override(&"outline_size", 5)
	menu.panel_lobby.add_child(lbl_tag_fantasma_lobby)

	# Botón Volver / Salir de sala (Esquina inferior izquierda)
	btn_volver_lobby_live = Button.new()
	btn_volver_lobby_live.name = "BtnVolverLobbyLive"
	btn_volver_lobby_live.set_meta("estilo_personalizado", true)
	btn_volver_lobby_live.text = "←"
	btn_volver_lobby_live.tooltip_text = "Salir de la sala"
	btn_volver_lobby_live.custom_minimum_size = Vector2(88, 88)
	btn_volver_lobby_live.anchor_left = 0.0
	btn_volver_lobby_live.anchor_top = 1.0
	btn_volver_lobby_live.anchor_bottom = 1.0
	btn_volver_lobby_live.offset_left = 32
	btn_volver_lobby_live.offset_top = -120
	btn_volver_lobby_live.offset_right = 120
	btn_volver_lobby_live.offset_bottom = -32
	btn_volver_lobby_live.add_theme_font_size_override(&"font_size", 36)
	EstiloMenuLimbo.aplicar_pill_hud(btn_volver_lobby_live, 30)
	btn_volver_lobby_live.pressed.connect(_on_btn_desconectar_pressed)
	menu.panel_lobby.add_child(btn_volver_lobby_live)

	# Barra inferior central: Nivel seleccionado + Mapa de Niveles (Host)
	var center_bottom := CenterContainer.new()
	center_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_bottom.anchor_left = 0.0
	center_bottom.anchor_right = 1.0
	center_bottom.anchor_top = 1.0
	center_bottom.anchor_bottom = 1.0
	center_bottom.offset_left = 140
	center_bottom.offset_right = -148
	center_bottom.offset_top = -104
	center_bottom.offset_bottom = -32
	menu.panel_lobby.add_child(center_bottom)

	var pill_nivel := PanelContainer.new()
	pill_nivel.set_meta("estilo_personalizado", true)
	pill_nivel.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(22, 0.56, Color(0.07, 0.10, 0.17), Color(1.0, 1.0, 1.0, 0.36), 1))
	center_bottom.add_child(pill_nivel)

	var hbox_nivel := HBoxContainer.new()
	hbox_nivel.add_theme_constant_override("separation", 12)
	hbox_nivel.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_nivel.add_child(hbox_nivel)

	lbl_nivel_lobby_live = Label.new()
	lbl_nivel_lobby_live.set_meta("estilo_personalizado", true)
	lbl_nivel_lobby_live.text = "🗺️ Nivel 1: El Despertar Separado"
	lbl_nivel_lobby_live.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_nivel_lobby_live.add_theme_font_size_override(&"font_size", 14)
	lbl_nivel_lobby_live.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.86, 0.96))
	hbox_nivel.add_child(lbl_nivel_lobby_live)

	btn_mapa_lobby_live = Button.new()
	btn_mapa_lobby_live.name = "BtnMapaLobbyLive"
	btn_mapa_lobby_live.set_meta("estilo_personalizado", true)
	btn_mapa_lobby_live.text = "🗺️ Mapa de Niveles"
	btn_mapa_lobby_live.custom_minimum_size = Vector2(185, 40)
	btn_mapa_lobby_live.add_theme_font_size_override(&"font_size", 14)
	EstiloMenuLimbo.aplicar_pill_hud(btn_mapa_lobby_live, 18)
	btn_mapa_lobby_live.pressed.connect(abrir_mapa_niveles_multi)
	hbox_nivel.add_child(btn_mapa_lobby_live)

	# Botón Iniciar Partida (Host - Esquina inferior derecha)
	btn_iniciar_lobby_live = Button.new()
	btn_iniciar_lobby_live.name = "BtnIniciarLobbyLive"
	btn_iniciar_lobby_live.set_meta("estilo_personalizado", true)
	btn_iniciar_lobby_live.text = "▶"
	btn_iniciar_lobby_live.tooltip_text = "Iniciar Partida"
	btn_iniciar_lobby_live.custom_minimum_size = Vector2(96, 96)
	btn_iniciar_lobby_live.anchor_left = 1.0
	btn_iniciar_lobby_live.anchor_top = 1.0
	btn_iniciar_lobby_live.anchor_right = 1.0
	btn_iniciar_lobby_live.anchor_bottom = 1.0
	btn_iniciar_lobby_live.offset_left = -128
	btn_iniciar_lobby_live.offset_top = -128
	btn_iniciar_lobby_live.offset_right = -32
	btn_iniciar_lobby_live.offset_bottom = -32
	btn_iniciar_lobby_live.add_theme_font_size_override(&"font_size", 38)
	EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_iniciar_lobby_live, 32)
	btn_iniciar_lobby_live.pressed.connect(_on_btn_iniciar_pressed)
	menu.panel_lobby.add_child(btn_iniciar_lobby_live)

	# Botón Listo (Cliente - Esquina inferior derecha)
	btn_listo_lobby_live = Button.new()
	btn_listo_lobby_live.name = "BtnListoLobbyLive"
	btn_listo_lobby_live.set_meta("estilo_personalizado", true)
	btn_listo_lobby_live.toggle_mode = true
	btn_listo_lobby_live.visible = false
	btn_listo_lobby_live.text = "✓"
	btn_listo_lobby_live.tooltip_text = "Prepararse"
	btn_listo_lobby_live.custom_minimum_size = Vector2(96, 96)
	btn_listo_lobby_live.anchor_left = 1.0
	btn_listo_lobby_live.anchor_top = 1.0
	btn_listo_lobby_live.anchor_right = 1.0
	btn_listo_lobby_live.anchor_bottom = 1.0
	btn_listo_lobby_live.offset_left = -128
	btn_listo_lobby_live.offset_top = -128
	btn_listo_lobby_live.offset_right = -32
	btn_listo_lobby_live.offset_bottom = -32
	btn_listo_lobby_live.add_theme_font_size_override(&"font_size", 38)
	EstiloMenuLimbo.aplicar_boton_vidrio(btn_listo_lobby_live, 32, Color(0.50, 0.92, 1.0, 0.92), Color(0.10, 0.40, 0.60, 0.85))
	btn_listo_lobby_live.toggled.connect(_on_btn_listo_toggled)
	menu.panel_lobby.add_child(btn_listo_lobby_live)

	# Panel de Chat de Sala (esquina inferior izquierda sobre el botón Volver)
	panel_chat_lobby = PanelContainer.new()
	panel_chat_lobby.name = "PanelChatLobby"
	panel_chat_lobby.set_meta("estilo_personalizado", true)
	panel_chat_lobby.anchor_left = 0.0
	panel_chat_lobby.anchor_top = 1.0
	panel_chat_lobby.anchor_bottom = 1.0
	panel_chat_lobby.offset_left = 24
	panel_chat_lobby.offset_right = 374
	panel_chat_lobby.offset_top = -355
	panel_chat_lobby.offset_bottom = -132
	panel_chat_lobby.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(20, 0.62, Color(0.06, 0.09, 0.16), Color(1.0, 1.0, 1.0, 0.36), 1))
	menu.panel_lobby.add_child(panel_chat_lobby)

	var vbox_chat_root := VBoxContainer.new()
	vbox_chat_root.add_theme_constant_override("separation", 6)
	panel_chat_lobby.add_child(vbox_chat_root)

	var hbox_chat_head := HBoxContainer.new()
	hbox_chat_head.add_theme_constant_override("separation", 6)
	vbox_chat_root.add_child(hbox_chat_head)

	lbl_titulo_chat_lobby = Label.new()
	lbl_titulo_chat_lobby.set_meta("estilo_personalizado", true)
	lbl_titulo_chat_lobby.text = "💬 Chat de Sala"
	lbl_titulo_chat_lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_titulo_chat_lobby.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_titulo_chat_lobby.add_theme_font_size_override(&"font_size", 13)
	lbl_titulo_chat_lobby.add_theme_color_override(&"font_color", Color(0.92, 0.96, 1.0))
	hbox_chat_head.add_child(lbl_titulo_chat_lobby)

	btn_toggle_chat_lobby = Button.new()
	btn_toggle_chat_lobby.set_meta("estilo_personalizado", true)
	btn_toggle_chat_lobby.text = "▾"
	btn_toggle_chat_lobby.custom_minimum_size = Vector2(30, 26)
	btn_toggle_chat_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_toggle_chat_lobby, 10)
	btn_toggle_chat_lobby.pressed.connect(_on_btn_toggle_chat_lobby_pressed)
	hbox_chat_head.add_child(btn_toggle_chat_lobby)

	vbox_chat_cuerpo = VBoxContainer.new()
	vbox_chat_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox_chat_cuerpo.add_theme_constant_override("separation", 6)
	vbox_chat_root.add_child(vbox_chat_cuerpo)

	rich_chat_lobby = RichTextLabel.new()
	rich_chat_lobby.set_meta("estilo_personalizado", true)
	rich_chat_lobby.bbcode_enabled = true
	rich_chat_lobby.scroll_following = true
	rich_chat_lobby.fit_content = false
	rich_chat_lobby.selection_enabled = false
	rich_chat_lobby.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rich_chat_lobby.custom_minimum_size = Vector2(0, 115)
	rich_chat_lobby.add_theme_font_override(&"normal_font", EstiloMenuLimbo.obtener_fuente_ui())
	rich_chat_lobby.add_theme_font_override(&"bold_font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	rich_chat_lobby.add_theme_font_size_override(&"normal_font_size", 13)
	rich_chat_lobby.add_theme_font_size_override(&"bold_font_size", 13)
	vbox_chat_cuerpo.add_child(rich_chat_lobby)

	var hbox_chat_in := HBoxContainer.new()
	hbox_chat_in.add_theme_constant_override("separation", 6)
	vbox_chat_cuerpo.add_child(hbox_chat_in)

	input_chat_lobby = LineEdit.new()
	input_chat_lobby.set_meta("estilo_personalizado", true)
	input_chat_lobby.placeholder_text = "Escribe en la sala..."
	input_chat_lobby.max_length = 160
	input_chat_lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_chat_lobby.add_theme_font_size_override(&"font_size", 13)
	var sb_in := StyleBoxFlat.new()
	sb_in.bg_color = Color(0.05, 0.08, 0.14, 0.78)
	sb_in.border_color = Color(0.70, 0.85, 1.0, 0.35)
	sb_in.set_border_width_all(1)
	sb_in.set_corner_radius_all(10)
	sb_in.content_margin_left = 10
	sb_in.content_margin_right = 10
	input_chat_lobby.add_theme_stylebox_override(&"normal", sb_in)
	input_chat_lobby.add_theme_stylebox_override(&"focus", sb_in)
	input_chat_lobby.text_submitted.connect(func(_txt: String): _enviar_chat_lobby())
	hbox_chat_in.add_child(input_chat_lobby)

	btn_enviar_chat_lobby = Button.new()
	btn_enviar_chat_lobby.set_meta("estilo_personalizado", true)
	btn_enviar_chat_lobby.text = "Enviar"
	btn_enviar_chat_lobby.custom_minimum_size = Vector2(72, 32)
	btn_enviar_chat_lobby.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(btn_enviar_chat_lobby, 12)
	btn_enviar_chat_lobby.pressed.connect(_enviar_chat_lobby)
	hbox_chat_in.add_child(btn_enviar_chat_lobby)


func _conectar_senales():
	menu.get_node("PanelLobby/VBoxContainer/BtnDesconectar").pressed.connect(_on_btn_desconectar_pressed)
	menu.get_node("PanelLobby/VBoxContainer/HBoxPersonajes/BtnJugador").pressed.connect(_on_btn_jugador_pressed)
	menu.get_node("PanelLobby/VBoxContainer/HBoxPersonajes/BtnFantasma").pressed.connect(_on_btn_fantasma_pressed)
	menu.get_node("PanelLobby/VBoxContainer/BtnListo").toggled.connect(_on_btn_listo_toggled)
	menu.get_node("PanelLobby/VBoxContainer/HostControls/SelectorModo").item_selected.connect(_on_selector_modo_item_selected)
	menu.get_node("PanelLobby/VBoxContainer/HostControls/SelectorNivel").item_selected.connect(_on_selector_nivel_item_selected)
	menu.get_node("PanelLobby/VBoxContainer/HostControls/BtnIniciar").pressed.connect(_on_btn_iniciar_pressed)
	
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.conexion_establecida.connect(_on_conexion_establecida)
		RedManager.conexion_perdida.connect(_on_conexion_perdida)
		RedManager.personajes_actualizados.connect(_on_personajes_actualizados)
		RedManager.ready_estados_actualizados.connect(_on_ready_estados_actualizados)
		RedManager.modo_juego_actualizado.connect(_on_modo_juego_actualizado)
		if RedManager.has_signal("nivel_actualizado"):
			RedManager.nivel_actualizado.connect(func(_idx): _actualizar_ui_lobby())
		if RedManager.has_signal("nombres_actualizados"):
			RedManager.nombres_actualizados.connect(func(_n):
				_actualizar_ui_lobby()
				_actualizar_lobby_3d()
			)
		if RedManager.has_signal("sala_info_actualizada"):
			RedManager.sala_info_actualizada.connect(func(_nom, _cod, _priv): _actualizar_barra_info_sala())
		if RedManager.has_signal("ping_actualizado"):
			RedManager.ping_actualizado.connect(_on_ping_actualizado_lobby)

		var cv: Node = _obtener_chat_voz()
		if is_instance_valid(cv):
			if cv.has_signal("mensaje_recibido") and not cv.mensaje_recibido.is_connected(_on_chat_mensaje_recibido_lobby):
				cv.mensaje_recibido.connect(_on_chat_mensaje_recibido_lobby)
			if cv.has_signal("historial_limpiado") and not cv.historial_limpiado.is_connected(_on_chat_historial_limpiado_lobby):
				cv.historial_limpiado.connect(_on_chat_historial_limpiado_lobby)
			if cv.has_signal("estado_voz_actualizado") and not cv.estado_voz_actualizado.is_connected(_actualizar_ui_voz_lobby):
				cv.estado_voz_actualizado.connect(_actualizar_ui_voz_lobby)
			if cv.has_signal("config_chat_voz_actualizada") and not cv.config_chat_voz_actualizada.is_connected(_actualizar_ui_voz_lobby):
				cv.config_chat_voz_actualizada.connect(_actualizar_ui_voz_lobby)
			if cv.has_signal("aviso_voz") and not cv.aviso_voz.is_connected(_on_aviso_voz_lobby):
				cv.aviso_voz.connect(_on_aviso_voz_lobby)
		
		# Si ya estamos conectados, ir directo al lobby
		if menu.multiplayer.multiplayer_peer and not (menu.multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_on_conexion_establecida()


func _obtener_mi_peer_id() -> int:
	if is_instance_valid(menu) and menu.multiplayer != null and menu.multiplayer.has_multiplayer_peer():
		return menu.multiplayer.get_unique_id()
	return 0


func process(delta):
	if not is_instance_valid(menu) or not is_instance_valid(menu.panel_lobby) or not menu.panel_lobby.visible:
		return
	_tiempo_anim_lobby += delta
	var rebote_a := sin(_tiempo_anim_lobby * 5.2) * 7.0
	var rebote_b := sin(_tiempo_anim_lobby * 5.2 + PI * 0.65) * 7.0
	var mi_id := _obtener_mi_peer_id()
	var animar_v := (_ultimo_pj_vivo_peer == 0 or _ultimo_pj_vivo_peer == mi_id)
	var animar_f := (_ultimo_pj_fantasma_peer == 0 or _ultimo_pj_fantasma_peer == mi_id)
	if is_instance_valid(flecha_vivo_lobby):
		var dy_v := rebote_a if animar_v else 0.0
		flecha_vivo_lobby.offset_top = -24.0 + dy_v
		flecha_vivo_lobby.offset_bottom = 24.0 + dy_v
	if is_instance_valid(flecha_fantasma_lobby):
		var dy_f := (rebote_b if _ultimo_pj_vivo_peer == 0 else rebote_a) if animar_f else 0.0
		flecha_fantasma_lobby.offset_top = -24.0 + dy_f
		flecha_fantasma_lobby.offset_bottom = 24.0 + dy_f


func _configurar_selector_niveles():
	menu.selector_nivel.clear()
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var todos_niveles = CatalogoNiveles.obtener_todos_los_niveles()
	for i in range(todos_niveles.size()):
		var n_info = todos_niveles[i]
		var prefijo = "🌟 " if n_info.get("es_historia", false) else "🧪 "
		menu.selector_nivel.add_item(prefijo + str(n_info.get("titulo", "Nivel %d" % (i + 1))), i)


func _on_conexion_establecida():
	menu.autoconectando = false
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		if RedManager.iniciar_directo_p2p:
			pass
		else:
			menu.mostrar_panel(menu.panel_lobby)
			_actualizar_ui_lobby()
			_actualizar_lobby_3d()
			_sincronizar_historial_chat_lobby()
			_actualizar_ui_voz_lobby()


func _on_conexion_perdida():
	_resetear_seleccion_lobby()
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var era_online = is_instance_valid(RedManager) and not RedManager.es_lan_previo
	
	if menu.autoconectando:
		menu.autoconectando = false
		menu.mostrar_panel(menu.panel_principal)
	else:
		if era_online:
			menu.mostrar_panel(menu.panel_salas)
			menu.btn_crear_sala.disabled = false
			menu.btn_crear_sala.text = "➕ Crear"
		else:
			menu.mostrar_panel(menu.panel_jugar)
		menu.lobby_status_label.text = "Desconectado o error de conexión."


func _on_btn_volver_lobby_pressed():
	await _on_btn_desconectar_pressed()


func _on_btn_desconectar_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var era_online = is_instance_valid(RedManager) and not RedManager.es_lan_previo
	if is_instance_valid(RedManager):
		await RedManager.desconectar(true, true)
		
	if era_online:
		menu.mostrar_panel(menu.panel_salas)
		menu.btn_crear_sala.disabled = false
		menu.btn_crear_sala.text = "➕ Crear"
		if is_instance_valid(menu.matchmaking_ctrl) and menu.matchmaking_ctrl.has_method("_actualizar_lista_salas_eos"):
			menu.matchmaking_ctrl._actualizar_lista_salas_eos()
	else:
		menu.mostrar_panel(menu.panel_jugar)


func _on_btn_jugador_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.rpc_seleccionar_personaje.rpc("jugador")


func _on_btn_fantasma_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.rpc_seleccionar_personaje.rpc("fantasma")


func _on_btn_listo_toggled(button_pressed):
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.rpc_establecer_listo.rpc(button_pressed)
		menu.btn_listo.text = "¡Listo!" if button_pressed else "Prepararse"


func _on_selector_modo_item_selected(index):
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		var modo = "historia" if index == 0 else "libre"
		var mi_id = _obtener_mi_peer_id()
		if mi_id == RedManager.get_lider_peer_id():
			RedManager.rpc_establecer_modo.rpc(modo)


func _on_selector_nivel_item_selected(index):
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		var mi_id = _obtener_mi_peer_id()
		if mi_id == RedManager.get_lider_peer_id():
			RedManager.rpc_establecer_nivel.rpc(index)


func _on_btn_iniciar_pressed():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		var mi_id = _obtener_mi_peer_id()
		var lider_id = RedManager.get_lider_peer_id()
		if mi_id == lider_id:
			var modo = "historia" if menu.selector_modo.selected == 0 else "libre"
			var idx_nivel = menu.selector_nivel.selected
			menu.lobby_status_label.text = "Cargando nivel... Modo: " + modo
			RedManager.rpc_solicitar_inicio.rpc(modo, idx_nivel)
		else:
			menu.lobby_status_label.text = "Error: No eres el líder."


func _on_personajes_actualizados(peer_personajes):
	var vivo_peer := 0
	var fant_peer := 0
	if peer_personajes is Dictionary:
		for p in peer_personajes:
			if peer_personajes[p] == "jugador":
				vivo_peer = int(p)
			elif peer_personajes[p] == "fantasma":
				fant_peer = int(p)

	if vivo_peer != _ultimo_pj_vivo_peer and vivo_peer != 0:
		if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("reproducir_animacion_seleccion"):
			menu.background_3d.reproducir_animacion_seleccion("jugador")
	if fant_peer != _ultimo_pj_fantasma_peer and fant_peer != 0:
		if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("reproducir_animacion_seleccion"):
			menu.background_3d.reproducir_animacion_seleccion("fantasma")

	_ultimo_pj_vivo_peer = vivo_peer
	_ultimo_pj_fantasma_peer = fant_peer

	_actualizar_ui_lobby()
	_actualizar_lobby_3d()
	if is_instance_valid(menu.panel_lobby) and menu.panel_lobby.visible:
		actualizar_fondo_lobby()


func _on_ready_estados_actualizados(_peer_listos):
	_actualizar_ui_lobby()
	_actualizar_lobby_3d()


func _on_modo_juego_actualizado(_modo):
	_actualizar_ui_lobby()
	_actualizar_lobby_3d()


func _on_ping_actualizado_lobby(ms: int) -> void:
	if not is_instance_valid(lbl_ping_lobby):
		return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var ruta := ""
	if is_instance_valid(RedManager) and not str(RedManager.ruta_conexion_actual).is_empty():
		ruta = " · " + str(RedManager.ruta_conexion_actual)
	if ms < 0:
		lbl_ping_lobby.text = "Ping: -- ms" + ruta
		lbl_ping_lobby.add_theme_color_override("font_color", Color(0.65, 0.72, 0.85))
	elif ms >= 999:
		lbl_ping_lobby.text = "Ping: Sin resp." + ruta
		lbl_ping_lobby.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	else:
		lbl_ping_lobby.text = "Ping: %d ms%s" % [ms, ruta]
		if ms < 80:
			lbl_ping_lobby.add_theme_color_override("font_color", Color(0.35, 0.95, 0.45))
		elif ms < 150:
			lbl_ping_lobby.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		else:
			lbl_ping_lobby.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))


func _on_btn_copiar_codigo_lobby_pressed() -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager):
		return
	var texto_copiar := ""
	if RedManager.es_lan_previo:
		texto_copiar = RedManager.get_local_ip()
	elif not str(RedManager.codigo_sala_actual).is_empty():
		texto_copiar = str(RedManager.codigo_sala_actual)
	else:
		var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
		if is_instance_valid(EosManager):
			texto_copiar = str(EosManager.local_product_user_id)
	if not texto_copiar.is_empty():
		DisplayServer.clipboard_set(texto_copiar)
		if is_instance_valid(btn_copiar_codigo_lobby):
			btn_copiar_codigo_lobby.text = "✓ Copiado"
			get_tree().create_timer(1.5).timeout.connect(func():
				if is_instance_valid(btn_copiar_codigo_lobby):
					btn_copiar_codigo_lobby.text = "📋 Copiar"
			)


func _on_btn_agregar_amigo_lobby_pressed() -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager):
		return
	var nombre_comp: String = RedManager.obtener_nombre_companero()
	var puid_comp: String = RedManager.obtener_puid_companero()
	var ip_comp := ""
	if RedManager.es_lan_previo and not RedManager.es_host_previo:
		ip_comp = RedManager.ultima_conexion_ip
	if nombre_comp.is_empty():
		nombre_comp = "Compañero"
	var dato := puid_comp if not puid_comp.is_empty() else ip_comp
	if dato.is_empty():
		return
	AmigosManagerScript.agregar_o_actualizar(nombre_comp, dato, ip_comp)
	if is_instance_valid(menu.amigos_opciones_ctrl):
		menu.amigos_opciones_ctrl._actualizar_lista_amigos()
	if is_instance_valid(btn_agregar_amigo_lobby):
		btn_agregar_amigo_lobby.text = "✓ Agregado"
		btn_agregar_amigo_lobby.disabled = true


func _actualizar_barra_info_sala() -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager) or not is_instance_valid(lbl_info_sala):
		return
	if RedManager.es_lan_previo:
		lbl_info_sala.text = "📡 LAN · IP: " + RedManager.get_local_ip()
		btn_copiar_codigo_lobby.visible = true
	else:
		var priv_txt := "🔒 Privada" if RedManager.sala_es_privada else "🌐 Pública"
		var cod: String = str(RedManager.codigo_sala_actual)
		if not cod.is_empty():
			lbl_info_sala.text = "%s · Código: %s" % [priv_txt, cod]
			btn_copiar_codigo_lobby.visible = true
		else:
			lbl_info_sala.text = priv_txt
			btn_copiar_codigo_lobby.visible = false

	# Mostrar botón de agregar amigo si hay compañero conectado con PUID o IP y aún no está guardado
	if is_instance_valid(btn_agregar_amigo_lobby):
		var puid_comp: String = RedManager.obtener_puid_companero()
		var tiene_comp: bool = RedManager.peer_personajes.size() >= 2
		var ya_es_amigo := false
		if not puid_comp.is_empty():
			ya_es_amigo = not AmigosManagerScript.buscar_por_puid(puid_comp).is_empty()
		elif not RedManager.es_lan_previo or RedManager.es_host_previo:
			ya_es_amigo = true # En LAN host no conocemos la IP remota del cliente
		btn_agregar_amigo_lobby.visible = tiene_comp and not ya_es_amigo and not (puid_comp.is_empty() and RedManager.es_host_previo)
		if btn_agregar_amigo_lobby.visible and btn_agregar_amigo_lobby.text != "✓ Agregado":
			btn_agregar_amigo_lobby.disabled = false
			btn_agregar_amigo_lobby.text = "➕ Amigo"


func _resetear_seleccion_lobby():
	_ultimo_pj_vivo_peer = 0
	_ultimo_pj_fantasma_peer = 0
	menu.btn_jugador.disabled = false
	menu.btn_jugador.text = "Elegir Jugador Vivo"
	menu.btn_fantasma.disabled = false
	menu.btn_fantasma.text = "Elegir Fantasma"
	menu.btn_listo.set_pressed_no_signal(false)
	menu.btn_listo.text = "Prepararse"
	if is_instance_valid(btn_listo_lobby_live):
		btn_listo_lobby_live.set_pressed_no_signal(false)

func actualizar_fondo_lobby() -> void:
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var mi_pj := ""
	if is_instance_valid(RedManager) and _obtener_mi_peer_id() > 0:
		mi_pj = str(RedManager.peer_personajes.get(_obtener_mi_peer_id(), ""))
	if menu.has_method("cambiar_color_ambiente"):
		if mi_pj == "jugador":
			menu.cambiar_color_ambiente(Color(1.0, 0.72, 0.18, 0.14), 0.45)
		elif mi_pj == "fantasma":
			menu.cambiar_color_ambiente(Color(0.12, 0.55, 1.0, 0.16), 0.45)
		else:
			menu.cambiar_color_ambiente(Color(0, 0, 0, 0), 0.35)
			if is_instance_valid(menu.background_3d) and menu.background_3d.has_method("set_rift_focus"):
				menu.background_3d.set_rift_focus(0.50, 0.35)

func abrir_mapa_niveles_multi() -> void:
	if not is_instance_valid(menu) or not is_instance_valid(menu.panel_mapa_niveles):
		return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var mi_pj := "jugador"
	var idx_nivel := 0
	if is_instance_valid(RedManager):
		idx_nivel = RedManager.nivel_actual_index
		var mi_id_map: int = _obtener_mi_peer_id()
		if mi_id_map > 0:
			var elegido := str(RedManager.peer_personajes.get(mi_id_map, ""))
			if not elegido.is_empty():
				mi_pj = elegido
	menu.panel_mapa_niveles.configurar_personaje(mi_pj)
	menu.panel_mapa_niveles.configurar_modo(true, idx_nivel)
	menu.mostrar_panel(menu.panel_mapa_niveles)

func aplicar_nivel_desde_mapa(nivel_idx: int) -> void:
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager) and _obtener_mi_peer_id() == RedManager.get_lider_peer_id():
		var modo := "historia" if nivel_idx == 0 else "libre"
		if is_instance_valid(menu.selector_modo):
			menu.selector_modo.selected = 0 if modo == "historia" else 1
		if is_instance_valid(menu.selector_nivel) and nivel_idx >= 0 and nivel_idx < menu.selector_nivel.item_count:
			menu.selector_nivel.selected = nivel_idx
		RedManager.rpc_establecer_modo.rpc(modo)
		RedManager.rpc_establecer_nivel.rpc(nivel_idx)
	menu.mostrar_panel(menu.panel_lobby)


func _actualizar_ui_lobby():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager): return
	
	var mi_id = _obtener_mi_peer_id()
	var es_lider = (mi_id == RedManager.get_lider_peer_id())
	var jugador_elegido_por = 0
	var fantasma_elegido_por = 0
	var guest_listo = false
	var total_jugadores = RedManager.peer_personajes.size()
	
	for peer in RedManager.peer_personajes:
		var personaje = RedManager.peer_personajes[peer]
		if personaje == "jugador":
			jugador_elegido_por = peer
		elif personaje == "fantasma":
			fantasma_elegido_por = peer
			
	for peer in RedManager.peer_listos:
		if peer != RedManager.get_lider_peer_id() and RedManager.peer_listos[peer]:
			guest_listo = true
			
	var modo_nombre = RedManager.modo_juego
	var nivel_index = RedManager.nivel_actual_index
	
	menu.host_controls_container.visible = es_lider
	menu.client_status_container.visible = not es_lider
	menu.btn_listo.visible = not es_lider
	
	if jugador_elegido_por == mi_id:
		menu.btn_jugador.disabled = false
		menu.btn_jugador.text = "Jugador Vivo (Tú) ✕"
	elif jugador_elegido_por != 0:
		menu.btn_jugador.disabled = true
		menu.btn_jugador.text = "Jugador Vivo (%s)" % RedManager.obtener_nombre_peer(jugador_elegido_por)
	else:
		menu.btn_jugador.disabled = false
		menu.btn_jugador.text = "Elegir Jugador Vivo"
		
	if fantasma_elegido_por == mi_id:
		menu.btn_fantasma.disabled = false
		menu.btn_fantasma.text = "Fantasma (Tú) ✕"
	elif fantasma_elegido_por != 0:
		menu.btn_fantasma.disabled = true
		menu.btn_fantasma.text = "Fantasma (%s)" % RedManager.obtener_nombre_peer(fantasma_elegido_por)
	else:
		menu.btn_fantasma.disabled = false
		menu.btn_fantasma.text = "Elegir Fantasma"
		
	if es_lider:
		menu.selector_modo.selected = 0 if modo_nombre == "historia" else 1
		menu.selector_nivel.visible = (modo_nombre == "libre")
		if menu.selector_nivel.visible and nivel_index >= 0 and nivel_index < menu.selector_nivel.item_count:
			menu.selector_nivel.selected = nivel_index
	else:
		var nivel_label = ""
		if modo_nombre == "libre":
			var todos = CatalogoNiveles.obtener_todos_los_niveles()
			if nivel_index >= 0 and nivel_index < todos.size():
				nivel_label = " - " + str(todos[nivel_index].get("titulo", "Nivel"))
		menu.modo_cliente_label.text = "Modo de juego: " + ("Historia (En orden)" if modo_nombre == "historia" else "Libre" + nivel_label)
		
	if es_lider:
		var lider_eligio = RedManager.peer_personajes.get(mi_id, "") != ""
		var todos_personaje = (jugador_elegido_por != 0 and fantasma_elegido_por != 0)
		menu.btn_iniciar.disabled = not (todos_personaje and guest_listo and lider_eligio)
		
		var host_status_text = ""
		if menu.btn_iniciar.disabled:
			if total_jugadores < 2:
				host_status_text = "Esperando que se conecte tu compañero..."
			elif not lider_eligio:
				host_status_text = "Debes elegir tu personaje."
			elif not todos_personaje:
				host_status_text = "Esperando selección de personaje del compañero..."
			elif not guest_listo:
				host_status_text = "Esperando que el compañero esté listo..."
		else:
			host_status_text = "¡Todo listo! Inicia la partida."
			
		menu.lobby_status_label.text = host_status_text
	else:
		var cliente_eligio = RedManager.peer_personajes.get(mi_id, "") != ""
		var mi_listo := bool(RedManager.peer_listos.get(mi_id, false))
		menu.btn_listo.set_pressed_no_signal(mi_listo)
		menu.btn_listo.text = "¡Listo!" if mi_listo else "Prepararse"
		menu.btn_listo.disabled = not cliente_eligio
		if not cliente_eligio:
			menu.client_status_label.text = "Elige un personaje para poder prepararte."
		elif not mi_listo:
			menu.client_status_label.text = "¡Personaje elegido! Presiona 'Prepararse'."
		else:
			menu.client_status_label.text = "¡Estás listo! Esperando a que el host inicie..."

	_actualizar_barra_info_sala()
	_on_ping_actualizado_lobby(RedManager.current_ping_ms)

	# Sincronizar UI en vivo fullscreen
	if is_instance_valid(btn_zona_vivo_lobby):
		btn_zona_vivo_lobby.disabled = (jugador_elegido_por != 0 and jugador_elegido_por != mi_id)
	if is_instance_valid(btn_zona_fantasma_lobby):
		btn_zona_fantasma_lobby.disabled = (fantasma_elegido_por != 0 and fantasma_elegido_por != mi_id)

	if is_instance_valid(lbl_estado_lobby_live):
		lbl_estado_lobby_live.text = menu.lobby_status_label.text if es_lider else menu.client_status_label.text

	if is_instance_valid(lbl_nivel_lobby_live):
		var todos_n := CatalogoNiveles.obtener_todos_los_niveles()
		var idx_mostrar: int = 0 if modo_nombre == "historia" else int(nivel_index)
		if idx_mostrar >= 0 and idx_mostrar < todos_n.size():
			var tit := str(todos_n[idx_mostrar].get("titulo", "Nivel 1"))
			lbl_nivel_lobby_live.text = ("🗺️ Historia · " + tit) if modo_nombre == "historia" else ("🗺️ " + tit)

	if is_instance_valid(btn_mapa_lobby_live):
		btn_mapa_lobby_live.visible = es_lider

	if is_instance_valid(btn_iniciar_lobby_live):
		btn_iniciar_lobby_live.visible = es_lider
		btn_iniciar_lobby_live.disabled = menu.btn_iniciar.disabled
		if btn_iniciar_lobby_live.disabled:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn_iniciar_lobby_live, 32, Color(0.75, 0.80, 0.90, 0.35), Color(0.10, 0.13, 0.20, 0.45))
		else:
			EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_iniciar_lobby_live, 32)

	if is_instance_valid(btn_listo_lobby_live):
		btn_listo_lobby_live.visible = not es_lider
		btn_listo_lobby_live.disabled = menu.btn_listo.disabled
		btn_listo_lobby_live.set_pressed_no_signal(menu.btn_listo.button_pressed)
		if menu.btn_listo.button_pressed:
			EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_listo_lobby_live, 32)
		elif btn_listo_lobby_live.disabled:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn_listo_lobby_live, 32, Color(0.75, 0.80, 0.90, 0.35), Color(0.10, 0.13, 0.20, 0.45))
		else:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn_listo_lobby_live, 32, Color(0.50, 0.92, 1.0, 0.96), Color(0.10, 0.42, 0.65, 0.92))


func _aplicar_estado_visual_modelo_3d(nodo: Node, seleccionado: bool) -> void:
	if not is_instance_valid(nodo):
		return
	if nodo is MeshInstance3D:
		nodo.material_override = null if seleccionado else _mat_unselected
	for hijo in nodo.get_children():
		_aplicar_estado_visual_modelo_3d(hijo, seleccionado)


func _actualizar_lobby_3d():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager): return

	var char_jugador_nombre = ""
	var char_fantasma_nombre = ""
	var jugador_elegido = false
	var fantasma_elegido = false
	var jugador_listo = false
	var fantasma_listo = false

	var mi_id = _obtener_mi_peer_id()
	var lider_id = RedManager.get_lider_peer_id()
	var cv: Node = _obtener_chat_voz()
	var habla_local: bool = is_instance_valid(cv) and bool(cv.get("hablando_local"))
	var habla_remoto: bool = is_instance_valid(cv) and bool(cv.get("hablando_remoto"))
	var vivo_hablando: bool = false
	var fantasma_hablando: bool = false

	for peer in RedManager.peer_personajes:
		var personaje = RedManager.peer_personajes[peer]
		var display_name = "TÚ" if peer == mi_id else RedManager.obtener_nombre_peer(peer).to_upper()
		var es_listo: bool = (peer == lider_id) or bool(RedManager.peer_listos.get(peer, false))
		var esta_hablando: bool = (habla_local if int(peer) == mi_id else habla_remoto)

		if personaje == "jugador":
			jugador_elegido = true
			char_jugador_nombre = display_name
			jugador_listo = es_listo and (peer != lider_id)
			vivo_hablando = esta_hablando
		elif personaje == "fantasma":
			fantasma_elegido = true
			char_fantasma_nombre = display_name
			fantasma_listo = es_listo and (peer != lider_id)
			fantasma_hablando = esta_hablando

	_ultimo_pj_vivo_peer = 0
	_ultimo_pj_fantasma_peer = 0
	for peer in RedManager.peer_personajes:
		if RedManager.peer_personajes[peer] == "jugador":
			_ultimo_pj_vivo_peer = int(peer)
		elif RedManager.peer_personajes[peer] == "fantasma":
			_ultimo_pj_fantasma_peer = int(peer)

	if is_instance_valid(flecha_vivo_lobby):
		flecha_vivo_lobby.modulate = Color(1.0, 0.90, 0.30, 1.0) if (_ultimo_pj_vivo_peer == 0 or _ultimo_pj_vivo_peer == mi_id) else Color(1.0, 0.85, 0.35, 0.55)
	if is_instance_valid(flecha_fantasma_lobby):
		flecha_fantasma_lobby.modulate = Color(0.40, 0.90, 1.0, 1.0) if (_ultimo_pj_fantasma_peer == 0 or _ultimo_pj_fantasma_peer == mi_id) else Color(0.45, 0.85, 1.0, 0.55)

	if is_instance_valid(lbl_tag_vivo_lobby):
		if jugador_elegido:
			lbl_tag_vivo_lobby.text = char_jugador_nombre + (" · ✓ LISTO" if jugador_listo else "") + (" 🔊" if vivo_hablando else "")
			lbl_tag_vivo_lobby.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.45, 1.0))
		else:
			lbl_tag_vivo_lobby.text = "LIBRE"
			lbl_tag_vivo_lobby.add_theme_color_override(&"font_color", Color(1.0, 0.97, 0.88, 0.72))

	if is_instance_valid(lbl_tag_fantasma_lobby):
		if fantasma_elegido:
			lbl_tag_fantasma_lobby.text = char_fantasma_nombre + (" · ✓ LISTO" if fantasma_listo else "") + (" 🔊" if fantasma_hablando else "")
			lbl_tag_fantasma_lobby.add_theme_color_override(&"font_color", Color(0.50, 0.92, 1.0, 1.0))
		else:
			lbl_tag_fantasma_lobby.text = "LIBRE"
			lbl_tag_fantasma_lobby.add_theme_color_override(&"font_color", Color(0.82, 0.94, 1.0, 0.72))


func _obtener_chat_voz() -> Node:
	if not is_instance_valid(menu) or not menu.is_inside_tree():
		return null
	var rm: Node = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(rm):
		return rm.get("chat_voz") as Node
	return null


func _enviar_chat_lobby() -> void:
	if not is_instance_valid(input_chat_lobby):
		return
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and cv.has_method("enviar_mensaje_texto"):
		if cv.enviar_mensaje_texto(input_chat_lobby.text):
			input_chat_lobby.clear()


func _sincronizar_historial_chat_lobby() -> void:
	if not is_instance_valid(rich_chat_lobby):
		return
	rich_chat_lobby.clear()
	var cv: Node = _obtener_chat_voz()
	if not is_instance_valid(cv) or not cv.has_method("obtener_historial"):
		return
	var hist: Array = cv.obtener_historial()
	for entry in hist:
		if entry is Dictionary:
			rich_chat_lobby.append_text(ChatVozManagerScript.formatear_bbcode_mensaje(entry) + "\n")
	_mensajes_no_leidos_lobby = 0
	_actualizar_titulo_chat_lobby()


func _on_chat_mensaje_recibido_lobby(entry: Dictionary) -> void:
	if is_instance_valid(rich_chat_lobby):
		rich_chat_lobby.append_text(ChatVozManagerScript.formatear_bbcode_mensaje(entry) + "\n")
	if _chat_lobby_colapsado:
		_mensajes_no_leidos_lobby += 1
		_actualizar_titulo_chat_lobby()


func _on_chat_historial_limpiado_lobby() -> void:
	if is_instance_valid(rich_chat_lobby):
		rich_chat_lobby.clear()
	_mensajes_no_leidos_lobby = 0
	_actualizar_titulo_chat_lobby()


func _on_btn_toggle_chat_lobby_pressed() -> void:
	_chat_lobby_colapsado = not _chat_lobby_colapsado
	if is_instance_valid(vbox_chat_cuerpo):
		vbox_chat_cuerpo.visible = not _chat_lobby_colapsado
	if is_instance_valid(panel_chat_lobby):
		panel_chat_lobby.offset_top = -176 if _chat_lobby_colapsado else -355
	if is_instance_valid(btn_toggle_chat_lobby):
		btn_toggle_chat_lobby.text = "▴" if _chat_lobby_colapsado else "▾"
	if not _chat_lobby_colapsado:
		_mensajes_no_leidos_lobby = 0
	_actualizar_titulo_chat_lobby()


func _actualizar_titulo_chat_lobby() -> void:
	if not is_instance_valid(lbl_titulo_chat_lobby):
		return
	if _chat_lobby_colapsado and _mensajes_no_leidos_lobby > 0:
		lbl_titulo_chat_lobby.text = "💬 Chat de Sala (%d)" % _mensajes_no_leidos_lobby
	else:
		lbl_titulo_chat_lobby.text = "💬 Chat de Sala"


func _on_btn_voz_toggle_lobby_pressed() -> void:
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and cv.has_method("alternar_voz_habilitada"):
		cv.alternar_voz_habilitada()


func _on_btn_mute_lobby_pressed() -> void:
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and cv.has_method("alternar_silenciado"):
		cv.alternar_silenciado()


func _set_ptt_lobby(activo: bool) -> void:
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and cv.has_method("set_ptt_activo"):
		cv.set_ptt_activo(activo)


func _on_aviso_voz_lobby(texto: String) -> void:
	if is_instance_valid(lbl_voz_estado_lobby):
		lbl_voz_estado_lobby.visible = true
		lbl_voz_estado_lobby.text = texto


func _actualizar_ui_voz_lobby() -> void:
	var cv: Node = _obtener_chat_voz()
	var hab: bool = is_instance_valid(cv) and bool(cv.get("voz_habilitada"))
	var sil: bool = is_instance_valid(cv) and bool(cv.get("voz_silenciada"))
	var modo: String = str(cv.get("voz_modo")) if is_instance_valid(cv) else "vad"
	var h_loc: bool = is_instance_valid(cv) and bool(cv.get("hablando_local"))
	var h_rem: bool = is_instance_valid(cv) and bool(cv.get("hablando_remoto"))

	if is_instance_valid(btn_voz_toggle_lobby):
		btn_voz_toggle_lobby.text = "🎙️ Voz: ON" if hab else "🎙️ Voz: OFF"
	if is_instance_valid(btn_mute_lobby):
		btn_mute_lobby.visible = hab
		btn_mute_lobby.text = "🔇 Silenciado" if sil else "🎤 Activo"
	if is_instance_valid(btn_ptt_lobby):
		btn_ptt_lobby.visible = hab and (modo == "ptt")
	if is_instance_valid(lbl_voz_estado_lobby):
		if not hab:
			lbl_voz_estado_lobby.visible = false
		elif h_loc and h_rem:
			lbl_voz_estado_lobby.visible = true
			lbl_voz_estado_lobby.text = "🟢 Tú · 🔵 Compañero"
		elif h_loc:
			lbl_voz_estado_lobby.visible = true
			lbl_voz_estado_lobby.text = "🟢 Hablando"
		elif h_rem:
			lbl_voz_estado_lobby.visible = true
			lbl_voz_estado_lobby.text = "🔵 Compañero"
		else:
			lbl_voz_estado_lobby.visible = false
	_actualizar_lobby_3d()
