extends Node

## ==============================================================================
## GRAPHICS CONFIG MANAGER (PROYECTO LIMBO)
## Gestor global de perfiles gráficos, escalado FSR 1.0, tasa de refresco (>60Hz),
## sombras, MSAA, glow, densidad de pasto, distancia de dibujado y partículas.
## Persiste en user://opciones.cfg (sección "graficos" + compatibilidad "video").
## ==============================================================================

signal configuracion_grafica_cambiada()
signal calidad_pasto_cambiada(factor: float)
signal distancia_dibujado_cambiada(factor: float)
signal calidad_particulas_cambiada(factor: float)

enum Perfil {
	BAJO = 0,
	MEDIO = 1,
	ALTO = 2,
	ULTRA = 3,
	PERSONALIZADO = 4
}

const CONFIG_PATH: String = "user://opciones.cfg"
const SECTION_GRAFICOS: String = "graficos"
const SECTION_VIDEO: String = "video"
const ENTORNO_FANTASMA_PATH: String = "res://assets/materiales/entorno/entorno_fantasma.tres"

const OPCIONES_ESCALA_MOVIL: Array[float] = [0.5, 0.65, 0.75, 0.85, 1.0]
const OPCIONES_ESCALA_PC: Array[float] = [0.5, 0.65, 0.75, 0.85, 1.0, 1.25, 1.5, 2.0]
const OPCIONES_FPS: Array[int] = [30, 60, 90, 120, 0]

const FACTORES_PASTO: Array[float] = [0.35, 0.65, 1.0]
const FACTORES_DISTANCIA: Array[float] = [0.65, 0.85, 1.0]
const FACTORES_PARTICULAS: Array[float] = [0.45, 0.70, 1.0]

var perfil: int = Perfil.ALTO
var escala_render: float = 1.0
var limite_fps: int = 60
var sombras: int = 2         # 0=Desactivadas, 1=Bajas, 2=Medias, 3=Altas
var msaa: int = 0            # 0=Off, 1=2x, 2=4x
var glow_activo: bool = true
var densidad_pasto: int = 2  # 0=Baja, 1=Media, 2=Alta
var distancia_dibujado: int = 2 # 0=Corta, 1=Media, 2=Alta
var calidad_particulas: int = 2 # 0=Bajas, 1=Medias, 2=Altas
var vidrio_blur: bool = true
var vsync: bool = true

var _cargando: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cargar_config()
	if not Engine.is_editor_hint() and get_tree():
		if not get_tree().node_added.is_connected(_on_node_added):
			get_tree().node_added.connect(_on_node_added)
		aplicar_todo()

func es_entorno_movil() -> bool:
	return OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]

func detectar_fps_nativo_recomendado() -> int:
	if DisplayServer.get_name() == "headless":
		return 60
	var hz: float = DisplayServer.screen_get_refresh_rate()
	if hz >= 110.0:
		return 120
	if hz >= 85.0:
		return 90
	return 60

func obtener_ram_total_mb() -> int:
	if OS.get_name() == "Android" and Engine.has_singleton("LimboGallery"):
		var ram_android: int = int(Engine.get_singleton("LimboGallery").getTotalRamMb())
		if ram_android > 0:
			return ram_android
	var mem_info: Dictionary = OS.get_memory_info()
	if mem_info.has("physical"):
		var physical_bytes: int = int(mem_info.get("physical", 0))
		if physical_bytes > 0:
			return int(physical_bytes / (1024 * 1024))
	return 0

static func _contiene_alguno(texto: String, patrones: Array[String]) -> bool:
	for p in patrones:
		if texto.contains(p):
			return true
	return false

static func _fps_desde_hz(refresh_hz: float, maximo_permitido: int = 120) -> int:
	var fps: int = 60
	if refresh_hz >= 110.0:
		fps = 120
	elif refresh_hz >= 85.0:
		fps = 90
	return mini(fps, maximo_permitido)

static func evaluar_perfil_por_hardware(es_movil: bool, gpu_name: String, cpu_cores: int, ram_mb: int, refresh_hz: float) -> Dictionary:
	var gpu_low: String = gpu_name.strip_edges().to_lower()
	var perfil_rec: int = Perfil.MEDIO
	var razon: String = ""

	var es_software_renderer: bool = _contiene_alguno(gpu_low, [
		"llvmpipe", "swiftshader", "basic render", "gdi generic", "softpipe", "lavapipe"
	])

	if es_movil:
		var es_gpu_baja_movil: bool = _contiene_alguno(gpu_low, [
			"powervr ge8", "powervr rogue ge", "img ", "mali-t", "mali-g31", "mali-g51",
			"adreno (tm) 3", "adreno (tm) 4", "adreno 3", "adreno 4",
			"adreno (tm) 50", "adreno 50", "adreno (tm) 51", "adreno 51",
			"vivante", "videocore"
		])
		var es_gpu_ultra_movil: bool = _contiene_alguno(gpu_low, [
			"adreno (tm) 73", "adreno 73", "adreno (tm) 74", "adreno 74",
			"adreno (tm) 75", "adreno 75", "adreno (tm) 8", "adreno 8", "adreno (tm) 660", "adreno 660",
			"immortalis-g715", "immortalis-g720", "immortalis-g925", "immortalis",
			"mali-g715", "mali-g720", "xclipse 9",
			"apple a15", "apple a16", "apple a17", "apple a18", "apple m"
		])
		var es_gpu_alta_movil: bool = _contiene_alguno(gpu_low, [
			"adreno (tm) 64", "adreno 64", "adreno (tm) 65", "adreno 65",
			"adreno (tm) 71", "adreno 71", "adreno (tm) 72", "adreno 72",
			"mali-g77", "mali-g78", "mali-g610", "mali-g615", "mali-g710",
			"apple a13", "apple a14"
		])

		if es_software_renderer or es_gpu_baja_movil or (ram_mb > 0 and ram_mb < 3500) or (cpu_cores > 0 and cpu_cores <= 4):
			perfil_rec = Perfil.BAJO
			razon = "Dispositivo móvil optimizado para máximo rendimiento y batería"
		elif es_gpu_ultra_movil and (ram_mb == 0 or ram_mb >= 7500):
			perfil_rec = Perfil.ULTRA
			razon = "GPU móvil insignia y memoria amplia detectadas"
		elif es_gpu_alta_movil or (ram_mb >= 6000 and not es_gpu_baja_movil):
			perfil_rec = Perfil.ALTO
			razon = "Hardware móvil de gama alta detectado"
		else:
			perfil_rec = Perfil.MEDIO
			razon = "Balance ideal entre fluidez y calidad visual móvil"
	else:
		var es_gpu_ultra_pc: bool = _contiene_alguno(gpu_low, [
			"rtx", "rx 6", "rx 7", "rx 8", "rx 9", "gtx 16", "gtx 107", "gtx 108",
			"arc a7", "arc b5", "apple m", "radeon 780m", "radeon 880m", "radeon 890m"
		])
		var es_gpu_alta_pc: bool = _contiene_alguno(gpu_low, [
			"gtx", "radeon rx", "geforce", "quadro", "iris xe", "680m", "660m", "vega 8", "vega 10", "vega 11"
		])
		var es_gpu_media_pc: bool = _contiene_alguno(gpu_low, [
			"intel", "uhd", "hd graphics", "vega", "radeon"
		])

		if es_software_renderer or (ram_mb > 0 and ram_mb < 4096) or (cpu_cores > 0 and cpu_cores <= 2):
			perfil_rec = Perfil.BAJO
			razon = "Hardware básico detectado; priorizando fluidez"
		elif es_gpu_ultra_pc and (ram_mb == 0 or ram_mb >= 8000):
			perfil_rec = Perfil.ULTRA
			razon = "GPU dedicada moderna detectada"
		elif es_gpu_alta_pc:
			perfil_rec = Perfil.ALTO
			razon = "GPU de escritorio de buen rendimiento detectada"
		elif es_gpu_media_pc:
			perfil_rec = Perfil.MEDIO
			razon = "Gráficos integrados detectados; calidad equilibrada"
		else:
			perfil_rec = Perfil.ALTO if ram_mb >= 8192 else Perfil.MEDIO
			razon = "Configuración equilibrada recomendada para tu equipo"

	var max_fps_movil: int = 60 if (es_movil and perfil_rec <= Perfil.MEDIO) else 120
	var fps_rec: int = _fps_desde_hz(refresh_hz, max_fps_movil)
	return {
		"perfil": perfil_rec,
		"fps": fps_rec,
		"gpu": gpu_name if not gpu_name.is_empty() else "GPU Estándar",
		"ram_mb": ram_mb,
		"cpu_cores": cpu_cores,
		"refresh_hz": refresh_hz,
		"razon": razon
	}

func detectar_perfil_recomendado_dispositivo() -> Dictionary:
	var es_movil: bool = es_entorno_movil()
	var gpu_name: String = ""
	var refresh_hz: float = 60.0
	if DisplayServer.get_name() != "headless":
		gpu_name = RenderingServer.get_video_adapter_name()
		var hz: float = DisplayServer.screen_get_refresh_rate()
		if hz > 0.0:
			refresh_hz = hz
	var cpu_cores: int = OS.get_processor_count()
	var ram_mb: int = obtener_ram_total_mb()
	return evaluar_perfil_por_hardware(es_movil, gpu_name, cpu_cores, ram_mb, refresh_hz)

func aplicar_perfil_recomendado_dispositivo(guardar: bool = true) -> Dictionary:
	var info: Dictionary = detectar_perfil_recomendado_dispositivo()
	_aplicar_valores_perfil(int(info.get("perfil", Perfil.MEDIO)))
	limite_fps = int(info.get("fps", 60))
	vsync = true
	if guardar:
		guardar_config()
	aplicar_todo()
	_emitir_senales_completas()
	return info

func cargar_config() -> void:
	_cargando = true
	var es_movil: bool = es_entorno_movil()
	var rec: Dictionary = detectar_perfil_recomendado_dispositivo()
	var perfil_defecto: int = int(rec.get("perfil", Perfil.ALTO if es_movil else Perfil.ULTRA))
	var fps_defecto: int = int(rec.get("fps", detectar_fps_nativo_recomendado()))

	var cfg := ConfigFile.new()
	var err: int = cfg.load(CONFIG_PATH)
	if err == OK and cfg.has_section(SECTION_GRAFICOS):
		perfil = clampi(int(cfg.get_value(SECTION_GRAFICOS, "perfil", perfil_defecto)), 0, Perfil.PERSONALIZADO)
		escala_render = clampf(float(cfg.get_value(SECTION_GRAFICOS, "escala_render", 1.0)), 0.5, 2.0)
		limite_fps = int(cfg.get_value(SECTION_GRAFICOS, "limite_fps", fps_defecto))
		sombras = clampi(int(cfg.get_value(SECTION_GRAFICOS, "sombras", 2 if es_movil else 3)), 0, 3)
		msaa = clampi(int(cfg.get_value(SECTION_GRAFICOS, "msaa", 0 if es_movil else 1)), 0, 2)
		glow_activo = bool(cfg.get_value(SECTION_GRAFICOS, "glow_activo", true))
		densidad_pasto = clampi(int(cfg.get_value(SECTION_GRAFICOS, "densidad_pasto", 2)), 0, 2)
		distancia_dibujado = clampi(int(cfg.get_value(SECTION_GRAFICOS, "distancia_dibujado", 2)), 0, 2)
		calidad_particulas = clampi(int(cfg.get_value(SECTION_GRAFICOS, "calidad_particulas", 2)), 0, 2)
		vidrio_blur = bool(cfg.get_value(SECTION_GRAFICOS, "vidrio_blur", true))
		vsync = bool(cfg.get_value(SECTION_GRAFICOS, "vsync", true))
	else:
		_aplicar_valores_perfil(perfil_defecto)
		limite_fps = fps_defecto
		vsync = true
		if err == OK and cfg.has_section(SECTION_VIDEO):
			if cfg.has_section_key(SECTION_VIDEO, "escala_render"):
				escala_render = clampf(float(cfg.get_value(SECTION_VIDEO, "escala_render", 1.0)), 0.5, 2.0)
			if cfg.has_section_key(SECTION_VIDEO, "limite_fps"):
				limite_fps = int(cfg.get_value(SECTION_VIDEO, "limite_fps", fps_defecto))
		guardar_config()

	if es_movil and escala_render > 1.0:
		escala_render = 1.0
	_cargando = false

func guardar_config() -> void:
	var cfg := ConfigFile.new()
	var _err := cfg.load(CONFIG_PATH)
	cfg.set_value(SECTION_GRAFICOS, "perfil", perfil)
	cfg.set_value(SECTION_GRAFICOS, "escala_render", escala_render)
	cfg.set_value(SECTION_GRAFICOS, "limite_fps", limite_fps)
	cfg.set_value(SECTION_GRAFICOS, "sombras", sombras)
	cfg.set_value(SECTION_GRAFICOS, "msaa", msaa)
	cfg.set_value(SECTION_GRAFICOS, "glow_activo", glow_activo)
	cfg.set_value(SECTION_GRAFICOS, "densidad_pasto", densidad_pasto)
	cfg.set_value(SECTION_GRAFICOS, "distancia_dibujado", distancia_dibujado)
	cfg.set_value(SECTION_GRAFICOS, "calidad_particulas", calidad_particulas)
	cfg.set_value(SECTION_GRAFICOS, "vidrio_blur", vidrio_blur)
	cfg.set_value(SECTION_GRAFICOS, "vsync", vsync)

	cfg.set_value(SECTION_VIDEO, "escala_render", escala_render)
	cfg.set_value(SECTION_VIDEO, "limite_fps", limite_fps)
	cfg.save(CONFIG_PATH)

func _aplicar_valores_perfil(p: int) -> void:
	perfil = p
	match p:
		Perfil.BAJO:
			escala_render = 0.65
			sombras = 0
			msaa = 0
			glow_activo = false
			densidad_pasto = 0
			distancia_dibujado = 0
			calidad_particulas = 0
			vidrio_blur = false
		Perfil.MEDIO:
			escala_render = 0.85
			sombras = 1
			msaa = 0
			glow_activo = true
			densidad_pasto = 1
			distancia_dibujado = 1
			calidad_particulas = 1
			vidrio_blur = true
		Perfil.ALTO:
			escala_render = 1.0
			sombras = 2
			msaa = 0
			glow_activo = true
			densidad_pasto = 2
			distancia_dibujado = 2
			calidad_particulas = 2
			vidrio_blur = true
		Perfil.ULTRA:
			escala_render = 1.0
			sombras = 3
			msaa = 1
			glow_activo = true
			densidad_pasto = 2
			distancia_dibujado = 2
			calidad_particulas = 2
			vidrio_blur = true

func establecer_perfil(p: int) -> void:
	var p_clamped: int = clampi(p, 0, Perfil.PERSONALIZADO)
	if p_clamped != Perfil.PERSONALIZADO:
		_aplicar_valores_perfil(p_clamped)
	else:
		perfil = Perfil.PERSONALIZADO
	guardar_config()
	aplicar_todo()
	_emitir_senales_completas()

func alternar_perfil() -> int:
	var siguiente: int = (perfil + 1) % 4
	if perfil == Perfil.PERSONALIZADO:
		siguiente = Perfil.BAJO
	establecer_perfil(siguiente)
	return perfil

func establecer_escala_render(valor: float, marcar_personalizado: bool = true) -> void:
	var v: float = clampf(valor, 0.5, 2.0)
	if es_entorno_movil() and v > 1.0:
		v = 1.0
	escala_render = v
	if marcar_personalizado and not _cargando:
		perfil = Perfil.PERSONALIZADO
	guardar_config()
	_aplicar_viewport()
	configuracion_grafica_cambiada.emit()

func alternar_escala_render() -> float:
	var lista: Array[float] = OPCIONES_ESCALA_MOVIL if es_entorno_movil() else OPCIONES_ESCALA_PC
	var idx: int = -1
	for i in range(lista.size()):
		if is_equal_approx(lista[i], escala_render):
			idx = i
			break
	if idx == -1:
		idx = lista.size() - 1
	idx = (idx + 1) % lista.size()
	establecer_escala_render(lista[idx])
	return escala_render

func establecer_limite_fps(fps: int) -> void:
	limite_fps = fps
	guardar_config()
	_aplicar_fps_y_vsync()
	configuracion_grafica_cambiada.emit()

func alternar_limite_fps() -> int:
	var idx: int = OPCIONES_FPS.find(limite_fps)
	if idx == -1:
		idx = 1
	idx = (idx + 1) % OPCIONES_FPS.size()
	establecer_limite_fps(OPCIONES_FPS[idx])
	return limite_fps

func establecer_sombras(nivel: int) -> void:
	sombras = clampi(nivel, 0, 3)
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	_aplicar_sombras_globales()
	if get_tree() and is_instance_valid(get_tree().current_scene):
		_aplicar_sombras_en_rama(get_tree().current_scene)
	configuracion_grafica_cambiada.emit()

func alternar_sombras() -> int:
	establecer_sombras((sombras + 1) % 4)
	return sombras

func establecer_msaa(nivel: int) -> void:
	msaa = clampi(nivel, 0, 2)
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	_aplicar_viewport()
	configuracion_grafica_cambiada.emit()

func alternar_msaa() -> int:
	establecer_msaa((msaa + 1) % 3)
	return msaa

func establecer_glow(activo: bool) -> void:
	glow_activo = activo
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	_aplicar_glow_en_escena()
	configuracion_grafica_cambiada.emit()

func alternar_glow() -> bool:
	establecer_glow(not glow_activo)
	return glow_activo

func establecer_densidad_pasto(nivel: int) -> void:
	densidad_pasto = clampi(nivel, 0, 2)
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	calidad_pasto_cambiada.emit(obtener_factor_densidad_pasto())
	configuracion_grafica_cambiada.emit()

func alternar_densidad_pasto() -> int:
	establecer_densidad_pasto((densidad_pasto + 1) % 3)
	return densidad_pasto

func establecer_distancia_dibujado(nivel: int) -> void:
	distancia_dibujado = clampi(nivel, 0, 2)
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	if get_tree() and is_instance_valid(get_tree().current_scene):
		_aplicar_distancias_en_rama(get_tree().current_scene)
	distancia_dibujado_cambiada.emit(obtener_factor_distancia())
	configuracion_grafica_cambiada.emit()

func alternar_distancia_dibujado() -> int:
	establecer_distancia_dibujado((distancia_dibujado + 1) % 3)
	return distancia_dibujado

func establecer_calidad_particulas(nivel: int) -> void:
	calidad_particulas = clampi(nivel, 0, 2)
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	if get_tree() and is_instance_valid(get_tree().current_scene):
		_aplicar_particulas_en_rama(get_tree().current_scene)
	calidad_particulas_cambiada.emit(obtener_factor_particulas())
	configuracion_grafica_cambiada.emit()

func alternar_calidad_particulas() -> int:
	establecer_calidad_particulas((calidad_particulas + 1) % 3)
	return calidad_particulas

func establecer_vidrio_blur(activo: bool) -> void:
	vidrio_blur = activo
	perfil = Perfil.PERSONALIZADO
	guardar_config()
	configuracion_grafica_cambiada.emit()

func alternar_vidrio_blur() -> bool:
	establecer_vidrio_blur(not vidrio_blur)
	return vidrio_blur

func establecer_vsync(activo: bool) -> void:
	vsync = activo
	guardar_config()
	_aplicar_fps_y_vsync()
	configuracion_grafica_cambiada.emit()

func alternar_vsync() -> bool:
	establecer_vsync(not vsync)
	return vsync

# --- Getters de factores ---

func obtener_factor_densidad_pasto() -> float:
	return FACTORES_PASTO[clampi(densidad_pasto, 0, 2)]

func obtener_factor_distancia() -> float:
	return FACTORES_DISTANCIA[clampi(distancia_dibujado, 0, 2)]

func obtener_factor_particulas() -> float:
	return FACTORES_PARTICULAS[clampi(calidad_particulas, 0, 2)]

func esta_vidrio_blur_activo() -> bool:
	return vidrio_blur

# --- Aplicación al motor y escena ---

func aplicar_todo() -> void:
	_aplicar_fps_y_vsync()
	_aplicar_viewport()
	_aplicar_sombras_globales()
	_aplicar_glow_en_escena()
	if get_tree() and is_instance_valid(get_tree().current_scene):
		aplicar_a_escena(get_tree().current_scene)

func _aplicar_fps_y_vsync() -> void:
	Engine.max_fps = limite_fps
	if DisplayServer.get_name() != "headless":
		var modo_vsync: int = DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(modo_vsync)

func _aplicar_viewport() -> void:
	if not is_inside_tree():
		return
	var vps: Array[Viewport] = []
	var vp: Viewport = get_viewport()
	if is_instance_valid(vp):
		vps.append(vp)
	var tree: SceneTree = get_tree()
	if tree and is_instance_valid(tree.root) and not vps.has(tree.root):
		vps.append(tree.root)

	var metodo_render: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile"))
	var modo_scaling: int = Viewport.SCALING_3D_MODE_FSR if (escala_render < 0.99 and metodo_render == "forward_plus") else Viewport.SCALING_3D_MODE_BILINEAR
	var modo_msaa: int = Viewport.MSAA_DISABLED
	if msaa == 1:
		modo_msaa = Viewport.MSAA_2X
	elif msaa == 2:
		modo_msaa = Viewport.MSAA_4X

	for v in vps:
		v.scaling_3d_mode = modo_scaling
		v.scaling_3d_scale = escala_render
		v.msaa_3d = modo_msaa

func _aplicar_sombras_globales() -> void:
	var atlas_size: int = 2048
	var filtro: int = RenderingServer.SHADOW_QUALITY_SOFT_LOW
	match sombras:
		0:
			atlas_size = 512
			filtro = RenderingServer.SHADOW_QUALITY_HARD
		1:
			atlas_size = 1024
			filtro = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
		2:
			atlas_size = 2048
			filtro = RenderingServer.SHADOW_QUALITY_SOFT_LOW
		3:
			atlas_size = 2048
			filtro = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM

	RenderingServer.directional_shadow_atlas_set_size(atlas_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(filtro)

func aplicar_a_luz_direccional(luz: DirectionalLight3D) -> void:
	if not is_instance_valid(luz):
		return
	var es_movil: bool = es_entorno_movil()
	match sombras:
		0:
			luz.shadow_enabled = false
		1:
			luz.shadow_enabled = true
			luz.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			luz.directional_shadow_blend_splits = false
			luz.directional_shadow_max_distance = 36.0
			luz.directional_shadow_fade_start = 0.65
			luz.directional_shadow_pancake_size = 20.0
			luz.shadow_bias = 0.12
			luz.shadow_normal_bias = 2.4
		2:
			luz.shadow_enabled = true
			luz.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			luz.directional_shadow_blend_splits = true
			luz.directional_shadow_split_1 = 0.25
			luz.directional_shadow_max_distance = 56.0
			luz.directional_shadow_fade_start = 0.72
			luz.directional_shadow_pancake_size = 22.0
			luz.shadow_bias = 0.09
			luz.shadow_normal_bias = 2.2
		3:
			luz.shadow_enabled = true
			if es_movil:
				luz.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				luz.directional_shadow_blend_splits = true
				luz.directional_shadow_split_1 = 0.25
				luz.directional_shadow_max_distance = 68.0
				luz.directional_shadow_fade_start = 0.72
				luz.directional_shadow_pancake_size = 24.0
				luz.shadow_bias = 0.10
				luz.shadow_normal_bias = 2.2
			else:
				luz.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				luz.directional_shadow_blend_splits = true
				luz.directional_shadow_split_1 = 0.18
				luz.directional_shadow_split_2 = 0.38
				luz.directional_shadow_split_3 = 0.65
				luz.directional_shadow_max_distance = 80.0
				luz.directional_shadow_fade_start = 0.75
				luz.directional_shadow_pancake_size = 24.0
				luz.shadow_bias = 0.08
				luz.shadow_normal_bias = 2.0

func _aplicar_glow_en_entorno(env: Environment) -> void:
	if not is_instance_valid(env):
		return
	if not env.has_meta("glow_enabled_base"):
		env.set_meta("glow_enabled_base", env.glow_enabled)
	var base_glow: bool = bool(env.get_meta("glow_enabled_base"))
	env.glow_enabled = glow_activo and base_glow

func _aplicar_glow_en_escena() -> void:
	if ResourceLoader.exists(ENTORNO_FANTASMA_PATH):
		var env_fant := ResourceLoader.load(ENTORNO_FANTASMA_PATH) as Environment
		if is_instance_valid(env_fant):
			_aplicar_glow_en_entorno(env_fant)
	if get_tree() and is_instance_valid(get_tree().current_scene):
		_aplicar_glow_en_rama(get_tree().current_scene)

func _aplicar_glow_en_rama(nodo: Node) -> void:
	if nodo is WorldEnvironment:
		var we := nodo as WorldEnvironment
		_aplicar_glow_en_entorno(we.environment)
		if "entorno_vivo" in we and we.entorno_vivo is Environment:
			_aplicar_glow_en_entorno(we.entorno_vivo)
	elif nodo is Camera3D:
		var cam := nodo as Camera3D
		if is_instance_valid(cam.environment):
			_aplicar_glow_en_entorno(cam.environment)
	for hijo in nodo.get_children():
		_aplicar_glow_en_rama(hijo)

func _aplicar_sombras_en_rama(nodo: Node) -> void:
	if nodo is DirectionalLight3D:
		aplicar_a_luz_direccional(nodo as DirectionalLight3D)
	for hijo in nodo.get_children():
		_aplicar_sombras_en_rama(hijo)

func _aplicar_distancias_en_rama(nodo: Node) -> void:
	var factor: float = obtener_factor_distancia()
	if nodo is GeometryInstance3D and not (nodo is GeneradorPasto) and not nodo.name.begins_with("PastoChunk_"):
		var gi := nodo as GeometryInstance3D
		if gi.has_meta("vis_end_base"):
			var base_end: float = float(gi.get_meta("vis_end_base"))
			if base_end > 0.0:
				var factor_final: float = factor
				if gi is CPUParticles3D:
					factor_final *= lerpf(0.65, 1.0, obtener_factor_particulas())
				gi.visibility_range_end = base_end * factor_final
	for hijo in nodo.get_children():
		_aplicar_distancias_en_rama(hijo)

func aplicar_a_particulas(part: Node) -> void:
	if part is GPUParticles3D:
		var gp := part as GPUParticles3D
		gp.amount_ratio = clampf(obtener_factor_particulas(), 0.25, 1.0)
		return
	if part is CPUParticles3D:
		var cp := part as CPUParticles3D
		if not cp.one_shot:
			if not cp.has_meta("fixed_fps_base"):
				cp.set_meta("fixed_fps_base", cp.fixed_fps)
			var base_fps: int = int(cp.get_meta("fixed_fps_base"))
			if calidad_particulas == 0:
				cp.fixed_fps = 24 if (base_fps == 0 or base_fps > 24) else base_fps
			elif calidad_particulas == 1:
				cp.fixed_fps = 30 if (base_fps == 0 or base_fps > 30) else base_fps
			else:
				cp.fixed_fps = base_fps
		if cp.has_meta("vis_end_base"):
			var base_end: float = float(cp.get_meta("vis_end_base"))
			if base_end > 0.0:
				cp.visibility_range_end = base_end * obtener_factor_distancia() * lerpf(0.65, 1.0, obtener_factor_particulas())

func _aplicar_particulas_en_rama(nodo: Node) -> void:
	if nodo is CPUParticles3D or nodo is GPUParticles3D:
		aplicar_a_particulas(nodo)
	for hijo in nodo.get_children():
		_aplicar_particulas_en_rama(hijo)

func aplicar_a_escena(raiz: Node) -> void:
	if not is_instance_valid(raiz):
		return
	_aplicar_sombras_en_rama(raiz)
	_aplicar_glow_en_rama(raiz)
	_aplicar_distancias_en_rama(raiz)
	_aplicar_particulas_en_rama(raiz)

func _on_node_added(nodo: Node) -> void:
	if nodo is DirectionalLight3D:
		aplicar_a_luz_direccional(nodo as DirectionalLight3D)
	elif nodo is WorldEnvironment:
		var we := nodo as WorldEnvironment
		_aplicar_glow_en_entorno(we.environment)
		if "entorno_vivo" in we and we.entorno_vivo is Environment:
			_aplicar_glow_en_entorno(we.entorno_vivo)
	elif nodo is Camera3D:
		var cam := nodo as Camera3D
		if is_instance_valid(cam.environment):
			_aplicar_glow_en_entorno(cam.environment)
	elif nodo is CPUParticles3D or nodo is GPUParticles3D:
		aplicar_a_particulas(nodo)

func _emitir_senales_completas() -> void:
	calidad_pasto_cambiada.emit(obtener_factor_densidad_pasto())
	distancia_dibujado_cambiada.emit(obtener_factor_distancia())
	calidad_particulas_cambiada.emit(obtener_factor_particulas())
	configuracion_grafica_cambiada.emit()

# --- Textos legibles para UI ---

func obtener_texto_perfil() -> String:
	match perfil:
		Perfil.BAJO: return "🎨 Calidad Gráfica: Bajo (Máx. FPS)"
		Perfil.MEDIO: return "🎨 Calidad Gráfica: Medio (Equilibrado)"
		Perfil.ALTO: return "🎨 Calidad Gráfica: Alto"
		Perfil.ULTRA: return "🎨 Calidad Gráfica: Ultra"
		_: return "🎨 Calidad Gráfica: Personalizado"

func obtener_texto_sombras() -> String:
	match sombras:
		0: return "🌑 Sombras: Desactivadas"
		1: return "🌑 Sombras: Bajas"
		2: return "🌑 Sombras: Medias"
		_: return "🌑 Sombras: Altas"

func obtener_texto_msaa() -> String:
	match msaa:
		0: return "✨ Anti-Aliasing (MSAA): Desactivado"
		1: return "✨ Anti-Aliasing (MSAA): 2x"
		_: return "✨ Anti-Aliasing (MSAA): 4x"

func obtener_texto_glow() -> String:
	return "💡 Brillo / Bloom: Activado" if glow_activo else "💡 Brillo / Bloom: Desactivado"

func obtener_texto_densidad_pasto() -> String:
	match densidad_pasto:
		0: return "🌿 Densidad de Pasto: Baja (35%)"
		1: return "🌿 Densidad de Pasto: Media (65%)"
		_: return "🌿 Densidad de Pasto: Alta (100%)"

func obtener_texto_distancia_dibujado() -> String:
	match distancia_dibujado:
		0: return "🔭 Distancia de Dibujado: Corta"
		1: return "🔭 Distancia de Dibujado: Media"
		_: return "🔭 Distancia de Dibujado: Alta"

func obtener_texto_particulas() -> String:
	match calidad_particulas:
		0: return "🎇 Partículas: Bajas"
		1: return "🎇 Partículas: Medias"
		_: return "🎇 Partículas: Altas"

func obtener_texto_vidrio_blur() -> String:
	return "🪟 Desenfoque UI: Activado" if vidrio_blur else "🪟 Desenfoque UI: Desactivado"

func obtener_texto_vsync() -> String:
	return "🔄 VSync: Activado" if vsync else "🔄 VSync: Desactivado"

func obtener_texto_escala_render() -> String:
	if is_equal_approx(escala_render, 0.5):
		return "🔍 Escala 3D: 50% (Rendimiento)"
	elif is_equal_approx(escala_render, 0.65):
		return "🔍 Escala 3D: 65% (Rápido)"
	elif is_equal_approx(escala_render, 0.75):
		return "🔍 Escala 3D: 75% (Equilibrado)"
	elif is_equal_approx(escala_render, 0.85):
		return "🔍 Escala 3D: 85% (Fluido)"
	elif is_equal_approx(escala_render, 1.0):
		return "🔍 Escala 3D: 100% (Nativa)"
	elif is_equal_approx(escala_render, 1.25):
		return "🔍 Escala 3D: 125% (Alta)"
	elif is_equal_approx(escala_render, 1.5):
		return "🔍 Escala 3D: 150% (2K / Calidad)"
	elif is_equal_approx(escala_render, 2.0):
		return "🔍 Escala 3D: 200% (4K / Supermuestreo)"
	return "🔍 Escala 3D: %d%%" % int(round(escala_render * 100.0))

func obtener_texto_limite_fps() -> String:
	if limite_fps <= 0:
		return "⚡ Límite de FPS: Ilimitado"
	return "⚡ Límite de FPS: %d FPS" % limite_fps
