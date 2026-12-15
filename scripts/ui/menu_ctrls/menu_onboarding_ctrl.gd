extends Node
class_name MenuOnboardingCtrl

signal onboarding_completado()

const OPCIONES_CFG_PATH: String = "user://opciones.cfg"
const SECTION_ONBOARDING: String = "onboarding"
const VERSION_ONBOARDING: int = 1
const PERM_RECORD_AUDIO: String = "android.permission.RECORD_AUDIO"
const PERM_READ_MEDIA_IMAGES: String = "android.permission.READ_MEDIA_IMAGES"
const PERM_WRITE_EXTERNAL: String = "android.permission.WRITE_EXTERNAL_STORAGE"
const PERM_READ_EXTERNAL: String = "android.permission.READ_EXTERNAL_STORAGE"

var menu: Control
var panel_onboarding: Panel = null

var _paso_actual: int = 0
var _voz_deseada: bool = true
var _permisos_solicitados_una_vez: bool = false
var _cola_permisos: Array[String] = []
var _solicitando_permisos: bool = false
var _avanzar_tras_permisos: bool = false

var _info_hw_recomendado: Dictionary = {}
var _perfil_seleccionado: int = 1
var _fps_seleccionado: int = 60

# Nodos UI
var _lbl_paso_1: Label
var _lbl_paso_2: Label
var _lbl_paso_3: Label
var _lbl_titulo_paso: Label
var _lbl_subtitulo_paso: Label

var _cont_paso_1: VBoxContainer
var _cont_paso_2: VBoxContainer
var _cont_paso_3: VBoxContainer

var _input_nombre: LineEdit
var _lbl_error_nombre: Label

var _btn_voz_activar: Button
var _btn_voz_desactivar: Button
var _lbl_perm_mic: Label
var _lbl_perm_galeria: Label
var _lbl_perm_estado: Label
var _btn_conceder_permisos: Button

var _lbl_hw_resumen: Label
var _botones_perfil: Dictionary = {} # int -> Button
var _botones_fps: Dictionary = {}    # int -> Button

var _btn_atras: Button
var _btn_siguiente: Button


static func esta_onboarding_completado(ruta_cfg: String = OPCIONES_CFG_PATH) -> bool:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(ruta_cfg)
	if err != OK:
		return false
	return bool(cfg.get_value(SECTION_ONBOARDING, "completado", false))


static func marcar_onboarding_completado(ruta_cfg: String = OPCIONES_CFG_PATH) -> void:
	var cfg := ConfigFile.new()
	var _err: Error = cfg.load(ruta_cfg)
	cfg.set_value(SECTION_ONBOARDING, "completado", true)
	cfg.set_value(SECTION_ONBOARDING, "version", VERSION_ONBOARDING)
	cfg.save(ruta_cfg)


static func reiniciar_onboarding(ruta_cfg: String = OPCIONES_CFG_PATH) -> void:
	var cfg := ConfigFile.new()
	var _err: Error = cfg.load(ruta_cfg)
	cfg.set_value(SECTION_ONBOARDING, "completado", false)
	cfg.save(ruta_cfg)


func debe_mostrarse() -> bool:
	return not esta_onboarding_completado()


func init(p_menu: Control) -> void:
	menu = p_menu
	_construir_ui()
	_conectar_senales_sistema()


func _construir_ui() -> void:
	if is_instance_valid(panel_onboarding):
		return

	panel_onboarding = Panel.new()
	panel_onboarding.name = "PanelOnboarding"
	panel_onboarding.visible = false
	panel_onboarding.set_anchors_preset(Control.PRESET_CENTER)
	panel_onboarding.anchor_left = 0.5
	panel_onboarding.anchor_top = 0.5
	panel_onboarding.anchor_right = 0.5
	panel_onboarding.anchor_bottom = 0.5
	panel_onboarding.offset_left = -390.0
	panel_onboarding.offset_top = -310.0
	panel_onboarding.offset_right = 390.0
	panel_onboarding.offset_bottom = 310.0
	panel_onboarding.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel_onboarding.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel_onboarding.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_submenu(28))
	panel_onboarding.set_meta("estilo_personalizado", true)
	menu.add_child(panel_onboarding)
	menu.panel_onboarding = panel_onboarding

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override(&"margin_left", 26)
	margin.add_theme_constant_override(&"margin_right", 26)
	margin.add_theme_constant_override(&"margin_top", 22)
	margin.add_theme_constant_override(&"margin_bottom", 22)
	panel_onboarding.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override(&"separation", 14)
	margin.add_child(root_vbox)

	# 1. Indicador de pasos superior
	var hbox_steps := HBoxContainer.new()
	hbox_steps.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_steps.add_theme_constant_override(&"separation", 18)
	root_vbox.add_child(hbox_steps)

	_lbl_paso_1 = _crear_badge_paso("1. Tu Nombre")
	_lbl_paso_2 = _crear_badge_paso("2. Voz y Permisos")
	_lbl_paso_3 = _crear_badge_paso("3. Gráficos")
	hbox_steps.add_child(_lbl_paso_1)
	hbox_steps.add_child(_lbl_paso_2)
	hbox_steps.add_child(_lbl_paso_3)

	_lbl_titulo_paso = Label.new()
	_lbl_titulo_paso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_titulo_paso.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	_lbl_titulo_paso.add_theme_font_size_override(&"font_size", 26)
	_lbl_titulo_paso.add_theme_color_override(&"font_color", Color(1.0, 0.94, 0.78, 1.0))
	_lbl_titulo_paso.set_meta("estilo_personalizado", true)
	root_vbox.add_child(_lbl_titulo_paso)

	_lbl_subtitulo_paso = Label.new()
	_lbl_subtitulo_paso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_subtitulo_paso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_subtitulo_paso.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
	_lbl_subtitulo_paso.add_theme_font_size_override(&"font_size", 14)
	_lbl_subtitulo_paso.add_theme_color_override(&"font_color", Color(0.82, 0.88, 0.98, 0.9))
	_lbl_subtitulo_paso.set_meta("estilo_personalizado", true)
	root_vbox.add_child(_lbl_subtitulo_paso)

	var sep_top := HSeparator.new()
	root_vbox.add_child(sep_top)

	# 2. Zona central con ScrollTactilMobile
	var scroll := ScrollTactilMobile.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	var body_vbox := VBoxContainer.new()
	body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_vbox.add_theme_constant_override(&"separation", 12)
	scroll.add_child(body_vbox)

	_construir_paso_1(body_vbox)
	_construir_paso_2(body_vbox)
	_construir_paso_3(body_vbox)
	scroll.preparar_hijos_tactiles()

	# 3. Pie de navegación fijo
	var sep_bot := HSeparator.new()
	root_vbox.add_child(sep_bot)

	var hbox_nav := HBoxContainer.new()
	hbox_nav.add_theme_constant_override(&"separation", 14)
	root_vbox.add_child(hbox_nav)

	_btn_atras = Button.new()
	_btn_atras.name = "BtnOnboardingAtras"
	_btn_atras.text = "← Atrás"
	_btn_atras.custom_minimum_size = Vector2(150, 48)
	EstiloMenuLimbo.aplicar_boton_vidrio(_btn_atras, 22)
	_btn_atras.pressed.connect(_on_atras_pressed)
	hbox_nav.add_child(_btn_atras)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox_nav.add_child(spacer)

	_btn_siguiente = Button.new()
	_btn_siguiente.name = "BtnOnboardingSiguiente"
	_btn_siguiente.text = "Siguiente →"
	_btn_siguiente.custom_minimum_size = Vector2(240, 50)
	EstiloMenuLimbo.aplicar_boton_primario_dorado(_btn_siguiente, 24)
	_btn_siguiente.pressed.connect(_on_siguiente_pressed)
	hbox_nav.add_child(_btn_siguiente)


func _crear_badge_paso(texto: String) -> Label:
	var lbl := Label.new()
	lbl.text = texto
	lbl.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl.add_theme_font_size_override(&"font_size", 13)
	lbl.set_meta("estilo_personalizado", true)
	return lbl


func _construir_paso_1(parent_vbox: VBoxContainer) -> void:
	_cont_paso_1 = VBoxContainer.new()
	_cont_paso_1.name = "PasoNombre"
	_cont_paso_1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cont_paso_1.add_theme_constant_override(&"separation", 14)
	parent_vbox.add_child(_cont_paso_1)

	var lbl_hint := Label.new()
	lbl_hint.text = "Este nombre aparecerá sobre tu personaje, en el lobby cooperativo y en las salas."
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_hint.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
	lbl_hint.add_theme_font_size_override(&"font_size", 15)
	lbl_hint.add_theme_color_override(&"font_color", Color(0.88, 0.92, 1.0, 0.95))
	lbl_hint.set_meta("estilo_personalizado", true)
	_cont_paso_1.add_child(lbl_hint)

	_input_nombre = LineEdit.new()
	_input_nombre.name = "InputNombreOnboarding"
	_input_nombre.placeholder_text = "Escribe tu nombre (ej. Alex)..."
	_input_nombre.max_length = 24
	_input_nombre.custom_minimum_size = Vector2(0, 52)
	EstiloMenuLimbo.aplicar_input_vidrio(_input_nombre)
	_input_nombre.text_submitted.connect(func(_txt: String): _on_siguiente_pressed())
	_input_nombre.text_changed.connect(func(_txt: String):
		if is_instance_valid(_lbl_error_nombre):
			_lbl_error_nombre.visible = false
	)
	_cont_paso_1.add_child(_input_nombre)

	_lbl_error_nombre = Label.new()
	_lbl_error_nombre.name = "LblErrorNombre"
	_lbl_error_nombre.text = "⚠️ Por favor escribe tu nombre para continuar."
	_lbl_error_nombre.visible = false
	_lbl_error_nombre.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_lbl_error_nombre.add_theme_font_size_override(&"font_size", 14)
	_lbl_error_nombre.add_theme_color_override(&"font_color", Color(1.0, 0.65, 0.55, 1.0))
	_lbl_error_nombre.set_meta("estilo_personalizado", true)
	_cont_paso_1.add_child(_lbl_error_nombre)


func _construir_paso_2(parent_vbox: VBoxContainer) -> void:
	_cont_paso_2 = VBoxContainer.new()
	_cont_paso_2.name = "PasoVozYPermisos"
	_cont_paso_2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cont_paso_2.add_theme_constant_override(&"separation", 12)
	parent_vbox.add_child(_cont_paso_2)

	var lbl_voz_sec := Label.new()
	lbl_voz_sec.text = "💬 Chat de Voz en Partidas Cooperativas"
	lbl_voz_sec.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_voz_sec.add_theme_font_size_override(&"font_size", 16)
	lbl_voz_sec.add_theme_color_override(&"font_color", Color(1.0, 0.94, 0.78, 1.0))
	lbl_voz_sec.set_meta("estilo_personalizado", true)
	_cont_paso_2.add_child(lbl_voz_sec)

	var hbox_voz := HBoxContainer.new()
	hbox_voz.add_theme_constant_override(&"separation", 12)
	_cont_paso_2.add_child(hbox_voz)

	_btn_voz_activar = Button.new()
	_btn_voz_activar.name = "BtnVozActivar"
	_btn_voz_activar.text = "🎙️ Activar Chat de Voz\n(Recomendado para Co-op)"
	_btn_voz_activar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_voz_activar.custom_minimum_size = Vector2(0, 66)
	_btn_voz_activar.pressed.connect(func(): _seleccionar_voz(true))
	hbox_voz.add_child(_btn_voz_activar)

	_btn_voz_desactivar = Button.new()
	_btn_voz_desactivar.name = "BtnVozDesactivar"
	_btn_voz_desactivar.text = "🔇 Mantener Desactivado\n(Solo chat de texto)"
	_btn_voz_desactivar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_voz_desactivar.custom_minimum_size = Vector2(0, 66)
	_btn_voz_desactivar.pressed.connect(func(): _seleccionar_voz(false))
	hbox_voz.add_child(_btn_voz_desactivar)

	var card_perm := PanelContainer.new()
	card_perm.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(18, 0.35))
	card_perm.set_meta("estilo_personalizado", true)
	_cont_paso_2.add_child(card_perm)

	var vbox_perm := VBoxContainer.new()
	vbox_perm.add_theme_constant_override(&"separation", 8)
	card_perm.add_child(vbox_perm)

	var lbl_perm_titulo := Label.new()
	lbl_perm_titulo.text = "🔐 Permisos del Dispositivo"
	lbl_perm_titulo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_perm_titulo.add_theme_font_size_override(&"font_size", 15)
	lbl_perm_titulo.add_theme_color_override(&"font_color", Color(0.85, 0.94, 1.0, 1.0))
	lbl_perm_titulo.set_meta("estilo_personalizado", true)
	vbox_perm.add_child(lbl_perm_titulo)

	_lbl_perm_mic = Label.new()
	_lbl_perm_mic.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_perm_mic.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
	_lbl_perm_mic.add_theme_font_size_override(&"font_size", 14)
	_lbl_perm_mic.set_meta("estilo_personalizado", true)
	vbox_perm.add_child(_lbl_perm_mic)

	_lbl_perm_galeria = Label.new()
	_lbl_perm_galeria.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_perm_galeria.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
	_lbl_perm_galeria.add_theme_font_size_override(&"font_size", 14)
	_lbl_perm_galeria.set_meta("estilo_personalizado", true)
	vbox_perm.add_child(_lbl_perm_galeria)

	_lbl_perm_estado = Label.new()
	_lbl_perm_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_perm_estado.visible = false
	_lbl_perm_estado.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_lbl_perm_estado.add_theme_font_size_override(&"font_size", 13)
	_lbl_perm_estado.add_theme_color_override(&"font_color", Color(0.75, 0.95, 1.0, 1.0))
	_lbl_perm_estado.set_meta("estilo_personalizado", true)
	vbox_perm.add_child(_lbl_perm_estado)

	_btn_conceder_permisos = Button.new()
	_btn_conceder_permisos.name = "BtnConcederPermisos"
	_btn_conceder_permisos.text = "🔓 Conceder Permisos Ahora"
	_btn_conceder_permisos.custom_minimum_size = Vector2(0, 46)
	EstiloMenuLimbo.aplicar_boton_vidrio(_btn_conceder_permisos, 20, Color(0.55, 0.85, 1.0, 0.75))
	_btn_conceder_permisos.pressed.connect(func(): _solicitar_permisos_pendientes(false))
	vbox_perm.add_child(_btn_conceder_permisos)


func _construir_paso_3(parent_vbox: VBoxContainer) -> void:
	_cont_paso_3 = VBoxContainer.new()
	_cont_paso_3.name = "PasoGraficos"
	_cont_paso_3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cont_paso_3.add_theme_constant_override(&"separation", 10)
	parent_vbox.add_child(_cont_paso_3)

	var card_hw := PanelContainer.new()
	card_hw.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(18, 0.38, Color(0.10, 0.16, 0.28), Color(0.55, 0.85, 1.0, 0.55)))
	card_hw.set_meta("estilo_personalizado", true)
	_cont_paso_3.add_child(card_hw)

	_lbl_hw_resumen = Label.new()
	_lbl_hw_resumen.name = "LblHardwareResumen"
	_lbl_hw_resumen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_hw_resumen.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
	_lbl_hw_resumen.add_theme_font_size_override(&"font_size", 14)
	_lbl_hw_resumen.add_theme_color_override(&"font_color", Color(0.88, 0.96, 1.0, 1.0))
	_lbl_hw_resumen.set_meta("estilo_personalizado", true)
	card_hw.add_child(_lbl_hw_resumen)

	var grid_perfiles := GridContainer.new()
	grid_perfiles.columns = 2
	grid_perfiles.add_theme_constant_override(&"h_separation", 10)
	grid_perfiles.add_theme_constant_override(&"v_separation", 10)
	_cont_paso_3.add_child(grid_perfiles)

	var defs_perfiles: Array[Dictionary] = [
		{"id": 0, "titulo": "⚡ Bajo", "desc": "Máx. FPS y batería · Escala 65%"},
		{"id": 1, "titulo": "⚖️ Medio", "desc": "Equilibrado · Escala 85% + Bloom"},
		{"id": 2, "titulo": "🎨 Alto", "desc": "Alta calidad · Escala 100% + Sombras"},
		{"id": 3, "titulo": "💎 Ultra", "desc": "Máximo detalle · Sombras Altas + MSAA"}
	]
	for info in defs_perfiles:
		var pid: int = int(info["id"])
		var btn := Button.new()
		btn.name = "BtnPerfilOnboarding_%d" % pid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 66)
		btn.set_meta("titulo_base", str(info["titulo"]))
		btn.set_meta("desc_base", str(info["desc"]))
		btn.pressed.connect(func(): _seleccionar_perfil_grafico(pid))
		grid_perfiles.add_child(btn)
		_botones_perfil[pid] = btn

	var lbl_fps := Label.new()
	lbl_fps.text = "⚡ Límite de FPS:"
	lbl_fps.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_fps.add_theme_font_size_override(&"font_size", 14)
	lbl_fps.set_meta("estilo_personalizado", true)
	_cont_paso_3.add_child(lbl_fps)

	var hbox_fps := HBoxContainer.new()
	hbox_fps.add_theme_constant_override(&"separation", 8)
	_cont_paso_3.add_child(hbox_fps)

	for fps_val in [30, 60, 90, 120, 0]:
		var btn_f := Button.new()
		btn_f.name = "BtnFpsOnboarding_%d" % fps_val
		btn_f.text = "Ilimitado" if fps_val == 0 else "%d FPS" % fps_val
		btn_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_f.custom_minimum_size = Vector2(0, 42)
		var f_cap: int = fps_val
		btn_f.pressed.connect(func(): _seleccionar_fps(f_cap))
		hbox_fps.add_child(btn_f)
		_botones_fps[fps_val] = btn_f


func _conectar_senales_sistema() -> void:
	if is_inside_tree() and get_tree() and get_tree().has_signal("on_request_permissions_result"):
		if not get_tree().on_request_permissions_result.is_connected(_on_android_permission_result):
			get_tree().on_request_permissions_result.connect(_on_android_permission_result)


func iniciar_recorrido() -> void:
	_paso_actual = 0
	_permisos_solicitados_una_vez = false
	_solicitando_permisos = false
	_avanzar_tras_permisos = false
	_cola_permisos.clear()

	# Pre-cargar nombre si ya fue personalizado antes
	var red_mgr := _obtener_red_manager()
	if is_instance_valid(_input_nombre):
		var nom_actual: String = str(red_mgr.nombre_jugador_local).strip_edges() if is_instance_valid(red_mgr) else ""
		if nom_actual.is_empty() or nom_actual.begins_with("Jugador_"):
			_input_nombre.text = ""
		else:
			_input_nombre.text = nom_actual

	# Estado inicial del chat de voz
	if is_instance_valid(red_mgr) and is_instance_valid(red_mgr.chat_voz):
		_voz_deseada = bool(red_mgr.chat_voz.voz_habilitada)
	else:
		_voz_deseada = true

	# Detectar mejor configuración gráfica del dispositivo
	var gfx := _obtener_gfx_manager()
	if is_instance_valid(gfx) and gfx.has_method("detectar_perfil_recomendado_dispositivo"):
		_info_hw_recomendado = gfx.detectar_perfil_recomendado_dispositivo()
		_perfil_seleccionado = int(_info_hw_recomendado.get("perfil", 1))
		_fps_seleccionado = int(_info_hw_recomendado.get("fps", 60))
	else:
		_info_hw_recomendado = {"perfil": 1, "fps": 60, "gpu": "Estándar", "ram_mb": 0, "razon": "Equilibrado"}
		_perfil_seleccionado = 1
		_fps_seleccionado = 60

	_mostrar_paso(0)


func _mostrar_paso(paso: int) -> void:
	_paso_actual = clampi(paso, 0, 2)
	_cont_paso_1.visible = (_paso_actual == 0)
	_cont_paso_2.visible = (_paso_actual == 1)
	_cont_paso_3.visible = (_paso_actual == 2)

	_btn_atras.visible = (_paso_actual > 0)
	_actualizar_badges_pasos()

	match _paso_actual:
		0:
			_lbl_titulo_paso.text = "¡Bienvenido a Proyecto Limbo!"
			_lbl_subtitulo_paso.text = "Antes de empezar tu aventura, dinos cómo te llamas."
			_btn_siguiente.text = "Siguiente →"
			if is_instance_valid(_input_nombre) and _input_nombre.is_visible_in_tree():
				_input_nombre.grab_focus()
		1:
			_lbl_titulo_paso.text = "Chat de Voz y Permisos"
			_lbl_subtitulo_paso.text = "Elige si deseas usar el chat de voz y concede los permisos para micrófono y capturas en galería."
			_btn_siguiente.text = "Siguiente →"
			_actualizar_ui_paso_2()
		2:
			_lbl_titulo_paso.text = "Configuración Gráfica"
			_lbl_subtitulo_paso.text = "Analizamos tu dispositivo y elegimos la mejor configuración. Puedes ajustarla si lo deseas."
			_btn_siguiente.text = "✓ ¡Comenzar a Jugar!"
			_aplicar_preview_grafica()
			_actualizar_ui_paso_3()


func _actualizar_badges_pasos() -> void:
	var badges: Array[Label] = [_lbl_paso_1, _lbl_paso_2, _lbl_paso_3]
	for i in range(badges.size()):
		var lbl: Label = badges[i]
		if not is_instance_valid(lbl):
			continue
		if i == _paso_actual:
			lbl.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.35, 1.0))
		elif i < _paso_actual:
			lbl.add_theme_color_override(&"font_color", Color(0.55, 0.98, 0.72, 1.0))
		else:
			lbl.add_theme_color_override(&"font_color", Color(0.65, 0.72, 0.85, 0.65))


func _seleccionar_voz(activar: bool) -> void:
	_voz_deseada = activar
	_actualizar_ui_paso_2()


func _actualizar_ui_paso_2() -> void:
	if _voz_deseada:
		EstiloMenuLimbo.aplicar_boton_primario_dorado(_btn_voz_activar, 18)
		EstiloMenuLimbo.aplicar_boton_vidrio(_btn_voz_desactivar, 18)
	else:
		EstiloMenuLimbo.aplicar_boton_vidrio(_btn_voz_activar, 18)
		EstiloMenuLimbo.aplicar_boton_primario_dorado(_btn_voz_desactivar, 18)

	if OS.get_name() != "Android":
		_lbl_perm_mic.text = "🎤 Micrófono: Disponible en escritorio"
		_lbl_perm_galeria.text = "🖼️ Galería / Imágenes: Guardado directo en Imágenes/ProyectoLimbo"
		_btn_conceder_permisos.visible = false
		_lbl_perm_estado.visible = true
		_lbl_perm_estado.text = "✅ No requiere permisos adicionales en PC."
		return

	var tiene_mic: bool = _tiene_permiso(PERM_RECORD_AUDIO)
	var tiene_gal: bool = _tiene_permiso_galeria_android()

	if _voz_deseada:
		_lbl_perm_mic.text = ("✅ Micrófono: Concedido" if tiene_mic else "⏳ Micrófono: Pendiente (requerido para Chat de Voz)")
	else:
		_lbl_perm_mic.text = "➖ Micrófono: Opcional (Chat de Voz desactivado)"

	_lbl_perm_galeria.text = ("✅ Galería / Fotos: Concedido" if tiene_gal else "⏳ Galería / Fotos: Pendiente (para guardar capturas del Modo Foto)")

	var faltantes: Array[String] = _obtener_permisos_pendientes()
	_btn_conceder_permisos.visible = not faltantes.is_empty()
	if faltantes.is_empty():
		_lbl_perm_estado.visible = true
		_lbl_perm_estado.text = "✅ Todos los permisos necesarios están concedidos."


func _obtener_sdk_android() -> int:
	if OS.get_name() != "Android":
		return 0
	if Engine.has_singleton("LimboGallery"):
		return int(Engine.get_singleton("LimboGallery").getAndroidSdkInt())
	return 33


func _tiene_permiso(perm: String) -> bool:
	if OS.get_name() != "Android":
		return true
	var granted: PackedStringArray = OS.get_granted_permissions()
	return perm in granted


func _tiene_permiso_galeria_android() -> bool:
	if OS.get_name() != "Android":
		return true
	var sdk_int: int = _obtener_sdk_android()
	if sdk_int >= 33:
		return _tiene_permiso(PERM_READ_MEDIA_IMAGES)
	return _tiene_permiso(PERM_WRITE_EXTERNAL)


func _obtener_permisos_pendientes() -> Array[String]:
	var pendientes: Array[String] = []
	if OS.get_name() != "Android":
		return pendientes
	var sdk_int: int = _obtener_sdk_android()
	if sdk_int >= 33:
		if not _tiene_permiso(PERM_READ_MEDIA_IMAGES):
			pendientes.append(PERM_READ_MEDIA_IMAGES)
	else:
		if not _tiene_permiso(PERM_WRITE_EXTERNAL):
			pendientes.append(PERM_WRITE_EXTERNAL)
		if not _tiene_permiso(PERM_READ_EXTERNAL):
			pendientes.append(PERM_READ_EXTERNAL)
	if _voz_deseada and not _tiene_permiso(PERM_RECORD_AUDIO):
		pendientes.append(PERM_RECORD_AUDIO)
	return pendientes


func _solicitar_permisos_pendientes(avanzar_al_terminar: bool) -> void:
	_permisos_solicitados_una_vez = true
	if OS.get_name() != "Android":
		if avanzar_al_terminar:
			_mostrar_paso(2)
		return

	_cola_permisos = _obtener_permisos_pendientes()
	if _cola_permisos.is_empty():
		_actualizar_ui_paso_2()
		if avanzar_al_terminar:
			_mostrar_paso(2)
		return

	_avanzar_tras_permisos = avanzar_al_terminar
	_solicitando_permisos = true
	_pedir_siguiente_permiso_en_cola()


func _pedir_siguiente_permiso_en_cola() -> void:
	while not _cola_permisos.is_empty():
		var sig: String = _cola_permisos[0]
		if _tiene_permiso(sig):
			_cola_permisos.remove_at(0)
		else:
			_lbl_perm_estado.visible = true
			_lbl_perm_estado.text = "⏳ Solicitando permiso del sistema..."
			OS.request_permission(sig)
			return

	_solicitando_permisos = false
	_actualizar_ui_paso_2()
	if _avanzar_tras_permisos:
		_avanzar_tras_permisos = false
		_mostrar_paso(2)


func _on_android_permission_result(permission: String, _granted: bool) -> void:
	if not _solicitando_permisos:
		return
	if not _cola_permisos.is_empty() and _cola_permisos[0] == permission:
		_cola_permisos.remove_at(0)
	_pedir_siguiente_permiso_en_cola()


func _seleccionar_perfil_grafico(perfil_id: int) -> void:
	_perfil_seleccionado = clampi(perfil_id, 0, 3)
	_aplicar_preview_grafica()
	_actualizar_ui_paso_3()


func _seleccionar_fps(fps_val: int) -> void:
	_fps_seleccionado = fps_val
	_aplicar_preview_grafica()
	_actualizar_ui_paso_3()


func _aplicar_preview_grafica() -> void:
	var gfx := _obtener_gfx_manager()
	if not is_instance_valid(gfx):
		return
	gfx.establecer_perfil(_perfil_seleccionado)
	gfx.establecer_limite_fps(_fps_seleccionado)


func _actualizar_ui_paso_3() -> void:
	var perfil_rec: int = int(_info_hw_recomendado.get("perfil", 1))
	var fps_rec: int = int(_info_hw_recomendado.get("fps", 60))
	var gpu_txt: String = str(_info_hw_recomendado.get("gpu", "GPU Estándar"))
	var ram_mb: int = int(_info_hw_recomendado.get("ram_mb", 0))
	var razon: String = str(_info_hw_recomendado.get("razon", ""))
	var ram_txt: String = ("%.1f GB RAM" % (float(ram_mb) / 1024.0)) if ram_mb > 0 else "RAM estándar"
	var nombres_perfil := ["Bajo", "Medio", "Alto", "Ultra"]
	var nombre_rec: String = nombres_perfil[clampi(perfil_rec, 0, 3)]

	if is_instance_valid(_lbl_hw_resumen):
		_lbl_hw_resumen.text = "✨ Mejor configuración detectada: %s · %d FPS\n%s (%s · %s)" % [
			nombre_rec.to_upper(), fps_rec, razon, gpu_txt, ram_txt
		]

	for pid in _botones_perfil.keys():
		var btn: Button = _botones_perfil[pid]
		var tit: String = str(btn.get_meta("titulo_base", ""))
		var desc: String = str(btn.get_meta("desc_base", ""))
		var es_rec: bool = (int(pid) == perfil_rec)
		if es_rec:
			tit += " ⭐ RECOMENDADO"
		btn.text = "%s\n%s" % [tit, desc]
		if int(pid) == _perfil_seleccionado:
			EstiloMenuLimbo.aplicar_boton_primario_dorado(btn, 18)
		else:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn, 18)

	for fps_val in _botones_fps.keys():
		var btn_f: Button = _botones_fps[fps_val]
		if int(fps_val) == _fps_seleccionado:
			EstiloMenuLimbo.aplicar_boton_primario_dorado(btn_f, 16)
		else:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn_f, 16)


func _on_atras_pressed() -> void:
	if _paso_actual > 0:
		_mostrar_paso(_paso_actual - 1)


func retroceder_paso_si_posible() -> bool:
	if _paso_actual > 0:
		_mostrar_paso(_paso_actual - 1)
		return true
	return false


func _on_siguiente_pressed() -> void:
	match _paso_actual:
		0:
			var nom: String = _input_nombre.text.strip_edges().left(24) if is_instance_valid(_input_nombre) else ""
			if nom.is_empty():
				if is_instance_valid(_lbl_error_nombre):
					_lbl_error_nombre.visible = true
				if is_instance_valid(_input_nombre):
					_input_nombre.grab_focus()
				return
			_guardar_nombre_jugador(nom)
			_mostrar_paso(1)
		1:
			_guardar_preferencia_voz()
			if OS.get_name() == "Android" and not _permisos_solicitados_una_vez and not _obtener_permisos_pendientes().is_empty():
				_solicitar_permisos_pendientes(true)
			else:
				_mostrar_paso(2)
		2:
			_finalizar_onboarding()


func _guardar_nombre_jugador(nom: String) -> void:
	var red_mgr := _obtener_red_manager()
	if is_instance_valid(red_mgr):
		red_mgr.nombre_jugador_local = nom
		red_mgr.guardar_config_red()


func _guardar_preferencia_voz() -> void:
	var red_mgr := _obtener_red_manager()
	if is_instance_valid(red_mgr) and is_instance_valid(red_mgr.chat_voz):
		red_mgr.chat_voz.establecer_voz_habilitada(_voz_deseada)


func _finalizar_onboarding() -> void:
	_guardar_preferencia_voz()
	var gfx := _obtener_gfx_manager()
	if is_instance_valid(gfx):
		gfx.establecer_perfil(_perfil_seleccionado)
		gfx.establecer_limite_fps(_fps_seleccionado)
		gfx.guardar_config()

	marcar_onboarding_completado()

	if is_instance_valid(menu) and is_instance_valid(menu.amigos_opciones_ctrl):
		if menu.amigos_opciones_ctrl.has_method("_sincronizar_ui_opciones"):
			menu.amigos_opciones_ctrl._sincronizar_ui_opciones()

	onboarding_completado.emit()
	if is_instance_valid(menu) and is_instance_valid(menu.panel_principal):
		menu.mostrar_panel(menu.panel_principal)


func _obtener_red_manager() -> Node:
	if is_instance_valid(menu) and menu.get_tree() and menu.get_tree().root:
		return menu.get_tree().root.get_node_or_null("RedManager")
	return null


func _obtener_gfx_manager() -> Node:
	if is_instance_valid(menu) and menu.get_tree() and menu.get_tree().root:
		return menu.get_tree().root.get_node_or_null("GraphicsConfigManager")
	return null
