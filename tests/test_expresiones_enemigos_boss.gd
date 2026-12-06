@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## ==============================================================================
## SUITE DE PRUEBAS: EXPRESIONES FACIALES Y ANIMACIONES DE ENEMIGO Y JEFE
## Verifica cejas, parpadeo/escala de ojos, boca emisiva, copete, fidgets idle
## y sincronización de fade/tangibilidad en EnemigoEspectral y BossEspectral.
## ==============================================================================

func suite_name() -> String:
	return "expresiones_enemigos_boss"

func _instanciar_enemigo() -> EnemigoEspectral:
	var escena := ResourceLoader.load("res://scenes/components/peligros/enemigo_espectral.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var enemigo := track(escena.instantiate()) as EnemigoEspectral
	enemigo.activar_solo_en_zona = false
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(enemigo)
	return enemigo

func _instanciar_boss() -> BossEspectral:
	var escena := ResourceLoader.load("res://scenes/components/peligros/boss_espectral.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var boss := track(escena.instantiate()) as BossEspectral
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(boss)
	return boss

func test_inicializacion_materiales_expresion() -> void:
	var enemigo := _instanciar_enemigo()
	var boss := _instanciar_boss()

	assert_true(enemigo._expresion_helper != null, "EnemigoEspectral debe inicializar _expresion_helper")
	assert_true(boss._expresion_helper != null, "BossEspectral debe inicializar _expresion_helper")

	var cejas_e := enemigo._expresion_helper.obtener_mat_cejas()
	var boca_e := enemigo._expresion_helper.obtener_mat_boca()
	var cuerpo_e := enemigo._expresion_helper.obtener_mat_cuerpo_rostro()
	var ojos_mat_e := enemigo._expresion_helper.obtener_mat_ojos()
	assert_true(cejas_e is ShaderMaterial, "Enemigo debe tener ShaderMaterial en cejas")
	assert_eq(float(cejas_e.get_shader_parameter("ceja_activa")), 1.0, "Enemigo cejas deben tener ceja_activa == 1.0")
	assert_true(cuerpo_e is ShaderMaterial, "Enemigo debe tener ShaderMaterial sincronizado en cuerpo")
	assert_eq(float(cuerpo_e.get_shader_parameter("boca_activa")), 1.0, "Enemigo cuerpo debe tener boca_activa == 1.0")
	assert_true(boca_e is ShaderMaterial, "Enemigo debe tener ShaderMaterial en boca")
	assert_eq(boca_e.shader, ExpresionEspectralHelper.SHADER_BOCA, "Enemigo boca debe usar boca_espectral.gdshader")
	assert_true(ojos_mat_e is ShaderMaterial, "Enemigo debe tener ShaderMaterial en ojos")
	assert_eq(ojos_mat_e.shader, ExpresionEspectralHelper.SHADER_OJOS, "Enemigo ojos debe usar ojos_espectrales.gdshader")

	var cejas_b := boss._expresion_helper.obtener_mat_cejas()
	var boca_b := boss._expresion_helper.obtener_mat_boca()
	var cuerpo_b := boss._expresion_helper.obtener_mat_cuerpo_rostro()
	var ojos_mat_b := boss._expresion_helper.obtener_mat_ojos()
	assert_true(cejas_b is ShaderMaterial, "Boss debe tener ShaderMaterial en cejas")
	assert_eq(float(cejas_b.get_shader_parameter("ceja_activa")), 1.0, "Boss cejas deben tener ceja_activa == 1.0")
	assert_true(cuerpo_b is ShaderMaterial, "Boss debe tener ShaderMaterial sincronizado en cuerpo")
	assert_eq(float(cuerpo_b.get_shader_parameter("boca_activa")), 1.0, "Boss cuerpo debe tener boca_activa == 1.0")
	assert_true(boca_b is ShaderMaterial, "Boss debe tener ShaderMaterial en boca")
	assert_eq(boca_b.shader, ExpresionEspectralHelper.SHADER_BOCA, "Boss boca debe usar boca_espectral.gdshader")
	assert_true(ojos_mat_b is ShaderMaterial, "Boss debe tener ShaderMaterial en ojos")
	assert_eq(ojos_mat_b.shader, ExpresionEspectralHelper.SHADER_OJOS, "Boss ojos debe usar ojos_espectrales.gdshader")

func test_expresiones_panico_y_ataque() -> void:
	var enemigo := _instanciar_enemigo()
	var boss := _instanciar_boss()

	# Pánico vulnerable
	enemigo._establecer_tangibilidad(true)
	boss._establecer_tangibilidad(true)
	for _i in range(25):
		enemigo._animar_flotacion_y_manos(0.02)
		boss._animar_flotacion_y_manos(0.02)

	var mat_ojos_e := enemigo._expresion_helper.obtener_mat_ojos()
	var mat_boca_e := enemigo._expresion_helper.obtener_mat_boca()
	var mat_cuerpo_e := enemigo._expresion_helper.obtener_mat_cuerpo_rostro()
	assert_true(float(mat_ojos_e.get_shader_parameter("ojo_escala_y")) > 1.08, "Enemigo en pánico debe abrir más los ojos")
	assert_true(float(enemigo._expresion_helper.obtener_mat_cejas().get_shader_parameter("ceja_altura_izq")) > 0.03, "Enemigo en pánico debe subir las cejas")
	assert_true(float(mat_boca_e.get_shader_parameter("ancho_boca")) < 0.88, "Enemigo en pánico debe encoger ancho de boca")
	assert_true(absf(float(mat_boca_e.get_shader_parameter("apertura_boca")) - float(mat_cuerpo_e.get_shader_parameter("apertura_boca"))) < 0.0001, "Enemigo cuerpo y boca deben sincronizar apertura_boca")

	var mat_ojos_b := boss._expresion_helper.obtener_mat_ojos()
	var mat_boca_b := boss._expresion_helper.obtener_mat_boca()
	var mat_cuerpo_b := boss._expresion_helper.obtener_mat_cuerpo_rostro()
	assert_true(float(mat_ojos_b.get_shader_parameter("ojo_escala_y")) > 1.08, "Boss en pánico debe abrir más los ojos")
	assert_true(float(boss._expresion_helper.obtener_mat_cejas().get_shader_parameter("ceja_altura_izq")) > 0.03, "Boss en pánico debe subir las cejas")
	assert_true(float(mat_boca_b.get_shader_parameter("ancho_boca")) < 0.88, "Boss en pánico debe encoger ancho de boca")
	assert_true(absf(float(mat_boca_b.get_shader_parameter("ancho_boca")) - float(mat_cuerpo_b.get_shader_parameter("ancho_boca"))) < 0.0001, "Boss cuerpo y boca deben sincronizar ancho_boca")

	# Furia / Ataque
	enemigo._establecer_tangibilidad(false)
	enemigo.estado_actual = EnemigoEspectral.Estado.ANTICIPANDO_ATAQUE
	boss._establecer_tangibilidad(false)
	boss.estado_actual = BossEspectral.Estado.LANZANDO_TORNADO
	for _i in range(25):
		enemigo._animar_flotacion_y_manos(0.02)
		boss._animar_flotacion_y_manos(0.02)

	var mat_cejas_e := enemigo._expresion_helper.obtener_mat_cejas()
	var mat_cejas_b := boss._expresion_helper.obtener_mat_cejas()
	assert_true(float(mat_cejas_e.get_shader_parameter("ceja_altura_izq")) < -0.015, "Enemigo atacando debe fruncir las cejas")
	assert_true(float(mat_boca_e.get_shader_parameter("apertura_boca")) > 1.15, "Enemigo atacando debe abrir la boca")
	assert_true(float(mat_cejas_b.get_shader_parameter("ceja_altura_izq")) < -0.015, "Boss atacando debe fruncir las cejas")
	assert_true(float(mat_boca_b.get_shader_parameter("apertura_boca")) > 1.20, "Boss atacando debe rugir con boca abierta")
	assert_true(absf(float(mat_cejas_b.get_shader_parameter("ceja_angulo_der")) - float(mat_ojos_b.get_shader_parameter("ceja_angulo_der"))) < 0.0001, "Boss ojos deben recibir el ángulo exacto de ceja")
	assert_true(absf(float(mat_cejas_b.get_shader_parameter("ceja_altura_der")) - float(mat_ojos_b.get_shader_parameter("ceja_altura_der"))) < 0.0001, "Boss ojos deben recibir la altura exacta de ceja")

func test_parpadeo_fidgets_y_sincronizacion() -> void:
	var enemigo := _instanciar_enemigo()
	var boss := _instanciar_boss()

	# Parpadeo forzado
	enemigo._expresion_helper.forzar_parpadeo(false)
	var max_parpadeo: float = 0.0
	for _i in range(15):
		enemigo._expresion_helper.actualizar(0.012, ExpresionEspectralHelper.Expresion.NEUTRAL_IDLE, true)
		max_parpadeo = maxf(max_parpadeo, float(enemigo._expresion_helper.obtener_mat_ojos().get_shader_parameter("factor_parpadeo")))
	assert_true(max_parpadeo > 0.85, "El parpadeo debe elevar factor_parpadeo por encima de 0.85")

	# Fidgets idle se activan y cancelan
	boss._expresion_helper.forzar_fidget("risita")
	boss._expresion_helper.actualizar(0.05, ExpresionEspectralHelper.Expresion.NEUTRAL_IDLE, true)
	assert_eq(boss._expresion_helper.obtener_expresion_actual(), ExpresionEspectralHelper.Expresion.RISITA_MALVADA, "Fidget risita debe activar RISITA_MALVADA")
	boss._expresion_helper.actualizar(0.05, ExpresionEspectralHelper.Expresion.RUGIDO_ATAQUE, false)
	assert_eq(boss._expresion_helper.obtener_expresion_actual(), ExpresionEspectralHelper.Expresion.RUGIDO_ATAQUE, "Al entrar en ataque debe cancelar el fidget idle")

	# Sincronización de fade y tangibilidad
	enemigo._set_transparencia_modelo(0.6)
	assert_true(absf(float(enemigo._expresion_helper.obtener_mat_cejas().get_shader_parameter("fade")) - 0.6) < 0.01, "Cejas deben sincronizar fade")
	assert_true(absf(float(enemigo._expresion_helper.obtener_mat_cuerpo_rostro().get_shader_parameter("fade")) - 0.6) < 0.01, "Cuerpo rostro debe sincronizar fade")
	assert_true(absf(float(enemigo._expresion_helper.obtener_mat_boca().get_shader_parameter("fade")) - 0.6) < 0.01, "Boca debe sincronizar fade")
	assert_true(absf(float(enemigo._expresion_helper.obtener_mat_ojos().get_shader_parameter("fade")) - 0.6) < 0.01, "Ojos deben sincronizar fade")
