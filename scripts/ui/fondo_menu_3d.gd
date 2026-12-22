extends Control
class_name FondoMenu3D

const MAT_VIVO_CUERPO: Material = preload("res://assets/materiales/personajes/m_vivo_cuerpo.tres")
const MAT_FANTASMA_CUERPO: Material = preload("res://assets/materiales/personajes/m_fantasma_cuerpo.tres")
const RIFT_SHADER: Shader = preload("res://shaders/ui/fondo_menu_rift.gdshader")
const DURACION_CICLO_IDLE: float = 38.0 / 30.0

@onready var viewport_vivo: SubViewport = $ViewportVivo
@onready var viewport_fantasma: SubViewport = $ViewportFantasma
@onready var rift_compositor: ColorRect = $RiftCompositor

var _cam_vivo: Camera3D
var _cam_fantasma: Camera3D
var _cam_vivo_base_pos: Vector3 = Vector3(0.0, 1.85, 7.2)
var _cam_fantasma_base_pos: Vector3 = Vector3(0.0, 1.85, 7.2)
var _cam_vivo_base_basis: Basis = Basis.IDENTITY
var _cam_fantasma_base_basis: Basis = Basis.IDENTITY

var _vivo_model: Node3D
var _fantasma_model: Node3D
var _anim_vivo: AnimationPlayer
var _anim_fantasma: AnimationPlayer
var _helper_vivo: AnimacionPersonajeHelper
var _helper_fantasma: AnimacionPersonajeHelper

var _interaccion_actual: String = ""
var _ultima_interaccion: String = ""
var _tiempo_interaccion_restante: float = 0.0
var _tiempo_proxima_interaccion: float = 2.4
var _primera_interaccion_hecha: bool = false
var _nombre_idle_vivo: String = "Idle"
var _nombre_idle_fantasma: String = "Idle"
var _fantasma_base_y: float = 0.98
var _vivo_base_scale: Vector3 = Vector3.ONE
var _fantasma_base_scale: Vector3 = Vector3.ONE
var _seleccion_tween: Tween

var _tiempo: float = 0.0
var _parallax_actual: Vector2 = Vector2.ZERO
var _parallax_objetivo: Vector2 = Vector2.ZERO

var _rift_mat: ShaderMaterial
var _dim_tween: Tween
var _rift_tween: Tween
var _cam_vivo_offset_x: float = 0.0
var _cam_vivo_offset_tween: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_configurar_viewports()
	_vincular_escena_vivo()
	_vincular_escena_fantasma()
	_on_viewport_size_changed()
	_configurar_compositor()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	var win := get_window()
	if is_instance_valid(win) and not win.size_changed.is_connected(_on_viewport_size_changed):
		win.size_changed.connect(_on_viewport_size_changed)
	var gfx = get_node_or_null("/root/GraphicsConfigManager")
	if is_instance_valid(gfx) and gfx.has_signal("configuracion_grafica_cambiada"):
		if not gfx.configuracion_grafica_cambiada.is_connected(_on_graficos_cambiados):
			gfx.configuracion_grafica_cambiada.connect(_on_graficos_cambiados)
	call_deferred("_on_viewport_size_changed")

func _on_graficos_cambiados() -> void:
	_configurar_viewports()
	_on_viewport_size_changed()

func _configurar_viewports() -> void:
	var gfx = get_node_or_null("/root/GraphicsConfigManager")
	var modo_msaa: int = Viewport.MSAA_DISABLED
	if is_instance_valid(gfx):
		if gfx.msaa == 1:
			modo_msaa = Viewport.MSAA_2X
		elif gfx.msaa == 2:
			modo_msaa = Viewport.MSAA_4X
	for vp in [viewport_vivo, viewport_fantasma]:
		if is_instance_valid(vp):
			vp.own_world_3d = true
			if vp.msaa_3d != modo_msaa:
				vp.msaa_3d = modo_msaa
			vp.scaling_3d_scale = 1.0
			vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			vp.handle_input_locally = false
			if is_instance_valid(gfx) and gfx.has_method("aplicar_a_escena"):
				gfx.aplicar_a_escena(vp)

static func _alinear_multiplo_8(valor: int, minimo: int, maximo: int) -> int:
	var alineado: int = (valor + 4) & ~7
	return clampi(alineado, minimo, maximo)

func _on_viewport_size_changed() -> void:
	var root_vp := get_viewport()
	if not is_instance_valid(root_vp):
		return
	var win_size := Vector2.ZERO
	if DisplayServer.get_name() != "headless":
		win_size = Vector2(DisplayServer.window_get_size())
	if win_size.x < 100.0 or win_size.y < 100.0:
		win_size = Vector2(root_vp.get_visible_rect().size)
	if win_size.x < 100.0 or win_size.y < 100.0:
		win_size = Vector2(1080.0, 720.0)
	var es_movil := (OS.get_name() == "Android" or OS.get_name() == "iOS")
	var escala: float = 1.0
	var gfx = get_node_or_null("/root/GraphicsConfigManager")
	if is_instance_valid(gfx):
		escala = clampf(float(gfx.escala_render), 0.5, 1.0 if es_movil else 2.0)
	var target_w: int = clampi(int(round(win_size.x * escala)), 640, 3840)
	var target_h: int = clampi(int(round(win_size.y * escala)), 360, 2160)
	if es_movil:
		# Alinear a múltiplos de 8 para evitar bandas corruptas en render targets Vulkan Mobile (Adreno UBWC / Mali AFBC)
		target_w = _alinear_multiplo_8(target_w, 640, 3840)
		target_h = _alinear_multiplo_8(target_h, 360, 2160)
	var target_size := Vector2i(target_w, target_h)
	var cambio_tamano := false
	if is_instance_valid(viewport_vivo) and viewport_vivo.size != target_size:
		viewport_vivo.size = target_size
		cambio_tamano = true
	if is_instance_valid(viewport_fantasma) and viewport_fantasma.size != target_size:
		viewport_fantasma.size = target_size
		cambio_tamano = true
	if cambio_tamano and is_instance_valid(_rift_mat):
		if is_instance_valid(viewport_vivo):
			_rift_mat.set_shader_parameter("tex_vivo", viewport_vivo.get_texture())
		if is_instance_valid(viewport_fantasma):
			_rift_mat.set_shader_parameter("tex_fantasma", viewport_fantasma.get_texture())

func _configurar_compositor() -> void:
	_rift_mat = ShaderMaterial.new()
	_rift_mat.shader = RIFT_SHADER
	if is_instance_valid(viewport_vivo):
		_rift_mat.set_shader_parameter("tex_vivo", viewport_vivo.get_texture())
	if is_instance_valid(viewport_fantasma):
		_rift_mat.set_shader_parameter("tex_fantasma", viewport_fantasma.get_texture())
	_rift_mat.set_shader_parameter("rift_pos", 0.63)
	_rift_mat.set_shader_parameter("dim_amount", 0.0)
	if is_instance_valid(rift_compositor):
		rift_compositor.material = _rift_mat
		rift_compositor.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _vincular_escena_vivo() -> void:
	if not is_instance_valid(viewport_vivo):
		return
	var esc := viewport_vivo.get_node_or_null("EscenaVivo3D") as Node3D
	if not is_instance_valid(esc):
		return

	_cam_vivo = esc.get_node_or_null("Camera3D") as Camera3D
	if is_instance_valid(_cam_vivo):
		_cam_vivo_base_pos = _cam_vivo.position
		_cam_vivo_base_basis = _cam_vivo.basis
		_cam_vivo.current = true

	_vivo_model = esc.get_node_or_null("PersonajeVivo") as Node3D
	if is_instance_valid(_vivo_model):
		_vivo_base_scale = _vivo_model.scale
		var mesh_vivo := _vivo_model.find_child("Cubo_024", true, false) as MeshInstance3D
		if mesh_vivo:
			mesh_vivo.set_surface_override_material(1, MAT_VIVO_CUERPO)
		_anim_vivo = _vivo_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var skel_vivo := _vivo_model.find_child("Skeleton3D", true, false) as Skeleton3D
		_helper_vivo = AnimacionPersonajeHelper.new()
		_helper_vivo.configurar_parpadeo(_vivo_model, 0, Vector3(0.0, -0.075, 0.855), 0.307, 0.50, 0.50)
		if is_instance_valid(_anim_vivo) and is_instance_valid(skel_vivo):
			AnimacionPersonajeHelper.registrar_animaciones_vivo(_anim_vivo, skel_vivo)
			_helper_vivo.configurar_fidgets(["idle_mirar", "idle_pie", "idle_estirar"])
		_nombre_idle_vivo = _configurar_y_reproducir_idle(_anim_vivo, ["Idle", "Idle_002"])

func _vincular_escena_fantasma() -> void:
	if not is_instance_valid(viewport_fantasma):
		return
	var esc := viewport_fantasma.get_node_or_null("EscenaFantasma3D") as Node3D
	if not is_instance_valid(esc):
		return

	_cam_fantasma = esc.get_node_or_null("Camera3D") as Camera3D
	if is_instance_valid(_cam_fantasma):
		_cam_fantasma_base_pos = _cam_fantasma.position
		_cam_fantasma_base_basis = _cam_fantasma.basis
		_cam_fantasma.current = true

	_fantasma_model = esc.get_node_or_null("PersonajeFantasma") as Node3D
	if is_instance_valid(_fantasma_model):
		_fantasma_base_y = _fantasma_model.position.y
		_fantasma_base_scale = _fantasma_model.scale
		var mesh_fant := _fantasma_model.find_child("Cubo_009", true, false) as MeshInstance3D
		if mesh_fant:
			mesh_fant.set_surface_override_material(0, MAT_FANTASMA_CUERPO)
		_anim_fantasma = _fantasma_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var skel_fant := _fantasma_model.find_child("Skeleton3D", true, false) as Skeleton3D
		_helper_fantasma = AnimacionPersonajeHelper.new()
		_helper_fantasma.configurar_parpadeo(_fantasma_model, 1, Vector3(0.005, -0.080, 0.855), 0.275, 0.294, 0.706)
		if is_instance_valid(_anim_fantasma) and is_instance_valid(skel_fant):
			AnimacionPersonajeHelper.registrar_animaciones_fantasma(_anim_fantasma, skel_fant)
			_helper_fantasma.configurar_fidgets(["idle_mirar", "idle_saludo", "idle_bostezo_flote"])
		_nombre_idle_fantasma = _configurar_y_reproducir_idle(_anim_fantasma, ["Idle", "Idle_001", "Idle.001"])

func _resolver_nombre_animacion(anim: AnimationPlayer, candidatos: Array[String]) -> String:
	if not is_instance_valid(anim):
		return ""
	for c in candidatos:
		if anim.has_animation(c):
			return c
	var lista := anim.get_animation_list()
	for c in candidatos:
		var c_norm := c.to_lower().replace(".", "_").replace(" ", "_")
		for anim_nom in lista:
			if anim_nom.to_lower().replace(".", "_").replace(" ", "_") == c_norm:
				return anim_nom
	return ""

func _configurar_y_reproducir_idle(anim: AnimationPlayer, candidatos: Array[String]) -> String:
	if not is_instance_valid(anim):
		return "Idle"
	var nombre := _resolver_nombre_animacion(anim, candidatos)
	if not nombre.is_empty() and anim.has_animation(nombre):
		var a := anim.get_animation(nombre)
		if a:
			a.loop_mode = Animation.LOOP_LINEAR
			a.length = DURACION_CICLO_IDLE
		anim.play(nombre)
		return nombre
	return "Idle"

func _process(delta: float) -> void:
	_tiempo += delta

	# Parallax sutil del ratón
	var vp := get_viewport()
	if is_instance_valid(vp):
		var rect := vp.get_visible_rect()
		if rect.size.x > 0 and rect.size.y > 0:
			var m_norm := (vp.get_mouse_position() / rect.size) - Vector2(0.5, 0.5)
			_parallax_objetivo = m_norm.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) * Vector2(0.22, -0.10)
	_parallax_actual = _parallax_actual.lerp(_parallax_objetivo, clampf(delta * 3.5, 0.0, 1.0))

	var breath := Vector3(sin(_tiempo * 0.45) * 0.05, cos(_tiempo * 0.6) * 0.035, 0.0)
	var offset_cam := Vector3(_parallax_actual.x, _parallax_actual.y, 0.0) + breath

	if is_instance_valid(_cam_vivo):
		_cam_vivo.position = _cam_vivo_base_pos + offset_cam + Vector3(_cam_vivo_offset_x, 0.0, 0.0)
		_cam_vivo.basis = _cam_vivo_base_basis
	if is_instance_valid(_cam_fantasma):
		_cam_fantasma.position = _cam_fantasma_base_pos + offset_cam
		_cam_fantasma.basis = _cam_fantasma_base_basis

	if _helper_vivo != null:
		_helper_vivo.actualizar_parpadeo(delta)
	if _helper_fantasma != null:
		_helper_fantasma.actualizar_parpadeo(delta)

	_actualizar_animaciones_personajes(delta)

	if is_instance_valid(_fantasma_model):
		_fantasma_model.position.y = _fantasma_base_y + sin(_tiempo * 1.9) * 0.07

func _actualizar_animaciones_personajes(delta: float) -> void:
	if not _interaccion_actual.is_empty():
		_tiempo_interaccion_restante -= delta
		if _tiempo_interaccion_restante <= 0.0:
			_interaccion_actual = ""
			_tiempo_proxima_interaccion = randf_range(7.5, 11.5)
			if is_instance_valid(_anim_vivo) and _anim_vivo.has_animation(_nombre_idle_vivo):
				_anim_vivo.play(_nombre_idle_vivo, 0.22)
			if is_instance_valid(_anim_fantasma) and _anim_fantasma.has_animation(_nombre_idle_fantasma):
				_anim_fantasma.play(_nombre_idle_fantasma, 0.22)
			if _helper_vivo != null:
				_helper_vivo.cancelar_fidget()
			if _helper_fantasma != null:
				_helper_fantasma.cancelar_fidget()
		return

	# Fidgets independientes de reposo
	if _helper_vivo != null and is_instance_valid(_anim_vivo):
		var fidget_v := _helper_vivo.actualizar_fidget_idle(delta, _anim_vivo)
		if not fidget_v.is_empty() and _anim_vivo.current_animation != fidget_v:
			_anim_vivo.play(fidget_v, 0.18)
		elif fidget_v.is_empty() and (_anim_vivo.current_animation != _nombre_idle_vivo or not _anim_vivo.is_playing()) and _anim_vivo.has_animation(_nombre_idle_vivo):
			_anim_vivo.play(_nombre_idle_vivo, 0.22)

	if _helper_fantasma != null and is_instance_valid(_anim_fantasma):
		var fidget_f := _helper_fantasma.actualizar_fidget_idle(delta, _anim_fantasma)
		if not fidget_f.is_empty() and _anim_fantasma.current_animation != fidget_f:
			_anim_fantasma.play(fidget_f, 0.18)
		elif fidget_f.is_empty() and (_anim_fantasma.current_animation != _nombre_idle_fantasma or not _anim_fantasma.is_playing()) and _anim_fantasma.has_animation(_nombre_idle_fantasma):
			_anim_fantasma.play(_nombre_idle_fantasma, 0.22)

	# Interacción sincronizada de pareja a través de la grieta
	_tiempo_proxima_interaccion -= delta
	if _tiempo_proxima_interaccion <= 0.0:
		var anim_pareja := _elegir_interaccion_pareja()
		_interaccion_actual = anim_pareja
		_ultima_interaccion = anim_pareja
		_tiempo_interaccion_restante = float(AnimacionPersonajeHelper.DURACIONES_INTERACCION_PAREJA.get(anim_pareja, 2.8))
		if is_instance_valid(_anim_vivo) and _anim_vivo.has_animation(anim_pareja):
			if _helper_vivo != null:
				_helper_vivo.cancelar_fidget()
			_anim_vivo.play(anim_pareja, 0.18)
			_anim_vivo.seek(0.0, true)
		if is_instance_valid(_anim_fantasma) and _anim_fantasma.has_animation(anim_pareja):
			if _helper_fantasma != null:
				_helper_fantasma.cancelar_fidget()
			_anim_fantasma.play(anim_pareja, 0.18)
			_anim_fantasma.seek(0.0, true)

func _elegir_interaccion_pareja() -> String:
	if not _primera_interaccion_hecha:
		_primera_interaccion_hecha = true
		return "pareja_saludo"
	var opciones: Array[String] = [
		"pareja_saludo",
		"pareja_susto_risa",
		"pareja_baile",
		"pareja_reverencia",
		"corazon_inicio"
	]
	var candidatas: Array[String] = []
	for op in opciones:
		if op != _ultima_interaccion:
			candidatas.append(op)
	return candidatas[randi() % candidatas.size()]

func set_submenu_dim(activo: bool, duracion: float = 0.32) -> void:
	if not is_instance_valid(_rift_mat):
		return
	if is_instance_valid(_dim_tween) and _dim_tween.is_running():
		_dim_tween.kill()
	var target := 1.0 if activo else 0.0
	_dim_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dim_tween.tween_method(func(v: float):
		if is_instance_valid(_rift_mat):
			_rift_mat.set_shader_parameter("dim_amount", v)
	, float(_rift_mat.get_shader_parameter("dim_amount")), target, duracion)

func set_rift_focus(pos: float, duracion: float = 0.45) -> void:
	if not is_instance_valid(_rift_mat):
		return
	if is_instance_valid(_rift_tween) and _rift_tween.is_running():
		_rift_tween.kill()
	_rift_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_rift_tween.tween_method(func(v: float):
		if is_instance_valid(_rift_mat):
			_rift_mat.set_shader_parameter("rift_pos", v)
	, float(_rift_mat.get_shader_parameter("rift_pos")), clampf(pos, 0.0, 1.0), duracion)

func set_vivo_selector_offset(offset_x: float, duracion: float = 0.40) -> void:
	if is_instance_valid(_cam_vivo_offset_tween) and _cam_vivo_offset_tween.is_running():
		_cam_vivo_offset_tween.kill()
	_cam_vivo_offset_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_cam_vivo_offset_tween.tween_property(self, "_cam_vivo_offset_x", offset_x, duracion)

func reproducir_animacion_seleccion(personaje: String) -> void:
	var es_vivo := (personaje == "jugador")
	var anim_player := _anim_vivo if es_vivo else _anim_fantasma
	var modelo := _vivo_model if es_vivo else _fantasma_model
	var helper := _helper_vivo if es_vivo else _helper_fantasma
	var base_scale := _vivo_base_scale if es_vivo else _fantasma_base_scale

	if helper != null:
		helper.cancelar_fidget()

	if is_instance_valid(anim_player):
		var candidatos: Array[String] = []
		if es_vivo:
			candidatos = ["pareja_saludo", "idle_estirar", "pareja_baile"]
		else:
			candidatos = ["pareja_saludo", "idle_saludo", "pareja_baile"]
		var anim_elegida := _resolver_nombre_animacion(anim_player, candidatos)
		if not anim_elegida.is_empty():
			_interaccion_actual = anim_elegida
			_tiempo_interaccion_restante = 1.9
			anim_player.play(anim_elegida, 0.12)
			anim_player.seek(0.0, true)

	if is_instance_valid(modelo):
		if is_instance_valid(_seleccion_tween) and _seleccion_tween.is_running():
			_seleccion_tween.kill()
		modelo.scale = base_scale
		_seleccion_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_seleccion_tween.tween_property(modelo, "scale", base_scale * Vector3(1.12, 0.92, 1.12), 0.10)
		_seleccion_tween.tween_property(modelo, "scale", base_scale * Vector3(0.96, 1.10, 0.96), 0.12)
		_seleccion_tween.tween_property(modelo, "scale", base_scale, 0.16)
