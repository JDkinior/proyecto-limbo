@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## Test de integridad y salud geométrica de las islas flotantes
## Verifica que no existan triángulos doblados, normales invertidas ni divergencia severa
## que causen facetas negras (terminator problem / shadow acne).
func suite_name() -> String:
	return "test_isla_salud_malla"

func test_salud_geometrica_isla_salto1() -> void:
	var script = ResourceLoader.load("res://scripts/entorno/isla_flotante.gd", "GDScript", ResourceLoader.CACHE_MODE_IGNORE)
	var isla = script.new()
	isla.preset = isla.PresetTamano.PERSONALIZADA
	isla.ancho = 5.0
	isla.largo = 5.0
	isla.profundidad_roca = 2.0
	isla.irregularidad_contorno = 0.28
	isla.segmentos_perimetro = 18
	isla.anillos_roca = 5
	isla.anillos_superficie = 2
	isla.intensidad_variacion = 0.35
	isla.semilla = 53086525
	isla.generar_pasto = false
	isla.regenerar()

	var mesh_inst = isla.get_node_or_null("MeshInstance3D") as MeshInstance3D
	assert_ne(mesh_inst, null, "La isla debe instanciar MeshInstance3D")
	var mesh = mesh_inst.mesh
	assert_ne(mesh, null, "La malla de la isla no debe ser nula")

	var arr = mesh.surface_get_arrays(0)
	var verts = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var indices = arr[Mesh.ARRAY_INDEX] as PackedInt32Array
	var num_tris = indices.size() / 3

	var normales_opuestas := 0
	for t in range(num_tris):
		var i0 = indices[t * 3]
		var i1 = indices[t * 3 + 1]
		var i2 = indices[t * 3 + 2]

		var v0 = verts[i0]
		var v1 = verts[i1]
		var v2 = verts[i2]

		var n0 = norms[i0]
		var n1 = norms[i1]
		var n2 = norms[i2]
		var n_avg = (n0 + n1 + n2).normalized()

		# Normal frontal geométrica en Godot: (v2 - v0) x (v1 - v0)
		var geo_n = (v2 - v0).cross(v1 - v0).normalized()

		# Una normal opuesta (dot < 0) apunta hacia adentro de la roca y genera facetas negras
		if geo_n.dot(n_avg) < 0.0:
			normales_opuestas += 1

	assert_eq(normales_opuestas, 0, "No debe haber ningún triángulo con normal de sombreado apuntando hacia adentro")


func test_contencion_roca_isla_alargada() -> void:
	var isla = track(IslaFlotante.new()) as IslaFlotante
	isla.preset = isla.PresetTamano.PERSONALIZADA
	isla.ancho = 10.0
	isla.largo = 34.0
	isla.profundidad_roca = 12.0
	isla.irregularidad_contorno = 0.45
	isla.segmentos_perimetro = 28
	isla.anillos_roca = 7
	isla.anillos_superficie = 3
	isla.intensidad_variacion = 0.5
	isla.cantidad_picos_rocosos = 3
	isla.dispersion_picos = 0.4
	isla.generar_rocas_satelite = false
	isla.generar_pasto = false
	isla.semilla = 424242
	isla.regenerar()

	var mesh_inst = isla.get_node_or_null("MeshInstance3D") as MeshInstance3D
	assert_ne(mesh_inst, null, "La isla alargada debe instanciar MeshInstance3D")
	var mesh = mesh_inst.mesh
	assert_ne(mesh, null, "La malla de la isla alargada no debe ser nula")

	var arr = mesh.surface_get_arrays(0)
	var verts = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var indices = arr[Mesh.ARRAY_INDEX] as PackedInt32Array

	var rim_min_y := INF
	for pt in isla._perimetro_pts_cache:
		rim_min_y = minf(rim_min_y, pt.y)

	var vertices_desbordados := 0
	for v in verts:
		if v.y < rim_min_y - 0.05:
			var r_xz := Vector2(v.x, v.z).length()
			if r_xz > 0.001:
				var ang := atan2(v.z, v.x)
				var r_perim: float = isla._estimar_radio_en_angulo(ang, isla._perimetro_pts_cache)
				if r_xz > r_perim * 1.04:
					vertices_desbordados += 1

	assert_eq(vertices_desbordados, 0, "La roca inferior no debe sobresalir fuera del perímetro en islas alargadas")

	var normales_opuestas := 0
	var num_tris := indices.size() / 3
	for t in range(num_tris):
		var v0 = verts[indices[t * 3]]
		var v1 = verts[indices[t * 3 + 1]]
		var v2 = verts[indices[t * 3 + 2]]
		var n_avg = (norms[indices[t * 3]] + norms[indices[t * 3 + 1]] + norms[indices[t * 3 + 2]]).normalized()
		var geo_n = (v2 - v0).cross(v1 - v0).normalized()
		if geo_n.dot(n_avg) < 0.0:
			normales_opuestas += 1

	assert_eq(normales_opuestas, 0, "La isla alargada no debe tener normales invertidas")


func test_salud_montanas_todos_estilos() -> void:
	var estilos = [
		IslaFlotante.EstiloMontana.COLINA_SUAVE,
		IslaFlotante.EstiloMontana.PICO_ROCOSO,
		IslaFlotante.EstiloMontana.MESETA_TERRAZA,
		IslaFlotante.EstiloMontana.CORDILLERA_CRESTA,
		IslaFlotante.EstiloMontana.CRATER_VALLE
	]

	for estilo in estilos:
		var isla = track(IslaFlotante.new()) as IslaFlotante
		isla.preset = isla.PresetTamano.PERSONALIZADA
		isla.ancho = 20.0
		isla.largo = 26.0
		isla.profundidad_roca = 12.0
		isla.habilitar_montanas = true
		isla.estilo_montana = estilo
		isla.altura_montana = 5.5
		isla.radio_montana = 8.0
		isla.cantidad_picos_montana = 3
		isla.escalonamiento_terrazas = true
		isla.niveles_terraza = 4
		isla.rugosidad_montana = 0.45
		isla.generar_pasto = false
		isla.semilla = 98765
		isla.regenerar()

		var mesh_inst = isla.get_node_or_null("MeshInstance3D") as MeshInstance3D
		assert_ne(mesh_inst, null, "Debe instanciar MeshInstance3D para estilo %d" % estilo)
		var mesh = mesh_inst.mesh
		assert_ne(mesh, null, "Debe generar malla para estilo %d" % estilo)

		var arr = mesh.surface_get_arrays(0)
		var verts = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
		var indices = arr[Mesh.ARRAY_INDEX] as PackedInt32Array

		var vertices_no_finitos := 0
		for v in verts:
			if not v.is_finite():
				vertices_no_finitos += 1
		assert_eq(vertices_no_finitos, 0, "Todos los vértices deben ser finitos en estilo %d" % estilo)

		var normales_opuestas := 0
		var num_tris := indices.size() / 3
		for t in range(num_tris):
			var v0 = verts[indices[t * 3]]
			var v1 = verts[indices[t * 3 + 1]]
			var v2 = verts[indices[t * 3 + 2]]
			var n_avg = (norms[indices[t * 3]] + norms[indices[t * 3 + 1]] + norms[indices[t * 3 + 2]]).normalized()
			var geo_n = (v2 - v0).cross(v1 - v0).normalized()
			if geo_n.dot(n_avg) < 0.0:
				normales_opuestas += 1

		assert_eq(normales_opuestas, 0, "No debe haber normales invertidas en estilo %d" % estilo)


func test_forma_conica_y_cortes_isla_ancha() -> void:
	var isla = track(IslaFlotante.new()) as IslaFlotante
	isla.preset = IslaFlotante.PresetTamano.PERSONALIZADA
	isla.ancho = 22.5
	isla.largo = 58.5
	isla.profundidad_roca = 8.0
	isla.irregularidad_contorno = 0.2
	isla.segmentos_perimetro = 30
	isla.anillos_roca = 6
	isla.anillos_superficie = 8
	isla.intensidad_variacion = 0.22
	isla.cantidad_picos_rocosos = 4
	isla.dispersion_picos = 0.8
	isla.generar_rocas_satelite = false
	isla.generar_pasto = false
	isla.semilla = 606561061
	isla.regenerar()

	var mesh_inst = isla.get_node_or_null("MeshInstance3D") as MeshInstance3D
	assert_ne(mesh_inst, null, "La isla ancha debe instanciar MeshInstance3D")
	var mesh = mesh_inst.mesh
	assert_ne(mesh, null, "La malla de la isla ancha no debe ser nula")

	var arr = mesh.surface_get_arrays(0)
	var verts = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var indices = arr[Mesh.ARRAY_INDEX] as PackedInt32Array

	var rim_min_y := INF
	for pt in isla._perimetro_pts_cache:
		rim_min_y = minf(rim_min_y, pt.y)

	var min_y := INF
	var vertices_desbordados := 0
	for v in verts:
		min_y = minf(min_y, v.y)
		if v.y < rim_min_y - 0.05:
			var r_xz := Vector2(v.x, v.z).length()
			if r_xz > 0.001:
				var ang := atan2(v.z, v.x)
				var r_perim: float = isla._estimar_radio_en_angulo(ang, isla._perimetro_pts_cache)
				if r_xz > r_perim * 1.04:
					vertices_desbordados += 1

	assert_eq(vertices_desbordados, 0, "La roca inferior no debe desbordar el perímetro en islas anchas")
	assert_true(min_y <= -isla.profundidad_roca * 0.90, "La isla ancha debe conservar picos colgantes profundos y no quedar plana")

	var normales_opuestas := 0
	var num_tris := indices.size() / 3
	for t in range(num_tris):
		var v0 = verts[indices[t * 3]]
		var v1 = verts[indices[t * 3 + 1]]
		var v2 = verts[indices[t * 3 + 2]]
		var n_avg = (norms[indices[t * 3]] + norms[indices[t * 3 + 1]] + norms[indices[t * 3 + 2]]).normalized()
		var geo_n = (v2 - v0).cross(v1 - v0).normalized()
		if geo_n.dot(n_avg) < 0.0:
			normales_opuestas += 1

	assert_eq(normales_opuestas, 0, "La isla ancha no debe tener normales invertidas")
