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
var btn_agregar_amigo: Button = null
var btn_eliminar_amigo: Button = null
var btn_volver_amigos: Button = null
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

var panel_ajustes_audio: Panel = null
var btn_ajustes_audio: Button = null
var chk_sonido_habilitado: CheckButton = null
var lbl_audio_master: Label = null
var slider_audio_master: HSlider = null
var lbl_audio_sfx: Label = null
var slider_audio_sfx: HSlider = null
var lbl_audio_ambiente: Label = null
var slider_audio_ambiente: HSlider = null

var panel_perfil: Panel = null
var input_nombre_perfil: LineEdit = null
var lbl_perfil_nombre_grande: Label = null
var lbl_perfil_rango: Label = null
var lbl_perfil_estado_red: Label = null
var lbl_perfil_id_online: Label = null
var lbl_estado_perfil: Label = null
var _stat_valores_perfil: Dictionary = {}

var btn_volver_opciones: Button = null
var chk_sonido_rapido_opc: CheckButton = null
var lbl_volumen_opc: Label = null

var btn_perfil_grafico: Button = null
var btn_sombras: Button = null
var btn_msaa: Button = null
var btn_glow: Button = null
var btn_densidad_pasto: Button = null
var btn_distancia_dibujado: Button = null
var btn_particulas: Button = null
var btn_vsync: Button = null

func _aplicar_layout_panel_movil(panel: Panel) -> void:
	if not is_instance_valid(panel):
		return
	panel.clip_contents = true
	panel.anchor_left = 0.04
	panel.anchor_top = 0.05
	panel.anchor_right = 0.96
	panel.anchor_bottom = 0.95
	panel.offset_left = 0
	panel.offset_top = 0
	panel.offset_right = 0
	panel.offset_bottom = 0
	panel.custom_minimum_size = Vector2.ZERO

func init(p_menu: Control):
	menu = p_menu
	_inicializar_ui_amigos_mejorada()
	_inicializar_panel_perfil()
	_inicializar_panel_ajustes_audio()
	_inicializar_panel_ajustes_red()
	_inicializar_panel_desarrollador()
	_inicializar_ui_graficos_avanzados()
	_redisenar_subpaneles_opciones_movil()
	_redisenar_panel_opciones_movil()
	_conectar_senales()
	_cargar_opciones()
	_actualizar_lista_amigos()

func _conectar_senales():
	if is_instance_valid(btn_agregar_amigo):
		btn_agregar_amigo.pressed.connect(_on_btn_agregar_amigo_pressed)
	if is_instance_valid(btn_eliminar_amigo):
		btn_eliminar_amigo.pressed.connect(_on_btn_eliminar_amigo_pressed)
	if is_instance_valid(btn_volver_amigos):
		btn_volver_amigos.pressed.connect(_on_btn_volver_amigos_pressed)
	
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
	if is_instance_valid(menu.lista_amigos):
		menu.lista_amigos.item_activated.connect(func(_idx): _on_btn_unirse_amigo_pressed())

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
		
	if is_instance_valid(btn_volver_opciones):
		btn_volver_opciones.pressed.connect(_on_btn_volver_opciones_pressed)
	else:
		var btn_volver_opc = menu.panel_opciones.find_child("BtnVolver", true, false)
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
	var panel_amigos := menu.get_node_or_null("PanelAmigos") as Panel
	var vbox_amigos := menu.get_node_or_null("PanelAmigos/VBoxContainer") as VBoxContainer
	if not is_instance_valid(panel_amigos) or not is_instance_valid(vbox_amigos):
		return

	# Contener y expandir PanelAmigos para móvil (aprovechando pantalla horizontal sin desbordes)
	panel_amigos.clip_contents = true
	panel_amigos.anchor_left = 0.04
	panel_amigos.anchor_top = 0.05
	panel_amigos.anchor_right = 0.96
	panel_amigos.anchor_bottom = 0.95
	panel_amigos.offset_left = 0
	panel_amigos.offset_top = 0
	panel_amigos.offset_right = 0
	panel_amigos.offset_bottom = 0

	vbox_amigos.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_amigos.offset_left = 24
	vbox_amigos.offset_top = 18
	vbox_amigos.offset_right = -24
	vbox_amigos.offset_bottom = -18
	vbox_amigos.alignment = BoxContainer.ALIGNMENT_BEGIN
	vbox_amigos.add_theme_constant_override("separation", 12)

	# Referencias a nodos existentes del TSCN
	var lbl_titulo := vbox_amigos.get_node_or_null("Title") as Label
	var lista := vbox_amigos.get_node_or_null("ListaAmigos") as ItemList
	var hbox_add_orig := vbox_amigos.get_node_or_null("HBoxAdd") as HBoxContainer
	var input_nombre := menu.amigo_nombre_input as LineEdit
	var input_ip := menu.amigo_ip_input as LineEdit
	btn_agregar_amigo = vbox_amigos.get_node_or_null("HBoxAdd/BtnAgregar") as Button
	btn_eliminar_amigo = vbox_amigos.get_node_or_null("BtnEliminar") as Button
	btn_volver_amigos = vbox_amigos.get_node_or_null("BtnVolver") as Button

	# Desacoplar nodos reutilizados antes de reconstruir el layout en 2 columnas
	for n in [lbl_titulo, lista, hbox_add_orig, btn_eliminar_amigo, btn_volver_amigos]:
		if is_instance_valid(n) and n.get_parent() == vbox_amigos:
			vbox_amigos.remove_child(n)
	if is_instance_valid(hbox_add_orig):
		for child in [input_nombre, input_ip, btn_agregar_amigo]:
			if is_instance_valid(child) and child.get_parent() == hbox_add_orig:
				hbox_add_orig.remove_child(child)
		hbox_add_orig.queue_free()

	# 1. Cabecera: Título a la izquierda + ID Online y Copiar ID a la derecha
	var hbox_header := HBoxContainer.new()
	hbox_header.add_theme_constant_override("separation", 14)
	hbox_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_amigos.add_child(hbox_header)

	if is_instance_valid(lbl_titulo):
		lbl_titulo.text = "👥 Lista de Amigos"
		lbl_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_titulo.add_theme_font_size_override("font_size", 36)
		hbox_header.add_child(lbl_titulo)

	var hbox_id := HBoxContainer.new()
	hbox_id.add_theme_constant_override("separation", 10)
	hbox_id.alignment = BoxContainer.ALIGNMENT_END
	hbox_header.add_child(hbox_id)

	lbl_mi_id_amigos = Label.new()
	lbl_mi_id_amigos.text = "Tu ID Online: Conectando..."
	lbl_mi_id_amigos.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_mi_id_amigos.add_theme_font_size_override("font_size", 19)
	lbl_mi_id_amigos.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	hbox_id.add_child(lbl_mi_id_amigos)

	var btn_copiar_id := Button.new()
	btn_copiar_id.text = "📋 Copiar ID"
	btn_copiar_id.custom_minimum_size = Vector2(170, 54)
	btn_copiar_id.add_theme_font_size_override("font_size", 20)
	btn_copiar_id.pressed.connect(func():
		var EosManager = menu.get_tree().root.get_node_or_null("EosManager")
		if is_instance_valid(EosManager) and not str(EosManager.local_product_user_id).is_empty():
			DisplayServer.clipboard_set(str(EosManager.local_product_user_id))
			if is_instance_valid(lbl_estado_amigos):
				lbl_estado_amigos.text = "✓ Tu ID Online se copió al portapapeles."
	)
	hbox_id.add_child(btn_copiar_id)

	var sep_top := HSeparator.new()
	vbox_amigos.add_child(sep_top)

	# 2. Cuerpo Principal: 2 columnas (Lista a la izquierda | Acciones y Agregar a la derecha)
	var hbox_cuerpo := HBoxContainer.new()
	hbox_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.add_theme_constant_override("separation", 18)
	vbox_amigos.add_child(hbox_cuerpo)

	# --- COLUMNA IZQUIERDA: Lista de amigos + Estado + DM ---
	var col_izq := VBoxContainer.new()
	col_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_stretch_ratio = 1.35
	col_izq.add_theme_constant_override("separation", 10)
	hbox_cuerpo.add_child(col_izq)

	if is_instance_valid(lista):
		lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lista.custom_minimum_size = Vector2(0, 180)
		lista.allow_reselect = true
		lista.add_theme_font_size_override("font_size", 24)
		lista.add_theme_constant_override("v_separation", 16)
		col_izq.add_child(lista)

	lbl_estado_amigos = Label.new()
	lbl_estado_amigos.text = ""
	lbl_estado_amigos.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl_estado_amigos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_estado_amigos.custom_minimum_size = Vector2(0, 26)
	lbl_estado_amigos.add_theme_font_size_override("font_size", 19)
	lbl_estado_amigos.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	col_izq.add_child(lbl_estado_amigos)

	_hbox_dm_amigo = HBoxContainer.new()
	_hbox_dm_amigo.visible = false
	_hbox_dm_amigo.add_theme_constant_override("separation", 8)
	col_izq.add_child(_hbox_dm_amigo)

	_input_dm_amigo = LineEdit.new()
	_input_dm_amigo.placeholder_text = "Escribe un mensaje directo..."
	_input_dm_amigo.max_length = 160
	_input_dm_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_dm_amigo.custom_minimum_size = Vector2(0, 56)
	_input_dm_amigo.add_theme_font_size_override("font_size", 20)
	_input_dm_amigo.text_submitted.connect(func(_t: String): _enviar_dm_amigo())
	_hbox_dm_amigo.add_child(_input_dm_amigo)

	var btn_dm_enviar := Button.new()
	btn_dm_enviar.text = "Enviar"
	btn_dm_enviar.custom_minimum_size = Vector2(130, 56)
	btn_dm_enviar.add_theme_font_size_override("font_size", 20)
	btn_dm_enviar.pressed.connect(_enviar_dm_amigo)
	_hbox_dm_amigo.add_child(btn_dm_enviar)

	var btn_dm_cerrar := Button.new()
	btn_dm_cerrar.text = "✕"
	btn_dm_cerrar.custom_minimum_size = Vector2(56, 56)
	btn_dm_cerrar.add_theme_font_size_override("font_size", 22)
	btn_dm_cerrar.pressed.connect(func(): _hbox_dm_amigo.visible = false)
	_hbox_dm_amigo.add_child(btn_dm_cerrar)

	# --- COLUMNA DERECHA: Acciones táctiles grandes + Agregar amigo ---
	var col_der := VBoxContainer.new()
	col_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_der.size_flags_stretch_ratio = 1.0
	col_der.add_theme_constant_override("separation", 10)
	hbox_cuerpo.add_child(col_der)

	var lbl_acciones := Label.new()
	lbl_acciones.text = "Acciones"
	lbl_acciones.add_theme_font_size_override("font_size", 20)
	lbl_acciones.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_der.add_child(lbl_acciones)

	btn_unirse_amigo = Button.new()
	btn_unirse_amigo.text = "📨 Invitar a Partida"
	btn_unirse_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_unirse_amigo.custom_minimum_size = Vector2(0, 62)
	btn_unirse_amigo.add_theme_font_size_override("font_size", 22)
	btn_unirse_amigo.pressed.connect(_on_btn_unirse_amigo_pressed)
	col_der.add_child(btn_unirse_amigo)

	var grid_acciones := GridContainer.new()
	grid_acciones.columns = 2
	grid_acciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_acciones.add_theme_constant_override("h_separation", 10)
	grid_acciones.add_theme_constant_override("v_separation", 14)
	col_der.add_child(grid_acciones)

	var btn_mensaje_amigo := Button.new()
	btn_mensaje_amigo.text = "💬 Mensaje"
	btn_mensaje_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_mensaje_amigo.custom_minimum_size = Vector2(0, 58)
	btn_mensaje_amigo.add_theme_font_size_override("font_size", 20)
	btn_mensaje_amigo.pressed.connect(_on_btn_mensaje_amigo_pressed)
	grid_acciones.add_child(btn_mensaje_amigo)

	btn_favorito_amigo = Button.new()
	btn_favorito_amigo.text = "⭐ Favorito"
	btn_favorito_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_favorito_amigo.custom_minimum_size = Vector2(0, 58)
	btn_favorito_amigo.add_theme_font_size_override("font_size", 20)
	btn_favorito_amigo.pressed.connect(_on_btn_favorito_amigo_pressed)
	grid_acciones.add_child(btn_favorito_amigo)

	var btn_refrescar_amigos := Button.new()
	btn_refrescar_amigos.text = "🔄 Activos"
	btn_refrescar_amigos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_refrescar_amigos.custom_minimum_size = Vector2(0, 58)
	btn_refrescar_amigos.add_theme_font_size_override("font_size", 20)
	btn_refrescar_amigos.pressed.connect(buscar_amigos_activos)
	grid_acciones.add_child(btn_refrescar_amigos)

	var btn_buscar_jugadores := Button.new()
	btn_buscar_jugadores.text = "🔍 Buscar"
	btn_buscar_jugadores.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_buscar_jugadores.custom_minimum_size = Vector2(0, 58)
	btn_buscar_jugadores.add_theme_font_size_override("font_size", 20)
	btn_buscar_jugadores.pressed.connect(func():
		if is_instance_valid(menu.social_ctrl) and menu.social_ctrl.has_method("abrir_buzon"):
			menu.social_ctrl.abrir_buzon()
	)
	grid_acciones.add_child(btn_buscar_jugadores)

	if is_instance_valid(btn_eliminar_amigo):
		btn_eliminar_amigo.text = "🗑️ Eliminar Seleccionado"
		btn_eliminar_amigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_eliminar_amigo.custom_minimum_size = Vector2(0, 54)
		btn_eliminar_amigo.add_theme_font_size_override("font_size", 20)
		btn_eliminar_amigo.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56))
		col_der.add_child(btn_eliminar_amigo)

	var sep_add := HSeparator.new()
	col_der.add_child(sep_add)

	var lbl_add := Label.new()
	lbl_add.text = "➕ Agregar Amigo"
	lbl_add.add_theme_font_size_override("font_size", 20)
	lbl_add.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_der.add_child(lbl_add)

	if is_instance_valid(input_nombre):
		input_nombre.placeholder_text = "Nombre del amigo"
		input_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input_nombre.custom_minimum_size = Vector2(0, 54)
		input_nombre.add_theme_font_size_override("font_size", 20)
		col_der.add_child(input_nombre)

	var hbox_add_ip := HBoxContainer.new()
	hbox_add_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_add_ip.add_theme_constant_override("separation", 8)
	col_der.add_child(hbox_add_ip)

	if is_instance_valid(input_ip):
		input_ip.placeholder_text = "ID Online (PUID) o IP LAN"
		input_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input_ip.custom_minimum_size = Vector2(0, 54)
		input_ip.add_theme_font_size_override("font_size", 20)
		hbox_add_ip.add_child(input_ip)

	if is_instance_valid(btn_agregar_amigo):
		btn_agregar_amigo.text = "+ Añadir"
		btn_agregar_amigo.custom_minimum_size = Vector2(135, 54)
		btn_agregar_amigo.add_theme_font_size_override("font_size", 20)
		hbox_add_ip.add_child(btn_agregar_amigo)

	# 3. Pie: Botón Volver al Menú
	if is_instance_valid(btn_volver_amigos):
		btn_volver_amigos.text = "← Volver al Menú"
		btn_volver_amigos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_volver_amigos.custom_minimum_size = Vector2(0, 58)
		btn_volver_amigos.add_theme_font_size_override("font_size", 22)
		vbox_amigos.add_child(btn_volver_amigos)

	_actualizar_mi_id_amigos()


func _inicializar_panel_ajustes_audio() -> void:
	var vbox_opc := menu.get_node_or_null("PanelOpciones/VBoxContainer") as VBoxContainer
	if is_instance_valid(vbox_opc):
		btn_ajustes_audio = Button.new()
		btn_ajustes_audio.name = "BtnAjustesAudio"
		btn_ajustes_audio.text = "🔊 Sonido y Audio"
		btn_ajustes_audio.custom_minimum_size = Vector2(0, 44)
		btn_ajustes_audio.add_theme_font_size_override("font_size", 18)
		btn_ajustes_audio.pressed.connect(_on_btn_ajustes_audio_pressed)
		vbox_opc.add_child(btn_ajustes_audio)
		if is_instance_valid(menu.btn_ajustes_video):
			vbox_opc.move_child(btn_ajustes_audio, menu.btn_ajustes_video.get_index() + 1)

	panel_ajustes_audio = Panel.new()
	panel_ajustes_audio.name = "PanelAjustesAudio"
	panel_ajustes_audio.visible = false
	_aplicar_layout_panel_movil(panel_ajustes_audio)
	menu.add_child(panel_ajustes_audio)
	menu.panel_ajustes_audio = panel_ajustes_audio

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_top = 18
	vbox.offset_right = -24
	vbox.offset_bottom = -18
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel_ajustes_audio.add_child(vbox)

	var title := Label.new()
	title.text = "🔊 Sonido y Audio"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 36)
	vbox.add_child(title)

	vbox.add_child(HSeparator.new())

	var hbox_cuerpo := HBoxContainer.new()
	hbox_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.add_theme_constant_override("separation", 24)
	vbox.add_child(hbox_cuerpo)

	var col_izq := VBoxContainer.new()
	col_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_izq.alignment = BoxContainer.ALIGNMENT_CENTER
	col_izq.add_theme_constant_override("separation", 14)
	hbox_cuerpo.add_child(col_izq)

	chk_sonido_habilitado = CheckButton.new()
	chk_sonido_habilitado.text = "🔊 Sonido General"
	chk_sonido_habilitado.custom_minimum_size = Vector2(0, 58)
	chk_sonido_habilitado.add_theme_font_size_override("font_size", 22)
	chk_sonido_habilitado.toggled.connect(func(on: bool):
		var am = menu.get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_sfx_habilitado"):
			am.establecer_sfx_habilitado(on)
	)
	col_izq.add_child(chk_sonido_habilitado)

	lbl_audio_master = Label.new()
	lbl_audio_master.text = "🎚️ Volumen General: 85%"
	lbl_audio_master.add_theme_font_size_override("font_size", 21)
	col_izq.add_child(lbl_audio_master)

	slider_audio_master = HSlider.new()
	slider_audio_master.min_value = 0.0
	slider_audio_master.max_value = 1.0
	slider_audio_master.step = 0.05
	slider_audio_master.custom_minimum_size = Vector2(0, 40)
	slider_audio_master.value_changed.connect(func(val: float):
		var am = menu.get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_volumen_master"):
			am.establecer_volumen_master(val)
	)
	col_izq.add_child(slider_audio_master)

	var btn_probar_sonido := Button.new()
	btn_probar_sonido.text = "🔔 Probar Sonido"
	btn_probar_sonido.custom_minimum_size = Vector2(0, 58)
	btn_probar_sonido.add_theme_font_size_override("font_size", 21)
	btn_probar_sonido.pressed.connect(func():
		var am = menu.get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("reproducir_ui"):
			am.reproducir_ui("ui_confirmar", -4.0)
	)
	col_izq.add_child(btn_probar_sonido)

	var col_der := VBoxContainer.new()
	col_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_der.alignment = BoxContainer.ALIGNMENT_CENTER
	col_der.add_theme_constant_override("separation", 14)
	hbox_cuerpo.add_child(col_der)

	lbl_audio_sfx = Label.new()
	lbl_audio_sfx.text = "✨ Efectos de Sonido (SFX): 72%"
	lbl_audio_sfx.add_theme_font_size_override("font_size", 21)
	col_der.add_child(lbl_audio_sfx)

	slider_audio_sfx = HSlider.new()
	slider_audio_sfx.min_value = 0.0
	slider_audio_sfx.max_value = 1.0
	slider_audio_sfx.step = 0.05
	slider_audio_sfx.custom_minimum_size = Vector2(0, 40)
	slider_audio_sfx.value_changed.connect(func(val: float):
		var am = menu.get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_volumen_sfx"):
			am.establecer_volumen_sfx(val)
	)
	col_der.add_child(slider_audio_sfx)

	lbl_audio_ambiente = Label.new()
	lbl_audio_ambiente.text = "🌿 Ambiente y Música: 42%"
	lbl_audio_ambiente.add_theme_font_size_override("font_size", 21)
	col_der.add_child(lbl_audio_ambiente)

	slider_audio_ambiente = HSlider.new()
	slider_audio_ambiente.min_value = 0.0
	slider_audio_ambiente.max_value = 1.0
	slider_audio_ambiente.step = 0.05
	slider_audio_ambiente.custom_minimum_size = Vector2(0, 40)
	slider_audio_ambiente.value_changed.connect(func(val: float):
		var am = menu.get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_volumen_ambiente"):
			am.establecer_volumen_ambiente(val)
	)
	col_der.add_child(slider_audio_ambiente)

	var btn_volver_audio := Button.new()
	btn_volver_audio.text = "← Volver a Opciones"
	btn_volver_audio.custom_minimum_size = Vector2(0, 58)
	btn_volver_audio.add_theme_font_size_override("font_size", 22)
	btn_volver_audio.pressed.connect(_on_btn_volver_submenu_opciones_pressed)
	vbox.add_child(btn_volver_audio)

	var am_conn = menu.get_node_or_null("/root/AudioManager")
	if is_instance_valid(am_conn) and am_conn.has_signal("volumenes_cambiados"):
		if not am_conn.volumenes_cambiados.is_connected(_sincronizar_ui_audio_menu):
			am_conn.volumenes_cambiados.connect(_sincronizar_ui_audio_menu)
	_sincronizar_ui_audio_menu()

func _on_btn_ajustes_audio_pressed() -> void:
	_seleccionar_categoria_opciones("audio")

func _sincronizar_ui_audio_menu() -> void:
	var am = menu.get_node_or_null("/root/AudioManager")
	if not is_instance_valid(am):
		return
	var hab: bool = bool(am.sfx_habilitado)
	var v_master: float = float(am.volumen_master)
	var v_sfx: float = float(am.volumen_sfx)
	var v_amb: float = float(am.volumen_ambiente)
	if is_instance_valid(chk_sonido_habilitado):
		chk_sonido_habilitado.set_pressed_no_signal(hab)
	if is_instance_valid(slider_audio_master):
		slider_audio_master.set_value_no_signal(v_master)
	if is_instance_valid(lbl_audio_master):
		lbl_audio_master.text = "🎚️ Volumen General: %d%%" % int(round(v_master * 100.0))
	if is_instance_valid(slider_audio_sfx):
		slider_audio_sfx.set_value_no_signal(v_sfx)
	if is_instance_valid(lbl_audio_sfx):
		lbl_audio_sfx.text = "✨ Efectos de Sonido (SFX): %d%%" % int(round(v_sfx * 100.0))
	if is_instance_valid(slider_audio_ambiente):
		slider_audio_ambiente.set_value_no_signal(v_amb)
	if is_instance_valid(lbl_audio_ambiente):
		lbl_audio_ambiente.text = "🌿 Ambiente y Música: %d%%" % int(round(v_amb * 100.0))
	if is_instance_valid(menu.volume_slider):
		menu.volume_slider.set_value_no_signal(v_master)
	if is_instance_valid(chk_sonido_rapido_opc):
		chk_sonido_rapido_opc.set_pressed_no_signal(hab)
	if is_instance_valid(lbl_volumen_opc):
		lbl_volumen_opc.text = "🔊 Volumen Principal: %d%%" % int(round(v_master * 100.0))
	else:
		var lbl_vol_opc := menu.panel_opciones.find_child("LabelVolumen", true, false) as Label
		if is_instance_valid(lbl_vol_opc):
			lbl_vol_opc.text = "🔊 Volumen Principal: %d%%" % int(round(v_master * 100.0))


func _inicializar_panel_perfil() -> void:
	panel_perfil = Panel.new()
	panel_perfil.name = "PanelPerfil"
	panel_perfil.visible = false
	_aplicar_layout_panel_movil(panel_perfil)
	menu.add_child(panel_perfil)
	menu.panel_perfil = panel_perfil

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_top = 18
	vbox.offset_right = -24
	vbox.offset_bottom = -18
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel_perfil.add_child(vbox)

	# 1. Cabecera
	var hbox_head := HBoxContainer.new()
	hbox_head.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox_head)

	var title := Label.new()
	title.text = "👤 Perfil de Jugador"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 36)
	hbox_head.add_child(title)

	lbl_perfil_estado_red = Label.new()
	lbl_perfil_estado_red.text = "⚪ Verificando conexión..."
	lbl_perfil_estado_red.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_perfil_estado_red.add_theme_font_size_override("font_size", 19)
	lbl_perfil_estado_red.add_theme_color_override("font_color", Color(0.75, 0.90, 1.0))
	hbox_head.add_child(lbl_perfil_estado_red)

	vbox.add_child(HSeparator.new())

	# 2. Cuerpo 2 columnas
	var hbox_cuerpo := HBoxContainer.new()
	hbox_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.add_theme_constant_override("separation", 20)
	vbox.add_child(hbox_cuerpo)

	# --- Columna Izquierda: Identidad ---
	var col_izq := VBoxContainer.new()
	col_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_stretch_ratio = 0.95
	col_izq.add_theme_constant_override("separation", 12)
	hbox_cuerpo.add_child(col_izq)

	var card_id := PanelContainer.new()
	card_id.set_meta("estilo_personalizado", true)
	card_id.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(20, 0.50, Color(0.08, 0.12, 0.22), Color(0.55, 0.85, 1.0, 0.50), 2))
	col_izq.add_child(card_id)

	var hbox_card := HBoxContainer.new()
	hbox_card.add_theme_constant_override("separation", 16)
	card_id.add_child(hbox_card)

	var lbl_avatar := Label.new()
	lbl_avatar.set_meta("estilo_personalizado", true)
	lbl_avatar.text = "👤"
	lbl_avatar.add_theme_font_size_override(&"font_size", 50)
	lbl_avatar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox_card.add_child(lbl_avatar)

	var vbox_id_txt := VBoxContainer.new()
	vbox_id_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_id_txt.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox_id_txt.add_theme_constant_override("separation", 2)
	hbox_card.add_child(vbox_id_txt)

	lbl_perfil_nombre_grande = Label.new()
	lbl_perfil_nombre_grande.set_meta("estilo_personalizado", true)
	lbl_perfil_nombre_grande.text = "Jugador"
	lbl_perfil_nombre_grande.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	lbl_perfil_nombre_grande.add_theme_font_size_override(&"font_size", 32)
	lbl_perfil_nombre_grande.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.84))
	vbox_id_txt.add_child(lbl_perfil_nombre_grande)

	lbl_perfil_rango = Label.new()
	lbl_perfil_rango.set_meta("estilo_personalizado", true)
	lbl_perfil_rango.text = "Explorador del Limbo"
	lbl_perfil_rango.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_perfil_rango.add_theme_font_size_override(&"font_size", 18)
	lbl_perfil_rango.add_theme_color_override(&"font_color", Color(0.65, 0.90, 1.0))
	vbox_id_txt.add_child(lbl_perfil_rango)

	var lbl_nom_sec := Label.new()
	lbl_nom_sec.text = "Nombre de Jugador"
	lbl_nom_sec.add_theme_font_size_override("font_size", 20)
	lbl_nom_sec.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_izq.add_child(lbl_nom_sec)

	var hbox_nom := HBoxContainer.new()
	hbox_nom.add_theme_constant_override("separation", 8)
	col_izq.add_child(hbox_nom)

	input_nombre_perfil = LineEdit.new()
	input_nombre_perfil.placeholder_text = "Tu nombre en partidas..."
	input_nombre_perfil.max_length = 24
	input_nombre_perfil.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_nombre_perfil.custom_minimum_size = Vector2(0, 54)
	input_nombre_perfil.add_theme_font_size_override("font_size", 20)
	input_nombre_perfil.text_submitted.connect(func(_t: String): _on_guardar_nombre_perfil_pressed())
	hbox_nom.add_child(input_nombre_perfil)

	var btn_guardar_nom := Button.new()
	btn_guardar_nom.text = "💾 Guardar"
	btn_guardar_nom.custom_minimum_size = Vector2(155, 54)
	btn_guardar_nom.add_theme_font_size_override("font_size", 20)
	btn_guardar_nom.pressed.connect(_on_guardar_nombre_perfil_pressed)
	hbox_nom.add_child(btn_guardar_nom)

	var lbl_id_sec := Label.new()
	lbl_id_sec.text = "ID Online (EOS)"
	lbl_id_sec.add_theme_font_size_override("font_size", 20)
	lbl_id_sec.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_izq.add_child(lbl_id_sec)

	lbl_perfil_id_online = Label.new()
	lbl_perfil_id_online.text = "Conectando..."
	lbl_perfil_id_online.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_perfil_id_online.add_theme_font_size_override("font_size", 19)
	col_izq.add_child(lbl_perfil_id_online)

	var btn_copiar_puid := Button.new()
	btn_copiar_puid.text = "📋 Copiar ID Online"
	btn_copiar_puid.custom_minimum_size = Vector2(0, 56)
	btn_copiar_puid.add_theme_font_size_override("font_size", 20)
	btn_copiar_puid.pressed.connect(func():
		var eos_m = menu.get_tree().root.get_node_or_null("EosManager")
		if is_instance_valid(eos_m) and not str(eos_m.local_product_user_id).is_empty():
			DisplayServer.clipboard_set(str(eos_m.local_product_user_id))
			if is_instance_valid(lbl_estado_perfil):
				lbl_estado_perfil.text = "✓ Tu ID Online se copió al portapapeles."
		elif is_instance_valid(lbl_estado_perfil):
			lbl_estado_perfil.text = "⚠️ Aún no hay sesión EOS activa."
	)
	col_izq.add_child(btn_copiar_puid)

	lbl_estado_perfil = Label.new()
	lbl_estado_perfil.text = ""
	lbl_estado_perfil.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_estado_perfil.add_theme_font_size_override("font_size", 19)
	lbl_estado_perfil.add_theme_color_override("font_color", Color(0.58, 0.96, 0.72))
	col_izq.add_child(lbl_estado_perfil)

	# --- Columna Derecha: Estadísticas y Progreso ---
	var col_der := VBoxContainer.new()
	col_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_der.size_flags_stretch_ratio = 1.25
	col_der.add_theme_constant_override("separation", 12)
	hbox_cuerpo.add_child(col_der)

	var lbl_stats_tit := Label.new()
	lbl_stats_tit.text = "📊 Estadísticas y Progreso"
	lbl_stats_tit.add_theme_font_size_override("font_size", 22)
	lbl_stats_tit.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56))
	col_der.add_child(lbl_stats_tit)

	var grid_stats := GridContainer.new()
	grid_stats.columns = 2
	grid_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_stats.add_theme_constant_override("h_separation", 12)
	grid_stats.add_theme_constant_override("v_separation", 16)
	col_der.add_child(grid_stats)

	var defs := [
		["niveles", "🗺️ Niveles Completados", Color(0.55, 0.88, 1.0)],
		["rangos_s", "🏆 Rangos S", Color(1.0, 0.84, 0.30)],
		["esencias", "☀️ Esencias de Vida", Color(1.0, 0.72, 0.38)],
		["fragmentos", "🌙 Fragmentos Espectrales", Color(0.52, 0.86, 1.0)],
		["tiempo", "⏱️ Tiempo Jugado", Color(0.72, 0.96, 0.78)],
		["amigos", "👥 Amigos", Color(0.86, 0.76, 1.0)],
	]
	_stat_valores_perfil.clear()
	for d in defs:
		var card := PanelContainer.new()
		card.set_meta("estilo_personalizado", true)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var col_b: Color = d[2]
		card.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(18, 0.44, Color(0.07, 0.10, 0.18), Color(col_b.r, col_b.g, col_b.b, 0.48), 2))
		grid_stats.add_child(card)

		var vc := VBoxContainer.new()
		vc.alignment = BoxContainer.ALIGNMENT_CENTER
		vc.add_theme_constant_override("separation", 4)
		card.add_child(vc)

		var lbl_k := Label.new()
		lbl_k.set_meta("estilo_personalizado", true)
		lbl_k.text = str(d[1])
		lbl_k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_k.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
		lbl_k.add_theme_font_size_override(&"font_size", 18)
		lbl_k.add_theme_color_override(&"font_color", col_b)
		vc.add_child(lbl_k)

		var lbl_v := Label.new()
		lbl_v.set_meta("estilo_personalizado", true)
		lbl_v.text = "0"
		lbl_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_v.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
		lbl_v.add_theme_font_size_override(&"font_size", 32)
		lbl_v.add_theme_color_override(&"font_color", Color(1.0, 0.98, 0.94))
		vc.add_child(lbl_v)
		_stat_valores_perfil[str(d[0])] = lbl_v

	# 3. Pie
	var btn_volver_perfil := Button.new()
	btn_volver_perfil.text = "← Volver al Menú"
	btn_volver_perfil.custom_minimum_size = Vector2(0, 58)
	btn_volver_perfil.add_theme_font_size_override("font_size", 22)
	btn_volver_perfil.pressed.connect(func(): menu.mostrar_panel(menu.panel_principal))
	vbox.add_child(btn_volver_perfil)

func _on_btn_perfil_pressed() -> void:
	_actualizar_ui_perfil()
	if is_instance_valid(panel_perfil):
		menu.mostrar_panel(panel_perfil)

func _on_guardar_nombre_perfil_pressed() -> void:
	var rm = menu.get_tree().root.get_node_or_null("RedManager")
	if not is_instance_valid(rm) or not is_instance_valid(input_nombre_perfil):
		return
	var nuevo_nom := input_nombre_perfil.text.strip_edges().left(24)
	if nuevo_nom.is_empty():
		return
	rm.nombre_jugador_local = nuevo_nom
	rm.guardar_config_red()
	if is_instance_valid(lbl_estado_perfil):
		lbl_estado_perfil.text = "✓ Nombre guardado: " + nuevo_nom
	_actualizar_ui_perfil()

func _actualizar_ui_perfil() -> void:
	var rm = menu.get_tree().root.get_node_or_null("RedManager")
	var eos_m = menu.get_tree().root.get_node_or_null("EosManager")
	var sm = menu.get_node_or_null("/root/ScoreManager")

	var nom := str(rm.nombre_jugador_local) if is_instance_valid(rm) else "Jugador"
	if is_instance_valid(lbl_perfil_nombre_grande):
		lbl_perfil_nombre_grande.text = nom
	if is_instance_valid(input_nombre_perfil):
		input_nombre_perfil.text = nom

	if is_instance_valid(eos_m) and eos_m.is_logged_in:
		var puid := str(eos_m.local_product_user_id)
		if is_instance_valid(lbl_perfil_estado_red):
			lbl_perfil_estado_red.text = "🟢 EOS Online"
		if is_instance_valid(lbl_perfil_id_online):
			lbl_perfil_id_online.text = puid if not puid.is_empty() else "Conectado"
	else:
		if is_instance_valid(lbl_perfil_estado_red):
			lbl_perfil_estado_red.text = "🔵 Modo LAN / Local"
		if is_instance_valid(lbl_perfil_id_online):
			lbl_perfil_id_online.text = "Sin sesión EOS activa"

	var total_camp := CatalogoNiveles.total_niveles_historia()
	var niveles_unicos := 0
	var rangos_s := 0
	var esencias := 0
	var fragmentos := 0
	var t_seg := 0.0
	if is_instance_valid(sm) and sm.has_method("obtener_resumen_perfil"):
		var res: Dictionary = sm.obtener_resumen_perfil()
		niveles_unicos = int(res.get("niveles_unicos", 0))
		rangos_s = int(res.get("rangos_s", 0))
		esencias = int(res.get("esencias_vida_totales", 0))
		fragmentos = int(res.get("fragmentos_espectrales_totales", 0))
		t_seg = float(res.get("tiempo_jugado_seg", 0.0))

	if is_instance_valid(lbl_perfil_rango):
		if niveles_unicos >= total_camp:
			lbl_perfil_rango.text = "✦ Guardián del Velo"
		elif niveles_unicos >= 5:
			lbl_perfil_rango.text = "✦ Viajero de Dos Planos"
		else:
			lbl_perfil_rango.text = "✦ Explorador del Limbo"

	var mins_tot := int(t_seg) / 60
	var segs := int(t_seg) % 60
	var txt_tiempo := "%dm %02ds" % [mins_tot, segs]
	if mins_tot >= 60:
		txt_tiempo = "%dh %02dm" % [mins_tot / 60, mins_tot % 60]

	var lista_am := AmigosManager.obtener_lista_ordenada()
	var num_favs := 0
	for a in lista_am:
		if bool(a.get("favorito", false)):
			num_favs += 1

	if _stat_valores_perfil.has("niveles"):
		(_stat_valores_perfil["niveles"] as Label).text = "%d / %d" % [niveles_unicos, total_camp]
	if _stat_valores_perfil.has("rangos_s"):
		(_stat_valores_perfil["rangos_s"] as Label).text = str(rangos_s)
	if _stat_valores_perfil.has("esencias"):
		(_stat_valores_perfil["esencias"] as Label).text = str(esencias)
	if _stat_valores_perfil.has("fragmentos"):
		(_stat_valores_perfil["fragmentos"] as Label).text = str(fragmentos)
	if _stat_valores_perfil.has("tiempo"):
		(_stat_valores_perfil["tiempo"] as Label).text = txt_tiempo
	if _stat_valores_perfil.has("amigos"):
		(_stat_valores_perfil["amigos"] as Label).text = "%d  (%d ⭐)" % [lista_am.size(), num_favs]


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
		btn_ajustes_red.add_theme_font_size_override("font_size", 18)
		btn_ajustes_red.pressed.connect(_on_btn_ajustes_red_pressed)
		vbox_opc.add_child(btn_ajustes_red)
		if is_instance_valid(menu.btn_logs_eos):
			vbox_opc.move_child(btn_ajustes_red, menu.btn_logs_eos.get_index())

	panel_ajustes_red = Panel.new()
	panel_ajustes_red.name = "PanelAjustesRed"
	panel_ajustes_red.visible = false
	_aplicar_layout_panel_movil(panel_ajustes_red)
	menu.add_child(panel_ajustes_red)
	menu.panel_ajustes_red = panel_ajustes_red

	var vbox_red_root := VBoxContainer.new()
	vbox_red_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_red_root.offset_left = 24
	vbox_red_root.offset_top = 18
	vbox_red_root.offset_right = -24
	vbox_red_root.offset_bottom = -18
	vbox_red_root.add_theme_constant_override("separation", 10)
	vbox_red_root.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel_ajustes_red.add_child(vbox_red_root)

	var vbox_head_red := VBoxContainer.new()
	vbox_head_red.add_theme_constant_override("separation", 6)
	vbox_head_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_red_root.add_child(vbox_head_red)

	var title := Label.new()
	title.text = "🌐 Multijugador, Red y Voz"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 32)
	vbox_head_red.add_child(title)

	var hbox_estado_red := HBoxContainer.new()
	hbox_estado_red.add_theme_constant_override("separation", 12)
	hbox_estado_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_head_red.add_child(hbox_estado_red)

	lbl_estado_red_opc = Label.new()
	lbl_estado_red_opc.text = "Estado EOS: --"
	lbl_estado_red_opc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_estado_red_opc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_estado_red_opc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_estado_red_opc.add_theme_font_size_override("font_size", 18)
	lbl_estado_red_opc.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	hbox_estado_red.add_child(lbl_estado_red_opc)

	btn_reconectar_eos_red = Button.new()
	btn_reconectar_eos_red.text = "🔄 Reconectar EOS"
	btn_reconectar_eos_red.custom_minimum_size = Vector2(200, 48)
	btn_reconectar_eos_red.add_theme_font_size_override("font_size", 18)
	btn_reconectar_eos_red.pressed.connect(_on_btn_reconectar_eos_red_pressed)
	hbox_estado_red.add_child(btn_reconectar_eos_red)

	vbox_red_root.add_child(HSeparator.new())

	var scroll_red: ScrollContainer = ScrollTactilMobileScript.new()
	scroll_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_red.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_red.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox_red_root.add_child(scroll_red)

	var vbox_cols_red := VBoxContainer.new()
	vbox_cols_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_cols_red.add_theme_constant_override("separation", 18)
	scroll_red.add_child(vbox_cols_red)

	# --- Sección: Red y Conexión ---
	var col_red := VBoxContainer.new()
	col_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_red.add_theme_constant_override("separation", 10)
	vbox_cols_red.add_child(col_red)

	var lbl_sec_red := Label.new()
	lbl_sec_red.text = "🔗 Conexión Online y Sincronización"
	lbl_sec_red.add_theme_font_size_override("font_size", 21)
	lbl_sec_red.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_red.add_child(lbl_sec_red)

	var lbl_relay := Label.new()
	lbl_relay.text = "Modo Relay EOS:"
	lbl_relay.add_theme_font_size_override("font_size", 19)
	col_red.add_child(lbl_relay)

	opt_relay_mode_red = OptionButton.new()
	opt_relay_mode_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_relay_mode_red.custom_minimum_size = Vector2(0, 54)
	opt_relay_mode_red.add_theme_font_size_override("font_size", 19)
	opt_relay_mode_red.add_item("Auto (Directo + Relay)", 1)
	opt_relay_mode_red.add_item("Forzar Epic Relay (CGNAT/Móvil)", 2)
	opt_relay_mode_red.item_selected.connect(_on_opt_relay_mode_selected)
	col_red.add_child(opt_relay_mode_red)

	var lbl_sync := Label.new()
	lbl_sync.text = "Frecuencia de Red:"
	lbl_sync.add_theme_font_size_override("font_size", 19)
	col_red.add_child(lbl_sync)

	opt_sync_rate_red = OptionButton.new()
	opt_sync_rate_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_sync_rate_red.custom_minimum_size = Vector2(0, 54)
	opt_sync_rate_red.add_theme_font_size_override("font_size", 19)
	opt_sync_rate_red.add_item("15 Hz (Ahorro de datos)", 15)
	opt_sync_rate_red.add_item("20 Hz (Equilibrado)", 20)
	opt_sync_rate_red.add_item("30 Hz (Alta precisión)", 30)
	opt_sync_rate_red.item_selected.connect(_on_opt_sync_rate_selected)
	col_red.add_child(opt_sync_rate_red)

	chk_ping_hud_red = CheckButton.new()
	chk_ping_hud_red.text = "📶 Mostrar Ping en Partida (HUD)"
	chk_ping_hud_red.custom_minimum_size = Vector2(0, 54)
	chk_ping_hud_red.add_theme_font_size_override("font_size", 19)
	chk_ping_hud_red.toggled.connect(_on_chk_ping_hud_toggled)
	col_red.add_child(chk_ping_hud_red)

	chk_logs_eos_red = CheckButton.new()
	chk_logs_eos_red.text = "📜 Logs Detallados EOS (Diagnóstico)"
	chk_logs_eos_red.custom_minimum_size = Vector2(0, 54)
	chk_logs_eos_red.add_theme_font_size_override("font_size", 19)
	chk_logs_eos_red.toggled.connect(_on_chk_logs_eos_toggled)
	col_red.add_child(chk_logs_eos_red)

	chk_chat_hud_red = CheckButton.new()
	chk_chat_hud_red.text = "💬 Mostrar chat emergente en partida"
	chk_chat_hud_red.custom_minimum_size = Vector2(0, 54)
	chk_chat_hud_red.add_theme_font_size_override("font_size", 19)
	chk_chat_hud_red.toggled.connect(_on_chk_chat_hud_toggled)
	col_red.add_child(chk_chat_hud_red)

	vbox_cols_red.add_child(HSeparator.new())

	# --- Sección: Chat de Voz y Micrófono ---
	var col_voz := VBoxContainer.new()
	col_voz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_voz.add_theme_constant_override("separation", 9)
	vbox_cols_red.add_child(col_voz)

	var lbl_sec_voz := Label.new()
	lbl_sec_voz.text = "🎙️ Chat de Voz y Micrófono"
	lbl_sec_voz.add_theme_font_size_override("font_size", 21)
	lbl_sec_voz.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_voz.add_child(lbl_sec_voz)

	chk_voz_habilitada_red = CheckButton.new()
	chk_voz_habilitada_red.text = "🎙️ Chat de Voz (Opcional)"
	chk_voz_habilitada_red.custom_minimum_size = Vector2(0, 54)
	chk_voz_habilitada_red.add_theme_font_size_override("font_size", 19)
	chk_voz_habilitada_red.toggled.connect(_on_chk_voz_habilitada_toggled)
	col_voz.add_child(chk_voz_habilitada_red)

	opt_voz_modo_red = OptionButton.new()
	opt_voz_modo_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_voz_modo_red.custom_minimum_size = Vector2(0, 46)
	opt_voz_modo_red.add_theme_font_size_override("font_size", 19)
	opt_voz_modo_red.add_item("Activación por voz (VAD)", 0)
	opt_voz_modo_red.add_item("Pulsar para hablar (PTT - Tecla V / Botón)", 1)
	opt_voz_modo_red.item_selected.connect(_on_opt_voz_modo_selected)
	col_voz.add_child(opt_voz_modo_red)

	lbl_voz_volumen_red = Label.new()
	lbl_voz_volumen_red.text = "🔊 Volumen de Voz Remota: 100%"
	lbl_voz_volumen_red.add_theme_font_size_override("font_size", 19)
	col_voz.add_child(lbl_voz_volumen_red)

	slider_voz_volumen_red = HSlider.new()
	slider_voz_volumen_red.min_value = 0.0
	slider_voz_volumen_red.max_value = 1.5
	slider_voz_volumen_red.step = 0.05
	slider_voz_volumen_red.value = 1.0
	slider_voz_volumen_red.custom_minimum_size = Vector2(0, 36)
	slider_voz_volumen_red.value_changed.connect(_on_slider_voz_volumen_changed)
	col_voz.add_child(slider_voz_volumen_red)

	lbl_voz_umbral_red = Label.new()
	lbl_voz_umbral_red.text = "🎚️ Sensibilidad del Micrófono: 51%"
	lbl_voz_umbral_red.add_theme_font_size_override("font_size", 19)
	col_voz.add_child(lbl_voz_umbral_red)

	slider_voz_umbral_red = HSlider.new()
	slider_voz_umbral_red.min_value = 0.0
	slider_voz_umbral_red.max_value = 100.0
	slider_voz_umbral_red.step = 1.0
	slider_voz_umbral_red.value = 51.0
	slider_voz_umbral_red.custom_minimum_size = Vector2(0, 36)
	slider_voz_umbral_red.value_changed.connect(_on_slider_voz_umbral_changed)
	col_voz.add_child(slider_voz_umbral_red)

	lbl_voz_ganancia_red = Label.new()
	lbl_voz_ganancia_red.text = "🎙️ Ganancia de Micrófono: 100%"
	lbl_voz_ganancia_red.add_theme_font_size_override("font_size", 19)
	col_voz.add_child(lbl_voz_ganancia_red)

	slider_voz_ganancia_red = HSlider.new()
	slider_voz_ganancia_red.min_value = 0.5
	slider_voz_ganancia_red.max_value = 3.0
	slider_voz_ganancia_red.step = 0.1
	slider_voz_ganancia_red.value = 1.0
	slider_voz_ganancia_red.custom_minimum_size = Vector2(0, 36)
	slider_voz_ganancia_red.value_changed.connect(_on_slider_voz_ganancia_changed)
	col_voz.add_child(slider_voz_ganancia_red)

	var hbox_test_mic := HBoxContainer.new()
	hbox_test_mic.add_theme_constant_override("separation", 8)
	col_voz.add_child(hbox_test_mic)

	btn_probar_mic_red = Button.new()
	btn_probar_mic_red.text = "🎧 Probar Mic"
	btn_probar_mic_red.toggle_mode = true
	btn_probar_mic_red.custom_minimum_size = Vector2(165, 50)
	btn_probar_mic_red.add_theme_font_size_override("font_size", 18)
	btn_probar_mic_red.toggled.connect(_on_btn_probar_mic_toggled)
	hbox_test_mic.add_child(btn_probar_mic_red)

	var contenedor_barra_mic := Control.new()
	contenedor_barra_mic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor_barra_mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	contenedor_barra_mic.custom_minimum_size = Vector2(0, 28)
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
	lbl_estado_mic_test_red.add_theme_font_size_override("font_size", 18)
	lbl_estado_mic_test_red.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	hbox_test_mic.add_child(lbl_estado_mic_test_red)

	lbl_ayuda_umbral_red = Label.new()
	lbl_ayuda_umbral_red.set_meta("estilo_personalizado", true)
	lbl_ayuda_umbral_red.text = "▲ Línea amarilla = punto de activación (ajusta la sensibilidad para que solo tu voz la cruce)"
	lbl_ayuda_umbral_red.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_ayuda_umbral_red.add_theme_font_size_override("font_size", 17)
	lbl_ayuda_umbral_red.add_theme_color_override("font_color", Color(0.86, 0.90, 0.72))
	col_voz.add_child(lbl_ayuda_umbral_red)

	var btn_volver_red := Button.new()
	btn_volver_red.text = "← Volver a Opciones"
	btn_volver_red.custom_minimum_size = Vector2(0, 58)
	btn_volver_red.add_theme_font_size_override("font_size", 22)
	btn_volver_red.pressed.connect(_on_btn_volver_submenu_opciones_pressed)
	vbox_red_root.add_child(btn_volver_red)


func _on_btn_ajustes_red_pressed() -> void:
	_seleccionar_categoria_opciones("red")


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
	var am = menu.get_node_or_null("/root/AudioManager")
	if is_instance_valid(am) and am.has_method("establecer_volumen_master"):
		am.establecer_volumen_master(float(value))
	else:
		var bus_index = AudioServer.get_bus_index("Master")
		if bus_index != -1:
			var db = linear_to_db(maxf(float(value), 0.001))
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
	_seleccionar_categoria_opciones("controles")
	var vm = menu.get_node_or_null("/root/VibrationManager")
	if is_instance_valid(vm):
		vm.vibrar_click()

func _on_btn_grabacion_shorts_pressed():
	_seleccionar_categoria_opciones("shorts")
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
	_seleccionar_categoria_opciones("video")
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
	btn.custom_minimum_size = Vector2(0, 60)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 20)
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

	_aplicar_layout_panel_movil(panel_vid)
	vbox_vid.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_vid.offset_left = 24
	vbox_vid.offset_top = 18
	vbox_vid.offset_right = -24
	vbox_vid.offset_bottom = -18
	vbox_vid.add_theme_constant_override("separation", 12)
	vbox_vid.alignment = BoxContainer.ALIGNMENT_BEGIN

	var tit_vid := vbox_vid.get_node_or_null("Title") as Label
	if is_instance_valid(tit_vid):
		tit_vid.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tit_vid.add_theme_font_size_override("font_size", 36)

	var scroll: ScrollContainer = ScrollTactilMobileScript.new()
	scroll.name = "ScrollVideo"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var vbox_scroll := VBoxContainer.new()
	vbox_scroll.name = "VBoxScroll"
	vbox_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox_scroll.add_theme_constant_override("separation", 12)
	scroll.add_child(vbox_scroll)

	var hbox_toggles := HBoxContainer.new()
	hbox_toggles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_toggles.add_theme_constant_override("separation", 12)
	vbox_scroll.add_child(hbox_toggles)

	var grid_vid := GridContainer.new()
	grid_vid.name = "GridVideo"
	grid_vid.columns = 2
	grid_vid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_vid.add_theme_constant_override("h_separation", 12)
	grid_vid.add_theme_constant_override("v_separation", 16)
	vbox_scroll.add_child(grid_vid)

	var sep2 := vbox_vid.get_node_or_null("HSeparator2")
	var btn_volver := vbox_vid.get_node_or_null("BtnVolverVideo") as Button
	if is_instance_valid(btn_volver):
		btn_volver.custom_minimum_size = Vector2(0, 58)
		btn_volver.add_theme_font_size_override("font_size", 22)

	for h in [menu.btn_fullscreen, menu.btn_mostrar_fps]:
		if is_instance_valid(h) and h.get_parent() == vbox_vid:
			vbox_vid.remove_child(h)
			(h as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(h as Control).custom_minimum_size = Vector2(0, 54)
			(h as Control).add_theme_font_size_override("font_size", 20)
			(h as Control).mouse_filter = Control.MOUSE_FILTER_PASS
			hbox_toggles.add_child(h)

	for h in [menu.btn_limite_fps, menu.btn_escala_render]:
		if is_instance_valid(h) and h.get_parent() == vbox_vid:
			vbox_vid.remove_child(h)
			(h as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(h as Control).custom_minimum_size = Vector2(0, 60)
			(h as Control).add_theme_font_size_override("font_size", 20)
			(h as Control).mouse_filter = Control.MOUSE_FILTER_PASS
			grid_vid.add_child(h)

	vbox_vid.add_child(scroll)
	if is_instance_valid(sep2):
		vbox_vid.move_child(scroll, sep2.get_index())

	var gfx = menu.get_node_or_null("/root/GraphicsConfigManager")
	if not is_instance_valid(gfx):
		return

	var estilo_ref: Button = menu.btn_escala_render as Button
	btn_perfil_grafico = _crear_boton_video_menu("BtnPerfilGrafico", gfx.obtener_texto_perfil(), estilo_ref, func(): gfx.alternar_perfil())
	grid_vid.add_child(btn_perfil_grafico)
	grid_vid.move_child(btn_perfil_grafico, 0)

	btn_sombras = _crear_boton_video_menu("BtnSombras", gfx.obtener_texto_sombras(), estilo_ref, func(): gfx.alternar_sombras())
	grid_vid.add_child(btn_sombras)

	btn_msaa = _crear_boton_video_menu("BtnMSAA", gfx.obtener_texto_msaa(), estilo_ref, func(): gfx.alternar_msaa())
	grid_vid.add_child(btn_msaa)

	btn_glow = _crear_boton_video_menu("BtnGlow", gfx.obtener_texto_glow(), estilo_ref, func(): gfx.alternar_glow())
	grid_vid.add_child(btn_glow)

	btn_densidad_pasto = _crear_boton_video_menu("BtnDensidadPasto", gfx.obtener_texto_densidad_pasto(), estilo_ref, func(): gfx.alternar_densidad_pasto())
	grid_vid.add_child(btn_densidad_pasto)

	btn_distancia_dibujado = _crear_boton_video_menu("BtnDistanciaDibujado", gfx.obtener_texto_distancia_dibujado(), estilo_ref, func(): gfx.alternar_distancia_dibujado())
	grid_vid.add_child(btn_distancia_dibujado)

	btn_particulas = _crear_boton_video_menu("BtnParticulas", gfx.obtener_texto_particulas(), estilo_ref, func(): gfx.alternar_calidad_particulas())
	grid_vid.add_child(btn_particulas)

	btn_vsync = _crear_boton_video_menu("BtnVSync", gfx.obtener_texto_vsync(), estilo_ref, func(): gfx.alternar_vsync())
	grid_vid.add_child(btn_vsync)

	if scroll.has_method("preparar_hijos_tactiles"):
		scroll.preparar_hijos_tactiles()
	_actualizar_textos_video()

func _redisenar_subpaneles_opciones_movil() -> void:
	# --- PanelAjustesControles ---
	var panel_ctrl := menu.get_node_or_null("PanelAjustesControles") as Panel
	var vbox_ctrl := menu.get_node_or_null("PanelAjustesControles/VBoxContainer") as VBoxContainer
	if is_instance_valid(panel_ctrl) and is_instance_valid(vbox_ctrl):
		_aplicar_layout_panel_movil(panel_ctrl)
		vbox_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox_ctrl.offset_left = 24
		vbox_ctrl.offset_top = 18
		vbox_ctrl.offset_right = -24
		vbox_ctrl.offset_bottom = -18
		vbox_ctrl.add_theme_constant_override("separation", 12)
		vbox_ctrl.alignment = BoxContainer.ALIGNMENT_BEGIN

		var tit_c := vbox_ctrl.get_node_or_null("Title") as Label
		var lbl_hud := vbox_ctrl.get_node_or_null("LabelTamanoHUD") as Label
		var lbl_joy := vbox_ctrl.get_node_or_null("LabelTamanoJoy") as Label
		var sep_c := vbox_ctrl.get_node_or_null("HSeparator")
		var btn_vol_c := menu.btn_volver_controles as Button

		if is_instance_valid(tit_c):
			tit_c.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			tit_c.add_theme_font_size_override("font_size", 36)

		var hbox_c := HBoxContainer.new()
		hbox_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hbox_c.add_theme_constant_override("separation", 24)
		vbox_ctrl.add_child(hbox_c)

		var col_c_izq := VBoxContainer.new()
		col_c_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_c_izq.alignment = BoxContainer.ALIGNMENT_CENTER
		col_c_izq.add_theme_constant_override("separation", 14)
		hbox_c.add_child(col_c_izq)

		for b in [menu.btn_mapear_control, menu.btn_ajustar_hud]:
			if is_instance_valid(b) and b.get_parent() == vbox_ctrl:
				vbox_ctrl.remove_child(b)
				(b as Button).custom_minimum_size = Vector2(0, 68)
				(b as Button).add_theme_font_size_override("font_size", 21)
				col_c_izq.add_child(b)

		var col_c_der := VBoxContainer.new()
		col_c_der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_c_der.alignment = BoxContainer.ALIGNMENT_CENTER
		col_c_der.add_theme_constant_override("separation", 14)
		hbox_c.add_child(col_c_der)

		for n in [lbl_hud, menu.slider_tamano_hud, lbl_joy, menu.slider_tamano_joy]:
			if is_instance_valid(n) and n.get_parent() == vbox_ctrl:
				vbox_ctrl.remove_child(n)
				if n is Label:
					(n as Label).add_theme_font_size_override("font_size", 20)
				elif n is Slider:
					(n as Control).custom_minimum_size = Vector2(0, 40)
				col_c_der.add_child(n)

		if is_instance_valid(sep_c):
			vbox_ctrl.move_child(hbox_c, sep_c.get_index())
		if is_instance_valid(btn_vol_c):
			btn_vol_c.custom_minimum_size = Vector2(0, 58)
			btn_vol_c.add_theme_font_size_override("font_size", 22)

	# --- PanelGrabacionShorts ---
	var panel_gs := menu.get_node_or_null("PanelGrabacionShorts") as Panel
	var vbox_gs := menu.get_node_or_null("PanelGrabacionShorts/VBoxContainer") as VBoxContainer
	if is_instance_valid(panel_gs) and is_instance_valid(vbox_gs):
		_aplicar_layout_panel_movil(panel_gs)
		vbox_gs.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox_gs.offset_left = 24
		vbox_gs.offset_top = 18
		vbox_gs.offset_right = -24
		vbox_gs.offset_bottom = -18
		vbox_gs.add_theme_constant_override("separation", 14)
		vbox_gs.alignment = BoxContainer.ALIGNMENT_BEGIN

		var tit_g := vbox_gs.get_node_or_null("Title") as Label
		var sub_g := vbox_gs.get_node_or_null("SubTitle") as Label
		var ayuda_g := vbox_gs.get_node_or_null("LabelAyudaOcultar") as Label
		if is_instance_valid(tit_g):
			tit_g.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			tit_g.add_theme_font_size_override("font_size", 36)
		if is_instance_valid(sub_g):
			sub_g.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			sub_g.add_theme_font_size_override("font_size", 19)
		for b in [menu.btn_guia_shorts, menu.btn_ocultar_controles]:
			if is_instance_valid(b):
				(b as Control).custom_minimum_size = Vector2(0, 58)
				(b as Control).add_theme_font_size_override("font_size", 21)
		if is_instance_valid(ayuda_g):
			ayuda_g.add_theme_font_size_override("font_size", 19)
			ayuda_g.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ayuda_g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if is_instance_valid(menu.btn_volver_grabacion):
			menu.btn_volver_grabacion.custom_minimum_size = Vector2(0, 58)
			menu.btn_volver_grabacion.add_theme_font_size_override("font_size", 22)

var _cat_botones_opc: Dictionary = {}
var _cat_secciones_opc: Dictionary = {}
var _categoria_activa_opc: String = "audio"

func _seleccionar_categoria_opciones(cat_id: String) -> void:
	if not _cat_secciones_opc.has(cat_id):
		return
	_categoria_activa_opc = cat_id
	for k in _cat_secciones_opc.keys():
		var sec: Control = _cat_secciones_opc[k] as Control
		if is_instance_valid(sec):
			sec.visible = (k == cat_id)
	for k in _cat_botones_opc.keys():
		var btn: Button = _cat_botones_opc[k] as Button
		if is_instance_valid(btn):
			if k == cat_id:
				EstiloMenuLimbo.aplicar_boton_primario_dorado(btn, 20)
			else:
				EstiloMenuLimbo.aplicar_boton_vidrio(btn, 20)
	if cat_id == "audio":
		_sincronizar_ui_audio_menu()
	elif cat_id == "video":
		_actualizar_textos_video()
	elif cat_id == "red":
		_cargar_opciones_red_en_ui()
		_actualizar_estado_red_opciones()

func _extraer_contenido_subpanel_opciones(panel: Panel, ocultar_volver_names: Array[String]) -> VBoxContainer:
	if not is_instance_valid(panel):
		return null
	var vbox_src: VBoxContainer = null
	for ch in panel.get_children():
		if ch is VBoxContainer:
			vbox_src = ch as VBoxContainer
			break
	if not is_instance_valid(vbox_src):
		return null
	panel.remove_child(vbox_src)
	panel.visible = false
	vbox_src.set_anchors_preset(Control.PRESET_TOP_LEFT)
	vbox_src.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_src.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox_src.offset_left = 0
	vbox_src.offset_top = 0
	vbox_src.offset_right = 0
	vbox_src.offset_bottom = 0
	for nom in ocultar_volver_names:
		var bv := vbox_src.find_child(nom, true, false) as Control
		if is_instance_valid(bv):
			bv.visible = false
	for ch2 in vbox_src.get_children():
		if ch2 is Button:
			var t := (ch2 as Button).text
			if "Volver a Opciones" in t:
				ch2.visible = false
	return vbox_src

func _redisenar_panel_opciones_movil() -> void:
	var panel_opc := menu.panel_opciones as Panel
	var vbox_opc := menu.get_node_or_null("PanelOpciones/VBoxContainer") as VBoxContainer
	if not is_instance_valid(panel_opc) or not is_instance_valid(vbox_opc):
		return

	_aplicar_layout_panel_movil(panel_opc)
	vbox_opc.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_opc.offset_left = 24
	vbox_opc.offset_top = 18
	vbox_opc.offset_right = -24
	vbox_opc.offset_bottom = -18
	vbox_opc.add_theme_constant_override("separation", 12)
	vbox_opc.alignment = BoxContainer.ALIGNMENT_BEGIN

	var tit_o := vbox_opc.get_node_or_null("Title") as Label
	lbl_volumen_opc = vbox_opc.get_node_or_null("LabelVolumen") as Label
	var sl_vol := menu.volume_slider as HSlider
	var btn_vib := menu.btn_vibracion as CheckButton
	var btn_ctrl := menu.btn_ajustes_controles as Button
	var btn_vid := menu.btn_ajustes_video as Button
	var btn_shorts := menu.btn_grabacion_shorts as Button
	var btn_logs := menu.btn_logs_eos as Button
	btn_volver_opciones = vbox_opc.get_node_or_null("BtnVolver") as Button

	var nodos_mover: Array = [
		tit_o, lbl_volumen_opc, sl_vol, btn_vib, btn_ctrl, btn_vid,
		btn_ajustes_audio, btn_ajustes_red, btn_shorts, btn_logs,
		chk_modo_desarrollador, btn_abrir_menu_dev, btn_volver_opciones,
		vbox_opc.get_node_or_null("HSeparatorCategorías"),
		vbox_opc.get_node_or_null("LabelCategorias"),
		vbox_opc.get_node_or_null("HSeparatorVolver")
	]
	for n in nodos_mover:
		if is_instance_valid(n) and n.get_parent() == vbox_opc:
			vbox_opc.remove_child(n)
	for extra in ["HSeparatorCategorías", "LabelCategorias", "HSeparatorVolver"]:
		for n in nodos_mover:
			if is_instance_valid(n) and n.name == extra:
				n.queue_free()
	# Ocultar controles rápidos legacy (ya viven en Sonido y Audio / Controles / Grabación)
	if is_instance_valid(lbl_volumen_opc):
		lbl_volumen_opc.visible = false
	if is_instance_valid(sl_vol):
		sl_vol.visible = false

	if is_instance_valid(tit_o):
		tit_o.text = "⚙️ Opciones"
		tit_o.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tit_o.add_theme_font_size_override("font_size", 36)
		vbox_opc.add_child(tit_o)

	vbox_opc.add_child(HSeparator.new())

	var hbox_cuerpo := HBoxContainer.new()
	hbox_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox_cuerpo.add_theme_constant_override("separation", 20)
	vbox_opc.add_child(hbox_cuerpo)

	# --- Columna Izquierda: Contenido de la categoría seleccionada ---
	var col_izq := VBoxContainer.new()
	col_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_izq.size_flags_stretch_ratio = 1.6
	col_izq.add_theme_constant_override("separation", 10)
	hbox_cuerpo.add_child(col_izq)

	_cat_secciones_opc.clear()
	_cat_botones_opc.clear()

	var sec_audio := _extraer_contenido_subpanel_opciones(panel_ajustes_audio, [])
	var sec_video := _extraer_contenido_subpanel_opciones(menu.panel_ajustes_video, ["BtnVolverVideo"])
	var sec_ctrl := _extraer_contenido_subpanel_opciones(menu.panel_ajustes_controles, ["BtnVolverControles"])
	var sec_red := _extraer_contenido_subpanel_opciones(panel_ajustes_red, [])
	var sec_shorts := _extraer_contenido_subpanel_opciones(menu.panel_grabacion_shorts, ["BtnVolverGrabacion"])
	var sec_dev := _extraer_contenido_subpanel_opciones(panel_desarrollador, [])

	if is_instance_valid(btn_vib) and is_instance_valid(sec_ctrl):
		btn_vib.custom_minimum_size = Vector2(0, 54)
		btn_vib.add_theme_font_size_override("font_size", 20)
		sec_ctrl.add_child(btn_vib)
	if is_instance_valid(chk_modo_desarrollador) and is_instance_valid(sec_shorts):
		chk_modo_desarrollador.custom_minimum_size = Vector2(0, 54)
		chk_modo_desarrollador.add_theme_font_size_override("font_size", 20)
		sec_shorts.add_child(chk_modo_desarrollador)

	var mapa_secciones := [
		["audio", sec_audio],
		["video", sec_video],
		["controles", sec_ctrl],
		["red", sec_red],
		["shorts", sec_shorts],
		["dev", sec_dev],
	]
	for pair in mapa_secciones:
		var cid: String = pair[0]
		var sec: VBoxContainer = pair[1]
		if is_instance_valid(sec):
			sec.visible = false
			col_izq.add_child(sec)
			_cat_secciones_opc[cid] = sec

	# --- Columna Derecha: Categorías en una sola columna más angosta ---
	var col_der := VBoxContainer.new()
	col_der.custom_minimum_size = Vector2(270, 0)
	col_der.size_flags_horizontal = Control.SIZE_FILL
	col_der.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_der.add_theme_constant_override("separation", 10)
	hbox_cuerpo.add_child(col_der)

	var lbl_cat := Label.new()
	lbl_cat.text = "Categorías"
	lbl_cat.add_theme_font_size_override("font_size", 21)
	lbl_cat.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	col_der.add_child(lbl_cat)

	var scroll_cat: ScrollContainer = ScrollTactilMobileScript.new()
	scroll_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_cat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_cat.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col_der.add_child(scroll_cat)

	var vbox_cat := VBoxContainer.new()
	vbox_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_cat.add_theme_constant_override("separation", 10)
	scroll_cat.add_child(vbox_cat)

	var defs_cat := [
		["audio", btn_ajustes_audio],
		["video", btn_vid],
		["controles", btn_ctrl],
		["red", btn_ajustes_red],
		["shorts", btn_shorts],
		["dev", btn_abrir_menu_dev],
	]
	for pair in defs_cat:
		var cid: String = pair[0]
		var b: Button = pair[1]
		if is_instance_valid(b):
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 56)
			b.add_theme_font_size_override("font_size", 19)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			var c_copy := cid
			b.pressed.connect(func(): _seleccionar_categoria_opciones(c_copy))
			vbox_cat.add_child(b)
			_cat_botones_opc[cid] = b

	if is_instance_valid(btn_logs):
		btn_logs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_logs.custom_minimum_size = Vector2(0, 56)
		btn_logs.add_theme_font_size_override("font_size", 19)
		btn_logs.mouse_filter = Control.MOUSE_FILTER_PASS
		vbox_cat.add_child(btn_logs)

	if scroll_cat.has_method("preparar_hijos_tactiles"):
		scroll_cat.preparar_hijos_tactiles()

	if is_instance_valid(btn_volver_opciones):
		btn_volver_opciones.text = "← Volver al Menú"
		btn_volver_opciones.custom_minimum_size = Vector2(0, 58)
		btn_volver_opciones.add_theme_font_size_override("font_size", 22)
		vbox_opc.add_child(btn_volver_opciones)

	_seleccionar_categoria_opciones("audio")
	_sincronizar_ui_audio_menu()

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
	var am = menu.get_node_or_null("/root/AudioManager")
	if is_instance_valid(am):
		config.set_value("audio", "master_volume", float(am.volumen_master))
	else:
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
	var am = menu.get_node_or_null("/root/AudioManager")
	if is_instance_valid(am):
		_sincronizar_ui_audio_menu()
	elif err == OK:
		var vol = config.get_value("audio", "master_volume", 0.85)
		if is_instance_valid(menu.volume_slider):
			menu.volume_slider.set_value_no_signal(vol)
		var bus_index = AudioServer.get_bus_index("Master")
		if bus_index != -1:
			AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(float(vol), 0.001)))
	else:
		if is_instance_valid(menu.volume_slider):
			menu.volume_slider.set_value_no_signal(0.85)
	if err == OK:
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
		chk_modo_desarrollador.add_theme_font_size_override("font_size", 17)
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
		btn_abrir_menu_dev.add_theme_font_size_override("font_size", 18)
		btn_abrir_menu_dev.pressed.connect(func():
			_seleccionar_categoria_opciones("dev")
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
	_aplicar_layout_panel_movil(panel_desarrollador)
	menu.add_child(panel_desarrollador)
	menu.panel_desarrollador = panel_desarrollador

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.offset_left = 24
	vbox.offset_top = 18
	vbox.offset_right = -24
	vbox.offset_bottom = -18
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	panel_desarrollador.add_child(vbox)

	var title := Label.new()
	title.text = "🛠️ Menú de Desarrollador"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 36)
	vbox.add_child(title)

	var subt := Label.new()
	subt.text = "Niveles de prueba y entornos sandbox"
	subt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subt.add_theme_font_size_override("font_size", 19)
	subt.add_theme_color_override("font_color", Color(0.75, 0.85, 0.98))
	vbox.add_child(subt)

	_btn_dev_personaje = Button.new()
	_btn_dev_personaje.text = "☀ Personaje inicial: Jugador Vivo"
	_btn_dev_personaje.custom_minimum_size = Vector2(0, 56)
	_btn_dev_personaje.add_theme_font_size_override("font_size", 20)
	_btn_dev_personaje.pressed.connect(func():
		_dev_personaje = "fantasma" if _dev_personaje == "jugador" else "jugador"
		_btn_dev_personaje.text = "☀ Personaje inicial: Jugador Vivo" if _dev_personaje == "jugador" else "🌙 Personaje inicial: Fantasma"
	)
	vbox.add_child(_btn_dev_personaje)

	var scroll: ScrollContainer = ScrollTactilMobileScript.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var grid_niveles := GridContainer.new()
	grid_niveles.columns = 2
	grid_niveles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_niveles.add_theme_constant_override("h_separation", 12)
	grid_niveles.add_theme_constant_override("v_separation", 16)
	scroll.add_child(grid_niveles)

	var base_idx := CatalogoNiveles.total_niveles_historia()
	for i in range(CatalogoNiveles.NIVELES_EXTRA.size()):
		var info := CatalogoNiveles.NIVELES_EXTRA[i]
		var btn_lvl := Button.new()
		btn_lvl.text = "🧪  " + str(info.get("titulo", info.get("id", "Prueba")))
		btn_lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_lvl.custom_minimum_size = Vector2(0, 60)
		btn_lvl.add_theme_font_size_override("font_size", 20)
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
		grid_niveles.add_child(btn_lvl)

	var btn_volver := Button.new()
	btn_volver.text = "← Volver a Opciones"
	btn_volver.custom_minimum_size = Vector2(0, 58)
	btn_volver.add_theme_font_size_override("font_size", 22)
	btn_volver.pressed.connect(func():
		menu.mostrar_panel(menu.panel_opciones)
	)
	vbox.add_child(btn_volver)
