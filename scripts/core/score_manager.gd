extends Node

# Autoload singleton to manage player scores, level timers, and level metrics.
var score: int = 0
var score_vivo: int = 0
var score_fantasma: int = 0

var total_monedas_vivo: int = 0
var total_monedas_fantasma: int = 0

var tiempo_transcurrido: float = 0.0
var tiempo_objetivo: float = 120.0
var cronometro_activo: bool = false

signal score_changed(new_score: int)
signal score_vivo_changed(new_score: int)
signal score_fantasma_changed(new_score: int)
signal tiempo_actualizado(tiempo: float)
signal nivel_iniciado()

const STATS_PROFILE_PATH := "user://estadisticas_perfil.json"
var stats_perfil: Dictionary = {}

enum TipoScore { GLOBAL, VIVO, FANTASMA }

func _ready() -> void:
	cargar_estadisticas_perfil()

func _stats_por_defecto() -> Dictionary:
	return {
		"partidas_completadas": 0,
		"partidas_multi": 0,
		"esencias_vida_totales": 0,
		"fragmentos_espectrales_totales": 0,
		"tiempo_jugado_seg": 0.0,
		"rangos_s": 0,
		"niveles_completados": {},
	}

func cargar_estadisticas_perfil() -> void:
	stats_perfil = _stats_por_defecto()
	if not FileAccess.file_exists(STATS_PROFILE_PATH):
		return
	var f := FileAccess.open(STATS_PROFILE_PATH, FileAccess.READ)
	if not f:
		return
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) == OK and typeof(json.data) == TYPE_DICTIONARY:
		var data: Dictionary = json.data
		for k in stats_perfil.keys():
			if data.has(k):
				stats_perfil[k] = data[k]

func guardar_estadisticas_perfil() -> void:
	var f := FileAccess.open(STATS_PROFILE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(stats_perfil, "\t"))
		f.close()

func _valor_rango(rango: String) -> int:
	match rango.to_upper():
		"S": return 4
		"A": return 3
		"B": return 2
		"C": return 1
		_: return 0

func registrar_nivel_completado(ruta_nivel: String, rango: String, tiempo: float, monedas_vivo: int, monedas_fantasma: int, es_multi: bool) -> void:
	if stats_perfil.is_empty():
		cargar_estadisticas_perfil()
	stats_perfil["partidas_completadas"] = int(stats_perfil.get("partidas_completadas", 0)) + 1
	if es_multi:
		stats_perfil["partidas_multi"] = int(stats_perfil.get("partidas_multi", 0)) + 1
	stats_perfil["esencias_vida_totales"] = int(stats_perfil.get("esencias_vida_totales", 0)) + maxi(0, monedas_vivo)
	stats_perfil["fragmentos_espectrales_totales"] = int(stats_perfil.get("fragmentos_espectrales_totales", 0)) + maxi(0, monedas_fantasma)
	stats_perfil["tiempo_jugado_seg"] = float(stats_perfil.get("tiempo_jugado_seg", 0.0)) + maxf(0.0, tiempo)
	if rango.to_upper() == "S":
		stats_perfil["rangos_s"] = int(stats_perfil.get("rangos_s", 0)) + 1

	var clave := ruta_nivel.strip_edges()
	if not clave.is_empty():
		var niveles: Dictionary = stats_perfil.get("niveles_completados", {})
		var prev: Dictionary = niveles.get(clave, {}) if typeof(niveles.get(clave, null)) == TYPE_DICTIONARY else {}
		var mejor_rango := str(prev.get("mejor_rango", ""))
		if _valor_rango(rango) > _valor_rango(mejor_rango):
			mejor_rango = rango.to_upper()
		var mejor_tiempo: float = float(prev.get("mejor_tiempo", 0.0))
		if mejor_tiempo <= 0.0 or (tiempo > 0.0 and tiempo < mejor_tiempo):
			mejor_tiempo = tiempo
		niveles[clave] = {
			"mejor_rango": mejor_rango,
			"mejor_tiempo": mejor_tiempo,
			"veces": int(prev.get("veces", 0)) + 1,
		}
		stats_perfil["niveles_completados"] = niveles

	guardar_estadisticas_perfil()

func obtener_resumen_perfil() -> Dictionary:
	if stats_perfil.is_empty():
		cargar_estadisticas_perfil()
	var niveles: Dictionary = stats_perfil.get("niveles_completados", {})
	return {
		"niveles_unicos": niveles.size(),
		"partidas_completadas": int(stats_perfil.get("partidas_completadas", 0)),
		"partidas_multi": int(stats_perfil.get("partidas_multi", 0)),
		"rangos_s": int(stats_perfil.get("rangos_s", 0)),
		"esencias_vida_totales": int(stats_perfil.get("esencias_vida_totales", 0)),
		"fragmentos_espectrales_totales": int(stats_perfil.get("fragmentos_espectrales_totales", 0)),
		"tiempo_jugado_seg": float(stats_perfil.get("tiempo_jugado_seg", 0.0)),
	}

func _process(delta: float) -> void:
	if cronometro_activo:
		tiempo_transcurrido += delta
		tiempo_actualizado.emit(tiempo_transcurrido)

func iniciar_nivel(tiempo_target: float, monedas_vivo: int, monedas_fantasma: int) -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		if multiplayer.is_server():
			rpc("rpc_iniciar_nivel", tiempo_target, monedas_vivo, monedas_fantasma)
		elif not cronometro_activo:
			rpc_iniciar_nivel(tiempo_target, monedas_vivo, monedas_fantasma)
	else:
		rpc_iniciar_nivel(tiempo_target, monedas_vivo, monedas_fantasma)

@rpc("any_peer", "call_local", "reliable")
func rpc_iniciar_nivel(tiempo_target: float, monedas_vivo: int, monedas_fantasma: int) -> void:
	score = 0
	score_vivo = 0
	score_fantasma = 0
	total_monedas_vivo = monedas_vivo
	total_monedas_fantasma = monedas_fantasma
	tiempo_transcurrido = 0.0
	tiempo_objetivo = tiempo_target
	cronometro_activo = true
	
	score_vivo_changed.emit(score_vivo)
	score_fantasma_changed.emit(score_fantasma)
	score_changed.emit(score)
	tiempo_actualizado.emit(tiempo_transcurrido)
	nivel_iniciado.emit()
	print("[ScoreManager] Nivel iniciado. Tiempo Objetivo: %.1fs | Monedas Vivo: %d | Monedas Fantasma: %d" % [tiempo_target, monedas_vivo, monedas_fantasma])

func detener_cronometro() -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		rpc("rpc_detener_cronometro", tiempo_transcurrido)
	else:
		rpc_detener_cronometro(tiempo_transcurrido)

@rpc("any_peer", "call_local", "reliable")
func rpc_detener_cronometro(final_time: float) -> void:
	cronometro_activo = false
	tiempo_transcurrido = final_time
	tiempo_actualizado.emit(tiempo_transcurrido)
	print("[ScoreManager] Cronómetro detenido. Tiempo final: %.2fs" % tiempo_transcurrido)

# --- Métodos de puntuación unificados ---

## Método público: añade puntuación del tipo especificado
func add_score(value: int = 1, tipo: TipoScore = TipoScore.GLOBAL) -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		rpc("_rpc_add_score", value, tipo)
	else:
		_rpc_add_score(value, tipo)

## Métodos de conveniencia para compatibilidad hacia atrás
func add_score_vivo(value: int = 1) -> void:
	add_score(value, TipoScore.VIVO)

func add_score_fantasma(value: int = 1) -> void:
	add_score(value, TipoScore.FANTASMA)

@rpc("any_peer", "call_local", "reliable")
func _rpc_add_score(value: int, tipo: int) -> void:
	# Siempre actualizar el score global
	score += value
	score_changed.emit(score)
	
	match tipo:
		TipoScore.VIVO:
			score_vivo += value
			score_vivo_changed.emit(score_vivo)
			print("[ScoreManager] Score Vivo updated: ", score_vivo)
		TipoScore.FANTASMA:
			score_fantasma += value
			score_fantasma_changed.emit(score_fantasma)
			print("[ScoreManager] Score Fantasma updated: ", score_fantasma)
		_:
			print("[ScoreManager] Global Score updated: ", score)
