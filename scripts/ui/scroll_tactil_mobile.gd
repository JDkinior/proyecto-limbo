extends ScrollContainer
class_name ScrollTactilMobile

## ScrollContainer optimizado para móvil:
## - Permite arrastrar verticalmente con el dedo incluso sobre botones/labels hijos.
## - Cancela el clic de botón si el usuario realizó un gesto de desplazamiento.
## - Funciona con el árbol en pausa (PROCESS_MODE_ALWAYS).

const UMBRAL_ARRASTRE_PX: float = 12.0
const ANCHO_EXCLUSION_SCROLLBAR_PX: float = 26.0

var _dedo_activo: int = -1
var _pos_inicio: Vector2 = Vector2.ZERO
var _pos_anterior: Vector2 = Vector2.ZERO
var _arrastrando: bool = false
var _scroll_acumulado: float = 0.0
var _velocidad_y: float = 0.0
var _boton_tocado: BaseButton = null
var _suprimir_click_hasta_ms: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_deadzone = 14
	follow_focus = true
	if not child_entered_tree.is_connected(_on_child_entered_tree):
		child_entered_tree.connect(_on_child_entered_tree)
	preparar_hijos_tactiles()

func _on_child_entered_tree(nodo: Node) -> void:
	_preparar_nodo_recursivo(nodo)

func preparar_hijos_tactiles() -> void:
	for hijo in get_children():
		_preparar_nodo_recursivo(hijo)

func _preparar_nodo_recursivo(nodo: Node) -> void:
	if nodo is VScrollBar or nodo is HScrollBar:
		return
	if nodo is HSlider or nodo is LineEdit or nodo is TextEdit or nodo is OptionButton:
		return
	if nodo is Button or nodo is CheckButton or nodo is Label or nodo is Container or nodo is HSeparator:
		(nodo as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for nieto in nodo.get_children():
		_preparar_nodo_recursivo(nieto)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_velocidad_y = 0.0
		return
	if _dedo_activo != -1 and _arrastrando:
		return
	if absf(_velocidad_y) <= 8.0:
		_velocidad_y = 0.0
		return
	var antes: int = scroll_vertical
	_scroll_acumulado = float(scroll_vertical) - _velocidad_y * delta
	var max_scroll: int = _obtener_max_scroll_vertical()
	_scroll_acumulado = clampf(_scroll_acumulado, 0.0, float(max_scroll))
	scroll_vertical = int(round(_scroll_acumulado))
	if scroll_vertical == antes and (_scroll_acumulado <= 0.5 or _scroll_acumulado >= float(max_scroll) - 0.5):
		_velocidad_y = 0.0
	else:
		_velocidad_y = lerpf(_velocidad_y, 0.0, clampf(delta * 10.0, 0.0, 1.0))

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if Time.get_ticks_msec() <= _suprimir_click_hasta_ms and not mb.pressed:
			if get_global_rect().has_point(mb.position):
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _dedo_activo != -1:
				return
			var rect := get_global_rect()
			if not rect.has_point(st.position):
				return
			# Respetar la franja derecha reservada para la barra de desplazamiento
			var vbar := get_v_scroll_bar()
			if is_instance_valid(vbar) and vbar.visible and st.position.x >= rect.end.x - maxf(vbar.size.x + 8.0, ANCHO_EXCLUSION_SCROLLBAR_PX):
				return
			if _es_control_exclusivo_en_pos(st.position):
				return
			_dedo_activo = st.index
			_pos_inicio = st.position
			_pos_anterior = st.position
			_arrastrando = false
			_velocidad_y = 0.0
			_scroll_acumulado = float(scroll_vertical)
			_boton_tocado = _buscar_boton_en_pos(st.position)
		elif st.index == _dedo_activo:
			var estaba_arrastrando := _arrastrando
			_dedo_activo = -1
			_arrastrando = false
			_boton_tocado = null
			if estaba_arrastrando:
				_suprimir_click_hasta_ms = Time.get_ticks_msec() + 140
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != _dedo_activo:
			return
		var dist_y: float = absf(sd.position.y - _pos_inicio.y)
		if not _arrastrando and dist_y >= UMBRAL_ARRASTRE_PX:
			_arrastrando = true
			if is_instance_valid(_boton_tocado):
				if not _boton_tocado.disabled:
					_boton_tocado.disabled = true
					_boton_tocado.disabled = false
				_boton_tocado.release_focus()
		if _arrastrando:
			var dy: float = sd.position.y - _pos_anterior.y
			_pos_anterior = sd.position
			var max_scroll: int = _obtener_max_scroll_vertical()
			_scroll_acumulado = clampf(_scroll_acumulado - dy, 0.0, float(max_scroll))
			scroll_vertical = int(round(_scroll_acumulado))
			_velocidad_y = clampf(sd.velocity.y, -2400.0, 2400.0)
			get_viewport().set_input_as_handled()

func _obtener_max_scroll_vertical() -> int:
	var vbar := get_v_scroll_bar()
	if is_instance_valid(vbar):
		return maxi(0, int(vbar.max_value - vbar.page))
	return 0

func _es_control_exclusivo_en_pos(pos: Vector2) -> bool:
	return _buscar_control_exclusivo_rec(self, pos)

func _buscar_control_exclusivo_rec(nodo: Node, pos: Vector2) -> bool:
	for hijo in nodo.get_children():
		if hijo is Control and (hijo as Control).is_visible_in_tree():
			var ctrl := hijo as Control
			if (ctrl is HSlider or ctrl is LineEdit or ctrl is TextEdit or ctrl is OptionButton) and ctrl.get_global_rect().has_point(pos):
				return true
			if _buscar_control_exclusivo_rec(ctrl, pos):
				return true
	return false

func _buscar_boton_en_pos(pos: Vector2) -> BaseButton:
	return _buscar_boton_rec(self, pos)

func _buscar_boton_rec(nodo: Node, pos: Vector2) -> BaseButton:
	for hijo in nodo.get_children():
		if hijo is Control and (hijo as Control).is_visible_in_tree():
			var ctrl := hijo as Control
			if ctrl is BaseButton and not (ctrl is OptionButton) and ctrl.get_global_rect().has_point(pos):
				return ctrl as BaseButton
			var encontrado := _buscar_boton_rec(ctrl, pos)
			if is_instance_valid(encontrado):
				return encontrado
	return null
