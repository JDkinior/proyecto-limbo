extends Control

const ChatVozManagerScript = preload("res://scripts/core/chat_voz_manager.gd")
const ScrollTactilMobileScript = preload("res://scripts/ui/scroll_tactil_mobile.gd")

@onready var joystick = $Joystick_Virtual
@onready var icono_moneda = $HUD_Puntuacion/Contenedor_Puntuacion/Icono_Moneda
@onready var texto_puntuacion = $HUD_Puntuacion/Contenedor_Puntuacion/Texto_Puntuacion

var arrastre_camara : Vector2 = Vector2.ZERO
var _personaje_conectado: Node
var joystick_dedo : int = -1
var camara_dedo : int = -1
var dedos_en_botones : Dictionary = {}
var _ultimo_delta_arrastre : Vector2 = Vector2.ZERO
var intro_nivel_en_progreso: bool = false
var _transicion_hud_tween: Tween = null

# Colores temáticos modernos (tonos sutiles, luminosos, elegantes y equilibrados)
const COLOR_VIVO_ACCENT: Color = Color(1.0, 0.96, 0.82, 1.0)          # Crema amarillento luminoso
const COLOR_VIVO_JOY_BASE: Color = Color(0.98, 0.95, 0.88, 0.92)      # Base joystick crema suave
const COLOR_VIVO_JOY_THUMB: Color = Color(1.0, 0.97, 0.90, 0.96)     # Palanca joystick crema luminoso
const COLOR_VIVO_BTN_MOD: Color = Color(1.0, 0.97, 0.90, 0.96)       # Botón pausa / elementos vivo
const COLOR_VIVO_PANEL_BG: Color = Color(0.14, 0.12, 0.08, 0.52)     # Fondo panel vidrio cálido
const COLOR_VIVO_BORDER: Color = Color(0.98, 0.92, 0.72, 0.72)        # Borde panel vivo crema
const COLOR_VIVO_BORDER_HOVER: Color = Color(1.0, 0.96, 0.85, 0.95)

const COLOR_FANTASMA_ACCENT: Color = Color(0.60, 0.84, 1.0, 1.0)    # Azul cielo claro puro
const COLOR_FANTASMA_JOY_BASE: Color = Color(0.68, 0.86, 1.0, 0.92) # Base joystick azul claro
const COLOR_FANTASMA_JOY_THUMB: Color = Color(0.68, 0.86, 1.0, 0.95)# Palanca azul clara
const COLOR_FANTASMA_BTN_MOD: Color = Color(0.85, 0.93, 1.0, 0.96)  # Botón pausa / elementos fantasma
const COLOR_FANTASMA_PANEL_BG: Color = Color(0.06, 0.11, 0.20, 0.56)# Fondo panel vidrio azul noche
const COLOR_FANTASMA_BORDER: Color = Color(0.60, 0.86, 1.0, 0.72)   # Borde panel fantasma
const COLOR_FANTASMA_BORDER_HOVER: Color = Color(0.70, 0.90, 1.0, 0.95)

func _ready():
	add_to_group("ui_tactil")
	var es_fantasma_inicial = false
	if is_instance_valid(RedManager):
		if RedManager.has_method("es_reino_espiritual_activo"):
			es_fantasma_inicial = RedManager.es_reino_espiritual_activo()
		elif RedManager.es_un_jugador:
			es_fantasma_inicial = (RedManager.personaje_activo_solo == "fantasma")
	es_fantasma_ui = es_fantasma_inicial
	if es_fantasma_inicial:
		color_personaje_ui = COLOR_FANTASMA_ACCENT
	else:
		color_personaje_ui = COLOR_VIVO_ACCENT
		
	_inicializar_joystick()
	if has_node("HUD_Puntuacion"):
		$HUD_Puntuacion.visible = true
		$HUD_Puntuacion.modulate.a = 0.0
	_aplicar_estilo_textos_y_botones(self)
	_crear_indicador_ping()
	_crear_hud_chat_voz()
	_crear_hud_un_jugador()
	HudConfigManager.aplicar_a_hud(self)
	_inicializar_controles_opciones_hud()
	
	# Asegurar que botones flotantes de HUD nunca capturen el foco de mando o teclado
	var btn_pausa_init = get_node_or_null("HUD_Menu/Boton_Pausa") as Button
	if is_instance_valid(btn_pausa_init):
		btn_pausa_init.focus_mode = Control.FOCUS_NONE
	var btn_cam_init = get_node_or_null("HUD_Boton_Camara/Boton_Camara_Rapida") as Button
	if is_instance_valid(btn_cam_init):
		btn_cam_init.focus_mode = Control.FOCUS_NONE
	
	if is_instance_valid(CamaraConfigManager):
		if not CamaraConfigManager.ocultar_controles_cambiado.is_connected(_on_ocultar_controles_cambiado):
			CamaraConfigManager.ocultar_controles_cambiado.connect(_on_ocultar_controles_cambiado)
		if not CamaraConfigManager.escala_render_cambiada.is_connected(func(_v): _actualizar_texto_boton_escala_render()):
			CamaraConfigManager.escala_render_cambiada.connect(func(_v): _actualizar_texto_boton_escala_render())
		if not CamaraConfigManager.limite_fps_cambiado.is_connected(func(_v): _actualizar_texto_boton_limite_fps()):
			CamaraConfigManager.limite_fps_cambiado.connect(func(_v): _actualizar_texto_boton_limite_fps())
		if not CamaraConfigManager.distancia_camara_cambiada.is_connected(func(v): _actualizar_texto_slider_distancia(v)):
			CamaraConfigManager.distancia_camara_cambiada.connect(func(v): _actualizar_texto_slider_distancia(v))
		if not CamaraConfigManager.altura_camara_cambiada.is_connected(func(v): _actualizar_texto_slider_altura(v)):
			CamaraConfigManager.altura_camara_cambiada.connect(func(v): _actualizar_texto_slider_altura(v))
		if not CamaraConfigManager.camara_estatica_cambiada.is_connected(func(_v): _actualizar_texto_boton_camara_estatica()):
			CamaraConfigManager.camara_estatica_cambiada.connect(func(_v): _actualizar_texto_boton_camara_estatica())
		if not CamaraConfigManager.camara_libre_cambiada.is_connected(func(_v): _actualizar_texto_boton_camara_estatica()):
			CamaraConfigManager.camara_libre_cambiada.connect(func(_v): _actualizar_texto_boton_camara_estatica())
		if not CamaraConfigManager.ajustes_camara_revertidos.is_connected(_actualizar_ui_panel_camara_tomas):
			CamaraConfigManager.ajustes_camara_revertidos.connect(_actualizar_ui_panel_camara_tomas)
		if not CamaraConfigManager.boton_rapido_hud_cambiado.is_connected(func(_v): _actualizar_visibilidad_elementos_juego()):
			CamaraConfigManager.boton_rapido_hud_cambiado.connect(func(_v): _actualizar_visibilidad_elementos_juego())
		_actualizar_texto_boton_camara_estatica()
	
	var gfx = get_node_or_null("/root/GraphicsConfigManager")
	if is_instance_valid(gfx) and gfx.has_signal("configuracion_grafica_cambiada"):
		if not gfx.configuracion_grafica_cambiada.is_connected(_actualizar_textos_graficos_pausa):
			gfx.configuracion_grafica_cambiada.connect(_actualizar_textos_graficos_pausa)
	
	var gm = _obtener_gamepad_manager()
	if is_instance_valid(gm):
		if not gm.control_conectado_cambiado.is_connected(_on_control_conectado_cambiado):
			gm.control_conectado_cambiado.connect(_on_control_conectado_cambiado)
		if not gm.modo_control_cambiado.is_connected(_on_modo_control_cambiado):
			gm.modo_control_cambiado.connect(_on_modo_control_cambiado)
	
	# Comprobar si el nivel actual tiene intro de capítulo activa para iniciar oculto
	var nivel_propietario = get_parent() as NivelBase
	if not nivel_propietario and get_tree() and get_tree().current_scene is NivelBase:
		nivel_propietario = get_tree().current_scene as NivelBase
		
	if is_instance_valid(nivel_propietario) and nivel_propietario.mostrar_intro_capitulo:
		ocultar_para_intro_nivel()
	else:
		_actualizar_visibilidad_elementos_juego()

var label_ping: Label = null
@onready var boton_cambiar_personaje: TouchScreenButton = get_node_or_null("Area_Camara/Zona_Botones_Accion/Boton_Cambiar_Personaje")
var overlay_transicion: ColorRect = null
var _overlay_tween: Tween = null

func _crear_indicador_ping():
	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 100) # Debajo del hud de monedas
	
	label_ping = Label.new()
	label_ping.text = "Ping: -- ms"
	label_ping.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	label_ping.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label_ping.add_theme_font_size_override("font_size", 14)
	margin.add_child(label_ping)
	add_child(margin)
	
	if is_instance_valid(RedManager):
		if not RedManager.ping_actualizado.is_connected(_on_ping_actualizado):
			RedManager.ping_actualizado.connect(_on_ping_actualizado)
		if RedManager.has_signal("config_red_actualizada") and not RedManager.config_red_actualizada.is_connected(_actualizar_visibilidad_ping):
			RedManager.config_red_actualizada.connect(_actualizar_visibilidad_ping)
		if RedManager.has_signal("companero_desconectado") and not RedManager.companero_desconectado.is_connected(_on_companero_desconectado_hud):
			RedManager.companero_desconectado.connect(_on_companero_desconectado_hud)
		if RedManager.has_signal("companero_reconectado") and not RedManager.companero_reconectado.is_connected(_on_companero_reconectado_hud):
			RedManager.companero_reconectado.connect(_on_companero_reconectado_hud)
		# Inicializar con el valor actual si existe
		_actualizar_visibilidad_ping()
		_on_ping_actualizado(RedManager.current_ping_ms)

func _actualizar_visibilidad_ping() -> void:
	if not is_instance_valid(label_ping):
		return
	var es_offline := (multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	var es_solo := is_instance_valid(RedManager) and (RedManager.es_un_jugador or es_offline)
	var mostrar_cfg := (not is_instance_valid(RedManager)) or RedManager.mostrar_ping_hud
	label_ping.visible = (not es_solo) and mostrar_cfg

func _on_ping_actualizado(ms: int):
	if not is_instance_valid(label_ping): return
	_actualizar_visibilidad_ping()
	if not label_ping.visible:
		return
	if ms < 0:
		label_ping.text = "Ping: -- ms"
		label_ping.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	elif ms >= 999:
		label_ping.text = "Ping: Sin resp."
		label_ping.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	else:
		var ruta: String = ""
		if is_instance_valid(RedManager) and not str(RedManager.ruta_conexion_actual).is_empty():
			ruta = " · " + str(RedManager.ruta_conexion_actual)
		label_ping.text = "Ping: %d ms%s" % [ms, ruta]
		if ms < 80:
			label_ping.add_theme_color_override("font_color", Color(0.2, 1.0, 0.2))
		elif ms < 150:
			label_ping.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
		else:
			label_ping.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))

var _banner_red_label: Label = null

func _mostrar_banner_red(texto: String, color: Color, auto_ocultar: float = 0.0) -> void:
	if not is_instance_valid(_banner_red_label):
		_banner_red_label = Label.new()
		_banner_red_label.name = "BannerEstadoRed"
		_banner_red_label.anchor_left = 0.5
		_banner_red_label.anchor_right = 0.5
		_banner_red_label.anchor_top = 0.0
		_banner_red_label.offset_left = -260
		_banner_red_label.offset_right = 260
		_banner_red_label.offset_top = 14
		_banner_red_label.offset_bottom = 46
		_banner_red_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner_red_label.add_theme_font_size_override("font_size", 15)
		_banner_red_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_banner_red_label.add_theme_constant_override("outline_size", 6)
		add_child(_banner_red_label)
	_banner_red_label.text = texto
	_banner_red_label.add_theme_color_override("font_color", color)
	_banner_red_label.visible = true
	if auto_ocultar > 0.0 and is_inside_tree():
		get_tree().create_timer(auto_ocultar).timeout.connect(func():
			if is_instance_valid(_banner_red_label):
				_banner_red_label.visible = false
		)

func _on_companero_desconectado_hud(_peer_id: int, nombre: String) -> void:
	_mostrar_banner_red("⚠️ %s se desconectó. Esperando reconexión..." % nombre, Color(1.0, 0.78, 0.25), 0.0)

func _on_companero_reconectado_hud(_peer_id: int, nombre: String) -> void:
	_mostrar_banner_red("✅ %s se ha reconectado" % nombre, Color(0.35, 0.95, 0.55), 3.0)

func _crear_hud_un_jugador() -> void:
	var es_offline = (multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	var es_solo = is_instance_valid(RedManager) and (RedManager.es_un_jugador or es_offline)
	
	if not is_instance_valid(boton_cambiar_personaje):
		boton_cambiar_personaje = get_node_or_null("Area_Camara/Zona_Botones_Accion/Boton_Cambiar_Personaje")
		
	if is_instance_valid(boton_cambiar_personaje):
		boton_cambiar_personaje.visible = es_solo
		if not boton_cambiar_personaje.pressed.is_connected(_on_btn_cambiar_personaje_pressed):
			boton_cambiar_personaje.pressed.connect(_on_btn_cambiar_personaje_pressed)

	if not es_solo:
		return

	if not has_node("OverlayTransicion"):
		overlay_transicion = ColorRect.new()
		overlay_transicion.name = "OverlayTransicion"
		overlay_transicion.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay_transicion.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay_transicion.color = Color(1, 1, 1, 0)
		overlay_transicion.modulate.a = 0.0
		overlay_transicion.z_index = 20
		add_child(overlay_transicion)
	
	if not RedManager.personaje_solo_cambiado.is_connected(_on_personaje_solo_cambiado):
		RedManager.personaje_solo_cambiado.connect(_on_personaje_solo_cambiado)
	if not RedManager.transicion_camara_iniciada.is_connected(_on_transicion_camara_iniciada):
		RedManager.transicion_camara_iniciada.connect(_on_transicion_camara_iniciada)
	if RedManager.has_signal("vista_reino_modo_cambiado") and not RedManager.vista_reino_modo_cambiado.is_connected(_on_vista_reino_modo_cambiado):
		RedManager.vista_reino_modo_cambiado.connect(_on_vista_reino_modo_cambiado)
		
	_actualizar_boton_cambio(RedManager.personaje_activo_solo)

func _on_btn_cambiar_personaje_pressed() -> void:
	if is_instance_valid(RedManager) and RedManager.has_method("alternar_personaje_un_jugador"):
		if not RedManager.transicion_en_progreso:
			RedManager.alternar_personaje_un_jugador()

func _on_transicion_camara_iniciada(_origen: String, destino: String, duracion: float) -> void:
	_reproducir_destello_transicion(destino, duracion)
	var es_fant = (destino == "fantasma")
	configurar_estilo_personaje(es_fant, true, duracion)
	_actualizar_boton_cambio(destino)

func _reproducir_destello_transicion(destino: String, duracion: float) -> void:
	if not is_instance_valid(overlay_transicion):
		return
	if _overlay_tween and _overlay_tween.is_running():
		_overlay_tween.kill()

	var color_flash: Color = Color(0.25, 0.82, 1.0, 0.28) if destino == "fantasma" else Color(1.0, 0.86, 0.35, 0.24)
	overlay_transicion.color = color_flash
	overlay_transicion.modulate.a = 0.0

	var mitad_duracion: float = duracion * 0.45
	var resto_duracion: float = duracion - mitad_duracion

	_overlay_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_overlay_tween.tween_property(overlay_transicion, "modulate:a", 1.0, mitad_duracion)
	_overlay_tween.tween_property(overlay_transicion, "modulate:a", 0.0, resto_duracion)

func _on_personaje_solo_cambiado(nuevo_personaje: String) -> void:
	if nuevo_personaje == "fantasma":
		aplicar_estilo_fantasma()
	else:
		aplicar_estilo_jugador()
	_actualizar_boton_cambio(nuevo_personaje)

func _actualizar_boton_cambio(_personaje_activo: String) -> void:
	if not is_instance_valid(boton_cambiar_personaje):
		boton_cambiar_personaje = get_node_or_null("Area_Camara/Zona_Botones_Accion/Boton_Cambiar_Personaje")
	if is_instance_valid(boton_cambiar_personaje):
		boton_cambiar_personaje.queue_redraw()


const TEX_JOYSTICK_BASE = preload("res://assets/ui/controles/joystick_base.png")
const TEX_JOYSTICK_THUMB = preload("res://assets/ui/controles/joystick_thumb.png")
const RATIO_JOYSTICK_THUMB: float = 352.0 / 640.0

func _inicializar_joystick():
	if not joystick: return
	
	joystick.joystick_mode = 1 # JOYSTICK_DYNAMIC
	joystick.joystick_size = 200.0
	joystick.tip_size = joystick.joystick_size * RATIO_JOYSTICK_THUMB
	joystick.deadzone_ratio = 0.0
	joystick.clampzone_ratio = 1.0
	joystick.initial_offset_ratio = Vector2(0.3, 0.5)
	joystick.visibility_mode = 0 # VISIBILITY_ALWAYS
	
	joystick.action_left = &"mover_izquierda"
	joystick.action_right = &"mover_derecha"
	joystick.action_up = &"mover_adelante"
	joystick.action_down = &"mover_atras"
	
	_style_base = StyleBoxTexture.new()
	_style_base.texture = TEX_JOYSTICK_BASE
	
	_style_tip = StyleBoxTexture.new()
	_style_tip.texture = TEX_JOYSTICK_THUMB
	
	joystick.add_theme_stylebox_override(&"normal_joystick", _style_base)
	joystick.add_theme_stylebox_override(&"pressed_joystick", _style_base)
	joystick.add_theme_stylebox_override(&"normal_tip", _style_tip)
	joystick.add_theme_stylebox_override(&"pressed_tip", _style_tip)
	
	_actualizar_estilo_joystick(false)
	joystick.gui_input.connect(_on_joystick_gui_input)

var es_fantasma_ui: bool = false
var color_personaje_ui: Color = COLOR_VIVO_ACCENT
var _style_base: StyleBoxTexture = null
var _style_tip: StyleBoxTexture = null
var _joystick_tween: Tween = null

func obtener_color_ui() -> Color:
	return color_personaje_ui

func es_fantasma_actual() -> bool:
	return es_fantasma_ui

func configurar_estilo_personaje(es_fantasma: bool, con_transicion: bool = true, duracion: float = 0.45):
	es_fantasma_ui = es_fantasma
	color_personaje_ui = COLOR_FANTASMA_ACCENT if es_fantasma else COLOR_VIVO_ACCENT
	_actualizar_estilo_joystick(con_transicion, duracion)
	_redibujar_botones_accion()

func _actualizar_estilo_joystick(con_transicion: bool = true, duracion: float = 0.45):
	if not joystick or not _style_base or not _style_tip:
		return
	
	var es_fantasma = es_fantasma_ui
	var target_base = COLOR_FANTASMA_JOY_BASE if es_fantasma else COLOR_VIVO_JOY_BASE
	var target_tip = COLOR_FANTASMA_JOY_THUMB if es_fantasma else COLOR_VIVO_JOY_THUMB
	var target_btn_pausa = COLOR_FANTASMA_BTN_MOD if es_fantasma else COLOR_VIVO_BTN_MOD
	
	var btn_pausa = get_node_or_null("HUD_Menu/Boton_Pausa")
	
	if _joystick_tween and _joystick_tween.is_running():
		_joystick_tween.kill()
		
	if con_transicion:
		var t_trans = clampf(duracion * 0.75, 0.35, 1.2)
		_joystick_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_joystick_tween.tween_property(_style_base, "modulate_color", target_base, t_trans)
		_joystick_tween.tween_property(_style_tip, "modulate_color", target_tip, t_trans)
		if is_instance_valid(btn_pausa):
			_joystick_tween.tween_property(btn_pausa, "modulate", target_btn_pausa, t_trans)
	else:
		_style_base.modulate_color = target_base
		_style_tip.modulate_color = target_tip
		if is_instance_valid(btn_pausa):
			btn_pausa.modulate = target_btn_pausa
var _ultimo_tiempo_toque_camara : float = -10.0
var _ultima_pos_toque_camara : Vector2 = Vector2.ZERO
var _arrastre_acumulado_toque : float = 0.0
var _solicitud_centrado_camara : bool = false
const TIEMPO_DOBLE_TOQUE : float = 0.35
const DISTANCIA_MAX_DOBLE_TOQUE : float = 45.0

func _on_joystick_gui_input(event: InputEvent):
	if event is InputEventScreenTouch:
		if event.is_pressed():
			if joystick_dedo == -1:
				joystick_dedo = event.index
				if camara_dedo == event.index:
					camara_dedo = -1
		else:
			if joystick_dedo == event.index:
				joystick_dedo = -1
				Input.action_release("mover_izquierda")
				Input.action_release("mover_derecha")
				Input.action_release("mover_adelante")
				Input.action_release("mover_atras")
	elif event is InputEventScreenDrag:
		if joystick_dedo == -1:
			joystick_dedo = event.index

const PANELES_MENU_NOMBRES: Array[String] = [
	"Panel_Pausa",
	"Panel_Opciones",
	"Panel_Ajustes_Controles",
	"Panel_Ajustes_Video",
	"Panel_Ajustes_Audio",
	"Panel_Camara_Tomas"
]

func _algun_panel_menu_visible() -> bool:
	for nombre_panel in PANELES_MENU_NOMBRES:
		var panel := get_node_or_null(nombre_panel) as CanvasItem
		if is_instance_valid(panel) and panel.visible:
			return true
	return false

func esta_bloqueado_para_juego() -> bool:
	if intro_nivel_en_progreso:
		return true
	if not is_visible_in_tree():
		return true
	if _algun_panel_menu_visible():
		return true
	if has_node("AjusteHUD") or has_node("AjusteControl") or has_node("ModoFoto"):
		return true
	if is_instance_valid(_panel_chat_juego) and _panel_chat_juego.visible:
		return true
	return false

func _esta_sobre_joystick(pos: Vector2) -> bool:
	if not is_instance_valid(joystick) or not joystick.is_visible_in_tree():
		return false
	var rect_joy = joystick.get_global_rect()
	if rect_joy.size.x > 0 and rect_joy.size.y > 0:
		return rect_joy.has_point(pos)
	var screen_sz = get_viewport_rect().size
	return Rect2(0, screen_sz.y * 0.4, screen_sz.x * 0.5, screen_sz.y * 0.6).has_point(pos)

func _obtener_boton_en_pos(pos: Vector2) -> Node:
	# 1. Comprobar botón de pausa / menú superior
	var btn_pausa = get_node_or_null("HUD_Menu/Boton_Pausa")
	if is_instance_valid(btn_pausa) and btn_pausa.is_visible_in_tree():
		if btn_pausa.get_global_rect().has_point(pos):
			return btn_pausa

	var btn_cam_rapida = get_node_or_null("HUD_Boton_Camara/Boton_Camara_Rapida")
	if is_instance_valid(btn_cam_rapida) and btn_cam_rapida.is_visible_in_tree():
		if btn_cam_rapida.get_global_rect().has_point(pos):
			return btn_cam_rapida

	# 2. Comprobar botones táctiles de acción (Salto, Interactuar, Cambiar Personaje)
	var zona_botones = get_node_or_null("Area_Camara/Zona_Botones_Accion")
	if not is_instance_valid(zona_botones):
		zona_botones = find_child("Zona_Botones_Accion", true, false)

	if is_instance_valid(zona_botones) and zona_botones.is_visible_in_tree():
		var mejor_boton: Node = null
		var menor_dist: float = 1e9

		for hijo in zona_botones.get_children():
			if not hijo.is_visible_in_tree():
				continue
			if hijo is TouchScreenButton:
				var shape = hijo.shape
				if shape is CircleShape2D:
					var centro = hijo.global_position
					var radio = shape.radius * hijo.global_scale.x * 1.25 # Margen de contacto táctil
					var dist = pos.distance_to(centro)
					if dist <= radio and dist < menor_dist:
						menor_dist = dist
						mejor_boton = hijo
				elif shape is RectangleShape2D:
					var rect = Rect2(hijo.global_position - shape.size * 0.5 * hijo.global_scale, shape.size * hijo.global_scale)
					if rect.has_point(pos):
						var dist_c = pos.distance_to(hijo.global_position)
						if dist_c < menor_dist:
							menor_dist = dist_c
							mejor_boton = hijo
			elif hijo is Control:
				if hijo.get_global_rect().has_point(pos):
					var dist_c = pos.distance_to(hijo.global_position + hijo.size * 0.5)
					if dist_c < menor_dist:
						menor_dist = dist_c
						mejor_boton = hijo

		if mejor_boton != null:
			return mejor_boton

	return null

func _esta_sobre_boton(pos: Vector2) -> bool:
	return _obtener_boton_en_pos(pos) != null

func _ejecutar_accion_boton(boton: Node) -> void:
	if not is_instance_valid(boton) or not boton.is_visible_in_tree():
		return

	if boton is TouchScreenButton:
		var act = boton.action
		if act != "":
			Input.action_press(act)
			var ev_press = InputEventAction.new()
			ev_press.action = act
			ev_press.pressed = true
			Input.parse_input_event(ev_press)

			var timer = get_tree().create_timer(0.12)
			timer.timeout.connect(func():
				var ev_release = InputEventAction.new()
				ev_release.action = act
				ev_release.pressed = false
				Input.parse_input_event(ev_release)
				Input.action_release(act)
			)

		if boton.has_method("animar_pulsacion"):
			boton.animar_pulsacion()
		elif boton is CanvasItem:
			boton.queue_redraw()

		if boton == boton_cambiar_personaje:
			_on_btn_cambiar_personaje_pressed()

	elif boton is Button:
		if boton.name == "Boton_Pausa":
			_on_boton_pausa_pressed()
		elif boton.name == "Boton_Camara_Rapida":
			_on_boton_camara_rapida_pressed()
		else:
			boton.emit_signal("pressed")

func _input(event):
	if esta_bloqueado_para_juego():
		arrastre_camara = Vector2.ZERO
		camara_dedo = -1
		joystick_dedo = -1
		dedos_en_botones.clear()
		Input.action_release("mover_izquierda")
		Input.action_release("mover_derecha")
		Input.action_release("mover_adelante")
		Input.action_release("mover_atras")
		return

	var mitad_pantalla = get_viewport_rect().size.x * 0.5
	var tiempo_actual = Time.get_ticks_msec() / 1000.0

	if event is InputEventScreenTouch:
		if event.is_pressed():
			if _esta_sobre_hud_chat_voz(event.position):
				return
			# 1. Mitad izquierda: territorio exclusivo del Joystick / mano izquierda
			# La regla de movimiento de cámara NUNCA opera ni interviene aquí.
			if event.position.x < mitad_pantalla or _esta_sobre_joystick(event.position):
				if joystick_dedo == -1:
					joystick_dedo = event.index
				if camara_dedo == event.index:
					camara_dedo = -1
				return

			# 2. Mitad derecha: Toque inicial directo sobre un botón del HUD
			var boton = _obtener_boton_en_pos(event.position)
			if boton != null:
				dedos_en_botones[event.index] = boton
				_ultimo_tiempo_toque_camara = -10.0
				return

			# 3. Mitad derecha: Toque en área de cámara (movimiento y orientación con mano derecha)
			if camara_dedo == -1 and event.index != joystick_dedo:
				camara_dedo = event.index
				_arrastre_acumulado_toque = 0.0
				_ultimo_delta_arrastre = Vector2.ZERO

				var delta_tiempo = tiempo_actual - _ultimo_tiempo_toque_camara
				var dist = event.position.distance_to(_ultima_pos_toque_camara)

				if delta_tiempo <= TIEMPO_DOBLE_TOQUE and dist <= DISTANCIA_MAX_DOBLE_TOQUE:
					# Doble toque rápido detectado en zona libre de la cámara
					_solicitud_centrado_camara = true
					_ultimo_tiempo_toque_camara = -10.0
				else:
					_ultimo_tiempo_toque_camara = tiempo_actual
					_ultima_pos_toque_camara = event.position
		else:
			# Dedo levantado / pantalla soltada
			if event.index == joystick_dedo:
				joystick_dedo = -1
				Input.action_release("mover_izquierda")
				Input.action_release("mover_derecha")
				Input.action_release("mover_adelante")
				Input.action_release("mover_atras")
				return

			if event.index in dedos_en_botones:
				dedos_en_botones.erase(event.index)
				return

			if event.index == camara_dedo:
				camara_dedo = -1

				if _arrastre_acumulado_toque > 25.0:
					_ultimo_tiempo_toque_camara = -10.0

				_ultimo_delta_arrastre = Vector2.ZERO
				_arrastre_acumulado_toque = 0.0
				get_viewport().set_input_as_handled()
				return

	elif event is InputEventScreenDrag:
		var mitad_pantalla_drag = get_viewport_rect().size.x * 0.5

		# 1. Ignorar si proviene del dedo del joystick para no interferir en su control
		if event.index == joystick_dedo:
			return

		# 2. Ignorar si es un dedo presionando un botón directamente
		if event.index in dedos_en_botones:
			return

		# 3. Arrastre de cámara existente (dedo ya asignado en la mitad derecha)
		if event.index == camara_dedo:
			# El arrastre de cámara continúa suavemente sin interrupción incluso sobre botones
			arrastre_camara += event.relative
			_arrastre_acumulado_toque += event.relative.length()
			_ultimo_delta_arrastre = event.relative
			get_viewport().set_input_as_handled()
			return

		# 4. Asignación si camara_dedo no estaba activo, SOLO si ocurre en la mitad derecha y no sobre botones
		if camara_dedo == -1 and event.position.x >= mitad_pantalla_drag and not _esta_sobre_boton(event.position - event.relative):
			camara_dedo = event.index
			arrastre_camara += event.relative
			_arrastre_acumulado_toque += event.relative.length()
			_ultimo_delta_arrastre = event.relative
			get_viewport().set_input_as_handled()
			return

func consumir_arrastre() -> Vector2:
	var temp = arrastre_camara
	arrastre_camara = Vector2.ZERO
	return temp

func consumir_centrado_camara() -> bool:
	var temp = _solicitud_centrado_camara
	_solicitud_centrado_camara = false
	return temp

func configurar_personaje_local(personaje: Node):
	var callback = Callable(self, "actualizar_boton_aura")
	if is_instance_valid(_personaje_conectado) and _personaje_conectado.has_signal("aura_estado_actualizado"):
		if _personaje_conectado.aura_estado_actualizado.is_connected(callback):
			_personaje_conectado.aura_estado_actualizado.disconnect(callback)

	# Desconectar señales de score anteriores para evitar duplicados
	var callback_vivo = Callable(self, "_on_score_vivo_changed")
	var callback_fantasma = Callable(self, "_on_score_fantasma_changed")
	if is_instance_valid(ScoreManager):
		if ScoreManager.score_vivo_changed.is_connected(callback_vivo):
			ScoreManager.score_vivo_changed.disconnect(callback_vivo)
		if ScoreManager.score_fantasma_changed.is_connected(callback_fantasma):
			ScoreManager.score_fantasma_changed.disconnect(callback_fantasma)

	_personaje_conectado = personaje

	# Garantizar que las referencias del HUD estén resueltas si se llama antes del _ready() de esta escena
	if not is_instance_valid(icono_moneda):
		icono_moneda = get_node_or_null("HUD_Puntuacion/Contenedor_Puntuacion/Icono_Moneda")
	if not is_instance_valid(texto_puntuacion):
		texto_puntuacion = get_node_or_null("HUD_Puntuacion/Contenedor_Puntuacion/Texto_Puntuacion")

	var es_fantasma = false
	if is_instance_valid(personaje):
		es_fantasma = personaje.is_in_group("fantasmas") or personaje.name.to_lower().contains("fantasma") or personaje.has_node("HabilidadAura")

	if is_instance_valid(icono_moneda) and is_instance_valid(texto_puntuacion):
		var hud_puntuacion = get_node_or_null("HUD_Puntuacion")
		if hud_puntuacion:
			hud_puntuacion.visible = true
			hud_puntuacion.modulate.a = 0.0
			
		if es_fantasma:
			aplicar_estilo_fantasma()

			# Cargar textura de esmeralda y modular a verde/cyan espectral
			var tex_emerald = null
			if ResourceLoader.exists("res://assets/ui/iconos/moneda_esmeralda.png"):
				tex_emerald = load("res://assets/ui/iconos/moneda_esmeralda.png")
			elif ResourceLoader.exists("res://assets/modelos/provisional/RuinsGLB/Accessories/AncientCoinEmerald_AncientCoinEmerald_1_Color.png"):
				tex_emerald = load("res://assets/modelos/provisional/RuinsGLB/Accessories/AncientCoinEmerald_AncientCoinEmerald_1_Color.png")
			if tex_emerald:
				icono_moneda.texture = tex_emerald
			icono_moneda.self_modulate = Color(0.4, 1.0, 0.8) # Tinte espectral
			
			# Conectar señal de puntuación del fantasma
			if is_instance_valid(ScoreManager):
				ScoreManager.score_fantasma_changed.connect(callback_fantasma)
				_on_score_fantasma_changed(ScoreManager.score_fantasma)
				
			if not personaje.aura_estado_actualizado.is_connected(callback):
				personaje.aura_estado_actualizado.connect(callback)
				
			# Inicializar estado del botón de aura con el progreso actual
			if is_instance_valid(personaje.habilidad_aura):
				var aura = personaje.habilidad_aura
				var progreso = 1.0 if aura.cooldown_actual <= 0.0 else (1.0 - (aura.cooldown_actual / aura.tiempo_recarga))
				actualizar_boton_aura(aura.activa, progreso)
			else:
				actualizar_boton_aura(false, 1.0)
		else:
			aplicar_estilo_jugador()
			# Cargar textura de rubí y modular a rojo vida
			var tex_ruby = null
			if ResourceLoader.exists("res://assets/ui/iconos/moneda_rubi.png"):
				tex_ruby = load("res://assets/ui/iconos/moneda_rubi.png")
			elif ResourceLoader.exists("res://assets/modelos/provisional/RuinsGLB/Accessories/AncientCoinRuby_AncientGoldCoinRuby_1_Color.png"):
				tex_ruby = load("res://assets/modelos/provisional/RuinsGLB/Accessories/AncientCoinRuby_AncientGoldCoinRuby_1_Color.png")
			if tex_ruby:
				icono_moneda.texture = tex_ruby
			icono_moneda.self_modulate = Color(1.0, 0.4, 0.4) # Tinte rojo
			
			if is_instance_valid(ScoreManager):
				ScoreManager.score_vivo_changed.connect(callback_vivo)
				_on_score_vivo_changed(ScoreManager.score_vivo)
				
			if personaje.has_signal("estado_interaccion_actualizado"):
				var cb_vivo = Callable(self, "_on_vivo_interaccion_actualizado")
				if not personaje.estado_interaccion_actualizado.is_connected(cb_vivo):
					personaje.estado_interaccion_actualizado.connect(cb_vivo)
				if personaje.has_method("puede_interactuar"):
					actualizar_boton_vivo(personaje.puede_interactuar())
				else:
					actualizar_boton_vivo(false)
	else:
		if es_fantasma:
			aplicar_estilo_fantasma()
		else:
			aplicar_estilo_jugador()
			if personaje.has_signal("estado_interaccion_actualizado"):
				var cb_vivo = Callable(self, "_on_vivo_interaccion_actualizado")
				if not personaje.estado_interaccion_actualizado.is_connected(cb_vivo):
					personaje.estado_interaccion_actualizado.connect(cb_vivo)
				if personaje.has_method("puede_interactuar"):
					actualizar_boton_vivo(personaje.puede_interactuar())
				else:
					actualizar_boton_vivo(false)

	if is_instance_valid(RedManager) and RedManager.es_un_jugador:
		if not is_instance_valid(boton_cambiar_personaje):
			_crear_hud_un_jugador()
		var rol_str = "fantasma" if es_fantasma else "jugador"
		_actualizar_boton_cambio(rol_str)

var _hud_tween: Tween

func mostrar_hud_monedas_temporal(duracion_visible: float = 3.0, duracion_fade: float = 0.8) -> void:
	var hud_puntuacion = get_node_or_null("HUD_Puntuacion")
	if not is_instance_valid(hud_puntuacion):
		return
		
	hud_puntuacion.visible = true
	hud_puntuacion.pivot_offset = Vector2(0, hud_puntuacion.size.y / 2.0)
	
	if _hud_tween and _hud_tween.is_running():
		_hud_tween.kill()
		
	_hud_tween = create_tween()
	hud_puntuacion.modulate.a = 1.0
	hud_puntuacion.scale = Vector2(1.12, 1.12)
	_hud_tween.tween_property(hud_puntuacion, "scale", Vector2(1.0, 1.0), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hud_tween.tween_interval(duracion_visible)
	_hud_tween.tween_property(hud_puntuacion, "modulate:a", 0.0, duracion_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_score_vivo_changed(new_score: int) -> void:
	if is_instance_valid(texto_puntuacion):
		texto_puntuacion.text = "Esencias de Vida: %d" % new_score
		mostrar_hud_monedas_temporal()

func _on_score_fantasma_changed(new_score: int) -> void:
	if is_instance_valid(texto_puntuacion):
		texto_puntuacion.text = "Fragmentos Espectrales: %d" % new_score
		mostrar_hud_monedas_temporal()

func aplicar_estilo_jugador():
	configurar_estilo_personaje(false)
	_aplicar_estilo_textos_y_botones(self)
	
	if is_instance_valid(texto_puntuacion):
		texto_puntuacion.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.88, 1.0))
		texto_puntuacion.add_theme_color_override(&"font_outline_color", Color(0.18, 0.12, 0.04, 0.95))
		
	var btn_interact = get_node_or_null("Area_Camara/Zona_Botones_Accion/Boton_Interactuar")
	if btn_interact and btn_interact.has_method("actualizar_estado_habilidad"):
		btn_interact.actualizar_estado_habilidad(false, 1.0)
		
	_redibujar_botones_accion()

func aplicar_estilo_fantasma():
	configurar_estilo_personaje(true)
	_aplicar_estilo_textos_y_botones(self)
	
	if is_instance_valid(texto_puntuacion):
		texto_puntuacion.add_theme_color_override(&"font_color", Color(0.90, 0.96, 1.0, 1.0))
		texto_puntuacion.add_theme_color_override(&"font_outline_color", Color(0.04, 0.10, 0.18, 0.95))
		
	_redibujar_botones_accion()

func _redibujar_botones_accion():
	var zona = get_node_or_null("Area_Camara/Zona_Botones_Accion")
	if is_instance_valid(zona):
		for hijo in zona.get_children():
			if hijo is CanvasItem:
				hijo.queue_redraw()

func actualizar_boton_aura(activo: bool, progreso: float):
	var btn = get_node_or_null("Area_Camara/Zona_Botones_Accion/Boton_Interactuar")
	if btn and btn.has_method("actualizar_estado_habilidad"):
		btn.actualizar_estado_habilidad(activo, progreso)

func _on_vivo_interaccion_actualizado(puede_interactuar: bool):
	actualizar_boton_vivo(puede_interactuar)

func actualizar_boton_vivo(puede_interactuar: bool):
	var btn = get_node_or_null("Area_Camara/Zona_Botones_Accion/Boton_Interactuar")
	if btn and btn.has_method("actualizar_estado_habilidad_vivo"):
		btn.actualizar_estado_habilidad_vivo(puede_interactuar)

func _aplicar_estilo_textos_y_botones(nodo: Node):
	var es_fantasma = es_fantasma_ui
	if is_instance_valid(_personaje_conectado):
		es_fantasma = _personaje_conectado.is_in_group("fantasmas") or _personaje_conectado.name.to_lower().contains("fantasma") or _personaje_conectado.has_node("HabilidadAura")
	elif is_instance_valid(RedManager) and RedManager.es_un_jugador:
		es_fantasma = (RedManager.personaje_activo_solo == "fantasma")
	
	var color_borde = COLOR_FANTASMA_BORDER if es_fantasma else COLOR_VIVO_BORDER
	var color_borde_hover = COLOR_FANTASMA_BORDER_HOVER if es_fantasma else COLOR_VIVO_BORDER_HOVER
	
	_estilar_nodo_recursivo(nodo, color_borde, color_borde_hover, es_fantasma)

var _estilos_cacheados_listos: bool = false
var _style_empty_cache: StyleBoxEmpty = null

var _style_btn_norm_vivo: StyleBoxFlat = null
var _style_btn_hov_vivo: StyleBoxFlat = null
var _style_btn_press_vivo: StyleBoxFlat = null

var _style_btn_norm_fant: StyleBoxFlat = null
var _style_btn_hov_fant: StyleBoxFlat = null
var _style_btn_press_fant: StyleBoxFlat = null

var _style_panel_vivo: StyleBoxFlat = null
var _style_panel_fant: StyleBoxFlat = null

var _style_slider_bg_vivo: StyleBoxFlat = null
var _style_slider_bg_fant: StyleBoxFlat = null
var _style_slider_area_vivo: StyleBoxFlat = null
var _style_slider_area_fant: StyleBoxFlat = null

func _asegurar_estilos_cacheados() -> void:
	if _estilos_cacheados_listos:
		return
	_estilos_cacheados_listos = true
	_style_empty_cache = StyleBoxEmpty.new()

	# Botones Vivo (Vidrio esmerilado HUD)
	_style_btn_norm_vivo = StyleBoxFlat.new()
	_style_btn_norm_vivo.bg_color = Color(0.16, 0.14, 0.10, 0.44)
	_style_btn_norm_vivo.border_color = COLOR_VIVO_BORDER
	_style_btn_norm_vivo.set_border_width_all(2)
	_style_btn_norm_vivo.set_corner_radius_all(22)
	_style_btn_norm_vivo.content_margin_top = 8
	_style_btn_norm_vivo.content_margin_bottom = 8
	_style_btn_norm_vivo.content_margin_left = 18
	_style_btn_norm_vivo.content_margin_right = 18
	_style_btn_norm_vivo.shadow_color = Color(0.5, 0.35, 0.1, 0.20)
	_style_btn_norm_vivo.shadow_size = 8

	_style_btn_hov_vivo = _style_btn_norm_vivo.duplicate()
	_style_btn_hov_vivo.bg_color = Color(0.28, 0.24, 0.15, 0.68)
	_style_btn_hov_vivo.border_color = COLOR_VIVO_BORDER_HOVER

	_style_btn_press_vivo = _style_btn_norm_vivo.duplicate()
	_style_btn_press_vivo.bg_color = Color(0.08, 0.07, 0.04, 0.72)
	_style_btn_press_vivo.border_color = COLOR_VIVO_BORDER

	# Botones Fantasma (Vidrio esmerilado HUD)
	_style_btn_norm_fant = StyleBoxFlat.new()
	_style_btn_norm_fant.bg_color = Color(0.08, 0.14, 0.24, 0.46)
	_style_btn_norm_fant.border_color = COLOR_FANTASMA_BORDER
	_style_btn_norm_fant.set_border_width_all(2)
	_style_btn_norm_fant.set_corner_radius_all(22)
	_style_btn_norm_fant.content_margin_top = 8
	_style_btn_norm_fant.content_margin_bottom = 8
	_style_btn_norm_fant.content_margin_left = 18
	_style_btn_norm_fant.content_margin_right = 18
	_style_btn_norm_fant.shadow_color = Color(0.1, 0.6, 0.9, 0.22)
	_style_btn_norm_fant.shadow_size = 8

	_style_btn_hov_fant = _style_btn_norm_fant.duplicate()
	_style_btn_hov_fant.bg_color = Color(0.14, 0.28, 0.44, 0.70)
	_style_btn_hov_fant.border_color = COLOR_FANTASMA_BORDER_HOVER

	_style_btn_press_fant = _style_btn_norm_fant.duplicate()
	_style_btn_press_fant.bg_color = Color(0.04, 0.08, 0.16, 0.76)
	_style_btn_press_fant.border_color = COLOR_FANTASMA_BORDER

	# Paneles
	_style_panel_vivo = StyleBoxFlat.new()
	_style_panel_vivo.bg_color = COLOR_VIVO_PANEL_BG
	_style_panel_vivo.border_color = COLOR_VIVO_BORDER
	_style_panel_vivo.set_border_width_all(2)
	_style_panel_vivo.set_corner_radius_all(26)
	_style_panel_vivo.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	_style_panel_vivo.shadow_size = 22
	_style_panel_vivo.shadow_offset = Vector2(0, 6)

	_style_panel_fant = StyleBoxFlat.new()
	_style_panel_fant.bg_color = COLOR_FANTASMA_PANEL_BG
	_style_panel_fant.border_color = COLOR_FANTASMA_BORDER
	_style_panel_fant.set_border_width_all(2)
	_style_panel_fant.set_corner_radius_all(26)
	_style_panel_fant.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	_style_panel_fant.shadow_size = 22
	_style_panel_fant.shadow_offset = Vector2(0, 6)

	# Sliders
	_style_slider_bg_vivo = StyleBoxFlat.new()
	_style_slider_bg_vivo.bg_color = Color(0.18, 0.16, 0.12, 0.90)
	_style_slider_bg_vivo.border_color = Color(0.4, 0.35, 0.25, 0.6)
	_style_slider_bg_vivo.border_width_left = 1
	_style_slider_bg_vivo.border_width_top = 1
	_style_slider_bg_vivo.border_width_right = 1
	_style_slider_bg_vivo.border_width_bottom = 1
	_style_slider_bg_vivo.set_corner_radius_all(6)
	_style_slider_bg_vivo.content_margin_top = 6
	_style_slider_bg_vivo.content_margin_bottom = 6

	_style_slider_area_vivo = StyleBoxFlat.new()
	_style_slider_area_vivo.bg_color = COLOR_VIVO_BORDER
	_style_slider_area_vivo.set_corner_radius_all(6)
	_style_slider_area_vivo.content_margin_top = 6
	_style_slider_area_vivo.content_margin_bottom = 6

	_style_slider_bg_fant = StyleBoxFlat.new()
	_style_slider_bg_fant.bg_color = Color(0.12, 0.15, 0.22, 0.90)
	_style_slider_bg_fant.border_color = Color(0.3, 0.35, 0.45, 0.6)
	_style_slider_bg_fant.border_width_left = 1
	_style_slider_bg_fant.border_width_top = 1
	_style_slider_bg_fant.border_width_right = 1
	_style_slider_bg_fant.border_width_bottom = 1
	_style_slider_bg_fant.set_corner_radius_all(6)
	_style_slider_bg_fant.content_margin_top = 6
	_style_slider_bg_fant.content_margin_bottom = 6

	_style_slider_area_fant = StyleBoxFlat.new()
	_style_slider_area_fant.bg_color = COLOR_FANTASMA_BORDER
	_style_slider_area_fant.set_corner_radius_all(6)
	_style_slider_area_fant.content_margin_top = 6
	_style_slider_area_fant.content_margin_bottom = 6

func _estilar_nodo_recursivo(nodo: Node, color_borde: Color, color_borde_hover: Color, es_fantasma: bool = false):
	_asegurar_estilos_cacheados()

	if nodo.has_meta("estilo_personalizado"):
		return

	# Evitar procesar menús pausados u opciones si están ocultos durante el juego
	if nodo.name in PANELES_MENU_NOMBRES and (nodo is CanvasItem and not (nodo as CanvasItem).visible):
		return
		
	if nodo is Label:
		nodo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
		nodo.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0))
		nodo.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		nodo.add_theme_constant_override(&"outline_size", 8)
		nodo.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
		nodo.add_theme_constant_override(&"shadow_offset_x", 2)
		nodo.add_theme_constant_override(&"shadow_offset_y", 2)
		
	elif nodo is Button:
		if nodo.name == "Boton_Pausa":
			nodo.focus_mode = Control.FOCUS_NONE
			nodo.text = ""
			nodo.icon = preload("res://assets/ui/controles/boton_pausa.png")
			nodo.expand_icon = true
			nodo.custom_minimum_size = Vector2(110, 110)
			
			nodo.add_theme_stylebox_override(&"normal", _style_empty_cache)
			nodo.add_theme_stylebox_override(&"hover", _style_empty_cache)
			nodo.add_theme_stylebox_override(&"pressed", _style_empty_cache)
			nodo.add_theme_stylebox_override(&"focus", _style_empty_cache)
			
			nodo.modulate = COLOR_FANTASMA_BTN_MOD if es_fantasma else COLOR_VIVO_BTN_MOD
		elif nodo.name == "Boton_Camara_Rapida":
			nodo.focus_mode = Control.FOCUS_NONE
			nodo.material = null
			nodo.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0))
			nodo.add_theme_color_override(&"font_pressed_color", Color(0.9, 0.9, 0.9, 1.0))
			nodo.add_theme_color_override(&"font_hover_color", color_borde_hover)
			nodo.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
			nodo.add_theme_constant_override(&"outline_size", 6)
			nodo.add_theme_font_size_override(&"font_size", 28)
			
			var style_norm = _style_btn_norm_fant if es_fantasma else _style_btn_norm_vivo
			var style_hov = _style_btn_hov_fant if es_fantasma else _style_btn_hov_vivo
			var style_press = _style_btn_press_fant if es_fantasma else _style_btn_press_vivo
			
			nodo.add_theme_stylebox_override(&"normal", style_norm)
			nodo.add_theme_stylebox_override(&"hover", style_hov)
			nodo.add_theme_stylebox_override(&"pressed", style_press)
			nodo.add_theme_stylebox_override(&"focus", _style_empty_cache)
		else:
			nodo.material = null
			nodo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
			nodo.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0))
			nodo.add_theme_color_override(&"font_pressed_color", Color(0.9, 0.9, 0.9, 1.0))
			nodo.add_theme_color_override(&"font_hover_color", color_borde_hover)
			nodo.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
			nodo.add_theme_constant_override(&"outline_size", 6)
			
			if nodo.name in ["Boton_Personalizar_HUD", "Boton_Mapear_Control", "Boton_Ocultar_Controles", "Boton_Camara_Libre", "Boton_Camara_Estatica", "Boton_Vista_Reino", "Boton_Toggle_HUD_Rapido", "Boton_Revertir_Camara"]:
				nodo.add_theme_font_size_override(&"font_size", 19)
			elif nodo.name in ["Boton_Reiniciar", "Boton_Reiniciar_Nivel", "Boton_Modo_Foto"]:
				nodo.add_theme_font_size_override(&"font_size", 20)
			else:
				nodo.add_theme_font_size_override(&"font_size", 21)
			
			var style_norm = _style_btn_norm_fant if es_fantasma else _style_btn_norm_vivo
			var style_hov = _style_btn_hov_fant if es_fantasma else _style_btn_hov_vivo
			var style_press = _style_btn_press_fant if es_fantasma else _style_btn_press_vivo
			
			nodo.add_theme_stylebox_override(&"normal", style_norm)
			nodo.add_theme_stylebox_override(&"hover", style_hov)
			nodo.add_theme_stylebox_override(&"pressed", style_press)
			nodo.add_theme_stylebox_override(&"focus", style_hov)

	elif nodo is Panel and nodo.name in PANELES_MENU_NOMBRES:
		nodo.material = null
		var style_panel = _style_panel_fant if es_fantasma else _style_panel_vivo
		nodo.add_theme_stylebox_override(&"panel", style_panel)

	elif nodo is HSlider:
		nodo.custom_minimum_size.y = maxf(nodo.custom_minimum_size.y, 38.0)
		var style_slider_bg = _style_slider_bg_fant if es_fantasma else _style_slider_bg_vivo
		var style_slider_area = _style_slider_area_fant if es_fantasma else _style_slider_area_vivo
		
		nodo.add_theme_stylebox_override(&"slider", style_slider_bg)
		nodo.add_theme_stylebox_override(&"grabber_area", style_slider_area)
		nodo.add_theme_stylebox_override(&"grabber_area_highlight", style_slider_area)

	for hijo in nodo.get_children():
		_estilar_nodo_recursivo(hijo, color_borde, color_borde_hover, es_fantasma)



# --- Gestores de HUD: Menú de Pausa, Ajustes y Salida Segura ---

func _obtener_gamepad_manager() -> Node:
	if is_inside_tree() and get_tree() and get_tree().root:
		return get_tree().root.get_node_or_null("GamepadManager")
	return null

func ocultar_para_intro_nivel() -> void:
	intro_nivel_en_progreso = true
	visible = false
	modulate.a = 0.0
	
	if is_instance_valid(joystick):
		joystick.visible = false
		joystick.modulate.a = 0.0
	
	var zona = get_node_or_null("Area_Camara/Zona_Botones_Accion")
	if is_instance_valid(zona):
		zona.visible = false
		zona.modulate.a = 0.0
		
	var hud_menu = get_node_or_null("HUD_Menu")
	if is_instance_valid(hud_menu):
		hud_menu.visible = false
		hud_menu.modulate.a = 0.0
		
	var hud_puntuacion = get_node_or_null("HUD_Puntuacion")
	if is_instance_valid(hud_puntuacion):
		hud_puntuacion.visible = false
		hud_puntuacion.modulate.a = 0.0
		
	if is_instance_valid(label_ping) and is_instance_valid(label_ping.get_parent()):
		label_ping.get_parent().visible = false
		label_ping.get_parent().modulate.a = 0.0
	if is_instance_valid(_hud_chat_voz_botones):
		_hud_chat_voz_botones.visible = false
	if is_instance_valid(_feed_chat_hud):
		_feed_chat_hud.visible = false
	if is_instance_valid(_panel_chat_juego):
		_panel_chat_juego.visible = false

func aparecer_con_transicion() -> void:
	intro_nivel_en_progreso = false
	
	if _transicion_hud_tween and _transicion_hud_tween.is_running():
		_transicion_hud_tween.kill()
		
	visible = true
	modulate.a = 1.0
	
	var cfg = HudConfigManager.cargar_config()
	var opacidad_final: float = cfg.get("hud_opacidad", 1.0)
	
	var gm = _obtener_gamepad_manager()
	var ocultar_tactil = is_instance_valid(gm) and gm.debe_ocultar_hud_tactil()
	var ocultar_video = is_instance_valid(CamaraConfigManager) and CamaraConfigManager.esta_ocultar_controles_activo()
	
	# Asegurar siempre los valores de opacidad base en todos los nodos
	if is_instance_valid(joystick):
		joystick.modulate.a = opacidad_final
	var zona = get_node_or_null("Area_Camara/Zona_Botones_Accion")
	if is_instance_valid(zona):
		zona.modulate.a = opacidad_final
	var hud_menu = get_node_or_null("HUD_Menu")
	if is_instance_valid(hud_menu):
		hud_menu.modulate.a = 1.0
	if is_instance_valid(label_ping) and is_instance_valid(label_ping.get_parent()):
		label_ping.get_parent().modulate.a = 1.0
	
	var duracion: float = 0.5
	_transicion_hud_tween = create_tween().set_parallel(true)
	
	# 1. Transición del Joystick Virtual (se oculta si hay control o si está activo el modo video)
	if is_instance_valid(joystick) and not ocultar_tactil and not ocultar_video:
		joystick.visible = true
		joystick.modulate.a = 0.0
		
		var screen_sz = get_viewport_rect().size
		var target_j_x: float = cfg.get("joystick_pos_ratio_x", 0.15) * screen_sz.x
		var target_j_y: float = cfg.get("joystick_pos_ratio_y", 0.75) * screen_sz.y
		joystick.pivot_offset = Vector2(target_j_x, target_j_y - screen_sz.y * 0.5)
		joystick.scale = Vector2(0.72, 0.72)
		
		_transicion_hud_tween.tween_property(joystick, "modulate:a", opacidad_final, duracion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_transicion_hud_tween.tween_property(joystick, "scale", Vector2.ONE, duracion).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif is_instance_valid(joystick):
		joystick.visible = false
	
	# 2. Transición del Grupo de Botones de Acción (Salto, Interactuar, Cambiar)
	if is_instance_valid(zona) and not ocultar_tactil and not ocultar_video:
		zona.visible = true
		zona.modulate.a = 0.0
		var escala_final_zona: float = cfg.get("botones_accion_scale", 1.39)
		var vec_escala_final = Vector2(escala_final_zona, escala_final_zona)
		
		zona.pivot_offset = Vector2(20, 20)
		zona.scale = vec_escala_final * 0.70
		
		_transicion_hud_tween.tween_property(zona, "modulate:a", opacidad_final, duracion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_transicion_hud_tween.tween_property(zona, "scale", vec_escala_final, duracion).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif is_instance_valid(zona):
		zona.visible = false
	
	# 3. Transición del Botón de Pausa (HUD_Menu): SIEMPRE VISIBLE para poder abrir el menú
	if is_instance_valid(hud_menu):
		hud_menu.visible = true
		hud_menu.modulate.a = 0.0
		hud_menu.pivot_offset = hud_menu.size * 0.5 if hud_menu.size != Vector2.ZERO else Vector2(55, 55)
		hud_menu.scale = Vector2(0.70, 0.70)
		
		_transicion_hud_tween.tween_property(hud_menu, "modulate:a", 1.0, duracion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_transicion_hud_tween.tween_property(hud_menu, "scale", Vector2.ONE, duracion).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	# 4. Transición del Indicador de Ping
	if is_instance_valid(label_ping) and is_instance_valid(label_ping.get_parent()):
		var container_ping = label_ping.get_parent()
		if not ocultar_video:
			container_ping.visible = true
			container_ping.modulate.a = 0.0
			_transicion_hud_tween.tween_property(container_ping, "modulate:a", 1.0, duracion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			container_ping.visible = false
	
	# 5. El HUD de puntuación queda con alfa 0.0 para activarse con monedas (salvo si se oculta por video)
	var hud_puntuacion = get_node_or_null("HUD_Puntuacion")
	if is_instance_valid(hud_puntuacion):
		hud_puntuacion.visible = not ocultar_video
		hud_puntuacion.modulate.a = 0.0
	
	_transicion_hud_tween.chain().tween_callback(func():
		_actualizar_visibilidad_elementos_juego()
	)

func _actualizar_visibilidad_elementos_juego() -> void:
	var bloq = esta_bloqueado_para_juego()
	var en_editor = has_node("AjusteHUD") or has_node("AjusteControl") or has_node("ModoFoto")
	var gm = _obtener_gamepad_manager()
	var ocultar_por_control = is_instance_valid(gm) and gm.debe_ocultar_hud_tactil()
	var ocultar_por_modo_video = is_instance_valid(CamaraConfigManager) and CamaraConfigManager.esta_ocultar_controles_activo()
	
	var cfg = HudConfigManager.cargar_config()
	var opacidad_final: float = cfg.get("hud_opacidad", 1.0)
	
	var fondo_oscuro = get_node_or_null("Fondo_Oscuro")
	if is_instance_valid(fondo_oscuro):
		fondo_oscuro.visible = _algun_panel_menu_visible()
	
	visible = not intro_nivel_en_progreso
	modulate.a = 1.0
	
	var joy_visible = not bloq and not ocultar_por_control and not ocultar_por_modo_video
	if is_instance_valid(joystick):
		joystick.visible = joy_visible
		if joy_visible:
			joystick.modulate.a = opacidad_final
	
	var zona = get_node_or_null("Area_Camara/Zona_Botones_Accion")
	var zona_visible = not bloq and not en_editor and not ocultar_por_control and not ocultar_por_modo_video
	if is_instance_valid(zona):
		zona.visible = zona_visible
		if zona_visible:
			zona.modulate.a = opacidad_final
	
	var hud_puntuacion = get_node_or_null("HUD_Puntuacion")
	var hud_p_visible = not en_editor and not intro_nivel_en_progreso and not ocultar_por_modo_video
	if is_instance_valid(hud_puntuacion):
		hud_puntuacion.visible = hud_p_visible
	
	# El botón de pausa (HUD_Menu) permanece SIEMPRE visible durante la partida, incluso al ocultar controles.
	# Así el jugador puede pausar y activar o desactivar la opción en cualquier momento.
	var hud_menu = get_node_or_null("HUD_Menu")
	var menu_visible = not en_editor and not intro_nivel_en_progreso
	if is_instance_valid(hud_menu):
		hud_menu.visible = menu_visible
		if menu_visible:
			hud_menu.modulate.a = 1.0

	var hud_cam = get_node_or_null("HUD_Boton_Camara")
	if is_instance_valid(hud_cam):
		var mostrar_btn_cam = is_instance_valid(CamaraConfigManager) and CamaraConfigManager.esta_boton_rapido_hud_activo()
		hud_cam.visible = mostrar_btn_cam and not bloq and not intro_nivel_en_progreso
	
	var ping_visible = not intro_nivel_en_progreso and not ocultar_por_modo_video
	if is_instance_valid(label_ping) and is_instance_valid(label_ping.get_parent()):
		var container_ping = label_ping.get_parent()
		container_ping.visible = ping_visible
		if ping_visible:
			container_ping.modulate.a = 1.0

	var es_multi: bool = _es_modo_multijugador()
	var chat_abierto: bool = is_instance_valid(_panel_chat_juego) and _panel_chat_juego.visible
	var mostrar_chat_btns: bool = es_multi and not en_editor and not intro_nivel_en_progreso and not ocultar_por_modo_video and not _algun_panel_menu_visible()
	if is_instance_valid(_hud_chat_voz_botones):
		_hud_chat_voz_botones.visible = mostrar_chat_btns
	if is_instance_valid(_feed_chat_hud):
		var cv: Node = _obtener_chat_voz()
		var feed_cfg: bool = (not is_instance_valid(cv)) or bool(cv.get("chat_visible_hud"))
		if not (mostrar_chat_btns and not chat_abierto and feed_cfg and _feed_chat_tiene_contenido):
			_feed_chat_hud.visible = false

func _on_control_conectado_cambiado(conectado: bool, _device_id: int) -> void:
	if conectado:
		joystick_dedo = -1
		camara_dedo = -1
		dedos_en_botones.clear()
		Input.action_release("mover_izquierda")
		Input.action_release("mover_derecha")
		Input.action_release("mover_adelante")
		Input.action_release("mover_atras")
		print("[ControlesTactiles] Control conectado -> Inicialmente ocultando controles en pantalla.")
	else:
		print("[ControlesTactiles] Control desconectado -> Restaurando controles en pantalla.")
	_actualizar_visibilidad_elementos_juego()

func _on_modo_control_cambiado(activo: bool) -> void:
	if activo:
		joystick_dedo = -1
		camara_dedo = -1
		dedos_en_botones.clear()
		Input.action_release("mover_izquierda")
		Input.action_release("mover_derecha")
		Input.action_release("mover_adelante")
		Input.action_release("mover_atras")
	_actualizar_visibilidad_elementos_juego()

func _mostrar_panel_menu(panel_activo: String, foco_ruta: String = "") -> void:
	for nombre_panel in PANELES_MENU_NOMBRES:
		var panel := get_node_or_null(nombre_panel) as CanvasItem
		if is_instance_valid(panel):
			panel.visible = (nombre_panel == panel_activo)
	if not panel_activo.is_empty():
		var panel_obj := get_node_or_null(panel_activo)
		if is_instance_valid(panel_obj):
			_aplicar_estilo_textos_y_botones(panel_obj)
		var gm = _obtener_gamepad_manager()
		if not foco_ruta.is_empty() and is_instance_valid(gm) and gm.hay_control_conectado():
			var nodo_foco = get_node_or_null(foco_ruta)
			if is_instance_valid(nodo_foco) and nodo_foco is Control:
				(nodo_foco as Control).grab_focus()
	_actualizar_visibilidad_elementos_juego()

func _nodo_camara_tomas(nombre: String) -> Node:
	var panel_c = get_node_or_null("Panel_Camara_Tomas")
	if not is_instance_valid(panel_c):
		return null
	var directo = panel_c.get_node_or_null("VBoxContainer/ScrollContainer/VBoxContainer/" + nombre)
	if is_instance_valid(directo):
		return directo
	return panel_c.find_child(nombre, true, false)

func _unhandled_input(event: InputEvent) -> void:
	if has_node("ModoFoto"):
		return

	if is_instance_valid(_panel_chat_juego) and _panel_chat_juego.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pausa"):
			_cerrar_chat_juego()
			get_viewport().set_input_as_handled()
		return

	if _es_modo_multijugador() and not esta_bloqueado_para_juego():
		if event is InputEventKey and not event.echo:
			if event.pressed and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_Y):
				_abrir_chat_juego()
				get_viewport().set_input_as_handled()
				return
			elif event.keycode == KEY_V:
				var cv_ptt: Node = _obtener_chat_voz()
				if is_instance_valid(cv_ptt) and bool(cv_ptt.get("voz_habilitada")) and str(cv_ptt.get("voz_modo")) == "ptt":
					cv_ptt.set_ptt_activo(event.pressed)
					get_viewport().set_input_as_handled()
					return
		
	var panel_ac = get_node_or_null("Panel_Ajustes_Controles")
	var panel_c = get_node_or_null("Panel_Camara_Tomas")
	var panel_v = get_node_or_null("Panel_Ajustes_Video")
	var panel_a = get_node_or_null("Panel_Ajustes_Audio")
	var panel_o = get_node_or_null("Panel_Opciones")
	var panel_p = get_node_or_null("Panel_Pausa")
	var ajuste_ctrl = get_node_or_null("AjusteControl")
	var ajuste_hud = get_node_or_null("AjusteHUD")
	
	var algun_menu_abierto = is_instance_valid(ajuste_ctrl) or is_instance_valid(ajuste_hud) or _algun_panel_menu_visible()
	
	# Botón B (ui_cancel) para Volver / Cancelar cuando un menú o pausa está abierto
	if algun_menu_abierto and (event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)):
		if is_instance_valid(ajuste_ctrl):
			ajuste_ctrl.cerrar()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(ajuste_hud):
			ajuste_hud.queue_free()
			_mostrar_panel_menu("Panel_Ajustes_Controles", "Panel_Ajustes_Controles/VBoxContainer/Boton_Personalizar_HUD")
			_inicializar_controles_opciones_hud()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_c) and panel_c.visible:
			_on_boton_cerrar_camara_tomas_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_ac) and panel_ac.visible:
			_on_boton_cerrar_ajustes_controles_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_v) and panel_v.visible:
			_on_boton_cerrar_ajustes_video_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_a) and panel_a.visible:
			_on_boton_cerrar_ajustes_audio_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_o) and panel_o.visible:
			_on_boton_cerrar_opciones_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_p) and panel_p.visible:
			_on_boton_continuar_pressed()
			get_viewport().set_input_as_handled()
			return

	# Botón Start / Escape (acción "pausa") para alternar pausa
	if event.is_action_pressed("pausa"):
		if is_instance_valid(ajuste_ctrl):
			ajuste_ctrl.cerrar()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(ajuste_hud):
			ajuste_hud.queue_free()
			_mostrar_panel_menu("Panel_Ajustes_Controles", "Panel_Ajustes_Controles/VBoxContainer/Boton_Personalizar_HUD")
			_inicializar_controles_opciones_hud()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_c) and panel_c.visible:
			_on_boton_cerrar_camara_tomas_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_ac) and panel_ac.visible:
			_on_boton_cerrar_ajustes_controles_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_v) and panel_v.visible:
			_on_boton_cerrar_ajustes_video_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_a) and panel_a.visible:
			_on_boton_cerrar_ajustes_audio_pressed()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(panel_o) and panel_o.visible:
			_on_boton_cerrar_opciones_pressed()
			get_viewport().set_input_as_handled()
			return
			
		_on_boton_pausa_pressed()
		get_viewport().set_input_as_handled()

func _on_boton_pausa_pressed() -> void:
	var panel_p := get_node_or_null("Panel_Pausa") as CanvasItem
	if not is_instance_valid(panel_p):
		return
	var abrir: bool = not panel_p.visible
	if abrir:
		_mostrar_panel_menu("Panel_Pausa", "Panel_Pausa/VBoxContainer/Boton_Continuar")
	else:
		_mostrar_panel_menu("")
	print("[ControlesTactiles] Menú de Pausa alternado a: ", abrir)

func _on_boton_continuar_pressed() -> void:
	_mostrar_panel_menu("")

func _on_boton_reiniciar_pressed() -> void:
	var panel_p = get_node_or_null("Panel_Pausa")
	if panel_p:
		panel_p.visible = false
	_actualizar_visibilidad_elementos_juego()
	
	# Reiniciar ÚNICAMENTE al personaje activo actual (no a ambos personajes)
	var pj_activo: Node = null
	if is_instance_valid(_personaje_conectado) and _personaje_conectado.has_method("reaparecer"):
		pj_activo = _personaje_conectado
	else:
		var jugadores = get_tree().get_nodes_in_group("jugadores")
		if jugadores.is_empty():
			var escena = get_tree().current_scene
			if escena:
				var pj_vivo = escena.find_child("Jugador", true, false)
				if pj_vivo: jugadores.append(pj_vivo)
				var pj_fant = escena.find_child("Fantasma", true, false)
				if pj_fant: jugadores.append(pj_fant)
		for pj in jugadores:
			if pj.has_method("es_activo") and pj.es_activo():
				pj_activo = pj
				break
				
	if is_instance_valid(pj_activo) and pj_activo.has_method("reaparecer"):
		pj_activo.reaparecer()
		print("[ControlesTactiles] Solo el personaje activo (%s) fue reiniciado a su punto de control." % pj_activo.name)

func _on_boton_reiniciar_nivel_pressed() -> void:
	var panel_p = get_node_or_null("Panel_Pausa")
	if panel_p:
		panel_p.visible = false
	_actualizar_visibilidad_elementos_juego()
	
	print("[ControlesTactiles] Reiniciando nivel completo...")
	if is_instance_valid(RedManager) and RedManager.has_method("reintentar_nivel_actual"):
		RedManager.reintentar_nivel_actual()
	else:
		get_tree().reload_current_scene()

func _on_boton_modo_foto_pressed() -> void:
	var panel_p = get_node_or_null("Panel_Pausa")
	if panel_p:
		panel_p.visible = false
	_actualizar_visibilidad_elementos_juego()
	
	var escena_foto = load("res://scenes/ui/modo_foto.tscn")
	if escena_foto:
		var modo_foto = escena_foto.instantiate()
		modo_foto.name = "ModoFoto"
		add_child(modo_foto)
		_actualizar_visibilidad_elementos_juego()
		modo_foto.cerrado.connect(func():
			if is_instance_valid(panel_p):
				panel_p.visible = true
				var gm = _obtener_gamepad_manager()
				if is_instance_valid(gm) and gm.hay_control_conectado():
					var btn_foto = panel_p.get_node_or_null("VBoxContainer/Boton_Modo_Foto")
					if is_instance_valid(btn_foto):
						btn_foto.grab_focus()
			_actualizar_visibilidad_elementos_juego()
		)
	print("[ControlesTactiles] Modo Foto activado.")

func _on_boton_opciones_pressed() -> void:
	_actualizar_texto_boton_vibracion()
	_mostrar_panel_menu("Panel_Opciones", "Panel_Opciones/VBoxContainer/Boton_Ajustes_Controles")
	print("[ControlesTactiles] Entrando a Ajustes (Ocultando Pausa)")

func _on_boton_cerrar_opciones_pressed() -> void:
	_mostrar_panel_menu("Panel_Pausa", "Panel_Pausa/VBoxContainer/Boton_Opciones")
	print("[ControlesTactiles] Volviendo a Menú de Pausa (Ocultando Ajustes)")

func _on_boton_ajustes_controles_pressed() -> void:
	_inicializar_controles_opciones_hud()
	_mostrar_panel_menu("Panel_Ajustes_Controles", "Panel_Ajustes_Controles/VBoxContainer/Boton_Personalizar_HUD")
	print("[ControlesTactiles] Entrando a Controles y HUD")

func _on_boton_cerrar_ajustes_controles_pressed() -> void:
	_mostrar_panel_menu("Panel_Opciones", "Panel_Opciones/VBoxContainer/Boton_Ajustes_Controles")
	print("[ControlesTactiles] Volviendo de Controles y HUD a Ajustes")

var _btn_pausa_perfil_grafico: Button = null
var _btn_pausa_sombras: Button = null
var _btn_pausa_msaa: Button = null
var _btn_pausa_glow: Button = null
var _btn_pausa_densidad_pasto: Button = null
var _btn_pausa_distancia_dibujado: Button = null
var _btn_pausa_particulas: Button = null
var _btn_pausa_vsync: Button = null

func _inicializar_controles_opciones_hud() -> void:
	var slider_btn = get_node_or_null("Panel_Ajustes_Controles/VBoxContainer/Slider_Escala_Botones")
	var slider_joy = get_node_or_null("Panel_Ajustes_Controles/VBoxContainer/Slider_Escala_Joy")
	var cfg = HudConfigManager.cargar_config()
	
	if is_instance_valid(slider_btn):
		slider_btn.set_value_no_signal(cfg.get("botones_accion_scale", 1.39))
		if not slider_btn.value_changed.is_connected(_on_slider_escala_botones_changed):
			slider_btn.value_changed.connect(_on_slider_escala_botones_changed)
			
	if is_instance_valid(slider_joy):
		slider_joy.set_value_no_signal(cfg.get("joystick_scale", 1.0))
		if not slider_joy.value_changed.is_connected(_on_slider_escala_joy_changed):
			slider_joy.value_changed.connect(_on_slider_escala_joy_changed)
			
	_inicializar_ui_graficos_pausa()
	_inicializar_ui_audio_pausa()
	_actualizar_texto_boton_vibracion()
	_actualizar_texto_boton_fps()
	_actualizar_texto_boton_guia_shorts()
	_actualizar_texto_boton_ocultar_controles()
	_actualizar_texto_boton_escala_render()
	_actualizar_texto_boton_limite_fps()
	_actualizar_textos_graficos_pausa()

func _crear_boton_video_pausa(nombre: String, texto: String, estilo_ref: Button, accion: Callable) -> Button:
	var btn := Button.new()
	btn.name = nombre
	btn.text = texto
	btn.custom_minimum_size = Vector2(440, 46)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	if is_instance_valid(estilo_ref):
		for st in ["normal", "pressed", "hover", "disabled"]:
			var sb = estilo_ref.get_theme_stylebox(st)
			if sb != null:
				btn.add_theme_stylebox_override(st, sb)
	btn.pressed.connect(func():
		accion.call()
		_actualizar_textos_graficos_pausa()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()
	)
	return btn

func _inicializar_ui_graficos_pausa() -> void:
	var panel_v := get_node_or_null("Panel_Ajustes_Video") as Panel
	var vbox_v := get_node_or_null("Panel_Ajustes_Video/VBoxContainer") as VBoxContainer
	if not is_instance_valid(panel_v) or not is_instance_valid(vbox_v):
		return
	if vbox_v.has_node("ScrollVideo"):
		return

	panel_v.custom_minimum_size = Vector2(540, 540)
	panel_v.offset_left = -270.0
	panel_v.offset_right = 270.0
	panel_v.offset_top = -270.0
	panel_v.offset_bottom = 270.0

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

	var sep2 := vbox_v.get_node_or_null("HSeparator2")
	var btn_cerrar := vbox_v.get_node_or_null("Boton_Cerrar_Ajustes_Video")
	var estilo_ref := vbox_v.get_node_or_null("Boton_Escala_Render") as Button
	var hijos_a_mover: Array[Node] = []
	for h in vbox_v.get_children():
		if h.name == "Label_Titulo" or h.name == "HSeparator" or h == sep2 or h == btn_cerrar:
			continue
		hijos_a_mover.append(h)

	for h in hijos_a_mover:
		vbox_v.remove_child(h)
		if h is Control:
			(h as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		vbox_scroll.add_child(h)

	vbox_v.add_child(scroll)
	if is_instance_valid(sep2):
		vbox_v.move_child(scroll, sep2.get_index())

	var gfx = get_node_or_null("/root/GraphicsConfigManager")
	if not is_instance_valid(gfx):
		return

	_btn_pausa_perfil_grafico = _crear_boton_video_pausa("Boton_Perfil_Grafico", gfx.obtener_texto_perfil(), estilo_ref, func(): gfx.alternar_perfil())
	vbox_scroll.add_child(_btn_pausa_perfil_grafico)
	vbox_scroll.move_child(_btn_pausa_perfil_grafico, 0)

	var btn_lim_fps := vbox_scroll.get_node_or_null("Boton_Limite_FPS")
	if is_instance_valid(btn_lim_fps):
		vbox_scroll.move_child(btn_lim_fps, 1)
	var btn_esc := vbox_scroll.get_node_or_null("Boton_Escala_Render")
	if is_instance_valid(btn_esc):
		vbox_scroll.move_child(btn_esc, 2)
	var btn_fps := vbox_scroll.get_node_or_null("Boton_FPS")
	if is_instance_valid(btn_fps):
		vbox_scroll.move_child(btn_fps, 3)

	_btn_pausa_sombras = _crear_boton_video_pausa("Boton_Sombras", gfx.obtener_texto_sombras(), estilo_ref, func(): gfx.alternar_sombras())
	vbox_scroll.add_child(_btn_pausa_sombras)

	_btn_pausa_msaa = _crear_boton_video_pausa("Boton_MSAA", gfx.obtener_texto_msaa(), estilo_ref, func(): gfx.alternar_msaa())
	vbox_scroll.add_child(_btn_pausa_msaa)

	_btn_pausa_glow = _crear_boton_video_pausa("Boton_Glow", gfx.obtener_texto_glow(), estilo_ref, func(): gfx.alternar_glow())
	vbox_scroll.add_child(_btn_pausa_glow)

	_btn_pausa_densidad_pasto = _crear_boton_video_pausa("Boton_Densidad_Pasto", gfx.obtener_texto_densidad_pasto(), estilo_ref, func(): gfx.alternar_densidad_pasto())
	vbox_scroll.add_child(_btn_pausa_densidad_pasto)

	_btn_pausa_distancia_dibujado = _crear_boton_video_pausa("Boton_Distancia_Dibujado", gfx.obtener_texto_distancia_dibujado(), estilo_ref, func(): gfx.alternar_distancia_dibujado())
	vbox_scroll.add_child(_btn_pausa_distancia_dibujado)

	_btn_pausa_particulas = _crear_boton_video_pausa("Boton_Particulas", gfx.obtener_texto_particulas(), estilo_ref, func(): gfx.alternar_calidad_particulas())
	vbox_scroll.add_child(_btn_pausa_particulas)

	_btn_pausa_vsync = _crear_boton_video_pausa("Boton_VSync", gfx.obtener_texto_vsync(), estilo_ref, func(): gfx.alternar_vsync())
	vbox_scroll.add_child(_btn_pausa_vsync)

	if scroll.has_method("preparar_hijos_tactiles"):
		scroll.preparar_hijos_tactiles()

func _actualizar_textos_graficos_pausa() -> void:
	_actualizar_texto_boton_escala_render()
	_actualizar_texto_boton_limite_fps()
	var gfx = get_node_or_null("/root/GraphicsConfigManager")
	if not is_instance_valid(gfx):
		return
	if is_instance_valid(_btn_pausa_perfil_grafico):
		_btn_pausa_perfil_grafico.text = gfx.obtener_texto_perfil()
	if is_instance_valid(_btn_pausa_sombras):
		_btn_pausa_sombras.text = gfx.obtener_texto_sombras()
	if is_instance_valid(_btn_pausa_msaa):
		_btn_pausa_msaa.text = gfx.obtener_texto_msaa()
	if is_instance_valid(_btn_pausa_glow):
		_btn_pausa_glow.text = gfx.obtener_texto_glow()
	if is_instance_valid(_btn_pausa_densidad_pasto):
		_btn_pausa_densidad_pasto.text = gfx.obtener_texto_densidad_pasto()
	if is_instance_valid(_btn_pausa_distancia_dibujado):
		_btn_pausa_distancia_dibujado.text = gfx.obtener_texto_distancia_dibujado()
	if is_instance_valid(_btn_pausa_particulas):
		_btn_pausa_particulas.text = gfx.obtener_texto_particulas()
	if is_instance_valid(_btn_pausa_vsync):
		_btn_pausa_vsync.text = gfx.obtener_texto_vsync()

func _on_boton_ajustes_video_pressed() -> void:
	_actualizar_textos_graficos_pausa()
	_actualizar_texto_boton_fps()
	var ruta_foco := "Panel_Ajustes_Video/VBoxContainer/ScrollVideo/VBoxScroll/Boton_Perfil_Grafico"
	if not is_instance_valid(get_node_or_null(ruta_foco)):
		ruta_foco = "Panel_Ajustes_Video/VBoxContainer/Boton_Escala_Render"
	_mostrar_panel_menu("Panel_Ajustes_Video", ruta_foco)
	print("[ControlesTactiles] Entrando a Video y Rendimiento")

func _on_boton_cerrar_ajustes_video_pressed() -> void:
	_mostrar_panel_menu("Panel_Opciones", "Panel_Opciones/VBoxContainer/Boton_Ajustes_Video")
	print("[ControlesTactiles] Volviendo de Video y Rendimiento a Ajustes")

var _btn_pausa_audio_toggle: Button = null
var _lbl_pausa_audio_master: Label = null
var _slider_pausa_audio_master: HSlider = null
var _lbl_pausa_audio_sfx: Label = null
var _slider_pausa_audio_sfx: HSlider = null
var _lbl_pausa_audio_amb: Label = null
var _slider_pausa_audio_amb: HSlider = null

func _inicializar_ui_audio_pausa() -> void:
	if has_node("Panel_Ajustes_Audio"):
		_sincronizar_ui_audio_pausa()
		return

	var panel_opc := get_node_or_null("Panel_Opciones") as Panel
	var vbox_opc := get_node_or_null("Panel_Opciones/VBoxContainer") as VBoxContainer
	if is_instance_valid(panel_opc):
		panel_opc.custom_minimum_size = Vector2(520, 480)
		panel_opc.offset_top = -240.0
		panel_opc.offset_bottom = 240.0
	if is_instance_valid(vbox_opc) and not vbox_opc.has_node("Boton_Ajustes_Audio"):
		var btn_audio := Button.new()
		btn_audio.name = "Boton_Ajustes_Audio"
		btn_audio.text = "🔊 Sonido y Audio"
		btn_audio.custom_minimum_size = Vector2(420, 50)
		btn_audio.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_audio.pressed.connect(_on_boton_ajustes_audio_pressed)
		vbox_opc.add_child(btn_audio)
		var btn_vib := vbox_opc.get_node_or_null("Boton_Vibracion")
		if is_instance_valid(btn_vib):
			vbox_opc.move_child(btn_audio, btn_vib.get_index())

	var panel_a := Panel.new()
	panel_a.name = "Panel_Ajustes_Audio"
	panel_a.visible = false
	panel_a.custom_minimum_size = Vector2(540, 480)
	panel_a.anchor_left = 0.5
	panel_a.anchor_top = 0.5
	panel_a.anchor_right = 0.5
	panel_a.anchor_bottom = 0.5
	panel_a.offset_left = -270.0
	panel_a.offset_top = -240.0
	panel_a.offset_right = 270.0
	panel_a.offset_bottom = 240.0
	add_child(panel_a)

	var vbox_a := VBoxContainer.new()
	vbox_a.name = "VBoxContainer"
	vbox_a.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_a.offset_left = 32.0
	vbox_a.offset_top = 24.0
	vbox_a.offset_right = -32.0
	vbox_a.offset_bottom = -24.0
	vbox_a.add_theme_constant_override("separation", 12)
	vbox_a.alignment = BoxContainer.ALIGNMENT_CENTER
	panel_a.add_child(vbox_a)

	var lbl_tit := Label.new()
	lbl_tit.name = "Label_Titulo"
	lbl_tit.text = "🔊 Sonido y Audio"
	lbl_tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tit.add_theme_font_size_override(&"font_size", 28)
	vbox_a.add_child(lbl_tit)

	var sep1 := HSeparator.new()
	vbox_a.add_child(sep1)

	_btn_pausa_audio_toggle = Button.new()
	_btn_pausa_audio_toggle.name = "Boton_Sonido_Toggle"
	_btn_pausa_audio_toggle.text = "🔊 Sonido: Activado"
	_btn_pausa_audio_toggle.custom_minimum_size = Vector2(420, 48)
	_btn_pausa_audio_toggle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn_pausa_audio_toggle.pressed.connect(func():
		var am = get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_sfx_habilitado"):
			am.establecer_sfx_habilitado(not bool(am.sfx_habilitado))
	)
	vbox_a.add_child(_btn_pausa_audio_toggle)

	_lbl_pausa_audio_master = Label.new()
	_lbl_pausa_audio_master.text = "🎚️ Volumen General: 85%"
	_lbl_pausa_audio_master.add_theme_font_size_override(&"font_size", 18)
	vbox_a.add_child(_lbl_pausa_audio_master)

	_slider_pausa_audio_master = HSlider.new()
	_slider_pausa_audio_master.min_value = 0.0
	_slider_pausa_audio_master.max_value = 1.0
	_slider_pausa_audio_master.step = 0.05
	_slider_pausa_audio_master.value_changed.connect(func(val: float):
		var am = get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_volumen_master"):
			am.establecer_volumen_master(val)
	)
	vbox_a.add_child(_slider_pausa_audio_master)

	_lbl_pausa_audio_sfx = Label.new()
	_lbl_pausa_audio_sfx.text = "✨ Efectos (SFX): 72%"
	_lbl_pausa_audio_sfx.add_theme_font_size_override(&"font_size", 18)
	vbox_a.add_child(_lbl_pausa_audio_sfx)

	_slider_pausa_audio_sfx = HSlider.new()
	_slider_pausa_audio_sfx.min_value = 0.0
	_slider_pausa_audio_sfx.max_value = 1.0
	_slider_pausa_audio_sfx.step = 0.05
	_slider_pausa_audio_sfx.value_changed.connect(func(val: float):
		var am = get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_volumen_sfx"):
			am.establecer_volumen_sfx(val)
	)
	vbox_a.add_child(_slider_pausa_audio_sfx)

	_lbl_pausa_audio_amb = Label.new()
	_lbl_pausa_audio_amb.text = "🌿 Ambiente: 42%"
	_lbl_pausa_audio_amb.add_theme_font_size_override(&"font_size", 18)
	vbox_a.add_child(_lbl_pausa_audio_amb)

	_slider_pausa_audio_amb = HSlider.new()
	_slider_pausa_audio_amb.min_value = 0.0
	_slider_pausa_audio_amb.max_value = 1.0
	_slider_pausa_audio_amb.step = 0.05
	_slider_pausa_audio_amb.value_changed.connect(func(val: float):
		var am = get_node_or_null("/root/AudioManager")
		if is_instance_valid(am) and am.has_method("establecer_volumen_ambiente"):
			am.establecer_volumen_ambiente(val)
	)
	vbox_a.add_child(_slider_pausa_audio_amb)

	var sep2 := HSeparator.new()
	vbox_a.add_child(sep2)

	var btn_atras := Button.new()
	btn_atras.name = "Boton_Cerrar_Ajustes_Audio"
	btn_atras.text = "Atrás"
	btn_atras.custom_minimum_size = Vector2(240, 48)
	btn_atras.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_atras.pressed.connect(_on_boton_cerrar_ajustes_audio_pressed)
	vbox_a.add_child(btn_atras)

	var am_conn = get_node_or_null("/root/AudioManager")
	if is_instance_valid(am_conn) and am_conn.has_signal("volumenes_cambiados"):
		if not am_conn.volumenes_cambiados.is_connected(_sincronizar_ui_audio_pausa):
			am_conn.volumenes_cambiados.connect(_sincronizar_ui_audio_pausa)
	_sincronizar_ui_audio_pausa()

func _sincronizar_ui_audio_pausa() -> void:
	var am = get_node_or_null("/root/AudioManager")
	if not is_instance_valid(am):
		return
	var hab: bool = bool(am.sfx_habilitado)
	var v_master: float = float(am.volumen_master)
	var v_sfx: float = float(am.volumen_sfx)
	var v_amb: float = float(am.volumen_ambiente)
	if is_instance_valid(_btn_pausa_audio_toggle):
		_btn_pausa_audio_toggle.text = "🔊 Sonido: Activado" if hab else "🔇 Sonido: Desactivado"
	if is_instance_valid(_slider_pausa_audio_master):
		_slider_pausa_audio_master.set_value_no_signal(v_master)
	if is_instance_valid(_lbl_pausa_audio_master):
		_lbl_pausa_audio_master.text = "🎚️ Volumen General: %d%%" % int(round(v_master * 100.0))
	if is_instance_valid(_slider_pausa_audio_sfx):
		_slider_pausa_audio_sfx.set_value_no_signal(v_sfx)
	if is_instance_valid(_lbl_pausa_audio_sfx):
		_lbl_pausa_audio_sfx.text = "✨ Efectos (SFX): %d%%" % int(round(v_sfx * 100.0))
	if is_instance_valid(_slider_pausa_audio_amb):
		_slider_pausa_audio_amb.set_value_no_signal(v_amb)
	if is_instance_valid(_lbl_pausa_audio_amb):
		_lbl_pausa_audio_amb.text = "🌿 Ambiente: %d%%" % int(round(v_amb * 100.0))

func _on_boton_ajustes_audio_pressed() -> void:
	_inicializar_ui_audio_pausa()
	_sincronizar_ui_audio_pausa()
	_mostrar_panel_menu("Panel_Ajustes_Audio", "Panel_Ajustes_Audio/VBoxContainer/Boton_Sonido_Toggle")

func _on_boton_cerrar_ajustes_audio_pressed() -> void:
	_mostrar_panel_menu("Panel_Opciones", "Panel_Opciones/VBoxContainer/Boton_Ajustes_Audio")

func _on_boton_vibracion_pressed() -> void:
	if is_instance_valid(VibrationManager):
		var nuevo_estado = not VibrationManager.esta_habilitada()
		VibrationManager.establecer_habilitada(nuevo_estado)
		_actualizar_texto_boton_vibracion()
		if nuevo_estado:
			VibrationManager.vibrar(60, 0.5, 0.2, 0.12)

func _actualizar_texto_boton_vibracion() -> void:
	var btn_vib = get_node_or_null("Panel_Opciones/VBoxContainer/Boton_Vibracion")
	if is_instance_valid(btn_vib) and is_instance_valid(VibrationManager):
		var activa = VibrationManager.esta_habilitada()
		btn_vib.text = "📳 Vibración: Activada" if activa else "📳 Vibración: Desactivada"

func _on_boton_fps_pressed() -> void:
	var fps_node = get_node_or_null("/root/FPSCounter")
	if is_instance_valid(fps_node):
		fps_node.alternar()
		_actualizar_texto_boton_fps()

func _actualizar_texto_boton_fps() -> void:
	var btn_fps = get_node_or_null("Panel_Ajustes_Video/VBoxContainer/Boton_FPS")
	if not is_instance_valid(btn_fps):
		btn_fps = find_child("Boton_FPS", true, false)
	var fps_node = get_node_or_null("/root/FPSCounter")
	if is_instance_valid(btn_fps) and is_instance_valid(fps_node):
		var activa = fps_node.esta_activo()
		btn_fps.text = "📊 Mostrar FPS: Activado" if activa else "📊 Mostrar FPS: Desactivado"

func _on_boton_guia_shorts_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_guia()
		_actualizar_texto_boton_guia_shorts()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _actualizar_texto_boton_guia_shorts() -> void:
	var btn_guia = _nodo_camara_tomas("Boton_Guia_Shorts")
	if is_instance_valid(btn_guia) and is_instance_valid(CamaraConfigManager):
		var activo = CamaraConfigManager.esta_guia_activa()
		btn_guia.text = "📐 Guía Visual 9:16: Activada" if activo else "📐 Guía Visual 9:16: Desactivada"

func _on_boton_ocultar_controles_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_ocultar_controles()
		_actualizar_texto_boton_ocultar_controles()
		_actualizar_visibilidad_elementos_juego()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _on_ocultar_controles_cambiado(_activo: bool) -> void:
	_actualizar_texto_boton_ocultar_controles()
	_actualizar_visibilidad_elementos_juego()

func _actualizar_texto_boton_ocultar_controles() -> void:
	var btn_ocultar = _nodo_camara_tomas("Boton_Ocultar_Controles")
	if is_instance_valid(btn_ocultar) and is_instance_valid(CamaraConfigManager):
		var activo = CamaraConfigManager.esta_ocultar_controles_activo()
		btn_ocultar.text = "👁️ Ocultar Controles (Excepto Pausa): Activado" if activo else "👁️ Ocultar Controles (Excepto Pausa): Desactivado"

func _on_boton_escala_render_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_escala_render()
		_actualizar_texto_boton_escala_render()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _actualizar_texto_boton_escala_render() -> void:
	var btn_escala = get_node_or_null("Panel_Ajustes_Video/VBoxContainer/Boton_Escala_Render")
	if not is_instance_valid(btn_escala):
		btn_escala = find_child("Boton_Escala_Render", true, false)
	if is_instance_valid(btn_escala) and is_instance_valid(CamaraConfigManager):
		btn_escala.text = CamaraConfigManager.obtener_texto_escala_render()

func _on_boton_limite_fps_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_limite_fps()
		_actualizar_texto_boton_limite_fps()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _actualizar_texto_boton_limite_fps() -> void:
	var btn_fps = get_node_or_null("Panel_Ajustes_Video/VBoxContainer/Boton_Limite_FPS")
	if not is_instance_valid(btn_fps):
		btn_fps = find_child("Boton_Limite_FPS", true, false)
	if is_instance_valid(btn_fps) and is_instance_valid(CamaraConfigManager):
		btn_fps.text = CamaraConfigManager.obtener_texto_limite_fps()

func _on_slider_escala_botones_changed(val: float) -> void:
	var cfg = HudConfigManager.cargar_config()
	cfg["botones_accion_scale"] = val
	HudConfigManager.guardar_config(cfg)
	HudConfigManager.aplicar_a_hud(self, cfg)

func _on_slider_escala_joy_changed(val: float) -> void:
	var cfg = HudConfigManager.cargar_config()
	cfg["joystick_scale"] = val
	HudConfigManager.guardar_config(cfg)
	HudConfigManager.aplicar_a_hud(self, cfg)

func _on_boton_personalizar_hud_pressed() -> void:
	_mostrar_panel_menu("")
	var escena_editor = load("res://scenes/ui/ajuste_hud.tscn")
	if escena_editor:
		var editor = escena_editor.instantiate()
		add_child(editor)
		_actualizar_visibilidad_elementos_juego()
		editor.guardado.connect(func(nueva_cfg):
			HudConfigManager.aplicar_a_hud(self, nueva_cfg)
		)
		editor.cerrado.connect(func():
			_inicializar_controles_opciones_hud()
			HudConfigManager.aplicar_a_hud(self)
			_mostrar_panel_menu("Panel_Ajustes_Controles", "Panel_Ajustes_Controles/VBoxContainer/Boton_Personalizar_HUD")
		)

func _on_boton_mapear_control_pressed() -> void:
	_mostrar_panel_menu("")
	var escena_ctrl = load("res://scenes/ui/ajuste_control.tscn")
	if escena_ctrl:
		var ctrl_modal = escena_ctrl.instantiate()
		add_child(ctrl_modal)
		_actualizar_visibilidad_elementos_juego()
		ctrl_modal.cerrado.connect(func():
			_mostrar_panel_menu("Panel_Ajustes_Controles", "Panel_Ajustes_Controles/VBoxContainer/Boton_Mapear_Control")
		)

func _on_boton_salir_pressed() -> void:
	print("[ControlesTactiles] Iniciando desconexión segura del entorno P2P...")
	
	# 1. Liberar datos, detener broadcasters de LAN, abandonar lobby EOS y limpiar reconexión
	if is_instance_valid(RedManager):
		if RedManager.has_method("desconectar"):
			await RedManager.desconectar(true, true)
			
	# 2. Desasociar explícitamente el peer de red de Godot por seguridad
	if multiplayer:
		multiplayer.multiplayer_peer = null
		
	# 3. Volver de forma limpia al menú de inicio y liberar recursos huérfanos
	if is_inside_tree():
		var tm := get_tree().root.get_node_or_null("TransitionManager")
		if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
			tm.cambiar_escena_async("res://scenes/ui/menu_inicio.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/ui/menu_inicio.tscn")

# -----------------------------------------------------------------------------
# CONTROL DE CÁMARA Y TOMAS (SHORTS) EN EL HUD Y MENÚS
# -----------------------------------------------------------------------------
func _on_boton_camara_tomas_pressed() -> void:
	_actualizar_ui_panel_camara_tomas()
	_mostrar_panel_menu("Panel_Camara_Tomas", "Panel_Camara_Tomas/VBoxContainer/ScrollContainer/VBoxContainer/Boton_Camara_Libre")
	print("[ControlesTactiles] Entrando a Grabación y Shorts")

func _on_boton_cerrar_camara_tomas_pressed() -> void:
	_mostrar_panel_menu("Panel_Pausa", "Panel_Pausa/VBoxContainer/Boton_Camara_Tomas")
	print("[ControlesTactiles] Volviendo de Grabación y Shorts a Pausa")

func _on_slider_distancia_camara_changed(val: float) -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.establecer_distancia_camara(val)
	_actualizar_texto_slider_distancia(val)

func _on_slider_altura_camara_changed(val: float) -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.establecer_altura_camara(val)
	_actualizar_texto_slider_altura(val)

func _on_boton_camara_libre_pressed() -> void:
	_mostrar_panel_menu("")
	if is_instance_valid(CamaraConfigManager):
		if CamaraConfigManager.esta_camara_libre_activa():
			CamaraConfigManager.fijar_camara_libre_como_estatica()
			CamaraConfigManager.mostrar_notificacion_camara("📌 Cámara Fija: Controlas al personaje · Vista ajusta")
		else:
			CamaraConfigManager.activar_camara_libre()
			CamaraConfigManager.mostrar_notificacion_camara("🎥 Cámara Libre: Stick L mueve · Stick R rota · Vista fija")
		_actualizar_texto_boton_camara_estatica()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _on_boton_camara_estatica_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		var activa = CamaraConfigManager.alternar_camara_estatica()
		_actualizar_texto_boton_camara_estatica()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()
		CamaraConfigManager.mostrar_notificacion_camara(
			"📌 Cámara Fija: Controlas al personaje · Vista reajusta" if activa else "📹 Cámara Normal: Siguiendo al personaje"
		)

func _on_boton_vista_reino_pressed() -> void:
	if is_instance_valid(RedManager) and RedManager.has_method("alternar_vista_reino_independiente"):
		RedManager.alternar_vista_reino_independiente()
		_actualizar_texto_boton_vista_reino()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()
		if is_instance_valid(CamaraConfigManager) and RedManager.has_method("obtener_etiqueta_vista_reino"):
			CamaraConfigManager.mostrar_notificacion_camara(
				"🎨 Vista del Escenario: " + RedManager.obtener_etiqueta_vista_reino()
			)

func _on_vista_reino_modo_cambiado(_modo: String) -> void:
	_actualizar_texto_boton_vista_reino()

func _on_boton_camara_rapida_pressed() -> void:
	var btn_cam_rapida = get_node_or_null("HUD_Boton_Camara/Boton_Camara_Rapida") as Button
	if is_instance_valid(btn_cam_rapida):
		btn_cam_rapida.release_focus()
		btn_cam_rapida.focus_mode = Control.FOCUS_NONE
	if is_instance_valid(CamaraConfigManager):
		if not CamaraConfigManager.esta_camara_estatica():
			CamaraConfigManager.activar_camara_libre()
			CamaraConfigManager.mostrar_notificacion_camara("🎥 Cámara Libre: Stick L/WASD mueve · Stick R rota · Toca para fijar")
		elif CamaraConfigManager.esta_camara_libre_activa():
			CamaraConfigManager.fijar_camara_libre_como_estatica()
			CamaraConfigManager.mostrar_notificacion_camara("📌 Cámara Fija: Mueve al personaje · Toca para volver")
		else:
			CamaraConfigManager.desactivar_camara_estatica()
			CamaraConfigManager.mostrar_notificacion_camara("📹 Cámara Normal: Siguiendo al personaje")
		_actualizar_texto_boton_camara_estatica()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _on_boton_toggle_hud_rapido_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.alternar_boton_rapido_hud()
		_actualizar_texto_boton_toggle_hud_rapido()
		_actualizar_visibilidad_elementos_juego()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()

func _on_boton_revertir_camara_pressed() -> void:
	if is_instance_valid(CamaraConfigManager):
		CamaraConfigManager.revertir_ajustes_camara()
		_actualizar_ui_panel_camara_tomas()
		if is_instance_valid(VibrationManager):
			VibrationManager.vibrar_click()
		CamaraConfigManager.mostrar_notificacion_camara("↺ Cámara restablecida a valores predeterminados")

func _actualizar_ui_panel_camara_tomas() -> void:
	if not is_instance_valid(CamaraConfigManager):
		return
	var slider_dist = _nodo_camara_tomas("Slider_Distancia") as HSlider
	var slider_alt = _nodo_camara_tomas("Slider_Altura") as HSlider
	if is_instance_valid(slider_dist):
		slider_dist.set_value_no_signal(CamaraConfigManager.obtener_distancia_camara())
	if is_instance_valid(slider_alt):
		slider_alt.set_value_no_signal(CamaraConfigManager.obtener_altura_spring_arm())
	_actualizar_texto_slider_distancia(CamaraConfigManager.obtener_distancia_camara())
	_actualizar_texto_slider_altura(CamaraConfigManager.obtener_altura_spring_arm())
	_actualizar_texto_boton_camara_estatica()
	_actualizar_texto_boton_vista_reino()
	_actualizar_texto_boton_guia_shorts()
	_actualizar_texto_boton_ocultar_controles()
	_actualizar_texto_boton_toggle_hud_rapido()

func _actualizar_texto_slider_distancia(val: float) -> void:
	var lbl = _nodo_camara_tomas("Label_Distancia") as Label
	if is_instance_valid(lbl):
		if is_equal_approx(val, 5.2):
			lbl.text = "🔍 Distancia de Cámara: 5.2 m (Predeterminado)"
		else:
			lbl.text = "🔍 Distancia de Cámara: %.1f m" % val

func _actualizar_texto_slider_altura(val: float) -> void:
	var lbl = _nodo_camara_tomas("Label_Altura") as Label
	if is_instance_valid(lbl):
		if is_equal_approx(val, 0.65):
			lbl.text = "📐 Altura de Cámara: 0.65 m (Predeterminado)"
		else:
			lbl.text = "📐 Altura de Cámara: %.2f m" % val

func _actualizar_texto_boton_camara_estatica() -> void:
	if not is_instance_valid(CamaraConfigManager):
		return
	var activa = CamaraConfigManager.esta_camara_estatica()
	var libre = CamaraConfigManager.esta_camara_libre_activa()
	var btn_libre = _nodo_camara_tomas("Boton_Camara_Libre") as Button
	if is_instance_valid(btn_libre):
		if libre:
			btn_libre.text = "📌 Fijar Cámara Libre y Mover Personaje"
		elif activa:
			btn_libre.text = "🎥 Reajustar Toma con Cámara Libre (Vista)"
		else:
			btn_libre.text = "🎥 Activar Cámara Libre (Vista)"
	var btn_est = _nodo_camara_tomas("Boton_Camara_Estatica") as Button
	if is_instance_valid(btn_est):
		if libre:
			btn_est.text = "📹 Modo Actual: CÁMARA LIBRE (Pulsa para salir)"
		elif activa:
			btn_est.text = "📌 Cámara Estática: FIJADA (Pulsa para soltar)"
		else:
			btn_est.text = "📹 Fijar Cámara Aquí (Sin mover encuadre)"
	var btn_rapida = get_node_or_null("HUD_Boton_Camara/Boton_Camara_Rapida") as Button
	if is_instance_valid(btn_rapida):
		if libre:
			btn_rapida.text = "🎥"
		elif activa:
			btn_rapida.text = "📌"
		else:
			btn_rapida.text = "📹"

func _actualizar_texto_boton_vista_reino() -> void:
	var btn = _nodo_camara_tomas("Boton_Vista_Reino") as Button
	if is_instance_valid(btn) and is_instance_valid(RedManager) and RedManager.has_method("obtener_etiqueta_vista_reino"):
		btn.text = "🎨 Vista del Escenario: " + RedManager.obtener_etiqueta_vista_reino()

func _actualizar_texto_boton_toggle_hud_rapido() -> void:
	var btn = _nodo_camara_tomas("Boton_Toggle_HUD_Rapido") as Button
	if is_instance_valid(btn) and is_instance_valid(CamaraConfigManager):
		var activa = CamaraConfigManager.esta_boton_rapido_hud_activo()
		btn.text = "🔘 Botón Rápido de Tomas en HUD: Visible" if activa else "🔘 Botón Rápido de Tomas en HUD: Desactivado"


# =============================================================================
# CHAT DE TEXTO Y CHAT DE VOZ EN PARTIDA (MULTIJUGADOR)
# =============================================================================

var _hud_chat_voz_botones: HBoxContainer = null
var _btn_chat_hud: Button = null
var _btn_voz_hud: Button = null
var _btn_voz_mute_hud: Button = null
var _lbl_voz_hud: Label = null
var _feed_chat_hud: PanelContainer = null
var _rich_feed_chat_hud: RichTextLabel = null
var _feed_chat_tween: Tween = null
var _feed_chat_tiene_contenido: bool = false
var _panel_chat_juego: Panel = null
var _btn_voz_panel_chat: Button = null
var _rich_chat_juego: RichTextLabel = null
var _input_chat_juego: LineEdit = null
var _btn_voz_pausa: Button = null
var _mensajes_no_leidos_hud: int = 0


func _es_modo_multijugador() -> bool:
	if not is_inside_tree() or not multiplayer.has_multiplayer_peer():
		return false
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	if is_instance_valid(RedManager) and RedManager.es_un_jugador:
		return false
	return true


func _obtener_chat_voz() -> Node:
	if is_instance_valid(RedManager) and "chat_voz" in RedManager:
		return RedManager.get("chat_voz") as Node
	if is_inside_tree() and get_tree() and get_tree().root:
		var rm: Node = get_tree().root.get_node_or_null("RedManager")
		if is_instance_valid(rm):
			return rm.get("chat_voz") as Node
	return null


func _esta_sobre_hud_chat_voz(pos: Vector2) -> bool:
	if is_instance_valid(_hud_chat_voz_botones) and _hud_chat_voz_botones.is_visible_in_tree():
		if _hud_chat_voz_botones.get_global_rect().has_point(pos):
			return true
	if is_instance_valid(_panel_chat_juego) and _panel_chat_juego.is_visible_in_tree():
		if _panel_chat_juego.get_global_rect().has_point(pos):
			return true
	return false


func _crear_hud_chat_voz() -> void:
	# 1. Barra compacta de botones arriba a la izquierda (debajo del indicador de Ping)
	_hud_chat_voz_botones = HBoxContainer.new()
	_hud_chat_voz_botones.name = "HUD_ChatVoz_Botones"
	_hud_chat_voz_botones.set_meta("estilo_personalizado", true)
	_hud_chat_voz_botones.anchor_left = 0.0
	_hud_chat_voz_botones.anchor_top = 0.0
	_hud_chat_voz_botones.offset_left = 20
	_hud_chat_voz_botones.offset_top = 128
	_hud_chat_voz_botones.offset_right = 420
	_hud_chat_voz_botones.offset_bottom = 172
	_hud_chat_voz_botones.add_theme_constant_override("separation", 8)
	add_child(_hud_chat_voz_botones)

	_btn_chat_hud = Button.new()
	_btn_chat_hud.name = "Boton_Chat_HUD"
	_btn_chat_hud.set_meta("estilo_personalizado", true)
	_btn_chat_hud.focus_mode = Control.FOCUS_NONE
	_btn_chat_hud.text = "💬"
	_btn_chat_hud.custom_minimum_size = Vector2(54, 42)
	_btn_chat_hud.add_theme_font_size_override(&"font_size", 18)
	EstiloMenuLimbo.aplicar_pill_hud(_btn_chat_hud, 16)
	_btn_chat_hud.pressed.connect(_on_btn_chat_hud_pressed)
	_hud_chat_voz_botones.add_child(_btn_chat_hud)

	_btn_voz_hud = Button.new()
	_btn_voz_hud.name = "Boton_Voz_HUD"
	_btn_voz_hud.set_meta("estilo_personalizado", true)
	_btn_voz_hud.focus_mode = Control.FOCUS_NONE
	_btn_voz_hud.text = "🎙️ OFF"
	_btn_voz_hud.custom_minimum_size = Vector2(78, 42)
	_btn_voz_hud.add_theme_font_size_override(&"font_size", 14)
	EstiloMenuLimbo.aplicar_pill_hud(_btn_voz_hud, 16)
	_btn_voz_hud.pressed.connect(_on_btn_voz_hud_pressed)
	_btn_voz_hud.button_down.connect(_on_btn_voz_hud_down)
	_btn_voz_hud.button_up.connect(_on_btn_voz_hud_up)
	_hud_chat_voz_botones.add_child(_btn_voz_hud)

	_btn_voz_mute_hud = Button.new()
	_btn_voz_mute_hud.name = "Boton_Voz_Mute_HUD"
	_btn_voz_mute_hud.set_meta("estilo_personalizado", true)
	_btn_voz_mute_hud.focus_mode = Control.FOCUS_NONE
	_btn_voz_mute_hud.text = "🔇"
	_btn_voz_mute_hud.visible = false
	_btn_voz_mute_hud.custom_minimum_size = Vector2(46, 42)
	_btn_voz_mute_hud.add_theme_font_size_override(&"font_size", 16)
	EstiloMenuLimbo.aplicar_pill_hud(_btn_voz_mute_hud, 16)
	_btn_voz_mute_hud.pressed.connect(_on_btn_voz_mute_hud_pressed)
	_hud_chat_voz_botones.add_child(_btn_voz_mute_hud)

	_lbl_voz_hud = Label.new()
	_lbl_voz_hud.name = "Lbl_Voz_HUD"
	_lbl_voz_hud.set_meta("estilo_personalizado", true)
	_lbl_voz_hud.visible = false
	_lbl_voz_hud.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_voz_hud.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_lbl_voz_hud.add_theme_font_size_override(&"font_size", 13)
	_lbl_voz_hud.add_theme_color_override(&"font_color", Color(0.55, 0.96, 0.72))
	_lbl_voz_hud.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_lbl_voz_hud.add_theme_constant_override(&"outline_size", 4)
	_hud_chat_voz_botones.add_child(_lbl_voz_hud)

	# 2. Feed emergente no intrusivo de mensajes recientes
	_feed_chat_hud = PanelContainer.new()
	_feed_chat_hud.name = "Feed_Chat_HUD"
	_feed_chat_hud.set_meta("estilo_personalizado", true)
	_feed_chat_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_chat_hud.visible = false
	_feed_chat_hud.anchor_left = 0.0
	_feed_chat_hud.anchor_top = 0.0
	_feed_chat_hud.offset_left = 20
	_feed_chat_hud.offset_top = 180
	_feed_chat_hud.offset_right = 380
	_feed_chat_hud.offset_bottom = 310
	_feed_chat_hud.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(14, 0.48, Color(0.05, 0.08, 0.14), Color(1.0, 1.0, 1.0, 0.22), 1))
	add_child(_feed_chat_hud)

	_rich_feed_chat_hud = RichTextLabel.new()
	_rich_feed_chat_hud.set_meta("estilo_personalizado", true)
	_rich_feed_chat_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rich_feed_chat_hud.bbcode_enabled = true
	_rich_feed_chat_hud.fit_content = true
	_rich_feed_chat_hud.scroll_active = false
	_rich_feed_chat_hud.add_theme_font_override(&"normal_font", EstiloMenuLimbo.obtener_fuente_ui())
	_rich_feed_chat_hud.add_theme_font_override(&"bold_font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_rich_feed_chat_hud.add_theme_font_size_override(&"normal_font_size", 14)
	_rich_feed_chat_hud.add_theme_font_size_override(&"bold_font_size", 14)
	_feed_chat_hud.add_child(_rich_feed_chat_hud)

	# 3. Panel desplegable de Chat en Partida (mitad superior para no quedar tapado por teclado móvil)
	_panel_chat_juego = Panel.new()
	_panel_chat_juego.name = "Panel_Chat_Juego"
	_panel_chat_juego.set_meta("estilo_personalizado", true)
	_panel_chat_juego.visible = false
	_panel_chat_juego.z_index = 15
	_panel_chat_juego.anchor_left = 0.5
	_panel_chat_juego.anchor_right = 0.5
	_panel_chat_juego.anchor_top = 0.06
	_panel_chat_juego.anchor_bottom = 0.06
	_panel_chat_juego.offset_left = -230
	_panel_chat_juego.offset_right = 230
	_panel_chat_juego.offset_top = 0
	_panel_chat_juego.offset_bottom = 290
	_panel_chat_juego.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(20, 0.82, Color(0.06, 0.09, 0.16), Color(0.80, 0.90, 1.0, 0.45), 2))
	add_child(_panel_chat_juego)

	var vbox_panel := VBoxContainer.new()
	vbox_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox_panel.offset_left = 14
	vbox_panel.offset_top = 12
	vbox_panel.offset_right = -14
	vbox_panel.offset_bottom = -12
	vbox_panel.add_theme_constant_override("separation", 8)
	_panel_chat_juego.add_child(vbox_panel)

	var hbox_head := HBoxContainer.new()
	hbox_head.add_theme_constant_override("separation", 8)
	vbox_panel.add_child(hbox_head)

	var lbl_tit := Label.new()
	lbl_tit.set_meta("estilo_personalizado", true)
	lbl_tit.text = "💬 Chat de Partida"
	lbl_tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_tit.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	lbl_tit.add_theme_font_size_override(&"font_size", 16)
	lbl_tit.add_theme_color_override(&"font_color", Color(1.0, 0.97, 0.88))
	hbox_head.add_child(lbl_tit)

	_btn_voz_panel_chat = Button.new()
	_btn_voz_panel_chat.set_meta("estilo_personalizado", true)
	_btn_voz_panel_chat.text = "🎙️ Voz: OFF"
	_btn_voz_panel_chat.custom_minimum_size = Vector2(110, 32)
	_btn_voz_panel_chat.add_theme_font_size_override(&"font_size", 12)
	EstiloMenuLimbo.aplicar_pill_hud(_btn_voz_panel_chat, 12)
	_btn_voz_panel_chat.pressed.connect(func():
		var cv_btn: Node = _obtener_chat_voz()
		if is_instance_valid(cv_btn) and cv_btn.has_method("alternar_voz_habilitada"):
			cv_btn.alternar_voz_habilitada()
	)
	hbox_head.add_child(_btn_voz_panel_chat)

	var btn_cerrar_chat := Button.new()
	btn_cerrar_chat.set_meta("estilo_personalizado", true)
	btn_cerrar_chat.text = "✕"
	btn_cerrar_chat.custom_minimum_size = Vector2(36, 32)
	btn_cerrar_chat.add_theme_font_size_override(&"font_size", 14)
	EstiloMenuLimbo.aplicar_pill_hud(btn_cerrar_chat, 12)
	btn_cerrar_chat.pressed.connect(_cerrar_chat_juego)
	hbox_head.add_child(btn_cerrar_chat)

	_rich_chat_juego = RichTextLabel.new()
	_rich_chat_juego.set_meta("estilo_personalizado", true)
	_rich_chat_juego.bbcode_enabled = true
	_rich_chat_juego.scroll_following = true
	_rich_chat_juego.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rich_chat_juego.add_theme_font_override(&"normal_font", EstiloMenuLimbo.obtener_fuente_ui())
	_rich_chat_juego.add_theme_font_override(&"bold_font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_rich_chat_juego.add_theme_font_size_override(&"normal_font_size", 14)
	_rich_chat_juego.add_theme_font_size_override(&"bold_font_size", 14)
	vbox_panel.add_child(_rich_chat_juego)

	# Frases rápidas útiles en móvil / mando
	var hbox_rapidas := HBoxContainer.new()
	hbox_rapidas.add_theme_constant_override("separation", 6)
	vbox_panel.add_child(hbox_rapidas)
	for frase in ["¡Aquí!", "¡Usa el Aura!", "¡Espera!", "¡Vamos!"]:
		var btn_f := Button.new()
		btn_f.set_meta("estilo_personalizado", true)
		btn_f.text = frase
		btn_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_f.custom_minimum_size = Vector2(0, 30)
		btn_f.add_theme_font_size_override(&"font_size", 12)
		EstiloMenuLimbo.aplicar_pill_hud(btn_f, 10)
		var f_txt: String = frase
		btn_f.pressed.connect(func():
			var cv_q: Node = _obtener_chat_voz()
			if is_instance_valid(cv_q) and cv_q.has_method("enviar_mensaje_texto"):
				cv_q.enviar_mensaje_texto(f_txt)
			_cerrar_chat_juego()
		)
		hbox_rapidas.add_child(btn_f)

	var hbox_in := HBoxContainer.new()
	hbox_in.add_theme_constant_override("separation", 8)
	vbox_panel.add_child(hbox_in)

	_input_chat_juego = LineEdit.new()
	_input_chat_juego.set_meta("estilo_personalizado", true)
	_input_chat_juego.placeholder_text = "Escribe un mensaje..."
	_input_chat_juego.max_length = 160
	_input_chat_juego.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_chat_juego.custom_minimum_size = Vector2(0, 38)
	_input_chat_juego.add_theme_font_size_override(&"font_size", 14)
	var sb_in_j := StyleBoxFlat.new()
	sb_in_j.bg_color = Color(0.05, 0.08, 0.14, 0.85)
	sb_in_j.border_color = Color(0.75, 0.88, 1.0, 0.40)
	sb_in_j.set_border_width_all(1)
	sb_in_j.set_corner_radius_all(10)
	sb_in_j.content_margin_left = 10
	sb_in_j.content_margin_right = 10
	_input_chat_juego.add_theme_stylebox_override(&"normal", sb_in_j)
	_input_chat_juego.add_theme_stylebox_override(&"focus", sb_in_j)
	_input_chat_juego.text_submitted.connect(func(_t: String): _enviar_chat_juego())
	hbox_in.add_child(_input_chat_juego)

	var btn_enviar := Button.new()
	btn_enviar.set_meta("estilo_personalizado", true)
	btn_enviar.text = "Enviar"
	btn_enviar.custom_minimum_size = Vector2(82, 38)
	btn_enviar.add_theme_font_size_override(&"font_size", 13)
	EstiloMenuLimbo.aplicar_pill_hud(btn_enviar, 12)
	btn_enviar.pressed.connect(_enviar_chat_juego)
	hbox_in.add_child(btn_enviar)

	# Botón rápido de Voz en el menú de Pausa (solo multijugador)
	var vbox_pausa: Node = get_node_or_null("Panel_Pausa/VBoxContainer")
	if is_instance_valid(vbox_pausa) and _es_modo_multijugador():
		_btn_voz_pausa = Button.new()
		_btn_voz_pausa.name = "Boton_Voz_Pausa"
		_btn_voz_pausa.custom_minimum_size = Vector2(380, 48)
		_btn_voz_pausa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_btn_voz_pausa.text = "🎙️ Chat de Voz: Desactivado"
		_btn_voz_pausa.pressed.connect(func():
			var cv_p: Node = _obtener_chat_voz()
			if is_instance_valid(cv_p) and cv_p.has_method("alternar_voz_habilitada"):
				cv_p.alternar_voz_habilitada()
		)
		vbox_pausa.add_child(_btn_voz_pausa)
		var btn_opc_pausa: Node = vbox_pausa.get_node_or_null("Boton_Opciones")
		if is_instance_valid(btn_opc_pausa):
			vbox_pausa.move_child(_btn_voz_pausa, btn_opc_pausa.get_index())

	# Conectar señales de ChatVozManager
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv):
		if cv.has_signal("mensaje_recibido") and not cv.mensaje_recibido.is_connected(_on_chat_mensaje_recibido_hud):
			cv.mensaje_recibido.connect(_on_chat_mensaje_recibido_hud)
		if cv.has_signal("historial_limpiado") and not cv.historial_limpiado.is_connected(_on_chat_historial_limpiado_hud):
			cv.historial_limpiado.connect(_on_chat_historial_limpiado_hud)
		if cv.has_signal("estado_voz_actualizado") and not cv.estado_voz_actualizado.is_connected(_actualizar_ui_chat_voz_hud):
			cv.estado_voz_actualizado.connect(_actualizar_ui_chat_voz_hud)
		if cv.has_signal("config_chat_voz_actualizada") and not cv.config_chat_voz_actualizada.is_connected(_actualizar_ui_chat_voz_hud):
			cv.config_chat_voz_actualizada.connect(_actualizar_ui_chat_voz_hud)

	_sincronizar_historial_chat_hud()
	_actualizar_ui_chat_voz_hud()


func _sincronizar_historial_chat_hud() -> void:
	if not is_instance_valid(_rich_chat_juego):
		return
	_rich_chat_juego.clear()
	var cv: Node = _obtener_chat_voz()
	if not is_instance_valid(cv) or not cv.has_method("obtener_historial"):
		return
	var hist: Array = cv.obtener_historial()
	for entry in hist:
		if entry is Dictionary:
			_rich_chat_juego.append_text(ChatVozManagerScript.formatear_bbcode_mensaje(entry) + "\n")


func _on_chat_mensaje_recibido_hud(entry: Dictionary) -> void:
	if is_instance_valid(_rich_chat_juego):
		_rich_chat_juego.append_text(ChatVozManagerScript.formatear_bbcode_mensaje(entry) + "\n")
	var chat_abierto: bool = is_instance_valid(_panel_chat_juego) and _panel_chat_juego.visible
	if not chat_abierto:
		_mensajes_no_leidos_hud += 1
		_actualizar_boton_chat_hud()
		_mostrar_feed_chat_temporal()


func _on_chat_historial_limpiado_hud() -> void:
	if is_instance_valid(_rich_chat_juego):
		_rich_chat_juego.clear()
	if is_instance_valid(_rich_feed_chat_hud):
		_rich_feed_chat_hud.clear()
	_feed_chat_tiene_contenido = false
	_mensajes_no_leidos_hud = 0
	_actualizar_boton_chat_hud()
	if is_instance_valid(_feed_chat_hud):
		_feed_chat_hud.visible = false


func _mostrar_feed_chat_temporal() -> void:
	if not is_instance_valid(_feed_chat_hud) or not is_instance_valid(_rich_feed_chat_hud):
		return
	if not _es_modo_multijugador() or intro_nivel_en_progreso or _algun_panel_menu_visible():
		return
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and not bool(cv.get("chat_visible_hud")):
		return
	var ocultar_video: bool = is_instance_valid(CamaraConfigManager) and CamaraConfigManager.esta_ocultar_controles_activo()
	if ocultar_video:
		return

	_rich_feed_chat_hud.clear()
	if is_instance_valid(cv) and cv.has_method("obtener_historial"):
		var hist: Array = cv.obtener_historial()
		var inicio: int = maxi(0, hist.size() - 4)
		for i in range(inicio, hist.size()):
			var e: Variant = hist[i]
			if e is Dictionary:
				_rich_feed_chat_hud.append_text(ChatVozManagerScript.formatear_bbcode_mensaje(e) + "\n")
	_feed_chat_tiene_contenido = true
	_feed_chat_hud.visible = true
	_feed_chat_hud.modulate.a = 1.0
	if is_instance_valid(_feed_chat_tween) and _feed_chat_tween.is_running():
		_feed_chat_tween.kill()
	_feed_chat_tween = create_tween()
	_feed_chat_tween.tween_interval(6.5)
	_feed_chat_tween.tween_property(_feed_chat_hud, "modulate:a", 0.0, 0.7)
	_feed_chat_tween.tween_callback(func():
		if is_instance_valid(_feed_chat_hud):
			_feed_chat_hud.visible = false
	)


func _actualizar_boton_chat_hud() -> void:
	if not is_instance_valid(_btn_chat_hud):
		return
	if _mensajes_no_leidos_hud > 0:
		_btn_chat_hud.text = "💬 %d" % _mensajes_no_leidos_hud
	else:
		_btn_chat_hud.text = "💬"


func _on_btn_chat_hud_pressed() -> void:
	if is_instance_valid(_panel_chat_juego) and _panel_chat_juego.visible:
		_cerrar_chat_juego()
	else:
		_abrir_chat_juego()


func _abrir_chat_juego() -> void:
	if not is_instance_valid(_panel_chat_juego):
		return
	_panel_chat_juego.visible = true
	_mensajes_no_leidos_hud = 0
	_actualizar_boton_chat_hud()
	if is_instance_valid(_feed_chat_hud):
		_feed_chat_hud.visible = false
	_actualizar_visibilidad_elementos_juego()
	if is_instance_valid(_input_chat_juego):
		_input_chat_juego.grab_focus()


func _cerrar_chat_juego() -> void:
	if not is_instance_valid(_panel_chat_juego):
		return
	if is_instance_valid(_input_chat_juego):
		_input_chat_juego.release_focus()
	_panel_chat_juego.visible = false
	_actualizar_visibilidad_elementos_juego()


func _enviar_chat_juego() -> void:
	if not is_instance_valid(_input_chat_juego):
		return
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and cv.has_method("enviar_mensaje_texto"):
		if cv.enviar_mensaje_texto(_input_chat_juego.text):
			_input_chat_juego.clear()


func _on_btn_voz_hud_pressed() -> void:
	var cv: Node = _obtener_chat_voz()
	if not is_instance_valid(cv):
		return
	var hab: bool = bool(cv.get("voz_habilitada"))
	var modo: String = str(cv.get("voz_modo"))
	if not hab:
		cv.alternar_voz_habilitada()
	elif modo == "vad":
		cv.alternar_silenciado()


func _on_btn_voz_hud_down() -> void:
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and bool(cv.get("voz_habilitada")) and str(cv.get("voz_modo")) == "ptt":
		cv.set_ptt_activo(true)


func _on_btn_voz_hud_up() -> void:
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and str(cv.get("voz_modo")) == "ptt":
		cv.set_ptt_activo(false)


func _on_btn_voz_mute_hud_pressed() -> void:
	var cv: Node = _obtener_chat_voz()
	if is_instance_valid(cv) and cv.has_method("alternar_silenciado"):
		cv.alternar_silenciado()


func _actualizar_ui_chat_voz_hud() -> void:
	var cv: Node = _obtener_chat_voz()
	var hab: bool = is_instance_valid(cv) and bool(cv.get("voz_habilitada"))
	var sil: bool = is_instance_valid(cv) and bool(cv.get("voz_silenciada"))
	var modo: String = str(cv.get("voz_modo")) if is_instance_valid(cv) else "vad"
	var h_loc: bool = is_instance_valid(cv) and bool(cv.get("hablando_local"))
	var h_rem: bool = is_instance_valid(cv) and bool(cv.get("hablando_remoto"))

	if is_instance_valid(_btn_voz_hud):
		if not hab:
			_btn_voz_hud.text = "🎙️ OFF"
		elif modo == "ptt":
			_btn_voz_hud.text = "🗣️ PTT"
		else:
			_btn_voz_hud.text = "🔇" if sil else "🎤"
	if is_instance_valid(_btn_voz_mute_hud):
		_btn_voz_mute_hud.visible = hab and (modo == "ptt")
		_btn_voz_mute_hud.text = "🔇" if sil else "🎤"
	if is_instance_valid(_lbl_voz_hud):
		if not hab:
			_lbl_voz_hud.visible = false
		elif h_loc and h_rem:
			_lbl_voz_hud.visible = true
			_lbl_voz_hud.text = "🟢 Tú · 🔵 Compañero"
		elif h_loc:
			_lbl_voz_hud.visible = true
			_lbl_voz_hud.text = "🟢 Tú"
		elif h_rem:
			_lbl_voz_hud.visible = true
			_lbl_voz_hud.text = "🔵 Compañero"
		else:
			_lbl_voz_hud.visible = false
	if is_instance_valid(_btn_voz_panel_chat):
		_btn_voz_panel_chat.text = "🎙️ Voz: ON" if hab else "🎙️ Voz: OFF"
	if is_instance_valid(_btn_voz_pausa):
		_btn_voz_pausa.text = "🎙️ Chat de Voz: Activado" if hab else "🎙️ Chat de Voz: Desactivado"
