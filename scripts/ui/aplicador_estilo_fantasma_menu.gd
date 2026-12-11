@tool
extends Node3D
class_name AplicadorEstiloFantasmaMenu

const MAT_ISLA_HIERBA_FANT: Material = preload("res://assets/materiales/entorno/m_isla_hierba_fantasma.tres")
const MAT_ISLA_ROCA_FANT: Material = preload("res://assets/materiales/entorno/m_isla_roca_fantasma.tres")
const MAT_FANTASMA_CUERPO: Material = preload("res://assets/materiales/personajes/m_fantasma_cuerpo.tres")
const MAT_PASTO_ESPIRITUAL: Material = preload("res://shaders/entorno/vegetacion/pasto_espiritual_mat.tres")

@export_range(0.0, 1.5, 0.05) var intensidad_brillo_cristales: float = 0.28:
	set(v):
		intensidad_brillo_cristales = v
		if is_inside_tree():
			aplicar()

func _ready() -> void:
	aplicar()
	call_deferred("aplicar")

func aplicar() -> void:
	for cuerpo in find_children("*", "StaticBody3D", true, false):
		if cuerpo is IslaFlotante:
			var isla := cuerpo as IslaFlotante
			isla.material_hierba = MAT_ISLA_HIERBA_FANT
			isla.material_roca = MAT_ISLA_ROCA_FANT
			isla.vista_fantasma_en_editor = true
			_aplicar_material_isla_fantasma(isla)

	for nombre_isla in ["IslaPrincipal", "IslaLejana"]:
		var isla_n := get_node_or_null(nombre_isla)
		if is_instance_valid(isla_n):
			_aplicar_material_isla_fantasma(isla_n)

	for nombre_arb in ["Arbol1", "Arbol2", "Arbol3"]:
		var arb := get_node_or_null(nombre_arb)
		if is_instance_valid(arb):
			_aplicar_factor_fantasma_local(arb, 1.0)

	var pers := get_node_or_null("PersonajeFantasma")
	if is_instance_valid(pers):
		var mesh_fant := pers.find_child("Cubo_009", true, false) as MeshInstance3D
		if mesh_fant:
			mesh_fant.set_surface_override_material(0, MAT_FANTASMA_CUERPO)

	for mm in find_children("*", "MultiMeshInstance3D", true, false):
		if mm is GeneradorPasto:
			var gen := mm as GeneradorPasto
			if gen.material_espiritual == null:
				gen.material_espiritual = MAT_PASTO_ESPIRITUAL
			gen.modo_reino = 2
			if gen.has_method("_actualizar_material_por_reino"):
				gen.call("_actualizar_material_por_reino")

	_atenuar_cristales()

func _atenuar_cristales() -> void:
	for hijo in get_children():
		if hijo.name.to_lower().contains("cristal"):
			_aplicar_atenuacion_cristal_recursivo(hijo)

func _aplicar_atenuacion_cristal_recursivo(nodo: Node) -> void:
	if nodo is MeshInstance3D:
		var mi := nodo as MeshInstance3D
		var base_mat: Material = mi.material_override
		if base_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			base_mat = mi.get_active_material(0)
		if base_mat is StandardMaterial3D:
			var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.albedo_color = Color(0.30, 0.62, 0.86, 1.0)
			dup.emission_enabled = true
			dup.emission = Color(0.20, 0.60, 0.88, 1.0)
			dup.emission_energy_multiplier = 0.45 * intensidad_brillo_cristales
			dup.rim = 0.25
			dup.backlight = Color(0.08, 0.22, 0.35, 1.0)
			mi.material_override = dup
	elif nodo is OmniLight3D:
		var luz := nodo as OmniLight3D
		luz.light_energy = 0.9 * intensidad_brillo_cristales
	for sub in nodo.get_children():
		_aplicar_atenuacion_cristal_recursivo(sub)

func _aplicar_material_isla_fantasma(nodo: Node) -> void:
	if nodo is MeshInstance3D:
		var mi := nodo as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() >= 2:
			mi.set_surface_override_material(0, MAT_ISLA_HIERBA_FANT)
			mi.set_surface_override_material(1, MAT_ISLA_ROCA_FANT)
	for hijo in nodo.get_children():
		_aplicar_material_isla_fantasma(hijo)

func _aplicar_factor_fantasma_local(nodo: Node, factor: float) -> void:
	if nodo is MeshInstance3D:
		var mi := nodo as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat_s := mi.get_active_material(s)
				if mat_s is ShaderMaterial:
					var sm := mat_s as ShaderMaterial
					if sm.get_shader_parameter("factor_fantasma") != null:
						var dup := sm.duplicate() as ShaderMaterial
						dup.set_shader_parameter("factor_fantasma", factor)
						mi.set_surface_override_material(s, dup)
	elif nodo is CPUParticles3D:
		var cp := nodo as CPUParticles3D
		if cp.material_override is ShaderMaterial:
			var sm_p := cp.material_override as ShaderMaterial
			if sm_p.get_shader_parameter("factor_fantasma") != null:
				var dup_p := sm_p.duplicate() as ShaderMaterial
				dup_p.set_shader_parameter("factor_fantasma", factor)
				cp.material_override = dup_p
		elif cp.mesh != null:
			for s in range(cp.mesh.get_surface_count()):
				var mat_pm := cp.mesh.surface_get_material(s)
				if mat_pm is ShaderMaterial:
					var sm_pm := mat_pm as ShaderMaterial
					if sm_pm.get_shader_parameter("factor_fantasma") != null:
						var dup_pm := sm_pm.duplicate() as ShaderMaterial
						dup_pm.set_shader_parameter("factor_fantasma", factor)
						cp.material_override = dup_pm
						break
	for hijo in nodo.get_children():
		_aplicar_factor_fantasma_local(hijo, factor)
