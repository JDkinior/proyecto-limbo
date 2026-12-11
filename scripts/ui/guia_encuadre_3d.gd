@tool
extends MeshInstance3D
class_name GuiaEncuadre3D

const SHADER_GUIA: Shader = preload("res://shaders/ui/guia_encuadre_3d.gdshader")

@export var mostrar_guia_en_editor: bool = true:
	set(v):
		mostrar_guia_en_editor = v
		_actualizar_guia()

@export var es_lado_fantasma: bool = false:
	set(v):
		es_lado_fantasma = v
		_actualizar_guia()

@export_range(0.0, 1.0, 0.01) var rift_pos: float = 0.63:
	set(v):
		rift_pos = v
		_actualizar_guia()

func _ready() -> void:
	if not Engine.is_editor_hint():
		visible = false
		queue_free()
		return
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_actualizar_guia()

func _actualizar_guia() -> void:
	if not Engine.is_editor_hint():
		visible = false
		return
	visible = mostrar_guia_en_editor
	if not visible:
		return

	var cam := get_parent() as Camera3D
	var fov_deg := cam.fov if is_instance_valid(cam) else 44.0
	var dist := 1.2
	var alto := 2.0 * dist * tan(deg_to_rad(fov_deg * 0.5))
	var ancho := alto * (16.0 / 9.0)

	position = Vector3(0.0, 0.0, -dist)
	rotation = Vector3.ZERO
	scale = Vector3.ONE

	var qm := QuadMesh.new()
	qm.size = Vector2(ancho, alto)
	mesh = qm

	var mat := ShaderMaterial.new()
	mat.shader = SHADER_GUIA
	mat.render_priority = 100
	mat.set_shader_parameter("es_lado_fantasma", es_lado_fantasma)
	mat.set_shader_parameter("rift_pos", rift_pos)
	material_override = mat
