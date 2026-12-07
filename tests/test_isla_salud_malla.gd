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


func test_salud_monticulos_suaves() -> void:
	var configs = [
		{"ancho": 14.0, "largo": 14.0, "suavizado_borde": 0.75},
		{"ancho": 12.0, "largo": 34.0, "suavizado_borde": 0.0}
	]

	for cfg in configs:
		var isla_plana = track(IslaFlotante.new()) as IslaFlotante
		isla_plana.preset = IslaFlotante.PresetTamano.PERSONALIZADA
		isla_plana.ancho = cfg["ancho"]
		isla_plana.largo = cfg["largo"]
		isla_plana.profundidad_roca = 8.0
		isla_plana.variacion_superficie = 0.0
		isla_plana.habilitar_monticulos = false
		isla_plana.generar_rocas_satelite = false
		isla_plana.generar_pasto = false
		isla_plana.semilla = 13579
		isla_plana.regenerar()

		var isla = track(IslaFlotante.new()) as IslaFlotante
		isla.preset = IslaFlotante.PresetTamano.PERSONALIZADA
		isla.ancho = cfg["ancho"]
		isla.largo = cfg["largo"]
		isla.profundidad_roca = 8.0
		isla.variacion_superficie = 0.0
		isla.habilitar_monticulos = true
		isla.altura_monticulos = 1.5
		isla.escala_monticulos = 1.0
		isla.irregularidad_monticulos = 0.5
		isla.suavizado_borde_monticulos = cfg["suavizado_borde"]
		isla.generar_rocas_satelite = false
		isla.generar_pasto = false
		isla.semilla = 13579
		isla.regenerar()

		var mesh_inst = isla.get_node_or_null("MeshInstance3D") as MeshInstance3D
		assert_ne(mesh_inst, null, "La isla con montículos debe instanciar MeshInstance3D")
		var mesh = mesh_inst.mesh
		assert_ne(mesh, null, "La malla con montículos no debe ser nula")

		var arr = mesh.surface_get_arrays(0)
		var verts = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
		var indices = arr[Mesh.ARRAY_INDEX] as PackedInt32Array

		var sup_min_y := INF
		var sup_max_y := -INF
		for v in verts:
			assert_true(v.is_finite(), "Todos los vértices con montículos deben ser finitos")
			if v.y >= -0.5:
				sup_min_y = minf(sup_min_y, v.y)
				sup_max_y = maxf(sup_max_y, v.y)

		assert_true((sup_max_y - sup_min_y) > 0.35, "La superficie con montículos debe tener elevación natural (>0.35m)")

		# Verificar diferencia respecto a isla plana
		var dif_max := 0.0
		for sx in [-4.0, -1.5, 0.0, 2.0, 4.5]:
			for sz in [-4.0, -1.5, 0.0, 2.0, 4.5]:
				var pos := Vector2(sx, sz)
				dif_max = maxf(dif_max, absf(isla.calcular_altura_en(pos) - isla_plana.calcular_altura_en(pos)))
		assert_true(dif_max > 0.25, "Las alturas con montículos deben diferir de la superficie plana")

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

		assert_eq(normales_opuestas, 0, "La isla con montículos no debe tener normales invertidas")

	# Verificar determinismo con semilla
	var isla_misma_semilla = track(IslaFlotante.new()) as IslaFlotante
	isla_misma_semilla.preset = IslaFlotante.PresetTamano.PERSONALIZADA
	isla_misma_semilla.ancho = 14.0
	isla_misma_semilla.largo = 14.0
	isla_misma_semilla.variacion_superficie = 0.0
	isla_misma_semilla.habilitar_monticulos = true
	isla_misma_semilla.altura_monticulos = 1.5
	isla_misma_semilla.semilla = 13579
	isla_misma_semilla.regenerar()

	var isla_otra_semilla = track(IslaFlotante.new()) as IslaFlotante
	isla_otra_semilla.preset = IslaFlotante.PresetTamano.PERSONALIZADA
	isla_otra_semilla.ancho = 14.0
	isla_otra_semilla.largo = 14.0
	isla_otra_semilla.variacion_superficie = 0.0
	isla_otra_semilla.habilitar_monticulos = true
	isla_otra_semilla.altura_monticulos = 1.5
	isla_otra_semilla.semilla = 99991
	isla_otra_semilla.regenerar()

	var isla_ref = track(IslaFlotante.new()) as IslaFlotante
	isla_ref.preset = IslaFlotante.PresetTamano.PERSONALIZADA
	isla_ref.ancho = 14.0
	isla_ref.largo = 14.0
	isla_ref.variacion_superficie = 0.0
	isla_ref.habilitar_monticulos = true
	isla_ref.altura_monticulos = 1.5
	isla_ref.semilla = 13579
	isla_ref.regenerar()

	var dif_misma := 0.0
	var dif_otra := 0.0
	for sx in [-3.0, 0.0, 3.0]:
		for sz in [-3.0, 0.0, 3.0]:
			var p := Vector2(sx, sz)
			dif_misma = maxf(dif_misma, absf(isla_ref.calcular_altura_en(p) - isla_misma_semilla.calcular_altura_en(p)))
			dif_otra = maxf(dif_otra, absf(isla_ref.calcular_altura_en(p) - isla_otra_semilla.calcular_altura_en(p)))

	assert_true(dif_misma < 0.0001, "Misma semilla debe producir exactamente las mismas alturas de montículos")
	assert_true(dif_otra > 0.05, "Distinta semilla debe producir montículos diferentes")
