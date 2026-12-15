extends Node
class_name MenuAmigosOpcionesCtrl

const ChatVozManagerScript = preload("res://scripts/core/chat_voz_manager.gd")
const ScrollTactilMobileScript = preload("res://scripts/ui/scroll_tactil_mobile.gd")

var menu: Control

var panel_ajustes_red: Panel = null
var btn_ajustes_red: Button = null
var input_nombre_jugador_red: LineEdit = null
var opt_relay_mode_red: OptionButton = null
var opt_sync_rate_red: OptionButton = null
var chk_ping_hud_red: CheckButton = null
var chk_logs_eos_red: CheckButton = null
var lbl_estado_red_opc: Label = null
var btn_reconectar_eos_red: Button = null
var chk_voz_habilitada_red: CheckButton = null
var opt_voz_modo_red: OptionButton = null
var lbl_voz_volumen_red: Label = null
var slider_voz_volumen_red: HSlider = null
var lbl_voz_umbral_red: Label = null
var slider_voz_umbral_red: HSlider = null
var lbl_voz_ganancia_red: Label = null
var slider_voz_ganancia_red: HSlider = null
var btn_probar_mic_red: Button = null
var barra_nivel_mic_red: ProgressBar = null
var marcador_umbral_mic_red: ColorRect = null
var lbl_ayuda_umbral_red: Label = null
var _sb_barra_mic_silencio: StyleBoxFlat = null
var _sb_barra_mic_activo: StyleBoxFlat = null
var lbl_estado_mic_test_red: Label = null
var chk_chat_hud_red: CheckButton = null

var lbl_mi_id_amigos: Label = null
var lbl_estado_amigos: Label = null
var btn_unirse_amigo: Button = null
var btn_favorito_amigo: Button = null
var _hbox_dm_amigo: HBoxContainer = null
var _input_dm_amigo: LineEdit = null
var _dm_amigo_puid: String = ""
var _dm_amigo_nombre: String = ""
var _amigos_ordenados: Array[Dictionary] = []
var _amigos_en_linea_eos: Dictionary = {} # { puid: lobby }
var _buscando_amigos_activos: bool = false

const CatalogoNiveles = preload("res://scripts/core/catalogo_niveles.gd")
const EOS_LOBBY_BUCKET_ID := "limbop2pv1"

var panel_desarrollador: Panel = null
var chk_modo_desarrollador: CheckButton = null
var btn_abrir_menu_dev: Button = null
var _dev_personaje: String = "jugador"
var _btn_dev_personaje: Button = null

var btn_perfil_grafico: Button = null
var btn_sombras: Button = null
var btn_msaa: Button = null
var btn_glow: Button = null
var btn_densidad_pasto: Button = null
var btn_distancia_dibujado: Button = null
var btn_particulas: Button = null
var btn_vsync: Button = null

func init(p_menu: Control):
	menu = p_menu
	_inicializar_ui_amigos_mejorada()
	_inicializar_panel_ajustes_red()
	_inicializar_panel_desarrollador()
	_inicializar_ui_graficos_avanzados()
	_conectar_senales()
	_cargar_opciones()
	_actualizar_lista_amigos()

func _conectar_senales():
	var btn_add = menu.get_node_or_null("PanelAmigos/VBoxContainer/HBoxAdd/BtnAgregar")
	if is_instance_valid(btn_add):
		btn_add.pressed.connect(_on_btn_agregar_amigo_pressed)
		
	var btn_del = menu.get_node_or_null("PanelAmigos/VBoxContainer/BtnEliminar")
	if is_instance_valid(btn_del):
		btn_del.pressed.connect(_on_btn_eliminar_amigo_pressed)
		
	var btn_vol_amigos = menu.get_node_or_null("PanelAmigos/VBoxContainer/BtnVolver")
	if is_instance_valid(btn_vol_amigos):
		btn_vol_amigos.pressed.connect(_on_btn_volver_amigos_pressed)
	
	if is_instance_valid(menu.volume_slider):
		menu.volume_slider.value_changed.connect(_on_volume_slider_value_changed)
	if is_instance_valid(menu.btn_fullscreen):
		menu.btn_fullscreen.toggled.connect(_on_btn_fullscreen_toggled)
	if is_instance_valid(menu.btn_vibracion):
		menu.btn_vibracion.toggled.connect(_on_btn_vibracion_toggled)
	if is_instance_valid(menu.btn_mostrar_fps):
		menu.btn_mostrar_fps.toggled.connect(_on_btn_mostrar_fps_toggled)
	if is_instance_valid(menu.btn_ajustes_controles):
		menu.btn_ajustes_controles.pressed.connect(_on_btn_ajustes_controles_pressed)
	if is_instance_valid(menu.btn_volver_controles):
		menu.btn_volver_controles.pressed.connect(_on_btn_volver_submenu_opciones_pressed)
	menu.get_node("PanelAmigos/VBoxContainer/ListaAmigos").item_activated.connect(func(_idx): _on_btn_unirse_amigo_pressed())

	if is_instance_valid(menu.btn_ajustes_video):
		menu.btn_ajustes_video.pressed.connect(_on_btn_ajustes_video_pressed)
	if is_instance_valid(menu.btn_volver_video):
		menu.btn_volver_video.pressed.connect(_on_btn_volver_video_pressed)
	if is_instance_valid(menu.btn_grabacion_shorts):
		menu.btn_grabacion_shorts.pressed.connect(_on_btn_grabacion_shorts_pressed)
	if is_instance_valid(menu.btn_volver_grabacion):
		menu.btn_volver_grabacion.pressed.connect(_on_btn_volver_submenu_opciones_pressed)
	if is_instance_valid(menu.btn_logs_eos):
		menu.btn_logs_eos.pressed.connect(_on_btn_logs_eos_pressed)
	if is_instance_valid(menu.btn_guia_shorts):
		menu.btn_guia_shorts.toggled.connect(_on_btn_guia_shorts_toggled)
	if is_instance_valid(menu.btn_ocultar_controles):
		menu.btn_ocultar_controles.toggled.connect(_on_btn_ocultar_controles_toggled)
	if is_instance_valid(menu.btn_escala_render):
		menu.btn_escala_render.pressed.connect(_on_btn_escala_render_pressed)
	if is_instance_valid(menu.btn_limite_fps):
		menu.btn_limite_fps.pressed.connect(_on_btn_limite_fps_pressed)
	var gfx = menu.get_node_or_null("/root/GraphicsConfigManager")
	if is_instance_valid(gfx) and gfx.has_signal("configuracion_grafica_cambiada"):
		if not gfx.configuracion_grafica_cambiada.is_connected(_actualizar_textos_video):
			gfx.configuracion_grafica_cambiada.connect(_actualizar_textos_video)
		
	var btn_volver_opc = menu.get_node_or_null("PanelOpciones/VBoxContainer/BtnVolver")
	if is_instance_valid(btn_volver_opc):
		btn_volver_opc.pressed.connect(_on_btn_volver_opciones_pressed)

	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(EosManager):
		if EosManager.has_signal("login_completado"):
			EosManager.login_completado.connect(func(_ok):
				_actualizar_mi_id_amigos()
				_actualizar_estado_red_opciones()
			)
		if EosManager.has_signal("relay_mode_cambiado"):
			EosManager.relay_mode_cambiado.connect(func(_m): _actualizar_estado_red_opciones())
		
	# Controles de Personalización del HUD y Mando
	if is_instance_valid(menu.btn_mapear_control):
		menu.btn_mapear_control.pressed.connect(_on_btn_mapear_control_pressed)
	if is_instance_valid(menu.btn_ajustar_hud):
		menu.btn_ajustar_hud.pressed.connect(_on_btn_ajustar_hud_pressed)
	if is_instance_valid(menu.slider_tamano_hud):
		menu.slider_tamano_hud.value_changed.connect(_on_slider_tamano_hud_changed)
	if is_instance_valid(menu.slider_tamano_joy):
		menu.slider_tamano_joy.value_changed.connect(_on_slider_tamano_joy_changed)

func _inicializar_ui_amigos_mejorada() -> void:
	var vbox_amigos := menu.get_node_or_null("PanelAmigos/VBoxContainer") as VBoxContainer
	if not is_instance_valid(vbox_amigos):
		return

	if is_instance_valid(menu.amigo_ip_input):
		menu.amigo_ip_input.placeholder_text = "ID Online (PUID) o IP LAN"

	var hbox_id := HBoxContainer.new()
	hbox_id.add_theme_constant_override("separation", 8)
	hbox_id.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox_amigos.add_child(hbox_id)
	vbox_amigos.move_child(hbox_id, 1)

	lbl_mi_id_amigos = Label.new()
	lbl_mi_id_amigos.text = "Tu ID Online: Conectando..."
	lbl_mi_id_amigos.add_theme_font_size_override("font_size", 12)
	lbl_mi_id_amigos.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
	hbox_id.add_child(lbl_mi_id_amigos)

	var btn_copiar_id := Button.new()
	btn_copiar_id.text = "📋 Copiar ID"
	btn_copiar_id.custom_minimum_size = Vector2(105, 30)
	btn_copiar_id.add_theme_font_size_override("font_size", 12)
	btn_copiar_id.pressed.connect(func():
		var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
		if is_instance_valid(EosManager) and not str(EosManager.local_product_user_id).is_empty():
			DisplayServer.clipboard_set(str(EosManager.local_product_user_id))
			if is_instance_valid(lbl_estado_amigos):
				lbl_estado_amigos.text = "✓ Tu ID Online se copió al portapapeles."
	)
	hbox_id.add_child(btn_copiar_id)

	var hbox_acciones := HBoxContainer.new()
	hbox_acciones.add_theme_constant_override("separation", 8)
	vbox_amigos.add_child(hbox_acciones)
	var idx_del := menu.get_node("PanelAmigos/VBoxContainer/BtnEliminar").get_index()
	vbox_amigos.move_child(hbox_acciones, idx_del)

	btn_unirse_amigo = Button.new()
	btn_unirse_amigo.text = "📨 Invitar"
	btn_unirse_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_unirse_amigo.custom_minimum_size = Vector2(0, 40)
	btn_unirse_amigo.pressed.connect(_on_btn_unirse_amigo_pressed)
	hbox_acciones.add_child(btn_unirse_amigo)

	var btn_mensaje_amigo := Button.new()
	btn_mensaje_amigo.text = "💬 Mensaje"
	btn_mensaje_amigo.custom_minimum_size = Vector2(115, 40)
	btn_mensaje_amigo.pressed.connect(_on_btn_mensaje_amigo_pressed)
	hbox_acciones.add_child(btn_mensaje_amigo)

	var btn_buscar_jugadores := Button.new()
	btn_buscar_jugadores.text = "🔍 Buscar"
	btn_buscar_jugadores.custom_minimum_size = Vector2(105, 40)
	btn_buscar_jugadores.pressed.connect(func():
		if is_instance_valid(menu.social_ctrl) and menu.social_ctrl.has_method("abrir_buzon"):
			menu.social_ctrl.abrir_buzon()
	)
	hbox_acciones.add_child(btn_buscar_jugadores)

	btn_favorito_amigo = Button.new()
	btn_favorito_amigo.text = "⭐ Favorito"
	btn_favorito_amigo.custom_minimum_size = Vector2(110, 40)
	btn_favorito_amigo.pressed.connect(_on_btn_favorito_amigo_pressed)
	hbox_acciones.add_child(btn_favorito_amigo)

	var btn_refrescar_amigos := Button.new()
	btn_refrescar_amigos.text = "🔄 Activos"
	btn_refrescar_amigos.custom_minimum_size = Vector2(105, 40)
	btn_refrescar_amigos.pressed.connect(buscar_amigos_activos)
	hbox_acciones.add_child(btn_refrescar_amigos)

	lbl_estado_amigos = Label.new()
	lbl_estado_amigos.text = ""
	lbl_estado_amigos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_estado_amigos.add_theme_font_size_override("font_size", 12)
	lbl_estado_amigos.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	vbox_amigos.add_child(lbl_estado_amigos)
	vbox_amigos.move_child(lbl_estado_amigos, hbox_acciones.get_index() + 1)

	_hbox_dm_amigo = HBoxContainer.new()
	_hbox_dm_amigo.visible = false
	_hbox_dm_amigo.add_theme_constant_override("separation", 6)
	vbox_amigos.add_child(_hbox_dm_amigo)
	vbox_amigos.move_child(_hbox_dm_amigo, lbl_estado_amigos.get_index() + 1)

	_input_dm_amigo = LineEdit.new()
	_input_dm_amigo.placeholder_text = "Escribe un mensaje directo..."
	_input_dm_amigo.max_length = 160
	_input_dm_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_dm_amigo.custom_minimum_size = Vector2(0, 36)
	_input_dm_amigo.text_submitted.connect(func(_t: String): _enviar_dm_amigo())
	_hbox_dm_amigo.add_child(_input_dm_amigo)

	var btn_dm_enviar := Button.new()
	btn_dm_enviar.text = "Enviar"
	btn_dm_enviar.custom_minimum_size = Vector2(82, 36)
	btn_dm_enviar.pressed.connect(_enviar_dm_amigo)
	_hbox_dm_amigo.add_child(btn_dm_enviar)

	var btn_dm_cerrar := Button.new()
	btn_dm_cerrar.text = "✕"
	btn_dm_cerrar.custom_minimum_size = Vector2(36, 36)
	btn_dm_cerrar.pressed.connect(func(): _hbox_dm_amigo.visible = false)
	_hbox_dm_amigo.add_child(btn_dm_cerrar)

	_actualizar_mi_id_amigos()


func _actualizar_mi_id_amigos() -> void:
	if not is_instance_valid(lbl_mi_id_amigos):
		return
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(EosManager) and not str(EosManager.local_product_user_id).is_empty():
		var puid: String = str(EosManager.local_product_user_id)
		lbl_mi_id_amigos.text = "Tu ID Online: " + (puid.left(12) + "…" if puid.length() > 12 else puid)
	else:
		lbl_mi_id_amigos.text = "Tu ID Online: Sin sesión EOS"


func _inicializar_panel_ajustes_red() -> void:
	var vbox_opc := menu.get_node_or_null("PanelOpciones/VBoxContainer") as VBoxContainer
	if is_instance_valid(vbox_opc):
		btn_ajustes_red = Button.new()
		btn_ajustes_red.name = "BtnAjustesRed"
		btn_ajustes_red.text = "🌐 Multijugador y Red"
		btn_ajustes_red.custom_minimum_size = Vector2(0, 44)
		btn_ajustes_red.add_theme_font_size_override("font_size", 14)
		btn_ajustes_red.pressed.connect(_on_btn_ajustes_red_pressed)
		vbox_opc.add_child(btn_ajustes_red)
		if is_instance_valid(menu.btn_logs_eos):
			vbox_opc.move_child(btn_ajustes_red, menu.btn_logs_eos.get_index())

	panel_ajustes_red = Panel.new()
	panel_ajustes_red.name = "PanelAjustesRed"
	panel_ajustes_red.visible = false
	panel_ajustes_red.anchor_left = 0.5
	panel_ajustes_red.anchor_right = 0.5
	panel_ajustes_red.anchor_top = 0.5
	panel_ajustes_red.anchor_bottom = 0.5
	panel_ajustes_red.offset_left = -280
	panel_ajustes_red.offset_top = -270
	panel_ajustes_red.offset_right = 280
	panel_ajustes_red.offset_bottom = 270
	panel_ajustes_red.custom_minimum_size = Vector2(560, 540)
	panel_ajustes_red.size = Vector2(560, 540)
	menu.add_child(panel_ajustes_red)
	menu.panel_ajustes_red = panel_ajustes_red

	var scroll_red: ScrollContainer = ScrollTactilMobileScript.new()
	scroll_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll_red.offset_left = 18
	scroll_red.offset_top = 16
	scroll_red.offset_right = -18
	scroll_red.offset_bottom = -16
	scroll_red.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_ajustes_red.add_child(scroll_red)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll_red.add_child(vbox)

	var title := Label.new()
	title.text = "🌐 Opciones de Red y Multijugador"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)

	var hbox_nombre := HBoxContainer.new()
	hbox_nombre.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_nombre)

	var lbl_nom := Label.new()
	lbl_nom.text = "Nombre:"
	lbl_nom.add_theme_font_size_override("font_size", 14)
	hbox_nombre.add_child(lbl_nom)

	input_nombre_jugador_red = LineEdit.new()
	input_nombre_jugador_red.placeholder_text = "Tu nombre en partidas..."
	input_nombre_jugador_red.max_length = 24
	input_nombre_jugador_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_nombre.add_child(input_nombre_jugador_red)

	var btn_guardar_nom := Button.new()
	btn_guardar_nom.text = "Guardar"
	btn_guardar_nom.custom_minimum_size = Vector2(95, 42)
	btn_guardar_nom.pressed.connect(_on_guardar_nombre_red_pressed)
	hbox_nombre.add_child(btn_guardar_nom)

	var hbox_relay := HBoxContainer.new()
	hbox_relay.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_relay)

	var lbl_relay := Label.new()
	lbl_relay.text = "Modo Relay EOS:"
	lbl_relay.add_theme_font_size_override("font_size", 14)
	hbox_relay.add_child(lbl_relay)

	opt_relay_mode_red = OptionButton.new()
	opt_relay_mode_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_relay_mode_red.add_item("Auto (Directo + Relay)", 1)
	opt_relay_mode_red.add_item("Forzar Epic Relay (CGNAT/Móvil)", 2)
	opt_relay_mode_red.item_selected.connect(_on_opt_relay_mode_selected)
	hbox_relay.add_child(opt_relay_mode_red)

	var hbox_sync := HBoxContainer.new()
	hbox_sync.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_sync)

	var lbl_sync := Label.new()
	lbl_sync.text = "Frecuencia de Red:"
	lbl_sync.add_theme_font_size_override("font_size", 14)
	hbox_sync.add_child(lbl_sync)

	opt_sync_rate_red = OptionButton.new()
	opt_sync_rate_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_sync_rate_red.add_item("15 Hz (Ahorro de datos)", 15)
	opt_sync_rate_red.add_item("20 Hz (Equilibrado)", 20)
	opt_sync_rate_red.add_item("30 Hz (Alta precisión)", 30)
	opt_sync_rate_red.item_selected.connect(_on_opt_sync_rate_selected)
	hbox_sync.add_child(opt_sync_rate_red)

	chk_ping_hud_red = CheckButton.new()
	chk_ping_hud_red.text = "📶 Mostrar Ping en Partida (HUD)"
	chk_ping_hud_red.toggled.connect(_on_chk_ping_hud_toggled)
	vbox.add_child(chk_ping_hud_red)

	chk_logs_eos_red = CheckButton.new()
	chk_logs_eos_red.text = "📜 Logs Detallados EOS (Diagnóstico)"
	chk_logs_eos_red.toggled.connect(_on_chk_logs_eos_toggled)
	vbox.add_child(chk_logs_eos_red)

	var sep_voz := HSeparator.new()
	vbox.add_child(sep_voz)

	var lbl_sec_voz := Label.new()
	lbl_sec_voz.text = "🎙️ Chat de Voz y Texto"
	lbl_sec_voz.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sec_voz.add_theme_font_size_override("font_size", 16)
	vbox.add_child(lbl_sec_voz)

	chk_voz_habilitada_red = CheckButton.new()
	chk_voz_habilitada_red.text = "🎙️ Chat de Voz (Opcional)"
	chk_voz_habilitada_red.toggled.connect(_on_chk_voz_habilitada_toggled)
	vbox.add_child(chk_voz_habilitada_red)

	var hbox_voz_modo := HBoxContainer.new()
	hbox_voz_modo.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_voz_modo)

	var lbl_voz_modo := Label.new()
	lbl_voz_modo.text = "Modo de Micrófono:"
	lbl_voz_modo.add_theme_font_size_override("font_size", 14)
	hbox_voz_modo.add_child(lbl_voz_modo)

	opt_voz_modo_red = OptionButton.new()
	opt_voz_modo_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_voz_modo_red.add_item("Activación por voz (VAD)", 0)
	opt_voz_modo_red.add_item("Pulsar para hablar (PTT - Tecla V / Botón)", 1)
	opt_voz_modo_red.item_selected.connect(_on_opt_voz_modo_selected)
	hbox_voz_modo.add_child(opt_voz_modo_red)

	lbl_voz_volumen_red = Label.new()
	lbl_voz_volumen_red.text = "🔊 Volumen de Voz Remota: 100%"
	lbl_voz_volumen_red.add_theme_font_size_override("font_size", 13)
	vbox.add_child(lbl_voz_volumen_red)

	slider_voz_volumen_red = HSlider.new()
	slider_voz_volumen_red.min_value = 0.0
	slider_voz_volumen_red.max_value = 1.5
	slider_voz_volumen_red.step = 0.05
	slider_voz_volumen_red.value = 1.0
	slider_voz_volumen_red.value_changed.connect(_on_slider_voz_volumen_changed)
	vbox.add_child(slider_voz_volumen_red)

	lbl_voz_umbral_red = Label.new()
	lbl_voz_umbral_red.text = "🎚️ Sensibilidad del Micrófono: 51% (Más alto = más sensible)"
	lbl_voz_umbral_red.add_theme_font_size_override("font_size", 13)
	vbox.add_child(lbl_voz_umbral_red)

	slider_voz_umbral_red = HSlider.new()
	slider_voz_umbral_red.min_value = 0.0
	slider_voz_umbral_red.max_value = 100.0
	slider_voz_umbral_red.step = 1.0
	slider_voz_umbral_red.value = 51.0
	slider_voz_umbral_red.value_changed.connect(_on_slider_voz_umbral_changed)
	vbox.add_child(slider_voz_umbral_red)

	lbl_voz_ganancia_red = Label.new()
	lbl_voz_ganancia_red.text = "🎙️ Ganancia de Micrófono: 100%"
	lbl_voz_ganancia_red.add_theme_font_size_override("font_size", 13)
	vbox.add_child(lbl_voz_ganancia_red)

	slider_voz_ganancia_red = HSlider.new()
	slider_voz_ganancia_red.min_value = 0.5
	slider_voz_ganancia_red.max_value = 3.0
	slider_voz_ganancia_red.step = 0.1
	slider_voz_ganancia_red.value = 1.0
	slider_voz_ganancia_red.value_changed.connect(_on_slider_voz_ganancia_changed)
	vbox.add_child(slider_voz_ganancia_red)

	var hbox_test_mic := HBoxContainer.new()
	hbox_test_mic.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_test_mic)

	btn_probar_mic_red = Button.new()
	btn_probar_mic_red.text = "🎧 Probar Mic"
	btn_probar_mic_red.toggle_mode = true
	btn_probar_mic_red.custom_minimum_size = Vector2(128, 34)
	btn_probar_mic_red.add_theme_font_size_override("font_size", 12)
	btn_probar_mic_red.toggled.connect(_on_btn_probar_mic_toggled)
	hbox_test_mic.add_child(btn_probar_mic_red)

	var contenedor_barra_mic := Control.new()
	contenedor_barra_mic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor_barra_mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contenedor_barra_mic.custom_minimum_size = Vector2(0, 26)
	hbox_test_mic.add_child(contenedor_barra_mic)

	var sb_barra_bg := StyleBoxFlat.new()
	sb_barra_bg.bg_color = Color(0.05, 0.08, 0.14, 0.85)
	sb_barra_bg.border_color = Color(0.70, 0.84, 1.0, 0.30)
	sb_barra_bg.set_border_width_all(1)
	sb_barra_bg.set_corner_radius_all(8)

	_sb_barra_mic_silencio = StyleBoxFlat.new()
	_sb_barra_mic_silencio.bg_color = Color(0.82, 0.54, 0.20, 0.85)
	_sb_barra_mic_silencio.set_corner_radius_all(8)

	_sb_barra_mic_activo = StyleBoxFlat.new()
	_sb_barra_mic_activo.bg_color = Color(0.25, 0.92, 0.45, 0.95)
	_sb_barra_mic_activo.set_corner_radius_all(8)

	barra_nivel_mic_red = ProgressBar.new()
	barra_nivel_mic_red.set_meta("estilo_personalizado", true)
	barra_nivel_mic_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	barra_nivel_mic_red.min_value = 0.0
	barra_nivel_mic_red.max_value = 100.0
	barra_nivel_mic_red.value = 0.0
	barra_nivel_mic_red.show_percentage = false
	barra_nivel_mic_red.add_theme_stylebox_override(&"background", sb_barra_bg)
	barra_nivel_mic_red.add_theme_stylebox_override(&"fill", _sb_barra_mic_silencio)
	contenedor_barra_mic.add_child(barra_nivel_mic_red)

	marcador_umbral_mic_red = ColorRect.new()
	marcador_umbral_mic_red.name = "MarcadorUmbralMic"
	marcador_umbral_mic_red.set_meta("estilo_personalizado", true)
	marcador_umbral_mic_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marcador_umbral_mic_red.color = Color(1.0, 0.92, 0.28, 1.0)
	marcador_umbral_mic_red.anchor_left = 0.51
	marcador_umbral_mic_red.anchor_right = 0.51
	marcador_umbral_mic_red.anchor_top = 0.0
	marcador_umbral_mic_red.anchor_bottom = 1.0
	marcador_umbral_mic_red.offset_left = -2
	marcador_umbral_mic_red.offset_right = 2
	contenedor_barra_mic.add_child(marcador_umbral_mic_red)

	lbl_estado_mic_test_red = Label.new()
	lbl_estado_mic_test_red.text = "⚪ Silencio"
	lbl_estado_mic_test_red.custom_minimum_size = Vector2(118, 0)
	lbl_estado_mic_test_red.add_theme_font_size_override("font_size", 12)
	lbl_estado_mic_test_red.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	hbox_test_mic.add_child(lbl_estado_mic_test_red)

	lbl_ayuda_umbral_red = Label.new()
	lbl_ayuda_umbral_red.set_meta("estilo_personalizado", true)
	lbl_ayuda_umbral_red.text = "▲ Línea amarilla = punto de activación (ajusta la sensibilidad para que solo tu voz la cruce)"
	lbl_ayuda_umbral_red.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_ayuda_umbral_red.add_theme_font_size_override("font_size", 11)
	lbl_ayuda_umbral_red.add_theme_color_override("font_color", Color(0.86, 0.90, 0.72))
	vbox.add_child(lbl_ayuda_umbral_red)

	chk_chat_hud_red = CheckButton.new()
	chk_chat_hud_red.text = "💬 Mostrar chat emergente en partida"
	chk_chat_hud_red.toggled.connect(_on_chk_chat_hud_toggled)
	vbox.add_child(chk_chat_hud_red)

	lbl_estado_red_opc = Label.new()
	lbl_estado_red_opc.text = "Estado EOS: --"
	lbl_estado_red_opc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_estado_red_opc.add_theme_font_size_override("font_size", 13)
	lbl_estado_red_opc.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	vbox.add_child(lbl_estado_red_opc)

	btn_reconectar_eos_red = Button.new()
	btn_reconectar_eos_red.text = "🔄 Reconectar EOS Online"
	btn_reconectar_eos_red.custom_minimum_size = Vector2(0, 42)
	btn_reconectar_eos_red.pressed.connect(_on_btn_reconectar_eos_red_pressed)
	vbox.add_child(btn_reconectar_eos_red)

	var btn_volver_red := Button.new()
	btn_volver_red.text = "← Volver a Opciones"
	btn_volver_red.custom_minimum_size = Vector2(0, 44)
	btn_volver_red.pressed.connect(_on_btn_volver_submenu_opciones_pressed)
	vbox.add_child(btn_volver_red)


func _on_btn_ajustes_red_pressed() -> void:
	_cargar_opciones_red_en_ui()
	_actualizar_estado_red_opciones()
	if is_instance_valid(panel_ajustes_red):
		menu.mostrar_panel(panel_ajustes_red)


func _cargar_opciones_red_en_ui() -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager):
		return
	if is_instance_valid(input_nombre_jugador_red):
		input_nombre_jugador_red.text = str(RedManager.nombre_jugador_local)
	if is_instance_valid(opt_relay_mode_red):
		var idx_r := 1 if RedManager.relay_mode_preferido == 2 else 0
		opt_relay_mode_red.selected = idx_r
	if is_instance_valid(opt_sync_rate_red):
		var idx_s := 1
		if RedManager.sync_rate_hz == 15:
			idx_s = 0
		elif RedManager.sync_rate_hz == 30:
			idx_s = 2
		opt_sync_rate_red.selected = idx_s
	if is_instance_valid(chk_ping_hud_red):
		chk_ping_hud_red.set_pressed_no_signal(RedManager.mostrar_ping_hud)
	if is_instance_valid(chk_logs_eos_red):
		chk_logs_eos_red.set_pressed_no_signal(RedManager.eos_verbose_logs_preferido)

	var cv: Node = RedManager.get("chat_voz") as Node
	if is_instance_valid(cv):
		if is_instance_valid(chk_voz_habilitada_red):
			chk_voz_habilitada_red.set_pressed_no_signal(bool(cv.get("voz_habilitada")))
		if is_instance_valid(opt_voz_modo_red):
			opt_voz_modo_red.selected = 1 if str(cv.get("voz_modo")) == "ptt" else 0
		var vol: float = float(cv.get("voz_volumen_remoto"))
		if is_instance_valid(slider_voz_volumen_red):
			slider_voz_volumen_red.set_value_no_signal(vol)
		if is_instance_valid(lbl_voz_volumen_red):
			lbl_voz_volumen_red.text = "🔊 Volumen de Voz Remota: %d%%" % int(round(vol * 100.0))
		var sens_pct: float = cv.obtener_sensibilidad_pct() if cv.has_method("obtener_sensibilidad_pct") else 62.0
		if is_instance_valid(slider_voz_umbral_red):
			slider_voz_umbral_red.set_value_no_signal(sens_pct)
		if is_instance_valid(lbl_voz_umbral_red):
			lbl_voz_umbral_red.text = "🎚️ Sensibilidad del Micrófono: %d%% (Más alto = más sensible)" % int(round(sens_pct))
		var gan: float = float(cv.get("voz_ganancia_mic"))
		if is_instance_valid(slider_voz_ganancia_red):
			slider_voz_ganancia_red.set_value_no_signal(gan)
		if is_instance_valid(lbl_voz_ganancia_red):
			lbl_voz_ganancia_red.text = "🎙️ Ganancia de Micrófono: %d%%" % int(round(gan * 100.0))
		if is_instance_valid(btn_probar_mic_red):
			btn_probar_mic_red.set_pressed_no_signal(bool(cv.get("modo_prueba_mic")))
		_actualizar_marcador_umbral_mic()
		if is_instance_valid(chk_chat_hud_red):
			chk_chat_hud_red.set_pressed_no_signal(bool(cv.get("chat_visible_hud")))


func _actualizar_estado_red_opciones() -> void:
	if not is_instance_valid(lbl_estado_red_opc):
		return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var ip_loc: String = RedManager.get_local_ip() if is_instance_valid(RedManager) else "127.0.0.1"
	if is_instance_valid(EosManager) and EosManager.is_logged_in:
		var nat_str: String = EosManager.obtener_nombre_nat() if EosManager.has_method("obtener_nombre_nat") else "Desconocido"
		lbl_estado_red_opc.text = "🟢 EOS Online · NAT: %s · IP LAN: %s" % [nat_str, ip_loc]
		if is_instance_valid(btn_reconectar_eos_red):
			btn_reconectar_eos_red.visible = false
	else:
		lbl_estado_red_opc.text = "🔴 EOS Desconectado · IP LAN: %s" % ip_loc
		if is_instance_valid(btn_reconectar_eos_red):
			btn_reconectar_eos_red.visible = true


func _on_guardar_nombre_red_pressed() -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager) or not is_instance_valid(input_nombre_jugador_red):
		return
	var nuevo_nom := input_nombre_jugador_red.text.strip_edges().left(24)
	if nuevo_nom.is_empty():
		return
	RedManager.nombre_jugador_local = nuevo_nom
	RedManager.guardar_config_red()
	if is_instance_valid(lbl_estado_red_opc):
		lbl_estado_red_opc.text = "✓ Nombre guardado: " + nuevo_nom


func _on_opt_relay_mode_selected(index: int) -> void:
	var mode := opt_relay_mode_red.get_item_id(index)
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(EosManager) and EosManager.has_method("set_relay_mode"):
		EosManager.set_relay_mode(mode)
	if is_instance_valid(RedManager):
		RedManager.relay_mode_preferido = mode
		RedManager.guardar_config_red()


func _on_opt_sync_rate_selected(index: int) -> void:
	var hz := opt_sync_rate_red.get_item_id(index)
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.sync_rate_hz = hz
		RedManager.guardar_config_red()


func _on_chk_ping_hud_toggled(toggled_on: bool) -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.mostrar_ping_hud = toggled_on
		RedManager.guardar_config_red()


func _on_chk_logs_eos_toggled(toggled_on: bool) -> void:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(EosManager) and EosManager.has_method("set_verbose_logs"):
		EosManager.set_verbose_logs(toggled_on)
	if is_instance_valid(RedManager):
		RedManager.eos_verbose_logs_preferido = toggled_on
		RedManager.guardar_config_red()


func _obtener_chat_voz_opc() -> Node:
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		return RedManager.get("chat_voz") as Node
	return null


func _on_chk_voz_habilitada_toggled(toggled_on: bool) -> void:
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_voz_habilitada"):
		cv.establecer_voz_habilitada(toggled_on)


func _on_opt_voz_modo_selected(index: int) -> void:
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_modo_voz"):
		cv.establecer_modo_voz("ptt" if index == 1 else "vad")


func _on_slider_voz_volumen_changed(val: float) -> void:
	if is_instance_valid(lbl_voz_volumen_red):
		lbl_voz_volumen_red.text = "🔊 Volumen de Voz Remota: %d%%" % int(round(val * 100.0))
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_volumen_remoto"):
		cv.establecer_volumen_remoto(val)


func _on_slider_voz_umbral_changed(val: float) -> void:
	if is_instance_valid(lbl_voz_umbral_red):
		lbl_voz_umbral_red.text = "🎚️ Sensibilidad del Micrófono: %d%% (Más alto = más sensible)" % int(round(val))
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_sensibilidad_pct"):
		cv.establecer_sensibilidad_pct(val)
	_actualizar_marcador_umbral_mic()


func _actualizar_marcador_umbral_mic() -> void:
	var cv: Node = _obtener_chat_voz_opc()
	if not is_instance_valid(cv):
		return
	var umbral: float = float(cv.get("voz_umbral_vad"))
	var pct: float = ChatVozManagerScript.nivel_a_barra_pct(umbral)
	if is_instance_valid(marcador_umbral_mic_red):
		var frac: float = clampf(pct / 100.0, 0.0, 1.0)
		marcador_umbral_mic_red.anchor_left = frac
		marcador_umbral_mic_red.anchor_right = frac
	if is_instance_valid(lbl_ayuda_umbral_red):
		lbl_ayuda_umbral_red.text = "▲ Línea amarilla = punto de activación (%d%% del medidor · solo activa si la barra la cruza)" % int(round(pct))


func _on_slider_voz_ganancia_changed(val: float) -> void:
	if is_instance_valid(lbl_voz_ganancia_red):
		lbl_voz_ganancia_red.text = "🎙️ Ganancia de Micrófono: %d%%" % int(round(val * 100.0))
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_ganancia_mic"):
		cv.establecer_ganancia_mic(val)


func _on_btn_probar_mic_toggled(toggled_on: bool) -> void:
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_prueba_mic"):
		cv.establecer_prueba_mic(toggled_on)
	if not toggled_on:
		if is_instance_valid(barra_nivel_mic_red):
			barra_nivel_mic_red.value = 0.0
		if is_instance_valid(lbl_estado_mic_test_red):
			lbl_estado_mic_test_red.text = "⚪ Silencio"
			lbl_estado_mic_test_red.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))


func _process(_delta: float) -> void:
	var cv: Node = _obtener_chat_voz_opc()
	if not is_instance_valid(panel_ajustes_red) or not panel_ajustes_red.visible:
		if is_instance_valid(btn_probar_mic_red) and btn_probar_mic_red.button_pressed:
			btn_probar_mic_red.set_pressed_no_signal(false)
			if is_instance_valid(cv) and cv.has_method("establecer_prueba_mic"):
				cv.establecer_prueba_mic(false)
		return
	if not is_instance_valid(cv) or not bool(cv.get("modo_prueba_mic")):
		return
	var nivel: float = float(cv.get("nivel_mic_actual"))
	var activo: bool = bool(cv.get("hablando_local"))
	if is_instance_valid(barra_nivel_mic_red):
		barra_nivel_mic_red.value = ChatVozManagerScript.nivel_a_barra_pct(nivel)
		if is_instance_valid(_sb_barra_mic_activo) and is_instance_valid(_sb_barra_mic_silencio):
			barra_nivel_mic_red.add_theme_stylebox_override(&"fill", _sb_barra_mic_activo if activo else _sb_barra_mic_silencio)
	if is_instance_valid(lbl_estado_mic_test_red):
		if activo:
			lbl_estado_mic_test_red.text = "🟢 Voz detectada"
			lbl_estado_mic_test_red.add_theme_color_override("font_color", Color(0.35, 0.96, 0.55))
		else:
			lbl_estado_mic_test_red.text = "⚪ Silencio"
			lbl_estado_mic_test_red.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))


func _on_chk_chat_hud_toggled(toggled_on: bool) -> void:
	var cv: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv) and cv.has_method("establecer_chat_visible_hud"):
		cv.establecer_chat_visible_hud(toggled_on)


func _on_btn_reconectar_eos_red_pressed() -> void:
	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	if is_instance_valid(EosManager) and EosManager.has_method("reintentar_login_async"):
		btn_reconectar_eos_red.disabled = true
		lbl_estado_red_opc.text = "🟡 Reconectando a EOS..."
		await EosManager.reintentar_login_async()
		btn_reconectar_eos_red.disabled = false
		_actualizar_estado_red_opciones()


func _on_btn_agregar_amigo_pressed():
	var nombre = menu.amigo_nombre_input.text.strip_edges()
	var dato = menu.amigo_ip_input.text.strip_edges()
	if nombre.is_empty() or dato.is_empty():
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = "⚠️ Escribe un nombre y un ID Online (PUID) o IP LAN."
		return
		
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if is_instance_valid(RedManager):
		RedManager.agregar_amigo(nombre, dato)
		menu.amigo_nombre_input.clear()
		menu.amigo_ip_input.clear()
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = "✓ Amigo guardado: " + nombre
		_actualizar_lista_amigos()

func _actualizar_lista_amigos():
	if not is_instance_valid(menu) or not menu.is_inside_tree(): return
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(RedManager): return
	
	menu.amigos_dict = RedManager.cargar_amigos()
	_amigos_ordenados = AmigosManager.obtener_lista_ordenada()
	menu.lista_amigos.clear()
	
	menu.quick_join_option.clear()
	menu.quick_join_option.add_item("Seleccionar Amigo Rápido (LAN)...")
	
	for entry in _amigos_ordenados:
		var nombre := str(entry.get("nombre", ""))
		var puid := str(entry.get("puid", ""))
		var ip := str(entry.get("ip", ""))
		var es_fav := bool(entry.get("favorito", false))
		var en_sala_eos := (not puid.is_empty() and _amigos_en_linea_eos.has(puid))
		var en_lan: bool = (not ip.is_empty() and RedManager.lan_servers_discovered.has(ip))

		var prefijo := "⭐ " if es_fav else ""
		var estado := ""
		if en_sala_eos:
			estado = "🟢 En sala Online"
		elif en_lan:
			estado = "🟢 En sala LAN"
		else:
			var partes: Array[String] = []
			if not puid.is_empty():
				partes.append("EOS:" + puid.left(8) + "…")
			if not ip.is_empty():
				partes.append("LAN:" + ip)
			estado = " · ".join(partes) if not partes.is_empty() else "Sin dirección"

		menu.lista_amigos.add_item("%s%s  (%s)" % [prefijo, nombre, estado])
		if not ip.is_empty():
			menu.quick_join_option.add_item(nombre)


func buscar_amigos_activos() -> void:
	if _buscando_amigos_activos or not is_instance_valid(menu) or not menu.is_inside_tree():
		return
	_buscando_amigos_activos = true
	_actualizar_mi_id_amigos()
	if is_instance_valid(lbl_estado_amigos):
		lbl_estado_amigos.text = "🔄 Buscando amigos en salas..."
	_amigos_en_linea_eos.clear()

	var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
	var HLobbies_node = menu.get_tree().root.get_node_or_null("HLobbies")
	if is_instance_valid(EosManager) and EosManager.is_logged_in and is_instance_valid(HLobbies_node) and HLobbies_node.has_method("search_by_bucket_id_async"):
		HLobbies_node.presence_enabled = false
		var lobbies = await HLobbies_node.search_by_bucket_id_async(EOS_LOBBY_BUCKET_ID)
		if lobbies != null and typeof(lobbies) == TYPE_ARRAY:
			for lobby in lobbies:
				if lobby.available_slots > 0:
					_amigos_en_linea_eos[str(lobby.owner_product_user_id)] = lobby

	_buscando_amigos_activos = false
	_actualizar_lista_amigos()
	if is_instance_valid(lbl_estado_amigos):
		if _amigos_en_linea_eos.is_empty():
			lbl_estado_amigos.text = "No se detectaron salas Online activas de tus amigos."
		else:
			lbl_estado_amigos.text = "🟢 %d sala(s) Online detectada(s)." % _amigos_en_linea_eos.size()


func _on_btn_unirse_amigo_pressed() -> void:
	var sel: PackedInt32Array = menu.lista_amigos.get_selected_items()
	if sel.is_empty():
		return
	var idx: int = sel[0]
	if idx < 0 or idx >= _amigos_ordenados.size():
		return
	var entry := _amigos_ordenados[idx]
	var nombre := str(entry.get("nombre", ""))
	var puid := str(entry.get("puid", ""))
	var ip := str(entry.get("ip", ""))
	var RedManager = menu.get_tree().root.get_node_or_null("RedManager")

	if not puid.is_empty() and is_instance_valid(menu.social_ctrl) and menu.social_ctrl.has_method("invitar_amigo_a_partida"):
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = "📨 Creando sala e invitando a %s..." % nombre
		AmigosManager.registrar_partida_jugada(nombre)
		await menu.social_ctrl.invitar_amigo_a_partida(puid, nombre)
		return

	if not ip.is_empty() and is_instance_valid(RedManager):
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = "Conectando por LAN a %s (%s)..." % [nombre, ip]
		if await RedManager.unirse_a_partida(ip, true):
			AmigosManager.registrar_partida_jugada(nombre)
			menu.lobby_status_label.text = "Conectando a " + ip + "..."
			menu.mostrar_panel(menu.panel_lobby)
			return

	if is_instance_valid(lbl_estado_amigos):
		lbl_estado_amigos.text = "⚠️ %s no tiene una sala abierta ahora." % nombre


func _on_btn_mensaje_amigo_pressed() -> void:
	var sel: PackedInt32Array = menu.lista_amigos.get_selected_items()
	if sel.is_empty():
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = "Selecciona un amigo de la lista para enviarle un mensaje."
		return
	var idx: int = sel[0]
	if idx < 0 or idx >= _amigos_ordenados.size():
		return
	var entry := _amigos_ordenados[idx]
	var nombre := str(entry.get("nombre", ""))
	var puid := str(entry.get("puid", ""))
	if puid.is_empty():
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = "⚠️ %s no tiene ID Online (PUID) para mensajes directos." % nombre
		return
	_dm_amigo_puid = puid
	_dm_amigo_nombre = nombre
	if is_instance_valid(_hbox_dm_amigo):
		_hbox_dm_amigo.visible = true
	if is_instance_valid(_input_dm_amigo):
		_input_dm_amigo.placeholder_text = "Mensaje directo para %s..." % nombre
		_input_dm_amigo.text = ""
		_input_dm_amigo.grab_focus()


func _enviar_dm_amigo() -> void:
	if not is_instance_valid(_input_dm_amigo) or _dm_amigo_puid.is_empty():
		return
	var texto := _input_dm_amigo.text.strip_edges()
	if texto.is_empty():
		return
	var sm := menu.get_tree().root.get_node_or_null("SocialNotificacionesManager") if is_instance_valid(menu) and menu.is_inside_tree() else null
	if is_instance_valid(sm) and sm.has_method("enviar_mensaje_directo"):
		var ok: bool = await sm.enviar_mensaje_directo(_dm_amigo_puid, _dm_amigo_nombre, texto)
		if is_instance_valid(lbl_estado_amigos):
			lbl_estado_amigos.text = ("💬 Mensaje enviado a " + _dm_amigo_nombre) if ok else "⚠️ No se pudo enviar el mensaje directo."
	if is_instance_valid(_hbox_dm_amigo):
		_hbox_dm_amigo.visible = false
	_input_dm_amigo.text = ""


func _on_btn_favorito_amigo_pressed() -> void:
	var sel: PackedInt32Array = menu.lista_amigos.get_selected_items()
	if sel.is_empty():
		return
	var idx: int = sel[0]
	if idx < 0 or idx >= _amigos_ordenados.size():
		return
	var nombre := str(_amigos_ordenados[idx].get("nombre", ""))
	AmigosManager.alternar_favorito(nombre)
	_actualizar_lista_amigos()

func _on_btn_eliminar_amigo_pressed():
	var selected_idx = menu.lista_amigos.get_selected_items()
	if selected_idx.size() > 0:
		var idx = selected_idx[0]
		if idx >= 0 and idx < _amigos_ordenados.size():
			var nombre := str(_amigos_ordenados[idx].get("nombre", ""))
			if not is_instance_valid(menu) or not menu.is_inside_tree(): return
			var RedManager = menu.get_tree().root.get_node_or_null("RedManager")
			if is_instance_valid(RedManager):
				RedManager.eliminar_amigo(nombre)
				_actualizar_lista_amigos()

func _on_btn_volver_amigos_pressed():
	menu.mostrar_panel(menu.panel_principal)

func _on_volume_slider_value_changed(value):
	var bus_index = AudioServer.get_bus_index("Master")
	if bus_index != -1:
		var db = linear_to_db(value)
		AudioServer.set_bus_volume_db(bus_index, db)
		_guardar_opciones()

func _on_btn_fullscreen_toggled(button_pressed):
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		return
	if button_pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_guardar_opciones()

func _on_btn_vibracion_toggled(button_pressed: bool):
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.establecer_habilitada(button_pressed)
		if button_pressed:
			vm.vibrar_click()

func _on_btn_mostrar_fps_toggled(button_pressed: bool):
	var fps_node = menu.get_node_or_null("/root/FPSCounter")
	if is_instance_valid(fps_node):
		fps_node.establecer_activo(button_pressed)

func _on_btn_guia_shorts_toggled(button_pressed: bool):
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.establecer_guia_activa(button_pressed)
		var vm = menu.get_node_or_null("/root/VibrationManager")
		if is_instance_valid(vm):
			vm.vibrar_click()

func _on_btn_ajustes_controles_pressed():
	if is_instance_valid(menu.panel_ajustes_controles):
		menu.mostrar_panel(menu.panel_ajustes_controles)
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_grabacion_shorts_pressed():
	if is_instance_valid(menu.panel_grabacion_shorts):
		menu.mostrar_panel(menu.panel_grabacion_shorts)
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_logs_eos_pressed():
	if is_instance_valid(menu.ventana_logs):
		menu.ventana_logs.popup()
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_volver_submenu_opciones_pressed():
	if is_instance_valid(btn_probar_mic_red) and btn_probar_mic_red.button_pressed:
		btn_probar_mic_red.set_pressed_no_signal(false)
	var cv_stop: Node = _obtener_chat_voz_opc()
	if is_instance_valid(cv_stop) and bool(cv_stop.get("modo_prueba_mic")) and cv_stop.has_method("establecer_prueba_mic"):
		cv_stop.establecer_prueba_mic(false)
	if is_instance_valid(menu.panel_opciones):
		menu.mostrar_panel(menu.panel_opciones)
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_ajustes_video_pressed():
	if is_instance_valid(menu.panel_ajustes_video):
		menu.mostrar_panel(menu.panel_ajustes_video)
	_actualizar_textos_video()
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_volver_video_pressed():
	if is_instance_valid(menu.panel_opciones):
		menu.mostrar_panel(menu.panel_opciones)
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_ocultar_controles_toggled(button_pressed: bool):
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.establecer_ocultar_controles(button_pressed)
		var vm = menu.get_node_or_null("/root/VibrationManager")
		if is_instance_valid(vm):
			vm.vibrar_click()

func _on_btn_escala_render_pressed():
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_escala_render()
		_actualizar_textos_video()
		var vm = menu.get_node_or_null("/root/VibrationManager")
		if is_instance_valid(vm):
			vm.vibrar_click()

func _on_btn_limite_fps_pressed():
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_limite_fps()
		_actualizar_textos_video()
		var vm = menu.get_node_or_null("/root/VibrationManager")
		if is_instance_valid(vm):
			vm.vibrar_click()

func _actualizar_textos_video():
	if is_instance_valid(CamaraConfigManager):
		if is_instance_valid(menu.btn_escala_render):
			menu.btn_escala_render.text = CamaraConfigManager.obtener_texto_escala_render()
		if is_instance_valid(menu.btn_limite_fps):
			menu.btn_limite_fps.text = CamaraConfigManager.obtener_texto_limite_fps()
	var gfx = menu.get_node_or_null("/root/GraphicsConfigManager")
	if is_instance_valid(gfx):
		if is_instance_valid(btn_perfil_grafico):
			btn_perfil_grafico.text = gfx.obtener_texto_perfil()
		if is_instance_valid(btn_sombras):
			btn_sombras.text = gfx.obtener_texto_sombras()
		if is_instance_valid(btn_msaa):
			btn_msaa.text = gfx.obtener_texto_msaa()
		if is_instance_valid(btn_glow):
			btn_glow.text = gfx.obtener_texto_glow()
		if is_instance_valid(btn_densidad_pasto):
			btn_densidad_pasto.text = gfx.obtener_texto_densidad_pasto()
		if is_instance_valid(btn_distancia_dibujado):
			btn_distancia_dibujado.text = gfx.obtener_texto_distancia_dibujado()
		if is_instance_valid(btn_particulas):
			btn_particulas.text = gfx.obtener_texto_particulas()
		if is_instance_valid(btn_vsync):
			btn_vsync.text = gfx.obtener_texto_vsync()

func _crear_boton_video_menu(nombre: String, texto: String, estilo_ref: Button, accion: Callable) -> Button:
	var btn := Button.new()
	btn.name = nombre
	btn.text = texto
	btn.custom_minimum_size = Vector2(0, 42)
	btn.add_theme_font_size_override("font_size", 13)
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	if is_instance_valid(estilo_ref):
		for st in ["normal", "pressed", "hover", "disabled"]:
			var sb = estilo_ref.get_theme_stylebox(st)
			if sb != null:
				btn.add_theme_stylebox_override(st, sb)
	btn.pressed.connect(func():
		accion.call()
		_actualizar_textos_video()
		var vm = menu.get_node_or_null("/root/VibrationManager")
		if is_instance_valid(vm):
			vm.vibrar_click()
	)
	return btn

func _inicializar_ui_graficos_avanzados() -> void:
	var panel_vid := menu.get_node_or_null("PanelAjustesVideo") as Panel
	var vbox_vid := menu.get_node_or_null("PanelAjustesVideo/VBoxContainer") as VBoxContainer
	if not is_instance_valid(panel_vid) or not is_instance_valid(vbox_vid):
		return
	if vbox_vid.has_node("ScrollVideo"):
		return

	panel_vid.custom_minimum_size = Vector2(520, 540)
	panel_vid.offset_left = -260.0
	panel_vid.offset_right = 260.0
	panel_vid.offset_top = -270.0
	panel_vid.offset_bottom = 270.0

	var scroll: ScrollContainer = ScrollTactilMobileScript.new()
	scroll.name = "ScrollVideo"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var vbox_scroll := VBoxContainer.new()
	vbox_scroll.name = "VBoxScroll"
	vbox_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox_scroll.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox_scroll)

	var sep2 := vbox_vid.get_node_or_null("HSeparator2")
	var btn_volver := vbox_vid.get_node_or_null("BtnVolverVideo")
	var hijos_a_mover: Array[Node] = []
	for h in vbox_vid.get_children():
		if h.name == "Title" or h.name == "HSeparator1" or h == sep2 or h == btn_volver:
			continue
		hijos_a_mover.append(h)

	for h in hijos_a_mover:
		vbox_vid.remove_child(h)
		if h is Control:
			(h as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		vbox_scroll.add_child(h)

	vbox_vid.add_child(scroll)
	if is_instance_valid(sep2):
		vbox_vid.move_child(scroll, sep2.get_index())

	var gfx = menu.get_node_or_null("/root/GraphicsConfigManager")
	if not is_instance_valid(gfx):
		return

	var estilo_ref: Button = menu.btn_escala_render as Button
	btn_perfil_grafico = _crear_boton_video_menu("BtnPerfilGrafico", gfx.obtener_texto_perfil(), estilo_ref, func(): gfx.alternar_perfil())
	vbox_scroll.add_child(btn_perfil_grafico)
	vbox_scroll.move_child(btn_perfil_grafico, 0)

	var btn_lim_fps := vbox_scroll.get_node_or_null("BtnLimiteFPS")
	if is_instance_valid(btn_lim_fps):
		vbox_scroll.move_child(btn_lim_fps, 1)
	var btn_esc := vbox_scroll.get_node_or_null("BtnEscalaRender")
	if is_instance_valid(btn_esc):
		vbox_scroll.move_child(btn_esc, 2)
	var btn_fps := vbox_scroll.get_node_or_null("BtnMostrarFPS")
	if is_instance_valid(btn_fps):
		vbox_scroll.move_child(btn_fps, 3)

	btn_sombras = _crear_boton_video_menu("BtnSombras", gfx.obtener_texto_sombras(), estilo_ref, func(): gfx.alternar_sombras())
	vbox_scroll.add_child(btn_sombras)

	btn_msaa = _crear_boton_video_menu("BtnMSAA", gfx.obtener_texto_msaa(), estilo_ref, func(): gfx.alternar_msaa())
	vbox_scroll.add_child(btn_msaa)

	btn_glow = _crear_boton_video_menu("BtnGlow", gfx.obtener_texto_glow(), estilo_ref, func(): gfx.alternar_glow())
	vbox_scroll.add_child(btn_glow)

	btn_densidad_pasto = _crear_boton_video_menu("BtnDensidadPasto", gfx.obtener_texto_densidad_pasto(), estilo_ref, func(): gfx.alternar_densidad_pasto())
	vbox_scroll.add_child(btn_densidad_pasto)

	btn_distancia_dibujado = _crear_boton_video_menu("BtnDistanciaDibujado", gfx.obtener_texto_distancia_dibujado(), estilo_ref, func(): gfx.alternar_distancia_dibujado())
	vbox_scroll.add_child(btn_distancia_dibujado)

	btn_particulas = _crear_boton_video_menu("BtnParticulas", gfx.obtener_texto_particulas(), estilo_ref, func(): gfx.alternar_calidad_particulas())
	vbox_scroll.add_child(btn_particulas)

	btn_vsync = _crear_boton_video_menu("BtnVSync", gfx.obtener_texto_vsync(), estilo_ref, func(): gfx.alternar_vsync())
	vbox_scroll.add_child(btn_vsync)

	if scroll.has_method("preparar_hijos_tactiles"):
		scroll.preparar_hijos_tactiles()
	_actualizar_textos_video()

func _on_btn_volver_opciones_pressed():
	menu.mostrar_panel(menu.panel_principal)

func _on_btn_mapear_control_pressed():
	var escena_ctrl = load("res://scenes/ui/ajuste_control.tscn")
	if escena_ctrl:
		var ctrl_modal = escena_ctrl.instantiate()
		menu.add_child(ctrl_modal)
		ctrl_modal.cerrado.connect(func():
			_cargar_opciones()
			if is_instance_valid(menu.btn_mapear_control):
				menu.btn_mapear_control.grab_focus()
		)

func _on_btn_ajustar_hud_pressed():
	var escena_editor = load("res://scenes/ui/ajuste_hud.tscn")
	if escena_editor:
		var editor = escena_editor.instantiate()
		menu.add_child(editor)
		editor.cerrado.connect(func():
			_cargar_opciones()
		)

func _on_slider_tamano_hud_changed(val: float):
	var cfg = HudConfigManager.cargar_config()
	cfg["botones_accion_scale"] = val
	HudConfigManager.guardar_config(cfg)

func _on_slider_tamano_joy_changed(val: float):
	var cfg = HudConfigManager.cargar_config()
	cfg["joystick_scale"] = val
	HudConfigManager.guardar_config(cfg)

func _guardar_opciones():
	var config = ConfigFile.new()
	var _err = config.load("user://opciones.cfg")
	var bus_index = AudioServer.get_bus_index("Master")
	if bus_index != -1:
		config.set_value("audio", "master_volume", db_to_linear(AudioServer.get_bus_volume_db(bus_index)))
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		config.set_value("video", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	if is_instance_valid(chk_modo_desarrollador):
		config.set_value("dev", "enabled", chk_modo_desarrollador.button_pressed)
	config.save("user://opciones.cfg")

func _cargar_opciones():
	var es_movil = OS.get_name() == "Android" or OS.get_name() == "iOS"
	var config = ConfigFile.new()
	var err = config.load("user://opciones.cfg")
	if err == OK:
		var vol = config.get_value("audio", "master_volume", 0.8)
		if is_instance_valid(menu.volume_slider):
			menu.volume_slider.value = vol
		var bus_index = AudioServer.get_bus_index("Master")
		if bus_index != -1:
			AudioServer.set_bus_volume_db(bus_index, linear_to_db(vol))
			
		var fs = config.get_value("video", "fullscreen", false)
		if is_instance_valid(menu.btn_fullscreen):
			if es_movil:
				menu.btn_fullscreen.visible = false
			else:
				menu.btn_fullscreen.button_pressed = fs
		
		if not es_movil:
			if fs:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if is_instance_valid(menu.volume_slider):
			menu.volume_slider.value = 0.8
		if is_instance_valid(menu.btn_fullscreen):
			if es_movil:
				menu.btn_fullscreen.visible = false
			else:
				menu.btn_fullscreen.button_pressed = false
		if es_movil:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			
	# Cargar valores del HUD a los sliders de opciones
	var hud_cfg = HudConfigManager.cargar_config()
	if is_instance_valid(menu.slider_tamano_hud):
		menu.slider_tamano_hud.set_value_no_signal(hud_cfg.get("botones_accion_scale", 1.39))
	if is_instance_valid(menu.slider_tamano_joy):
		menu.slider_tamano_joy.set_value_no_signal(hud_cfg.get("joystick_scale", 1.0))
		
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(menu.btn_vibracion) and is_instance_valid(vm):
		menu.btn_vibracion.set_pressed_no_signal(vm.esta_habilitada())
		
	var fps_node = menu.get_node_or_null("/root/FPSCounter")
	if is_instance_valid(menu.btn_mostrar_fps) and is_instance_valid(fps_node):
		menu.btn_mostrar_fps.set_pressed_no_signal(fps_node.esta_activo())
		
	if is_instance_valid(CamaraConfigManager):
		if is_instance_valid(menu.btn_guia_shorts):
			menu.btn_guia_shorts.set_pressed_no_signal(CamaraConfigManager.esta_guia_activa())
		if is_instance_valid(menu.btn_ocultar_controles):
			menu.btn_ocultar_controles.set_pressed_no_signal(CamaraConfigManager.esta_ocultar_controles_activo())
		_actualizar_textos_video()

	var dev_enabled: bool = false
	if err == OK:
		dev_enabled = bool(config.get_value("dev", "enabled", false))
	if is_instance_valid(chk_modo_desarrollador):
		chk_modo_desarrollador.set_pressed_no_signal(dev_enabled)
	if is_instance_valid(btn_abrir_menu_dev):
		btn_abrir_menu_dev.visible = dev_enabled

func _inicializar_panel_desarrollador() -> void:
	var vbox_opc := menu.get_node_or_null("PanelOpciones/VBoxContainer") as VBoxContainer
	if is_instance_valid(vbox_opc):
		if is_instance_valid(menu.panel_opciones):
			menu.panel_opciones.offset_top = -310.0
			menu.panel_opciones.offset_bottom = 310.0

		chk_modo_desarrollador = CheckButton.new()
		chk_modo_desarrollador.name = "ChkModoDesarrollador"
		chk_modo_desarrollador.text = "🛠️ Modo Desarrollador"
		chk_modo_desarrollador.custom_minimum_size = Vector2(0, 38)
		chk_modo_desarrollador.add_theme_font_size_override("font_size", 13)
		chk_modo_desarrollador.toggled.connect(func(enabled: bool):
			if is_instance_valid(btn_abrir_menu_dev):
				btn_abrir_menu_dev.visible = enabled
			_guardar_opciones()
			var vm = menu.get_node_or_null("/root/VibrationManager")
			if is_instance_valid(vm):
				vm.vibrar_click()
		)
		vbox_opc.add_child(chk_modo_desarrollador)

		btn_abrir_menu_dev = Button.new()
		btn_abrir_menu_dev.name = "BtnMenuDesarrollador"
		btn_abrir_menu_dev.text = "🧪 Niveles de Prueba (Dev)"
		btn_abrir_menu_dev.custom_minimum_size = Vector2(0, 44)
		btn_abrir_menu_dev.visible = false
		btn_abrir_menu_dev.add_theme_font_size_override("font_size", 14)
		btn_abrir_menu_dev.pressed.connect(func():
			if is_instance_valid(menu.panel_desarrollador):
				menu.mostrar_panel(menu.panel_desarrollador)
			var vm = menu.get_node_or_null("/root/VibrationManager")
			if is_instance_valid(vm):
				vm.vibrar_click()
		)
		vbox_opc.add_child(btn_abrir_menu_dev)

		var btn_volver_opc := vbox_opc.get_node_or_null("BtnVolver")
		if is_instance_valid(btn_volver_opc):
			var idx_volver := btn_volver_opc.get_index()
			vbox_opc.move_child(chk_modo_desarrollador, idx_volver)
			vbox_opc.move_child(btn_abrir_menu_dev, idx_volver + 1)

	panel_desarrollador = Panel.new()
	panel_desarrollador.name = "PanelDesarrollador"
	panel_desarrollador.visible = false
	panel_desarrollador.anchor_left = 0.5
	panel_desarrollador.anchor_right = 0.5
	panel_desarrollador.anchor_top = 0.5
	panel_desarrollador.anchor_bottom = 0.5
	panel_desarrollador.offset_left = -300
	panel_desarrollador.offset_top = -240
	panel_desarrollador.offset_right = 300
	panel_desarrollador.offset_bottom = 240
	panel_desarrollador.custom_minimum_size = Vector2(600, 480)
	panel_desarrollador.size = Vector2(600, 480)
	menu.add_child(panel_desarrollador)
	menu.panel_desarrollador = panel_desarrollador

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 26
	vbox.offset_top = 20
	vbox.offset_right = -26
	vbox.offset_bottom = -20
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel_desarrollador.add_child(vbox)

	var title := Label.new()
	title.text = "🛠️ Menú de Desarrollador"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)

	var subt := Label.new()
	subt.text = "Niveles de prueba y entornos sandbox"
	subt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subt.add_theme_font_size_override("font_size", 13)
	subt.add_theme_color_override("font_color", Color(0.75, 0.85, 0.98))
	vbox.add_child(subt)

	_btn_dev_personaje = Button.new()
	_btn_dev_personaje.text = "☀ Personaje inicial: Jugador Vivo"
	_btn_dev_personaje.custom_minimum_size = Vector2(0, 42)
	_btn_dev_personaje.add_theme_font_size_override("font_size", 14)
	_btn_dev_personaje.pressed.connect(func():
		_dev_personaje = "fantasma" if _dev_personaje == "jugador" else "jugador"
		_btn_dev_personaje.text = "☀ Personaje inicial: Jugador Vivo" if _dev_personaje == "jugador" else "🌙 Personaje inicial: Fantasma"
	)
	vbox.add_child(_btn_dev_personaje)

	var scroll: ScrollContainer = ScrollTactilMobileScript.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var vbox_niveles := VBoxContainer.new()
	vbox_niveles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_niveles.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox_niveles)

	var base_idx := CatalogoNiveles.total_niveles_historia()
	for i in range(CatalogoNiveles.NIVELES_EXTRA.size()):
		var info := CatalogoNiveles.NIVELES_EXTRA[i]
		var btn_lvl := Button.new()
		btn_lvl.text = "🧪  " + str(info.get("titulo", info.get("id", "Prueba")))
		btn_lvl.custom_minimum_size = Vector2(0, 46)
		btn_lvl.add_theme_font_size_override("font_size", 15)
		var nivel_idx := base_idx + i
		btn_lvl.pressed.connect(func():
			var red_mgr = menu.get_tree().root.get_node_or_null("RedManager")
			var tm = menu.get_tree().root.get_node_or_null("TransitionManager")
			if is_instance_valid(red_mgr):
				var p_ini := _dev_personaje
				if is_instance_valid(tm):
					tm.iniciar_con_transicion(p_ini, func():
						red_mgr.iniciar_un_jugador(nivel_idx, p_ini)
					)
				else:
					red_mgr.iniciar_un_jugador(nivel_idx, p_ini)
		)
		vbox_niveles.add_child(btn_lvl)

	var btn_volver := Button.new()
	btn_volver.text = "← Volver a Opciones"
	btn_volver.custom_minimum_size = Vector2(0, 44)
	btn_volver.add_theme_font_size_override("font_size", 14)
	btn_volver.pressed.connect(func():
		menu.mostrar_panel(menu.panel_opciones)
	)
	vbox.add_child(btn_volver)
