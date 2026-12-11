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
	assert_true(mat_vivo.next_pass != null, "El material de ojos de Vivo debe conservar next_pass X-Ray")
	assert_true(mat_fantasma.next_pass != null, "El material de ojos de Fantasma debe conservar next_pass X-Ray")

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

	var anims_pareja: Array[String] = ["corazon_inicio", "pareja_saludo", "pareja_susto_risa", "pareja_baile", "pareja_reverencia"]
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
