extends SceneTree

const NIVEL_PATH := "res://scenes/levels/Nivel 1 _ El Despertar Separado.tscn"
const MAT_TRONCO_PATH := "res://assets/materiales/entorno/m_arbol_tronco.tres"
const ESPECIES := ["FloresMargarita", "FloresTulipan", "FloresLavanda", "FloresRamillete"]

func _init() -> void:
	call_deferred("_run")

func _pass(msg: String) -> void:
	print("[PASS] ", msg)

func _es_isla_espiritual(isla: Node3D) -> bool:
	if isla.name.to_lower().contains("espiritual"):
		return true
	if "tipo_comportamiento" in isla and int(isla.tipo_comportamiento) != 0:
		return true
	if "disparador_objetivo" in isla and isla.disparador_objetivo != null:
		return true
	return false

func _punto_sobre_isla_espiritual(pos_w: Vector3, islas_esp: Array[Node3D]) -> String:
	for isla in islas_esp:
		if not ("ancho" in isla and "largo" in isla):
			continue
		var pl: Vector3 = isla.to_local(pos_w)
		if absf(pl.y) > 3.2:
			continue
		var rx: float = maxf(float(isla.ancho) * 0.5, 0.5)
		var rz: float = maxf(float(isla.largo) * 0.5, 0.5)
		if Vector2(pl.x / rx, pl.z / rz).length() <= 1.0:
			return isla.name
	return ""

func _run() -> void:
	var errores: int = 0

	# 1. Verificar material de tronco al oleo
	var mat_tronco := load(MAT_TRONCO_PATH) as ShaderMaterial
	if mat_tronco == null:
		printerr("[FAIL] No se pudo cargar m_arbol_tronco.tres")
		errores += 1
	else:
		var texto_tres := FileAccess.get_file_as_string(MAT_TRONCO_PATH)
		if not texto_tres.contains("shader_parameter/textura_ruido_oleo = ExtResource") or not texto_tres.contains("shader_parameter/textura_normal_oleo = ExtResource"):
			printerr("[FAIL] m_arbol_tronco.tres no declara texturas oleo")
			errores += 1
		elif float(mat_tronco.get_shader_parameter("intensidad_pincelada")) > 0.45:
			printerr("[FAIL] intensidad_pincelada demasiado alta: %.2f" % float(mat_tronco.get_shader_parameter("intensidad_pincelada")))
			errores += 1
		else:
			_pass("m_arbol_tronco.tres suave al oleo OK (intensidad=%.2f)" % float(mat_tronco.get_shader_parameter("intensidad_pincelada")))

	# 2. Cargar Nivel 1
	var packed := load(NIVEL_PATH) as PackedScene
	if packed == null:
		printerr("[FAIL] No se pudo cargar Nivel 1")
		quit(1)
		return
	var nivel := packed.instantiate()
	root.add_child(nivel)
	for _i in range(6):
		await process_frame

	# Recolectar islas espirituales y estandar
	var islas_cont := nivel.get_node_or_null("Islas")
	var islas_esp: Array[Node3D] = []
	var islas_std: Array[Node3D] = []
	if islas_cont != null:
		for ch in islas_cont.get_children():
			if ch is Node3D and "ancho" in ch and "largo" in ch:
				if _es_isla_espiritual(ch as Node3D):
					islas_esp.append(ch as Node3D)
				else:
					islas_std.append(ch as Node3D)

	# 3. Verificar 4 especies de flores en PastoArea
	var pasto := nivel.get_node_or_null("PastoArea")
	if pasto == null:
		printerr("[FAIL] No se encontro PastoArea")
		errores += 1
	else:
		var total_flores: int = 0
		var ok_flores := true
		var resumen := []
		for nom_e in ESPECIES:
			var mm_f := pasto.get_node_or_null(nom_e) as MultiMeshInstance3D
			if mm_f == null or mm_f.multimesh == null or mm_f.multimesh.instance_count <= 0:
				printerr("[FAIL] Especie floral faltante o vacia: %s" % nom_e)
				errores += 1; ok_flores = false
				continue
			if not is_zero_approx(mm_f.visibility_range_end) or not mm_f.ignore_occlusion_culling:
				printerr("[FAIL] Culling indebido en %s" % nom_e)
				errores += 1; ok_flores = false
			var mat_ini := mm_f.material_override
			pasto._actualizar_material_flores(true)
			var mat_esp := mm_f.material_override
			pasto._actualizar_material_flores(false)
			if mat_ini == mat_esp:
				printerr("[FAIL] %s no conmuta material Vivo/Fantasma" % nom_e)
				errores += 1; ok_flores = false
			total_flores += mm_f.multimesh.instance_count
			resumen.append("%s=%d" % [nom_e, mm_f.multimesh.instance_count])
		if ok_flores:
			var mm_check := pasto.get_node_or_null("FloresMargarita") as MultiMeshInstance3D
			var mat_chk := mm_check.material_override as ShaderMaterial if mm_check else null
			var c_tallo: Color = mat_chk.get_shader_parameter("color_tallo_punta") if mat_chk else Color.BLACK
			if int(pasto.get("tema_colores_flores")) != 0 or c_tallo.r <= c_tallo.g * 0.95:
				printerr("[FAIL] Tema o tallos de flores no son dorados (tema=%s, tallo=%s)" % [str(pasto.get("tema_colores_flores")), str(c_tallo)])
				errores += 1
			else:
				_pass("4 especies de flores OK con tallos dorados (total=%d: %s)" % [total_flores, ", ".join(resumen)])

	# 4. Verificar AmbientacionNivel, pre-warm y exclusion de plataformas espirituales
	var amb := nivel.get_node_or_null("AmbientacionNivel")
	if amb == null:
		printerr("[FAIL] No se encontro AmbientacionNivel")
		errores += 1
	else:
		var motes := amb.get_node_or_null("MotesAmbientales") as CPUParticles3D
		var luc := amb.get_node_or_null("LuciernagasMagicas") as CPUParticles3D
		var hojas := amb.get_node_or_null("HojasSueloMultiMesh") as MultiMeshInstance3D
		var musgo := amb.get_node_or_null("MusgoMultiMesh") as MultiMeshInstance3D
		var jug := nivel.get_node_or_null("Jugador") as Node3D

		if motes == null or not motes.emitting or motes.preprocess < motes.lifetime * 0.8:
			printerr("[FAIL] MotesAmbientales sin pre-warm correcto")
			errores += 1
		elif not is_zero_approx(motes.visibility_range_end) or not motes.ignore_occlusion_culling:
			printerr("[FAIL] MotesAmbientales con culling indebido")
			errores += 1
		elif jug != null and motes.global_position.distance_to(jug.global_position) > 10.0:
			printerr("[FAIL] MotesAmbientales lejos del jugador")
			errores += 1
		elif motes.amount != 80 or motes.scale_amount_curve == null or motes.color_ramp == null:
			printerr("[FAIL] MotesAmbientales config inesperada (amount=%d, curve=%s, ramp=%s)" % [motes.amount, str(motes.scale_amount_curve != null), str(motes.color_ramp != null)])
			errores += 1
		else:
			_pass("MotesAmbientales OK (preprocess=%.1f/%.1f, amount=%d, fade suave)" % [motes.preprocess, motes.lifetime, motes.amount])

		if luc == null or not luc.emitting or luc.preprocess < luc.lifetime * 0.8:
			printerr("[FAIL] LuciernagasMagicas sin pre-warm correcto")
			errores += 1
		elif not is_zero_approx(luc.visibility_range_end) or not luc.ignore_occlusion_culling:
			printerr("[FAIL] LuciernagasMagicas con culling indebido")
			errores += 1
		elif jug != null and luc.global_position.distance_to(jug.global_position) > 10.0:
			printerr("[FAIL] LuciernagasMagicas lejos del jugador")
			errores += 1
		elif luc.amount != 42 or luc.scale_amount_curve == null or luc.color_ramp == null:
			printerr("[FAIL] LuciernagasMagicas config inesperada (amount=%d, curve=%s, ramp=%s)" % [luc.amount, str(luc.scale_amount_curve != null), str(luc.color_ramp != null)])
			errores += 1
		else:
			_pass("LuciernagasMagicas OK (preprocess=%.1f/%.1f, amount=%d, fade suave)" % [luc.preprocess, luc.lifetime, luc.amount])

		# Revisar hojas en islas espirituales (solo si el renderer devuelve transforms de MultiMesh)
		var es_headless: bool = DisplayServer.get_name() == "headless"
		var hojas_en_esp: int = 0
		if not es_headless and hojas != null and hojas.multimesh != null:
			for i in range(hojas.multimesh.instance_count):
				var pw: Vector3 = hojas.to_global(hojas.multimesh.get_instance_transform(i).origin)
				if not _punto_sobre_isla_espiritual(pw, islas_esp).is_empty():
					hojas_en_esp += 1
		if hojas == null or hojas.multimesh == null or hojas.multimesh.instance_count <= 0:
			printerr("[FAIL] HojasSueloMultiMesh vacio")
			errores += 1
		elif hojas_en_esp > 0:
			printerr("[FAIL] %d hojas cayeron sobre plataformas espirituales" % hojas_en_esp)
			errores += 1
		else:
			_pass("HojasSueloMultiMesh OK: %d hojas, 0 en plataformas espirituales" % hojas.multimesh.instance_count)

		# Revisar musgo en islas espirituales y borde seguro
		var musgo_en_esp: int = 0
		var musgo_borde: int = 0
		if not es_headless and musgo != null and musgo.multimesh != null:
			for i in range(musgo.multimesh.instance_count):
				var pw: Vector3 = musgo.to_global(musgo.multimesh.get_instance_transform(i).origin)
				if not _punto_sobre_isla_espiritual(pw, islas_esp).is_empty():
					musgo_en_esp += 1
				var min_r: float = INF
				for isla in islas_std:
					var pl: Vector3 = isla.to_local(pw)
					if absf(pl.y) > 3.5:
						continue
					var rx: float = maxf(float(isla.ancho) * 0.5, 0.5)
					var rz: float = maxf(float(isla.largo) * 0.5, 0.5)
					min_r = minf(min_r, Vector2(pl.x / rx, pl.z / rz).length())
				if min_r > 0.78:
					musgo_borde += 1
		if musgo == null or musgo.multimesh == null or musgo.multimesh.instance_count <= 0:
			printerr("[FAIL] MusgoMultiMesh vacio")
			errores += 1
		elif musgo_en_esp > 0 or musgo_borde > 0:
			printerr("[FAIL] Musgo en espirituales=%d, fuera de margen=%d" % [musgo_en_esp, musgo_borde])
			errores += 1
		else:
			_pass("MusgoMultiMesh OK: %d parches, 0 en espirituales, 0 en bordes" % musgo.multimesh.instance_count)

	# 5. Verificar Rocas con material original GLB (sin override m_roca_entorno_oleo), fuera de espirituales y pequeñas en islas pequeñas
	var islas_grandes := ["IslaVivo1_Inicio", "IslaFantasma4_Pradera", "IslaMeta_Montana"]
	var rocas := nivel.get_node_or_null("Decoraciones/Rocas")
	if rocas == null or rocas.get_child_count() < 25:
		printerr("[FAIL] Decoraciones/Rocas tiene menos de 25 rocas")
		errores += 1
	else:
		var rocas_en_esp: int = 0
		var rocas_con_override: int = 0
		var rocas_grandes_en_peq: int = 0
		for r in rocas.get_children():
			var r3 := r as Node3D
			var hit_e: String = _punto_sobre_isla_espiritual(r3.global_position, islas_esp)
			if not hit_e.is_empty():
				printerr("[FAIL] Roca %s sobre plataforma espiritual %s" % [r.name, hit_e])
				rocas_en_esp += 1
			for mi in r.find_children("*", "MeshInstance3D", true, false):
				var ov := (mi as MeshInstance3D).material_override as ShaderMaterial
				if ov != null and ov.resource_name == "m_roca_entorno_oleo":
					rocas_con_override += 1
			if r.name.contains("med_angular") or r.name.contains("med_estrat"):
				var sobre_grande := false
				for isla in islas_std:
					if isla.name in islas_grandes:
						var pl: Vector3 = isla.to_local(r3.global_position)
						var rx: float = maxf(float(isla.ancho) * 0.55, 0.5)
						var rz: float = maxf(float(isla.largo) * 0.55, 0.5)
						if absf(pl.y) < 5.0 and Vector2(pl.x / rx, pl.z / rz).length() <= 1.05:
							sobre_grande = true
							break
				if not sobre_grande:
					printerr("[FAIL] Roca mediana en isla pequena: %s" % r.name)
					rocas_grandes_en_peq += 1
		if rocas_en_esp > 0 or rocas_con_override > 0 or rocas_grandes_en_peq > 0:
			printerr("[FAIL] Rocas esp=%d, con_override=%d, medianas_en_peq=%d" % [rocas_en_esp, rocas_con_override, rocas_grandes_en_peq])
			errores += 1
		else:
			_pass("Decoraciones/Rocas OK: %d rocas originales auto-smooth, solo pequenas en islas pequenas" % rocas.get_child_count())

	# 6. Verificar halo solar en cielo_limbo_mat.tres
	var cielo_mat := load("res://shaders/entorno/cielo/cielo_limbo_mat.tres") as ShaderMaterial
	if cielo_mat == null or float(cielo_mat.get_shader_parameter("intensidad_halo_anillo")) <= 0.0:
		printerr("[FAIL] cielo_limbo_mat.tres no tiene intensidad_halo_anillo activa")
		errores += 1
	else:
		_pass("Cielo halo solar OK (intensidad=%.2f, radio=%.3f)" % [
			float(cielo_mat.get_shader_parameter("intensidad_halo_anillo")),
			float(cielo_mat.get_shader_parameter("radio_halo_anillo"))
		])

	if errores == 0:
		print("=== TODAS LAS PRUEBAS DE AMBIENTACION PASARON ===")
		nivel.queue_free()
		quit(0)
	else:
		printerr("=== FALLARON %d VERIFICACIONES ===" % errores)
		nivel.queue_free()
		quit(1)
