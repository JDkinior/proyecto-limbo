@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

## ==============================================================================
## SUITE DE PRUEBAS: ÁRBOL CON CAÍDA FLUIDA POR PROXIMIDAD
## Verifica activación por cercanía de El Vivo, curva de caída suave (sin salto
## abrupto), emisión de partículas de polvo y hojas, rebote amortiguado y
## configuración en Nivel 1 (sin activarse en el punto de aparición).
## ==============================================================================

const SCRIPT_ARBOL_CAIDA = preload("res://scripts/entorno/arboles/arbol_caida_proximidad.gd")

func suite_name() -> String:
	return "arbol_caida_proximidad"

func test_arbol_cae_al_acercarse_vivo_con_curva_fluida_y_particulas() -> void:
	var vivo_scene := ResourceLoader.load("res://scenes/characters/jugador.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	var arbol_scene := ResourceLoader.load("res://scenes/entorno/arboles/arbol_1.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene

	var arbol := track(arbol_scene.instantiate()) as Node3D
	arbol.set_script(SCRIPT_ARBOL_CAIDA)
	arbol.position = Vector3(-23.0, 0.9, 58.0)
	var jugador := track(vivo_scene.instantiate()) as Jugador
	jugador.position = Vector3(-19.4, 1.2, 62.9)

	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(arbol)
		tree.root.add_child(jugador)

	# Fuera de radio_activacion: no debe caer
	for _i in range(5):
		arbol._physics_process(0.016)
	assert_eq(arbol.obtener_estado_caida(), SCRIPT_ARBOL_CAIDA.EstadoCaida.DE_PIE, "El árbol no debe caer mientras El Vivo esté lejos")

	var iniciadas: Array[int] = [0]
	var impactadas: Array[int] = [0]
	var completadas: Array[int] = [0]
	arbol.caida_iniciada.connect(func(): iniciadas[0] += 1)
	arbol.caida_impactada.connect(func(): impactadas[0] += 1)
	arbol.caida_completada.connect(func(): completadas[0] += 1)

	# Entrar en la zona de activación delante del árbol
	jugador.global_position = Vector3(-20.4, 1.2, 59.5)
	arbol._physics_process(0.016)

	assert_eq(iniciadas[0], 1, "Debe emitir caida_iniciada al acercarse El Vivo")
	assert_eq(arbol.obtener_estado_caida(), SCRIPT_ARBOL_CAIDA.EstadoCaida.CAYENDO, "Estado debe pasar a CAYENDO")

	var polvo_base := arbol.get_node_or_null("ParticulasPolvoBase") as CPUParticles3D
	var hojas_caida := arbol.get_node_or_null("ParticulasHojasCaida") as CPUParticles3D
	assert_true(is_instance_valid(polvo_base) and polvo_base.emitting, "Debe emitir polvo en la base al empezar a ceder")
	assert_true(is_instance_valid(hojas_caida) and hojas_caida.emitting, "Debe soltar hojas mientras cae")

	# Verificar inicio suave (no abrupto)
	arbol._physics_process(0.016)
	var angulo_inicio: float = arbol.obtener_angulo_caida_actual_grados()
	assert_true(angulo_inicio < 1.0, "El primer frame de caída debe ser suave y no abrupto (actual: %.3f°)" % angulo_inicio)

	# Avanzar hasta completar caída y rebote
	for _i in range(130):
		arbol._physics_process(0.016)

	assert_eq(impactadas[0], 1, "Debe emitir caida_impactada al tocar el suelo")
	assert_eq(completadas[0], 1, "Debe emitir caida_completada tras el rebote amortiguado")
	assert_true(arbol.esta_caido(), "El árbol debe quedar en estado CAIDO")
	assert_true(is_equal_approx(arbol.obtener_angulo_caida_actual_grados(), arbol.obtener_angulo_objetivo_grados()), "El ángulo final debe asentarse en _angulo_objetivo_grados")

	var contenedor := arbol.get_node_or_null("ContenedorEfectosImpacto") as Node3D
	assert_true(is_instance_valid(contenedor), "Debe existir ContenedorEfectosImpacto")
	assert_true(contenedor.global_basis.is_equal_approx(Basis.IDENTITY), "ContenedorEfectosImpacto debe mantenerse vertical en espacio mundial")

	var polvo_impacto := contenedor.get_node_or_null("ParticulasPolvoImpacto") as CPUParticles3D
	var hojas_impacto := contenedor.get_node_or_null("ParticulasHojasImpacto") as CPUParticles3D
	assert_true(is_instance_valid(polvo_impacto) and polvo_impacto.emitting, "Debe emitir ráfaga de polvo al impactar")
	assert_true(is_instance_valid(hojas_impacto) and hojas_impacto.emitting, "Debe emitir ráfaga de hojas al impactar")

func test_nivel_1_arbol_otono_018_configurado_y_no_cae_en_spawn() -> void:
	var nivel_scene := ResourceLoader.load("res://scenes/levels/Nivel 1 _ El Despertar Separado.tscn", "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	assert_true(nivel_scene != null, "Nivel 1 debe cargar correctamente")

	var nivel := track(nivel_scene.instantiate()) as Node3D
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(nivel)

	var arbol1 := nivel.get_node_or_null("Decoraciones/Arboles/Arbol1")
	var arbol_018 := nivel.get_node_or_null("Decoraciones/Arboles/Arbol_Otono_018")
	var jugador := nivel.get_node_or_null("Jugador") as Node3D
	assert_false(is_instance_of(arbol1, SCRIPT_ARBOL_CAIDA), "Arbol1 en Nivel 1 NO debe tener el script ArbolCaidaProximidad")
	assert_true(is_instance_of(arbol_018, SCRIPT_ARBOL_CAIDA), "Arbol_Otono_018 en Nivel 1 debe tener el script ArbolCaidaProximidad")
	assert_true(is_instance_valid(jugador), "Nivel 1 debe tener nodo Jugador")

	# En spawn exacto y al pasar por el árbol anterior (Arbol_Otono_028 en z=51.7), debe permanecer de pie
	for _i in range(5):
		arbol_018._physics_process(0.016)
	assert_eq(arbol_018.obtener_estado_caida(), SCRIPT_ARBOL_CAIDA.EstadoCaida.DE_PIE, "Arbol_Otono_018 no debe caer en la posición inicial de spawn")

	jugador.global_position = Vector3(-19.4, 1.2, 51.7)
	for _i in range(5):
		arbol_018._physics_process(0.016)
	assert_eq(arbol_018.obtener_estado_caida(), SCRIPT_ARBOL_CAIDA.EstadoCaida.DE_PIE, "Arbol_Otono_018 no debe caer al pasar junto al árbol anterior (z=51.7)")

	# Al acercarse por el camino hacia Arbol_Otono_018, debe activarse la caída
	jugador.global_position = Vector3(-19.4, 1.2, 47.0)
	arbol_018._physics_process(0.016)
	assert_eq(arbol_018.obtener_estado_caida(), SCRIPT_ARBOL_CAIDA.EstadoCaida.CAYENDO, "Arbol_Otono_018 debe iniciar caída al acercarse El Vivo por el camino")

	# Simular hasta quedar caído y verificar que el tronco quede sobre el terreno (sin hundirse bajo el suelo)
	for _i in range(130):
		arbol_018._physics_process(0.016)
	assert_true(arbol_018.esta_caido(), "Arbol_Otono_018 debe quedar en estado CAIDO")
	assert_true(is_equal_approx(arbol_018.global_position.x, -22.174206), "La base del tronco debe permanecer anclada en X sin retroceder (x=%.4f)" % arbol_018.global_position.x)
	var centro_tronco_caido: Vector3 = arbol_018.to_global(Vector3(0.0, 2.7, 0.0))
	assert_true(centro_tronco_caido.x > -20.5, "El tronco caído debe cruzar el camino hacia +X (x=%.2f)" % centro_tronco_caido.x)
	assert_true(centro_tronco_caido.y > 1.2, "El tronco caído debe quedar sobre la superficie del terreno (y=%.2f)" % centro_tronco_caido.y)
