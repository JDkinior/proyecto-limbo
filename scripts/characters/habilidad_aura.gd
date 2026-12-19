extends Node3D
class_name HabilidadAura

signal estado_cambiado(activo: bool, progreso_cooldown: float)
signal radio_actualizado(radio: float)

@export var radio_maximo : float = 10.0
@export var velocidad_encogimiento : float = 2.5
@export var tiempo_recarga : float = 4.0
## Altura local Y del efecto visual del aura respecto al fantasma.
## Elevado a -0.08 para mantenerse sobre el pasto estilizado sin quedar sumergido.
@export var altura_aura : float = -0.08
## Duración en segundos de la animación de expansión/aparición inicial.
@export var duracion_aparicion : float = 0.32
## Duración en segundos de la animación de retracción rápida al cancelar manualmente la habilidad.
@export var duracion_retraccion_cancelacion : float = 0.28

var activa : bool = false
var radio_actual : float = 0.0
var cooldown_actual : float = 0.0

var _en_fase_aparicion : bool = false
var _tiempo_aparicion : float = 0.0
var _en_fase_retraccion_rapida : bool = false
var _tiempo_retraccion : float = 0.0
var _radio_inicio_retraccion : float = 0.0
var _mat_aura : Material = null
var _mat_halo : ShaderMaterial = null

@onready var mesh_visual: MeshInstance3D = get_parent().get_node_or_null("Aura")
@onready var particulas_aura: CPUParticles3D = _resolver_particulas()
@onready var luz_aura: OmniLight3D = _resolver_luz()

func _resolver_particulas() -> CPUParticles3D:
	if not is_inside_tree() or not get_parent():
		return null
	var p = get_parent().get_node_or_null("ParticulasAuraMistica") as CPUParticles3D
	if not p:
		p = get_parent().get_node_or_null("Aura/ParticulasAuraMistica") as CPUParticles3D
	return p

func _resolver_luz() -> OmniLight3D:
	if not is_inside_tree() or not get_parent():
		return null
	var l = get_parent().get_node_or_null("LuzAura") as OmniLight3D
	if not l:
		l = get_parent().get_node_or_null("Aura/LuzAura") as OmniLight3D
	return l

func _ready():
	_cachear_materiales()

	if mesh_visual:
		mesh_visual.visible = false
		mesh_visual.scale = Vector3(0.001, 0.001, 0.001)
		mesh_visual.position.y = altura_aura
		_configurar_capas_visuales(mesh_visual, 1)

	if is_instance_valid(particulas_aura):
		particulas_aura.emitting = false

	if is_instance_valid(luz_aura):
		luz_aura.visible = false
		luz_aura.light_energy = 0.0

	_aplicar_opacidad(0.0)

func _cachear_materiales():
	if is_instance_valid(mesh_visual):
		var mat = mesh_visual.get_active_material(0)
		if not mat and mesh_visual.mesh:
			mat = mesh_visual.mesh.surface_get_material(0)
		if mat:
			_mat_aura = mat.duplicate()
			mesh_visual.set_surface_override_material(0, _mat_aura)

		var halo = mesh_visual.get_node_or_null("HaloSuave") as MeshInstance3D
		if halo:
			var mat_h = halo.get_active_material(0)
			if not mat_h and halo.mesh:
				mat_h = halo.mesh.surface_get_material(0)
			if mat_h:
				_mat_halo = mat_h.duplicate() as ShaderMaterial
				halo.set_surface_override_material(0, _mat_halo)

func _configurar_capas_visuales(nodo: Node, mascara_capas: int) -> void:
	if nodo is VisualInstance3D:
		nodo.layers = mascara_capas
	for hijo in nodo.get_children():
		_configurar_capas_visuales(hijo, mascara_capas)

func _aplicar_opacidad(factor: float):
	factor = clampf(factor, 0.0, 1.0)
	if is_instance_valid(_mat_aura):
		if _mat_aura is ShaderMaterial:
			(_mat_aura as ShaderMaterial).set_shader_parameter("opacidad", factor)
		elif _mat_aura is StandardMaterial3D:
			(_mat_aura as StandardMaterial3D).albedo_color.a = 0.45 * factor
	if is_instance_valid(_mat_halo):
		_mat_halo.set_shader_parameter("opacidad", factor)
	if is_instance_valid(luz_aura):
		luz_aura.light_energy = 1.15 * factor

func _obtener_vibration_manager() -> Node:
	if Engine.is_editor_hint() or not is_inside_tree():
		return null
	var vm = get_node_or_null("/root/VibrationManager")
	return vm if is_instance_valid(vm) else null

func _es_multijugador_en_linea() -> bool:
	if not is_inside_tree() or multiplayer == null:
		return false
	if not multiplayer.has_multiplayer_peer():
		return false
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	var red_mgr = get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr) and red_mgr.get("es_un_jugador") == true:
		return false
	return true

func _process(delta: float):
	var es_online = _es_multijugador_en_linea()
	var es_autoridad = not es_online or (is_inside_tree() and is_multiplayer_authority())

	# El cooldown se gestiona en la autoridad
	if es_autoridad and cooldown_actual > 0.0:
		cooldown_actual = maxf(cooldown_actual - delta, 0.0)
		var progreso = 1.0 - (cooldown_actual / tiempo_recarga)
		estado_cambiado.emit(false, progreso)
		if cooldown_actual == 0.0:
			estado_cambiado.emit(false, 1.0) # 1.0 = Habilidad totalmente lista
			var p_ready := get_parent()
			if not is_instance_valid(p_ready) or not p_ready.has_method("es_activo") or p_ready.es_activo():
				var am_r = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
				if is_instance_valid(am_r):
					am_r.reproducir_sfx("aura_lista", -4.0, 1.0, 0.02)

	if not activa:
		return

	# 1. FASE DE RETRACCIÓN RÁPIDA (Cancelación manual del aura anticipada)
	if _en_fase_retraccion_rapida:
		_tiempo_retraccion += delta
		var dur_efectiva = clampf((_radio_inicio_retraccion / maxf(radio_maximo, 1.0)) * duracion_retraccion_cancelacion, 0.10, duracion_retraccion_cancelacion)
		var t = clampf(_tiempo_retraccion / dur_efectiva, 0.0, 1.0)
		# Curva Ease-In Cubic para contracción con ímpetu hacia el centro
		var factor = pow(t, 2.5)
		radio_actual = maxf(_radio_inicio_retraccion * (1.0 - factor), 0.0)

		# Desvanecimiento progresivo y limpio de opacidad
		var factor_opac = 1.0 - t
		if radio_actual < 1.2:
			var factor_fade = clampf(radio_actual / 1.2, 0.0, 1.0)
			factor_opac = minf(factor_opac, factor_fade * factor_fade * (3.0 - 2.0 * factor_fade))

		_aplicar_opacidad(factor_opac)
		_actualizar_visual(factor_opac)
		radio_actualizado.emit(radio_actual)

		if t >= 1.0 or radio_actual <= 0.0:
			_en_fase_retraccion_rapida = false
			if es_autoridad:
				desactivar()
			else:
				_finalizar_aura_local()
		return

	# 2. FASE DE APARICIÓN (Expansión suave y dinámica estilo onda de choque)
	if _en_fase_aparicion:
		_tiempo_aparicion += delta
		var t = clampf(_tiempo_aparicion / maxf(duracion_aparicion, 0.05), 0.0, 1.0)
		# Curva Ease-Out Cubic para expansión potente y orgánica
		var factor_expansion = 1.0 - pow(1.0 - t, 3.0)
		radio_actual = radio_maximo * factor_expansion

		# Fade-in rápido de opacidad durante el primer 40% de la expansión
		var opacidad = clampf(t / 0.40, 0.0, 1.0)
		_aplicar_opacidad(opacidad)
		_actualizar_visual(opacidad)
		radio_actualizado.emit(radio_actual)

		if t >= 1.0:
			_en_fase_aparicion = false
			radio_actual = radio_maximo
			_aplicar_opacidad(1.0)
			_actualizar_visual(1.0)
			
		var vm_exp = _obtener_vibration_manager()
		if vm_exp:
			var p = get_parent()
			if not is_instance_valid(p) or not p.has_method("es_activo") or p.es_activo():
				vm_exp.actualizar_intensidad_aura(0.6 + factor_expansion * 0.4)
		return

	# 3. FASE DE ENCOGIMIENTO Y DISOLUCIÓN NORMAL
	radio_actual = maxf(radio_actual - velocidad_encogimiento * delta, 0.0)

	var vm = _obtener_vibration_manager()
	if vm:
		var p = get_parent()
		if not is_instance_valid(p) or not p.has_method("es_activo") or p.es_activo():
			var ratio_radio = clampf(radio_actual / maxf(radio_maximo, 0.1), 0.20, 1.0)
			vm.actualizar_intensidad_aura(ratio_radio)
	var am_u = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_u):
		var ratio_a = clampf(radio_actual / maxf(radio_maximo, 0.1), 0.15, 1.0)
		am_u.actualizar_loop("aura_" + str(get_instance_id()), ratio_a, lerpf(0.92, 1.05, ratio_a), global_position)

	# Zona de disolución final (últimos 1.2 metros):
	# Se desvanece la opacidad con smoothstep y se aplana la altura para evitar que
	# el cilindro forme un poste vertical residual o cause artefactos visuales.
	var opacidad_actual = 1.0
	if radio_actual < 1.2:
		var factor_fade = clampf(radio_actual / 1.2, 0.0, 1.0)
		opacidad_actual = factor_fade * factor_fade * (3.0 - 2.0 * factor_fade)

	_aplicar_opacidad(opacidad_actual)
	_actualizar_visual(opacidad_actual)
	radio_actualizado.emit(radio_actual)

	# Desactivación limpia sin saltos ni cortes abruptos
	if radio_actual <= 0.0:
		if es_autoridad:
			desactivar()
		else:
			_finalizar_aura_local()

func intentar_activar():
	if activa:
		# Si ya está activa y no está ya retrayéndose, retraer de inmediato al presionar de nuevo
		if not _en_fase_retraccion_rapida:
			retraer_inmediatamente()
		return

	if cooldown_actual > 0.0:
		return

	if _es_multijugador_en_linea():
		rpc("rpc_activar_aura")
	else:
		rpc_activar_aura()

func retraer_inmediatamente():
	if not activa or _en_fase_retraccion_rapida:
		return

	if _es_multijugador_en_linea():
		rpc("rpc_retraer_aura")
	else:
		rpc_retraer_aura()

func _es_sender_autorizado() -> bool:
	if not _es_multijugador_en_linea():
		return true
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		return true
	if sender == get_multiplayer_authority():
		return true
	var p := get_parent()
	if is_instance_valid(p) and sender == p.get_multiplayer_authority():
		return true
	return false

@rpc("any_peer", "call_local", "reliable")
func rpc_retraer_aura():
	if not _es_sender_autorizado():
		return
	_iniciar_retraccion_rapida()

func _iniciar_retraccion_rapida():
	if not activa or _en_fase_retraccion_rapida:
		return
	_en_fase_aparicion = false
	_en_fase_retraccion_rapida = true
	_tiempo_retraccion = 0.0
	_radio_inicio_retraccion = maxf(radio_actual, 0.1)

	if is_instance_valid(particulas_aura):
		particulas_aura.emitting = false

	var vm_ret = _obtener_vibration_manager()
	if vm_ret:
		var p = get_parent()
		if not is_instance_valid(p) or not p.has_method("es_activo") or p.es_activo():
			vm_ret.detener_vibracion_aura(true)
	var am_ret = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_ret):
		am_ret.detener_loop("aura_" + str(get_instance_id()), 0.18)
		am_ret.reproducir_3d("aura_retraer", global_position, -4.0)

@rpc("any_peer", "call_local", "reliable")
func rpc_activar_aura():
	if not _es_sender_autorizado():
		return
	activa = true
	_en_fase_aparicion = true
	_en_fase_retraccion_rapida = false
	_tiempo_aparicion = 0.0
	radio_actual = 0.001

	if is_instance_valid(mesh_visual):
		mesh_visual.visible = true
		mesh_visual.position.y = altura_aura
		mesh_visual.scale = Vector3(0.001, 0.001, 0.001)

	_aplicar_opacidad(0.0)

	if is_instance_valid(particulas_aura):
		particulas_aura.visible = true
		particulas_aura.emitting = true
		particulas_aura.restart()

	if is_instance_valid(luz_aura):
		luz_aura.visible = true
		luz_aura.light_energy = 0.0

	estado_cambiado.emit(true, 0.0)
	radio_actualizado.emit(0.0)

	var vm_act = _obtener_vibration_manager()
	if vm_act:
		var p = get_parent()
		if not is_instance_valid(p) or not p.has_method("es_activo") or p.es_activo():
			vm_act.iniciar_vibracion_aura(1.0)
	var am_act = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_act):
		am_act.reproducir_3d("aura_activar", global_position, -2.5)
		am_act.iniciar_loop("aura_" + str(get_instance_id()), "loop_aura", global_position, -11.0, 1.0)

func desactivar():
	if _es_multijugador_en_linea():
		rpc("rpc_desactivar_aura")
	else:
		rpc_desactivar_aura()

func _finalizar_aura_local() -> void:
	activa = false
	_en_fase_aparicion = false
	_en_fase_retraccion_rapida = false
	radio_actual = 0.0

	var vm_des = _obtener_vibration_manager()
	if vm_des:
		var p = get_parent()
		if not is_instance_valid(p) or not p.has_method("es_activo") or p.es_activo():
			vm_des.detener_vibracion_aura(true)
	var am_des = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_des):
		am_des.detener_loop("aura_" + str(get_instance_id()), 0.2)

	_aplicar_opacidad(0.0)

	if is_instance_valid(mesh_visual):
		mesh_visual.visible = false
		mesh_visual.scale = Vector3(0.001, 0.001, 0.001)

	if is_instance_valid(particulas_aura):
		particulas_aura.emitting = false

	if is_instance_valid(luz_aura):
		luz_aura.visible = false
		luz_aura.light_energy = 0.0

	estado_cambiado.emit(false, 0.0)
	radio_actualizado.emit(0.0)

@rpc("any_peer", "call_local", "reliable")
func rpc_desactivar_aura():
	if not _es_sender_autorizado():
		return
	cooldown_actual = tiempo_recarga
	_finalizar_aura_local()

func _actualizar_visual(_opacidad: float = 1.0):
	if not is_instance_valid(mesh_visual):
		return

	var r = maxf(radio_actual, 0.001)
	# Cuando el radio es pequeño (< 0.8m), aplanamos progresivamente la altura Y
	# para que el cilindro nunca forme un poste/aguja vertical en el centro.
	var escala_y = clampf(r / 0.8, 0.001, 1.0)
	mesh_visual.scale = Vector3(r, escala_y, r)
	if _mat_aura is ShaderMaterial:
		(_mat_aura as ShaderMaterial).set_shader_parameter("radio_actual", r)
	if _mat_halo is ShaderMaterial:
		(_mat_halo as ShaderMaterial).set_shader_parameter("radio_actual", r)

func esta_activa() -> bool:
	return activa

func obtener_radio() -> float:
	return radio_actual

func _exit_tree() -> void:
	var vm = _obtener_vibration_manager()
	if vm:
		vm.detener_vibracion_aura(false)
	var am = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if is_instance_valid(am):
		am.detener_loop("aura_" + str(get_instance_id()), 0.05)
