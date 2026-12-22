@tool
extends WorldEnvironment
class_name ControladorEntornoVisual

## ==============================================================================
## CONTROLADOR DE ENTORNO Y PREVISUALIZADOR DE REINOS (PROYECTO LIMBO)
## Permite al diseñador alternar entre la atmósfera del Reino Vivo y el Reino
## Espiritual en el editor con un solo clic, incluyendo cielo, niebla, pasto
## y materiales espectrales de plataformas / islas flotantes, sin alterar el runtime.
## ==============================================================================

const ENTORNO_FANTASMA = preload("res://assets/materiales/entorno/entorno_fantasma.tres")
const MAT_ARBOL_TRONCO: Material = preload("res://assets/materiales/entorno/m_arbol_tronco.tres")
const MAT_FOLLAJE_BASE: Material = preload("res://assets/materiales/entorno/m_follaje_base.tres")
const MAT_FOLLAJE_HOJAS: Material = preload("res://assets/materiales/entorno/m_follaje_hojas.tres")
const MAT_HOJAS_PARTICULA: Material = preload("res://assets/materiales/entorno/m_hojas_particula.tres")
const DestelloAstroControllerScript = preload("res://scripts/entorno/destello_astro_controller.gd")

@export_group("Previsualización de Reino (Editor)")
## Activa el Reino Espiritual (cielo cian, niebla mística, pasto y plataformas espectrales) en el editor.
@export var previsualizar_reino_espiritual: bool = false:
	set(valor):
		previsualizar_reino_espiritual = valor
		if Engine.is_editor_hint():
			_actualizar_previsualizacion()
## Suaviza el bloom aditivo únicamente en el viewport del editor para evitar sobreexposición.
@export var suavizar_bloom_en_editor: bool = true:
	set(valor):
		suavizar_bloom_en_editor = valor
		if Engine.is_editor_hint():
			_actualizar_previsualizacion()

@export_group("Recursos del Nivel")
## Entorno asignado al Reino Vivo para este nivel. Si no se asigna, toma el actual.
@export var entorno_vivo: Environment = null:
	set(valor):
		entorno_vivo = valor
		_entorno_editor_vivo = null
		if Engine.is_editor_hint() and not previsualizar_reino_espiritual and entorno_vivo != null:
			_actualizar_previsualizacion()

@export_group("Destello Solar y Lunar")
## Activa el efecto de Solar Flare (Reino Vivo) y Lunar Flare (Reino Fantasma) alineado con el astro del cielo.
@export var habilitar_destello_astro: bool = true
@export_range(0.0, 2.0, 0.05) var intensidad_solar_flare: float = 0.72
@export_range(0.0, 2.0, 0.05) var intensidad_lunar_flare: float = 0.62

var _entorno_editor_vivo: Environment = null

func _ready() -> void:
	_asegurar_entorno_vivo()
	
	if Engine.is_editor_hint():
		_actualizar_previsualizacion()
	else:
		# En runtime consultar el reino espiritual activo (en multijugador el Fantasma ya arranca en su reino)
		var es_espiritual: bool = false
		var red_mgr = get_node_or_null("/root/RedManager")
		if is_instance_valid(red_mgr) and red_mgr.has_method("es_reino_espiritual_activo"):
			es_espiritual = red_mgr.es_reino_espiritual_activo()
		previsualizar_reino_espiritual = false
		_restaurar_reino_vivo()
		for mat_a in [MAT_ARBOL_TRONCO, MAT_FOLLAJE_BASE, MAT_FOLLAJE_HOJAS, MAT_HOJAS_PARTICULA]:
			if is_instance_valid(mat_a) and mat_a is ShaderMaterial:
				(mat_a as ShaderMaterial).set_shader_parameter("factor_fantasma", 1.0 if es_espiritual else 0.0)
		if es_espiritual and get_tree():
			for mm in get_tree().get_nodes_in_group("generador_pasto"):
				if mm is GeneradorPasto:
					var gen := mm as GeneradorPasto
					if gen.material_espiritual != null:
						gen.material_override = gen.material_espiritual
		if habilitar_destello_astro:
			var destello := DestelloAstroControllerScript.new()
			destello.name = "DestelloAstro"
			destello.configurar(self, intensidad_solar_flare, intensidad_lunar_flare)
			add_child(destello)

func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		if not previsualizar_reino_espiritual and is_instance_valid(entorno_vivo):
			environment = entorno_vivo
		_conmutar_arboles(false)
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		_actualizar_previsualizacion()

func _asegurar_entorno_vivo() -> void:
	if entorno_vivo == null and environment != null and environment != ENTORNO_FANTASMA and environment != _entorno_editor_vivo:
		entorno_vivo = environment

func _actualizar_previsualizacion() -> void:
	_asegurar_entorno_vivo()
	
	if previsualizar_reino_espiritual:
		environment = ENTORNO_FANTASMA
		_conmutar_pasto(true)
		_conmutar_islas(true)
		_conmutar_arboles(true)
	else:
		if Engine.is_editor_hint() and suavizar_bloom_en_editor:
			_aplicar_entorno_editor_vivo()
		else:
			_restaurar_reino_vivo()
		_conmutar_pasto(false)
		_conmutar_islas(false)
		_conmutar_arboles(false)

func _aplicar_entorno_editor_vivo() -> void:
	if not is_instance_valid(entorno_vivo):
		return
	if _entorno_editor_vivo == null:
		_entorno_editor_vivo = entorno_vivo.duplicate() as Environment
		if _entorno_editor_vivo == null:
			return
		_entorno_editor_vivo.glow_bloom = 0.0
		_entorno_editor_vivo.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		_entorno_editor_vivo.glow_intensity = 0.65
		_entorno_editor_vivo.glow_strength = 0.85
		_entorno_editor_vivo.glow_hdr_threshold = 1.05
		_entorno_editor_vivo.glow_hdr_scale = 2.0
	environment = _entorno_editor_vivo

func _restaurar_reino_vivo() -> void:
	if is_instance_valid(entorno_vivo):
		environment = entorno_vivo

func _conmutar_pasto(es_espiritual: bool) -> void:
	var escena_raiz := _obtener_raiz_escena()
	if not is_instance_valid(escena_raiz):
		return
		
	var multimeshes := escena_raiz.find_children("*", "MultiMeshInstance3D", true, false)
	for mm in multimeshes:
		if mm is GeneradorPasto:
			var gen := mm as GeneradorPasto
			if es_espiritual and gen.material_espiritual != null:
				gen.material_override = gen.material_espiritual
			elif not es_espiritual and gen.material_fisico != null:
				gen.material_override = gen.material_fisico
			if gen.has_method("_actualizar_material_flores"):
				gen._actualizar_material_flores(es_espiritual)

func _conmutar_islas(es_espiritual: bool) -> void:
	var escena_raiz := _obtener_raiz_escena()
	if not is_instance_valid(escena_raiz):
		return
		
	var visitados: Dictionary = {}
	
	# 1. Búsqueda por StaticBody3D e inspección de clase IslaFlotante
	var cuerpos := escena_raiz.find_children("*", "StaticBody3D", true, false)
	for cuerpo in cuerpos:
		if (cuerpo is IslaFlotante or "vista_fantasma_en_editor" in cuerpo) and not visitados.has(cuerpo):
			visitados[cuerpo] = true
			cuerpo.vista_fantasma_en_editor = es_espiritual
			
	# 2. Grupo "islas" si está disponible en el árbol
	if get_tree():
		for nodo in get_tree().get_nodes_in_group("islas"):
			if is_instance_valid(nodo) and not visitados.has(nodo) and "vista_fantasma_en_editor" in nodo:
				visitados[nodo] = true
				nodo.vista_fantasma_en_editor = es_espiritual

func _conmutar_arboles(es_espiritual: bool) -> void:
	var factor: float = 1.0 if es_espiritual else 0.0
	var visitados: Dictionary = {}
	for mat in [MAT_ARBOL_TRONCO, MAT_FOLLAJE_BASE, MAT_FOLLAJE_HOJAS, MAT_HOJAS_PARTICULA]:
		if is_instance_valid(mat) and mat is ShaderMaterial:
			visitados[mat] = true
			(mat as ShaderMaterial).set_shader_parameter("factor_fantasma", factor)

	var escena_raiz := _obtener_raiz_escena()
	if not is_instance_valid(escena_raiz):
		return

	var mallas := escena_raiz.find_children("*", "MeshInstance3D", true, false)
	for nodo in mallas:
		var mi := nodo as MeshInstance3D
		if mi.material_override is ShaderMaterial and not visitados.has(mi.material_override):
			var mat_ov := mi.material_override as ShaderMaterial
			if mat_ov.get_shader_parameter("factor_fantasma") != null:
				visitados[mat_ov] = true
				mat_ov.set_shader_parameter("factor_fantasma", factor)
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat_s := mi.get_active_material(s)
				if mat_s is ShaderMaterial and not visitados.has(mat_s):
					var sm := mat_s as ShaderMaterial
					if sm.get_shader_parameter("factor_fantasma") != null:
						visitados[sm] = true
						sm.set_shader_parameter("factor_fantasma", factor)

	var multimeshes_f := escena_raiz.find_children("*", "MultiMeshInstance3D", true, false)
	for nodo in multimeshes_f:
		var mm := nodo as MultiMeshInstance3D
		if mm.material_override is ShaderMaterial and not visitados.has(mm.material_override):
			var mat_mm := mm.material_override as ShaderMaterial
			if mat_mm.get_shader_parameter("factor_fantasma") != null:
				visitados[mat_mm] = true
				mat_mm.set_shader_parameter("factor_fantasma", factor)

	var particulas := escena_raiz.find_children("*", "CPUParticles3D", true, false)
	for nodo in particulas:
		var cp := nodo as CPUParticles3D
		if cp.material_override is ShaderMaterial and not visitados.has(cp.material_override):
			var mat_p := cp.material_override as ShaderMaterial
			if mat_p.get_shader_parameter("factor_fantasma") != null:
				visitados[mat_p] = true
				mat_p.set_shader_parameter("factor_fantasma", factor)
		if cp.mesh != null:
			for s in range(cp.mesh.get_surface_count()):
				var mat_pm := cp.mesh.surface_get_material(s)
				if mat_pm is ShaderMaterial and not visitados.has(mat_pm):
					var sm_pm := mat_pm as ShaderMaterial
					if sm_pm.get_shader_parameter("factor_fantasma") != null:
						visitados[sm_pm] = true
						sm_pm.set_shader_parameter("factor_fantasma", factor)


func _obtener_raiz_escena() -> Node:
	if not is_inside_tree():
		return get_parent()
	if Engine.is_editor_hint():
		var root := get_tree().edited_scene_root if get_tree() else null
		if is_instance_valid(root):
			return root
	elif is_instance_valid(get_tree()) and is_instance_valid(get_tree().current_scene):
		return get_tree().current_scene
	return get_parent()
