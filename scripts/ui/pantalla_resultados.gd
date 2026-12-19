extends Control

const CatalogoNiveles = preload("res://scripts/core/catalogo_niveles.gd")

@onready var lbl_titulo = $PanelContenedor/VBox/LblTitulo
@onready var lbl_tiempo = $PanelContenedor/VBox/ContenedorDetalles/HBoxTiempo/LblTiempoValor
@onready var lbl_monedas_vivo = $PanelContenedor/VBox/ContenedorTarjetas/TarjetaVivo/VBox/LblMonedasVivo
@onready var lbl_monedas_fantasma = $PanelContenedor/VBox/ContenedorTarjetas/TarjetaFantasma/VBox/LblMonedasFantasma

@onready var lbl_rango = $PanelContenedor/VBox/ContenedorRango/LblRangoLetra
@onready var lbl_rango_sub = $PanelContenedor/VBox/ContenedorRango/LblRangoSub

@onready var btn_siguiente = $PanelContenedor/VBox/HBoxBotones/BtnSiguiente
@onready var btn_reintentar = $PanelContenedor/VBox/HBoxBotones/BtnReintentar
@onready var btn_salir = $PanelContenedor/VBox/HBoxBotones/BtnSalir

var lbl_estado_voto: Label = null
var voto_propio: String = ""
var voto_companero: String = ""
var tiempo_autocontinuar: float = 5.0
var contando_autocontinuar: bool = false
var companero_desconectado: bool = false

func _ready() -> void:
	# Asegurar que el menú procese entrada y el cursor sea visible
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Ocultar HUD de controles táctiles para despejar la pantalla de botones
	var uis = get_tree().get_nodes_in_group("ui_tactil")
	for ui in uis:
		if is_instance_valid(ui) and ui is CanvasItem:
			ui.visible = false

	# Crear etiqueta de estado para avisos de votación y desconexión
	var vbox = get_node_or_null("PanelContenedor/VBox")
	if vbox:
		lbl_estado_voto = Label.new()
		lbl_estado_voto.name = "LblEstadoVoto"
		lbl_estado_voto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(lbl_estado_voto)
		var hbox_bot = get_node_or_null("PanelContenedor/VBox/HBoxBotones")
		if hbox_bot:
			vbox.move_child(lbl_estado_voto, hbox_bot.get_index())

	# Conectar botones
	if btn_siguiente:
		btn_siguiente.pressed.connect(_on_btn_siguiente_pressed)
		btn_siguiente.grab_focus()
	if btn_reintentar:
		btn_reintentar.pressed.connect(_on_btn_reintentar_pressed)
	if btn_salir:
		btn_salir.pressed.connect(_on_btn_salir_pressed)

	if multiplayer and multiplayer.has_multiplayer_peer():
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.peer_connected.connect(_on_peer_connected)

	if is_instance_valid(RedManager):
		RedManager.conexion_perdida.connect(_on_conexion_perdida)

	# Cargar datos desde ScoreManager y aplicar estética de menú
	_cargar_datos_resultados()
	_aplicar_estilo_resultados(self)

func _process(delta: float) -> void:
	if contando_autocontinuar:
		tiempo_autocontinuar -= delta
		var segs_left = max(0, int(ceil(tiempo_autocontinuar)))
		if is_instance_valid(lbl_estado_voto):
			if voto_propio == "siguiente" and voto_companero == "siguiente":
				lbl_estado_voto.text = "¡Ambos listos! Avanzando al siguiente nivel..."
			elif voto_propio == "siguiente":
				lbl_estado_voto.text = "Esperando compañero... Continuarás en %ds" % segs_left
			elif voto_companero == "siguiente":
				lbl_estado_voto.text = "El otro jugador quiere continuar... Avanzando en %ds" % segs_left

		if tiempo_autocontinuar <= 0.0:
			contando_autocontinuar = false
			_ejecutar_siguiente_nivel()

func _aplicar_estilo_resultados(nodo: Node) -> void:
	EstiloMenuLimbo.estilar_arbol(nodo)


func _cargar_datos_resultados() -> void:
	if not is_instance_valid(ScoreManager):
		return
		
	var t_trans = ScoreManager.tiempo_transcurrido
	var t_obj = ScoreManager.tiempo_objetivo
	var s_vivo = ScoreManager.score_vivo
	var tot_vivo = ScoreManager.total_monedas_vivo
	var s_fant = ScoreManager.score_fantasma
	var tot_fant = ScoreManager.total_monedas_fantasma
	
	# Formatear tiempo mm:ss
	var mins: int = int(t_trans) / 60
	var segs: int = int(t_trans) % 60
	var mins_obj: int = int(t_obj) / 60
	var segs_obj: int = int(t_obj) % 60
	
	if lbl_tiempo:
		lbl_tiempo.text = "%02d:%02d  /  Objetivo: %02d:%02d" % [mins, segs, mins_obj, segs_obj]
		
	if lbl_monedas_vivo:
		lbl_monedas_vivo.text = "%d / %d Esencias" % [s_vivo, max(tot_vivo, s_vivo)]
		
	if lbl_monedas_fantasma:
		lbl_monedas_fantasma.text = "%d / %d Fragmentos" % [s_fant, max(tot_fant, s_fant)]
		
	# Calcular Rango
	var total_monedas_conseguidas = s_vivo + s_fant
	var total_monedas_posibles = max(1, tot_vivo + tot_fant)
	var porcentaje_monedas = float(total_monedas_conseguidas) / float(total_monedas_posibles)
	var a_tiempo = t_trans <= t_obj
	
	var rango = "C"
	var desc_rango = "COMPLETADO"
	var color_rango = Color(0.7, 0.7, 0.7)
	
	if porcentaje_monedas >= 1.0 and a_tiempo:
		rango = "S"
		desc_rango = "¡PERFECTO!"
		color_rango = Color(1.0, 0.85, 0.2) # Dorado resplandeciente
	elif porcentaje_monedas >= 0.8 or a_tiempo:
		rango = "A"
		desc_rango = "EXCELENTE"
		color_rango = Color(0.2, 0.9, 0.4) # Verde Esmeralda
	elif porcentaje_monedas >= 0.5:
		rango = "B"
		desc_rango = "BUEN TRABAJO"
		color_rango = Color(0.25, 0.75, 1.0) # Azul Neón
	else:
		rango = "C"
		desc_rango = "COMPLETADO"
		color_rango = Color(0.7, 0.75, 0.8) # Plateado
		
	if lbl_rango:
		lbl_rango.text = rango
		lbl_rango.modulate = color_rango
	if lbl_rango_sub:
		lbl_rango_sub.text = desc_rango
		lbl_rango_sub.modulate = color_rango

	var am_res = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_res):
		am_res.reproducir_sfx("resultado_rango_s" if (rango == "S" or rango == "A") else "resultado_rango_ok", -2.5, 1.0, 0.0, &"UI")

	if is_instance_valid(ScoreManager) and ScoreManager.has_method("registrar_nivel_completado"):
		var tree := get_tree()
		var ruta_lvl := tree.current_scene.scene_file_path if (tree and is_instance_valid(tree.current_scene)) else ""
		var es_multi := is_instance_valid(RedManager) and not RedManager.es_un_jugador and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
		ScoreManager.registrar_nivel_completado(ruta_lvl, rango, t_trans, s_vivo, s_fant, es_multi)

func _on_btn_siguiente_pressed() -> void:
	if companero_desconectado: return
	
	voto_propio = "siguiente"
	if is_instance_valid(btn_siguiente): btn_siguiente.disabled = true
	if is_instance_valid(btn_reintentar): btn_reintentar.disabled = true

	if _hay_otro_jugador():
		rpc("rpc_registrar_voto", multiplayer.get_unique_id(), "siguiente")
	else:
		_ejecutar_siguiente_nivel()

func _on_btn_reintentar_pressed() -> void:
	if companero_desconectado: return
	
	voto_propio = "reintentar"
	if is_instance_valid(btn_siguiente): btn_siguiente.disabled = true
	if is_instance_valid(btn_reintentar): btn_reintentar.disabled = true

	if _hay_otro_jugador():
		rpc("rpc_registrar_voto", multiplayer.get_unique_id(), "reintentar")
	else:
		_ejecutar_reintentar_nivel()

func _on_btn_volver_pressed() -> void:
	if multiplayer.has_multiplayer_peer():
		rpc("rpc_notificar_salida", multiplayer.get_unique_id())
	
	print("[PantallaResultados] Volviendo al menú principal.")

	if is_instance_valid(RedManager) and RedManager.has_method("desconectar"):
		await RedManager.desconectar(true, true)
	if is_inside_tree():
		var tm := get_tree().root.get_node_or_null("TransitionManager")
		if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
			tm.cambiar_escena_async("res://scenes/ui/menu_inicio.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/ui/menu_inicio.tscn")

func _on_btn_salir_pressed() -> void:
	if _hay_otro_jugador():
		rpc("rpc_notificar_salida", multiplayer.get_unique_id())
	
	print("[PantallaResultados] Volviendo al menú principal.")

	if is_instance_valid(RedManager) and RedManager.has_method("desconectar"):
		await RedManager.desconectar(true, true)
	if is_inside_tree():
		var tm := get_tree().root.get_node_or_null("TransitionManager")
		if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
			tm.cambiar_escena_async("res://scenes/ui/menu_inicio.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/ui/menu_inicio.tscn")

@rpc("any_peer", "call_local", "reliable")
func rpc_registrar_voto(sender_id: int, tipo_voto: String) -> void:
	var es_mio = (sender_id == multiplayer.get_unique_id())
	if es_mio:
		voto_propio = tipo_voto
	else:
		voto_companero = tipo_voto

	if tipo_voto == "siguiente":
		if not contando_autocontinuar:
			contando_autocontinuar = true
			tiempo_autocontinuar = 5.0
			
		if voto_propio == "siguiente" and voto_companero == "siguiente":
			contando_autocontinuar = false
			_ejecutar_siguiente_nivel()

	elif tipo_voto == "reintentar":
		if not es_mio and is_instance_valid(lbl_estado_voto):
			lbl_estado_voto.text = "¡Tu compañero ha votado por Reintentar!"
		elif es_mio and is_instance_valid(lbl_estado_voto):
			lbl_estado_voto.text = "Has votado por Reintentar. Esperando compañero..."

		if voto_propio == "reintentar" and voto_companero == "reintentar":
			_ejecutar_reintentar_nivel()

@rpc("any_peer", "call_remote", "reliable")
func rpc_notificar_salida(_sender_id: int) -> void:
	_marcar_companero_desconectado("Tu compañero se ha salido de la partida.")

func _on_peer_disconnected(_peer_id: int) -> void:
	_marcar_companero_desconectado("Tu compañero se ha desconectado.")

func _on_conexion_perdida() -> void:
	_marcar_companero_desconectado("Conexión perdida con el compañero.")

func _on_peer_connected(_peer_id: int) -> void:
	companero_desconectado = false
	contando_autocontinuar = false
	voto_propio = ""
	voto_companero = ""
	if is_instance_valid(btn_siguiente): btn_siguiente.disabled = false
	if is_instance_valid(btn_reintentar): btn_reintentar.disabled = false
	if is_instance_valid(lbl_estado_voto):
		lbl_estado_voto.text = "¡Tu compañero se ha reconectado!"

func _marcar_companero_desconectado(motivo: String) -> void:
	companero_desconectado = true
	contando_autocontinuar = false
	if is_instance_valid(btn_siguiente): btn_siguiente.disabled = true
	if is_instance_valid(btn_reintentar): btn_reintentar.disabled = true
	if is_instance_valid(lbl_estado_voto):
		lbl_estado_voto.text = "⚠️ " + motivo

func _hay_otro_jugador() -> bool:
	if not multiplayer or not multiplayer.has_multiplayer_peer():
		return false
	return multiplayer.get_peers().size() > 0

func _ejecutar_siguiente_nivel() -> void:
	print("[PantallaResultados] Ejecutando avance a Siguiente Nivel...")
	if is_instance_valid(RedManager) and RedManager.has_method("completar_nivel"):
		RedManager.completar_nivel()
	else:
		var ruta_actual := ""
		if get_tree().current_scene:
			ruta_actual = get_tree().current_scene.scene_file_path
		var sig_path := CatalogoNiveles.obtener_siguiente_nivel_path(ruta_actual)
		if not sig_path.is_empty():
			var tm := get_tree().root.get_node_or_null("TransitionManager")
			if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
				tm.cambiar_escena_async(sig_path)
			else:
				get_tree().change_scene_to_file(sig_path)
		else:
			var tm := get_tree().root.get_node_or_null("TransitionManager")
			if is_instance_valid(tm) and tm.has_method("cambiar_escena_async"):
				tm.cambiar_escena_async("res://scenes/ui/menu_inicio.tscn")
			else:
				get_tree().change_scene_to_file("res://scenes/ui/menu_inicio.tscn")

func _ejecutar_reintentar_nivel() -> void:
	print("[PantallaResultados] Ejecutando Reintento de Nivel...")
	if _hay_otro_jugador() and not multiplayer.is_server():
		return
	if is_instance_valid(RedManager) and RedManager.has_method("reintentar_nivel_actual"):
		RedManager.reintentar_nivel_actual()
	else:
		get_tree().reload_current_scene()

