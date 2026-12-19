@tool
extends Area3D
class_name Checkpoint

## Punto de control (Checkpoint) invisible en gameplay para Proyecto Limbo.
## Muestra únicamente una guía cilíndrica verde en el editor y soporta
## modos compartido o individual, filtrado por reino (Vivo / Fantasma / Ambos),
## orden progresivo sin retroceso accidental, sincronización por RPC y feedback háptico.

enum PersonajePermitido { AMBOS, SOLO_VIVO, SOLO_FANTASMA }
enum ModoAlcance { COMPARTIDO, INDIVIDUAL }
enum EstadoVisual { INACTIVO, ACTIVO, VISITADO }

signal checkpoint_activado(checkpoint: Checkpoint, personaje: Node3D)
signal estado_visual_cambiado(nuevo_estado: int)

@export_group("Configuración de Checkpoint")
@export var id_checkpoint: String = ""
@export var orden_checkpoint: int = 0
@export var permitir_retroceso: bool = false
@export var personaje_permitido: PersonajePermitido = PersonajePermitido.AMBOS
@export var modo_alcance: ModoAlcance = ModoAlcance.COMPARTIDO
@export var usar_rotacion_checkpoint: bool = true
@export var altura_respawn: float = 0.35
@export var separacion_respawn_compartido: float = 0.85
@export var mostrar_notificacion: bool = true
@export var texto_notificacion: String = "✦ Punto de control alcanzado"

var estado_visual: EstadoVisual = EstadoVisual.INACTIVO
var _ya_activado: bool = false
var _notificacion_mostrada: bool = false
var _guia_editor: MeshInstance3D = null

func _ready() -> void:
	collision_layer = 1 << 3 # Capa 4
	collision_mask = _calcular_collision_mask()
	add_to_group("checkpoints")

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	_guia_editor = get_node_or_null("GuiaEditor") as MeshInstance3D
	_actualizar_visibilidad_guia_editor()
	_aplicar_estado_visual(EstadoVisual.INACTIVO)

func _actualizar_visibilidad_guia_editor(en_editor: bool = Engine.is_editor_hint()) -> void:
	if is_instance_valid(_guia_editor):
		_guia_editor.visible = en_editor

func _calcular_collision_mask() -> int:
	match personaje_permitido:
		PersonajePermitido.SOLO_VIVO:
			return 1 << 1 # Capa 2 (Plano_Fisico)
		PersonajePermitido.SOLO_FANTASMA:
			return 1 << 2 # Capa 3 (Plano_Espiritual)
		_:
			return (1 << 1) | (1 << 2) # Capas 2 y 3

func _on_body_entered(body: Node) -> void:
	if Engine.is_editor_hint():
		return
	if not _es_personaje_permitido(body):
		return
	activar_para_personaje(body as Node3D)

func _es_vivo(cuerpo: Node) -> bool:
	if not is_instance_valid(cuerpo):
		return false
	if cuerpo is Jugador:
		return true
	if cuerpo.is_in_group("vivos"):
		return true
	var n: String = cuerpo.name.to_lower()
	return ("jugador" in n or "vivo" in n) and not ("fantasma" in n)

func _es_fantasma(cuerpo: Node) -> bool:
	if not is_instance_valid(cuerpo):
		return false
	if cuerpo is Fantasma:
		return true
	if cuerpo.is_in_group("fantasmas"):
		return true
	return "fantasma" in cuerpo.name.to_lower()

func _es_personaje_permitido(cuerpo: Node) -> bool:
	if not is_instance_valid(cuerpo):
		return false
	if not (cuerpo is CharacterBase or cuerpo.has_method("establecer_punto_control")):
		return false
	match personaje_permitido:
		PersonajePermitido.SOLO_VIVO:
			return _es_vivo(cuerpo)
		PersonajePermitido.SOLO_FANTASMA:
			return _es_fantasma(cuerpo)
		_:
			return _es_vivo(cuerpo) or _es_fantasma(cuerpo)

func _puede_actualizar_personaje(personaje: Node3D) -> bool:
	if not is_instance_valid(personaje):
		return false
	if orden_checkpoint > 0 and not permitir_retroceso:
		var orden_actual_val: Variant = personaje.get("orden_punto_control_actual")
		var orden_actual: int = int(orden_actual_val) if orden_actual_val != null else -1
		if orden_actual > orden_checkpoint:
			return false
	return true

func obtener_id() -> String:
	if not id_checkpoint.strip_edges().is_empty():
		return id_checkpoint.strip_edges()
	return str(name)

func obtener_posicion_respawn(es_fantasma: bool) -> Vector3:
	var marcador_nombre: String = "PuntoRespawnFantasma" if es_fantasma else "PuntoRespawnVivo"
	var marcador := get_node_or_null(marcador_nombre) as Marker3D
	if is_instance_valid(marcador):
		return marcador.global_position

	var base_pos: Vector3 = global_position + Vector3(0.0, altura_respawn, 0.0)
	if modo_alcance == ModoAlcance.COMPARTIDO and personaje_permitido == PersonajePermitido.AMBOS:
		var signo: float = 1.0 if es_fantasma else -1.0
		return base_pos + global_transform.basis.x * (separacion_respawn_compartido * signo)
	return base_pos

func obtener_rotacion_respawn() -> Vector3:
	return Vector3(0.0, global_rotation.y, 0.0)

func activar_para_personaje(personaje: Node3D) -> bool:
	if not _es_personaje_permitido(personaje):
		return false
	if not _puede_actualizar_personaje(personaje):
		return false

	var es_online := multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if es_online and is_inside_tree():
		rpc("rpc_activar_checkpoint", personaje.get_path())
		return true
	return _ejecutar_activacion(personaje)

@rpc("any_peer", "call_local", "reliable")
func rpc_activar_checkpoint(ruta_personaje: NodePath) -> void:
	var nodo := get_node_or_null(ruta_personaje)
	if nodo is Node3D and _es_personaje_permitido(nodo):
		_ejecutar_activacion(nodo as Node3D)

func _obtener_personajes_objetivo(disparador: Node3D) -> Array[Node3D]:
	var objetivos: Array[Node3D] = []
	if modo_alcance == ModoAlcance.INDIVIDUAL or personaje_permitido != PersonajePermitido.AMBOS:
		if is_instance_valid(disparador):
			objetivos.append(disparador)
		return objetivos

	var red_mgr := get_node_or_null("/root/RedManager") if is_inside_tree() else null
	if is_instance_valid(red_mgr):
		if is_instance_valid(red_mgr.jugador_vivo) and red_mgr.jugador_vivo is Node3D:
			objetivos.append(red_mgr.jugador_vivo as Node3D)
		if is_instance_valid(red_mgr.fantasma) and red_mgr.fantasma is Node3D and not objetivos.has(red_mgr.fantasma):
			objetivos.append(red_mgr.fantasma as Node3D)

	if is_inside_tree() and get_tree():
		for nodo in get_tree().get_nodes_in_group("jugadores"):
			if nodo is Node3D and (nodo is CharacterBase or nodo.has_method("establecer_punto_control")) and not objetivos.has(nodo):
				objetivos.append(nodo as Node3D)

	if is_instance_valid(disparador) and not objetivos.has(disparador):
		objetivos.append(disparador)

	return objetivos

func _ejecutar_activacion(personaje: Node3D) -> bool:
	if not _es_personaje_permitido(personaje):
		return false

	var objetivos := _obtener_personajes_objetivo(personaje)
	var actualizados: int = 0
	var cp_id := obtener_id()
	var rot_respawn := obtener_rotacion_respawn()

	for pj in objetivos:
		if not _puede_actualizar_personaje(pj):
			continue
		var pos_respawn := obtener_posicion_respawn(_es_fantasma(pj))
		pj.establecer_punto_control(pos_respawn, rot_respawn, usar_rotacion_checkpoint, orden_checkpoint, cp_id)
		actualizados += 1

	if actualizados == 0:
		return false

	var es_nueva_activacion: bool = estado_visual != EstadoVisual.ACTIVO
	_ya_activado = true

	if es_nueva_activacion:
		_marcar_otros_checkpoints_visitados()
		_aplicar_estado_visual(EstadoVisual.ACTIVO)

		var debe_notificar: bool = not _notificacion_mostrada
		_notificacion_mostrada = true

		if debe_notificar:
			var vib_mgr := get_node_or_null("/root/VibrationManager") if is_inside_tree() else null
			if is_instance_valid(vib_mgr) and vib_mgr.has_method("vibrar_checkpoint") and personaje.has_method("es_activo") and personaje.es_activo():
				vib_mgr.vibrar_checkpoint()
			var am_cp := get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
			if is_instance_valid(am_cp):
				am_cp.reproducir_sfx("checkpoint_activado", -2.0, 1.0, 0.0)

		var nivel := _buscar_nivel_actual()
		if is_instance_valid(nivel) and nivel.has_method("registrar_checkpoint_activado"):
			nivel.registrar_checkpoint_activado(self, personaje, debe_notificar and mostrar_notificacion, texto_notificacion)

		checkpoint_activado.emit(self, personaje)

	return true

func _marcar_otros_checkpoints_visitados() -> void:
	if not is_inside_tree() or not get_tree():
		return
	for nodo in get_tree().get_nodes_in_group("checkpoints"):
		if nodo == self or not is_instance_valid(nodo):
			continue
		if not (nodo is Checkpoint):
			continue
		var otro := nodo as Checkpoint
		if _comparte_alcance_con(otro):
			otro.marcar_como_visitado()

func _comparte_alcance_con(otro: Checkpoint) -> bool:
	if personaje_permitido == PersonajePermitido.AMBOS or otro.personaje_permitido == PersonajePermitido.AMBOS:
		return true
	return personaje_permitido == otro.personaje_permitido

func _buscar_nivel_actual() -> Node:
	var actual: Node = self
	while is_instance_valid(actual):
		if actual is NivelBase or actual.has_method("registrar_checkpoint_activado"):
			return actual
		actual = actual.get_parent()
	if is_inside_tree() and get_tree() and is_instance_valid(get_tree().current_scene):
		var cs := get_tree().current_scene
		if cs is NivelBase or cs.has_method("registrar_checkpoint_activado"):
			return cs
	return null

func marcar_como_visitado() -> void:
	if estado_visual == EstadoVisual.ACTIVO:
		_aplicar_estado_visual(EstadoVisual.VISITADO)

func reiniciar() -> void:
	_ya_activado = false
	_notificacion_mostrada = false
	_aplicar_estado_visual(EstadoVisual.INACTIVO)

func _aplicar_estado_visual(nuevo_estado: EstadoVisual) -> void:
	var cambio: bool = estado_visual != nuevo_estado
	estado_visual = nuevo_estado
	if cambio:
		estado_visual_cambiado.emit(estado_visual)
