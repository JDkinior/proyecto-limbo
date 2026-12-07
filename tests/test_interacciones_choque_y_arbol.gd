@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## ==============================================================================
## SUITE DE PRUEBAS: CHOQUE DE DASH DEL VIVO Y ÁRBOLES INTERACTIVOS
## Verifica animaciones esqueléticas de choque (huesos fijos a 0°),
## rebote/sacudida/levantamiento de El Vivo, reacción del árbol al choque
## y brillo + partículas ascendentes del árbol con el Aura del Fantasma.
## ==============================================================================

func suite_name() -> String:
	return "interacciones_choque_y_arbol"

func _crear_suelo() -> StaticBody3D:
	var suelo := track(StaticBody3D.new()) as StaticBody3D
	suelo.collision_layer = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	suelo.add_child(col)
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(suelo)
	return suelo

func test_animaciones_choque_registradas_y_huesos_fijos() -> void:
	var vivo_scene := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var jugador := track(vivo_scene.instantiate()) as Jugador
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(jugador)

	var skel := jugador.modelo_vivo.find_child("Skeleton3D", true, false) as Skeleton3D
	for nom in ["choque_rebote", "choque_sacudirse_levantarse"]:
		assert_true(jugador.anim_player.has_animation(nom), "Vivo debe tener animación: " + nom)
		jugador.anim_player.play(nom, 0.0)
		jugador.anim_player.seek(0.14, true)
		jugador.anim_player.advance(0.0)
		for hueso_fijo in ["Brazo.L", "Brazo.R", "Pierna.L", "Pierna.R"]:
			var idx := skel.find_bone(hueso_fijo)
			var ang := rad_to_deg(skel.get_bone_rest(idx).basis.get_rotation_quaternion().angle_to(skel.get_bone_pose_rotation(idx)))
			assert_true(ang < 0.5, "Vivo %s debe mantener %s en 0° (actual: %.2f°)" % [nom, hueso_fijo, ang])

func test_choque_dash_vivo_contra_arbol() -> void:
	var _suelo := _crear_suelo()
	var vivo_scene := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var arbol_scene := ResourceLoader.load("res://scenes/entorno/arboles/arbol_1.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene

	var jugador := track(vivo_scene.instantiate()) as Jugador
	var arbol := track(arbol_scene.instantiate()) as ArbolInteractivo
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		var red_mgr = tree.root.get_node_or_null("RedManager")
		if is_instance_valid(red_mgr):
			red_mgr.personaje_activo_solo = "vivo"
		tree.root.add_child(arbol)
		tree.root.add_child(jugador)

	arbol.global_position = Vector3(0.0, 0.0, -2.0)
	jugador.global_position = Vector3(0.0, 0.65, -0.45)
	if tree:
		await tree.physics_frame
		await tree.physics_frame

	var sacudidas: Array[int] = [0]
	arbol.arbol_sacudido.connect(func(_a): sacudidas[0] += 1)

	# Simular dive aéreo hacia el árbol (-Z)
	jugador.ejecutar_dive(Vector3.FORWARD)
	for _i in range(20):
		if tree:
			await tree.physics_frame
		else:
			jugador._physics_process(0.016)
			arbol._process(0.016)
		if jugador._en_choque_dash:
			break

	assert_true(jugador._en_choque_dash, "Vivo debe entrar en _en_choque_dash al chocar con el árbol")
	assert_true(jugador.velocity.z > 1.0, "Vivo debe rebotar hacia atrás (+Z) tras chocar")
	assert_eq(sacudidas[0], 1, "El árbol debe emitir arbol_sacudido al recibir el choque")
	assert_true(arbol._tiempo_sacudida > 0.0, "El árbol debe iniciar su sacudida")
	assert_true(arbol._particulas_choque.emitting, "El árbol debe soltar ráfaga de hojas al chocar")

	# Simular caída y recuperación completa (sacudida + levantarse)
	for _i in range(85):
		jugador._physics_process(0.016)
		arbol._process(0.016)

	assert_false(jugador._en_choque_dash, "Vivo debe recuperar el control tras sacudirse y levantarse")

func test_aura_fantasma_ilumina_arbol_y_suelta_particulas() -> void:
	var fantasma_scene := ResourceLoader.load("res://scenes/characters/fantasma.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var arbol_scene := ResourceLoader.load("res://scenes/entorno/arboles/arbol_1.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene

	var fantasma := track(fantasma_scene.instantiate()) as Fantasma
	var arbol := track(arbol_scene.instantiate()) as ArbolInteractivo
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(arbol)
		tree.root.add_child(fantasma)

	arbol.global_position = Vector3(0.0, 0.0, 0.0)
	fantasma.global_position = Vector3(2.5, 0.5, 0.0)

	fantasma.habilidad_aura.intentar_activar()
	for _i in range(30):
		fantasma.habilidad_aura._process(0.02)
		arbol._process(0.02)

	assert_true(arbol._aura_activa, "El árbol debe detectar el aura del Fantasma")
	assert_true(arbol.obtener_aura_brillo() > 0.5, "Las hojas del árbol deben brillar con el aura (actual: %.2f)" % arbol.obtener_aura_brillo())
	assert_true(arbol._particulas_aura.emitting, "El árbol debe soltar partículas hacia arriba con el aura")

	# Desactivar aura -> brillo baja y partículas se apagan
	fantasma.habilidad_aura.desactivar()
	for _i in range(30):
		arbol._process(0.02)

	assert_false(arbol._aura_activa, "El árbol debe desactivar el estado de aura al apagarla")
	assert_true(arbol.obtener_aura_brillo() < 0.05, "El brillo del árbol debe volver a 0")
	assert_false(arbol._particulas_aura.emitting, "Las partículas ascendentes deben detenerse al apagar el aura")
