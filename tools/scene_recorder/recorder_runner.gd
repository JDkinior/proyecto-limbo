extends Node

## ==============================================================================
## DIRECTOR / GRABADOR AUTOMÁTICO DE ESCENAS (PROYECTO LIMBO)
## Ejecuta un plan JSON de tomas en Godot Movie Maker (--write-movie):
## - Carga el nivel objetivo y suprime intros/UI según configuración.
## - Simula entradas naturales (movimiento analógico, saltos, habilidades).
## - Controla una Camera3D cinematográfica (paneos suaves, seguimiento,
##   suavizado independiente XZ/Y y encuadre centrado constante).
## - Exporta timeline.json con los rangos de frames exactos para ffmpeg.
## ==============================================================================

enum Phase { WARMUP, SETUP, RECORDING, DONE }

const ALL_ACTIONS: Array[StringName] = [
	&"mover_adelante",
	&"mover_atras",
	&"mover_izquierda",
	&"mover_derecha",
	&"saltar",
	&"interactuar",
	&"cambiar_personaje",
]

var _plan_path: String = ""
var _timeline_path: String = ""
var _plan: Dictionary = {}
var _takes: Array = []
var _hide_ui: bool = true
var _skip_intro: bool = true
var _render_scale: float = 2.0
var _warmup_frames: int = 20
var _fps: int = 60
var _aspect: String = "9:16"

var _level_node: Node = null
var _director_cam: Camera3D = null
var _vivo_node: Node3D = null
var _fantasma_node: Node3D = null
var _spawn_vivo: Vector3 = Vector3.ZERO
var _spawn_fantasma: Vector3 = Vector3.ZERO

var _phase: Phase = Phase.WARMUP
var _frame_index: int = 0
var _take_index: int = 0
var _phase_elapsed: float = 0.0
var _take_start_frame: int = 0
var _timeline_takes: Array[Dictionary] = []

# Estado de cámara del director
var _smoothed_target: Vector3 = Vector3.ZERO
var _cam_initialized: bool = false
var _static_anchor_pos: Vector3 = Vector3.ZERO
var _follow_cam_pos: Vector3 = Vector3.ZERO
var _dynamic_zoom_out: float = 0.0
var _safe_zoom_extra: float = 0.0
var _take_ground_y: float = 0.0
var _using_native_camera: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_cli_args()
	if _plan_path.is_empty():
		push_error("[RecorderRunner] Falta argumento --plan <ruta.json>")
		get_tree().quit(2)
		return

	if not _load_plan(_plan_path):
		push_error("[RecorderRunner] No se pudo cargar el plan: " + _plan_path)
		get_tree().quit(3)
		return

	_fps = int(_plan.get("fps", 60))
	_aspect = str(_plan.get("aspect", "9:16"))
	_hide_ui = bool(_plan.get("hide_ui", true))
	_skip_intro = bool(_plan.get("skip_intro", true))
	_render_scale = float(_plan.get("render_scale", 2.0))
	_warmup_frames = int(_plan.get("warmup_frames", 20))
	_takes = _plan.get("takes", []) as Array

	if _takes.is_empty():
		push_error("[RecorderRunner] El plan no contiene tomas ('takes').")
		get_tree().quit(4)
		return

	Engine.max_fps = 0
	_apply_render_scale(_render_scale)

	var red_mgr := get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr):
		red_mgr.set("es_un_jugador", true)
		red_mgr.set("personaje_activo_solo", "jugador")

	if not _load_level(str(_plan.get("scene", ""))):
		get_tree().quit(5)
		return

	_director_cam = Camera3D.new()
	_director_cam.name = "DirectorCamera"
	_director_cam.fov = 48.0
	_director_cam.near = 0.05
	_director_cam.far = 500.0
	add_child(_director_cam)
	_director_cam.current = true

	_find_characters()
	_enforce_ui_visibility()

	print("[RecorderRunner] Plan cargado: ", _plan_path, " | Tomas: ", _takes.size(), " | hide_ui: ", _hide_ui)

func _parse_cli_args() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := args[i]
		if arg == "--plan" and i + 1 < args.size():
			_plan_path = args[i + 1]
			i += 2
		elif arg == "--timeline" and i + 1 < args.size():
			_timeline_path = args[i + 1]
			i += 2
		else:
			i += 1

func _load_plan(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_plan = parsed as Dictionary
	return true

func _apply_render_scale(scale_val: float) -> void:
	var clamped := clampf(scale_val, 0.5, 2.0)
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = clamped
	var tree := get_tree()
	if tree and tree.root and tree.root != vp:
		tree.root.scaling_3d_scale = clamped

func _load_level(scene_path: String) -> bool:
	if scene_path.is_empty():
		push_error("[RecorderRunner] 'scene' vacío en el plan.")
		return false
	var packed := ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		push_error("[RecorderRunner] No se pudo cargar escena: " + scene_path)
		return false
	_level_node = packed.instantiate()
	if _skip_intro and "mostrar_intro_capitulo" in _level_node:
		_level_node.set("mostrar_intro_capitulo", false)
	add_child(_level_node)
	return true

func _find_characters() -> void:
	var tree := get_tree()
	if tree:
		var vivos := tree.get_nodes_in_group("vivos")
		if vivos.size() > 0 and vivos[0] is Node3D:
			_vivo_node = vivos[0] as Node3D
		var fantasmas := tree.get_nodes_in_group("fantasmas")
		if fantasmas.size() > 0 and fantasmas[0] is Node3D:
			_fantasma_node = fantasmas[0] as Node3D

	if not is_instance_valid(_vivo_node) and is_instance_valid(_level_node):
		_vivo_node = _level_node.find_child("Jugador", true, false) as Node3D
	if not is_instance_valid(_fantasma_node) and is_instance_valid(_level_node):
		_fantasma_node = _level_node.find_child("Fantasma", true, false) as Node3D

	if is_instance_valid(_vivo_node):
		_spawn_vivo = _vivo_node.global_position
	if is_instance_valid(_fantasma_node):
		_spawn_fantasma = _fantasma_node.global_position

func _enforce_ui_visibility() -> void:
	if not _hide_ui:
		return

	var tree := get_tree()
	if tree:
		for ui in tree.get_nodes_in_group("ui_tactil"):
			if is_instance_valid(ui):
				# Mantener visible=true para que is_visible_in_tree() no bloquee entrada_bloqueada() en CharacterBase
				if ui is CanvasItem:
					var ci := ui as CanvasItem
					ci.visible = true
					ci.modulate.a = 0.0
				for sub in ui.find_children("*", "CanvasLayer", true, false):
					if is_instance_valid(sub) and sub is CanvasLayer:
						(sub as CanvasLayer).visible = false

	var fps_counter := get_node_or_null("/root/FPSCounter")
	if is_instance_valid(fps_counter):
		if "visible" in fps_counter:
			fps_counter.set("visible", false)
		var badge: Variant = fps_counter.get("_contenedor_badge")
		if is_instance_valid(badge) and "visible" in badge:
			badge.set("visible", false)

	var cam_mgr := get_node_or_null("/root/CamaraConfigManager")
	if is_instance_valid(cam_mgr):
		var guia: Variant = cam_mgr.get("_capa_guia")
		if is_instance_valid(guia) and "visible" in guia:
			guia.set("visible", false)
		var toast: Variant = cam_mgr.get("_capa_toast")
		if is_instance_valid(toast) and "visible" in toast:
			toast.set("visible", false)

	if is_instance_valid(_level_node):
		for child in _level_node.find_children("*", "CanvasLayer", true, false):
			if is_instance_valid(child) and child is CanvasLayer:
				var cl := child as CanvasLayer
				if cl.layer < 128:
					cl.visible = false

func _release_all_actions() -> void:
	for act in ALL_ACTIONS:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)

func _get_active_subject(take: Dictionary) -> Node3D:
	var char_key := str(take.get("character", "vivo")).to_lower()
	if char_key == "fantasma" and is_instance_valid(_fantasma_node):
		return _fantasma_node
	if is_instance_valid(_vivo_node):
		return _vivo_node
	return _fantasma_node

func _ensure_active_character(take: Dictionary) -> void:
	var char_key := str(take.get("character", "vivo")).to_lower()
	var target_solo := "fantasma" if char_key == "fantasma" else "jugador"
	var red_mgr := get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr):
		var current_solo := str(red_mgr.get("personaje_activo_solo"))
		if current_solo != target_solo and red_mgr.has_method("alternar_personaje_un_jugador"):
			if not bool(red_mgr.get("transicion_en_progreso")):
				red_mgr.call("alternar_personaje_un_jugador")

func _reset_subject_for_take(take: Dictionary, subject: Node3D) -> void:
	if not is_instance_valid(subject):
		return
	var reset_pos_val: Variant = take.get("reset_position", null)
	if reset_pos_val != null:
		var target_pos := subject.global_position
		if typeof(reset_pos_val) == TYPE_STRING and str(reset_pos_val) == "spawn":
			target_pos = _spawn_fantasma if subject == _fantasma_node else _spawn_vivo
		elif typeof(reset_pos_val) == TYPE_ARRAY and (reset_pos_val as Array).size() >= 3:
			var arr := reset_pos_val as Array
			target_pos = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		subject.global_position = target_pos
		if "velocity" in subject:
			subject.set("velocity", Vector3.ZERO)
		if subject.has_method("_al_resetear_estados"):
			subject.call("_al_resetear_estados")

func _apply_take_shorts_tools(take: Dictionary, subject: Node3D) -> void:
	var red_mgr := get_node_or_null("/root/RedManager")
	var realm_view := str(take.get("realm_view", "auto")).to_lower()
	if is_instance_valid(red_mgr) and red_mgr.has_method("establecer_vista_reino_modo"):
		red_mgr.call("establecer_vista_reino_modo", realm_view)

	var cam_cfg := take.get("camera", {}) as Dictionary
	var mode := str(cam_cfg.get("mode", "orbit_pan")).to_lower()
	var cam_mgr := get_node_or_null("/root/CamaraConfigManager")
	_using_native_camera = (mode == "game_static" or mode == "game_follow")

	if mode == "game_static" and is_instance_valid(cam_mgr):
		var pos_arr := cam_cfg.get("static_pos", []) as Array
		var rot_arr := cam_cfg.get("static_rot", [0.0, 0.0, 0.0]) as Array
		var pitch_rad := deg_to_rad(float(cam_cfg.get("static_pitch_deg", -12.0)))
		var pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])) if pos_arr.size() >= 3 else (subject.global_position + Vector3(0.0, 1.5, 5.5))
		var rot := Vector3(deg_to_rad(float(rot_arr[0])), deg_to_rad(float(rot_arr[1])), deg_to_rad(float(rot_arr[2]))) if rot_arr.size() >= 3 else Vector3.ZERO
		if cam_mgr.has_method("fijar_camara_estatica"):
			cam_mgr.call("fijar_camara_estatica", pos, rot, pitch_rad)
	elif is_instance_valid(cam_mgr) and cam_mgr.has_method("desactivar_camara_estatica"):
		cam_mgr.call("desactivar_camara_estatica")

	if _using_native_camera and is_instance_valid(subject) and subject.has_method("obtener_camara"):
		var char_cam := subject.call("obtener_camara") as Camera3D
		if is_instance_valid(char_cam):
			char_cam.current = true
	elif is_instance_valid(_director_cam):
		_director_cam.current = true

func _begin_take_setup() -> void:
	_release_all_actions()
	if _take_index >= _takes.size():
		_finish_recording()
		return
	var take := _takes[_take_index] as Dictionary
	_ensure_active_character(take)
	var subject := _get_active_subject(take)
	_reset_subject_for_take(take, subject)
	_take_ground_y = subject.global_position.y if is_instance_valid(subject) else 0.0
	_dynamic_zoom_out = 0.0
	_safe_zoom_extra = 0.0
	_cam_initialized = false
	_apply_take_shorts_tools(take, subject)
	_phase = Phase.SETUP
	_phase_elapsed = 0.0
	_update_director_camera(take, subject, 0.0, 0.016, true)

func _begin_take_recording() -> void:
	var take := _takes[_take_index] as Dictionary
	var subject := _get_active_subject(take)
	_take_start_frame = _frame_index
	_phase = Phase.RECORDING
	_phase_elapsed = 0.0
	_update_director_camera(take, subject, 0.0, 0.016, true)

func _end_take_recording() -> void:
	_release_all_actions()
	var take := _takes[_take_index] as Dictionary
	var end_frame := _frame_index
	_timeline_takes.append({
		"id": str(take.get("id", "take_%02d" % (_take_index + 1))),
		"description": str(take.get("description", "")),
		"start_frame": _take_start_frame,
		"end_frame": end_frame,
		"duration": float(end_frame - _take_start_frame) / float(maxi(_fps, 1)),
	})
	_take_index += 1
	_begin_take_setup()

func _finish_recording() -> void:
	_release_all_actions()
	var red_mgr := get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr) and red_mgr.has_method("establecer_vista_reino_modo"):
		red_mgr.call("establecer_vista_reino_modo", "auto")
	var cam_mgr := get_node_or_null("/root/CamaraConfigManager")
	if is_instance_valid(cam_mgr) and cam_mgr.has_method("desactivar_camara_estatica"):
		cam_mgr.call("desactivar_camara_estatica")
	_phase = Phase.DONE
	if not _timeline_path.is_empty():
		var out := {
			"fps": _fps,
			"scene": str(_plan.get("scene", "")),
			"hide_ui": _hide_ui,
			"total_frames": _frame_index,
			"takes": _timeline_takes,
		}
		var f := FileAccess.open(_timeline_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(out, "\t"))
			f.close()
			print("[RecorderRunner] Timeline guardado en: ", _timeline_path)
		else:
			push_error("[RecorderRunner] No se pudo escribir timeline: " + _timeline_path)
	get_tree().quit(0)

func _process(delta: float) -> void:
	_enforce_ui_visibility()
	if not _using_native_camera and is_instance_valid(_director_cam):
		_director_cam.current = true

	if _phase == Phase.DONE:
		return

	if _phase == Phase.WARMUP:
		_frame_index += 1
		if _frame_index >= _warmup_frames:
			_begin_take_setup()
		return

	var take := _takes[_take_index] as Dictionary
	var subject := _get_active_subject(take)

	if _phase == Phase.SETUP:
		_phase_elapsed += delta
		_sync_move_reference_yaw(take, subject)
		_update_director_camera(take, subject, 0.0, delta, false)
		_frame_index += 1
		var settle := float(take.get("settle_seconds", 0.45))
		if _phase_elapsed >= settle:
			_begin_take_recording()
		return

	if _phase == Phase.RECORDING:
		_phase_elapsed += delta
		var dur := maxf(float(take.get("duration", 3.0)), 0.1)
		_sync_move_reference_yaw(take, subject)
		_apply_actions_at_time(take, _phase_elapsed)
		_update_director_camera(take, subject, _phase_elapsed, delta, false)
		_frame_index += 1
		if _phase_elapsed >= dur:
			_end_take_recording()

func _sync_move_reference_yaw(take: Dictionary, subject: Node3D) -> void:
	if not is_instance_valid(subject):
		return
	if subject.has_method("obtener_pivote_camara"):
		var pivote := subject.call("obtener_pivote_camara") as Node3D
		if is_instance_valid(pivote):
			pivote.rotation.y = deg_to_rad(float(take.get("move_reference_yaw_deg", 0.0)))

func _apply_actions_at_time(take: Dictionary, t_now: float) -> void:
	var actions := take.get("actions", []) as Array
	var move_vec := Vector2.ZERO
	var jump_active := false
	var interact_active := false
	var switch_active := false

	for raw_act in actions:
		if typeof(raw_act) != TYPE_DICTIONARY:
			continue
		var act := raw_act as Dictionary
		var act_type := str(act.get("type", "")).to_lower()
		var t_start := float(act.get("t", 0.0))
		var act_dur := float(act.get("duration", 0.1))
		if t_now < t_start or t_now >= (t_start + act_dur):
			continue

		match act_type:
			"move":
				var dir_arr := act.get("dir", [0.0, -1.0]) as Array
				var dx := float(dir_arr[0]) if dir_arr.size() >= 1 else 0.0
				var dz := float(dir_arr[1]) if dir_arr.size() >= 2 else -1.0
				var strength := clampf(float(act.get("strength", 1.0)), 0.0, 1.0)
				var d2 := Vector2(dx, dz)
				if d2.length_squared() > 0.0001:
					d2 = d2.normalized() * strength
				move_vec += d2
			"jump":
				jump_active = true
			"interact":
				interact_active = true
			"switch_character":
				switch_active = true

	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	_set_analog_action(&"mover_derecha", maxf(move_vec.x, 0.0))
	_set_analog_action(&"mover_izquierda", maxf(-move_vec.x, 0.0))
	_set_analog_action(&"mover_atras", maxf(move_vec.y, 0.0))
	_set_analog_action(&"mover_adelante", maxf(-move_vec.y, 0.0))
	_set_bool_action(&"saltar", jump_active)
	_set_bool_action(&"interactuar", interact_active)
	_set_bool_action(&"cambiar_personaje", switch_active)

func _set_analog_action(action_name: StringName, strength: float) -> void:
	if not InputMap.has_action(action_name):
		return
	if strength > 0.02:
		Input.action_press(action_name, clampf(strength, 0.0, 1.0))
	elif Input.is_action_pressed(action_name):
		Input.action_release(action_name)

func _set_bool_action(action_name: StringName, active: bool) -> void:
	if not InputMap.has_action(action_name):
		return
	if active:
		if not Input.is_action_pressed(action_name):
			Input.action_press(action_name)
	elif Input.is_action_pressed(action_name):
		Input.action_release(action_name)

func _ease_value(t_norm: float, easing: String) -> float:
	var t := clampf(t_norm, 0.0, 1.0)
	match easing:
		"linear":
			return t
		"cubic_in_out":
			return 4.0 * t * t * t if t < 0.5 else 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5
		"sine_out":
			return sin(t * PI * 0.5)
		_:
			# sine_in_out por defecto: paneo suave y natural
			return -(cos(PI * t) - 1.0) * 0.5

func _update_director_camera(take: Dictionary, subject: Node3D, t_elapsed: float, delta: float, snap: bool) -> void:
	if _using_native_camera:
		if is_instance_valid(subject) and subject.has_method("obtener_camara"):
			var native_cam := subject.call("obtener_camara") as Camera3D
			if is_instance_valid(native_cam):
				native_cam.current = true
		return

	if not is_instance_valid(_director_cam) or not is_instance_valid(subject):
		return

	if subject.has_method("obtener_camara"):
		var char_cam := subject.call("obtener_camara") as Camera3D
		if is_instance_valid(char_cam):
			_director_cam.environment = char_cam.environment
			_director_cam.cull_mask = char_cam.cull_mask

	var cam_cfg := take.get("camera", {}) as Dictionary
	var dur := maxf(float(take.get("duration", 3.0)), 0.1)
	var easing := str(cam_cfg.get("easing", "sine_in_out"))
	var t_eased := _ease_value(t_elapsed / dur, easing)

	# Encuadre seguro 9:16: desplaza al personaje hacia el centro-superior (encima de subtítulos y debajo del top hook)
	var default_v_off := -0.22 if _aspect == "9:16" else 0.0
	_director_cam.v_offset = float(cam_cfg.get("v_offset", default_v_off))

	var target_y_off := float(cam_cfg.get("target_height_offset", 0.55))
	var raw_target := subject.global_position + Vector3(0.0, target_y_off, 0.0)

	var vel_y := 0.0
	if "velocity" in subject:
		var v_val: Variant = subject.get("velocity")
		if v_val is Vector3:
			vel_y = (v_val as Vector3).y

	var auto_frame := bool(cam_cfg.get("auto_frame_vertical", true))
	var height_above_ground := maxf(subject.global_position.y - _take_ground_y, 0.0)
	var target_dyn_zoom := 0.0
	if auto_frame:
		var speed_factor := clampf((absf(vel_y) - 4.0) / 14.0, 0.0, 1.0)
		var height_factor := clampf((height_above_ground - 1.2) / 3.5, 0.0, 1.0)
		target_dyn_zoom = maxf(speed_factor * 1.6, height_factor * 2.2)

	if snap or not _cam_initialized:
		_smoothed_target = raw_target
		_dynamic_zoom_out = target_dyn_zoom
		_safe_zoom_extra = 0.0
		var anchor_arr := cam_cfg.get("anchor_offset", [3.5, 1.8, 4.2]) as Array
		var ax := float(anchor_arr[0]) if anchor_arr.size() >= 1 else 3.5
		var ay := float(anchor_arr[1]) if anchor_arr.size() >= 2 else 1.8
		var az := float(anchor_arr[2]) if anchor_arr.size() >= 3 else 4.2
		_static_anchor_pos = raw_target + Vector3(ax, ay, az)
		_follow_cam_pos = raw_target + Vector3(0.0, 1.6, 5.0)
		_cam_initialized = true
	else:
		var smooth_xz := float(cam_cfg.get("track_smooth_xz", 9.0))
		var base_smooth_y := float(cam_cfg.get("track_smooth_y", 6.5))
		var smooth_y := base_smooth_y
		if auto_frame and absf(vel_y) > 4.0:
			smooth_y = maxf(base_smooth_y, clampf(absf(vel_y) * 1.2, 10.0, 22.0))
		var k_xz := 1.0 - exp(-smooth_xz * delta)
		var k_y := 1.0 - exp(-smooth_y * delta)
		_smoothed_target.x = lerpf(_smoothed_target.x, raw_target.x, k_xz)
		_smoothed_target.z = lerpf(_smoothed_target.z, raw_target.z, k_xz)
		_smoothed_target.y = lerpf(_smoothed_target.y, raw_target.y, k_y)
		_dynamic_zoom_out = lerpf(_dynamic_zoom_out, target_dyn_zoom, 1.0 - exp(-5.0 * delta))

	var fov_start := float(cam_cfg.get("fov_start", cam_cfg.get("fov", 48.0)))
	var fov_end := float(cam_cfg.get("fov_end", fov_start))
	_director_cam.fov = lerpf(fov_start, fov_end, t_eased)

	var mode := str(cam_cfg.get("mode", "orbit_pan")).to_lower()
	var desired_pos := _smoothed_target + Vector3(0.0, 1.5, 5.2)

	if mode == "static_track":
		desired_pos = _static_anchor_pos
	elif mode == "dolly":
		var off_s_arr := cam_cfg.get("offset_start", [2.0, 1.5, 5.0]) as Array
		var off_e_arr := cam_cfg.get("offset_end", [-2.0, 1.8, 4.2]) as Array
		var off_s := Vector3(float(off_s_arr[0]), float(off_s_arr[1]), float(off_s_arr[2]))
		var off_e := Vector3(float(off_e_arr[0]), float(off_e_arr[1]), float(off_e_arr[2]))
		desired_pos = _smoothed_target + off_s.lerp(off_e, t_eased)
	else:
		# "orbit_pan" o "follow"
		var yaw_s := deg_to_rad(float(cam_cfg.get("yaw_start", 25.0)))
		var yaw_e := deg_to_rad(float(cam_cfg.get("yaw_end", -25.0)))
		var pitch_s := deg_to_rad(float(cam_cfg.get("pitch_start", -12.0)))
		var pitch_e := deg_to_rad(float(cam_cfg.get("pitch_end", -14.0)))
		var dist_s := float(cam_cfg.get("distance_start", 5.2))
		var dist_e := float(cam_cfg.get("distance_end", 4.8))

		var yaw := lerpf(yaw_s, yaw_e, t_eased)
		var pitch := lerpf(pitch_s, pitch_e, t_eased)
		var dist := lerpf(dist_s, dist_e, t_eased) + _dynamic_zoom_out + _safe_zoom_extra

		var cos_p := cos(pitch)
		var offset := Vector3(
			sin(yaw) * cos_p * dist,
			-sin(pitch) * dist,
			cos(yaw) * cos_p * dist
		)
		var target_cam_pos := _smoothed_target + offset
		if mode == "follow" and not snap:
			var follow_smooth := float(cam_cfg.get("follow_smooth", 7.0))
			var kf := 1.0 - exp(-follow_smooth * delta)
			_follow_cam_pos = _follow_cam_pos.lerp(target_cam_pos, kf)
			desired_pos = _follow_cam_pos
		else:
			_follow_cam_pos = target_cam_pos
			desired_pos = target_cam_pos

	var sway_amp := float(cam_cfg.get("handheld_sway", 0.025))
	if sway_amp > 0.0:
		desired_pos += Vector3(
			sin(t_elapsed * 1.7) * sway_amp,
			cos(t_elapsed * 2.3) * sway_amp * 0.65,
			sin(t_elapsed * 1.3 + 1.1) * sway_amp * 0.5
		)

	# Evitar que la cámara atraviese terreno o rocas (Capa 1)
	if bool(cam_cfg.get("camera_collision", true)) and is_instance_valid(_level_node):
		var world_3d := _director_cam.get_world_3d()
		if world_3d:
			var space_state := world_3d.direct_space_state
			if space_state:
				var query := PhysicsRayQueryParameters3D.create(_smoothed_target, desired_pos, 1)
				var hit: Dictionary = space_state.intersect_ray(query)
				if not hit.is_empty():
					var hit_pos: Vector3 = hit.get("position", desired_pos) as Vector3
					var dir_to_cam := (desired_pos - _smoothed_target).normalized()
					desired_pos = hit_pos - dir_to_cam * 0.25

	_director_cam.global_position = desired_pos
	if _director_cam.global_position.distance_squared_to(_smoothed_target) > 0.01:
		_director_cam.look_at(_smoothed_target, Vector3.UP)

	# Guardián de zona segura en pantalla (mantiene pies y cabeza entre 22% y 64% vertical)
	if not snap and bool(cam_cfg.get("safe_zone_guard", true)):
		var vp := get_viewport()
		if vp:
			var vp_h := maxf(vp.get_visible_rect().size.y, 1.0)
			var feet_2d := _director_cam.unproject_position(subject.global_position)
			var head_2d := _director_cam.unproject_position(subject.global_position + Vector3(0.0, 1.2, 0.0))
			var feet_ny := feet_2d.y / vp_h
			var head_ny := head_2d.y / vp_h
			if feet_ny > 0.64 or head_ny < 0.20:
				_safe_zoom_extra = minf(_safe_zoom_extra + 2.5 * delta, 3.0)
				if feet_ny > 0.64:
					_smoothed_target.y = lerpf(_smoothed_target.y, raw_target.y - 0.35, 1.0 - exp(-8.0 * delta))
			else:
				_safe_zoom_extra = maxf(_safe_zoom_extra - 1.2 * delta, 0.0)
