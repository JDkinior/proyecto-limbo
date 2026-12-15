extends Node
class_name ChatVozManager

signal mensaje_recibido(entry: Dictionary)
signal historial_limpiado()
signal estado_voz_actualizado()
signal config_chat_voz_actualizada()
signal aviso_voz(texto: String)

const OPCIONES_CFG_PATH: String = "user://opciones.cfg"
const MAX_HISTORIAL_MENSAJES: int = 60
const MAX_LONGITUD_MENSAJE: int = 160
const COOLDOWN_MENSAJE_MSEC: int = 350
const VOICE_SAMPLE_RATE: int = 16000
const VOICE_FRAME_SAMPLES: int = 960
const VOICE_BUFFER_SEC: float = 0.50
const VOICE_JITTER_PREROLL_PAQUETES: int = 2
const VOICE_JITTER_MAX_PAQUETES: int = 6
const VOICE_FADE_SAMPLES: int = 32
const VAD_HANGOVER_SEC: float = 0.30
const MIN_UMBRAL_VAD: float = 0.002
const MAX_UMBRAL_VAD: float = 0.35
const DEFAULT_UMBRAL_VAD: float = 0.025
const BUS_MIC_CAPTURE: String = "LimboMicCapture"
const BUS_VOICE_OUT: String = "LimboVoiceOut"

var voz_habilitada: bool = false
var voz_silenciada: bool = false
var voz_modo: String = "vad"
var voz_umbral_vad: float = DEFAULT_UMBRAL_VAD
var voz_ganancia_mic: float = 1.0
var voz_volumen_remoto: float = 1.0
var chat_visible_hud: bool = true

var historial_mensajes: Array[Dictionary] = []
var ptt_activo: bool = false
var modo_prueba_mic: bool = false
var hablando_local: bool = false
var hablando_remoto: bool = false
var nivel_mic_actual: float = 0.0
var _permiso_mic_solicitado: bool = false

var _mic_player: AudioStreamPlayer = null
var _capture_effect: AudioEffectCapture = null
var _voice_player: AudioStreamPlayer = null
var _voice_playback: AudioStreamGeneratorPlayback = null
var _pcm_capture_buffer: PackedFloat32Array = PackedFloat32Array()
var _resample_cola_stereo: PackedVector2Array = PackedVector2Array()
var _jitter_queue: Array[PackedFloat32Array] = []
var _jitter_reproduciendo: bool = false
var _jitter_tiempo_espera: float = 0.0
var _jitter_tiempo_vacio: float = 0.0
var _vad_hangover_timer: float = 0.0
var _tiempo_hablando_remoto: float = 0.0
var _seq_envio: int = 0
var _ultimo_seq_remoto: int = -1
var _ultimo_envio_texto_msec: int = 0
var _hp_prev_in: float = 0.0
var _hp_prev_out: float = 0.0

static var _mulaw_decode_lut: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	cargar_config()
	if is_inside_tree() and get_tree() and get_tree().has_signal("on_request_permissions_result"):
		if not get_tree().on_request_permissions_result.is_connected(_on_android_permission_result):
			get_tree().on_request_permissions_result.connect(_on_android_permission_result)


func cargar_config(ruta_cfg: String = OPCIONES_CFG_PATH) -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(ruta_cfg)
	if err == OK:
		voz_habilitada = bool(cfg.get_value("chat_voz", "voz_habilitada", false))
		voz_silenciada = bool(cfg.get_value("chat_voz", "voz_silenciada", false))
		voz_modo = str(cfg.get_value("chat_voz", "voz_modo", "vad")).strip_edges().to_lower()
		voz_umbral_vad = clampf(float(cfg.get_value("chat_voz", "voz_umbral_vad", DEFAULT_UMBRAL_VAD)), MIN_UMBRAL_VAD, MAX_UMBRAL_VAD)
		voz_ganancia_mic = clampf(float(cfg.get_value("chat_voz", "voz_ganancia_mic", 1.0)), 0.5, 3.0)
		voz_volumen_remoto = clampf(float(cfg.get_value("chat_voz", "voz_volumen_remoto", 1.0)), 0.0, 1.5)
		chat_visible_hud = bool(cfg.get_value("chat_voz", "chat_visible_hud", true))
	if voz_modo not in ["vad", "ptt"]:
		voz_modo = "vad"
	_actualizar_volumen_bus_voz()


func guardar_config(ruta_cfg: String = OPCIONES_CFG_PATH) -> void:
	var cfg := ConfigFile.new()
	var _err_load: Error = cfg.load(ruta_cfg)
	cfg.set_value("chat_voz", "voz_habilitada", voz_habilitada)
	cfg.set_value("chat_voz", "voz_silenciada", voz_silenciada)
	cfg.set_value("chat_voz", "voz_modo", voz_modo)
	cfg.set_value("chat_voz", "voz_umbral_vad", voz_umbral_vad)
	cfg.set_value("chat_voz", "voz_ganancia_mic", voz_ganancia_mic)
	cfg.set_value("chat_voz", "voz_volumen_remoto", voz_volumen_remoto)
	cfg.set_value("chat_voz", "chat_visible_hud", chat_visible_hud)
	cfg.save(ruta_cfg)
	_actualizar_volumen_bus_voz()
	config_chat_voz_actualizada.emit()


static func sensibilidad_a_umbral(sens_pct: float) -> float:
	var t: float = clampf(sens_pct, 0.0, 100.0) / 100.0
	return MAX_UMBRAL_VAD * pow(MIN_UMBRAL_VAD / MAX_UMBRAL_VAD, t)


static func umbral_a_sensibilidad(umbral: float) -> float:
	var u: float = clampf(umbral, MIN_UMBRAL_VAD, MAX_UMBRAL_VAD)
	var ratio: float = log(u / MAX_UMBRAL_VAD) / log(MIN_UMBRAL_VAD / MAX_UMBRAL_VAD)
	return clampf(ratio * 100.0, 0.0, 100.0)


static func nivel_a_barra_pct(nivel: float) -> float:
	if nivel <= 0.0:
		return 0.0
	if nivel < MIN_UMBRAL_VAD:
		return (nivel / MIN_UMBRAL_VAD) * 5.0
	var clamped: float = clampf(nivel, MIN_UMBRAL_VAD, MAX_UMBRAL_VAD)
	var t: float = log(clamped / MIN_UMBRAL_VAD) / log(MAX_UMBRAL_VAD / MIN_UMBRAL_VAD)
	return clampf(5.0 + t * 95.0, 0.0, 100.0)


static func filtrar_pasa_altos(muestras: PackedFloat32Array) -> PackedFloat32Array:
	const ALPHA: float = 0.96
	var n: int = muestras.size()
	var salida := PackedFloat32Array()
	salida.resize(n)
	var prev_in: float = 0.0
	var prev_out: float = 0.0
	for i in range(n):
		var x: float = muestras[i]
		var y: float = ALPHA * (prev_out + x - prev_in)
		prev_in = x
		prev_out = y
		salida[i] = y
	return salida


func _filtrar_pasa_altos_bloque(muestras: PackedFloat32Array) -> PackedFloat32Array:
	const ALPHA: float = 0.96
	var n: int = muestras.size()
	var salida := PackedFloat32Array()
	salida.resize(n)
	for i in range(n):
		var x: float = muestras[i]
		var y: float = ALPHA * (_hp_prev_out + x - _hp_prev_in)
		_hp_prev_in = x
		_hp_prev_out = y
		salida[i] = y
	return salida


static func codificar_mulaw_muestra(sample: float) -> int:
	var s_clamped: float = clampf(sample, -1.0, 1.0)
	var pcm: int = int(round(s_clamped * 32767.0))
	var sign_bit: int = 0
	if pcm < 0:
		sign_bit = 0x80
		pcm = -pcm
	if pcm > 32635:
		pcm = 32635
	pcm += 132
	var exponent: int = 7
	var exp_mask: int = 0x4000
	while exponent > 0 and (pcm & exp_mask) == 0:
		exponent -= 1
		exp_mask >>= 1
	var mantissa: int = (pcm >> (exponent + 3)) & 0x0F
	return (~(sign_bit | (exponent << 4) | mantissa)) & 0xFF


static func decodificar_mulaw_muestra(u_val: int) -> float:
	var u: int = (~u_val) & 0xFF
	var sign_bit: int = u & 0x80
	var exponent: int = (u >> 4) & 0x07
	var mantissa: int = u & 0x0F
	var t: int = ((mantissa << 3) + 132) << exponent
	t -= 132
	var signed_val: int = -t if sign_bit != 0 else t
	return clampf(float(signed_val) / 32768.0, -1.0, 1.0)


static func _asegurar_lut_mulaw() -> void:
	if _mulaw_decode_lut.size() == 256:
		return
	_mulaw_decode_lut.resize(256)
	for i in range(256):
		_mulaw_decode_lut[i] = decodificar_mulaw_muestra(i)


static func codificar_mulaw(muestras: PackedFloat32Array) -> PackedByteArray:
	var n: int = muestras.size()
	var salida := PackedByteArray()
	salida.resize(n)
	for i in range(n):
		salida[i] = codificar_mulaw_muestra(muestras[i])
	return salida


static func decodificar_mulaw(bytes: PackedByteArray) -> PackedFloat32Array:
	_asegurar_lut_mulaw()
	var n: int = bytes.size()
	var salida := PackedFloat32Array()
	salida.resize(n)
	for i in range(n):
		salida[i] = _mulaw_decode_lut[int(bytes[i]) & 0xFF]
	return salida


static func calcular_rms(muestras: PackedFloat32Array) -> float:
	var n: int = muestras.size()
	if n == 0:
		return 0.0
	var suma_cuad: float = 0.0
	for i in range(n):
		var v: float = muestras[i]
		suma_cuad += v * v
	return sqrt(suma_cuad / float(n))


static func calcular_pico(muestras: PackedFloat32Array) -> float:
	var pico: float = 0.0
	for i in range(muestras.size()):
		var a: float = absf(muestras[i])
		if a > pico:
			pico = a
	return pico


static func aplicar_ganancia_suave(muestras: PackedFloat32Array, ganancia: float) -> PackedFloat32Array:
	var n: int = muestras.size()
	var salida := PackedFloat32Array()
	salida.resize(n)
	for i in range(n):
		var v: float = muestras[i] * ganancia
		if absf(v) > 0.85:
			v = clampf(tanh(v), -1.0, 1.0)
		else:
			v = clampf(v, -1.0, 1.0)
		salida[i] = v
	return salida


static func _mezclar_frame_mono(f: Vector2, modo_canal: int) -> float:
	if modo_canal == 1:
		return f.x
	if modo_canal == 2:
		return f.y
	return (f.x + f.y) * 0.5


static func remuestrear_mono(frames_stereo: PackedVector2Array, tasa_origen: float, tasa_destino: float) -> PackedFloat32Array:
	var n_in: int = frames_stereo.size()
	var salida := PackedFloat32Array()
	if n_in == 0 or tasa_origen <= 0.0 or tasa_destino <= 0.0:
		return salida

	var sum_l: float = 0.0
	var sum_r: float = 0.0
	for i in range(n_in):
		sum_l += absf(frames_stereo[i].x)
		sum_r += absf(frames_stereo[i].y)
	var modo_canal: int = 0 # 0=promedio, 1=solo izq, 2=solo der
	if sum_l > 0.00001 and sum_r < sum_l * 0.1:
		modo_canal = 1
	elif sum_r > 0.00001 and sum_l < sum_r * 0.1:
		modo_canal = 2

	var ratio: float = tasa_origen / tasa_destino
	if absf(ratio - 1.0) < 0.001:
		salida.resize(n_in)
		for i in range(n_in):
			salida[i] = clampf(_mezclar_frame_mono(frames_stereo[i], modo_canal), -1.0, 1.0)
		return salida
	var n_out: int = maxi(1, int(floor(float(n_in) / ratio)))
	salida.resize(n_out)
	for j in range(n_out):
		if ratio > 1.05:
			var ini: int = clampi(int(floor(float(j) * ratio)), 0, n_in - 1)
			var fin: int = clampi(int(ceil(float(j + 1) * ratio)), ini + 1, n_in)
			var suma: float = 0.0
			for k in range(ini, fin):
				suma += _mezclar_frame_mono(frames_stereo[k], modo_canal)
			salida[j] = clampf(suma / float(fin - ini), -1.0, 1.0)
		else:
			var pos: float = float(j) * ratio
			var idx0: int = clampi(int(floor(pos)), 0, n_in - 1)
			var idx1: int = mini(idx0 + 1, n_in - 1)
			var frac: float = pos - float(idx0)
			var m0: float = _mezclar_frame_mono(frames_stereo[idx0], modo_canal)
			var m1: float = _mezclar_frame_mono(frames_stereo[idx1], modo_canal)
			salida[j] = clampf(lerpf(m0, m1, frac), -1.0, 1.0)
	return salida


func _remuestrear_continuo(frames_stereo: PackedVector2Array, tasa_origen: float, tasa_destino: float) -> PackedFloat32Array:
	if not frames_stereo.is_empty():
		_resample_cola_stereo.append_array(frames_stereo)
	var n_in: int = _resample_cola_stereo.size()
	var salida := PackedFloat32Array()
	if n_in == 0 or tasa_origen <= 0.0 or tasa_destino <= 0.0:
		return salida
	var ratio: float = tasa_origen / tasa_destino
	if absf(ratio - 1.0) < 0.001:
		salida = remuestrear_mono(_resample_cola_stereo, tasa_origen, tasa_destino)
		_resample_cola_stereo.clear()
		return salida
	var n_out: int = int(floor(float(n_in) / ratio))
	if n_out <= 0:
		return salida
	var consumidos: int = clampi(int(floor(float(n_out) * ratio)), 1, n_in)
	var bloque_in: PackedVector2Array = _resample_cola_stereo.slice(0, consumidos)
	_resample_cola_stereo = _resample_cola_stereo.slice(consumidos)
	return remuestrear_mono(bloque_in, tasa_origen, tasa_destino)


static func sanitizar_mensaje(texto: String) -> String:
	var limpio: String = texto.replace("\r", " ").replace("\n", " ").replace("\t", " ").strip_edges()
	if limpio.length() > MAX_LONGITUD_MENSAJE:
		limpio = limpio.left(MAX_LONGITUD_MENSAJE)
	return limpio


static func escapar_bbcode(texto: String) -> String:
	return texto.replace("[", "[lb]")


static func formatear_bbcode_mensaje(entry: Dictionary) -> String:
	var hora: String = escapar_bbcode(str(entry.get("hora", "00:00")))
	var texto: String = escapar_bbcode(str(entry.get("texto", "")))
	if bool(entry.get("es_sistema", false)):
		return "[color=#9eb8d9][i][%s] %s[/i][/color]" % [hora, texto]
	var rol: String = str(entry.get("rol", ""))
	var color_autor: String = "#e2ecff"
	if rol == "jugador":
		color_autor = "#ffd76a"
	elif rol == "fantasma":
		color_autor = "#6ce5ff"
	var autor: String = escapar_bbcode(str(entry.get("autor", "Jugador")))
	return "[color=#889ab5][%s][/color] [b][color=%s]%s:[/color][/b] %s" % [hora, color_autor, autor, texto]


func _obtener_hora_actual() -> String:
	var t: Dictionary = Time.get_time_dict_from_system()
	return "%02d:%02d" % [int(t.get("hour", 0)), int(t.get("minute", 0))]


func _obtener_red_manager() -> Node:
	var p: Node = get_parent()
	if is_instance_valid(p) and p.name == "RedManager":
		return p
	if is_inside_tree() and get_tree() and get_tree().root:
		return get_tree().root.get_node_or_null("RedManager")
	return null


func esta_en_multijugador() -> bool:
	if not is_inside_tree() or not multiplayer.has_multiplayer_peer():
		return false
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return false
	var rm: Node = _obtener_red_manager()
	if is_instance_valid(rm) and bool(rm.get("es_un_jugador")):
		return false
	return true


func enviar_mensaje_texto(texto: String) -> bool:
	var limpio: String = sanitizar_mensaje(texto)
	if limpio.is_empty():
		return false
	var ahora: int = Time.get_ticks_msec()
	if ahora - _ultimo_envio_texto_msec < COOLDOWN_MENSAJE_MSEC:
		return false
	_ultimo_envio_texto_msec = ahora
	if not esta_en_multijugador():
		return false
	rpc_recibir_mensaje_texto.rpc(limpio)
	return true


func agregar_mensaje_sistema(texto: String) -> void:
	var limpio: String = sanitizar_mensaje(texto)
	if limpio.is_empty():
		return
	var entry: Dictionary = {
		"peer_id": 0,
		"autor": "Sistema",
		"rol": "",
		"texto": limpio,
		"hora": _obtener_hora_actual(),
		"es_sistema": true
	}
	_agregar_entrada_historial(entry)


func _agregar_entrada_historial(entry: Dictionary) -> void:
	historial_mensajes.append(entry)
	while historial_mensajes.size() > MAX_HISTORIAL_MENSAJES:
		historial_mensajes.pop_front()
	mensaje_recibido.emit(entry)


func limpiar_historial() -> void:
	historial_mensajes.clear()
	historial_limpiado.emit()


func obtener_historial() -> Array[Dictionary]:
	return historial_mensajes


@rpc("any_peer", "call_local", "reliable")
func rpc_recibir_mensaje_texto(texto: String) -> void:
	var limpio: String = sanitizar_mensaje(texto)
	if limpio.is_empty():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	var autor: String = "Jugador %d" % sender_id
	var rol: String = ""
	var rm: Node = _obtener_red_manager()
	if is_instance_valid(rm):
		if rm.has_method("obtener_nombre_peer"):
			autor = str(rm.obtener_nombre_peer(sender_id))
		var p_map: Variant = rm.get("peer_personajes")
		if p_map is Dictionary:
			rol = str(p_map.get(sender_id, ""))
	var entry: Dictionary = {
		"peer_id": sender_id,
		"autor": autor,
		"rol": rol,
		"texto": limpio,
		"hora": _obtener_hora_actual(),
		"es_sistema": false
	}
	_agregar_entrada_historial(entry)


func tiene_permiso_microfono() -> bool:
	if OS.get_name() != "Android":
		return true
	var granted: PackedStringArray = OS.get_granted_permissions()
	return "android.permission.RECORD_AUDIO" in granted


func _solicitar_permiso_mic_android_si_falta() -> bool:
	if tiene_permiso_microfono():
		return true
	if not _permiso_mic_solicitado:
		_permiso_mic_solicitado = true
		OS.request_permission("android.permission.RECORD_AUDIO")
		aviso_voz.emit("Permite el micrófono en Android para hablar.")
	return false


func _on_android_permission_result(permission: String, granted: bool) -> void:
	if permission != "android.permission.RECORD_AUDIO":
		return
	_permiso_mic_solicitado = false
	if granted:
		if voz_habilitada or modo_prueba_mic:
			_asegurar_buses_audio()
			_iniciar_captura_local(true)
		aviso_voz.emit("🎤 Permiso de micrófono concedido.")
	else:
		_detener_captura_local()
		aviso_voz.emit("⚠️ Permiso de micrófono denegado (solo escucharás).")
	estado_voz_actualizado.emit()


func establecer_voz_habilitada(habilitada: bool) -> void:
	voz_habilitada = habilitada
	if habilitada:
		_permiso_mic_solicitado = false
	guardar_config()
	actualizar_estado_conexion()
	estado_voz_actualizado.emit()


func establecer_prueba_mic(activa: bool) -> void:
	modo_prueba_mic = activa
	if activa:
		_permiso_mic_solicitado = false
	actualizar_estado_conexion()
	estado_voz_actualizado.emit()


func alternar_voz_habilitada() -> bool:
	establecer_voz_habilitada(not voz_habilitada)
	return voz_habilitada


func establecer_silenciado(silenciado: bool) -> void:
	voz_silenciada = silenciado
	if silenciado:
		_vad_hangover_timer = 0.0
		hablando_local = false
	guardar_config()
	estado_voz_actualizado.emit()


func alternar_silenciado() -> bool:
	establecer_silenciado(not voz_silenciada)
	return voz_silenciada


func establecer_modo_voz(modo: String) -> void:
	var normalizado: String = modo.strip_edges().to_lower()
	if normalizado not in ["vad", "ptt"]:
		normalizado = "vad"
	voz_modo = normalizado
	ptt_activo = false
	_vad_hangover_timer = 0.0
	guardar_config()
	estado_voz_actualizado.emit()


func establecer_volumen_remoto(vol: float) -> void:
	voz_volumen_remoto = clampf(vol, 0.0, 1.5)
	guardar_config()


func establecer_umbral_vad(umbral: float) -> void:
	voz_umbral_vad = clampf(umbral, MIN_UMBRAL_VAD, MAX_UMBRAL_VAD)
	guardar_config()
	estado_voz_actualizado.emit()


func establecer_sensibilidad_pct(sens_pct: float) -> void:
	establecer_umbral_vad(sensibilidad_a_umbral(sens_pct))


func obtener_sensibilidad_pct() -> float:
	return umbral_a_sensibilidad(voz_umbral_vad)


func establecer_ganancia_mic(ganancia: float) -> void:
	voz_ganancia_mic = clampf(ganancia, 0.5, 3.0)
	guardar_config()


func establecer_chat_visible_hud(visible_hud: bool) -> void:
	chat_visible_hud = visible_hud
	guardar_config()


func set_ptt_activo(activo: bool) -> void:
	if ptt_activo == activo:
		return
	ptt_activo = activo
	if not activo and voz_modo == "ptt":
		hablando_local = false
	estado_voz_actualizado.emit()


func actualizar_estado_conexion() -> void:
	var audio_disponible: bool = AudioServer.get_driver_name() != "Dummy"
	var en_multi: bool = esta_en_multijugador()
	var necesita_captura: bool = audio_disponible and ((voz_habilitada and en_multi) or modo_prueba_mic)
	var necesita_repro: bool = audio_disponible and voz_habilitada and en_multi

	if necesita_captura or necesita_repro:
		_asegurar_buses_audio()

	if necesita_captura:
		if _solicitar_permiso_mic_android_si_falta():
			_iniciar_captura_local(false)
		else:
			_detener_captura_local()
	else:
		_detener_captura_local()

	if necesita_repro:
		_iniciar_reproduccion_remota()
	else:
		_detener_reproduccion_remota()


func detener_y_limpiar() -> void:
	_detener_captura_local()
	_detener_reproduccion_remota()
	ptt_activo = false
	hablando_local = false
	hablando_remoto = false
	nivel_mic_actual = 0.0
	_vad_hangover_timer = 0.0
	_tiempo_hablando_remoto = 0.0
	_seq_envio = 0
	_ultimo_seq_remoto = -1
	_hp_prev_in = 0.0
	_hp_prev_out = 0.0
	_pcm_capture_buffer.clear()
	_resample_cola_stereo.clear()
	_jitter_queue.clear()
	_jitter_reproduciendo = false
	_jitter_tiempo_espera = 0.0
	_jitter_tiempo_vacio = 0.0
	limpiar_historial()
	estado_voz_actualizado.emit()


func _asegurar_buses_audio() -> void:
	var idx_mic: int = AudioServer.get_bus_index(BUS_MIC_CAPTURE)
	if idx_mic == -1:
		AudioServer.add_bus()
		idx_mic = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx_mic, BUS_MIC_CAPTURE)
		AudioServer.set_bus_mute(idx_mic, true)
		var eff := AudioEffectCapture.new()
		eff.buffer_length = VOICE_BUFFER_SEC
		AudioServer.add_bus_effect(idx_mic, eff)
		_capture_effect = eff
	else:
		AudioServer.set_bus_mute(idx_mic, true)
		if AudioServer.get_bus_effect_count(idx_mic) > 0:
			var eff_existing: AudioEffect = AudioServer.get_bus_effect(idx_mic, 0)
			if eff_existing is AudioEffectCapture:
				_capture_effect = eff_existing as AudioEffectCapture
				_capture_effect.buffer_length = VOICE_BUFFER_SEC
		if not is_instance_valid(_capture_effect):
			var eff_new := AudioEffectCapture.new()
			eff_new.buffer_length = VOICE_BUFFER_SEC
			AudioServer.add_bus_effect(idx_mic, eff_new)
			_capture_effect = eff_new

	var idx_out: int = AudioServer.get_bus_index(BUS_VOICE_OUT)
	if idx_out == -1:
		AudioServer.add_bus()
		idx_out = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx_out, BUS_VOICE_OUT)
		AudioServer.set_bus_send(idx_out, &"Master")
	_actualizar_volumen_bus_voz()


func _actualizar_volumen_bus_voz() -> void:
	var idx_out: int = AudioServer.get_bus_index(BUS_VOICE_OUT)
	if idx_out == -1:
		return
	if voz_volumen_remoto <= 0.001:
		AudioServer.set_bus_mute(idx_out, true)
	else:
		AudioServer.set_bus_mute(idx_out, false)
		AudioServer.set_bus_volume_db(idx_out, linear_to_db(voz_volumen_remoto))


func _iniciar_captura_local(forzar_reinicio: bool = false) -> void:
	if forzar_reinicio and is_instance_valid(_mic_player):
		_mic_player.stop()
		_mic_player.queue_free()
		_mic_player = null
	if not is_instance_valid(_mic_player):
		_mic_player = AudioStreamPlayer.new()
		_mic_player.name = "LimboMicPlayer"
		_mic_player.stream = AudioStreamMicrophone.new()
		_mic_player.bus = BUS_MIC_CAPTURE
		add_child(_mic_player)
	if is_instance_valid(_capture_effect):
		_capture_effect.clear_buffer()
	if not _mic_player.playing:
		_mic_player.play()


func _detener_captura_local() -> void:
	if is_instance_valid(_mic_player):
		_mic_player.stop()
	if is_instance_valid(_capture_effect):
		_capture_effect.clear_buffer()
	_pcm_capture_buffer.clear()
	_resample_cola_stereo.clear()
	hablando_local = false
	nivel_mic_actual = 0.0
	_vad_hangover_timer = 0.0
	_hp_prev_in = 0.0
	_hp_prev_out = 0.0


func _iniciar_reproduccion_remota() -> void:
	if not is_instance_valid(_voice_player):
		_voice_player = AudioStreamPlayer.new()
		_voice_player.name = "LimboVoiceOutPlayer"
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = float(VOICE_SAMPLE_RATE)
		gen.buffer_length = VOICE_BUFFER_SEC
		_voice_player.stream = gen
		_voice_player.bus = BUS_VOICE_OUT
		add_child(_voice_player)
	if not _voice_player.playing:
		_voice_player.play()
	_voice_playback = _voice_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _detener_reproduccion_remota() -> void:
	if is_instance_valid(_voice_player):
		_voice_player.stop()
	_voice_playback = null
	_jitter_queue.clear()
	_jitter_reproduciendo = false
	_jitter_tiempo_espera = 0.0
	_jitter_tiempo_vacio = 0.0
	_tiempo_hablando_remoto = 0.0
	hablando_remoto = false


func _drenar_jitter_buffer(delta: float) -> void:
	if _jitter_queue.is_empty():
		if _jitter_reproduciendo:
			_jitter_tiempo_vacio += delta
			if _jitter_tiempo_vacio >= 0.25:
				_jitter_reproduciendo = false
				_jitter_tiempo_vacio = 0.0
		_jitter_tiempo_espera = 0.0
		return

	_jitter_tiempo_vacio = 0.0
	if not is_instance_valid(_voice_playback):
		return

	if not _jitter_reproduciendo:
		_jitter_tiempo_espera += delta
		if _jitter_queue.size() < VOICE_JITTER_PREROLL_PAQUETES and _jitter_tiempo_espera < 0.10:
			return
		_jitter_reproduciendo = true
		_jitter_tiempo_espera = 0.0
		# Fade-in suave en el primer bloque de la frase para evitar clics
		var primero: PackedFloat32Array = _jitter_queue[0]
		var n_fade: int = mini(VOICE_FADE_SAMPLES, primero.size())
		for i in range(n_fade):
			primero[i] *= float(i) / float(n_fade)
		_jitter_queue[0] = primero

	while not _jitter_queue.is_empty():
		var bloque: PackedFloat32Array = _jitter_queue[0]
		var disponibles: int = _voice_playback.get_frames_available()
		if disponibles < bloque.size():
			break
		_jitter_queue.pop_front()
		var stereo := PackedVector2Array()
		stereo.resize(bloque.size())
		for i in range(bloque.size()):
			var s: float = bloque[i]
			stereo[i] = Vector2(s, s)
		_voice_playback.push_buffer(stereo)


func _process(delta: float) -> void:
	_drenar_jitter_buffer(delta)

	if _tiempo_hablando_remoto > 0.0:
		_tiempo_hablando_remoto -= delta
		if _tiempo_hablando_remoto <= 0.0:
			_tiempo_hablando_remoto = 0.0
			if hablando_remoto:
				hablando_remoto = false
				estado_voz_actualizado.emit()

	var en_multi: bool = esta_en_multijugador()
	var captura_activa: bool = (voz_habilitada and en_multi) or modo_prueba_mic
	if not (captura_activa and is_instance_valid(_capture_effect) and is_instance_valid(_mic_player) and _mic_player.playing):
		if hablando_local:
			hablando_local = false
			estado_voz_actualizado.emit()
		return

	var avail: int = _capture_effect.get_frames_available()
	if avail > 0:
		var frames: PackedVector2Array = _capture_effect.get_buffer(avail)
		var mono: PackedFloat32Array = _remuestrear_continuo(frames, AudioServer.get_mix_rate(), float(VOICE_SAMPLE_RATE))
		if not mono.is_empty():
			_pcm_capture_buffer.append_array(mono)

	var max_buf: int = VOICE_FRAME_SAMPLES * 4
	if _pcm_capture_buffer.size() > max_buf:
		_pcm_capture_buffer = _pcm_capture_buffer.slice(_pcm_capture_buffer.size() - max_buf)

	var dur_frame: float = float(VOICE_FRAME_SAMPLES) / float(VOICE_SAMPLE_RATE)
	while _pcm_capture_buffer.size() >= VOICE_FRAME_SAMPLES:
		var bloque: PackedFloat32Array = _pcm_capture_buffer.slice(0, VOICE_FRAME_SAMPLES)
		_pcm_capture_buffer = _pcm_capture_buffer.slice(VOICE_FRAME_SAMPLES)

		var bloque_gan: PackedFloat32Array = aplicar_ganancia_suave(bloque, voz_ganancia_mic)
		var bloque_vad: PackedFloat32Array = _filtrar_pasa_altos_bloque(bloque_gan)
		var rms: float = calcular_rms(bloque_vad)
		nivel_mic_actual = rms

		var debe_enviar: bool = false
		if not voz_silenciada:
			if voz_modo == "ptt":
				debe_enviar = ptt_activo or modo_prueba_mic
			else:
				if rms >= voz_umbral_vad:
					_vad_hangover_timer = VAD_HANGOVER_SEC
				else:
					_vad_hangover_timer = maxf(0.0, _vad_hangover_timer - dur_frame)
				debe_enviar = (_vad_hangover_timer > 0.0)

		if hablando_local != debe_enviar:
			hablando_local = debe_enviar
			estado_voz_actualizado.emit()

		if debe_enviar and voz_habilitada and en_multi and not multiplayer.get_peers().is_empty():
			var bytes: PackedByteArray = codificar_mulaw(bloque_vad)
			_seq_envio += 1
			rpc_paquete_voz.rpc(_seq_envio, bytes)
			var rm_tick := _obtener_red_manager()
			if is_instance_valid(rm_tick) and rm_tick.has_method("_tick_eos_inmediato"):
				rm_tick._tick_eos_inmediato()


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func rpc_paquete_voz(seq: int, audio_mulaw: PackedByteArray) -> void:
	if not voz_habilitada or voz_volumen_remoto <= 0.01:
		return
	if audio_mulaw.is_empty() or audio_mulaw.size() > 2048:
		return
	if AudioServer.get_driver_name() == "Dummy":
		return
	if _ultimo_seq_remoto >= 0 and seq <= _ultimo_seq_remoto and (_ultimo_seq_remoto - seq) < 50:
		return
	_ultimo_seq_remoto = seq

	_asegurar_buses_audio()
	_iniciar_reproduccion_remota()
	if not is_instance_valid(_voice_playback):
		return

	var muestras: PackedFloat32Array = decodificar_mulaw(audio_mulaw)
	_jitter_queue.append(muestras)
	while _jitter_queue.size() > VOICE_JITTER_MAX_PAQUETES:
		_jitter_queue.pop_front()

	_tiempo_hablando_remoto = 0.35
	if not hablando_remoto:
		hablando_remoto = true
		estado_voz_actualizado.emit()
