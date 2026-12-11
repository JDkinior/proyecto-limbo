extends Panel
class_name MapaNivelesPanel

signal volver_solicitado()
signal personaje_cambiado(nuevo_personaje: String)
signal nivel_iniciado(nivel_idx: int)

const CatalogoNiveles = preload("res://scripts/core/catalogo_niveles.gd")

class MapaCanvas extends Control:
	var puntos_ruta: Array[Vector2] = []
	var color_ruta: Color = Color(1.0, 0.82, 0.30, 0.85)
	var color_glow: Color = Color(1.0, 0.76, 0.22, 0.24)

	func _draw() -> void:
		if puntos_ruta.size() < 2:
			return
		for i in range(puntos_ruta.size() - 1):
			var p0 := puntos_ruta[i]
			var p1 := puntos_ruta[i + 1]
			var mid_y := (p0.y + p1.y) * 0.5
			var c0 := Vector2(p0.x, mid_y)
			var c1 := Vector2(p1.x, mid_y)

			var pasos := 22
			var pts := PackedVector2Array()
			for s in range(pasos + 1):
				var t := float(s) / float(pasos)
				var u := 1.0 - t
				var pt := (u * u * u) * p0 + (3.0 * u * u * t) * c0 + (3.0 * u * t * t) * c1 + (t * t * t) * p1
				pts.append(pt)

			# Trazo punteado con halo suave
			for s in range(0, pts.size() - 1, 2):
				draw_line(pts[s], pts[s + 1], color_glow, 11.0, true)
				draw_line(pts[s], pts[s + 1], color_ruta, 4.5, true)

var personaje_actual: String = "jugador"
var nivel_seleccionado: int = 0
var modo_multijugador: bool = false

var _btn_volver: Button
var _btn_personaje: Button
var _lbl_titulo: Label
var _lbl_subtitulo: Label
var _scroll: ScrollContainer
var _canvas: MapaCanvas
var _lbl_nivel_activo: Label
var _btn_jugar_nivel: Button

var _botones_nivel: Array[Button] = []
var _labels_capitulo: Array[Label] = []
var _niveles_data: Array[Dictionary] = []
var _centros_nodos: Array[Vector2] = []

var _dragging_map: bool = false
var _drag_moved: bool = false
var _drag_start_y: float = 0.0
var _drag_last_y: float = 0.0
var _drag_velocity: float = 0.0

const MAP_WIDTH: float = 960.0
const STEP_Y: float = 165.0
const CHAPTER_GAP: float = 48.0
const TOP_PAD: float = 84.0
const BOTTOM_PAD: float = 155.0

func _init() -> void:
	name = "PanelMapaNiveles"
	visible = false
	set_meta("estilo_personalizado", true)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_construir_ui()

func _construir_ui() -> void:
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.05, 0.08, 0.14, 0.74)
	add_theme_stylebox_override(&"panel", sb_bg)

	# --- BARRA SUPERIOR ---
	var top_bar := HBoxContainer.new()
	top_bar.set_meta("estilo_personalizado", true)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 28
	top_bar.offset_top = 20
	top_bar.offset_right = -28
	top_bar.offset_bottom = 86
	top_bar.add_theme_constant_override("separation", 14)
	add_child(top_bar)

	_btn_volver = Button.new()
	_btn_volver.set_meta("estilo_personalizado", true)
	_btn_volver.text = "←"
	_btn_volver.tooltip_text = "Volver a selección de personaje"
	_btn_volver.custom_minimum_size = Vector2(60, 60)
	_btn_volver.add_theme_font_size_override(&"font_size", 24)
	EstiloMenuLimbo.aplicar_pill_hud(_btn_volver, 30)
	_btn_volver.pressed.connect(func(): volver_solicitado.emit())
	top_bar.add_child(_btn_volver)

	var vbox_title := VBoxContainer.new()
	vbox_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox_title.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox_title.add_theme_constant_override("separation", 0)
	top_bar.add_child(vbox_title)

	_lbl_titulo = Label.new()
	_lbl_titulo.set_meta("estilo_personalizado", true)
	_lbl_titulo.text = "✦  MAPA DE NIVELES  ✦"
	_lbl_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_titulo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
	_lbl_titulo.add_theme_font_size_override(&"font_size", 30)
	_lbl_titulo.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.84, 1.0))
	_lbl_titulo.add_theme_color_override(&"font_outline_color", Color(0.06, 0.04, 0.02, 0.9))
	_lbl_titulo.add_theme_constant_override(&"outline_size", 5)
	vbox_title.add_child(_lbl_titulo)

	_lbl_subtitulo = Label.new()
	_lbl_subtitulo.set_meta("estilo_personalizado", true)
	_lbl_subtitulo.text = "Elige tu destino y comienza la aventura"
	_lbl_subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_subtitulo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui())
	_lbl_subtitulo.add_theme_font_size_override(&"font_size", 14)
	_lbl_subtitulo.add_theme_color_override(&"font_color", Color(0.86, 0.92, 1.0, 0.92))
	vbox_title.add_child(_lbl_subtitulo)

	_btn_personaje = Button.new()
	_btn_personaje.set_meta("estilo_personalizado", true)
	_btn_personaje.custom_minimum_size = Vector2(180, 52)
	_btn_personaje.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_personaje.add_theme_font_size_override(&"font_size", 15)
	_btn_personaje.tooltip_text = "Cambiar personaje inicial"
	_btn_personaje.pressed.connect(_on_btn_personaje_pressed)
	top_bar.add_child(_btn_personaje)

	# --- SCROLL DEL MAPA ---
	var center_scroll := CenterContainer.new()
	center_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_scroll.offset_top = 92
	center_scroll.offset_bottom = -92
	add_child(center_scroll)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(MAP_WIDTH, 480)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	center_scroll.add_child(_scroll)

	_canvas = MapaCanvas.new()
	_scroll.add_child(_canvas)

	_poblar_niveles()

	# --- BARRA INFERIOR ---
	var bottom_bar := PanelContainer.new()
	bottom_bar.set_meta("estilo_personalizado", true)
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_left = 48
	bottom_bar.offset_top = -82
	bottom_bar.offset_right = -48
	bottom_bar.offset_bottom = -16
	bottom_bar.add_theme_stylebox_override(&"panel", EstiloMenuLimbo.crear_panel_vidrio(26, 0.55, Color(0.08, 0.11, 0.18), Color(1.0, 1.0, 1.0, 0.42), 2))
	add_child(bottom_bar)

	var hbox_bot := HBoxContainer.new()
	hbox_bot.add_theme_constant_override("separation", 16)
	bottom_bar.add_child(hbox_bot)

	_lbl_nivel_activo = Label.new()
	_lbl_nivel_activo.set_meta("estilo_personalizado", true)
	_lbl_nivel_activo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_nivel_activo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_nivel_activo.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
	_lbl_nivel_activo.add_theme_font_size_override(&"font_size", 18)
	_lbl_nivel_activo.add_theme_color_override(&"font_color", Color(1.0, 0.97, 0.90, 1.0))
	hbox_bot.add_child(_lbl_nivel_activo)

	_btn_jugar_nivel = Button.new()
	_btn_jugar_nivel.set_meta("estilo_personalizado", true)
	_btn_jugar_nivel.text = "▶  JUGAR NIVEL"
	_btn_jugar_nivel.custom_minimum_size = Vector2(210, 48)
	_btn_jugar_nivel.add_theme_font_size_override(&"font_size", 17)
	_btn_jugar_nivel.pressed.connect(func(): nivel_iniciado.emit(nivel_seleccionado))
	hbox_bot.add_child(_btn_jugar_nivel)

	_actualizar_estilos_mapa()
	_seleccionar_nivel(0, false)

func _poblar_niveles() -> void:
	_niveles_data = CatalogoNiveles.NIVELES_CAMPANA.duplicate()
	var total := _niveles_data.size()

	var saltos_cap := 0
	var cap_scan := -1
	for i in range(total):
		var c := int(_niveles_data[i].get("capitulo", 0))
		if c != cap_scan and c > 0:
			if cap_scan != -1:
				saltos_cap += 1
			cap_scan = c

	var total_h := TOP_PAD + BOTTOM_PAD + maxf(1.0, float(total - 1)) * STEP_Y + float(saltos_cap) * CHAPTER_GAP
	_canvas.custom_minimum_size = Vector2(MAP_WIDTH, total_h)
	_canvas.size = Vector2(MAP_WIDTH, total_h)

	_botones_nivel.clear()
	_labels_capitulo.clear()
	_centros_nodos.clear()
	var puntos: Array[Vector2] = []
	var ultimo_cap := -1
	var y_actual := total_h - BOTTOM_PAD

	for i in range(total):
		var info := _niveles_data[i]
		var cap := int(info.get("capitulo", 0))
		var es_nuevo_cap := (cap != ultimo_cap and cap > 0)
		if i > 0:
			y_actual -= STEP_Y + (CHAPTER_GAP if es_nuevo_cap else 0.0)

		var y := y_actual
		var x_offset := sin(float(i) * 1.15) * 235.0
		var cx := MAP_WIDTH * 0.5 + x_offset
		var centro := Vector2(cx, y)
		_centros_nodos.append(centro)
		puntos.append(centro)

		if es_nuevo_cap:
			ultimo_cap = cap
			var nom_cap: String = CatalogoNiveles.NOMBRES_CAPITULOS.get(cap, "Capítulo %d" % cap)
			var lbl_cap := Label.new()
			lbl_cap.set_meta("estilo_personalizado", true)
			lbl_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl_cap.text = "CAPÍTULO %d · %s" % [cap, nom_cap.to_upper()]
			lbl_cap.position = Vector2(MAP_WIDTH * 0.5 - 260.0, y + 98.0)
			lbl_cap.size = Vector2(520.0, 30.0)
			lbl_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl_cap.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
			lbl_cap.add_theme_font_size_override(&"font_size", 18)
			lbl_cap.add_theme_color_override(&"font_color", Color(1.0, 0.93, 0.72, 0.98))
			lbl_cap.add_theme_color_override(&"font_outline_color", Color(0.04, 0.03, 0.02, 0.94))
			lbl_cap.add_theme_constant_override(&"outline_size", 5)
			lbl_cap.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
			lbl_cap.add_theme_constant_override(&"shadow_offset_y", 2)
			_canvas.add_child(lbl_cap)
			_labels_capitulo.append(lbl_cap)

		# Recuadro con bordes redondeados del nivel
		var btn := Button.new()
		btn.set_meta("estilo_personalizado", true)
		btn.custom_minimum_size = Vector2(82, 82)
		btn.size = Vector2(82, 82)
		btn.position = centro - Vector2(41, 41)
		btn.text = str(i + 1)
		btn.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_titulo())
		btn.add_theme_font_size_override(&"font_size", 28)
		var idx := i
		btn.pressed.connect(func():
			if _drag_moved:
				return
			_seleccionar_nivel(idx, true)
		)
		_canvas.add_child(btn)
		_botones_nivel.append(btn)

		# Nombre del nivel debajo del recuadro, sin contenedor
		var lbl_nom := Label.new()
		lbl_nom.set_meta("estilo_personalizado", true)
		lbl_nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_nom.text = str(info.get("titulo", "Nivel %d" % (i + 1)))
		lbl_nom.position = Vector2(cx - 125.0, y + 48.0)
		lbl_nom.size = Vector2(250.0, 44.0)
		lbl_nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_nom.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		lbl_nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_nom.add_theme_font_override(&"font", EstiloMenuLimbo.obtener_fuente_ui_bold())
		lbl_nom.add_theme_font_size_override(&"font_size", 13)
		lbl_nom.add_theme_color_override(&"font_color", Color(0.97, 0.98, 1.0, 0.98))
		lbl_nom.add_theme_color_override(&"font_outline_color", Color(0.03, 0.04, 0.08, 0.95))
		lbl_nom.add_theme_constant_override(&"outline_size", 4)
		lbl_nom.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
		lbl_nom.add_theme_constant_override(&"shadow_offset_y", 2)
		_canvas.add_child(lbl_nom)

	_canvas.puntos_ruta = puntos
	_canvas.queue_redraw()

func configurar_personaje(personaje: String) -> void:
	personaje_actual = personaje
	_actualizar_estilos_mapa()
	_seleccionar_nivel(nivel_seleccionado, false)

func configurar_modo(es_multi: bool, nivel_inicial: int = -1) -> void:
	modo_multijugador = es_multi
	if is_instance_valid(_btn_personaje):
		_btn_personaje.visible = not es_multi
	if is_instance_valid(_btn_jugar_nivel):
		_btn_jugar_nivel.text = "✓  SELECCIONAR NIVEL" if es_multi else "▶  JUGAR NIVEL"
	if is_instance_valid(_btn_volver):
		_btn_volver.tooltip_text = "Volver a la sala" if es_multi else "Volver a selección de personaje"
	if nivel_inicial >= 0:
		_seleccionar_nivel(nivel_inicial, false)

func _on_btn_personaje_pressed() -> void:
	var nuevo := "fantasma" if personaje_actual == "jugador" else "jugador"
	configurar_personaje(nuevo)
	personaje_cambiado.emit(nuevo)

func _seleccionar_nivel(idx: int, animar: bool = true) -> void:
	if _niveles_data.is_empty():
		return
	nivel_seleccionado = clampi(idx, 0, _niveles_data.size() - 1)
	var info := _niveles_data[nivel_seleccionado]
	var titulo := str(info.get("titulo", "Nivel %d" % (nivel_seleccionado + 1)))
	if is_instance_valid(_lbl_nivel_activo):
		_lbl_nivel_activo.text = "Seleccionado:  " + titulo
	_actualizar_estilos_mapa()
	if animar and is_instance_valid(_botones_nivel[nivel_seleccionado]):
		var b := _botones_nivel[nivel_seleccionado]
		b.pivot_offset = b.size * 0.5
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(1.12, 1.12), 0.14)
		tw.tween_property(b, "scale", Vector2.ONE, 0.14)

func desplazar_a_seleccion() -> void:
	if not is_instance_valid(_scroll) or _centros_nodos.is_empty():
		return
	await get_tree().process_frame
	if not is_instance_valid(_scroll):
		return
	var cy := _centros_nodos[nivel_seleccionado].y
	var target_scroll := int(maxf(0.0, cy - _scroll.size.y * 0.55))
	_scroll.scroll_vertical = target_scroll

func _actualizar_estilos_mapa() -> void:
	var es_vivo := (personaje_actual == "jugador")
	var col_acento := Color(1.0, 0.82, 0.28, 0.92) if es_vivo else Color(0.32, 0.86, 1.0, 0.92)
	var col_glow := Color(1.0, 0.74, 0.20, 0.26) if es_vivo else Color(0.24, 0.76, 1.0, 0.28)

	if is_instance_valid(_canvas):
		_canvas.color_ruta = col_acento
		_canvas.color_glow = col_glow
		_canvas.queue_redraw()

	if is_instance_valid(_btn_personaje):
		if es_vivo:
			_btn_personaje.text = "☀  JUGADOR VIVO"
			EstiloMenuLimbo.aplicar_boton_vidrio(_btn_personaje, 24, Color(1.0, 0.82, 0.30, 0.9), Color(0.24, 0.17, 0.06, 0.62))
		else:
			_btn_personaje.text = "🌙  FANTASMA"
			EstiloMenuLimbo.aplicar_boton_vidrio(_btn_personaje, 24, Color(0.35, 0.86, 1.0, 0.9), Color(0.06, 0.16, 0.26, 0.62))

	if is_instance_valid(_btn_jugar_nivel):
		if es_vivo:
			EstiloMenuLimbo.aplicar_boton_primario_dorado(_btn_jugar_nivel, 24)
		else:
			EstiloMenuLimbo.aplicar_boton_vidrio(_btn_jugar_nivel, 24, Color(0.45, 0.90, 1.0, 0.95), Color(0.10, 0.38, 0.58, 0.92))

	var col_cap := Color(1.0, 0.93, 0.72, 0.98) if es_vivo else Color(0.68, 0.92, 1.0, 0.98)
	for lbl_cap in _labels_capitulo:
		if is_instance_valid(lbl_cap):
			lbl_cap.add_theme_color_override(&"font_color", col_cap)

	for i in range(_botones_nivel.size()):
		var btn := _botones_nivel[i]
		var seleccionado := (i == nivel_seleccionado)
		if seleccionado:
			if es_vivo:
				EstiloMenuLimbo.aplicar_boton_primario_dorado(btn, 18)
			else:
				EstiloMenuLimbo.aplicar_boton_vidrio(btn, 18, Color(0.65, 0.95, 1.0, 1.0), Color(0.12, 0.45, 0.68, 0.95))
		else:
			EstiloMenuLimbo.aplicar_boton_vidrio(btn, 18, Color(col_acento.r, col_acento.g, col_acento.b, 0.55), Color(0.08, 0.12, 0.20, 0.65))

func obtener_boton_jugar() -> Button:
	return _btn_jugar_nivel

func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(_scroll):
		_dragging_map = false
		return

	var rect := _scroll.get_global_rect()
	if event is InputEventScreenTouch:
		var ev_t := event as InputEventScreenTouch
		if ev_t.pressed:
			if rect.has_point(ev_t.position):
				_dragging_map = true
				_drag_moved = false
				_drag_start_y = ev_t.position.y
				_drag_last_y = ev_t.position.y
				_drag_velocity = 0.0
		else:
			_dragging_map = false
	elif event is InputEventScreenDrag and _dragging_map:
		var ev_d := event as InputEventScreenDrag
		var dy := ev_d.position.y - _drag_last_y
		_drag_last_y = ev_d.position.y
		if absf(ev_d.position.y - _drag_start_y) > 10.0:
			_drag_moved = true
		_scroll.scroll_vertical -= int(round(dy))
		_drag_velocity = -dy * 24.0
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var ev_m := event as InputEventMouseButton
		if ev_m.button_index == MOUSE_BUTTON_LEFT:
			if ev_m.pressed:
				if rect.has_point(ev_m.position):
					_dragging_map = true
					_drag_moved = false
					_drag_start_y = ev_m.position.y
					_drag_last_y = ev_m.position.y
					_drag_velocity = 0.0
			else:
				_dragging_map = false
	elif event is InputEventMouseMotion and _dragging_map:
		var ev_mm := event as InputEventMouseMotion
		if (ev_mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var dy := ev_mm.position.y - _drag_last_y
			_drag_last_y = ev_mm.position.y
			if absf(ev_mm.position.y - _drag_start_y) > 10.0:
				_drag_moved = true
			_scroll.scroll_vertical -= int(round(dy))
			_drag_velocity = -dy * 24.0
		else:
			_dragging_map = false

func _process(delta: float) -> void:
	if not visible or not is_instance_valid(_scroll):
		return
	if not _dragging_map and absf(_drag_velocity) > 0.5:
		_scroll.scroll_vertical += int(round(_drag_velocity * delta))
		_drag_velocity = lerpf(_drag_velocity, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	elif not _dragging_map:
		_drag_velocity = 0.0
