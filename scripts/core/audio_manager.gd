extends Node

## AudioManager
## Administrador global de audio COZY para Proyecto Limbo.
## Gestiona buses (SFX, UI, Ambiente), pools de reproductores 2D/3D,
## loops continuos con fade suave, crossfade ambiental por reino (Vivo / Fantasma / Menú),
## combos musicales para coleccionables y auto-hook global de botones/sliders de UI.
## Persiste configuración en user://opciones.cfg (sección "audio").

signal audio_config_cambiada(sfx_habilitado: bool)
signal volumenes_cambiados()

const CONFIG_PATH := "user://opciones.cfg"
const SECTION_AUDIO := "audio"
const KEY_VOLUMEN_MASTER := "master_volume"
const KEY_SFX_HABILITADO := "sfx_habilitado"
const KEY_VOLUMEN_SFX := "volumen_sfx"
const KEY_VOLUMEN_AMBIENTE := "volumen_ambiente"

const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
const BUS_AMBIENTE := &"Ambiente"

const BASE_PATH := "res://assets/audio/sfx/"

const POOL_2D_SIZE := 14
const POOL_3D_SIZE := 20

const CATALOGO_SFX: Dictionary = {
	# 1. Personajes
	"vivo_paso": [
		"personajes/vivo_paso_1.wav",
		"personajes/vivo_paso_2.wav",
		"personajes/vivo_paso_3.wav",
	],
	"vivo_salto": "personajes/vivo_salto.wav",
	"vivo_doble_salto": "personajes/vivo_doble_salto.wav",
	"vivo_super_salto": "personajes/vivo_super_salto.wav",
	"vivo_rebote_fantasma": "personajes/vivo_rebote_fantasma.wav",
	"vivo_aterrizar_suave": "personajes/vivo_aterrizar_suave.wav",
	"vivo_aterrizar_fuerte": "personajes/vivo_aterrizar_fuerte.wav",
	"vivo_derrape": "personajes/vivo_derrape.wav",
	"vivo_embate": "personajes/vivo_embate.wav",
	"vivo_choque_dash": "personajes/vivo_choque_dash.wav",
	"vivo_dive": "personajes/vivo_dive.wav",
	"vivo_ground_pound_inicio": "personajes/vivo_ground_pound_inicio.wav",
	"vivo_ground_pound_impacto": "personajes/vivo_ground_pound_impacto.wav",
	"fantasma_salto": "personajes/fantasma_salto.wav",
	"fantasma_aterrizar": "personajes/fantasma_aterrizar.wav",
	"fantasma_squish": "personajes/fantasma_squish.wav",
	"cambio_a_fantasma": "personajes/cambio_a_fantasma.wav",
	"cambio_a_vivo": "personajes/cambio_a_vivo.wav",
	"respawn_cozy": "personajes/respawn_cozy.wav",
	"pareja_corazon": "personajes/pareja_corazon.wav",
	"pareja_saludo": "personajes/pareja_saludo.wav",

	# 2. Habilidades
	"aura_activar": "habilidades/aura_activar.wav",
	"aura_retraer": "habilidades/aura_retraer.wav",
	"aura_lista": "habilidades/aura_lista.wav",
	"posesion_picada": "habilidades/posesion_picada.wav",
	"posesion_entrar": "habilidades/posesion_entrar.wav",
	"posesion_salir": "habilidades/posesion_salir.wav",
	"loop_planeo": "habilidades/loop_planeo.ogg",
	"loop_fantasma_mover": "habilidades/loop_fantasma_mover.ogg",
	"loop_aura": "habilidades/loop_aura.ogg",

	# 3. Coleccionables
	"moneda_vivo": "coleccionables/moneda_vivo.wav",
	"moneda_fantasma": "coleccionables/moneda_fantasma.wav",
	"gema_espiritual": "coleccionables/gema_espiritual.wav",

	# 4. Mecanismos
	"boton_presionar": "mecanismos/boton_presionar.wav",
	"boton_soltar": "mecanismos/boton_soltar.wav",
	"palanca_activar": "mecanismos/palanca_activar.wav",
	"palanca_desactivar": "mecanismos/palanca_desactivar.wav",
	"loop_puerta": "mecanismos/loop_puerta.ogg",
	"puerta_encaje": "mecanismos/puerta_encaje.wav",
	"loop_manivela": "mecanismos/loop_manivela.ogg",
	"estasis_congelar": "mecanismos/estasis_congelar.wav",
	"estasis_descongelar": "mecanismos/estasis_descongelar.wav",
	"interruptor_aura_on": "mecanismos/interruptor_aura_on.wav",
	"interruptor_aura_off": "mecanismos/interruptor_aura_off.wav",
	"caja_empujar": "mecanismos/caja_empujar.wav",
	"muro_romper": "mecanismos/muro_romper.wav",

	# 5. Posesión
	"canon_cargar": "posesion/canon_cargar.wav",
	"canon_salir": "posesion/canon_salir.wav",
	"canon_disparo": "posesion/canon_disparo.wav",
	"engranaje_limite": "posesion/engranaje_limite.wav",
	"farol_encender": "posesion/farol_encender.wav",
	"farol_revelar": "posesion/farol_revelar.wav",
	"plataforma_temblar": "posesion/plataforma_temblar.wav",
	"plataforma_colapso": "posesion/plataforma_colapso.wav",

	# 6. Metas
	"checkpoint_activado": "metas/checkpoint_activado.wav",
	"meta_victoria": "metas/meta_victoria.wav",

	# 7. Peligros
	"loop_torbellino": "peligros/loop_torbellino.ogg",
	"vortice_absorber": "peligros/vortice_absorber.wav",
	"vortice_expulsar": "peligros/vortice_expulsar.wav",
	"enemigo_alerta": "peligros/enemigo_alerta.wav",
	"enemigo_derrota": "peligros/enemigo_derrota.wav",
	"enemigo_golpe": "peligros/enemigo_golpe.wav",
	"boss_tornado": "peligros/boss_tornado.wav",
	"boss_impacto": "peligros/boss_impacto.wav",
	"boss_dano": "peligros/boss_dano.wav",
	"boss_derrota": "peligros/boss_derrota.wav",

	# 8. Entorno
	"loop_hojas_arbol": "entorno/loop_hojas_arbol.ogg",
	"arbol_sacudida": "entorno/arbol_sacudida.wav",
	"arbol_caer": "entorno/arbol_caer.wav",
	"arbol_impacto": "entorno/arbol_impacto.wav",
	"cristal_resonancia": "entorno/cristal_resonancia.wav",

	# 9. UI
	"ui_hover": "ui/ui_hover.wav",
	"ui_click": "ui/ui_click.wav",
	"ui_confirmar": "ui/ui_confirmar.wav",
	"ui_volver": "ui/ui_volver.wav",
	"ui_toggle_on": "ui/ui_toggle_on.wav",
	"ui_toggle_off": "ui/ui_toggle_off.wav",
	"ui_slider": "ui/ui_slider.wav",
	"ui_transicion": "ui/ui_transicion.wav",
	"ui_notificacion": "ui/ui_notificacion.wav",
	"nivel_intro": "ui/nivel_intro.wav",
	"resultado_rango_s": "ui/resultado_rango_s.wav",
	"resultado_rango_ok": "ui/resultado_rango_ok.wav",
	"foto_obturador": "ui/foto_obturador.wav",

	# 10. Ambientes
	"amb_vivo_brisa": "ambiente/amb_vivo_brisa.ogg",
	"amb_fantasma_etereo": "ambiente/amb_fantasma_etereo.ogg",
	"amb_menu_cozy": "ambiente/amb_menu_cozy.ogg",
}

var sfx_habilitado: bool = true
var volumen_master: float = 0.85
var volumen_sfx: float = 0.72
var volumen_ambiente: float = 0.42

var _audio_disponible: bool = true
var _cache_streams: Dictionary = {}
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _loops_activos: Dictionary = {} # id -> { "player": Node, "base_db": float, "tween": Tween }
var _ultimo_tiempo_clave: Dictionary = {} # clave -> int (msec)
var _ultimo_tick_slider_ms: int = 0
var _ultimo_click_ui_ms: int = -99999

var _combo_coleccionable: int = 0
var _ultimo_coleccionable_ms: int = 0

var _ambiente_actual_clave: String = ""
var _ambiente_player_a: AudioStreamPlayer = null
var _ambiente_player_b: AudioStreamPlayer = null
var _ambiente_usando_a: bool = true
var _ambiente_tween: Tween = null
var _ultima_escena_id: int = 0
var _timer_hojas_arbol: float = 0.0
var _loop_hojas_activo: bool = false
var _hojas_intensidad_actual: float = 0.0
var _hojas_intensidad_obj: float = 0.0
var _hojas_pos_actual: Vector3 = Vector3.ZERO
var _hojas_pos_obj: Vector3 = Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_audio_disponible = not Engine.is_editor_hint() and DisplayServer.get_name() != "headless"
	cargar_config()
	_asegurar_buses_audio()
	_aplicar_volumenes_buses()

	if _audio_disponible:
		_crear_pools()
		_crear_reproductores_ambiente()
		if get_tree() != null:
			get_tree().node_added.connect(_on_nodo_agregado_ui)
			get_tree().tree_changed.connect(_on_tree_changed)
			call_deferred("_conectar_ui_existente", get_tree().root)

func _es_silencioso() -> bool:
	return not _audio_disponible or not sfx_habilitado

func _asegurar_buses_audio() -> void:
	for nombre_bus in [BUS_SFX, BUS_UI, BUS_AMBIENTE]:
		var idx := AudioServer.get_bus_index(nombre_bus)
		if idx == -1:
			AudioServer.add_bus()
			idx = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(idx, nombre_bus)
			AudioServer.set_bus_send(idx, &"Master")

	var idx_sfx := AudioServer.get_bus_index(BUS_SFX)
	if idx_sfx != -1 and AudioServer.get_bus_effect_count(idx_sfx) == 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.42
		rev.damping = 0.68
		rev.spread = 0.75
		rev.dry = 0.92
		rev.wet = 0.10
		AudioServer.add_bus_effect(idx_sfx, rev)

	var idx_master := AudioServer.get_bus_index(&"Master")
	if idx_master != -1:
		var tiene_limiter := false
		for i in range(AudioServer.get_bus_effect_count(idx_master)):
			if AudioServer.get_bus_effect(idx_master, i) is AudioEffectLimiter:
				tiene_limiter = true
				break
		if not tiene_limiter:
			var lim := AudioEffectLimiter.new()
			lim.ceiling_db = -0.3
			lim.threshold_db = -0.8
			lim.soft_clip_db = 0.2
			AudioServer.add_bus_effect(idx_master, lim)

func _aplicar_volumenes_buses() -> void:
	var idx_master := AudioServer.get_bus_index(&"Master")
	if idx_master != -1:
		AudioServer.set_bus_mute(idx_master, not sfx_habilitado or volumen_master <= 0.001)
		AudioServer.set_bus_volume_db(idx_master, linear_to_db(maxf(volumen_master, 0.001)))

	var idx_sfx := AudioServer.get_bus_index(BUS_SFX)
	if idx_sfx != -1:
		AudioServer.set_bus_mute(idx_sfx, not sfx_habilitado or volumen_sfx <= 0.001)
		AudioServer.set_bus_volume_db(idx_sfx, linear_to_db(maxf(volumen_sfx, 0.001)))

	var idx_ui := AudioServer.get_bus_index(BUS_UI)
	if idx_ui != -1:
		AudioServer.set_bus_mute(idx_ui, not sfx_habilitado or volumen_sfx <= 0.001)
		AudioServer.set_bus_volume_db(idx_ui, linear_to_db(maxf(volumen_sfx, 0.001)))

	var idx_amb := AudioServer.get_bus_index(BUS_AMBIENTE)
	if idx_amb != -1:
		AudioServer.set_bus_mute(idx_amb, not sfx_habilitado or volumen_ambiente <= 0.001)
		AudioServer.set_bus_volume_db(idx_amb, linear_to_db(maxf(volumen_ambiente, 0.001)))

func cargar_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK and cfg.has_section(SECTION_AUDIO):
		sfx_habilitado = bool(cfg.get_value(SECTION_AUDIO, KEY_SFX_HABILITADO, true))
		volumen_master = clampf(float(cfg.get_value(SECTION_AUDIO, KEY_VOLUMEN_MASTER, 0.85)), 0.0, 1.0)
		volumen_sfx = clampf(float(cfg.get_value(SECTION_AUDIO, KEY_VOLUMEN_SFX, 0.72)), 0.0, 1.0)
		volumen_ambiente = clampf(float(cfg.get_value(SECTION_AUDIO, KEY_VOLUMEN_AMBIENTE, 0.42)), 0.0, 1.0)

func guardar_config() -> void:
	var cfg := ConfigFile.new()
	var _err := cfg.load(CONFIG_PATH)
	cfg.set_value(SECTION_AUDIO, KEY_SFX_HABILITADO, sfx_habilitado)
	cfg.set_value(SECTION_AUDIO, KEY_VOLUMEN_MASTER, volumen_master)
	cfg.set_value(SECTION_AUDIO, KEY_VOLUMEN_SFX, volumen_sfx)
	cfg.set_value(SECTION_AUDIO, KEY_VOLUMEN_AMBIENTE, volumen_ambiente)
	cfg.save(CONFIG_PATH)

func establecer_sfx_habilitado(habilitado: bool) -> void:
	sfx_habilitado = habilitado
	_aplicar_volumenes_buses()
	if not habilitado:
		detener_todos_los_loops()
	guardar_config()
	audio_config_cambiada.emit(sfx_habilitado)
	volumenes_cambiados.emit()

func establecer_volumen_master(valor_lineal: float) -> void:
	volumen_master = clampf(valor_lineal, 0.0, 1.0)
	_aplicar_volumenes_buses()
	guardar_config()
	volumenes_cambiados.emit()

func establecer_volumen_sfx(valor_lineal: float) -> void:
	volumen_sfx = clampf(valor_lineal, 0.0, 1.0)
	_aplicar_volumenes_buses()
	guardar_config()
	volumenes_cambiados.emit()

func establecer_volumen_ambiente(valor_lineal: float) -> void:
	volumen_ambiente = clampf(valor_lineal, 0.0, 1.0)
	_aplicar_volumenes_buses()
	guardar_config()
	volumenes_cambiados.emit()

func _crear_pools() -> void:
	for i in range(POOL_2D_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFX2D_%d" % i
		p.bus = BUS_SFX
		add_child(p)
		_pool_2d.append(p)

	for i in range(POOL_3D_SIZE):
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "SFX3D_%d" % i
		p3.bus = BUS_SFX
		p3.unit_size = 5.5
		p3.max_distance = 32.0
		p3.max_db = 0.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.attenuation_filter_cutoff_hz = 2600.0
		p3.attenuation_filter_db = -18.0
		add_child(p3)
		_pool_3d.append(p3)

func _crear_reproductores_ambiente() -> void:
	_ambiente_player_a = AudioStreamPlayer.new()
	_ambiente_player_a.name = "AmbienteA"
	_ambiente_player_a.bus = BUS_AMBIENTE
	_ambiente_player_a.volume_db = -80.0
	add_child(_ambiente_player_a)

	_ambiente_player_b = AudioStreamPlayer.new()
	_ambiente_player_b.name = "AmbienteB"
	_ambiente_player_b.bus = BUS_AMBIENTE
	_ambiente_player_b.volume_db = -80.0
	add_child(_ambiente_player_b)

func _on_tree_changed() -> void:
	if not is_inside_tree():
		return
	var cs := get_tree().current_scene
	if cs != null:
		var cid := cs.get_instance_id()
		if _ultima_escena_id != 0 and cid != _ultima_escena_id:
			_loop_hojas_activo = false
			_hojas_intensidad_actual = 0.0
			_hojas_intensidad_obj = 0.0
			detener_todos_los_loops()
		_ultima_escena_id = cid

func _process(delta: float) -> void:
	if _es_silencioso() or not is_inside_tree():
		if _loop_hojas_activo:
			_loop_hojas_activo = false
			_hojas_intensidad_actual = 0.0
			_hojas_intensidad_obj = 0.0
			detener_loop("ambiente_hojas_arbol", 0.35)
		return

	_timer_hojas_arbol -= delta
	if _timer_hojas_arbol <= 0.0:
		_timer_hojas_arbol = 0.20
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var cam_pos := cam.global_position
			var arboles := get_tree().get_nodes_in_group("arboles_interactivos")
			var mejor_dist_sq: float = 16.0 * 16.0
			var mejor_pos := _hojas_pos_obj
			var encontro := false
			for nodo in arboles:
				if not is_instance_valid(nodo) or not (nodo is Node3D):
					continue
				var p: Vector3 = (nodo as Node3D).global_position + Vector3(0.0, 3.2, 0.0)
				var dsq := cam_pos.distance_squared_to(p)
				if dsq < mejor_dist_sq:
					mejor_dist_sq = dsq
					mejor_pos = p
					encontro = true
			if encontro:
				var dist := sqrt(mejor_dist_sq)
				var t_prox := clampf(1.0 - (dist - 3.5) / 12.5, 0.0, 1.0)
				_hojas_intensidad_obj = t_prox * t_prox * (3.0 - 2.0 * t_prox)
				_hojas_pos_obj = mejor_pos
				if not _loop_hojas_activo:
					_hojas_pos_actual = mejor_pos
			else:
				_hojas_intensidad_obj = 0.0
		else:
			_hojas_intensidad_obj = 0.0

	_hojas_intensidad_actual = move_toward(_hojas_intensidad_actual, _hojas_intensidad_obj, delta * 0.65)
	if _hojas_intensidad_actual > 0.01:
		_hojas_pos_actual = _hojas_pos_actual.lerp(_hojas_pos_obj, 1.0 - exp(-2.5 * delta))
		if not _loop_hojas_activo:
			_loop_hojas_activo = true
			iniciar_loop("ambiente_hojas_arbol", "loop_hojas_arbol", _hojas_pos_actual, -20.0, 1.0)
		actualizar_loop("ambiente_hojas_arbol", _hojas_intensidad_actual, 1.0, _hojas_pos_actual)
	elif _loop_hojas_activo:
		_loop_hojas_activo = false
		detener_loop("ambiente_hojas_arbol", 0.55)

# ─────────────────────────────────────────────────────────────────────────────
# CARGA Y CACHE DE RECURSOS
# ─────────────────────────────────────────────────────────────────────────────

func obtener_stream(clave: String, forzar_loop: bool = false) -> AudioStream:
	if not CATALOGO_SFX.has(clave):
		return null
	var entrada: Variant = CATALOGO_SFX[clave]
	var ruta_rel: String = ""
	if entrada is Array:
		var arr: Array = entrada
		if arr.is_empty():
			return null
		ruta_rel = str(arr[randi() % arr.size()])
	else:
		ruta_rel = str(entrada)

	if _cache_streams.has(ruta_rel):
		var cached: AudioStream = _cache_streams[ruta_rel]
		if forzar_loop and cached is AudioStreamOggVorbis:
			(cached as AudioStreamOggVorbis).loop = true
		return cached

	var ruta_completa := BASE_PATH + ruta_rel
	if not ResourceLoader.exists(ruta_completa):
		return null
	var res := load(ruta_completa) as AudioStream
	if res == null:
		return null
	if forzar_loop and res is AudioStreamOggVorbis:
		(res as AudioStreamOggVorbis).loop = true
	_cache_streams[ruta_rel] = res
	return res

func _puede_reproducir_clave(clave: String, min_interval_ms: int) -> bool:
	if min_interval_ms <= 0:
		return true
	var ahora := Time.get_ticks_msec()
	var previo: int = int(_ultimo_tiempo_clave.get(clave, -99999))
	if ahora - previo < min_interval_ms:
		return false
	_ultimo_tiempo_clave[clave] = ahora
	return true

func _obtener_player_2d_libre() -> AudioStreamPlayer:
	for p in _pool_2d:
		if not p.playing:
			return p
	return _pool_2d[0] if not _pool_2d.is_empty() else null

func _obtener_player_3d_libre() -> AudioStreamPlayer3D:
	for p in _pool_3d:
		if not p.playing:
			return p
	return _pool_3d[0] if not _pool_3d.is_empty() else null

# ─────────────────────────────────────────────────────────────────────────────
# API PÚBLICA ONE-SHOT
# ─────────────────────────────────────────────────────────────────────────────

func reproducir_sfx(
	clave: String,
	volumen_db: float = 0.0,
	pitch_scale: float = 1.0,
	pitch_jitter: float = 0.05,
	bus: StringName = BUS_SFX,
	min_interval_ms: int = 35
) -> void:
	if _es_silencioso():
		return
	if not _puede_reproducir_clave(clave, min_interval_ms):
		return
	var stream := obtener_stream(clave)
	if stream == null:
		return
	var p := _obtener_player_2d_libre()
	if p == null:
		return
	p.stop()
	p.stream = stream
	p.bus = bus
	p.volume_db = volumen_db
	var jitter := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	p.pitch_scale = maxf(0.25, pitch_scale + jitter)
	p.play()

func reproducir_3d(
	clave: String,
	posicion: Vector3,
	volumen_db: float = 0.0,
	pitch_scale: float = 1.0,
	pitch_jitter: float = 0.06,
	max_dist: float = 32.0,
	min_interval_ms: int = 40
) -> void:
	if _es_silencioso():
		return
	if not _puede_reproducir_clave(clave, min_interval_ms):
		return
	var stream := obtener_stream(clave)
	if stream == null:
		return
	var p := _obtener_player_3d_libre()
	if p == null:
		return
	p.stop()
	p.stream = stream
	p.bus = BUS_SFX
	p.global_position = posicion
	p.max_distance = max_dist
	p.volume_db = volumen_db
	var jitter := randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0
	p.pitch_scale = maxf(0.25, pitch_scale + jitter)
	p.play()

func reproducir_ui(clave: String, volumen_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	reproducir_sfx(clave, volumen_db, pitch_scale, 0.025, BUS_UI, 30)

func reproducir_coleccionable(tipo: String, posicion: Vector3) -> void:
	if _es_silencioso():
		return
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo_coleccionable_ms <= 1200:
		_combo_coleccionable = mini(_combo_coleccionable + 1, 5)
	else:
		_combo_coleccionable = 0
	_ultimo_coleccionable_ms = ahora

	const PENTATONICA := [1.0, 1.122462, 1.259921, 1.498307, 1.681793]
	var pitch_combo: float = float(PENTATONICA[mini(_combo_coleccionable, PENTATONICA.size() - 1)])
	var clave := "moneda_vivo"
	var vol := -1.5
	match tipo:
		"fantasma":
			clave = "moneda_fantasma"
		"gema":
			clave = "gema_espiritual"
			vol = 0.0
	reproducir_3d(clave, posicion, vol, pitch_combo, 0.02, 30.0, 20)

# ─────────────────────────────────────────────────────────────────────────────
# API PÚBLICA LOOPS CONTINUOS
# ─────────────────────────────────────────────────────────────────────────────

func iniciar_loop(
	id: String,
	clave: String,
	posicion_3d: Variant = null,
	volumen_db: float = -6.0,
	pitch_scale: float = 1.0
) -> void:
	if _es_silencioso():
		return
	if _loops_activos.has(id):
		actualizar_loop(id, 1.0, pitch_scale, posicion_3d)
		return

	var stream := obtener_stream(clave, true)
	if stream == null:
		return

	var player: Node = null
	if posicion_3d is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Loop3D_" + id.validate_node_name()
		p3.stream = stream
		p3.bus = BUS_SFX
		p3.unit_size = 5.5
		p3.max_distance = 28.0
		p3.max_db = 0.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.attenuation_filter_cutoff_hz = 2400.0
		p3.attenuation_filter_db = -18.0
		p3.volume_db = -60.0
		p3.pitch_scale = maxf(0.25, pitch_scale)
		add_child(p3)
		p3.global_position = posicion_3d
		p3.play()
		player = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.name = "Loop2D_" + id.validate_node_name()
		p2.stream = stream
		p2.bus = BUS_SFX
		p2.volume_db = -60.0
		p2.pitch_scale = maxf(0.25, pitch_scale)
		add_child(p2)
		p2.play()
		player = p2

	var tw := create_tween()
	tw.tween_property(player, "volume_db", volumen_db, 0.14)
	_loops_activos[id] = {
		"player": player,
		"base_db": volumen_db,
		"tween": tw,
	}

func actualizar_loop(
	id: String,
	intensidad: float,
	pitch_scale: float = 1.0,
	posicion_3d: Variant = null
) -> void:
	if not _loops_activos.has(id):
		return
	var entry: Dictionary = _loops_activos[id]
	var player: Node = entry.get("player")
	if not is_instance_valid(player):
		_loops_activos.erase(id)
		return
	var clamped := clampf(intensidad, 0.0, 1.0)
	var base_db: float = float(entry.get("base_db", -6.0))
	var target_db := base_db + linear_to_db(maxf(clamped, 0.001))
	player.set("volume_db", target_db)
	player.set("pitch_scale", maxf(0.25, pitch_scale))
	if posicion_3d is Vector3 and player is AudioStreamPlayer3D:
		(player as AudioStreamPlayer3D).global_position = posicion_3d

func detener_loop(id: String, fade_out: float = 0.15) -> void:
	if not _loops_activos.has(id):
		return
	var entry: Dictionary = _loops_activos[id]
	_loops_activos.erase(id)
	var old_tw: Tween = entry.get("tween")
	if is_instance_valid(old_tw):
		old_tw.kill()
	var player: Node = entry.get("player")
	if not is_instance_valid(player):
		return
	if fade_out <= 0.01:
		player.call("stop")
		player.queue_free()
		return
	var tw := create_tween()
	tw.tween_property(player, "volume_db", -60.0, fade_out)
	tw.tween_callback(func():
		if is_instance_valid(player):
			player.call("stop")
			player.queue_free()
	)

func detener_todos_los_loops() -> void:
	var ids := _loops_activos.keys()
	for id in ids:
		detener_loop(str(id), 0.12)

# ─────────────────────────────────────────────────────────────────────────────
# AMBIENTE POR REINO (CROSSFADE SUAVE)
# ─────────────────────────────────────────────────────────────────────────────

func establecer_ambiente_reino(es_fantasma: bool) -> void:
	var clave := "amb_fantasma_etereo" if es_fantasma else "amb_vivo_brisa"
	_transicionar_ambiente(clave, -16.0, 1.1)

func establecer_ambiente_menu() -> void:
	_transicionar_ambiente("amb_menu_cozy", -15.0, 1.2)

func detener_ambiente(fade_out: float = 0.5) -> void:
	if not _audio_disponible:
		return
	_ambiente_actual_clave = ""
	if is_instance_valid(_ambiente_tween):
		_ambiente_tween.kill()
	_ambiente_tween = create_tween().set_parallel(true)
	if is_instance_valid(_ambiente_player_a) and _ambiente_player_a.playing:
		_ambiente_tween.tween_property(_ambiente_player_a, "volume_db", -80.0, fade_out)
	if is_instance_valid(_ambiente_player_b) and _ambiente_player_b.playing:
		_ambiente_tween.tween_property(_ambiente_player_b, "volume_db", -80.0, fade_out)

func _transicionar_ambiente(clave: String, target_db: float, duracion: float) -> void:
	if not _audio_disponible:
		return
	if clave == _ambiente_actual_clave:
		return
	var stream := obtener_stream(clave, true)
	if stream == null:
		return
	_ambiente_actual_clave = clave

	var entrante := _ambiente_player_b if _ambiente_usando_a else _ambiente_player_a
	var saliente := _ambiente_player_a if _ambiente_usando_a else _ambiente_player_b
	_ambiente_usando_a = not _ambiente_usando_a

	entrante.stream = stream
	entrante.volume_db = -60.0
	entrante.play()

	if is_instance_valid(_ambiente_tween):
		_ambiente_tween.kill()
	_ambiente_tween = create_tween().set_parallel(true)
	_ambiente_tween.tween_property(entrante, "volume_db", target_db, duracion)
	if is_instance_valid(saliente) and saliente.playing:
		_ambiente_tween.tween_property(saliente, "volume_db", -60.0, duracion)
		_ambiente_tween.chain().tween_callback(func():
			if is_instance_valid(saliente) and saliente != ( _ambiente_player_a if not _ambiente_usando_a else _ambiente_player_b ):
				saliente.stop()
		)

# ─────────────────────────────────────────────────────────────────────────────
# AUTO-HOOK GLOBAL DE UI (BOTONES Y SLIDERS COZY)
# ─────────────────────────────────────────────────────────────────────────────

func _conectar_ui_existente(nodo: Node) -> void:
	if not is_instance_valid(nodo):
		return
	_on_nodo_agregado_ui(nodo)
	for hijo in nodo.get_children():
		_conectar_ui_existente(hijo)

func _debe_ignorar_control_ui(ctrl: Node) -> bool:
	if ctrl.has_meta("sin_sfx_ui") and bool(ctrl.get_meta("sin_sfx_ui")):
		return true
	var nombre := ctrl.name.to_lower()
	# Permitir botones de pausa/foto/menú aunque estén dentro de controles táctiles
	var es_boton_sistema := ("pausa" in nombre or "menu" in nombre or "foto" in nombre or "opcion" in nombre)
	if es_boton_sistema:
		return false
	var actual := ctrl.get_parent()
	while actual != null:
		if actual.has_meta("sin_sfx_ui") and bool(actual.get_meta("sin_sfx_ui")):
			return true
		var sc: Script = actual.get_script()
		if sc != null and sc.resource_path.ends_with("controles_tactiles.gd"):
			return true
		actual = actual.get_parent()
	return false

func _on_nodo_agregado_ui(nodo: Node) -> void:
	if not _audio_disponible:
		return
	if nodo is BaseButton:
		var btn := nodo as BaseButton
		if btn.has_meta("_limbo_sfx_hooked"):
			return
		if _debe_ignorar_control_ui(btn):
			return
		btn.set_meta("_limbo_sfx_hooked", true)
		btn.mouse_entered.connect(func():
			if is_instance_valid(btn) and not btn.disabled:
				if Time.get_ticks_msec() - _ultimo_click_ui_ms >= 120:
					reproducir_ui("ui_hover", -12.0)
		)
		if btn is CheckButton or btn is CheckBox:
			btn.toggled.connect(func(on: bool):
				_ultimo_click_ui_ms = Time.get_ticks_msec()
				reproducir_ui("ui_toggle_on" if on else "ui_toggle_off", -7.5)
			)
		else:
			btn.pressed.connect(func():
				if is_instance_valid(btn):
					_ultimo_click_ui_ms = Time.get_ticks_msec()
					reproducir_ui(_clasificar_sonido_boton(btn), -7.5)
			)
	elif nodo is Slider:
		var sl := nodo as Slider
		if sl.has_meta("_limbo_sfx_hooked"):
			return
		if _debe_ignorar_control_ui(sl):
			return
		sl.set_meta("_limbo_sfx_hooked", true)
		sl.value_changed.connect(func(_v: float):
			var ahora := Time.get_ticks_msec()
			if ahora - _ultimo_tick_slider_ms >= 85:
				_ultimo_tick_slider_ms = ahora
				reproducir_ui("ui_slider", -11.0)
		)

func _clasificar_sonido_boton(btn: BaseButton) -> String:
	var txt := ""
	if btn is Button:
		txt = (btn as Button).text.to_lower()
	var key := (btn.name + " " + txt).to_lower()
	if "volver" in key or "salir" in key or "cerrar" in key or "cancel" in key or "atras" in key:
		return "ui_volver"
	if "jugar" in key or "siguiente" in key or "aceptar" in key or "confirmar" in key or "iniciar" in key or "crear" in key:
		return "ui_confirmar"
	return "ui_click"
