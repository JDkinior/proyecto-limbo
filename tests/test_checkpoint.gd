@tool
extends "res://addons/godot_ai/testing/test_suite.gd"

class MockPersonaje extends CharacterBody3D:
	var posicion_inicial: Vector3 = Vector3.ZERO
	var rotacion_inicial: Vector3 = Vector3.ZERO
	var punto_control: Vector3 = Vector3.ZERO
	var rotacion_punto_control: Vector3 = Vector3.ZERO
	var _tiene_punto_control_personalizado: bool = false
	var orden_punto_control_actual: int = -1
	var id_checkpoint_actual: String = ""

	func establecer_punto_control(
		nueva_pos: Vector3,
		nueva_rot: Vector3 = Vector3.ZERO,
		aplicar_rotacion: bool = false,
		orden: int = -1,
		id_checkpoint: String = ""
	) -> void:
		punto_control = nueva_pos
		_tiene_punto_control_personalizado = true
		if aplicar_rotacion or nueva_rot != Vector3.ZERO:
			rotacion_punto_control = nueva_rot
		if orden >= 0:
			orden_punto_control_actual = orden
		if not id_checkpoint.is_empty():
			id_checkpoint_actual = id_checkpoint

	func limpiar_punto_control() -> void:
		punto_control = posicion_inicial
		rotacion_punto_control = rotacion_inicial
		_tiene_punto_control_personalizado = false
		orden_punto_control_actual = -1
		id_checkpoint_actual = ""

	func reaparecer() -> void:
		var usar_cp: bool = _tiene_punto_control_personalizado or punto_control != Vector3.ZERO
		global_position = punto_control if usar_cp else posicion_inicial
		rotation = rotacion_punto_control if usar_cp else rotacion_inicial
		velocity = Vector3.ZERO

	func es_activo() -> bool:
		return false

class MockNivel extends Node3D:
	signal checkpoint_activado(checkpoint: Node3D, personaje: Node3D)
	var checkpoint_activo: Node3D = null
	var notificaciones_mostradas: int = 0

	func registrar_checkpoint_activado(
		checkpoint: Node3D,
		personaje: Node3D,
		mostrar_toast: bool = true,
		_texto: String = ""
	) -> void:
		checkpoint_activo = checkpoint
		if mostrar_toast:
			notificaciones_mostradas += 1
		checkpoint_activado.emit(checkpoint, personaje)

	func reiniciar_checkpoints() -> void:
		checkpoint_activo = null
		for nodo in get_tree().get_nodes_in_group("checkpoints"):
			if is_instance_valid(nodo) and nodo.has_method("reiniciar"):
				nodo.reiniciar()
		for pj in get_tree().get_nodes_in_group("jugadores"):
			if is_instance_valid(pj) and pj.has_method("limpiar_punto_control"):
				pj.limpiar_punto_control()

func suite_name() -> String:
	return "checkpoint"

func _crear_raiz_prueba() -> Node3D:
	var raiz := track(Node3D.new()) as Node3D
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.add_child(raiz)
	return raiz

func _crear_personajes_mock(raiz: Node) -> Dictionary:
	var vivo := track(MockPersonaje.new()) as MockPersonaje
	vivo.name = "Jugador"
	vivo.add_to_group("jugadores")
	vivo.add_to_group("vivos")
	raiz.add_child(vivo)

	var fantasma := track(MockPersonaje.new()) as MockPersonaje
	fantasma.name = "Fantasma"
	fantasma.add_to_group("jugadores")
	fantasma.add_to_group("fantasmas")
	raiz.add_child(fantasma)

	return { "vivo": vivo, "fantasma": fantasma }

func _instanciar_checkpoint(raiz: Node, pos: Vector3 = Vector3.ZERO) -> Checkpoint:
	var escena_cp := ResourceLoader.load("res://scenes/components/metas/checkpoint.tscn", "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	assert_ne(escena_cp, null, "Debe cargar checkpoint.tscn")
	var cp := track(escena_cp.instantiate()) as Checkpoint
	raiz.add_child(cp)
	cp.global_position = pos
	return cp

func test_escena_checkpoint_estructura_y_capas() -> void:
	var raiz := _crear_raiz_prueba()
	var cp := _instanciar_checkpoint(raiz, Vector3(2.0, 0.0, -3.0))

	assert_true(cp is Checkpoint, "La raíz de checkpoint.tscn debe tener script Checkpoint")
	assert_eq(cp.collision_layer, 8, "Checkpoint debe estar en Capa 4 (bit 8)")
	assert_eq(cp.collision_mask, 6, "Checkpoint AMBOS debe detectar Capas 2 y 3 (6)")
	assert_true(cp.is_in_group("checkpoints"), "Checkpoint debe agregarse al grupo 'checkpoints'")
	var guia := cp.get_node_or_null("GuiaEditor") as MeshInstance3D
	assert_ne(guia, null, "Debe tener el nodo GuiaEditor")
	assert_true(guia.mesh is CylinderMesh, "GuiaEditor debe usar un CylinderMesh")
	var mat_guia := guia.mesh.surface_get_material(0) as StandardMaterial3D
	assert_ne(mat_guia, null, "GuiaEditor debe tener material configurado")
	assert_true(mat_guia.albedo_color.r > mat_guia.albedo_color.g and mat_guia.albedo_color.b > mat_guia.albedo_color.g, "GuiaEditor debe ser de color morado")
	cp._actualizar_visibilidad_guia_editor(true)
	assert_true(guia.visible, "GuiaEditor debe ser visible en el editor")
	cp._actualizar_visibilidad_guia_editor(false)
	assert_false(guia.visible, "GuiaEditor debe ocultarse durante el gameplay")
	assert_eq(cp.estado_visual, Checkpoint.EstadoVisual.INACTIVO, "Debe iniciar en estado INACTIVO")

func test_activacion_compartida_actualiza_ambos_personajes() -> void:
	var raiz := _crear_raiz_prueba()
	var pjs := _crear_personajes_mock(raiz)
	var vivo: MockPersonaje = pjs["vivo"]
	var fantasma: MockPersonaje = pjs["fantasma"]

	vivo.global_position = Vector3(-10.0, 2.0, -10.0)
	fantasma.global_position = Vector3(10.0, 2.0, 10.0)

	var cp := _instanciar_checkpoint(raiz, Vector3(4.0, 1.0, -5.0))
	cp.id_checkpoint = "cp_puente"
	cp.modo_alcance = Checkpoint.ModoAlcance.COMPARTIDO
	cp.personaje_permitido = Checkpoint.PersonajePermitido.AMBOS
	cp.usar_rotacion_checkpoint = true
	cp.global_rotation = Vector3.ZERO

	var ok := cp.activar_para_personaje(vivo)
	assert_true(ok, "La activación compartida por el Vivo debe tener éxito")
	assert_eq(cp.estado_visual, Checkpoint.EstadoVisual.ACTIVO, "El checkpoint debe pasar a estado ACTIVO")
	assert_eq(vivo.id_checkpoint_actual, "cp_puente", "El Vivo debe registrar el id del checkpoint")
	assert_eq(fantasma.id_checkpoint_actual, "cp_puente", "El Fantasma también debe registrar el id del checkpoint")
	assert_true(vivo.punto_control.distance_to(fantasma.punto_control) > 1.0, "Vivo y Fantasma deben recibir posiciones de respawn separadas")

	vivo.global_position = Vector3(0.0, -12.0, 0.0)
	fantasma.global_position = Vector3(0.0, -12.0, 0.0)
	vivo.reaparecer()
	fantasma.reaparecer()

	assert_true(vivo.global_position.distance_to(vivo.punto_control) < 0.05, "El Vivo debe reaparecer en su punto de control")
	assert_true(fantasma.global_position.distance_to(fantasma.punto_control) < 0.05, "El Fantasma debe reaparecer en su punto de control")
	assert_true(vivo.rotation.is_equal_approx(Vector3.ZERO), "La rotación Vector3.ZERO del checkpoint debe aplicarse al reaparecer")

func test_activacion_individual_solo_actualiza_quien_toca() -> void:
	var raiz := _crear_raiz_prueba()
	var pjs := _crear_personajes_mock(raiz)
	var vivo: MockPersonaje = pjs["vivo"]
	var fantasma: MockPersonaje = pjs["fantasma"]

	var pos_inicial_fant := Vector3(15.0, 3.0, 15.0)
	fantasma.posicion_inicial = pos_inicial_fant
	fantasma.punto_control = pos_inicial_fant

	var cp := _instanciar_checkpoint(raiz, Vector3(6.0, 0.0, 0.0))
	cp.id_checkpoint = "cp_individual"
	cp.modo_alcance = Checkpoint.ModoAlcance.INDIVIDUAL
	cp.personaje_permitido = Checkpoint.PersonajePermitido.AMBOS

	var ok := cp.activar_para_personaje(vivo)
	assert_true(ok, "El Vivo debe poder activar el checkpoint individual")
	assert_eq(vivo.id_checkpoint_actual, "cp_individual", "El Vivo debe actualizar su checkpoint")
	assert_eq(fantasma.id_checkpoint_actual, "", "El Fantasma no debe actualizar su checkpoint en modo INDIVIDUAL")
	assert_true(fantasma.punto_control.is_equal_approx(pos_inicial_fant), "El punto_control del Fantasma debe permanecer intacto")

func test_filtro_solo_vivo_y_solo_fantasma() -> void:
	var raiz := _crear_raiz_prueba()
	var pjs := _crear_personajes_mock(raiz)
	var vivo: MockPersonaje = pjs["vivo"]
	var fantasma: MockPersonaje = pjs["fantasma"]

	var cp_vivo := _instanciar_checkpoint(raiz, Vector3(-5.0, 0.0, 0.0))
	cp_vivo.personaje_permitido = Checkpoint.PersonajePermitido.SOLO_VIVO
	cp_vivo.collision_mask = cp_vivo._calcular_collision_mask()
	assert_eq(cp_vivo.collision_mask, 2, "SOLO_VIVO debe usar collision_mask = 2")
	assert_false(cp_vivo.activar_para_personaje(fantasma), "SOLO_VIVO debe rechazar al Fantasma")
	assert_true(cp_vivo.activar_para_personaje(vivo), "SOLO_VIVO debe aceptar al Vivo")

	var cp_fant := _instanciar_checkpoint(raiz, Vector3(5.0, 0.0, 0.0))
	cp_fant.personaje_permitido = Checkpoint.PersonajePermitido.SOLO_FANTASMA
	cp_fant.collision_mask = cp_fant._calcular_collision_mask()
	assert_eq(cp_fant.collision_mask, 4, "SOLO_FANTASMA debe usar collision_mask = 4")
	assert_false(cp_fant.activar_para_personaje(vivo), "SOLO_FANTASMA debe rechazar al Vivo")
	assert_true(cp_fant.activar_para_personaje(fantasma), "SOLO_FANTASMA debe aceptar al Fantasma")

func test_orden_progresion_evita_retroceso_y_marca_visitado() -> void:
	var raiz := _crear_raiz_prueba()
	var pjs := _crear_personajes_mock(raiz)
	var vivo: MockPersonaje = pjs["vivo"]

	var cp1 := _instanciar_checkpoint(raiz, Vector3(0.0, 0.0, -5.0))
	cp1.id_checkpoint = "cp_1"
	cp1.orden_checkpoint = 1

	var cp2 := _instanciar_checkpoint(raiz, Vector3(0.0, 0.0, -20.0))
	cp2.id_checkpoint = "cp_2"
	cp2.orden_checkpoint = 2

	assert_true(cp1.activar_para_personaje(vivo), "Debe activar cp1")
	assert_eq(cp1.estado_visual, Checkpoint.EstadoVisual.ACTIVO, "cp1 debe quedar ACTIVO")

	assert_true(cp2.activar_para_personaje(vivo), "Debe activar cp2")
	assert_eq(cp2.estado_visual, Checkpoint.EstadoVisual.ACTIVO, "cp2 debe quedar ACTIVO")
	assert_eq(cp1.estado_visual, Checkpoint.EstadoVisual.VISITADO, "cp1 debe pasar a VISITADO al activar cp2")

	assert_false(cp1.activar_para_personaje(vivo), "No debe permitir retroceder a cp1 cuando permitir_retroceso es false")
	assert_eq(vivo.id_checkpoint_actual, "cp_2", "El punto de control activo del Vivo debe seguir siendo cp_2")

	cp1.permitir_retroceso = true
	assert_true(cp1.activar_para_personaje(vivo), "Debe permitir volver a cp1 si permitir_retroceso es true")
	assert_eq(vivo.id_checkpoint_actual, "cp_1", "El punto de control debe actualizarse a cp_1 al permitir retroceso")

func test_nivel_base_registra_y_reinicia_checkpoints() -> void:
	var raiz := _crear_raiz_prueba()
	var nivel := track(MockNivel.new()) as MockNivel
	raiz.add_child(nivel)

	var pjs := _crear_personajes_mock(nivel)
	var vivo: MockPersonaje = pjs["vivo"]
	var cp := _instanciar_checkpoint(nivel, Vector3(3.0, 0.0, -8.0))
	cp.id_checkpoint = "cp_nivel"
	cp.mostrar_notificacion = false

	var senal_recibida: Array = []
	nivel.checkpoint_activado.connect(func(c, p): senal_recibida.append([c, p]))

	assert_true(cp.activar_para_personaje(vivo), "Debe activar checkpoint dentro de MockNivel")
	assert_eq(nivel.checkpoint_activo, cp, "El nivel debe registrar el checkpoint activo")
	assert_eq(senal_recibida.size(), 1, "El nivel debe emitir checkpoint_activado")

	nivel.reiniciar_checkpoints()
	assert_eq(nivel.checkpoint_activo, null, "reiniciar_checkpoints() debe limpiar checkpoint_activo")
	assert_eq(cp.estado_visual, Checkpoint.EstadoVisual.INACTIVO, "reiniciar_checkpoints() debe devolver el checkpoint a INACTIVO")
	assert_eq(vivo.id_checkpoint_actual, "", "reiniciar_checkpoints() debe limpiar id_checkpoint_actual del personaje")

func test_no_vuelve_a_notificar_checkpoint_ya_tocado() -> void:
	var raiz := _crear_raiz_prueba()
	var nivel := track(MockNivel.new()) as MockNivel
	raiz.add_child(nivel)

	var pjs := _crear_personajes_mock(nivel)
	var vivo: MockPersonaje = pjs["vivo"]

	var cp1 := _instanciar_checkpoint(nivel, Vector3(0.0, 0.0, -5.0))
	cp1.id_checkpoint = "cp_1"
	cp1.orden_checkpoint = 1
	cp1.permitir_retroceso = true

	var cp2 := _instanciar_checkpoint(nivel, Vector3(0.0, 0.0, -15.0))
	cp2.id_checkpoint = "cp_2"
	cp2.orden_checkpoint = 2

	assert_true(cp1.activar_para_personaje(vivo), "Primera activación de cp1")
	assert_eq(nivel.notificaciones_mostradas, 1, "Debe notificar la primera vez que se toca cp1")

	assert_true(cp1.activar_para_personaje(vivo), "Re-tocar cp1 estando en él")
	assert_eq(nivel.notificaciones_mostradas, 1, "No debe volver a notificar al seguir en cp1")

	assert_true(cp2.activar_para_personaje(vivo), "Activar cp2")
	assert_eq(nivel.notificaciones_mostradas, 2, "Debe notificar al tocar cp2 por primera vez")

	assert_true(cp1.activar_para_personaje(vivo), "Volver a cp1 con permitir_retroceso = true")
	assert_eq(nivel.notificaciones_mostradas, 2, "No debe volver a notificar un checkpoint ya tocado anteriormente")

	cp1.reiniciar()
	assert_true(cp1.activar_para_personaje(vivo), "Activar cp1 tras reiniciar()")
	assert_eq(nivel.notificaciones_mostradas, 3, "Tras reiniciar() sí debe poder notificar de nuevo")

func test_contratos_character_base_y_nivel_base() -> void:
	var s_char := load("res://scripts/base/character_base.gd") as GDScript
	assert_ne(s_char, null, "character_base.gd debe cargar como GDScript")
	var metodos_char := s_char.get_script_method_list().map(func(m): return m["name"])
	assert_true(metodos_char.has("establecer_punto_control"), "CharacterBase debe definir establecer_punto_control")
	assert_true(metodos_char.has("limpiar_punto_control"), "CharacterBase debe definir limpiar_punto_control")
	var senales_char := s_char.get_script_signal_list().map(func(s): return s["name"])
	assert_true(senales_char.has("punto_control_actualizado"), "CharacterBase debe definir señal punto_control_actualizado")
	assert_true(senales_char.has("personaje_reaparecido"), "CharacterBase debe definir señal personaje_reaparecido")

	var s_nivel := load("res://scripts/core/nivel_base.gd") as GDScript
	assert_ne(s_nivel, null, "nivel_base.gd debe cargar como GDScript")
	var metodos_nivel := s_nivel.get_script_method_list().map(func(m): return m["name"])
	assert_true(metodos_nivel.has("registrar_checkpoint_activado"), "NivelBase debe definir registrar_checkpoint_activado")
	assert_true(metodos_nivel.has("reiniciar_checkpoints"), "NivelBase debe definir reiniciar_checkpoints")
	assert_true(metodos_nivel.has("mostrar_notificacion_checkpoint"), "NivelBase debe definir mostrar_notificacion_checkpoint")
	var senales_nivel := s_nivel.get_script_signal_list().map(func(s): return s["name"])
	assert_true(senales_nivel.has("checkpoint_activado"), "NivelBase debe definir señal checkpoint_activado")

	var s_vib := load("res://scripts/core/vibration_manager.gd") as GDScript
	assert_ne(s_vib, null, "vibration_manager.gd debe cargar como GDScript")
	var metodos_vib := s_vib.get_script_method_list().map(func(m): return m["name"])
	assert_true(metodos_vib.has("vibrar_checkpoint"), "VibrationManager debe definir vibrar_checkpoint")
