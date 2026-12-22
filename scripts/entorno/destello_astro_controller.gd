extends Node3D
class_name DestelloAstroController

## ==============================================================================
## CONTROLADOR DE SOLAR FLARE Y LUNAR FLARE (PROYECTO LIMBO)
## Renderiza un quad fullscreen 3D con shader aditivo que muestrea el depth buffer
## de la GPU para ocluir el destello con precisión de píxel tras hojas, troncos,
## rocas, islas y personajes.
## ==============================================================================

const SHADER_DESTELLO: Shader = preload("res://shaders/efectos/destello_astro.gdshader")
const DIR_SOL_DEFAULT: Vector3 = Vector3(0.50, 0.20, -0.84)

var intensidad_solar: float = 0.72
var intensidad_lunar: float = 0.62

var _world_env: WorldEnvironment = null
var _luz_dir: DirectionalLight3D = null
var _quad_mesh: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _visibilidad_actual: float = 0.0
var _factor_luna_actual: float = 0.0
var _es_luna_objetivo: bool = false

func configurar(world_env: WorldEnvironment, int_solar: float = 0.72, int_lunar: float = 0.62) -> void:
	_world_env = world_env
	intensidad_solar = int_solar
	intensidad_lunar = int_lunar

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_mat = ShaderMaterial.new()
	_mat.shader = SHADER_DESTELLO
	_mat.render_priority = 127
	_mat.set_shader_parameter("intensidad", 0.0)
	_mat.set_shader_parameter("factor_luna", 0.0)

	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)

	_quad_mesh = MeshInstance3D.new()
	_quad_mesh.name = "QuadDestelloAstro"
	_quad_mesh.mesh = qm
	_quad_mesh.material_override = _mat
	_quad_mesh.extra_cull_margin = 16384.0
	_quad_mesh.ignore_occlusion_culling = true
	_quad_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad_mesh.layers = 1048575
	_quad_mesh.top_level = true
	_quad_mesh.visible = false
	_quad_mesh.add_to_group("sin_culling_distancia")
	add_child(_quad_mesh)

	var red_mgr := get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr):
		if red_mgr.has_signal("reino_cambiado") and not red_mgr.reino_cambiado.is_connected(_on_reino_cambiado):
			red_mgr.reino_cambiado.connect(_on_reino_cambiado)
		if red_mgr.has_method("es_reino_espiritual_activo"):
			_es_luna_objetivo = bool(red_mgr.es_reino_espiritual_activo())
			_factor_luna_actual = 1.0 if _es_luna_objetivo else 0.0

func _on_reino_cambiado(es_fantasma: bool) -> void:
	_es_luna_objetivo = es_fantasma

func _obtener_luz_direccional() -> DirectionalLight3D:
	if is_instance_valid(_luz_dir):
		return _luz_dir
	var escena := get_tree().current_scene if get_tree() else null
	if is_instance_valid(escena):
		for nodo in escena.find_children("*", "DirectionalLight3D", true, false):
			if nodo is DirectionalLight3D:
				_luz_dir = nodo as DirectionalLight3D
				return _luz_dir
	return null

func _process(delta: float) -> void:
	if not is_instance_valid(_quad_mesh) or not is_instance_valid(_mat):
		return

	var cam := get_viewport().get_camera_3d()
	if not is_instance_valid(cam):
		_quad_mesh.visible = false
		return

	# Priorizar el entorno de la cámara (el Fantasma asigna entorno_fantasma a su cámara)
	var env_activo: Environment = null
	if cam.environment != null and cam.environment.sky != null:
		env_activo = cam.environment
	elif is_instance_valid(_world_env) and _world_env.environment != null:
		env_activo = _world_env.environment

	var sky_mat: ShaderMaterial = null
	if env_activo != null and env_activo.sky != null and env_activo.sky.sky_material is ShaderMaterial:
		sky_mat = env_activo.sky.sky_material as ShaderMaterial

	var es_luna: bool = _es_luna_objetivo
	if sky_mat != null:
		var param_luna = sky_mat.get_shader_parameter("modo_luna")
		if param_luna != null:
			es_luna = bool(param_luna)
	_factor_luna_actual = move_toward(_factor_luna_actual, 1.0 if es_luna else 0.0, delta * 3.5)

	var usar_custom: bool = true
	if sky_mat != null:
		var param_custom = sky_mat.get_shader_parameter("usar_direccion_personalizada")
		if param_custom != null:
			usar_custom = bool(param_custom)

	var dir_astro: Vector3 = DIR_SOL_DEFAULT
	if usar_custom:
		if sky_mat != null:
			var param_dir = sky_mat.get_shader_parameter("direccion_sol_personalizada")
			if param_dir is Vector3:
				dir_astro = param_dir as Vector3
	else:
		var luz := _obtener_luz_direccional()
		if is_instance_valid(luz):
			dir_astro = luz.global_transform.basis.z

	if dir_astro.length_squared() > 0.0001:
		dir_astro = dir_astro.normalized()
	else:
		dir_astro = DIR_SOL_DEFAULT.normalized()

	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var alineacion: float = cam_fwd.dot(dir_astro)
	var uv_astro := Vector2(0.5, 0.5)
	var fade_pantalla: float = 0.0

	if alineacion > 0.05:
		var pos_px: Vector2 = cam.unproject_position(cam.global_position + dir_astro * 1000.0)
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		uv_astro = Vector2(pos_px.x / maxf(vp_size.x, 1.0), pos_px.y / maxf(vp_size.y, 1.0))
		var dist_borde: float = maxf(absf(uv_astro.x - 0.5), absf(uv_astro.y - 0.5))
		fade_pantalla = (1.0 - smoothstep(0.42, 0.82, dist_borde)) * smoothstep(0.08, 0.35, alineacion)

	_visibilidad_actual = lerpf(_visibilidad_actual, fade_pantalla, clampf(delta * 9.0, 0.0, 1.0))

	var factor_gfx: float = 1.0
	var gfx := get_node_or_null("/root/GraphicsConfigManager")
	if is_instance_valid(gfx) and "glow_activo" in gfx and not bool(gfx.glow_activo):
		factor_gfx = 0.75

	var intensidad_final: float = _visibilidad_actual * lerpf(intensidad_solar, intensidad_lunar, _factor_luna_actual) * factor_gfx
	if intensidad_final <= 0.002:
		_quad_mesh.visible = false
		return

	var vp_rect_size: Vector2 = get_viewport().get_visible_rect().size
	var aspecto: float = vp_rect_size.x / maxf(vp_rect_size.y, 1.0)
	_quad_mesh.global_position = cam.global_position
	_quad_mesh.visible = true
	_mat.set_shader_parameter("posicion_astro", uv_astro)
	_mat.set_shader_parameter("intensidad", intensidad_final)
	_mat.set_shader_parameter("factor_luna", _factor_luna_actual)
	_mat.set_shader_parameter("relacion_aspecto", aspecto)
