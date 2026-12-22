@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## ==============================================================================
## SUITE DE PRUEBAS: PARPADEO, IDLE FIDGETS Y ANIMACIONES ESQUELÉTICAS DE SALTO
## Verifica shader de parpadeo ocular, compatibilidad con silueta X-Ray,
## registro de animaciones esqueléticas en Vivo y Fantasma, rotación real de
## huesos en salto y activación/cancelación de micro-animaciones idle.
## ==============================================================================

func suite_name() -> String:
	return "animaciones_personajes"

func _instanciar_personajes() -> Array:
	var escena_j := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var escena_f := ResourceLoader.load("res://scenes/characters/fantasma.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var jugador := track(escena_j.instantiate()) as Jugador
	var fantasma := track(escena_f.instantiate()) as Fantasma
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(jugador)
		tree.root.add_child(fantasma)
	return [jugador, fantasma]

func test_shader_parpadeo_y_silueta() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma

	assert_true(jugador._helper_anim != null, "Jugador debe inicializar _helper_anim")
	assert_true(fantasma._helper_anim != null, "Fantasma debe inicializar _helper_anim")

	var mat_vivo := jugador._helper_anim._obtener_material_ojos()
	var mat_fantasma := fantasma._helper_anim._obtener_material_ojos()
	assert_true(mat_vivo is ShaderMaterial, "Vivo debe tener ShaderMaterial en la superficie de ojos")
	assert_true(mat_fantasma is ShaderMaterial, "Fantasma debe tener ShaderMaterial en la superficie de ojos")
	assert_eq(mat_vivo.shader, AnimacionPersonajeHelper.SHADER_OJOS_PARPADEO, "Vivo debe usar ojos_parpadeo.gdshader")
	assert_eq(mat_fantasma.shader, AnimacionPersonajeHelper.SHADER_OJOS_PARPADEO, "Fantasma debe usar ojos_parpadeo.gdshader")
	assert_true(mat_vivo.next_pass is ShaderMaterial, "El material de ojos de Vivo debe conservar next_pass X-Ray ShaderMaterial")
	assert_true(mat_fantasma.next_pass is ShaderMaterial, "El material de ojos de Fantasma debe conservar next_pass X-Ray ShaderMaterial")
	var np_vivo := mat_vivo.next_pass as ShaderMaterial
	var np_fantasma := mat_fantasma.next_pass as ShaderMaterial
	assert_eq(np_vivo.shader, CharacterBase.SHADER_SILUETA_STENCIL_XRAY, "Vivo debe usar silueta_stencil_xray.gdshader")
	assert_eq(np_fantasma.shader, CharacterBase.SHADER_SILUETA_STENCIL_XRAY, "Fantasma debe usar silueta_stencil_xray.gdshader")
	assert_true(float(np_vivo.get_shader_parameter("distancia_minima_oclusion")) >= 0.45, "Vivo debe filtrar contacto cercano con el suelo (>= 0.45)")
	assert_true(float(np_fantasma.get_shader_parameter("distancia_minima_oclusion")) >= 0.45, "Fantasma debe filtrar contacto cercano con el suelo (>= 0.45)")

	# Verificar que tras alternar silueta_activa el parpadeo sigue actualizando el material vivo
	jugador.silueta_activa = false
	jugador.silueta_activa = true
	jugador._helper_anim.forzar_parpadeo(false)
	var pico_factor: float = 0.0
	for _i in range(12):
		jugador._helper_anim.actualizar_parpadeo(0.015)
		var mat_actual := jugador._helper_anim._obtener_material_ojos()
		if mat_actual:
			pico_factor = maxf(pico_factor, float(mat_actual.get_shader_parameter("factor_parpadeo")))
	assert_true(pico_factor >= 0.85, "El parpadeo forzado debe llevar factor_parpadeo >= 0.85")

	for _i in range(20):
		jugador._helper_anim.actualizar_parpadeo(0.015)
	var mat_final := jugador._helper_anim._obtener_material_ojos()
	assert_true(float(mat_final.get_shader_parameter("factor_parpadeo")) < 0.05, "Al completar el parpadeo factor_parpadeo debe volver a 0")

func test_silueta_movil_material() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma

	var mat_v := jugador._crear_material_silueta_movil()
	var mat_f := fantasma._crear_material_silueta_movil()
	assert_true(mat_v is ShaderMaterial, "Jugador debe crear ShaderMaterial para silueta móvil")
	assert_true(mat_f is ShaderMaterial, "Fantasma debe crear ShaderMaterial para silueta móvil")
	assert_eq(mat_v.shader, CharacterBase.SHADER_SILUETA_MOVIL, "Debe usar silueta_personaje.gdshader")
	assert_eq(mat_f.shader, CharacterBase.SHADER_SILUETA_MOVIL, "Debe usar silueta_personaje.gdshader")
	assert_eq(mat_v.render_priority, 20, "render_priority móvil debe ser 20")
	assert_eq(mat_f.render_priority, 20, "render_priority móvil debe ser 20")
	var col_v := mat_v.get_shader_parameter("color_silueta") as Color
	var col_f := mat_f.get_shader_parameter("color_silueta") as Color
	assert_true(col_v.a >= 0.80, "color_silueta.a en Vivo debe iniciar visible (>= 0.80) sin compuerta RayCast")
	assert_true(col_f.a >= 0.80, "color_silueta.a en Fantasma debe iniciar visible (>= 0.80) sin compuerta RayCast")
	assert_true(float(mat_v.get_shader_parameter("distancia_minima_oclusion")) >= 0.70, "Vivo debe descartar auto-oclusión y pasto cercano")
	assert_true(float(mat_f.get_shader_parameter("distancia_minima_oclusion")) >= 0.70, "Fantasma debe descartar auto-oclusión y pasto cercano")

func test_animaciones_registradas_y_huesos_salto() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma

	var anims_vivo: Array[String] = ["salto_subida", "doble_salto", "salto_caida", "aterrizaje", "idle_mirar", "idle_pie", "idle_estirar"]
	for nom in anims_vivo:
		assert_true(jugador.anim_player.has_animation(nom), "Vivo debe tener registrada la animación: " + nom)

	var anims_fantasma: Array[String] = ["salto_subida", "salto_caida", "planeo", "idle_mirar", "idle_saludo", "idle_bostezo_flote"]
	for nom in anims_fantasma:
		assert_true(fantasma.anim_player.has_animation(nom), "Fantasma debe tener registrada la animación: " + nom)

	# Verificar rotación real de huesos en salto_subida de Vivo a t=0.16s
	var skel_v := jugador.modelo_vivo.find_child("Skeleton3D", true, false) as Skeleton3D
	assert_true(is_instance_valid(skel_v), "Vivo debe tener Skeleton3D")
	jugador.anim_player.play("salto_subida", 0.0)
	jugador.anim_player.seek(0.14, true)
	jugador.anim_player.advance(0.0)
	for hueso in ["Antebrazo.L", "Antebrazo.R", "Pierna.L.001", "Pierna.R.001"]:
		var idx := skel_v.find_bone(hueso)
		assert_true(idx >= 0, "Debe existir el hueso en Vivo: " + hueso)
		var q_rest := skel_v.get_bone_rest(idx).basis.get_rotation_quaternion()
		var q_pose := skel_v.get_bone_pose_rotation(idx)
		var ang_deg := rad_to_deg(q_rest.angle_to(q_pose))
		assert_true(ang_deg > 20.0, "Vivo salto_subida debe rotar >20° el hueso %s (actual: %.1f°)" % [hueso, ang_deg])
	for hueso_fijo in ["Brazo.L", "Brazo.R", "Pierna.L", "Pierna.R"]:
		var idx_f := skel_v.find_bone(hueso_fijo)
		assert_true(idx_f >= 0, "Debe existir el hueso en Vivo: " + hueso_fijo)
		var q_rest_f := skel_v.get_bone_rest(idx_f).basis.get_rotation_quaternion()
		var q_pose_f := skel_v.get_bone_pose_rotation(idx_f)
		var ang_f := rad_to_deg(q_rest_f.angle_to(q_pose_f))
		assert_true(ang_f < 0.5, "Vivo salto_subida debe mantener %s en 0° (actual: %.2f°)" % [hueso_fijo, ang_f])

	# Verificar rotación real de huesos en salto_subida de Fantasma a t=0.16s
	var skel_f := fantasma.modelo_fantasma.find_child("Skeleton3D", true, false) as Skeleton3D
	assert_true(is_instance_valid(skel_f), "Fantasma debe tener Skeleton3D")
	fantasma.anim_player.play("salto_subida", 0.0)
	fantasma.anim_player.seek(0.16, true)
	fantasma.anim_player.advance(0.0)
	for hueso in ["Antebrazo.L", "Antebrazo.R", "Cadera.001"]:
		var idx := skel_f.find_bone(hueso)
		assert_true(idx >= 0, "Debe existir el hueso en Fantasma: " + hueso)
		var q_rest := skel_f.get_bone_rest(idx).basis.get_rotation_quaternion()
		var q_pose := skel_f.get_bone_pose_rotation(idx)
		var ang_deg := rad_to_deg(q_rest.angle_to(q_pose))
		assert_true(ang_deg > 20.0, "Fantasma salto_subida debe rotar >20° el hueso %s (actual: %.1f°)" % [hueso, ang_deg])

func test_fidget_idle_disparo_y_cancelacion() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma

	# Avanzar el temporizador de idle fidget hasta que dispare una micro-animación
	var fidget_v: String = ""
	for _i in range(80):
		fidget_v = jugador._helper_anim.actualizar_fidget_idle(0.1, jugador.anim_player)
		if not fidget_v.is_empty():
			break
	assert_true(fidget_v.begins_with("idle_"), "Vivo debe activar un fidget idle_* tras permanecer quieto")
	assert_true(jugador._helper_anim.esta_en_fidget(), "Vivo debe reportar esta_en_fidget() == true")

	# Al cancelar (p.ej. al moverse o saltar) debe limpiarse de inmediato
	jugador._helper_anim.cancelar_fidget()
	assert_false(jugador._helper_anim.esta_en_fidget(), "cancelar_fidget() debe limpiar el fidget activo en Vivo")

	var fidget_f: String = ""
	for _i in range(80):
		fidget_f = fantasma._helper_anim.actualizar_fidget_idle(0.1, fantasma.anim_player)
		if not fidget_f.is_empty():
			break
	assert_true(fidget_f.begins_with("idle_"), "Fantasma debe activar un fidget idle_* tras permanecer quieto")
	fantasma._helper_anim.cancelar_fidget()
	assert_false(fantasma._helper_anim.esta_en_fidget(), "cancelar_fidget() debe limpiar el fidget activo en Fantasma")

func test_aura_fantasma_y_doble_salto_vivo() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma

	# Fantasma: aura_activar y aura_mantener registrados y con rotación >20°
	assert_true(fantasma.anim_player.has_animation("aura_activar"), "Fantasma debe tener aura_activar")
	assert_true(fantasma.anim_player.has_animation("aura_mantener"), "Fantasma debe tener aura_mantener")
	var skel_f := fantasma.modelo_fantasma.find_child("Skeleton3D", true, false) as Skeleton3D
	fantasma.anim_player.play("aura_mantener", 0.0)
	fantasma.anim_player.seek(0.50, true)
	fantasma.anim_player.advance(0.0)
	for hueso in ["Antebrazo.L", "Antebrazo.R", "Cadera.001"]:
		var idx := skel_f.find_bone(hueso)
		var ang := rad_to_deg(skel_f.get_bone_rest(idx).basis.get_rotation_quaternion().angle_to(skel_f.get_bone_pose_rotation(idx)))
		assert_true(ang > 20.0, "Fantasma aura_mantener debe rotar >20° %s (actual: %.1f°)" % [hueso, ang])

	fantasma.habilidad_aura.rpc_activar_aura()
	assert_true(fantasma.habilidad_aura.esta_activa(), "Aura debe activarse tras rpc_activar_aura()")
	fantasma._tiempo_aura_activar = 0.0
	fantasma._actualizar_animaciones(0.016)
	assert_eq(fantasma._anim_actual, "aura_mantener", "Fantasma debe mantener aura_mantener mientras el aura está activa")

	# Vivo: doble_salto activa pirueta y mantiene huesos de torso en 0°
	jugador._iniciar_animacion_salto_vivo(2)
	assert_true(jugador._tiempo_twirl_doble_salto > 0.0, "Segundo salto debe activar _tiempo_twirl_doble_salto")
	var skel_v := jugador.modelo_vivo.find_child("Skeleton3D", true, false) as Skeleton3D
	jugador.anim_player.play("doble_salto", 0.0)
	jugador.anim_player.seek(0.14, true)
	jugador.anim_player.advance(0.0)
	for hueso in ["Antebrazo.L", "Antebrazo.R", "Pierna.L.001", "Pierna.R.001"]:
		var idx := skel_v.find_bone(hueso)
		var ang := rad_to_deg(skel_v.get_bone_rest(idx).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx)))
		assert_true(ang > 20.0, "Vivo doble_salto debe rotar >20° %s (actual: %.1f°)" % [hueso, ang])
	for hueso_fijo in ["Brazo.L", "Brazo.R", "Pierna.L", "Pierna.R"]:
		var idx_f := skel_v.find_bone(hueso_fijo)
		var ang_f := rad_to_deg(skel_v.get_bone_rest(idx_f).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_f)))
		assert_true(ang_f < 0.5, "Vivo doble_salto debe mantener %s en 0° (actual: %.2f°)" % [hueso_fijo, ang_f])

func test_interacciones_pareja_corazones() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma

	var anims_pareja: Array[String] = ["corazon_inicio", "pareja_saludo", "pareja_susto_risa", "pareja_baile", "pareja_reverencia", "pareja_particula_curiosa", "pareja_vueltas_mareo", "pareja_escondite_susto"]
	var skel_v := jugador.modelo_vivo.find_child("Skeleton3D", true, false) as Skeleton3D
	for nom in anims_pareja:
		assert_true(jugador.anim_player.has_animation(nom), "Vivo debe tener animación de pareja: " + nom)
		assert_true(fantasma.anim_player.has_animation(nom), "Fantasma debe tener animación de pareja: " + nom)
		jugador.anim_player.play(nom, 0.0)
		jugador.anim_player.seek(0.5, true)
		jugador.anim_player.advance(0.0)
		for hueso_fijo in ["Brazo.L", "Brazo.R", "Pierna.L", "Pierna.R"]:
			var idx_f := skel_v.find_bone(hueso_fijo)
			var ang_f := rad_to_deg(skel_v.get_bone_rest(idx_f).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_f)))
			assert_true(ang_f < 0.5, "Vivo %s debe mantener %s en 0° (actual: %.2f°)" % [nom, hueso_fijo, ang_f])

	# Colocar juntos y quietos -> disparar corazon_inicio sincronizado en ambos
	jugador.global_position = Vector3.ZERO
	fantasma.global_position = Vector3(0.9, 0.0, 0.0)
	jugador.velocity = Vector3.ZERO
	fantasma.velocity = Vector3.ZERO
	jugador._disparar_interaccion_en_pareja(fantasma, "corazon_inicio")
	assert_true(jugador.en_modo_corazones, "Vivo debe entrar en en_modo_corazones")
	assert_true(fantasma.en_modo_corazones, "Fantasma debe entrar en en_modo_corazones")
	assert_eq(jugador.interaccion_pareja_actual, "corazon_inicio", "Vivo debe reproducir corazon_inicio")
	assert_eq(fantasma.interaccion_pareja_actual, "corazon_inicio", "Fantasma debe reproducir corazon_inicio")

	# Al moverse uno de ellos, ambos deben cancelar la interacción de pareja
	jugador.velocity = Vector3(3.0, 0.0, 0.0)
	jugador._actualizar_interaccion_pareja(0.016)
	assert_false(jugador.en_modo_corazones, "Vivo debe salir de en_modo_corazones al moverse")
	assert_false(fantasma.en_modo_corazones, "Fantasma debe salir de en_modo_corazones cuando Vivo se mueve")

func test_particulas_corazon_forma_y_animacion() -> void:
	var vivo_scene := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var jugador := track(vivo_scene.instantiate()) as Jugador
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(jugador)

	var p := jugador.particulas_corazon
	assert_true(p != null, "Jugador debe inicializar particulas_corazon")
	assert_true(p.scale_amount_curve != null, "particulas_corazon debe tener scale_amount_curve")
	assert_true(p.scale_amount_curve.sample(0.0) < 0.05, "Los corazones deben brotar desde escala 0")
	assert_true(p.scale_amount_curve.sample(0.12) > 1.05, "Los corazones deben tener pop-in elástico (>1.0)")
	assert_true(p.scale_amount_curve.sample(1.0) < 0.05, "Los corazones deben encogerse a 0 al desaparecer")

	assert_true(p.color_ramp != null, "particulas_corazon debe tener color_ramp")
	assert_true(p.color_ramp.sample(0.0).a < 0.05, "Alpha inicial de color_ramp debe ser 0")
	assert_true(p.color_ramp.sample(0.15).a > 0.85, "Alpha tras aparecer debe ser > 0.85")
	assert_true(p.color_ramp.sample(1.0).a < 0.05, "Alpha final de color_ramp debe desvanecerse a 0")

	assert_true(p.mesh is QuadMesh, "Malla de corazones debe ser QuadMesh")
	var mat := (p.mesh as QuadMesh).material as ShaderMaterial
	assert_true(mat != null, "Material de corazones debe ser ShaderMaterial")
	assert_eq(mat.shader, CharacterBase.SHADER_CORAZON_PARTICULA, "Debe usar corazon_particula.gdshader")
	var tex := mat.get_shader_parameter("textura_corazon") as Texture2D
	assert_true(tex != null, "Shader debe recibir textura_corazon")
	assert_eq(tex.get_width(), 256, "La textura del corazón debe ser 256x256")
	assert_eq(tex.get_height(), 256, "La textura del corazón debe ser 256x256")

func test_caminar_equilibrio_borde_y_reposo_contextual() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var suelo := track(StaticBody3D.new()) as StaticBody3D
	suelo.collision_layer = 1
	var col_suelo := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 1.0, 6.0)
	col_suelo.shape = box
	col_suelo.position = Vector3(0.0, -0.5, 0.0)
	suelo.add_child(col_suelo)

	var vivo_scene := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var fantasma_scene := ResourceLoader.load("res://scenes/characters/fantasma.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var arbol_scene := ResourceLoader.load("res://scenes/entorno/arboles/arbol_1.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene

	var jugador := track(vivo_scene.instantiate()) as Jugador
	var fantasma := track(fantasma_scene.instantiate()) as Fantasma
	var arbol := track(arbol_scene.instantiate()) as ArbolInteractivo

	if tree and tree.root:
		var red_mgr = tree.root.get_node_or_null("RedManager")
		if is_instance_valid(red_mgr):
			red_mgr.personaje_activo_solo = "vivo"
		tree.root.add_child(suelo)
		tree.root.add_child(arbol)
		arbol.global_position = Vector3(12.0, 0.0, 0.0)
		tree.root.add_child(fantasma)
		fantasma.global_position = Vector3(20.0, 0.0, 0.0)
		tree.root.add_child(jugador)
		jugador.global_position = Vector3(0.0, 0.54, -2.82)

	# 1. Verificar animaciones nuevas de Vivo y Fantasma + huesos fijos a 0°
	var skel_v := jugador.modelo_vivo.find_child("Skeleton3D", true, false) as Skeleton3D
	var anims_vivo := ["caminar", "equilibrio_borde", "idle_mirar_particulas", "idle_sentarse", "idle_sentado", "idle_acostarse", "idle_dormir", "idle_preparar_dormir_arbol", "idle_dormir_arbol"]
	for nom in anims_vivo:
		assert_true(jugador.anim_player.has_animation(nom), "Vivo debe tener animación: " + nom)
		jugador.anim_player.play(nom, 0.0)
		jugador.anim_player.seek(0.15, true)
		jugador.anim_player.advance(0.0)
		for hueso_fijo in ["Brazo.L", "Brazo.R", "Pierna.L", "Pierna.R"]:
			var idx := skel_v.find_bone(hueso_fijo)
			var ang := rad_to_deg(skel_v.get_bone_rest(idx).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx)))
			assert_true(ang < 0.5, "Vivo %s debe mantener %s en 0° (actual: %.2f°)" % [nom, hueso_fijo, ang])

	var anim_cam := jugador.anim_player.get_animation("caminar")
	assert_eq(anim_cam.loop_mode, Animation.LOOP_LINEAR, "caminar debe ser LOOP_LINEAR")
	assert_true(absf(anim_cam.length - 0.72) < 0.02, "caminar debe durar 0.72s")

	# Verificar equilibrio_borde: pies contrarrotados (8°-18°), brazos >30°, Cuerpo <=8°
	jugador.anim_player.play("equilibrio_borde", 0.0)
	jugador.anim_player.seek(0.18, true)
	jugador.anim_player.advance(0.0)
	for hueso_pie in ["Pierna.L.001", "Pierna.R.001"]:
		var idx_p := skel_v.find_bone(hueso_pie)
		var ang_p := rad_to_deg(skel_v.get_bone_rest(idx_p).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_p)))
		assert_true(ang_p >= 8.0 and ang_p <= 18.0, "Vivo equilibrio_borde debe contrarrotar %s suavemente (actual: %.2f°)" % [hueso_pie, ang_p])
	for hueso_brazo in ["Antebrazo.L", "Antebrazo.R"]:
		var idx_b := skel_v.find_bone(hueso_brazo)
		var ang_b := rad_to_deg(skel_v.get_bone_rest(idx_b).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_b)))
		assert_true(ang_b > 30.0, "Vivo equilibrio_borde debe rotar >30° %s (actual: %.1f°)" % [hueso_brazo, ang_b])
	var idx_cuerpo := skel_v.find_bone("Cuerpo")
	var ang_cuerpo := rad_to_deg(skel_v.get_bone_rest(idx_cuerpo).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_cuerpo)))
	assert_true(ang_cuerpo <= 8.0, "Vivo equilibrio_borde debe mantener Cuerpo <= 8° (actual: %.1f°)" % ang_cuerpo)

	assert_true(fantasma.anim_player.has_animation("idle_mirar_particulas"), "Fantasma debe tener idle_mirar_particulas")
	assert_true(fantasma.anim_player.has_animation("idle_dormir_flote"), "Fantasma debe tener idle_dormir_flote")
	assert_true(fantasma.anim_player.has_animation("equilibrio_borde"), "Fantasma debe tener equilibrio_borde")
	assert_true(fantasma.anim_player.has_animation("idle_preparar_dormir_flote"), "Fantasma debe tener idle_preparar_dormir_flote")

	# Verificar simetría de brazos en idle_dormir_flote del Fantasma
	var skel_f := fantasma.modelo_fantasma.find_child("Skeleton3D", true, false) as Skeleton3D
	fantasma.anim_player.play("idle_dormir_flote", 0.0)
	fantasma.anim_player.seek(0.70, true)
	fantasma.anim_player.advance(0.0)
	var idx_al := skel_f.find_bone("Antebrazo.L")
	var idx_ar := skel_f.find_bone("Antebrazo.R")
	var ang_al := rad_to_deg(skel_f.get_bone_rest(idx_al).basis.get_rotation_quaternion().angle_to(skel_f.get_bone_pose_rotation(idx_al)))
	var ang_ar := rad_to_deg(skel_f.get_bone_rest(idx_ar).basis.get_rotation_quaternion().angle_to(skel_f.get_bone_pose_rotation(idx_ar)))
	assert_true(absf(ang_al - ang_ar) < 2.0, "Fantasma idle_dormir_flote debe tener brazos simétricos (L=%.1f°, R=%.1f°)" % [ang_al, ang_ar])
	fantasma._durmiendo_flote = true
	for _i in range(60):
		fantasma._procesar_flotacion_visual(0.03, 0.0)
	assert_true(fantasma.modelo_fantasma.rotation.x < -1.20, "Fantasma durmiendo debe acostarse horizontalmente (rot.x=%.2f)" % fantasma.modelo_fantasma.rotation.x)
	assert_true(fantasma.modelo_fantasma.position.y < 0.05, "Fantasma durmiendo debe bajar al suelo (pos.y=%.3f)" % fantasma.modelo_fantasma.position.y)
	fantasma._durmiendo_flote = false
	assert_eq(Jugador.TIEMPO_PARA_SENTARSE, 30.0, "TIEMPO_PARA_SENTARSE debe ser 30s")
	assert_eq(Jugador.TIEMPO_PARA_DORMIR_SUELO, 60.0, "TIEMPO_PARA_DORMIR_SUELO debe ser 60s")
	assert_eq(Fantasma.TIEMPO_DORMIR_FANTASMA, 60.0, "TIEMPO_DORMIR_FANTASMA debe ser 60s")

	# 2. Verificar equilibrio en el borde de la plataforma (borde en z = -3.0)
	arbol.global_position = Vector3(12.0, 0.0, 0.0)
	jugador.global_position = Vector3(0.0, 0.54, -2.82)
	jugador.rotation = Vector3.ZERO
	jugador.velocity = Vector3.ZERO
	jugador.tiempo_desde_salto = 999.0
	if tree:
		for _i in range(6):
			await tree.physics_frame
	else:
		for _i in range(6):
			jugador._physics_process(0.016)
	assert_true(jugador._en_borde_plataforma, "Vivo cerca del borde mirando al vacío debe activar _en_borde_plataforma")
	assert_eq(jugador._anim_actual, "equilibrio_borde", "Vivo en borde debe reproducir equilibrio_borde")
	for _i in range(25):
		jugador._procesar_inclinacion_visual(0.02)
	assert_true(jugador.modelo_vivo.rotation.x > 0.06 and jugador.modelo_vivo.rotation.x < 0.24, "Vivo en borde debe tambalearse suavemente hacia adelante (rot.x=%.3f)" % jugador.modelo_vivo.rotation.x)
	var pies_borde := jugador.modelo_vivo.position + Basis.from_euler(jugador.modelo_vivo.rotation) * Vector3(0.0, -Jugador.ALTURA_PIVOTE_A_SUELO_VIVO, 0.0)
	var y_pies_base := jugador._pos_y_inicial_vivo + jugador._offset_y_squash_vivo - Jugador.ALTURA_PIVOTE_A_SUELO_VIVO
	assert_true(absf(pies_borde.z - jugador._pos_z_inicial_vivo) < 0.03, "Pies de Vivo deben mantenerse fijos en Z al tambalearse en el borde (dz=%.4f)" % (pies_borde.z - jugador._pos_z_inicial_vivo))
	assert_true(absf(pies_borde.y - y_pies_base) < 0.03, "Pies de Vivo deben mantenerse fijos en Y al tambalearse en el borde (dy=%.4f)" % (pies_borde.y - y_pies_base))

	# 3. Verificar dormir gradual contra árbol tras reposo prolongado
	jugador.global_position = Vector3(10.8, 0.55, 0.0)
	if tree:
		await tree.physics_frame
	jugador._tiempo_quieto_continuo = 31.0
	jugador._actualizar_reposo_contextual(0.05, true)
	assert_eq(jugador._estado_reposo_largo, "preparar_dormir_arbol", "Quieto junto a árbol debe iniciar preparar_dormir_arbol")
	assert_false(jugador.silueta_activa, "En preparar_dormir_arbol debe desactivar silueta_activa (sin X-Ray)")
	jugador._procesar_inclinacion_visual(0.025)
	assert_false(jugador.particulas_burbujas_sueno.emitting, "En preparar_dormir_arbol aún no debe emitir burbujas")
	for _i in range(70):
		jugador._actualizar_reposo_contextual(0.05, true)
	assert_eq(jugador._estado_reposo_largo, "dormir_arbol", "Tras transición gradual junto a árbol debe entrar en dormir_arbol")
	assert_false(jugador.silueta_activa, "En dormir_arbol debe mantener desactivada silueta_activa (sin X-Ray)")
	for _i in range(25):
		jugador._helper_anim.actualizar_parpadeo(0.02)
	assert_true(jugador._helper_anim.factor_parpadeo > 0.85, "Al dormir junto al árbol debe cerrar los ojos")
	for _i in range(40):
		jugador._procesar_inclinacion_visual(0.025)
	assert_true(jugador.particulas_burbujas_sueno.emitting, "En dormir_arbol debe emitir burbujas de sueño")
	var dy_arbol: float = jugador.modelo_vivo.position.y - jugador._pos_y_inicial_vivo
	assert_true(dy_arbol >= -0.10 and dy_arbol <= -0.04, "En dormir_arbol modelo_vivo.position.y debe estar en [-0.10, -0.04] sin enterrarse (actual: %.3f)" % dy_arbol)

	# Verificar que en idle_dormir_arbol y idle_sentado los brazos bajan >30° desde la T-pose
	for nom_rep in ["idle_sentado", "idle_dormir_arbol"]:
		jugador.anim_player.play(nom_rep, 0.0)
		jugador.anim_player.seek(0.0, true)
		jugador.anim_player.advance(0.0)
		for hueso_b in ["Antebrazo.L", "Antebrazo.R"]:
			var idx_b := skel_v.find_bone(hueso_b)
			var ang_b := rad_to_deg(skel_v.get_bone_rest(idx_b).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_b)))
			assert_true(ang_b > 30.0, "Vivo %s debe bajar %s >30° desde T-pose (actual: %.1f°)" % [nom_rep, hueso_b, ang_b])

	# 4. Verificar sentarse y dormir en terreno abierto + despertar al moverse
	arbol.global_position = Vector3(40.0, 0.0, 0.0)
	jugador._tiempo_quieto_continuo = 31.0
	jugador._actualizar_reposo_contextual(0.05, true)
	assert_false(jugador.silueta_activa, "En reposo sentado/dormido debe mantener desactivada silueta_activa (sin X-Ray)")
	assert_true(jugador._estado_reposo_largo in ["sentarse", "sentado"], "Quieto > 30s sin árbol debe sentarse")
	for _i in range(25):
		jugador._actualizar_reposo_contextual(0.05, true)
	assert_eq(jugador._estado_reposo_largo, "sentado", "Tras transición sentarse debe pasar a sentado")
	for _i in range(40):
		jugador._procesar_inclinacion_visual(0.025)
	var dy_sentado: float = jugador.modelo_vivo.position.y - jugador._pos_y_inicial_vivo
	assert_true(dy_sentado >= -0.20 and dy_sentado <= -0.14, "En idle_sentado modelo_vivo.position.y debe estar en [-0.20, -0.14] (actual: %.3f)" % dy_sentado)
	jugador._tiempo_quieto_continuo = 61.0
	jugador._actualizar_reposo_contextual(0.05, true)
	assert_eq(jugador._estado_reposo_largo, "acostarse", "Quieto > 60s sin árbol debe iniciar acostarse")
	for _i in range(32):
		jugador._actualizar_reposo_contextual(0.05, true)
	assert_eq(jugador._estado_reposo_largo, "dormir", "Tras transición acostarse debe pasar a dormir")
	for _i in range(25):
		jugador._helper_anim.actualizar_parpadeo(0.02)
	assert_true(jugador._helper_anim.factor_parpadeo > 0.85, "Al dormir en suelo debe cerrar los ojos")
	for _i in range(45):
		jugador._procesar_inclinacion_visual(0.025)
	assert_true(absf(jugador.modelo_vivo.rotation.x - (-0.42)) < 0.08, "Al dormir debe mantener la base sentada fija (rot.x=%.2f)" % jugador.modelo_vivo.rotation.x)
	assert_true(absf(jugador.modelo_vivo.rotation.z) < 0.08, "Al dormir debe mantener rot.z fijo (actual: %.2f)" % jugador.modelo_vivo.rotation.z)
	var dy_dormir: float = jugador.modelo_vivo.position.y - jugador._pos_y_inicial_vivo
	assert_true(dy_dormir >= -0.20 and dy_dormir <= -0.14, "En idle_dormir modelo_vivo.position.y debe estar en [-0.20, -0.14] (actual: %.3f)" % dy_dormir)
	assert_true(jugador.particulas_burbujas_sueno != null, "Vivo debe tener particulas_burbujas_sueno")
	assert_true(jugador.particulas_burbujas_sueno.emitting, "Vivo dormido debe emitir burbujas de sueño")
	assert_true(fantasma.particulas_burbujas_sueno != null, "Fantasma debe tener particulas_burbujas_sueno")
	fantasma._durmiendo_flote = true
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_true(fantasma.particulas_burbujas_sueno.emitting, "Fantasma dormido debe emitir burbujas de sueño")
	fantasma._durmiendo_flote = false
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_false(fantasma.particulas_burbujas_sueno.emitting, "Fantasma despierto debe detener burbujas de sueño")
	# Verificar cabeceo en la parte superior (Cuerpo y Pelo) en t=2.05s
	jugador.anim_player.play("idle_dormir", 0.0)
	jugador.anim_player.seek(2.05, true)
	jugador.anim_player.advance(0.0)
	var idx_pelo := skel_v.find_bone("Pelo")
	var ang_cuerpo_nod := rad_to_deg(skel_v.get_bone_rest(idx_cuerpo).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_cuerpo)))
	var ang_pelo_nod := rad_to_deg(skel_v.get_bone_rest(idx_pelo).basis.get_rotation_quaternion().angle_to(skel_v.get_bone_pose_rotation(idx_pelo)))
	assert_true(ang_cuerpo_nod > 5.0 and ang_cuerpo_nod <= 10.0, "En idle_dormir t=2.05s Cuerpo debe cabecear (actual: %.1f°)" % ang_cuerpo_nod)
	assert_true(ang_pelo_nod > 20.0, "En idle_dormir t=2.05s Pelo debe acompañar cabeceo (actual: %.1f°)" % ang_pelo_nod)
	jugador._actualizar_reposo_contextual(0.05, false)
	jugador._procesar_inclinacion_visual(0.025)
	assert_true(jugador.silueta_activa, "Al despertar debe restaurarse silueta_activa")
	assert_false(jugador.particulas_burbujas_sueno.emitting, "Vivo despierto debe detener burbujas de sueño")
	assert_eq(jugador._estado_reposo_largo, "", "Al moverse debe cancelar el reposo largo")
	for _i in range(25):
		jugador._helper_anim.actualizar_parpadeo(0.02)
	assert_true(jugador._helper_anim.factor_parpadeo < 0.15, "Al despertar debe reabrir los ojos")

	# 5. Verificar exclusión de flores en stencil X-Ray
	var shader_flores := FileAccess.get_file_as_string("res://shaders/entorno/vegetacion/flores_estilizadas.gdshader")
	assert_true(shader_flores.contains("stencil_mode write, compare_always, 1"), "flores_estilizadas.gdshader debe escribir stencil 1 para excluir flores del X-Ray")

	# 6. Verificar borde y sueño gradual del Fantasma
	fantasma.global_position = Vector3(0.0, 0.54, -2.82)
	fantasma.rotation = Vector3.ZERO
	fantasma.velocity = Vector3.ZERO
	if tree:
		for _i in range(4):
			await tree.physics_frame
	assert_true(fantasma._comprobar_borde_plataforma(), "Fantasma cerca del borde mirando al vacío debe detectar borde")
	fantasma._tiempo_quieto_continuo = 61.0
	fantasma.global_position = Vector3(0.0, 0.54, 0.0)
	if tree:
		await tree.physics_frame
	fantasma._actualizar_animaciones(0.05)
	assert_eq(fantasma._estado_sueno_fantasma, "preparar", "Fantasma quieto > 60s debe iniciar transición preparar")
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_false(fantasma.particulas_burbujas_sueno.emitting, "Durante preparar Fantasma aún no debe emitir burbujas")
	for _i in range(70):
		fantasma._actualizar_animaciones(0.05)
	assert_eq(fantasma._estado_sueno_fantasma, "dormir", "Tras transición gradual Fantasma debe entrar en dormir")
	assert_true(fantasma._durmiendo_flote, "Fantasma en dormir debe tener _durmiendo_flote == true")
	assert_false(fantasma.silueta_activa, "Fantasma en dormir debe desactivar silueta_activa (sin X-Ray)")
	for _i in range(25):
		fantasma._helper_anim.actualizar_parpadeo(0.02)
	assert_true(fantasma._helper_anim.factor_parpadeo > 0.85, "Fantasma en dormir debe cerrar los ojos")
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_true(fantasma.particulas_burbujas_sueno.emitting, "Fantasma en dormir debe emitir burbujas")
	fantasma._tiempo_quieto_continuo = 0.0
	fantasma._actualizar_animaciones(0.05)
	assert_true(fantasma.silueta_activa, "Al despertar Fantasma debe restaurar silueta_activa")

func test_arbol_fantasma_y_compartido_juntos_o_espaldas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var suelo := track(StaticBody3D.new()) as StaticBody3D
	suelo.collision_layer = 1
	var col_suelo := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	col_suelo.shape = box
	col_suelo.position = Vector3(0.0, -0.5, 0.0)
	suelo.add_child(col_suelo)

	var vivo_scene := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var fantasma_scene := ResourceLoader.load("res://scenes/characters/fantasma.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var arbol_scene := ResourceLoader.load("res://scenes/entorno/arboles/arbol_1.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene

	var jugador := track(vivo_scene.instantiate()) as Jugador
	var fantasma := track(fantasma_scene.instantiate()) as Fantasma
	var arbol := track(arbol_scene.instantiate()) as ArbolInteractivo

	if tree and tree.root:
		var red_mgr = tree.root.get_node_or_null("RedManager")
		if is_instance_valid(red_mgr):
			red_mgr.personaje_activo_solo = "vivo"
		tree.root.add_child(suelo)
		tree.root.add_child(arbol)
		arbol.global_position = Vector3(12.0, 0.0, 0.0)
		tree.root.add_child(jugador)
		tree.root.add_child(fantasma)
		jugador.global_position = Vector3(25.0, 0.54, 0.0)
		fantasma.global_position = Vector3(10.6, 0.54, 0.0)
		jugador.velocity = Vector3.ZERO
		fantasma.velocity = Vector3.ZERO
		for _i in range(4):
			await tree.physics_frame

	assert_true(fantasma.anim_player.has_animation("idle_preparar_dormir_arbol"), "Fantasma debe tener idle_preparar_dormir_arbol")
	assert_true(fantasma.anim_player.has_animation("idle_dormir_arbol"), "Fantasma debe tener idle_dormir_arbol")

	# 1. Fantasma solo junto al árbol -> preparar_arbol -> dormir_arbol sin X-Ray y con burbujas
	fantasma._tiempo_quieto_continuo = 31.0
	fantasma._actualizar_animaciones(0.05)
	assert_eq(fantasma._estado_sueno_fantasma, "preparar_arbol", "Fantasma quieto junto a árbol debe iniciar preparar_arbol")
	assert_false(fantasma.silueta_activa, "Fantasma en preparar_arbol debe desactivar silueta_activa (sin X-Ray)")
	assert_true(fantasma.esta_durmiendo_en_arbol(), "esta_durmiendo_en_arbol debe ser true en preparar_arbol")
	for _i in range(70):
		fantasma._actualizar_animaciones(0.05)
	assert_eq(fantasma._estado_sueno_fantasma, "dormir_arbol", "Fantasma debe pasar a dormir_arbol tras transición gradual")
	assert_false(fantasma.silueta_activa, "Fantasma en dormir_arbol debe mantener silueta_activa == false")
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_true(fantasma.particulas_burbujas_sueno.emitting, "Fantasma en dormir_arbol debe emitir burbujas de sueño")

	# 2. Ambos del mismo lado del árbol -> "juntos" (lados opuestos, mirando en dirección similar)
	jugador.global_position = Vector3(10.7, 0.54, 0.35)
	fantasma.global_position = Vector3(10.7, 0.54, -0.35)
	jugador.velocity = Vector3.ZERO
	fantasma.velocity = Vector3.ZERO
	if tree:
		for _i in range(4):
			await tree.physics_frame
	jugador._tiempo_quieto_continuo = 31.0
	fantasma._tiempo_quieto_continuo = 31.0
	for _i in range(25):
		jugador._actualizar_reposo_contextual(0.05, true)
		fantasma._actualizar_animaciones(0.05)
	assert_eq(jugador._modo_arbol_compartido, "juntos", "Vivo junto a Fantasma del mismo lado del árbol debe entrar en 'juntos'")
	assert_eq(fantasma._modo_arbol_compartido, "juntos", "Fantasma junto a Vivo del mismo lado del árbol debe entrar en 'juntos'")
	assert_true(jugador._signo_lado_arbol * fantasma._signo_lado_arbol < 0.0, "En 'juntos' deben elegir lados opuestos (_signo_lado_arbol)")
	var fwd_vj := -jugador.global_transform.basis.z
	fwd_vj.y = 0.0
	var fwd_fj := -fantasma.global_transform.basis.z
	fwd_fj.y = 0.0
	assert_true(fwd_vj.normalized().dot(fwd_fj.normalized()) > 0.3, "En 'juntos' deben mirar aproximadamente en la misma dirección hacia afuera (dot=%.2f)" % fwd_vj.normalized().dot(fwd_fj.normalized()))

	# 3. Uno frente al árbol y el otro atrás -> "espaldas" (mirando en direcciones opuestas)
	jugador.global_position = Vector3(10.6, 0.54, 0.0)
	fantasma.global_position = Vector3(13.4, 0.54, 0.0)
	jugador.velocity = Vector3.ZERO
	fantasma.velocity = Vector3.ZERO
	if tree:
		for _i in range(4):
			await tree.physics_frame
	jugador._tiempo_quieto_continuo = 31.0
	fantasma._tiempo_quieto_continuo = 31.0
	for _i in range(25):
		jugador._actualizar_reposo_contextual(0.05, true)
		fantasma._actualizar_animaciones(0.05)
	assert_eq(jugador._modo_arbol_compartido, "espaldas", "Vivo con Fantasma atrás del árbol debe entrar en 'espaldas'")
	assert_eq(fantasma._modo_arbol_compartido, "espaldas", "Fantasma con Vivo atrás del árbol debe entrar en 'espaldas'")
	var fwd_ve := -jugador.global_transform.basis.z
	fwd_ve.y = 0.0
	var fwd_fe := -fantasma.global_transform.basis.z
	fwd_fe.y = 0.0
	assert_true(fwd_ve.normalized().dot(fwd_fe.normalized()) < -0.5, "En 'espaldas' deben mirar en direcciones opuestas (dot=%.2f)" % fwd_ve.normalized().dot(fwd_fe.normalized()))

func test_nuevas_interacciones_pareja_coreografia() -> void:
	var chars := _instanciar_personajes()
	var jugador := chars[0] as Jugador
	var fantasma := chars[1] as Fantasma
	jugador.global_position = Vector3.ZERO
	fantasma.global_position = Vector3(1.0, 0.0, 0.0)
	jugador.velocity = Vector3.ZERO
	fantasma.velocity = Vector3.ZERO

	# 1. pareja_particula_curiosa: la partícula ambiental aparece y orbita, y se oculta al cancelar
	jugador._disparar_interaccion_en_pareja(fantasma, "pareja_particula_curiosa")
	jugador._tiempo_interaccion_pareja_transcurrido = 1.80
	jugador._procesar_inclinacion_visual(0.05)
	assert_true(is_instance_valid(jugador._particula_pareja_curiosa) and jugador._particula_pareja_curiosa.visible, "Partícula curiosa debe ser visible durante pareja_particula_curiosa")
	var pos_p1 := jugador._particula_pareja_curiosa.global_position
	jugador._tiempo_interaccion_pareja_transcurrido = 2.60
	jugador._procesar_inclinacion_visual(0.05)
	assert_true(jugador._particula_pareja_curiosa.global_position.distance_to(pos_p1) > 0.25, "Partícula curiosa debe orbitar alrededor de ambos")
	jugador._cancelar_interaccion_en_pareja(fantasma)
	assert_false(jugador._particula_pareja_curiosa.visible, "Partícula curiosa debe ocultarse al cancelar")

	# 2. pareja_vueltas_mareo: Fantasma orbita mirando al frente (tangente), Vivo gira con pasos y cae sentado mareado
	jugador._disparar_interaccion_en_pareja(fantasma, "pareja_vueltas_mareo")
	fantasma._tiempo_interaccion_pareja_transcurrido = 0.70
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_true(absf(fantasma.modelo_fantasma.position.x - fantasma._pos_x_inicial_fantasma) > 0.20 or absf(fantasma.modelo_fantasma.position.z - fantasma._pos_z_inicial_fantasma) > 0.20, "Fantasma debe orbitar alrededor de Vivo en pareja_vueltas_mareo")
	var theta_test: float = smoothstep(0.0, 2.65, 0.70) * 2.0 * TAU
	var rot_esperada_tang: float = fantasma._rotacion_inicial_modelo_fantasma.y + theta_test - PI * 0.5
	assert_true(absf(wrapf(fantasma.modelo_fantasma.rotation.y - rot_esperada_tang, -PI, PI)) < 0.20, "Fantasma debe mirar hacia el frente tangente de su órbita")
	jugador._tiempo_interaccion_pareja_transcurrido = 3.50
	for _i in range(25):
		jugador._procesar_inclinacion_visual(0.05)
	assert_true(jugador.modelo_vivo.rotation.x < -0.35, "Vivo debe caer sentado mareado en pareja_vueltas_mareo (rot.x=%.2f)" % jugador.modelo_vivo.rotation.x)
	jugador._cancelar_interaccion_en_pareja(fantasma)

	# 3. pareja_escondite_susto: Fantasma se esconde sin X-Ray desde que baja, luego salta y Vivo tarda un instante en asustarse
	jugador._disparar_interaccion_en_pareja(fantasma, "pareja_escondite_susto")
	fantasma._tiempo_interaccion_pareja_transcurrido = 0.40
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_false(fantasma.silueta_activa, "Fantasma no debe mostrar X-Ray mientras baja al suelo en t=0.40s")
	fantasma._tiempo_interaccion_pareja_transcurrido = 1.80
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_false(fantasma.modelo_fantasma.visible, "Fantasma debe ocultarse bajo tierra en t=1.80s")
	assert_false(fantasma.silueta_activa, "Fantasma oculto bajo tierra no debe mostrar X-Ray")
	fantasma._tiempo_interaccion_pareja_transcurrido = 3.05
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	jugador._offset_reposo_vivo = Vector3.ZERO
	jugador._tiempo_interaccion_pareja_transcurrido = 3.05
	jugador._procesar_inclinacion_visual(0.05)
	assert_true(jugador.modelo_vivo.position.y < jugador._pos_y_inicial_vivo + 0.05, "Vivo debe tardar un instante en procesar el susto antes de saltar (t=3.05s)")
	fantasma._tiempo_interaccion_pareja_transcurrido = 3.20
	fantasma._procesar_flotacion_visual(0.05, 0.0)
	assert_true(fantasma.modelo_fantasma.visible, "Fantasma debe reaparecer al saltar asustando en t=3.20s")
	jugador._tiempo_interaccion_pareja_transcurrido = 3.53
	for _i in range(20):
		jugador._procesar_inclinacion_visual(0.05)
	assert_true(jugador.modelo_vivo.position.y > jugador._pos_y_inicial_vivo + 0.15, "Vivo debe saltar asustado tras el retraso de reacción (pos.y=%.3f, base=%.3f)" % [jugador.modelo_vivo.position.y, jugador._pos_y_inicial_vivo])
	jugador._cancelar_interaccion_en_pareja(fantasma)
	assert_true(fantasma.modelo_fantasma.visible, "Al cancelar debe restaurarse visibilidad de Fantasma")
	assert_true(fantasma.silueta_activa, "Al cancelar debe restaurarse silueta_activa de Fantasma")

	# 4. Shuffle-Bag de interacciones de pareja: sin repetidas en cada ciclo ni consecutivas entre ciclos
	CharacterBase._bolsa_interacciones_pareja.clear()
	CharacterBase._ultima_interaccion_pareja_global = ""
	var n_pareja: int = AnimacionPersonajeHelper.INTERACCIONES_PAREJA.size()
	var vistos_ciclo1: Array[String] = []
	var prev_p: String = ""
	for i in range(n_pareja * 2):
		var pick: String = CharacterBase._siguiente_interaccion_pareja()
		assert_true(pick != prev_p, "Interacción de pareja no debe repetirse dos veces seguidas (%s)" % pick)
		prev_p = pick
		if i < n_pareja:
			assert_false(pick in vistos_ciclo1, "Primera baraja no debe repetir %s" % pick)
			vistos_ciclo1.append(pick)
	assert_eq(vistos_ciclo1.size(), n_pareja, "La baraja debe cubrir todas las interacciones de pareja antes de repetir")

	# 5. Shuffle-Bag de fidgets idle: sin repetidas en cada ciclo ni consecutivas
	var helper := jugador._helper_anim
	var n_fidgets: int = helper._fidgets_disponibles.size()
	var fidgets_ciclo1: Array[String] = []
	var prev_f: String = ""
	helper._bolsa_fidgets.clear()
	helper._ultimo_fidget = ""
	for i in range(n_fidgets * 2):
		helper._fidget_actual = ""
		helper._tiempo_quieto_para_fidget = 0.0
		var f_pick: String = helper.actualizar_fidget_idle(0.1, jugador.anim_player)
		assert_true(not f_pick.is_empty(), "Shuffle-Bag de fidgets debe devolver animación válida")
		assert_true(f_pick != prev_f, "Fidget idle no debe repetirse dos veces seguidas (%s)" % f_pick)
		prev_f = f_pick
		if i < n_fidgets:
			assert_false(f_pick in fidgets_ciclo1, "Primera baraja de fidgets no debe repetir %s" % f_pick)
			fidgets_ciclo1.append(f_pick)
	assert_eq(fidgets_ciclo1.size(), n_fidgets, "La baraja de fidgets debe cubrir todos antes de repetir")
