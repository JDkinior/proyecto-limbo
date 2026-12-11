extends RefCounted
class_name EstiloMenuLimbo

const PATH_FUENTE_FREDOKA_BOLD := "res://assets/ui/fuentes/Fredoka-Bold.ttf"
const PATH_FUENTE_NUNITO_SEMIBOLD := "res://assets/ui/fuentes/Nunito-SemiBold.ttf"
const PATH_FUENTE_NUNITO_BOLD := "res://assets/ui/fuentes/Nunito-Bold.ttf"

const COLOR_ORO_FILL := Color(0.98, 0.74, 0.22, 0.94)
const COLOR_ORO_HOVER := Color(1.0, 0.82, 0.34, 0.98)
const COLOR_ORO_PRESSED := Color(0.84, 0.58, 0.12, 0.98)
const COLOR_ORO_BORDER := Color(1.0, 0.95, 0.76, 0.95)
const COLOR_ORO_TEXTO := Color(0.18, 0.11, 0.02, 1.0)

const COLOR_VIDRIO_BG := Color(0.12, 0.14, 0.20, 0.36)
const COLOR_VIDRIO_HOVER := Color(0.95, 0.97, 1.0, 0.24)
const COLOR_VIDRIO_PRESSED := Color(0.06, 0.08, 0.14, 0.54)
const COLOR_VIDRIO_DISABLED := Color(0.08, 0.10, 0.14, 0.24)
const COLOR_VIDRIO_BORDER := Color(1.0, 1.0, 1.0, 0.44)
const COLOR_VIDRIO_BORDER_HOVER := Color(1.0, 1.0, 1.0, 0.82)

static var _fuente_titulo: Font = null
static var _fuente_ui: Font = null
static var _fuente_ui_bold: Font = null

static func obtener_fuente_titulo() -> Font:
	if _fuente_titulo != null:
		return _fuente_titulo
	if ResourceLoader.exists(PATH_FUENTE_FREDOKA_BOLD):
		var f := load(PATH_FUENTE_FREDOKA_BOLD) as Font
		if f:
			_fuente_titulo = f
			return _fuente_titulo
	_fuente_titulo = ThemeDB.fallback_font
	return _fuente_titulo

static func obtener_fuente_ui() -> Font:
	if _fuente_ui != null:
		return _fuente_ui
	if ResourceLoader.exists(PATH_FUENTE_NUNITO_SEMIBOLD):
		var f := load(PATH_FUENTE_NUNITO_SEMIBOLD) as Font
		if f:
			_fuente_ui = f
			return _fuente_ui
	_fuente_ui = ThemeDB.fallback_font
	return _fuente_ui

static func obtener_fuente_ui_bold() -> Font:
	if _fuente_ui_bold != null:
		return _fuente_ui_bold
	if ResourceLoader.exists(PATH_FUENTE_NUNITO_BOLD):
		var f := load(PATH_FUENTE_NUNITO_BOLD) as Font
		if f:
			_fuente_ui_bold = f
			return _fuente_ui_bold
	_fuente_ui_bold = obtener_fuente_ui()
	return _fuente_ui_bold

static func crear_panel_vidrio(
	radio: int = 28,
	alfa_bg: float = 0.30,
	color_tinte: Color = Color(0.10, 0.12, 0.18),
	color_borde: Color = Color(1.0, 1.0, 1.0, 0.42),
	grosor_borde: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color_tinte.r, color_tinte.g, color_tinte.b, alfa_bg)
	sb.border_color = color_borde
	sb.set_border_width_all(grosor_borde)
	sb.set_corner_radius_all(radio)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 6)
	return sb

static func crear_panel_submenu(radio: int = 26) -> StyleBoxFlat:
	return crear_panel_vidrio(
		radio,
		0.68,
		Color(0.08, 0.11, 0.18),
		Color(0.85, 0.92, 1.0, 0.42),
		2
	)

static func aplicar_boton_primario_dorado(btn: Button, radio: int = 28) -> void:
	if not is_instance_valid(btn):
		return
	btn.set_meta("estilo_personalizado", true)
	btn.add_theme_font_override(&"font", obtener_fuente_ui_bold())
	btn.add_theme_color_override(&"font_color", COLOR_ORO_TEXTO)
	btn.add_theme_color_override(&"font_hover_color", COLOR_ORO_TEXTO)
	btn.add_theme_color_override(&"font_focus_color", COLOR_ORO_TEXTO)
	btn.add_theme_color_override(&"font_pressed_color", COLOR_ORO_TEXTO)
	btn.add_theme_color_override(&"font_disabled_color", Color(0.35, 0.30, 0.22, 0.7))
	btn.add_theme_constant_override(&"outline_size", 0)

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = COLOR_ORO_FILL
	sb_norm.border_color = COLOR_ORO_BORDER
	sb_norm.set_border_width_all(2)
	sb_norm.set_corner_radius_all(radio)
	sb_norm.content_margin_left = 20
	sb_norm.content_margin_right = 20
	sb_norm.content_margin_top = 10
	sb_norm.content_margin_bottom = 10
	sb_norm.shadow_color = Color(1.0, 0.78, 0.20, 0.38)
	sb_norm.shadow_size = 12
	sb_norm.shadow_offset = Vector2(0, 3)

	var sb_hov := sb_norm.duplicate() as StyleBoxFlat
	sb_hov.bg_color = COLOR_ORO_HOVER
	sb_hov.border_color = Color(1.0, 0.99, 0.90, 1.0)
	sb_hov.shadow_size = 16

	var sb_press := sb_norm.duplicate() as StyleBoxFlat
	sb_press.bg_color = COLOR_ORO_PRESSED
	sb_press.shadow_size = 4

	var sb_dis := sb_norm.duplicate() as StyleBoxFlat
	sb_dis.bg_color = Color(0.35, 0.32, 0.24, 0.45)
	sb_dis.border_color = Color(0.6, 0.55, 0.4, 0.3)
	sb_dis.shadow_size = 0

	btn.add_theme_stylebox_override(&"normal", sb_norm)
	btn.add_theme_stylebox_override(&"hover", sb_hov)
	btn.add_theme_stylebox_override(&"focus", sb_hov)
	btn.add_theme_stylebox_override(&"pressed", sb_press)
	btn.add_theme_stylebox_override(&"disabled", sb_dis)

static func aplicar_boton_vidrio(
	btn: Button,
	radio: int = 24,
	acento_borde: Color = COLOR_VIDRIO_BORDER,
	bg_color: Color = COLOR_VIDRIO_BG
) -> void:
	if not is_instance_valid(btn):
		return
	btn.add_theme_font_override(&"font", obtener_fuente_ui_bold())
	btn.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override(&"font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override(&"font_focus_color", Color(1.0, 0.96, 0.78, 1.0))
	btn.add_theme_color_override(&"font_pressed_color", Color(0.88, 0.94, 1.0, 1.0))
	btn.add_theme_color_override(&"font_disabled_color", Color(0.65, 0.70, 0.78, 0.5))
	btn.add_theme_color_override(&"font_outline_color", Color(0.02, 0.04, 0.08, 0.65))
	btn.add_theme_constant_override(&"outline_size", 2)

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = bg_color
	sb_norm.border_color = acento_borde
	sb_norm.set_border_width_all(2)
	sb_norm.set_corner_radius_all(radio)
	sb_norm.content_margin_left = 18
	sb_norm.content_margin_right = 18
	sb_norm.content_margin_top = 8
	sb_norm.content_margin_bottom = 8
	sb_norm.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sb_norm.shadow_size = 8
	sb_norm.shadow_offset = Vector2(0, 3)

	var sb_hov := sb_norm.duplicate() as StyleBoxFlat
	sb_hov.bg_color = Color(0.24, 0.28, 0.38, 0.56)
	sb_hov.border_color = COLOR_VIDRIO_BORDER_HOVER
	sb_hov.shadow_size = 12

	var sb_press := sb_norm.duplicate() as StyleBoxFlat
	sb_press.bg_color = COLOR_VIDRIO_PRESSED
	sb_press.shadow_size = 3

	var sb_dis := sb_norm.duplicate() as StyleBoxFlat
	sb_dis.bg_color = COLOR_VIDRIO_DISABLED
	sb_dis.border_color = Color(1.0, 1.0, 1.0, 0.16)
	sb_dis.shadow_size = 0

	btn.add_theme_stylebox_override(&"normal", sb_norm)
	btn.add_theme_stylebox_override(&"hover", sb_hov)
	btn.add_theme_stylebox_override(&"focus", sb_hov)
	btn.add_theme_stylebox_override(&"pressed", sb_press)
	btn.add_theme_stylebox_override(&"disabled", sb_dis)

static func aplicar_pill_hud(ctrl: Control, radio: int = 22) -> void:
	if not is_instance_valid(ctrl):
		return
	ctrl.set_meta("estilo_personalizado", true)
	if ctrl is Button:
		aplicar_boton_vidrio(ctrl as Button, radio, Color(1.0, 1.0, 1.0, 0.48), Color(0.14, 0.17, 0.25, 0.34))
	elif ctrl is PanelContainer or ctrl is Panel:
		var sb := crear_panel_vidrio(radio, 0.34, Color(0.14, 0.17, 0.25), Color(1.0, 1.0, 1.0, 0.48), 2)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		ctrl.add_theme_stylebox_override(&"panel", sb)

static func aplicar_input_vidrio(le: LineEdit) -> void:
	if not is_instance_valid(le):
		return
	le.add_theme_font_override(&"font", obtener_fuente_ui())
	le.add_theme_color_override(&"font_color", Color(0.96, 0.98, 1.0, 1.0))
	le.add_theme_color_override(&"font_placeholder_color", Color(0.72, 0.78, 0.90, 0.65))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.72)
	sb.border_color = Color(0.70, 0.84, 1.0, 0.40)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	var sb_focus := sb.duplicate() as StyleBoxFlat
	sb_focus.border_color = Color(0.95, 0.85, 0.45, 0.90)
	le.add_theme_stylebox_override(&"normal", sb)
	le.add_theme_stylebox_override(&"focus", sb_focus)

static func aplicar_lista_vidrio(il: ItemList) -> void:
	if not is_instance_valid(il):
		return
	il.add_theme_font_override(&"font", obtener_fuente_ui())
	il.add_theme_color_override(&"font_color", Color(0.95, 0.97, 1.0, 0.95))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.66)
	sb.border_color = Color(0.70, 0.84, 1.0, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	il.add_theme_stylebox_override(&"panel", sb)

static func aplicar_slider_vidrio(sl: HSlider) -> void:
	if not is_instance_valid(sl):
		return
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.08, 0.11, 0.18, 0.75)
	sb_bg.border_color = Color(1.0, 1.0, 1.0, 0.30)
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(6)
	sb_bg.content_margin_top = 5
	sb_bg.content_margin_bottom = 5

	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = COLOR_ORO_FILL
	sb_fill.set_corner_radius_all(6)
	sb_fill.content_margin_top = 5
	sb_fill.content_margin_bottom = 5

	sl.add_theme_stylebox_override(&"slider", sb_bg)
	sl.add_theme_stylebox_override(&"grabber_area", sb_fill)
	sl.add_theme_stylebox_override(&"grabber_area_highlight", sb_fill)

static func estilar_label(lbl: Label) -> void:
	if not is_instance_valid(lbl) or lbl.has_meta("estilo_personalizado"):
		return
	lbl.add_theme_font_override(&"font", obtener_fuente_ui())
	if not lbl.has_theme_color_override(&"font_color"):
		lbl.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
	lbl.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.08, 0.70))
	lbl.add_theme_constant_override(&"outline_size", 2)
	lbl.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.35))
	lbl.add_theme_constant_override(&"shadow_offset_x", 1)
	lbl.add_theme_constant_override(&"shadow_offset_y", 2)

static func estilar_arbol(nodo: Node) -> void:
	if not is_instance_valid(nodo):
		return
	if nodo.has_meta("estilo_personalizado"):
		return

	if nodo is Label:
		estilar_label(nodo as Label)
	elif nodo is CheckButton:
		var cb := nodo as CheckButton
		cb.add_theme_font_override(&"font", obtener_fuente_ui())
		cb.add_theme_color_override(&"font_color", Color(0.95, 0.97, 1.0, 1.0))
		cb.add_theme_color_override(&"font_outline_color", Color(0.02, 0.03, 0.08, 0.8))
		cb.add_theme_constant_override(&"outline_size", 3)
	elif nodo is OptionButton:
		aplicar_boton_vidrio(nodo as Button, 16, Color(0.75, 0.88, 1.0, 0.45), Color(0.10, 0.14, 0.22, 0.56))
	elif nodo is Button:
		var btn := nodo as Button
		if btn.name == "BtnJugar" or btn.name == "BtnModoOnline" or btn.name == "BtnIniciar" or btn.name == "BtnSiguiente":
			aplicar_boton_primario_dorado(btn, 26)
		else:
			aplicar_boton_vidrio(btn, 24)
	elif nodo is LineEdit:
		aplicar_input_vidrio(nodo as LineEdit)
	elif nodo is ItemList:
		aplicar_lista_vidrio(nodo as ItemList)
	elif nodo is HSlider:
		aplicar_slider_vidrio(nodo as HSlider)
	elif nodo is Panel or nodo is PanelContainer:
		if nodo.name == "PanelPrincipal":
			var sb_dock := crear_panel_vidrio(30, 0.28, Color(0.10, 0.12, 0.18), Color(1.0, 1.0, 1.0, 0.45), 2)
			sb_dock.content_margin_left = 16
			sb_dock.content_margin_right = 16
			sb_dock.content_margin_top = 18
			sb_dock.content_margin_bottom = 18
			nodo.add_theme_stylebox_override(&"panel", sb_dock)
		elif nodo.name != "Background" and nodo.name != "FondoMenu3D":
			nodo.add_theme_stylebox_override(&"panel", crear_panel_submenu(26))

	for hijo in nodo.get_children():
		estilar_arbol(hijo)
