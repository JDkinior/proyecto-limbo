@tool
extends MultiMeshInstance3D
class_name GeneradorPasto

const RecursoDatosPasto = preload("res://scripts/entorno/vegetacion/recurso_datos_pasto.gd")
const UMBRAL_PESO_CAMINO_DESPEJE: float = 0.15

## ==========================================================
## GENERADOR Y PINCEL DE PASTO ESTILIZADO 3D (GODOT 4)
## Soporta generación automática por área y pintado interactivo
## con brocha sobre MeshInstance3D y plataformas para Proyecto Limbo.
## ==========================================================

@export_group("Modo de Generación")
## Elige si deseas que el pasto cubra un área rectangular automáticamente o pintarlo a mano con el pincel.
@export_enum("Pintado Manual / Plataformas", "Área Rectangular Automática") var modo_distribucion: int = 0:
	set(valor):
		modo_distribucion = valor
		_solicitar_regeneracion()

@export_group("Herramienta Pincel 3D")
## Activa el pincel interactivo para pintar/borrar en el visor 3D al hacer clic sobre cualquier suelo o MeshInstance3D.
@export var activar_pincel: bool = false

## Radio o tamaño del pincel en metros.
@export_range(0.2, 30.0, 0.1, "or_greater") var radio_pincel: float = 0.8

## Densidad o cantidad de briznas del pincel (se adapta proporcionalmente al radio para mantener una densidad constante).
@export_range(1, 10000, 1, "or_greater") var densidad_pincel: int = 200

## Alinea la inclinación de las briznas con la pendiente/inclinación de la superficie donde pintas.
@export var alinear_con_superficie: bool = true

## Pendiente máxima en grados permitida para pintar pasto (evita que se pinte en paredes verticales, riscos y esquinas).
@export_range(10.0, 85.0, 1.0) var pendiente_maxima: float = 41.0

## Botón en el Inspector para limpiar automáticamente todas las briznas que hayan quedado en paredes, esquinas o riscos.
@export var limpiar_pasto_en_paredes: bool = false:
	set(valor):
		if valor:
			limpiar_pasto_en_pendientes()
			limpiar_pasto_en_paredes = false

## Forma geométrica del pincel (Círculo, Cuadrado, Triángulo, Corona, Sendero).
@export_enum("Circular (Redondo)", "Cuadrado", "Triangular", "Corona (Anillo)", "Sendero (Línea)") var forma_pincel: int = 0

## Si está activo, el pincel no colocará briznas en zonas donde ya se haya pintado pasto previamente.
@export var evitar_repintar: bool = true

## Distancia mínima de separación entre briznas para evitar repintar (en metros).
## Si se establece en 0.0, se calcula automáticamente según la densidad del pincel.
@export_range(0.0, 1.5, 0.01) var distancia_minima_repintar: float = 0.0

var _suprimir_auto_degradado_camino: bool = false

## Reduce progresivamente la altura del pasto conforme se acerca al borde de un camino pintado.
@export var bajar_altura_cerca_camino: bool = false:
	set(valor):
		if bajar_altura_cerca_camino == valor:
			return
		bajar_altura_cerca_camino = valor
		if not _suprimir_auto_degradado_camino and Engine.is_editor_hint() and is_inside_tree() and is_node_ready():
			aplicar_degradado_altura_caminos()
## Distancia exterior (en metros) desde el borde del camino donde el pasto pasa de bajo a altura normal.
@export_range(0.2, 5.0, 0.1) var margen_altura_camino: float = 1.2:
	set(valor):
		if is_equal_approx(margen_altura_camino, valor):
			return
		margen_altura_camino = valor
		if not _suprimir_auto_degradado_camino and bajar_altura_cerca_camino and Engine.is_editor_hint() and is_inside_tree() and is_node_ready():
			aplicar_degradado_altura_caminos()
## Factor de altura mínima (0.1 a 0.9) justo en el borde / interior del camino.
@export_range(0.1, 0.9, 0.05) var altura_minima_camino: float = 0.25:
	set(valor):
		if is_equal_approx(altura_minima_camino, valor):
			return
		altura_minima_camino = valor
		if not _suprimir_auto_degradado_camino and bajar_altura_cerca_camino and Engine.is_editor_hint() and is_inside_tree() and is_node_ready():
			aplicar_degradado_altura_caminos()

@export_group("Datos de Pasto Pintado (Binario)")
## Ruta al archivo binario (.res) que almacena las instancias pintadas.
## Almacenar las instancias en un archivo .res externo evita inflar la escena .tscn
## y elimina las advertencias del editor y los tirones de carga.
@export_file("*.res") var archivo_datos_pasto: String = "":
	set(valor):
		archivo_datos_pasto = valor
		if not _datos_modificados:
			_cargar_recurso_datos()
			if is_inside_tree() and is_node_ready() and modo_distribucion == 0 and multimesh != null:
				_actualizar_multimesh_pintado()

## Variables en memoria (NO exportadas para que Godot NUNCA las escriba en texto dentro del .tscn)
var recurso_datos: Resource = null
var datos_pasto_pintado: Array[Transform3D] = []
var plataformas_pasto_pintado: PackedInt32Array = PackedInt32Array()
var tabla_plataformas: PackedStringArray = PackedStringArray()
var configuracion_plataformas: Dictionary = {}
var _datos_modificados: bool = false
var _inicializado: bool = false
var _indices_por_isla: Dictionary = {}
var _buffer_pintado: PackedFloat32Array = PackedFloat32Array()
const GRID_CELL_SIZE: float = 2.0
var _grid_instancias: Dictionary = {}
var _grid_valido: bool = false
var _multimesh_propio_editor: bool = false

static var _cache_editor_buffer: Dictionary = {}
static var _recurso_mtimes: Dictionary = {}

func _cargar_recurso_datos() -> void:
	if archivo_datos_pasto.is_empty():
		return
	if ResourceLoader.exists(archivo_datos_pasto):
		var mtime_disco: int = FileAccess.get_modified_time(archivo_datos_pasto)
		var mtime_prev: int = int(_recurso_mtimes.get(archivo_datos_pasto, -1))
		if mtime_prev != -1 and mtime_disco != mtime_prev:
			_cache_editor_buffer.erase(archivo_datos_pasto)
			_cache_bordes_runtime.erase(archivo_datos_pasto)
			_cache_chunks_runtime.erase(archivo_datos_pasto)
			if recurso_datos != null:
				_cache_editor_buffer.erase(recurso_datos)
			recurso_datos = ResourceLoader.load(archivo_datos_pasto, "", ResourceLoader.CACHE_MODE_REPLACE)
		else:
			recurso_datos = ResourceLoader.load(archivo_datos_pasto)
		if recurso_datos != null:
			_recurso_mtimes[archivo_datos_pasto] = mtime_disco
			if not _datos_modificados:
				_cargar_metadatos_plataformas_desde_recurso()

func _cargar_metadatos_plataformas_desde_recurso() -> void:
	if recurso_datos == null:
		return
	if "tabla_plataformas" in recurso_datos:
		tabla_plataformas = recurso_datos.tabla_plataformas.duplicate()
	else:
		tabla_plataformas = PackedStringArray()
	if "configuracion_plataformas" in recurso_datos and recurso_datos.configuracion_plataformas is Dictionary:
		configuracion_plataformas = recurso_datos.configuracion_plataformas.duplicate(true)
	else:
		configuracion_plataformas = {}

## Obtiene el conjunto de transformaciones activas (prioriza memoria editada, luego recurso binario).
func obtener_datos_pintados() -> Array[Transform3D]:
	if _datos_modificados:
		return datos_pasto_pintado
	if not datos_pasto_pintado.is_empty():
		return datos_pasto_pintado
	if recurso_datos != null and "transforms" in recurso_datos and not recurso_datos.transforms.is_empty():
		return recurso_datos.transforms
	if not archivo_datos_pasto.is_empty() and ResourceLoader.exists(archivo_datos_pasto):
		_cargar_recurso_datos()
		if recurso_datos != null and "transforms" in recurso_datos:
			return recurso_datos.transforms
	return []

func _asegurar_datos_editables() -> void:
	if not _datos_modificados and datos_pasto_pintado.is_empty():
		var datos = obtener_datos_pintados()
		if not datos.is_empty():
			datos_pasto_pintado = (datos as Array[Transform3D]).duplicate()
			_cargar_metadatos_plataformas_desde_recurso()
			if recurso_datos != null and "plataforma_ids" in recurso_datos and recurso_datos.plataforma_ids.size() == datos_pasto_pintado.size():
				plataformas_pasto_pintado = recurso_datos.plataforma_ids.duplicate()
			else:
				_sincronizar_tamano_plataforma_ids()
			_grid_valido = false
	elif plataformas_pasto_pintado.size() != datos_pasto_pintado.size():
		_sincronizar_tamano_plataforma_ids()

func _sincronizar_tamano_plataforma_ids() -> void:
	var n_datos: int = datos_pasto_pintado.size()
	var n_prev: int = plataformas_pasto_pintado.size()
	if n_prev == n_datos:
		return
	plataformas_pasto_pintado.resize(n_datos)
	for i in range(n_prev, n_datos):
		plataformas_pasto_pintado[i] = -1


@export_group("Filtro de Objetos a Pintar")
## Si arrastras o agregas nodos aquí (ej. SueloVivoBase, Plataformas), el pincel SOLO pintará sobre esos objetos y sus hijos. Si está vacío, pinta en cualquier superficie válida.
@export var solo_pintar_en_objetos: Array[NodePath] = []

## Ignora automáticamente personajes, faroles, árboles, monedas, botones y elementos interactivos para no pintarlos accidentalmente.
@export var ignorar_interactivos_y_personajes: bool = true

## Capas de física permitidas para pintar (por defecto capas de suelo/estructuras).
@export_flags_3d_physics var capas_colision_permitidas: int = 1

## Si está activo, al rellenar automáticamente una plataforma evita colocar briznas dentro de la base de obstáculos sólidos apoyados en el suelo.
@export var evitar_obstaculos_al_rellenar: bool = false

## Margen extra en metros alrededor de la silueta real de cada obstáculo cuando "evitar_obstaculos_al_rellenar" está activo.
@export_range(0.0, 1.0, 0.02) var margen_obstaculos: float = 0.08



@export_group("Área y Densidad (Modo Automático)")
## Tamaño del terreno (Ancho X, Largo Z) donde se distribuirá el pasto en modo automático.
@export var area_tamano: Vector2 = Vector2(50.0, 50.0):
	set(valor):
		area_tamano = valor
		_solicitar_regeneracion()

## Cantidad total de mechones de pasto en modo automático.
@export_range(100, 50000, 100) var cantidad_instancias: int = 20000:
	set(valor):
		cantidad_instancias = valor
		_solicitar_regeneracion()

## Muestreo por rejilla con jitter: distribuye el pasto de forma 100% homogénea sin dejar calvas ni huecos vacíos.
@export var distribucion_uniforme_grid: bool = true:
	set(valor):
		distribucion_uniforme_grid = valor
		_solicitar_regeneracion()

@export_group("Estilo y Tamaño de las Briznas")
## Altura promedio de las briznas de pasto.
@export_range(0.1, 3.0, 0.05) var alto_pasto: float = 0.25:
	set(valor):
		alto_pasto = valor
		_solicitar_regeneracion()

## Grosor o anchura de la base de cada brizna (menor = más fino y estilizado).
@export_range(0.02, 0.8, 0.01) var ancho_pasto: float = 0.30:
	set(valor):
		ancho_pasto = valor
		_solicitar_regeneracion()

## Cantidad de briznas u hojas dentro de cada mechón (3 a 5 dan un aspecto muy orgánico).
@export_range(1, 6) var briznas_por_manojo: int = 1:
	set(valor):
		briznas_por_manojo = valor
		_solicitar_regeneracion()

## Qué tanto se abren y curvan las puntas hacia afuera respecto al centro del mechón.
@export_range(0.0, 0.5, 0.02) var curvatura_puntas: float = 0.10:
	set(valor):
		curvatura_puntas = valor
		_solicitar_regeneracion()

## Activa la curvatura automática hacia abajo de las briznas cuando se acercan al borde de las islas.
@export var curvar_en_bordes_isla: bool = true:
	set(valor):
		curvar_en_bordes_isla = valor
		_actualizar_parametro_shader("habilitar_caida_borde", valor)
		_solicitar_regeneracion()

## Distancia desde el borde de la isla (en metros) donde las briznas comienzan a curvarse hacia abajo.
@export_range(0.1, 2.5, 0.05) var margen_curvatura_borde: float = 0.72:
	set(valor):
		margen_curvatura_borde = valor
		_solicitar_regeneracion()

## Cuánto caen verticalmente las puntas de las briznas en el borde de la isla (en metros).
@export_range(0.0, 1.5, 0.02) var caida_vertical_borde: float = 0.34:
	set(valor):
		caida_vertical_borde = valor
		_actualizar_parametro_shader("caida_borde_vertical", valor)

## Cuánto se asoman las briznas hacia afuera del borde al curvarse hacia abajo (en metros).
@export_range(0.0, 1.0, 0.02) var empuje_exterior_borde: float = 0.16:
	set(valor):
		empuje_exterior_borde = valor
		_actualizar_parametro_shader("empuje_borde_exterior", valor)

## Variación aleatoria de escala (Mínimo, Máximo) para dar naturalidad.
@export var variacion_escala: Vector2 = Vector2(0.65, 1.25):
	set(valor):
		variacion_escala = valor
		_solicitar_regeneracion()

## Profundidad de enraizamiento en el terreno (en metros). Un valor pequeño (0.005 = 5mm)
## asienta las raíces perfectamente en la superficie sin que atraviesen la base ni floten.
@export_range(0.0, 0.05, 0.001, "or_greater") var enterramiento_raiz: float = 0.005:
	set(valor):
		var diff = valor - enterramiento_raiz
		enterramiento_raiz = valor
		if _inicializado and abs(diff) > 0.0001 and Engine.is_editor_hint():
			_ajustar_profundidad_raiz(diff)

@export_group("Plano y Materiales (Físico vs Espiritual)")
@export_enum("Auto (Según Personaje)", "Plano Físico (Verde)", "Plano Espiritual (Azul)") var modo_reino: int = 0:
	set(valor):
		modo_reino = valor
		_actualizar_material_por_reino()

@export var material_fisico: Material = preload("res://shaders/entorno/vegetacion/pasto_fisico_mat.tres")
@export var material_espiritual: Material = preload("res://shaders/entorno/vegetacion/pasto_espiritual_mat.tres")

@export_group("Flores Silvestres")
## Genera flores silvestres orgánicas mezcladas entre el pasto (sin inflar el archivo .tscn).
@export var habilitar_flores: bool = true:
	set(valor):
		habilitar_flores = valor
		_solicitar_regeneracion()
## Proporción aproximada de briznas elegibles que acompañan una flor silvestre.
@export_range(0.0, 0.25, 0.005) var proporcion_flores: float = 0.018:
	set(valor):
		proporcion_flores = valor
		_solicitar_regeneracion()
## Rango aleatorio de escala (Mínimo, Máximo) para las flores.
@export var escala_flores: Vector2 = Vector2(0.85, 1.35):
	set(valor):
		escala_flores = valor
		_solicitar_regeneracion()
## Altura base de los tallos florales en metros.
@export_range(0.12, 0.8, 0.02) var altura_flor: float = 0.34:
	set(valor):
		altura_flor = valor
		_solicitar_regeneracion()
@export var material_flores_fisico: Material = preload("res://shaders/entorno/vegetacion/flores_fisico_mat.tres")
@export var material_flores_espiritual: Material = preload("res://shaders/entorno/vegetacion/flores_espiritual_mat.tres")
## Tema cromático simbólico del nivel para las flores (evita colores chillones fuera de contexto).
@export_enum("Otoño Dorado (Nivel 1)", "Pradera Suave", "Caverna / Cristal", "Tormenta / Ceniza") var tema_colores_flores: int = 0:
	set(valor):
		tema_colores_flores = valor
		_flores_mats_fisico.clear()
		_flores_mats_espiritual.clear()
		if is_inside_tree() and is_node_ready():
			_actualizar_material_flores(material_override == material_espiritual)

@export_group("Control de Viento")
## Fuerza con la que se mecen las briznas (0.0 = quieto, 0.25 = brisa suave, 0.6 = viento fuerte).
@export_range(0.0, 2.0, 0.05) var fuerza_viento: float = 0.25:
	set(valor):
		fuerza_viento = valor
		_actualizar_parametro_shader("fuerza_viento", valor)

## Velocidad a la que viajan las ondas de viento.
@export_range(0.0, 10.0, 0.1) var velocidad_viento: float = 2.2:
	set(valor):
		velocidad_viento = valor
		_actualizar_parametro_shader("velocidad_viento", valor)

## Dirección hacia la que sopla el viento en los ejes (X, Z).
@export var direccion_viento: Vector2 = Vector2(1.0, 0.4):
	set(valor):
		direccion_viento = valor
		_actualizar_parametro_shader("direccion_viento", valor)

@export_group("Personalización Avanzada")
## Si deseas usar una malla 3D personalizada hecha en Blender en vez de la procedural.
@export var mesh_personalizado: Mesh = null:
	set(valor):
		mesh_personalizado = valor
		_solicitar_regeneracion()

@export var interactuar_con_personajes: bool = true

@export_group("Rendimiento y Visibilidad")
## Distancia máxima en metros a la que se dibuja el pasto durante el juego (sincronizada con el fade del shader).
@export_range(10.0, 300.0, 5.0) var distancia_visibilidad_juego: float = 64.0:
	set(valor):
		distancia_visibilidad_juego = valor
		_aplicar_configuracion_visibilidad()

## Si está activo, en el editor de Godot no habrá límite de distancia para diseñar y construir cómodamente sin que el pasto desaparezca.
@export var deshabilitar_culling_en_editor: bool = true:
	set(valor):
		deshabilitar_culling_en_editor = valor
		_aplicar_configuracion_visibilidad()

@export_group("Optimización Móvil")
## Multiplicador automático de densidad en dispositivos móviles (Android/iOS) para mantener 60 FPS.
@export_range(0.2, 1.0, 0.05) var factor_densidad_movil: float = 0.65:
	set(valor):
		factor_densidad_movil = valor
		if simular_modo_movil_en_editor:
			_solicitar_regeneracion()

## Segmentos verticales de cada brizna en PC (4 = máxima suavidad en curvas).
@export_range(2, 4, 1) var segmentos_brizna_pc: int = 4:
	set(valor):
		segmentos_brizna_pc = valor
		_solicitar_regeneracion()

## Segmentos verticales de cada brizna en móvil (2 = mitad de triángulos con aspecto estilizado).
@export_range(1, 4, 1) var segmentos_brizna_movil: int = 2:
	set(valor):
		segmentos_brizna_movil = valor
		_solicitar_regeneracion()

## Tamaño de cada chunk espacial en metros (12m reduce draw calls en móvil manteniendo buen frustum culling).
@export_range(6.0, 24.0, 1.0) var tamano_chunk: float = 12.0

## Sincroniza la distancia de culling de los chunks con distancia_fade_fin del shader para evitar dibujar briznas invisibles.
@export var sincronizar_culling_con_fade: bool = true

## Previsualiza en el editor el LOD geométrico y compensación de grosor de móvil.
@export var simular_modo_movil_en_editor: bool = false:
	set(valor):
		simular_modo_movil_en_editor = valor
		_solicitar_regeneracion()

@export_group("Acciones")
@export var forzar_regenerar: bool = false:
	set(_v):
		generar()

var _jugador_ref: Node3D = null
var _fantasma_ref: Node3D = null
var _pos_jugador_ant: Vector3 = Vector3(0, 9999, 0)
var _pos_fantasma_ant: Vector3 = Vector3(0, 9999, 0)
var _tiempo_reintento_busqueda: float = 0.0
var _shader_mat: ShaderMaterial = null
var _chunks: Array[MultiMeshInstance3D] = []
var _flores_multimeshes: Dictionary = {}
var _flores_mats_fisico: Dictionary = {}
var _flores_mats_espiritual: Dictionary = {}
var _flores_shaders_activos: Array[ShaderMaterial] = []
var _curvatura_borde_editor_sincronizada: bool = false
var _curvatura_borde_editor_v2: bool = false
var _curvatura_borde_editor_v3: bool = true
var _ultima_firma_bordes: int = 0

static var _cache_bordes_runtime: Dictionary = {}
static var _cache_chunks_runtime: Dictionary = {}
static var _mesh_pasto_cache: Dictionary = {}
static var _mesh_flor_cache: Dictionary = {}

const ESPECIES_FLORES := [
	{"id": "margarita", "nodo": "FloresMargarita"},
	{"id": "tulipan", "nodo": "FloresTulipan"},
	{"id": "lavanda", "nodo": "FloresLavanda"},
	{"id": "ramillete", "nodo": "FloresRamillete"},
]

func _es_entorno_movil() -> bool:
	if simular_modo_movil_en_editor:
		return true
	if Engine.is_editor_hint():
		return false
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func _obtener_factor_densidad_efectivo() -> float:
	if not Engine.is_editor_hint() and not simular_modo_movil_en_editor and is_inside_tree():
		var gfx = get_tree().root.get_node_or_null("GraphicsConfigManager")
		if is_instance_valid(gfx) and gfx.has_method("obtener_factor_densidad_pasto"):
			return clampf(float(gfx.obtener_factor_densidad_pasto()), 0.15, 1.0)
	var f: float = clampf(factor_densidad_movil, 0.2, 1.0) if _es_entorno_movil() else 1.0
	return clampf(f, 0.15, 1.0)

func _obtener_factor_distancia_grafica() -> float:
	if not Engine.is_editor_hint() and is_inside_tree():
		var gfx = get_tree().root.get_node_or_null("GraphicsConfigManager")
		if is_instance_valid(gfx) and gfx.has_method("obtener_factor_distancia"):
			return float(gfx.obtener_factor_distancia())
	return 1.0

func _obtener_distancia_culling_efectiva() -> float:
	var dist_cull: float = distancia_visibilidad_juego
	if sincronizar_culling_con_fade:
		var mat_ref: Material = material_override if material_override != null else material_fisico
		if mat_ref is ShaderMaterial:
			var sm := mat_ref as ShaderMaterial
			var fade_on = sm.get_shader_parameter("desvanecimiento_distancia")
			if fade_on is bool and fade_on:
				var fade_fin = sm.get_shader_parameter("distancia_fade_fin")
				if fade_fin is float or fade_fin is int:
					var fade_fin_base: float = float(sm.get_meta("fade_fin_base", float(fade_fin)))
					dist_cull = minf(dist_cull, fade_fin_base + 4.0)
	return dist_cull * _obtener_factor_distancia_grafica()

func _actualizar_parametro_shader(param: String, valor: Variant) -> void:
	if material_override is ShaderMaterial:
		(material_override as ShaderMaterial).set_shader_parameter(param, valor)
	if material_fisico is ShaderMaterial:
		(material_fisico as ShaderMaterial).set_shader_parameter(param, valor)
	if material_espiritual is ShaderMaterial:
		(material_espiritual as ShaderMaterial).set_shader_parameter(param, valor)
	if param in ["direccion_viento", "velocidad_viento", "fuerza_viento", "escala_onda", "turbulencia", "desvanecimiento_distancia", "distancia_fade_inicio", "distancia_fade_fin"]:
		if material_flores_fisico is ShaderMaterial:
			(material_flores_fisico as ShaderMaterial).set_shader_parameter(param, valor)
		if material_flores_espiritual is ShaderMaterial:
			(material_flores_espiritual as ShaderMaterial).set_shader_parameter(param, valor)
		for sm_f in _flores_mats_fisico.values():
			if sm_f is ShaderMaterial:
				(sm_f as ShaderMaterial).set_shader_parameter(param, valor)
		for sm_e in _flores_mats_espiritual.values():
			if sm_e is ShaderMaterial:
				(sm_e as ShaderMaterial).set_shader_parameter(param, valor)

func _aplicar_configuracion_visibilidad() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and deshabilitar_culling_en_editor:
		# En el editor: culling por distancia desactivado para ver todo el nivel libremente
		visibility_range_end = 0.0
		visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	else:
		if modo_distribucion == 0:
			# En runtime modo pintado (chunks): los chunks hijos manejan individualmente su propia distancia.
			# El nodo padre contenedor NO debe tener visibility_range_end para no ocultar chunks en otras islas.
			visibility_range_end = 0.0
		else:
			# En el juego: culling estricto de alto rendimiento con corte limpio y margen de histéresis
			visibility_range_end = distancia_visibilidad_juego
		visibility_range_end_margin = 4.0
		visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		return
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		_auto_guardar_en_recurso_si_es_necesario()
	elif what == NOTIFICATION_EDITOR_POST_SAVE:
		if modo_distribucion == 0:
			_actualizar_multimesh_pintado()
	elif what == NOTIFICATION_EXIT_TREE:
		if modo_distribucion == 0 and _multimesh_propio_editor and multimesh != null:
			multimesh.instance_count = 0

func _auto_guardar_en_recurso_si_es_necesario() -> void:
	if modo_distribucion != 0:
		return
	if _datos_modificados and not datos_pasto_pintado.is_empty():
		guardar_a_recurso_binario("", false)
	elif not datos_pasto_pintado.is_empty() and archivo_datos_pasto.is_empty():
		guardar_a_recurso_binario("", false)

	# Fundamental: vaciar temporalmente las instancias del multimesh del nodo para que
	# Godot NO serialice instancias dentro del archivo de texto .tscn.
	if multimesh:
		multimesh.instance_count = 0

func _enter_tree() -> void:
	if not is_in_group("generador_pasto"):
		add_to_group("generador_pasto")

func _ready() -> void:
	if not is_in_group("generador_pasto"):
		add_to_group("generador_pasto")
	# Asegurar instancias independientes de materiales para cada reino.
	# Esto es ESENCIAL en multijugador LAN donde ambos personajes comparten el mismo
	# proceso de Godot: sin duplicar, ambos modificarían el mismo ShaderMaterial.
	if material_fisico != null:
		material_fisico = material_fisico.duplicate()
	else:
		material_fisico = load("res://shaders/entorno/vegetacion/pasto_fisico_mat.tres").duplicate()

	if material_espiritual != null:
		material_espiritual = material_espiritual.duplicate()
	else:
		material_espiritual = load("res://shaders/entorno/vegetacion/pasto_espiritual_mat.tres").duplicate()

	if material_flores_fisico != null:
		material_flores_fisico = material_flores_fisico.duplicate()
	else:
		material_flores_fisico = load("res://shaders/entorno/vegetacion/flores_fisico_mat.tres").duplicate()

	if material_flores_espiritual != null:
		material_flores_espiritual = material_flores_espiritual.duplicate()
	else:
		material_flores_espiritual = load("res://shaders/entorno/vegetacion/flores_espiritual_mat.tres").duplicate()

	material_fisico.render_priority = 2
	material_espiritual.render_priority = 2
	material_flores_fisico.render_priority = 2
	material_flores_espiritual.render_priority = 2

	# El material físico conserva los parámetros definidos por la escena, para
	# que la vista de juego coincida exactamente con la previsualización del editor.

	if material_espiritual is ShaderMaterial:
		var mat_espiritual := material_espiritual as ShaderMaterial
		mat_espiritual.set_shader_parameter("color_base", Color(0.02, 0.16, 0.36, 1.0))
		mat_espiritual.set_shader_parameter("color_punta", Color(0.045, 0.35, 0.65, 1.0))
		mat_espiritual.set_shader_parameter("color_base_secundario", Color(0.015, 0.13, 0.30, 1.0))
		mat_espiritual.set_shader_parameter("color_punta_secundario", Color(0.05, 0.38, 0.68, 1.0))
		mat_espiritual.set_shader_parameter("variacion_macro_escala", 0.10)
		mat_espiritual.set_shader_parameter("variacion_brizna_fuerza", 0.45)
		mat_espiritual.set_shader_parameter("suavizado_gradiente", 0.80)
		mat_espiritual.set_shader_parameter("curva_gradiente", 1.25)
		mat_espiritual.set_shader_parameter("saturacion", 0.90)
		mat_espiritual.set_shader_parameter("brillo_puntas", 0.03)
		mat_espiritual.set_shader_parameter("translucidencia", 0.05)
		mat_espiritual.set_shader_parameter("oclusion_base", 0.38)

	# Optimización de renderizado y culling
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 6.0
	_aplicar_configuracion_visibilidad()

	_conectar_senales_personaje()
	_buscar_referencias_personajes()
	_actualizar_material_por_reino()
	generar()
	if not Engine.is_editor_hint() and is_inside_tree():
		var gfx = get_tree().root.get_node_or_null("GraphicsConfigManager")
		if is_instance_valid(gfx):
			if gfx.has_signal("calidad_pasto_cambiada") and not gfx.calidad_pasto_cambiada.is_connected(_on_calidad_grafica_pasto_cambiada):
				gfx.calidad_pasto_cambiada.connect(_on_calidad_grafica_pasto_cambiada)
			if gfx.has_signal("distancia_dibujado_cambiada") and not gfx.distancia_dibujado_cambiada.is_connected(_on_calidad_grafica_pasto_cambiada):
				gfx.distancia_dibujado_cambiada.connect(_on_calidad_grafica_pasto_cambiada)
		aplicar_calidad_grafica()
	_inicializado = true

func _on_calidad_grafica_pasto_cambiada(_val: float) -> void:
	aplicar_calidad_grafica()

func aplicar_calidad_grafica() -> void:
	if Engine.is_editor_hint():
		return
	var factor_dens: float = _obtener_factor_densidad_efectivo()
	var factor_dist: float = _obtener_factor_distancia_grafica()
	var dist_culling: float = _obtener_distancia_culling_efectiva()

	for mat_v in [material_fisico, material_espiritual, material_override]:
		if mat_v is ShaderMaterial:
			var sm := mat_v as ShaderMaterial
			if not sm.has_meta("fade_inicio_base"):
				var ini = sm.get_shader_parameter("distancia_fade_inicio")
				sm.set_meta("fade_inicio_base", float(ini) if (ini is float or ini is int) else 40.0)
			if not sm.has_meta("fade_fin_base"):
				var fin = sm.get_shader_parameter("distancia_fade_fin")
				sm.set_meta("fade_fin_base", float(fin) if (fin is float or fin is int) else 60.0)
			sm.set_shader_parameter("distancia_fade_inicio", float(sm.get_meta("fade_inicio_base")) * factor_dist)
			sm.set_shader_parameter("distancia_fade_fin", float(sm.get_meta("fade_fin_base")) * factor_dist)

	for chunk in _chunks:
		if not is_instance_valid(chunk):
			continue
		chunk.visibility_range_end = dist_culling
		if chunk.multimesh != null and chunk.multimesh.instance_count > 0:
			var total_c: int = chunk.multimesh.instance_count
			chunk.multimesh.visible_instance_count = clampi(int(round(float(total_c) * factor_dens)), 1, total_c)

	var lista_mats_f: Array = [material_flores_fisico, material_flores_espiritual]
	lista_mats_f.append_array(_flores_mats_fisico.values())
	lista_mats_f.append_array(_flores_mats_espiritual.values())
	for mat_fv in lista_mats_f:
		if mat_fv is ShaderMaterial:
			var smf := mat_fv as ShaderMaterial
			if not smf.has_meta("fade_inicio_base"):
				var inif = smf.get_shader_parameter("distancia_fade_inicio")
				smf.set_meta("fade_inicio_base", float(inif) if (inif is float or inif is int) else 38.0)
			if not smf.has_meta("fade_fin_base"):
				var finf = smf.get_shader_parameter("distancia_fade_fin")
				smf.set_meta("fade_fin_base", float(finf) if (finf is float or finf is int) else 58.0)
			smf.set_shader_parameter("distancia_fade_inicio", float(smf.get_meta("fade_inicio_base")) * factor_dist)
			smf.set_shader_parameter("distancia_fade_fin", float(smf.get_meta("fade_fin_base")) * factor_dist)

	for mm_f in obtener_multimeshes_flores():
		mm_f.visibility_range_end = 0.0
		mm_f.ignore_occlusion_culling = true
		mm_f.extra_cull_margin = 24.0
		if mm_f.multimesh != null and mm_f.multimesh.instance_count > 0:
			var total_f: int = mm_f.multimesh.instance_count
			mm_f.multimesh.visible_instance_count = clampi(int(round(float(total_f) * factor_dens)), 1, total_f)

func _get_red_manager() -> Node:
	if Engine.is_editor_hint():
		return null
	if is_inside_tree():
		return get_tree().root.get_node_or_null("RedManager")
	return null

func _buscar_referencias_personajes() -> void:
	if Engine.is_editor_hint():
		return
	var red_mgr = _get_red_manager()
	if not is_instance_valid(_jugador_ref):
		if is_instance_valid(red_mgr) and "jugador_vivo" in red_mgr and is_instance_valid(red_mgr.jugador_vivo):
			_jugador_ref = red_mgr.jugador_vivo
		elif is_inside_tree():
			var vivos = get_tree().get_nodes_in_group("vivos")
			if vivos.size() > 0:
				_jugador_ref = vivos[0] as Node3D

	if not is_instance_valid(_fantasma_ref):
		if is_instance_valid(red_mgr) and "fantasma" in red_mgr and is_instance_valid(red_mgr.fantasma):
			_fantasma_ref = red_mgr.fantasma
		elif is_inside_tree():
			var fantasmas = get_tree().get_nodes_in_group("fantasmas")
			if fantasmas.size() > 0:
				_fantasma_ref = fantasmas[0] as Node3D

func _conectar_senales_personaje() -> void:
	if Engine.is_editor_hint():
		return
	var red_mgr = _get_red_manager()
	if is_instance_valid(red_mgr):
		if red_mgr.has_signal("personaje_solo_cambiado") and not red_mgr.personaje_solo_cambiado.is_connected(_on_personaje_cambiado):
			red_mgr.personaje_solo_cambiado.connect(_on_personaje_cambiado)
		if red_mgr.has_signal("reino_cambiado") and not red_mgr.reino_cambiado.is_connected(_on_reino_cambiado):
			red_mgr.reino_cambiado.connect(_on_reino_cambiado)

func _on_personaje_cambiado(_nuevo_personaje: String) -> void:
	_actualizar_material_por_reino()

func _on_reino_cambiado(es_fantasma: bool) -> void:
	if modo_reino == 0:
		var mat_correcto = material_espiritual if es_fantasma else material_fisico
		if mat_correcto != null and material_override != mat_correcto:
			material_override = mat_correcto
			_shader_mat = material_override as ShaderMaterial if material_override is ShaderMaterial else null
			_actualizar_material_chunks()
			print("[GeneradorPasto] Reino cambiado (es_fantasma=%s) -> Material: %s" % [es_fantasma, "ESPIRITUAL (Azul)" if es_fantasma else "FISICO (Dorado/Otoño)"])
		_actualizar_material_flores(es_fantasma)

func obtener_multimeshes_flores() -> Array[MultiMeshInstance3D]:
	var res: Array[MultiMeshInstance3D] = []
	for esp in ESPECIES_FLORES:
		var id_e: String = str(esp["id"])
		var mm_n: MultiMeshInstance3D = _flores_multimeshes.get(id_e, null)
		if not is_instance_valid(mm_n):
			var existente := get_node_or_null(str(esp["nodo"]))
			if existente is MultiMeshInstance3D:
				mm_n = existente as MultiMeshInstance3D
				_flores_multimeshes[id_e] = mm_n
		if is_instance_valid(mm_n):
			res.append(mm_n)
	return res

func _asegurar_materiales_especies_flores() -> void:
	if material_flores_fisico == null:
		material_flores_fisico = load("res://shaders/entorno/vegetacion/flores_fisico_mat.tres")
	if material_flores_espiritual == null:
		material_flores_espiritual = load("res://shaders/entorno/vegetacion/flores_espiritual_mat.tres")
	if _flores_mats_fisico.size() == ESPECIES_FLORES.size() and _flores_mats_espiritual.size() == ESPECIES_FLORES.size():
		return

	var paletas_vivo := {}
	var tallo_base_v := Color(0.56, 0.36, 0.14)
	var tallo_punta_v := Color(0.82, 0.66, 0.26)
	var hoja_base_v := Color(0.54, 0.38, 0.15)
	var hoja_punta_v := Color(0.80, 0.64, 0.25)

	match tema_colores_flores:
		1:
			# Pradera Suave
			tallo_base_v = Color(0.36, 0.44, 0.18)
			tallo_punta_v = Color(0.60, 0.68, 0.28)
			hoja_base_v = Color(0.34, 0.42, 0.17)
			hoja_punta_v = Color(0.56, 0.64, 0.26)
			paletas_vivo = {
				"margarita": [Color(0.96, 0.95, 0.88), Color(0.92, 0.90, 0.78), Color(0.88, 0.92, 0.82), Color(0.95, 0.90, 0.72), Color(0.88, 0.68, 0.22)],
				"tulipan": [Color(0.88, 0.72, 0.44), Color(0.84, 0.62, 0.38), Color(0.92, 0.82, 0.56), Color(0.82, 0.58, 0.42), Color(0.90, 0.74, 0.28)],
				"lavanda": [Color(0.76, 0.74, 0.82), Color(0.82, 0.80, 0.86), Color(0.70, 0.72, 0.80), Color(0.86, 0.84, 0.80), Color(0.88, 0.82, 0.62)],
				"ramillete": [Color(0.94, 0.86, 0.56), Color(0.96, 0.92, 0.76), Color(0.88, 0.78, 0.48), Color(0.92, 0.88, 0.68), Color(0.84, 0.60, 0.22)],
			}
		2:
			# Caverna / Cristal
			tallo_base_v = Color(0.24, 0.34, 0.42)
			tallo_punta_v = Color(0.42, 0.56, 0.68)
			hoja_base_v = Color(0.22, 0.32, 0.40)
			hoja_punta_v = Color(0.38, 0.52, 0.64)
			paletas_vivo = {
				"margarita": [Color(0.82, 0.92, 0.96), Color(0.68, 0.84, 0.94), Color(0.88, 0.95, 0.98), Color(0.58, 0.78, 0.90), Color(0.72, 0.90, 0.96)],
				"tulipan": [Color(0.52, 0.74, 0.88), Color(0.64, 0.82, 0.94), Color(0.46, 0.66, 0.82), Color(0.74, 0.88, 0.96), Color(0.82, 0.94, 0.98)],
				"lavanda": [Color(0.60, 0.70, 0.86), Color(0.70, 0.78, 0.92), Color(0.52, 0.62, 0.80), Color(0.78, 0.84, 0.94), Color(0.86, 0.92, 0.98)],
				"ramillete": [Color(0.76, 0.88, 0.95), Color(0.62, 0.80, 0.92), Color(0.86, 0.94, 0.98), Color(0.54, 0.74, 0.86), Color(0.78, 0.92, 0.98)],
			}
		3:
			# Tormenta / Ceniza
			tallo_base_v = Color(0.38, 0.36, 0.34)
			tallo_punta_v = Color(0.56, 0.53, 0.48)
			hoja_base_v = Color(0.36, 0.34, 0.32)
			hoja_punta_v = Color(0.52, 0.50, 0.46)
			paletas_vivo = {
				"margarita": [Color(0.82, 0.80, 0.76), Color(0.74, 0.72, 0.68), Color(0.86, 0.84, 0.80), Color(0.68, 0.66, 0.62), Color(0.76, 0.68, 0.48)],
				"tulipan": [Color(0.68, 0.60, 0.54), Color(0.62, 0.54, 0.48), Color(0.74, 0.66, 0.58), Color(0.56, 0.50, 0.46), Color(0.72, 0.64, 0.46)],
				"lavanda": [Color(0.66, 0.68, 0.72), Color(0.74, 0.74, 0.76), Color(0.60, 0.62, 0.66), Color(0.78, 0.78, 0.76), Color(0.80, 0.76, 0.68)],
				"ramillete": [Color(0.78, 0.74, 0.64), Color(0.70, 0.66, 0.58), Color(0.82, 0.78, 0.70), Color(0.64, 0.60, 0.52), Color(0.74, 0.62, 0.38)],
			}
		_:
			# 0: Otoño Dorado (Nivel 1) - solo tonos cálidos sobrios del nivel, tallos amarillos/dorados
			paletas_vivo = {
				"margarita": [Color(0.96, 0.92, 0.80), Color(0.94, 0.88, 0.70), Color(0.91, 0.81, 0.56), Color(0.95, 0.86, 0.60), Color(0.84, 0.54, 0.14)],
				"tulipan": [Color(0.82, 0.52, 0.22), Color(0.86, 0.60, 0.24), Color(0.78, 0.44, 0.22), Color(0.88, 0.66, 0.36), Color(0.90, 0.72, 0.26)],
				"lavanda": [Color(0.90, 0.82, 0.58), Color(0.94, 0.88, 0.72), Color(0.86, 0.74, 0.48), Color(0.82, 0.66, 0.36), Color(0.95, 0.90, 0.76)],
				"ramillete": [Color(0.92, 0.72, 0.24), Color(0.94, 0.82, 0.44), Color(0.95, 0.90, 0.74), Color(0.86, 0.64, 0.26), Color(0.82, 0.50, 0.14)],
			}

	var paletas_esp := {
		"margarita": [Color(0.84, 0.97, 1.0), Color(0.54, 0.88, 1.0), Color(0.70, 0.90, 1.0), Color(0.92, 0.98, 1.0), Color(0.90, 0.99, 0.82)],
		"tulipan": [Color(0.42, 0.82, 1.0), Color(0.56, 0.88, 1.0), Color(0.34, 0.72, 0.96), Color(0.68, 0.92, 1.0), Color(0.88, 0.99, 0.96)],
		"lavanda": [Color(0.66, 0.86, 1.0), Color(0.52, 0.78, 0.98), Color(0.80, 0.94, 1.0), Color(0.44, 0.72, 0.94), Color(0.88, 0.97, 1.0)],
		"ramillete": [Color(0.58, 0.92, 1.0), Color(0.84, 0.97, 1.0), Color(0.46, 0.82, 0.98), Color(0.74, 0.94, 1.0), Color(0.92, 0.99, 0.86)],
	}

	for esp in ESPECIES_FLORES:
		var id_e: String = str(esp["id"])
		if material_flores_fisico is ShaderMaterial:
			var mf := (material_flores_fisico as ShaderMaterial).duplicate() as ShaderMaterial
			var pv: Array = paletas_vivo[id_e]
			mf.set_shader_parameter("color_tallo_base", tallo_base_v)
			mf.set_shader_parameter("color_tallo_punta", tallo_punta_v)
			mf.set_shader_parameter("color_hoja_base", hoja_base_v)
			mf.set_shader_parameter("color_hoja_punta", hoja_punta_v)
			mf.set_shader_parameter("color_petalo_1", pv[0])
			mf.set_shader_parameter("color_petalo_2", pv[1])
			mf.set_shader_parameter("color_petalo_3", pv[2])
			mf.set_shader_parameter("color_petalo_4", pv[3])
			mf.set_shader_parameter("color_centro", pv[4])
			mf.set_shader_parameter("brillo_emision", 0.04)
			mf.render_priority = 2
			_flores_mats_fisico[id_e] = mf
		if material_flores_espiritual is ShaderMaterial:
			var me := (material_flores_espiritual as ShaderMaterial).duplicate() as ShaderMaterial
			var pe: Array = paletas_esp[id_e]
			me.set_shader_parameter("color_tallo_base", Color(0.05, 0.22, 0.44))
			me.set_shader_parameter("color_tallo_punta", Color(0.10, 0.50, 0.74))
			me.set_shader_parameter("color_hoja_base", Color(0.04, 0.20, 0.40))
			me.set_shader_parameter("color_hoja_punta", Color(0.08, 0.46, 0.70))
			me.set_shader_parameter("color_petalo_1", pe[0])
			me.set_shader_parameter("color_petalo_2", pe[1])
			me.set_shader_parameter("color_petalo_3", pe[2])
			me.set_shader_parameter("color_petalo_4", pe[3])
			me.set_shader_parameter("color_centro", pe[4])
			me.set_shader_parameter("brillo_emision", 0.45)
			me.render_priority = 2
			_flores_mats_espiritual[id_e] = me

func _actualizar_material_flores(es_espiritual: bool) -> void:
	_asegurar_materiales_especies_flores()
	_flores_shaders_activos.clear()
	for esp in ESPECIES_FLORES:
		var id_e: String = str(esp["id"])
		var mm_n: MultiMeshInstance3D = _flores_multimeshes.get(id_e, null)
		if not is_instance_valid(mm_n):
			var existente := get_node_or_null(str(esp["nodo"]))
			if existente is MultiMeshInstance3D:
				mm_n = existente as MultiMeshInstance3D
				_flores_multimeshes[id_e] = mm_n
		if not is_instance_valid(mm_n):
			continue
		var mat_f: Material = _flores_mats_espiritual.get(id_e, material_flores_espiritual) if es_espiritual else _flores_mats_fisico.get(id_e, material_flores_fisico)
		if mat_f != null:
			mm_n.material_override = mat_f
			if mat_f is ShaderMaterial:
				var sm_f := mat_f as ShaderMaterial
				sm_f.set_shader_parameter("posicion_jugador", _pos_jugador_ant)
				sm_f.set_shader_parameter("posicion_fantasma", _pos_fantasma_ant)
				_flores_shaders_activos.append(sm_f)

func _actualizar_material_chunks() -> void:
	for chunk in _chunks:
		if is_instance_valid(chunk) and chunk.material_override != material_override:
			chunk.material_override = material_override
	_actualizar_material_flores(material_override == material_espiritual)

func _actualizar_material_por_reino() -> void:
	if material_fisico == null:
		material_fisico = load("res://shaders/entorno/vegetacion/pasto_fisico_mat.tres")
	if material_espiritual == null:
		material_espiritual = load("res://shaders/entorno/vegetacion/pasto_espiritual_mat.tres")
	if material_fisico:
		material_fisico.render_priority = 2
	if material_espiritual:
		material_espiritual.render_priority = 2

	var mat_correcto: Material = null
	if modo_reino == 1:
		mat_correcto = material_fisico
	elif modo_reino == 2:
		mat_correcto = material_espiritual
	else:
		# Modo AUTO: en un solo jugador usamos RedManager o la cámara activa.
		# En multijugador (LAN o en línea) ambos personajes están en la misma escena,
		# así que debemos detectar quién controla la cámara activa.
		var es_fantasma = _detectar_es_fantasma_por_camara_activa()
		mat_correcto = material_espiritual if es_fantasma else material_fisico

	if mat_correcto != null and material_override == mat_correcto and _chunks.size() > 0 and is_instance_valid(_chunks[0]) and _chunks[0].material_override == mat_correcto:
		return

	material_override = mat_correcto
	if material_override is ShaderMaterial:
		_shader_mat = material_override as ShaderMaterial
	else:
		_shader_mat = null
	_actualizar_material_chunks()
	print("[GeneradorPasto] Material asignado: %s" % ["ESPIRITUAL (Azul)" if material_override == material_espiritual else "FISICO (Dorado/Otoño)"])

# Determina si el personaje que actualmente controla la cámara activa es fantasma.
# Funciona tanto en un jugador (personaje_activo_solo) como en multijugador LAN/online.
func _detectar_es_fantasma_por_camara_activa() -> bool:
	if Engine.is_editor_hint():
		return false

	# 1. RedManager es la fuente autoritativa en runtime (un jugador y multijugador)
	var red_mgr = _get_red_manager()
	if is_instance_valid(red_mgr):
		if red_mgr.has_method("es_reino_espiritual_activo"):
			return red_mgr.es_reino_espiritual_activo()
		if "es_un_jugador" in red_mgr and red_mgr.es_un_jugador and "personaje_activo_solo" in red_mgr:
			return red_mgr.personaje_activo_solo == "fantasma"
		if "peer_personajes" in red_mgr and red_mgr.has_method("get_mi_peer_id"):
			var mi_id = red_mgr.get_mi_peer_id()
			if red_mgr.peer_personajes.has(mi_id):
				return red_mgr.peer_personajes[mi_id] == "fantasma"

	# 2. Fallback por cámara activa sólo si RedManager no está presente
	var cam = get_viewport().get_camera_3d() if is_inside_tree() else null
	if is_instance_valid(cam):
		if cam.name.contains("Transicion"):
			if is_instance_valid(red_mgr) and "transicion_en_progreso" in red_mgr and red_mgr.transicion_en_progreso:
				return (cam.cull_mask & (1 << 2)) != 0

		# Subir por el árbol de nodos desde la cámara buscando el CharacterBase dueño
		var nodo = cam.get_parent()
		while is_instance_valid(nodo):
			if nodo.is_in_group("fantasmas") or nodo.name.to_lower().contains("fantasma"):
				return true
			if nodo.is_in_group("vivos") or nodo.name.to_lower().contains("jugador") or nodo.name.to_lower().contains("vivo"):
				return false
			nodo = nodo.get_parent()

	return false

func _solicitar_regeneracion() -> void:
	if not is_inside_tree() or not is_node_ready():
		return
	if Engine.is_editor_hint():
		generar()

func generar() -> void:
	var mesh_a_usar: Mesh = mesh_personalizado
	if mesh_a_usar == null:
		mesh_a_usar = _crear_malla_pasto_procedural()

	if mesh_a_usar == null:
		return

	if Engine.is_editor_hint() and modo_distribucion == 0:
		_asegurar_multimesh_editor_propio(mesh_a_usar)
	else:
		if multimesh == null:
			multimesh = MultiMesh.new()

		if multimesh.transform_format != MultiMesh.TRANSFORM_3D or not multimesh.use_custom_data:
			multimesh.instance_count = 0
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_custom_data = true

		multimesh.mesh = mesh_a_usar

	# --- MODO 0: PINTADO MANUAL ---
	if modo_distribucion == 0:
		var datos_m0: Array[Transform3D] = obtener_datos_pintados()
		if Engine.is_editor_hint():
			_actualizar_multimesh_pintado()
		else:
			_construir_chunks_runtime(datos_m0, mesh_a_usar)
		_construir_flores(datos_m0)
		return

	# --- MODO 1: ÁREA RECTANGULAR AUTOMÁTICA ---
	var count = cantidad_instancias if (cantidad_instancias != null and cantidad_instancias > 0) else 20000
	var area = area_tamano if area_tamano != null else Vector2(50.0, 50.0)
	var esc_range = variacion_escala if variacion_escala != null else Vector2(0.65, 1.25)

	var rng = RandomNumberGenerator.new()
	rng.randomize()

	var half_x = area.x * 0.5
	var half_z = area.y * 0.5

	var transforms_generados: Array[Transform3D] = []
	transforms_generados.resize(count)

	if distribucion_uniforme_grid and count > 0:
		# Distribución estratificada (Jittered Grid) para cobertura homogénea total sin huecos ni calvas
		var ratio = area.x / max(0.001, area.y)
		var cols = max(1, int(round(sqrt(float(count) * ratio))))
		var rows = max(1, int(ceil(float(count) / float(cols))))
		var delta_x = area.x / float(cols)
		var delta_z = area.y / float(rows)

		var idx = 0
		for r in range(rows):
			for c in range(cols):
				if idx >= count:
					break

				var px = -half_x + (float(c) + 0.5 + rng.randf_range(-0.42, 0.42)) * delta_x
				var pz = -half_z + (float(r) + 0.5 + rng.randf_range(-0.42, 0.42)) * delta_z
				var pos = Vector3(px, 0.0, pz)

				var rot_y = rng.randf_range(0.0, TAU)
				var escala_factor = rng.randf_range(esc_range.x, esc_range.y)
				var escala = Vector3(escala_factor, escala_factor, escala_factor)

				var t = Transform3D()
				t = t.scaled(escala)
				t = t.rotated(Vector3.UP, rot_y)
				t.origin = pos

				transforms_generados[idx] = t
				idx += 1
	else:
		# Distribución puramente aleatoria
		for i in range(count):
			var pos_x = rng.randf_range(-half_x, half_x)
			var pos_z = rng.randf_range(-half_z, half_z)
			var pos = Vector3(pos_x, 0.0, pos_z)

			var rot_y = rng.randf_range(0.0, TAU)
			var escala_factor = rng.randf_range(esc_range.x, esc_range.y)
			var escala = Vector3(escala_factor, escala_factor, escala_factor)

			var t = Transform3D()
			t = t.scaled(escala)
			t = t.rotated(Vector3.UP, rot_y)
			t.origin = pos

			transforms_generados[i] = t

	if Engine.is_editor_hint():
		var custom_borde_auto: PackedColorArray = _calcular_custom_data_bordes(transforms_generados)
		multimesh.instance_count = count
		for i in range(count):
			multimesh.set_instance_transform(i, transforms_generados[i])
			multimesh.set_instance_custom_data(i, custom_borde_auto[i])
		var aabb_calc = AABB(Vector3(-half_x - 1.0, -1.0, -half_z - 1.0), Vector3(area.x + 2.0, (alto_pasto if alto_pasto != null else 0.5) * 2.0 + 2.0, area.y + 2.0))
		multimesh.custom_aabb = aabb_calc
		custom_aabb = aabb_calc
	else:
		_construir_chunks_runtime(transforms_generados, mesh_a_usar)
	_construir_flores(transforms_generados)

# ==============================================================================
# MÉTODOS DEL PINCEL 3D (Pintar, Borrar, Limpiar)
# ==============================================================================

## Obtiene la altura y normal exacta sobre la cara triangular de la isla bajo una coordenada de mundo.
## Garantiza que lo que se pinta en el visor 3D se asiente en la superficie con 0 mm de error.
func _obtener_info_superficie_en(pos_mundo: Vector3, normal_defecto: Vector3) -> Dictionary:
	var islas: Array[Node] = _obtener_islas_escena()
	var mejor_isla: Node = null
	var menor_dist_vert: float = 99999.0
	var mejor_info: Dictionary = {}

	for isla in islas:
		if not is_instance_valid(isla) or not isla.is_inside_tree():
			continue
		var p_loc: Vector3 = isla.global_transform.affine_inverse() * pos_mundo
		var pos_xz := Vector2(p_loc.x, p_loc.z)
		if isla.has_method("tiene_punto_en_superficie") and isla.tiene_punto_en_superficie(pos_xz):
			var h_calc: float = 0.0
			var norm_isla: Vector3 = Vector3.UP
			var dist_borde: float = 999.0
			var dir_afuera := Vector2(1.0, 0.0)

			if isla.has_method("evaluar_punto_malla_superficie"):
				var info: Dictionary = isla.evaluar_punto_malla_superficie(pos_xz)
				dist_borde = float(info.get("dist_borde", 999.0))
				if dist_borde < -0.15:
					continue
				h_calc = float(info.get("altura", p_loc.y))
				norm_isla = info.get("normal", Vector3.UP)
				dir_afuera = info.get("dir_afuera", Vector2(1.0, 0.0))
			elif isla.has_method("calcular_altura_en"):
				h_calc = float(isla.calcular_altura_en(pos_xz))
				norm_isla = isla.calcular_normal_superficie_en(pos_xz) if isla.has_method("calcular_normal_superficie_en") else Vector3.UP

			var pt_mundo: Vector3 = isla.global_transform * Vector3(pos_xz.x, h_calc, pos_xz.y)
			var d_vert: float = absf(pos_mundo.y - pt_mundo.y)
			if d_vert < menor_dist_vert:
				menor_dist_vert = d_vert
				mejor_isla = isla
				var norm_mundo: Vector3 = (isla.global_transform.basis * norm_isla).normalized()
				mejor_info = {
					"isla": isla,
					"pos_mundo": pt_mundo,
					"normal_mundo": norm_mundo,
					"dist_borde": dist_borde,
					"dir_afuera": dir_afuera
				}

	if mejor_isla != null and menor_dist_vert < 3.5:
		return mejor_info

	return {
		"isla": null,
		"pos_mundo": pos_mundo,
		"normal_mundo": normal_defecto,
		"dist_borde": 999.0,
		"dir_afuera": Vector2(1.0, 0.0)
	}


## Agrega un conjunto de briznas con posiciones y normales ya verificadas en superficie
func _calcular_factor_altura_camino_en(isla: Node, pos_mundo: Vector3) -> float:
	if not bajar_altura_cerca_camino or not is_instance_valid(isla) or not isla.has_method("calcular_factor_altura_cerca_camino"):
		return 1.0
	return float(isla.calcular_factor_altura_cerca_camino(pos_mundo, margen_altura_camino, altura_minima_camino))


func agregar_instancias_pintadas(posiciones_mundo: Array[Vector3], normales_mundo: Array[Vector3], plataforma_ids_nuevas: PackedInt32Array = PackedInt32Array()) -> void:
	if modo_distribucion != 0:
		modo_distribucion = 0

	_asegurar_datos_editables()

	var esc_range = variacion_escala if variacion_escala != null else Vector2(0.65, 1.25)
	var rng = RandomNumberGenerator.new()
	rng.randomize()

	var cos_max = cos(deg_to_rad(pendiente_maxima))
	var rad_max_pend = deg_to_rad(pendiente_maxima)
	var nuevas_instancias: Array[Transform3D] = []

	var inv_xf_pasto = global_transform.affine_inverse()
	var inv_basis = global_transform.basis.inverse() if alinear_con_superficie else Basis()
	var usar_plat_ids: bool = plataforma_ids_nuevas.size() == posiciones_mundo.size()

	for i in range(posiciones_mundo.size()):
		var norm_m = normales_mundo[i]
		# Filtro estricto: no colocar briznas en paredes, riscos ni pendientes excesivas
		if norm_m.dot(Vector3.UP) < cos_max:
			continue

		var plat_id: int = plataforma_ids_nuevas[i] if usar_plat_ids else -1
		if plat_id >= 0 and _es_id_plataforma_bloqueado(plat_id):
			continue

		var pos_m = posiciones_mundo[i]
		var info_sup = _obtener_info_superficie_en(pos_m, norm_m)
		if info_sup.isla != null:
			pos_m = info_sup.pos_mundo
			norm_m = info_sup.normal_mundo
			if plat_id == -1:
				var ruta_isla := obtener_ruta_plataforma(info_sup.isla)
				if not ruta_isla.is_empty():
					if es_plataforma_bloqueada(ruta_isla):
						continue
					plat_id = obtener_o_crear_id_plataforma(ruta_isla)

		var local_pos = inv_xf_pasto * pos_m
		var local_norm = (inv_basis * norm_m).normalized() if alinear_con_superficie else Vector3.UP

		var rot_y = rng.randf_range(0.0, TAU)
		var factor_esc = rng.randf_range(esc_range.x, esc_range.y)
		var factor_alt = _calcular_factor_altura_camino_en(info_sup.isla, pos_m)
		var factor_xz = lerpf(1.0, factor_alt, 0.45)
		var escala = Vector3(factor_esc * factor_xz, factor_esc * factor_alt, factor_esc * factor_xz)

		var t = Transform3D()
		if alinear_con_superficie and abs(local_norm.dot(Vector3.UP)) < 0.999:
			var norm_suave: Vector3 = local_norm.lerp(Vector3.UP, 0.35).normalized()
			var eje_rot = Vector3.UP.cross(norm_suave).normalized()
			var angulo_rot = minf(Vector3.UP.angle_to(norm_suave), rad_max_pend * 0.65)
			if eje_rot.length_squared() > 0.001:
				t = t.rotated(eje_rot, angulo_rot)

		t = t.rotated_local(Vector3.UP, rot_y)
		t = t.scaled_local(escala)
		t.origin = local_pos - local_norm * enterramiento_raiz

		datos_pasto_pintado.append(t)
		plataformas_pasto_pintado.append(plat_id)
		nuevas_instancias.append(t)

	if not nuevas_instancias.is_empty():
		_datos_modificados = true
		_anadir_instancias_incrementales(nuevas_instancias)


func _escribir_instancia_en_buffer(buf: PackedFloat32Array, index: int, t: Transform3D, c: Color) -> void:
	var base: int = index * 16
	# Fila 0
	buf[base + 0] = t.basis.x.x
	buf[base + 1] = t.basis.y.x
	buf[base + 2] = t.basis.z.x
	buf[base + 3] = t.origin.x
	# Fila 1
	buf[base + 4] = t.basis.x.y
	buf[base + 5] = t.basis.y.y
	buf[base + 6] = t.basis.z.y
	buf[base + 7] = t.origin.y
	# Fila 2
	buf[base + 8] = t.basis.x.z
	buf[base + 9] = t.basis.y.z
	buf[base + 10] = t.basis.z.z
	buf[base + 11] = t.origin.z
	# Fila 3 (Curvatura y dirección al borde)
	buf[base + 12] = c.r
	buf[base + 13] = c.g
	buf[base + 14] = c.b
	buf[base + 15] = c.a


func _copiar_instancia_en_buffer(buf: PackedFloat32Array, dest_index: int, src_index: int) -> void:
	var dest_base: int = dest_index * 16
	var src_base: int = src_index * 16
	for k in range(16):
		buf[dest_base + k] = buf[src_base + k]


func _reconstruir_grid_espacial() -> void:
	_grid_instancias.clear()
	var total: int = datos_pasto_pintado.size()
	for i in range(total):
		var pos: Vector3 = datos_pasto_pintado[i].origin
		var cx: int = int(floor(pos.x / GRID_CELL_SIZE))
		var cz: int = int(floor(pos.z / GRID_CELL_SIZE))
		var key := Vector2i(cx, cz)
		if not _grid_instancias.has(key):
			_grid_instancias[key] = []
		_grid_instancias[key].append(i)
	_grid_valido = true


func _agregar_instancia_a_grid(idx: int, pos: Vector3) -> void:
	if not _grid_valido:
		return
	var cx: int = int(floor(pos.x / GRID_CELL_SIZE))
	var cz: int = int(floor(pos.z / GRID_CELL_SIZE))
	var key := Vector2i(cx, cz)
	if not _grid_instancias.has(key):
		_grid_instancias[key] = []
	_grid_instancias[key].append(idx)


func _actualizar_indice_en_grid(viejo_idx: int, nuevo_idx: int, pos: Vector3) -> void:
	if not _grid_valido:
		return
	var cx: int = int(floor(pos.x / GRID_CELL_SIZE))
	var cz: int = int(floor(pos.z / GRID_CELL_SIZE))
	var key := Vector2i(cx, cz)
	if _grid_instancias.has(key):
		var arr: Array = _grid_instancias[key]
		var pos_in_arr: int = arr.find(viejo_idx)
		if pos_in_arr != -1:
			arr[pos_in_arr] = nuevo_idx


func _remover_indice_de_grid(idx: int, pos: Vector3) -> void:
	if not _grid_valido:
		return
	var cx: int = int(floor(pos.x / GRID_CELL_SIZE))
	var cz: int = int(floor(pos.z / GRID_CELL_SIZE))
	var key := Vector2i(cx, cz)
	if _grid_instancias.has(key):
		var arr: Array = _grid_instancias[key]
		var pos_in_arr: int = arr.find(idx)
		if pos_in_arr != -1:
			arr.remove_at(pos_in_arr)


func obtener_posiciones_en_radio(centro_local: Vector3, radio: float) -> Array[Vector3]:
	var res: Array[Vector3] = []
	var total: int = datos_pasto_pintado.size()
	if total == 0:
		return res
	if not _grid_valido:
		_reconstruir_grid_espacial()

	var min_cx: int = int(floor((centro_local.x - radio) / GRID_CELL_SIZE))
	var max_cx: int = int(floor((centro_local.x + radio) / GRID_CELL_SIZE))
	var min_cz: int = int(floor((centro_local.z - radio) / GRID_CELL_SIZE))
	var max_cz: int = int(floor((centro_local.z + radio) / GRID_CELL_SIZE))
	var r2: float = radio * radio

	var vistos: Dictionary = {}
	for cx in range(min_cx, max_cx + 1):
		for cz in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if _grid_instancias.has(key):
				for idx in _grid_instancias[key]:
					if not vistos.has(idx) and idx < total:
						vistos[idx] = true
						var p: Vector3 = datos_pasto_pintado[idx].origin
						var dx: float = p.x - centro_local.x
						var dz: float = p.z - centro_local.z
						if (dx * dx + dz * dz) <= r2:
							res.append(p)
	return res


func _sincronizar_buffer_desde_multimesh_o_datos() -> void:
	var total: int = datos_pasto_pintado.size()
	if multimesh != null and multimesh.use_custom_data and multimesh.instance_count == total and multimesh.buffer.size() == total * 16:
		_buffer_pintado = multimesh.buffer.duplicate()
	else:
		_actualizar_multimesh_pintado()
		return
	if not _grid_valido:
		_reconstruir_grid_espacial()


func _anadir_instancias_incrementales(nuevas: Array[Transform3D]) -> void:
	if nuevas.is_empty():
		return
	_datos_modificados = true
	_indices_por_isla.clear()

	if not Engine.is_editor_hint():
		_actualizar_multimesh_pintado()
		return

	if multimesh == null:
		generar()
		return

	if not multimesh.use_custom_data:
		_actualizar_multimesh_pintado()
		return

	var total_actual: int = datos_pasto_pintado.size()
	var k: int = nuevas.size()
	var count_anterior: int = total_actual - k

	if _buffer_pintado.size() != count_anterior * 16:
		_sincronizar_buffer_desde_multimesh_o_datos()
		if _buffer_pintado.size() == total_actual * 16:
			return

	if not _grid_valido:
		_reconstruir_grid_espacial()

	# Calcular curvatura SOLO para las K nuevas instancias (ultrarrápido O(K))
	var custom_nuevas: PackedColorArray = _calcular_custom_data_bordes(nuevas)

	# Ampliar buffer y escribir las nuevas instancias
	_buffer_pintado.resize(total_actual * 16)
	for i in range(k):
		var dest_idx: int = count_anterior + i
		var t: Transform3D = nuevas[i]
		_escribir_instancia_en_buffer(_buffer_pintado, dest_idx, t, custom_nuevas[i])
		_agregar_instancia_a_grid(dest_idx, t.origin)
		custom_aabb = custom_aabb.expand(t.origin)

	# Actualizar MultiMesh en una única llamada C++
	multimesh.instance_count = total_actual
	multimesh.buffer = _buffer_pintado
	multimesh.custom_aabb = custom_aabb


## Pinta un conjunto de briznas según la forma del pincel (Círculo, Cuadrado, Triángulo)
func pintar_en_posicion(pos_mundo: Vector3, normal_mundo: Vector3) -> void:
	var cos_max = cos(deg_to_rad(pendiente_maxima))
	if normal_mundo.dot(Vector3.UP) < cos_max:
		return # No pintar sobre paredes, riscos o esquinas pronunciadas

	if modo_distribucion != 0:
		modo_distribucion = 0 # Cambiar automáticamente a modo manual al pintar

	_asegurar_datos_editables()

	var local_center = to_local(pos_mundo)
	var esc_range = variacion_escala if variacion_escala != null else Vector2(0.65, 1.25)
	var radio = max(0.1, radio_pincel)
	var densidad = max(1, densidad_pincel)

	# Adaptar la cantidad de briznas al área geométrica real (m²) con tope de seguridad
	var r2 = radio * radio
	var area_forma: float = PI * r2
	match forma_pincel:
		1: area_forma = 4.0 * r2
		2: area_forma = 1.299038 * r2
		3: area_forma = 0.75 * PI * r2
		4: area_forma = r2
		_: area_forma = PI * r2

	var cantidad = clampi(int(round(densidad * area_forma)), 1, 30000)

	var rng = RandomNumberGenerator.new()
	rng.randomize()

	var dist_min = distancia_minima_repintar
	if dist_min <= 0.0:
		dist_min = clampf(0.85 / sqrt(maxf(1.0, float(densidad))), 0.02, 1.5)
	var dist_min_sq = dist_min * dist_min

	# Rejilla local ultra-rápida para "No Repintar" O(1)
	var cell_size = maxf(0.15, dist_min)
	var grid_local: Dictionary = {}
	if evitar_repintar and not datos_pasto_pintado.is_empty():
		var r_query = radio + dist_min + 0.5
		var existentes_cercanas = obtener_posiciones_en_radio(local_center, r_query)
		for p in existentes_cercanas:
			var cx = int(floor(p.x / cell_size))
			var cz = int(floor(p.z / cell_size))
			var key = Vector2i(cx, cz)
			if not grid_local.has(key):
				grid_local[key] = []
			grid_local[key].append(Vector2(p.x, p.z))

	var rad_max_pend = deg_to_rad(pendiente_maxima)
	var nuevas_instancias: Array[Transform3D] = []

	for _i in range(cantidad):
		var offset_2d = _generar_offset_forma(rng, radio, forma_pincel)
		var pos_instancia = local_center + Vector3(offset_2d.x, 0.0, offset_2d.y)
		var pos_m = to_global(pos_instancia)
		var norm_m = normal_mundo

		# Asentar directamente sobre la malla triangular exacta de la isla
		var info_sup = _obtener_info_superficie_en(pos_m, norm_m)
		if info_sup.isla == null:
			continue # Ignorar puntos que caen en el vacío fuera de la isla
		pos_m = info_sup.pos_mundo
		norm_m = info_sup.normal_mundo
		pos_instancia = to_local(pos_m)

		if evitar_repintar and not grid_local.is_empty():
			var cx = int(floor(pos_instancia.x / cell_size))
			var cz = int(floor(pos_instancia.z / cell_size))
			var ocupado = false
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var key = Vector2i(cx + dx, cz + dz)
					if grid_local.has(key):
						for p2 in grid_local[key]:
							if (p2.x - pos_instancia.x) * (p2.x - pos_instancia.x) + (p2.y - pos_instancia.z) * (p2.y - pos_instancia.z) < dist_min_sq:
								ocupado = true
								break
					if ocupado:
						break
				if ocupado:
					break
			if ocupado:
				continue

		var local_normal = (global_transform.basis.inverse() * norm_m).normalized() if alinear_con_superficie else Vector3.UP

		var rot_y = rng.randf_range(0.0, TAU)
		var factor_esc = rng.randf_range(esc_range.x, esc_range.y)
		var factor_alt = _calcular_factor_altura_camino_en(info_sup.isla, pos_m)
		var factor_xz = lerpf(1.0, factor_alt, 0.45)
		var escala = Vector3(factor_esc * factor_xz, factor_esc * factor_alt, factor_esc * factor_xz)

		var t = Transform3D()
		if alinear_con_superficie and abs(local_normal.dot(Vector3.UP)) < 0.999:
			var norm_suave: Vector3 = local_normal.lerp(Vector3.UP, 0.35).normalized()
			var eje_rot = Vector3.UP.cross(norm_suave).normalized()
			var angulo_rot = minf(Vector3.UP.angle_to(norm_suave), rad_max_pend * 0.65)
			if eje_rot.length_squared() > 0.001:
				t = t.rotated(eje_rot, angulo_rot)

		t = t.rotated_local(Vector3.UP, rot_y)
		t = t.scaled_local(escala)
		t.origin = pos_instancia - local_normal * enterramiento_raiz

		datos_pasto_pintado.append(t)
		var plat_id_p: int = -1
		if info_sup.isla != null:
			var r_isla := obtener_ruta_plataforma(info_sup.isla)
			if not r_isla.is_empty():
				plat_id_p = obtener_o_crear_id_plataforma(r_isla)
		plataformas_pasto_pintado.append(plat_id_p)
		nuevas_instancias.append(t)

		if evitar_repintar:
			var cx_new = int(floor(pos_instancia.x / cell_size))
			var cz_new = int(floor(pos_instancia.z / cell_size))
			var key_new = Vector2i(cx_new, cz_new)
			if not grid_local.has(key_new):
				grid_local[key_new] = []
			grid_local[key_new].append(Vector2(pos_instancia.x, pos_instancia.z))

	if not nuevas_instancias.is_empty():
		_datos_modificados = true
		_anadir_instancias_incrementales(nuevas_instancias)


## Borra las briznas que se encuentren dentro del área de la forma en la posición dada
func borrar_en_posicion(pos_mundo: Vector3, radio_borrado: float) -> void:
	if modo_distribucion != 0:
		return
	_asegurar_datos_editables()
	var total_actual: int = datos_pasto_pintado.size()
	if total_actual == 0:
		return

	if not _grid_valido:
		_reconstruir_grid_espacial()

	if _buffer_pintado.size() != total_actual * 16:
		_sincronizar_buffer_desde_multimesh_o_datos()

	var local_center: Vector3 = to_local(pos_mundo)
	var min_cx: int = int(floor((local_center.x - radio_borrado) / GRID_CELL_SIZE))
	var max_cx: int = int(floor((local_center.x + radio_borrado) / GRID_CELL_SIZE))
	var min_cz: int = int(floor((local_center.z - radio_borrado) / GRID_CELL_SIZE))
	var max_cz: int = int(floor((local_center.z + radio_borrado) / GRID_CELL_SIZE))

	var candidatos_set: Dictionary = {}
	for cx in range(min_cx, max_cx + 1):
		for cz in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if _grid_instancias.has(key):
				for idx in _grid_instancias[key]:
					candidatos_set[idx] = true

	if candidatos_set.is_empty():
		return

	var indices_a_borrar: Array[int] = []
	for idx in candidatos_set.keys():
		if idx >= total_actual:
			continue
		if idx < plataformas_pasto_pintado.size() and _es_id_plataforma_bloqueado(plataformas_pasto_pintado[idx]):
			continue
		var t: Transform3D = datos_pasto_pintado[idx]
		var offset := Vector2(t.origin.x - local_center.x, t.origin.z - local_center.z)
		if _esta_dentro_de_forma(offset, radio_borrado, forma_pincel):
			indices_a_borrar.append(idx)

	if indices_a_borrar.is_empty():
		return

	_eliminar_indices_swap_remove(indices_a_borrar)

func _eliminar_indices_swap_remove(indices_a_borrar: Array[int]) -> void:
	if indices_a_borrar.is_empty():
		return
	var total_actual: int = datos_pasto_pintado.size()
	if _buffer_pintado.size() != total_actual * 16:
		_sincronizar_buffer_desde_multimesh_o_datos()

	indices_a_borrar.sort()
	var current_count: int = total_actual
	var tiene_plat_ids: bool = plataformas_pasto_pintado.size() == total_actual

	for i in range(indices_a_borrar.size() - 1, -1, -1):
		var idx: int = indices_a_borrar[i]
		if idx < 0 or idx >= current_count:
			continue
		var last_idx: int = current_count - 1
		var pos_borrada: Vector3 = datos_pasto_pintado[idx].origin
		_remover_indice_de_grid(idx, pos_borrada)

		if idx < last_idx:
			var t_last: Transform3D = datos_pasto_pintado[last_idx]
			datos_pasto_pintado[idx] = t_last
			if tiene_plat_ids:
				plataformas_pasto_pintado[idx] = plataformas_pasto_pintado[last_idx]
			if _buffer_pintado.size() == total_actual * 16:
				_copiar_instancia_en_buffer(_buffer_pintado, idx, last_idx)
			_actualizar_indice_en_grid(last_idx, idx, t_last.origin)

		current_count -= 1

	datos_pasto_pintado.resize(current_count)
	if tiene_plat_ids:
		plataformas_pasto_pintado.resize(current_count)
	if _buffer_pintado.size() >= current_count * 16:
		_buffer_pintado.resize(current_count * 16)
	_indices_por_isla.clear()
	_datos_modificados = true

	if multimesh != null:
		multimesh.instance_count = current_count
		if current_count > 0:
			if _buffer_pintado.size() == current_count * 16:
				multimesh.buffer = _buffer_pintado
			else:
				_actualizar_multimesh_pintado()
		else:
			multimesh.custom_aabb = AABB()
			custom_aabb = AABB()


## Elimina automáticamente todas las briznas que hayan quedado pintadas en paredes verticales, esquinas o riscos.
func limpiar_pasto_en_pendientes(angulo_max: float = -1.0) -> int:
	var ang = angulo_max if angulo_max > 0.0 else pendiente_maxima
	var cos_min = cos(deg_to_rad(ang))
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return 0

	var datos_filtrados: Array[Transform3D] = []
	var plats_filtradas: PackedInt32Array = PackedInt32Array()
	var tiene_plats: bool = plataformas_pasto_pintado.size() == datos_pasto_pintado.size()
	var eliminadas = 0

	# Buscar islas flotantes en la escena para comprobar cota de superficie superior
	var islas: Array[Node] = []
	var n_actual = get_parent()
	while n_actual != null and n_actual != get_tree().root:
		if n_actual.has_method("calcular_altura_en"):
			islas.append(n_actual)
			break
		n_actual = n_actual.get_parent()

	if islas.is_empty() and get_tree() != null:
		for n in get_tree().get_nodes_in_group("islas"):
			if n.has_method("calcular_altura_en"):
				islas.append(n)
	if islas.is_empty() and get_parent() != null:
		for hijo in get_parent().get_children():
			if hijo.has_method("calcular_altura_en") and not islas.has(hijo):
				islas.append(hijo)
		for desc in get_parent().find_children("*", "", true, false):
			if desc.has_method("calcular_altura_en") and not islas.has(desc):
				islas.append(desc)

	for i_idx in range(datos_pasto_pintado.size()):
		var t: Transform3D = datos_pasto_pintado[i_idx]
		var es_invalida = false

		# 1. Comprobar inclinación de la brizna (en espacio global)
		var up_brizna = (global_transform.basis * t.basis.y).normalized()
		if up_brizna.dot(Vector3.UP) < cos_min:
			es_invalida = true

		# 2. Comprobar si cayó en el cuerpo rocoso inferior de una isla
		if not es_invalida and not islas.is_empty():
			var pos_mundo = to_global(t.origin)
			for isla in islas:
				var pos_loc_isla = isla.to_local(pos_mundo)
				var r_max_isla = maxf(isla.ancho, isla.largo) * 0.75 if ("ancho" in isla) else 50.0
				if Vector2(pos_loc_isla.x, pos_loc_isla.z).length() <= r_max_isla:
					var h_sup = isla.calcular_altura_en(Vector2(pos_loc_isla.x, pos_loc_isla.z))
					if pos_loc_isla.y < h_sup - 0.25:
						es_invalida = true
						break

		if es_invalida:
			eliminadas += 1
		else:
			datos_filtrados.append(t)
			if tiene_plats:
				plats_filtradas.append(plataformas_pasto_pintado[i_idx])

	if eliminadas > 0:
		datos_pasto_pintado = datos_filtrados
		if tiene_plats:
			plataformas_pasto_pintado = plats_filtradas
		_indices_por_isla.clear()
		_datos_modificados = true
		_actualizar_multimesh_pintado()
		print("[GeneradorPasto] Se limpiaron con éxito %d briznas en paredes y esquinas (pendiente > %.1f°)." % [eliminadas, ang])

	return eliminadas


## Obtiene de forma indexada O(1) los índices de las instancias de pasto pertenecientes a una isla
func _obtener_indices_de_isla(isla: Node) -> Array:
	if _indices_por_isla.has(isla):
		return _indices_por_isla[isla]

	var indices: Array = []
	if not is_instance_valid(isla) or datos_pasto_pintado.is_empty():
		return indices

	var mat_pasto_a_isla: Transform3D
	if is_inside_tree() and isla.is_inside_tree():
		mat_pasto_a_isla = isla.global_transform.affine_inverse() * global_transform
	elif get_parent() == isla:
		mat_pasto_a_isla = transform
	else:
		mat_pasto_a_isla = isla.transform.affine_inverse() * transform

	var perim_ant: Array = isla._perimetro_pts_anterior if ("_perimetro_pts_anterior" in isla) else []
	var max_r_ant: float = 0.0
	for p_ant in perim_ant:
		var r_a: float = Vector2(p_ant.x, p_ant.z).length()
		if r_a > max_r_ant:
			max_r_ant = r_a

	var radio_x: float = maxf((float(isla.ancho) * 0.5 * 1.35) if ("ancho" in isla) else 50.0, max_r_ant * 1.25)
	var radio_z: float = maxf((float(isla.largo) * 0.5 * 1.35) if ("largo" in isla) else 50.0, max_r_ant * 1.25)
	var rx_sq: float = radio_x * radio_x
	var rz_sq: float = radio_z * radio_z
	var prof_roca: float = float(isla.profundidad_roca) if ("profundidad_roca" in isla) else 10.0
	var alt_sup: float = float(isla.altura_superficie) if ("altura_superficie" in isla) else 0.0
	var alt_max: float = float(isla.altura_montana) if ("altura_montana" in isla) else 10.0
	var tiene_calc_h: bool = isla.has_method("calcular_altura_en")
	var tiene_estimar: bool = isla.has_method("_estimar_radio_en_angulo")

	var tiene_eval_malla: bool = isla.has_method("evaluar_punto_malla_superficie")

	if not _grid_valido:
		_reconstruir_grid_espacial()

	var mat_isla_a_pasto: Transform3D = mat_pasto_a_isla.affine_inverse()
	var y_min_isla: float = -prof_roca * 0.7
	var y_max_isla: float = alt_sup + alt_max + 15.0
	var p_min_x: float = INF
	var p_max_x: float = -INF
	var p_min_z: float = INF
	var p_max_z: float = -INF
	for sx in [-radio_x, radio_x]:
		for sy in [y_min_isla, y_max_isla]:
			for sz in [-radio_z, radio_z]:
				var c_pasto: Vector3 = mat_isla_a_pasto * Vector3(sx, sy, sz)
				if c_pasto.x < p_min_x: p_min_x = c_pasto.x
				if c_pasto.x > p_max_x: p_max_x = c_pasto.x
				if c_pasto.z < p_min_z: p_min_z = c_pasto.z
				if c_pasto.z > p_max_z: p_max_z = c_pasto.z

	var cx0: int = int(floor(p_min_x / GRID_CELL_SIZE))
	var cx1: int = int(floor(p_max_x / GRID_CELL_SIZE))
	var cz0: int = int(floor(p_min_z / GRID_CELL_SIZE))
	var cz1: int = int(floor(p_max_z / GRID_CELL_SIZE))
	var tiene_en_sup: bool = isla.has_method("tiene_punto_en_superficie")

	for cx in range(cx0, cx1 + 1):
		for cz in range(cz0, cz1 + 1):
			var ck := Vector2i(cx, cz)
			if not _grid_instancias.has(ck):
				continue
			var bucket: Array = _grid_instancias[ck]
			for i_var in bucket:
				var i: int = int(i_var)
				var t: Transform3D = datos_pasto_pintado[i]
				var p_isla: Vector3 = mat_pasto_a_isla * t.origin
				if absf(p_isla.x) > radio_x or absf(p_isla.z) > radio_z:
					continue
				if p_isla.y < y_min_isla or p_isla.y > y_max_isla:
					continue
				var pos_xz := Vector2(p_isla.x, p_isla.z)
				var dentro: bool = false
				if tiene_en_sup:
					dentro = isla.tiene_punto_en_superficie(pos_xz)
				elif not perim_ant.is_empty() and tiene_estimar:
					var ang_p: float = atan2(pos_xz.y, pos_xz.x)
					var r_ant: float = float(isla._estimar_radio_en_angulo(ang_p, perim_ant))
					if pos_xz.length() <= r_ant + 0.15:
						dentro = true
				elif (pos_xz.x * pos_xz.x) / rx_sq + (pos_xz.y * pos_xz.y) / rz_sq <= 1.0:
					dentro = true
				if not dentro:
					continue
				if tiene_eval_malla:
					var info_chk: Dictionary = isla.evaluar_punto_malla_superficie(pos_xz)
					var d_borde: float = float(info_chk.get("dist_borde", 999.0))
					if d_borde < -0.15:
						continue
					var h_malla: float = float(info_chk.get("altura", 0.0))
					if absf(p_isla.y - h_malla) > 1.25:
						continue
				elif tiene_calc_h:
					var h: float = float(isla.calcular_altura_en(pos_xz))
					if absf(p_isla.y - h) > 1.25:
						continue
				indices.append(i)

	_indices_por_isla[isla] = indices
	return indices


## Mueve y rota automáticamente las briznas de pasto que pertenecen a una isla cuando ésta se desplaza.
## Elimina completamente el problema del "pasto flotante" en el editor y en gameplay.
func mover_pasto_con_isla(isla: Node, ant: Transform3D, act: Transform3D) -> int:
	if modo_distribucion != 0:
		return 0
	if not is_instance_valid(isla) or isla == self:
		return 0
	if isla.is_ancestor_of(self):
		return 0
	if not is_inside_tree() or not isla.is_inside_tree():
		return 0
	if ant.is_equal_approx(act):
		return 0

	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return 0

	var delta_local = global_transform.affine_inverse() * act * ant.affine_inverse() * global_transform
	var indices = _obtener_indices_de_isla(isla)
	if indices.is_empty():
		return 0

	var inv_cell: float = 1.0 / GRID_CELL_SIZE
	for idx in indices:
		var t_ant: Transform3D = datos_pasto_pintado[idx]
		var t_nuevo: Transform3D = delta_local * t_ant
		datos_pasto_pintado[idx] = t_nuevo
		if multimesh != null and idx < multimesh.instance_count:
			multimesh.set_instance_transform(idx, t_nuevo)
		if _grid_valido:
			var cx0: int = int(floor(t_ant.origin.x * inv_cell))
			var cz0: int = int(floor(t_ant.origin.z * inv_cell))
			var cx1: int = int(floor(t_nuevo.origin.x * inv_cell))
			var cz1: int = int(floor(t_nuevo.origin.z * inv_cell))
			if cx0 != cx1 or cz0 != cz1:
				_remover_indice_de_grid(idx, t_ant.origin)
				_agregar_instancia_a_grid(idx, t_nuevo.origin)

	_datos_modificados = true
	return indices.size()


## Adapta dinámicamente la altura (Y), el radio perimetral y la orientación de las briznas pintadas
## a la malla triangular real y forma/tamaño de una isla, actualizando también la curvatura de sus bordes.
func adaptar_a_superficie_isla(isla: Node, centro_afectado: Vector2 = Vector2.INF, radio_afectado: float = -1.0) -> int:
	if modo_distribucion != 0:
		return 0
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return 0
	if not is_instance_valid(isla) or not isla.has_method("calcular_altura_en"):
		return 0

	var usar_filtro_trazo: bool = (radio_afectado > 0.0 and centro_afectado.x != INF)
	if not usar_filtro_trazo:
		_indices_por_isla.erase(isla)

	var indices: Array = _obtener_indices_de_isla(isla)
	if indices.is_empty():
		return 0

	# 1. Precomputar matrices de transformación entre el generador de pasto y la isla
	var mat_pasto_a_isla: Transform3D
	if is_inside_tree() and isla.is_inside_tree():
		mat_pasto_a_isla = isla.global_transform.affine_inverse() * global_transform
	elif get_parent() == isla:
		mat_pasto_a_isla = transform
	else:
		mat_pasto_a_isla = isla.transform.affine_inverse() * transform
	var mat_isla_a_pasto: Transform3D = mat_pasto_a_isla.affine_inverse()
	var basis_isla_a_mundo: Basis = isla.global_transform.basis if (is_inside_tree() and isla.is_inside_tree()) else isla.transform.basis

	var r_stroke_margen: float = radio_afectado + 0.6
	var r_stroke_sq: float = r_stroke_margen * r_stroke_margen

	var min_pasto_x: float = -INF
	var max_pasto_x: float = INF
	var min_pasto_z: float = -INF
	var max_pasto_z: float = INF
	if usar_filtro_trazo:
		var c_pasto: Vector3 = mat_isla_a_pasto * Vector3(centro_afectado.x, 0.0, centro_afectado.y)
		min_pasto_x = c_pasto.x - r_stroke_margen
		max_pasto_x = c_pasto.x + r_stroke_margen
		min_pasto_z = c_pasto.z - r_stroke_margen
		max_pasto_z = c_pasto.z + r_stroke_margen

	# Detectar si la silueta o tamaño de la isla fue modificada explícitamente por el usuario
	var perim_ant: Array = isla._perimetro_pts_anterior if ("_perimetro_pts_anterior" in isla) else []
	var perim_act: Array = isla._perimetro_pts_cache if ("_perimetro_pts_cache" in isla) else []
	var tiene_estimar: bool = isla.has_method("_estimar_radio_en_angulo")
	var tiene_eval_malla: bool = isla.has_method("evaluar_punto_malla_superficie")
	var silueta_modificada_usr: bool = bool(isla._silueta_modificada_por_usuario) if ("_silueta_modificada_por_usuario" in isla) else false
	var silueta_cambio: bool = false
	if silueta_modificada_usr and not usar_filtro_trazo and not perim_ant.is_empty() and not perim_act.is_empty():
		if perim_ant.size() != perim_act.size():
			silueta_cambio = true
		else:
			for k in range(perim_act.size()):
				var p_a: Vector3 = perim_ant[k]
				var p_b: Vector3 = perim_act[k]
				if absf(p_a.x - p_b.x) > 0.005 or absf(p_a.z - p_b.z) > 0.005:
					silueta_cambio = true
					break

	var rot_isla_a_pasto_basis: Basis = mat_isla_a_pasto.basis
	var rad_max_pend: float = deg_to_rad(pendiente_maxima)
	var margen_curva: float = maxf(margen_curvatura_borde, 0.15)
	var eps: float = 0.35
	var adaptadas: int = 0

	for idx in indices:
		var t: Transform3D = datos_pasto_pintado[idx]

		if usar_filtro_trazo:
			if t.origin.x < min_pasto_x or t.origin.x > max_pasto_x or t.origin.z < min_pasto_z or t.origin.z > max_pasto_z:
				continue

		var pos_loc_isla: Vector3 = mat_pasto_a_isla * t.origin

		if usar_filtro_trazo:
			var dx_s: float = pos_loc_isla.x - centro_afectado.x
			var dz_s: float = pos_loc_isla.z - centro_afectado.y
			if (dx_s * dx_s + dz_s * dz_s) > r_stroke_sq:
				continue

		var pos_xz := Vector2(pos_loc_isla.x, pos_loc_isla.z)

		# Si cambió el tamaño o la forma de la isla en el Inspector, escalar proporcionalmente la posición radial de la brizna
		if silueta_cambio and tiene_estimar and pos_xz.length_squared() > 0.0001:
			var ang_r: float = atan2(pos_xz.y, pos_xz.x)
			var r_ant: float = float(isla._estimar_radio_en_angulo(ang_r, perim_ant))
			var r_nue: float = float(isla._estimar_radio_en_angulo(ang_r, perim_act))
			if r_ant > 0.05 and r_nue > 0.05:
				pos_xz *= (r_nue / r_ant)

		var h_calc: float = 0.0
		var nueva_norm_isla: Vector3 = Vector3.UP
		var dist_al_borde: float = 999.0
		var dir_afuera_isla := Vector2(1.0, 0.0)

		if tiene_eval_malla:
			var info_malla: Dictionary = isla.evaluar_punto_malla_superficie(pos_xz)
			var t_rad: float = float(info_malla.get("t_radial", 0.5))
			# Solo si la silueta cambió y una brizna quedó fuera de la cuerda, reubicarla dentro del borde
			if silueta_cambio and t_rad > 0.992:
				var jitter_borde: float = float((idx * 73) % 29) / 29.0
				var t_objetivo: float = 0.955 + jitter_borde * 0.032
				pos_xz *= (t_objetivo / maxf(t_rad, 0.001))
				info_malla = isla.evaluar_punto_malla_superficie(pos_xz)

			h_calc = float(info_malla.get("altura", 0.0))
			nueva_norm_isla = info_malla.get("normal", Vector3.UP)
			dist_al_borde = float(info_malla.get("dist_borde", 999.0))
			if dist_al_borde < -0.15:
				continue
			if absf(pos_loc_isla.y - h_calc) > 1.25:
				continue
			# Micro-variación radial determinista para que la transición de curvatura no forme una línea rígida
			var jitter_curva: float = (float((idx * 53) % 37) / 37.0 - 0.5) * (margen_curva * 0.28)
			dist_al_borde += jitter_curva
		else:
			h_calc = float(isla.calcular_altura_en(pos_xz))
			if absf(pos_loc_isla.y - h_calc) > 1.25:
				continue
			var h_x1: float = float(isla.calcular_altura_en(pos_xz + Vector2(eps, 0.0)))
			var h_z1: float = float(isla.calcular_altura_en(pos_xz + Vector2(0.0, eps)))
			var dx: float = (h_x1 - h_calc) / eps
			var dz: float = (h_z1 - h_calc) / eps
			nueva_norm_isla = Vector3(-dx, 1.0, -dz).normalized()

		var pos_sup_isla := Vector3(pos_xz.x, h_calc, pos_xz.y)
		var pt_isla_enraizado: Vector3 = pos_sup_isla - nueva_norm_isla * enterramiento_raiz
		var nueva_pos_local: Vector3 = mat_isla_a_pasto * pt_isla_enraizado

		var local_norm: Vector3 = (rot_isla_a_pasto_basis * nueva_norm_isla).normalized()
		var escala_actual: Vector3 = t.basis.get_scale()

		var fwd_x: float = t.basis.z.x
		var fwd_z: float = t.basis.z.z
		if fwd_x * fwd_x + fwd_z * fwd_z < 0.0001:
			fwd_x = t.basis.x.z
			fwd_z = -t.basis.x.x
		var ang_yaw: float = atan2(fwd_x, fwd_z)

		var t_nuevo := Transform3D()
		if alinear_con_superficie and absf(local_norm.dot(Vector3.UP)) < 0.999:
			var norm_suave: Vector3 = local_norm.lerp(Vector3.UP, 0.35).normalized()
			var eje_tilt: Vector3 = Vector3.UP.cross(norm_suave).normalized()
			var ang_tilt: float = minf(Vector3.UP.angle_to(norm_suave), rad_max_pend * 0.65)
			if eje_tilt.length_squared() > 0.001:
				t_nuevo = t_nuevo.rotated(eje_tilt, ang_tilt)

		t_nuevo = t_nuevo.rotated_local(Vector3.UP, ang_yaw)
		t_nuevo = t_nuevo.scaled_local(escala_actual)
		t_nuevo.origin = nueva_pos_local

		var delta_pos_sq: float = (nueva_pos_local - t.origin).length_squared()
		if delta_pos_sq > 0.000001 or absf(pos_loc_isla.y - pt_isla_enraizado.y) > 0.001 or silueta_cambio:
			datos_pasto_pintado[idx] = t_nuevo
			adaptadas += 1
			if multimesh != null and idx < multimesh.instance_count:
				multimesh.set_instance_transform(idx, t_nuevo)

		# Actualizar también el custom_data de curvatura de borde de esta instancia en vivo
		if multimesh != null and multimesh.use_custom_data and idx < multimesh.instance_count:
			var col_borde := Color(0.5, 0.5, 0.0, 0.0)
			if curvar_en_bordes_isla and dist_al_borde <= margen_curva and dist_al_borde >= -0.35:
				var t_b: float = clampf(1.0 - (maxf(dist_al_borde, 0.0) / margen_curva), 0.0, 1.0)
				var peso_b: float = t_b * t_b * (3.0 - 2.0 * t_b)
				if peso_b > 0.001:
					var dir_m: Vector3 = basis_isla_a_mundo * Vector3(dir_afuera_isla.x, 0.0, dir_afuera_isla.y)
					var dir_m_xz := Vector2(dir_m.x, dir_m.z)
					if dir_m_xz.length_squared() > 0.0001:
						dir_m_xz = dir_m_xz.normalized()
					else:
						dir_m_xz = dir_afuera_isla
					col_borde = Color(
						clampf(dir_m_xz.x * 0.5 + 0.5, 0.0, 1.0),
						clampf(dir_m_xz.y * 0.5 + 0.5, 0.0, 1.0),
						peso_b,
						1.0
					)
			multimesh.set_instance_custom_data(idx, col_borde)

	if not usar_filtro_trazo and isla in _islas_con_perimetro_anterior_procesado(isla):
		pass

	if adaptadas > 0:
		_datos_modificados = true

	return adaptadas


func _islas_con_perimetro_anterior_procesado(isla: Node) -> Array:
	if is_instance_valid(isla):
		if "_perimetro_pts_anterior" in isla and "_perimetro_pts_cache" in isla:
			isla._perimetro_pts_anterior = isla._perimetro_pts_cache.duplicate()
		if "_silueta_modificada_por_usuario" in isla:
			isla._silueta_modificada_por_usuario = false
	return []


## Genera un desplazamiento 2D aleatorio uniforme según la forma elegida
func _generar_offset_forma(rng: RandomNumberGenerator, radio: float, forma: int) -> Vector2:
	match forma:
		1: # Cuadrado de lado 2*radio
			return Vector2(rng.randf_range(-radio, radio), rng.randf_range(-radio, radio))
		2: # Triángulo equilátero
			var w = radio * 1.73205
			var v0 = Vector2(0.0, -radio)
			var v1 = Vector2(w * 0.5, radio * 0.5)
			var v2 = Vector2(-w * 0.5, radio * 0.5)
			var u = rng.randf()
			var v = rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			return (1.0 - u - v) * v0 + u * v1 + v * v2
		3: # Corona / Anillo (radio interior = 0.5 * radio)
			var r_in_sq = 0.25 * radio * radio
			var r_out_sq = radio * radio
			var r = sqrt(rng.randf_range(r_in_sq, r_out_sq))
			var theta = rng.randf_range(0.0, TAU)
			return Vector2(cos(theta) * r, sin(theta) * r)
		4: # Sendero / Línea (largo 2*radio, ancho 0.5*radio)
			return Vector2(rng.randf_range(-radio, radio), rng.randf_range(-radio * 0.25, radio * 0.25))
		_: # Círculo (Forma 0 por defecto)
			var r = sqrt(rng.randf()) * radio
			var theta = rng.randf_range(0.0, TAU)
			return Vector2(cos(theta) * r, sin(theta) * r)

## Comprueba si un punto 2D está dentro de la forma geométrica del pincel
func _esta_dentro_de_forma(offset: Vector2, radio: float, forma: int) -> bool:
	match forma:
		1: # Cuadrado
			return abs(offset.x) <= radio and abs(offset.y) <= radio
		2: # Triángulo equilátero
			var w = radio * 1.73205
			var v0 = Vector2(0.0, -radio)
			var v1 = Vector2(w * 0.5, radio * 0.5)
			var v2 = Vector2(-w * 0.5, radio * 0.5)
			var d1 = (offset.x - v1.x) * (v0.y - v1.y) - (offset.y - v1.y) * (v0.x - v1.x)
			var d2 = (offset.x - v2.x) * (v1.y - v2.y) - (offset.y - v2.y) * (v1.x - v2.x)
			var d3 = (offset.x - v0.x) * (v2.y - v0.y) - (offset.y - v0.y) * (v2.x - v0.x)
			var neg = (d1 < 0) or (d2 < 0) or (d3 < 0)
			var pos = (d1 > 0) or (d2 > 0) or (d3 > 0)
			return !(neg and pos)
		3: # Corona / Anillo
			var d_sq = offset.length_squared()
			return d_sq <= radio * radio and d_sq >= 0.25 * radio * radio
		4: # Sendero / Línea
			return abs(offset.x) <= radio and abs(offset.y) <= radio * 0.25
		_: # Círculo
			return offset.length_squared() <= radio * radio


## Elimina todas las instancias pintadas
func limpiar_pasto_pintado() -> void:
	modo_distribucion = 0
	datos_pasto_pintado.clear()
	plataformas_pasto_pintado.clear()
	tabla_plataformas.clear()
	configuracion_plataformas.clear()
	_buffer_pintado.clear()
	_grid_instancias.clear()
	_grid_valido = false
	_indices_por_isla.clear()
	recurso_datos = null
	archivo_datos_pasto = ""
	_datos_modificados = true
	if multimesh:
		multimesh.instance_count = 0
		multimesh.custom_aabb = AABB()
	custom_aabb = AABB()
	notify_property_list_changed()

## Actualiza la visualización del multimesh con las briznas pintadas actuales
func actualizar_multimesh_pintado() -> void:
	_actualizar_multimesh_pintado()

var _snapshots_undo: Dictionary = {}
var _siguiente_snapshot_id: int = 1

func _limpiar_historial_undo_viejo() -> void:
	if _snapshots_undo.size() > 20:
		var min_id = 999999999
		for k in _snapshots_undo.keys():
			if k < min_id:
				min_id = k
		_snapshots_undo.erase(min_id)

## Almacena una copia instantánea completa en RAM (transforms + buffer nativo GPU + AABB)
## Retorna un ID ligero de 4 bytes para que UndoRedo no congele ni transmita megabytes.
func guardar_snapshot_actual() -> int:
	var id = _siguiente_snapshot_id
	_siguiente_snapshot_id += 1
	var datos_actuales: Array[Transform3D] = obtener_datos_pintados()
	var total: int = datos_actuales.size()
	var buf_copy = PackedFloat32Array()
	if _buffer_pintado.size() == total * 16:
		buf_copy = _buffer_pintado.duplicate()
	elif multimesh != null and multimesh.use_custom_data and multimesh.instance_count == total and multimesh.buffer.size() == total * 16:
		buf_copy = multimesh.buffer.duplicate()

	var plats_copy: PackedInt32Array
	if _datos_modificados or not datos_pasto_pintado.is_empty():
		_sincronizar_tamano_plataforma_ids()
		plats_copy = plataformas_pasto_pintado.duplicate()
	elif recurso_datos != null and "plataforma_ids" in recurso_datos and recurso_datos.plataforma_ids.size() == total:
		plats_copy = recurso_datos.plataforma_ids.duplicate()
	else:
		plats_copy = PackedInt32Array()
		plats_copy.resize(total)
		plats_copy.fill(-1)

	_snapshots_undo[id] = {
		"transforms": datos_actuales.duplicate(),
		"buffer": buf_copy,
		"aabb": custom_aabb,
		"plataforma_ids": plats_copy,
		"tabla_plataformas": tabla_plataformas.duplicate(),
		"configuracion_plataformas": configuracion_plataformas.duplicate(true)
	}
	_limpiar_historial_undo_viejo()
	return id

## Retorna la cantidad de briznas registradas en un snapshot dado
func obtener_cantidad_en_snapshot(id: int) -> int:
	if _snapshots_undo.has(id):
		var snap = _snapshots_undo[id]
		if snap is Dictionary and snap.has("transforms"):
			return (snap["transforms"] as Array).size()
		elif snap is Array:
			return snap.size()
	return 0

## Almacena una copia de los datos en memoria y retorna un ID numérico ligero para el historial Undo/Redo.
## Esto evita enviar arrays gigantescos por el canal TCP del debugger de Godot.
func guardar_snapshot_undo(datos: Array) -> int:
	var id = _siguiente_snapshot_id
	_siguiente_snapshot_id += 1
	var arr: Array[Transform3D] = []
	for item in datos:
		if item is Transform3D:
			arr.append(item)

	var buf_copy = PackedFloat32Array()
	if _buffer_pintado.size() == arr.size() * 16:
		buf_copy = _buffer_pintado.duplicate()
	elif multimesh != null and multimesh.use_custom_data and multimesh.instance_count == arr.size() and multimesh.buffer.size() == arr.size() * 16:
		buf_copy = multimesh.buffer.duplicate()

	_snapshots_undo[id] = {
		"transforms": arr,
		"buffer": buf_copy,
		"aabb": custom_aabb,
		"plataforma_ids": plataformas_pasto_pintado.duplicate() if plataformas_pasto_pintado.size() == arr.size() else PackedInt32Array(),
		"tabla_plataformas": tabla_plataformas.duplicate(),
		"configuracion_plataformas": configuracion_plataformas.duplicate(true)
	}
	_limpiar_historial_undo_viejo()
	return id

## Restaura el snapshot correspondiente al ID en tiempo O(1) restaurando el buffer GPU directamente
func restaurar_snapshot_undo(id: int, ruta_archivo: String = "") -> void:
	if not _snapshots_undo.has(id):
		return
	var snap = _snapshots_undo[id]
	if snap is Dictionary and snap.has("transforms"):
		var arr: Array[Transform3D] = (snap["transforms"] as Array[Transform3D]).duplicate()
		datos_pasto_pintado = arr
		if snap.has("tabla_plataformas"):
			tabla_plataformas = (snap["tabla_plataformas"] as PackedStringArray).duplicate()
		if snap.has("configuracion_plataformas"):
			configuracion_plataformas = (snap["configuracion_plataformas"] as Dictionary).duplicate(true)
		if snap.has("plataforma_ids") and (snap["plataforma_ids"] as PackedInt32Array).size() == arr.size():
			plataformas_pasto_pintado = (snap["plataforma_ids"] as PackedInt32Array).duplicate()
		else:
			plataformas_pasto_pintado.clear()
			_sincronizar_tamano_plataforma_ids()
		_indices_por_isla.clear()
		_datos_modificados = true
		archivo_datos_pasto = ruta_archivo
		_grid_valido = false

		if arr.is_empty():
			recurso_datos = null
			_buffer_pintado.clear()
			_grid_instancias.clear()
			if multimesh:
				multimesh.instance_count = 0
				multimesh.custom_aabb = AABB()
			custom_aabb = AABB()
		else:
			var buf: PackedFloat32Array = snap.get("buffer", PackedFloat32Array())
			if buf.size() == arr.size() * 16 and multimesh != null:
				# Restauración instantánea directa a MultiMesh (0.1 ms sin recálculo de mallas ni islas)
				_buffer_pintado = buf.duplicate()
				multimesh.instance_count = arr.size()
				multimesh.buffer = _buffer_pintado
				var snap_aabb: AABB = snap.get("aabb", AABB())
				if snap_aabb.size != Vector3.ZERO:
					custom_aabb = snap_aabb
					multimesh.custom_aabb = snap_aabb
			else:
				# Fallback por si el snapshot no contenía buffer
				_actualizar_multimesh_pintado()
		notify_property_list_changed()
	elif snap is Array:
		asignar_datos_pintados(snap, ruta_archivo)

## Asigna y actualiza directamente el arreglo de briznas pintadas (utilizado por Undo/Redo)
func asignar_datos_pintados(nuevos_datos: Array, ruta_archivo: String = "") -> void:
	var arr: Array[Transform3D] = []
	for item in nuevos_datos:
		if item is Transform3D:
			arr.append(item)
	datos_pasto_pintado = arr
	_sincronizar_tamano_plataforma_ids()
	_indices_por_isla.clear()
	_datos_modificados = true
	archivo_datos_pasto = ruta_archivo
	_grid_valido = false
	if arr.is_empty():
		recurso_datos = null
		_buffer_pintado.clear()
		_grid_instancias.clear()
		if multimesh:
			multimesh.instance_count = 0
			multimesh.custom_aabb = AABB()
		custom_aabb = AABB()
	else:
		_actualizar_multimesh_pintado()
	notify_property_list_changed()

## Ajusta en tiempo real la profundidad de las raíces de todas las briznas pintadas
func _ajustar_profundidad_raiz(diff: float) -> void:
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return

	for i in range(datos_pasto_pintado.size()):
		var t = datos_pasto_pintado[i]
		var up_dir = t.basis.y.normalized()
		# Si diff > 0 (mayor enterramiento), baja a lo largo de la normal; si diff < 0 (menor enterramiento), sube a ras de suelo.
		t.origin -= up_dir * diff
		datos_pasto_pintado[i] = t
		if multimesh != null and i < multimesh.instance_count:
			multimesh.set_instance_transform(i, t)

	_datos_modificados = true
	if not archivo_datos_pasto.is_empty():
		guardar_a_recurso_binario(archivo_datos_pasto)

func _obtener_islas_escena() -> Array[Node]:
	var islas: Array[Node] = []
	var tree: SceneTree = get_tree() if is_inside_tree() else null
	var root_node: Node = tree.root if tree != null else null
	var n_actual: Node = get_parent()
	while n_actual != null and n_actual != root_node:
		if n_actual.has_method("calcular_altura_en"):
			islas.append(n_actual)
			break
		n_actual = n_actual.get_parent()
	if islas.is_empty() and tree != null:
		for n in tree.get_nodes_in_group("islas"):
			if is_instance_valid(n) and n.has_method("calcular_altura_en") and not islas.has(n):
				islas.append(n)
	if get_parent() != null:
		for hijo in get_parent().get_children():
			if is_instance_valid(hijo) and hijo.has_method("calcular_altura_en") and not islas.has(hijo):
				islas.append(hijo)
		for desc in get_parent().find_children("*", "", true, false):
			if is_instance_valid(desc) and desc.has_method("calcular_altura_en") and not islas.has(desc):
				islas.append(desc)
	return islas


func _calcular_firma_bordes(datos: Array[Transform3D], islas: Array[Node]) -> int:
	var usar_global: bool = is_inside_tree()
	var xform_pasto: Transform3D = global_transform if usar_global else transform
	var acc: Array = [
		datos.size(),
		curvar_en_bordes_isla,
		margen_curvatura_borde,
		xform_pasto
	]
	for isla in islas:
		if not is_instance_valid(isla):
			continue
		var xf_isla: Transform3D = isla.global_transform if (usar_global and isla.is_inside_tree()) else isla.transform
		acc.append(xf_isla)
		acc.append(float(isla.ancho) if ("ancho" in isla) else 10.0)
		acc.append(float(isla.largo) if ("largo" in isla) else 10.0)
		acc.append(int(isla.semilla) if ("semilla" in isla) else 0)
		acc.append(float(isla.irregularidad_contorno) if ("irregularidad_contorno" in isla) else 0.0)
		acc.append(int(isla.segmentos_perimetro) if ("segmentos_perimetro" in isla) else 0)
		acc.append(float(isla.intensidad_variacion) if ("intensidad_variacion" in isla) else 0.0)
	return hash(acc)


## Calcula para cada brizna su cercanía y dirección radial hacia el borde de su isla:
## - R, G: dirección horizontal hacia afuera del borde en espacio global (codificada en 0..1)
## - B: peso de curvatura hacia abajo (0.0 en el interior de la isla -> 1.0 en el filo del borde)
func _calcular_custom_data_bordes(datos: Array[Transform3D]) -> PackedColorArray:
	var total: int = datos.size()
	var color_neutro := Color(0.5, 0.5, 0.0, 0.0)
	var resultado: PackedColorArray = PackedColorArray()
	resultado.resize(total)
	resultado.fill(color_neutro)

	if not curvar_en_bordes_isla or total == 0:
		_ultima_firma_bordes = _calcular_firma_bordes(datos, ([] as Array[Node]))
		return resultado

	var islas: Array[Node] = _obtener_islas_escena()
	if islas.is_empty():
		_ultima_firma_bordes = _calcular_firma_bordes(datos, islas)
		return resultado

	var firma: int = _calcular_firma_bordes(datos, islas)
	_ultima_firma_bordes = firma

	if not _datos_modificados:
		if recurso_datos != null and "custom_bordes" in recurso_datos and "firma_bordes" in recurso_datos:
			if int(recurso_datos.firma_bordes) == firma and recurso_datos.custom_bordes.size() == total:
				return recurso_datos.custom_bordes
		if not archivo_datos_pasto.is_empty() and _cache_bordes_runtime.has(archivo_datos_pasto):
			var c_entry: Dictionary = _cache_bordes_runtime[archivo_datos_pasto]
			if int(c_entry.get("firma", 0)) == firma:
				var c_data := c_entry.get("data") as PackedColorArray
				if c_data.size() == total:
					return c_data

	var margen: float = maxf(margen_curvatura_borde, 0.15)
	var usar_global: bool = is_inside_tree()

	var usar_grid: bool = total > 256
	var grid: Dictionary = {}
	const INV_CELL: float = 0.1 # Celdas de 10m x 10m
	if usar_grid:
		for idx_g in range(total):
			var orig: Vector3 = datos[idx_g].origin
			var cell_key := Vector2i(int(floorf(orig.x * INV_CELL)), int(floorf(orig.z * INV_CELL)))
			var bucket: Array
			if grid.has(cell_key):
				bucket = grid[cell_key]
			else:
				bucket = []
				grid[cell_key] = bucket
			bucket.append(idx_g)

	for isla in islas:
		if not is_instance_valid(isla):
			continue
		if "_perimetro_pts_cache" in isla and isla._perimetro_pts_cache.is_empty() and isla.has_method("regenerar"):
			isla.regenerar()

		var mat_pasto_a_isla: Transform3D
		if usar_global and isla.is_inside_tree():
			mat_pasto_a_isla = isla.global_transform.affine_inverse() * global_transform
		elif get_parent() == isla:
			mat_pasto_a_isla = transform
		else:
			mat_pasto_a_isla = isla.transform.affine_inverse() * transform
		var mat_isla_a_pasto: Transform3D = mat_pasto_a_isla.affine_inverse()

		var basis_isla_a_mundo: Basis = isla.global_transform.basis if (usar_global and isla.is_inside_tree()) else isla.transform.basis
		var ancho_isla: float = float(isla.ancho) if ("ancho" in isla) else 10.0
		var largo_isla: float = float(isla.largo) if ("largo" in isla) else 10.0
		var radio_x: float = ancho_isla * 0.5 * 1.35
		var radio_z: float = largo_isla * 0.5 * 1.35
		var prof_roca: float = float(isla.profundidad_roca) if ("profundidad_roca" in isla) else 10.0
		var alt_sup: float = float(isla.altura_superficie) if ("altura_superficie" in isla) else 0.0
		var alt_max: float = float(isla.altura_montana) if ("altura_montana" in isla) else 10.0
		var y_min_isla: float = -prof_roca * 0.7
		var y_max_isla: float = alt_sup + alt_max + 15.0

		var tiene_eval_malla: bool = isla.has_method("evaluar_punto_malla_superficie")
		var perim_pts: Array = isla._perimetro_pts_cache if ("_perimetro_pts_cache" in isla) else []
		var anillos_sup: Array = isla._anillos_sup_cache if ("_anillos_sup_cache" in isla) else []
		var n_seg: int = perim_pts.size()
		var usar_sectores_exactos: bool = tiene_eval_malla and n_seg > 0 and not anillos_sup.is_empty()
		var usar_fallback_malla_vacia: bool = tiene_eval_malla and (n_seg == 0 or anillos_sup.is_empty())
		var tiene_estimar: bool = (not tiene_eval_malla) and isla.has_method("_estimar_radio_en_angulo") and n_seg > 0

		# Precomputar datos de segmentos del perímetro para evitar llamadas y Dictionary allocations por brizna
		var seg_b0 := PackedVector2Array()
		var seg_b1 := PackedVector2Array()
		var seg_det := PackedFloat32Array()
		var seg_norm_arista := PackedVector2Array()
		var inv_ancho: float = 1.0 / maxf(ancho_isla, 0.01)
		var inv_largo: float = 1.0 / maxf(largo_isla, 0.01)
		if usar_sectores_exactos:
			seg_b0.resize(n_seg)
			seg_b1.resize(n_seg)
			seg_det.resize(n_seg)
			seg_norm_arista.resize(n_seg)
			for s_i in range(n_seg):
				var s_next: int = (s_i + 1) % n_seg
				var p0: Vector3 = perim_pts[s_i]
				var p1: Vector3 = perim_pts[s_next]
				var b0_xz := Vector2(p0.x, p0.z)
				var b1_xz := Vector2(p1.x, p1.z)
				seg_b0[s_i] = b0_xz
				seg_b1[s_i] = b1_xz
				seg_det[s_i] = b0_xz.x * b1_xz.y - b0_xz.y * b1_xz.x
				var edge_xz: Vector2 = b1_xz - b0_xz
				var norm_arista := Vector2(edge_xz.y, -edge_xz.x)
				if norm_arista.dot(b0_xz + b1_xz) < 0.0:
					norm_arista = -norm_arista
				if norm_arista.length_squared() > 0.00001:
					norm_arista = norm_arista.normalized()
				else:
					var mid_xz := (b0_xz + b1_xz) * 0.5
					norm_arista = mid_xz / maxf(mid_xz.length(), 0.001)
				seg_norm_arista[s_i] = norm_arista

		# Recolectar índices candidatos dentro del AABB de la isla transformado a espacio del pasto
		var candidatos_batches: Array = []
		if usar_grid:
			var p_min_x: float = INF
			var p_max_x: float = -INF
			var p_min_z: float = INF
			var p_max_z: float = -INF
			for sx in [-radio_x, radio_x]:
				for sy in [y_min_isla, y_max_isla]:
					for sz in [-radio_z, radio_z]:
						var c_pasto: Vector3 = mat_isla_a_pasto * Vector3(sx, sy, sz)
						if c_pasto.x < p_min_x: p_min_x = c_pasto.x
						if c_pasto.x > p_max_x: p_max_x = c_pasto.x
						if c_pasto.z < p_min_z: p_min_z = c_pasto.z
						if c_pasto.z > p_max_z: p_max_z = c_pasto.z
			var cx0: int = int(floorf(p_min_x * INV_CELL))
			var cx1: int = int(floorf(p_max_x * INV_CELL))
			var cz0: int = int(floorf(p_min_z * INV_CELL))
			var cz1: int = int(floorf(p_max_z * INV_CELL))
			for cx in range(cx0, cx1 + 1):
				for cz in range(cz0, cz1 + 1):
					var ck := Vector2i(cx, cz)
					if grid.has(ck):
						candidatos_batches.append(grid[ck])
		else:
			var all_idx: Array = []
			all_idx.resize(total)
			for idx_a in range(total):
				all_idx[idx_a] = idx_a
			candidatos_batches.append(all_idx)

		var b_ix := Vector2(basis_isla_a_mundo.x.x, basis_isla_a_mundo.x.z)
		var b_iz := Vector2(basis_isla_a_mundo.z.x, basis_isla_a_mundo.z.z)
		var rx_b: float = ancho_isla * 0.5
		var rz_b: float = largo_isla * 0.5
		var n_seg_f: float = float(n_seg)

		for batch in candidatos_batches:
			for i_var in batch:
				var i: int = int(i_var)
				if resultado[i].b > 0.001:
					continue
				var p_isla: Vector3 = mat_pasto_a_isla * datos[i].origin
				if absf(p_isla.x) > radio_x or absf(p_isla.z) > radio_z:
					continue
				if p_isla.y < y_min_isla or p_isla.y > y_max_isla:
					continue

				var pos_xz := Vector2(p_isla.x, p_isla.z)
				var r_actual_sq: float = pos_xz.x * pos_xz.x + pos_xz.y * pos_xz.y
				if r_actual_sq < 0.0001:
					continue
				var r_actual: float = sqrt(r_actual_sq)

				var dist_al_borde: float = 999.0
				var dir_local_xz := Vector2(pos_xz.x / r_actual, pos_xz.y / r_actual)

				if usar_sectores_exactos:
					var ang_param: float = fposmod(atan2(pos_xz.y * inv_largo, pos_xz.x * inv_ancho), TAU)
					var fracc_ang: float = (ang_param / TAU) * n_seg_f
					var idx_base: int = int(floorf(fracc_ang))
					var i0: int = idx_base % n_seg
					var b0_xz: Vector2 = seg_b0[i0]
					var b1_xz: Vector2 = seg_b1[i0]
					var det: float = seg_det[i0]
					var u_sec: float = 0.0
					var v_sec: float = 0.0
					if absf(det) > 0.00001:
						u_sec = maxf((pos_xz.x * b1_xz.y - pos_xz.y * b1_xz.x) / det, 0.0)
						v_sec = maxf((b0_xz.x * pos_xz.y - b0_xz.y * pos_xz.x) / det, 0.0)
					var t_radial: float = u_sec + v_sec
					var s_ang: float = (v_sec / t_radial) if t_radial > 0.00001 else (fracc_ang - float(idx_base))
					s_ang = clampf(s_ang, 0.0, 1.0)
					var punto_borde_xz: Vector2 = b0_xz.lerp(b1_xz, s_ang)
					var r_cuerda: float = punto_borde_xz.length()
					dist_al_borde = (1.0 - t_radial) * r_cuerda
					var jitter_c: float = (float((i * 53) % 37) / 37.0 - 0.5) * (margen * 0.28)
					dist_al_borde += jitter_c
					if dist_al_borde < -0.35 or dist_al_borde > margen:
						continue
					var dir_radial: Vector2 = punto_borde_xz / maxf(r_cuerda, 0.001)
					dir_local_xz = (seg_norm_arista[i0] * 0.65 + dir_radial * 0.35).normalized()
				elif usar_fallback_malla_vacia:
					var jitter_fb: float = (float((i * 53) % 37) / 37.0 - 0.5) * (margen * 0.28)
					dist_al_borde = 1.0 + jitter_fb
					if dist_al_borde < -0.35 or dist_al_borde > margen:
						continue
				else:
					var ang: float = atan2(pos_xz.y, pos_xz.x)
					var r_borde: float = 0.0
					if tiene_estimar:
						r_borde = float(isla._estimar_radio_en_angulo(ang, perim_pts))
					else:
						var ca: float = cos(ang)
						var sa: float = sin(ang)
						r_borde = (rx_b * rz_b) / maxf(sqrt(rx_b * rx_b * sa * sa + rz_b * rz_b * ca * ca), 0.01)
					dist_al_borde = r_borde - r_actual
					if dist_al_borde < -0.35 or dist_al_borde > margen:
						continue

				var t_borde: float = clampf(1.0 - (maxf(dist_al_borde, 0.0) / margen), 0.0, 1.0)
				var peso: float = t_borde * t_borde * (3.0 - 2.0 * t_borde)
				if peso <= 0.001:
					continue

				var dir_xz: Vector2 = b_ix * dir_local_xz.x + b_iz * dir_local_xz.y
				if dir_xz.length_squared() > 0.0001:
					dir_xz = dir_xz.normalized()
				else:
					dir_xz = dir_local_xz

				resultado[i] = Color(
					clampf(dir_xz.x * 0.5 + 0.5, 0.0, 1.0),
					clampf(dir_xz.y * 0.5 + 0.5, 0.0, 1.0),
					peso,
					1.0
				)

	if not _datos_modificados and not archivo_datos_pasto.is_empty():
		if _cache_bordes_runtime.size() >= 16:
			_cache_bordes_runtime.clear()
		_cache_bordes_runtime[archivo_datos_pasto] = {"firma": firma, "data": resultado}

	return resultado


func _asegurar_multimesh_editor_propio(mesh_a_usar: Mesh = null) -> void:
	if not _multimesh_propio_editor or multimesh == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		if mesh_a_usar != null:
			mm.mesh = mesh_a_usar
		elif multimesh != null and multimesh.mesh != null:
			mm.mesh = multimesh.mesh
		multimesh = mm
		_multimesh_propio_editor = true
	else:
		if not multimesh.use_custom_data or multimesh.transform_format != MultiMesh.TRANSFORM_3D:
			multimesh.instance_count = 0
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.use_custom_data = true
		if mesh_a_usar != null and multimesh.mesh != mesh_a_usar:
			multimesh.mesh = mesh_a_usar


func _actualizar_multimesh_pintado() -> void:
	var datos = obtener_datos_pintados()
	if not Engine.is_editor_hint():
		var mesh_a_usar: Mesh = mesh_personalizado
		if mesh_a_usar == null:
			mesh_a_usar = _crear_malla_pasto_procedural()
		_construir_chunks_runtime(datos, mesh_a_usar)
		return

	if multimesh == null:
		generar()
		return

	_asegurar_multimesh_editor_propio()

	var total: int = datos.size()
	var custom_bordes: PackedColorArray = _calcular_custom_data_bordes(datos)
	var usar_cache_editor: bool = (not _datos_modificados and datos_pasto_pintado.is_empty() and recurso_datos != null and not archivo_datos_pasto.is_empty())
	var alt_pasto_val: float = alto_pasto if alto_pasto != null else 0.5

	if usar_cache_editor and _cache_editor_buffer.has(archivo_datos_pasto):
		var entry: Dictionary = _cache_editor_buffer[archivo_datos_pasto]
		var buf_cached := entry.get("buffer", PackedFloat32Array()) as PackedFloat32Array
		if int(entry.get("firma", -1)) == _ultima_firma_bordes and int(entry.get("total", -1)) == total and is_equal_approx(float(entry.get("alto_pasto", -1.0)), alt_pasto_val) and buf_cached.size() == total * 16:
			_buffer_pintado = buf_cached.duplicate()
			var aabb_cached: AABB = entry["aabb"]
			multimesh.instance_count = total
			if total > 0:
				multimesh.buffer = _buffer_pintado
				multimesh.custom_aabb = aabb_cached
				custom_aabb = aabb_cached
			else:
				multimesh.custom_aabb = AABB()
				custom_aabb = AABB()
			_grid_instancias.clear()
			_grid_valido = false
			return

	_buffer_pintado.resize(total * 16)
	var min_pos := Vector3(999999.0, 999999.0, 999999.0)
	var max_pos := Vector3(-999999.0, -999999.0, -999999.0)

	for i in range(total):
		var t: Transform3D = datos[i]
		var c: Color = custom_bordes[i]
		var b: Basis = t.basis
		var o: Vector3 = t.origin
		var base: int = i * 16
		_buffer_pintado[base + 0] = b.x.x
		_buffer_pintado[base + 1] = b.y.x
		_buffer_pintado[base + 2] = b.z.x
		_buffer_pintado[base + 3] = o.x
		_buffer_pintado[base + 4] = b.x.y
		_buffer_pintado[base + 5] = b.y.y
		_buffer_pintado[base + 6] = b.z.y
		_buffer_pintado[base + 7] = o.y
		_buffer_pintado[base + 8] = b.x.z
		_buffer_pintado[base + 9] = b.y.z
		_buffer_pintado[base + 10] = b.z.z
		_buffer_pintado[base + 11] = o.z
		_buffer_pintado[base + 12] = c.r
		_buffer_pintado[base + 13] = c.g
		_buffer_pintado[base + 14] = c.b
		_buffer_pintado[base + 15] = c.a
		if o.x < min_pos.x: min_pos.x = o.x
		if o.x > max_pos.x: max_pos.x = o.x
		if o.y < min_pos.y: min_pos.y = o.y
		if o.y > max_pos.y: max_pos.y = o.y
		if o.z < min_pos.z: min_pos.z = o.z
		if o.z > max_pos.z: max_pos.z = o.z

	var aabb_p := AABB()
	multimesh.instance_count = total
	if total > 0:
		multimesh.buffer = _buffer_pintado
		var alt_extra: float = alt_pasto_val * 2.0 + 1.0
		min_pos -= Vector3(1.0, 0.5, 1.0)
		max_pos += Vector3(1.0, alt_extra, 1.0)
		aabb_p = AABB(min_pos, max_pos - min_pos)
		multimesh.custom_aabb = aabb_p
		custom_aabb = aabb_p
	else:
		multimesh.custom_aabb = AABB()
		custom_aabb = AABB()

	if usar_cache_editor:
		if _cache_editor_buffer.size() >= 8:
			_cache_editor_buffer.clear()
		_cache_editor_buffer[archivo_datos_pasto] = {
			"firma": _ultima_firma_bordes,
			"total": total,
			"alto_pasto": alt_pasto_val,
			"buffer": _buffer_pintado.duplicate(),
			"aabb": aabb_p
		}

	if datos_pasto_pintado.is_empty():
		_grid_instancias.clear()
		_grid_valido = false
	else:
		_reconstruir_grid_espacial()

func _ruta_recurso_esperada_para_escena() -> String:
	if owner != null and not owner.scene_file_path.is_empty():
		var prefijo_esc: String = owner.scene_file_path.get_file().get_basename().to_lower().replace(" ", "_")
		return "res://scenes/levels/pasto_" + prefijo_esc + "_datos.res"
	return ""

func limpiar_plataformas_huerfanas() -> int:
	if not is_inside_tree() or get_parent() == null:
		return 0
	if modo_distribucion != 0:
		modo_distribucion = 0
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty() or tabla_plataformas.is_empty():
		return 0

	var ids_huerfanos: Dictionary = {}
	var rutas_validas: Array[String] = []
	var remap_ids: Dictionary = {}
	for pid in range(tabla_plataformas.size()):
		var ruta: String = tabla_plataformas[pid]
		var nodo_plat: Node = get_node_or_null(ruta) if not ruta.is_empty() else null
		if not is_instance_valid(nodo_plat):
			ids_huerfanos[pid] = true
			if not ruta.is_empty():
				configuracion_plataformas.erase(ruta)
		else:
			remap_ids[pid] = rutas_validas.size()
			rutas_validas.append(ruta)

	if ids_huerfanos.is_empty():
		return 0

	var indices_borrar: Array[int] = []
	var n_pids: int = plataformas_pasto_pintado.size()
	for i in range(mini(datos_pasto_pintado.size(), n_pids)):
		if ids_huerfanos.has(plataformas_pasto_pintado[i]):
			indices_borrar.append(i)

	if not indices_borrar.is_empty():
		_eliminar_indices_swap_remove(indices_borrar)

	var nueva_tabla := PackedStringArray()
	for r in rutas_validas:
		nueva_tabla.append(r)
	tabla_plataformas = nueva_tabla

	for i in range(plataformas_pasto_pintado.size()):
		var pid_act: int = plataformas_pasto_pintado[i]
		if pid_act >= 0:
			plataformas_pasto_pintado[i] = int(remap_ids.get(pid_act, -1))

	_datos_modificados = true
	return indices_borrar.size()

func _recolectar_caminos_rocas_obb() -> Array[Dictionary]:
	var obbs: Array[Dictionary] = []
	var raiz: Node = owner if is_instance_valid(owner) else get_parent()
	if not is_instance_valid(raiz):
		return obbs
	var cola: Array[Node] = [raiz]
	while not cola.is_empty():
		var cur: Node = cola.pop_front()
		if cur is Node3D and not (cur as Node3D).visible:
			continue
		var nombre_bajo: String = cur.name.to_lower()
		if cur is Node3D and (nombre_bajo.begins_with("caminorocas") or nombre_bajo.begins_with("camino_rocas")):
			var subcola: Array[Node] = [cur]
			while not subcola.is_empty():
				var sub: Node = subcola.pop_front()
				if sub is CollisionShape3D:
					var cs := sub as CollisionShape3D
					if not cs.disabled and cs.shape is BoxShape3D:
						var box := cs.shape as BoxShape3D
						obbs.append({
							"inv_xf": cs.global_transform.affine_inverse(),
							"half_x": box.size.x * 0.5,
							"half_y": box.size.y * 0.5,
							"half_z": box.size.z * 0.5
						})
				for h in sub.get_children():
					subcola.append(h)
			continue
		for h in cur.get_children():
			cola.append(h)
	return obbs

func _punto_en_camino_rocas(pos_mundo: Vector3, obbs: Array[Dictionary], margen: float = 0.08) -> bool:
	for obb in obbs:
		var lp: Vector3 = (obb["inv_xf"] as Transform3D) * pos_mundo
		if absf(lp.x) <= float(obb["half_x"]) + margen \
		   and absf(lp.z) <= float(obb["half_z"]) + margen \
		   and absf(lp.y) <= float(obb["half_y"]) + 0.65:
			return true
	return false

## Elimina todas las briznas de pasto que invaden los caminos pintados en las islas de la escena.
func limpiar_pasto_en_caminos(umbral_peso: float = UMBRAL_PESO_CAMINO_DESPEJE, aplicar_degradado: bool = true) -> int:
	if not is_inside_tree():
		return 0
	if modo_distribucion != 0:
		modo_distribucion = 0
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return 0

	var islas: Array[Node] = _obtener_islas_escena()
	var obbs_caminos: Array[Dictionary] = _recolectar_caminos_rocas_obb()
	if islas.is_empty() and obbs_caminos.is_empty():
		return 0

	var xf_pasto: Transform3D = global_transform
	var marcados_borrar: Dictionary = {}
	var tiene_pids: bool = plataformas_pasto_pintado.size() == datos_pasto_pintado.size()

	for isla in islas:
		if not is_instance_valid(isla) or not isla.has_method("_evaluar_peso_camino"):
			continue
		if not ("trazos_pintura_caminos" in isla) or isla.trazos_pintura_caminos.is_empty():
			continue

		var uso_fast: bool = false
		if isla.has_method("_compilar_trazos_camino_rapidos"):
			isla._compilar_trazos_camino_rapidos()
			uso_fast = true

		var inv_isla: Transform3D = isla.global_transform.affine_inverse()
		var ruta_i: String = obtener_ruta_plataforma(isla)
		var pid_i: int = tabla_plataformas.find(ruta_i) if not ruta_i.is_empty() else -1

		if pid_i != -1 and tiene_pids:
			for idx in range(datos_pasto_pintado.size()):
				if plataformas_pasto_pintado[idx] != pid_i:
					continue
				var lp: Vector3 = inv_isla * (xf_pasto * datos_pasto_pintado[idx].origin)
				var peso: Vector4 = isla._evaluar_peso_camino(Vector2(lp.x, lp.z))
				if maxf(maxf(peso.x, peso.y), peso.z) >= umbral_peso:
					marcados_borrar[idx] = true
		else:
			var indices_isla: Array = _obtener_indices_de_isla(isla)
			for idx_var in indices_isla:
				var idx: int = int(idx_var)
				var lp: Vector3 = inv_isla * (xf_pasto * datos_pasto_pintado[idx].origin)
				var peso: Vector4 = isla._evaluar_peso_camino(Vector2(lp.x, lp.z))
				if maxf(maxf(peso.x, peso.y), peso.z) >= umbral_peso:
					marcados_borrar[idx] = true

		if uso_fast and "_cam_fast_activo" in isla:
			isla._cam_fast_activo = false

	if not obbs_caminos.is_empty():
		for idx in range(datos_pasto_pintado.size()):
			if marcados_borrar.has(idx):
				continue
			var pos_mundo: Vector3 = xf_pasto * datos_pasto_pintado[idx].origin
			if _punto_en_camino_rocas(pos_mundo, obbs_caminos):
				marcados_borrar[idx] = true

	if marcados_borrar.is_empty():
		return 0

	var indices_borrar: Array[int] = []
	indices_borrar.resize(marcados_borrar.size())
	var pos_arr: int = 0
	for k in marcados_borrar.keys():
		indices_borrar[pos_arr] = int(k)
		pos_arr += 1

	_eliminar_indices_swap_remove(indices_borrar)
	_datos_modificados = true

	var actualizo_multimesh: bool = false
	if aplicar_degradado and bajar_altura_cerca_camino:
		var act_deg: int = aplicar_degradado_altura_caminos()
		actualizo_multimesh = act_deg > 0

	if not actualizo_multimesh:
		_actualizar_multimesh_pintado()

	return indices_borrar.size()

## Despeja instantáneamente las briznas de pasto bajo un trazo de camino recién pintado en `isla`.
func despejar_pasto_en_trazo_camino(isla: Node, pos_mundo: Vector3, radio_local: float, umbral_peso: float = UMBRAL_PESO_CAMINO_DESPEJE) -> int:
	if not is_instance_valid(isla) or modo_distribucion != 0 or not is_inside_tree():
		return 0
	if not isla.has_method("_evaluar_peso_camino") or not ("trazos_pintura_caminos" in isla) or isla.trazos_pintura_caminos.is_empty():
		return 0

	var ruta_i: String = obtener_ruta_plataforma(isla)
	if not ruta_i.is_empty() and es_plataforma_bloqueada(ruta_i):
		return 0

	_asegurar_datos_editables()
	var total_actual: int = datos_pasto_pintado.size()
	if total_actual == 0:
		return 0

	if not _grid_valido:
		_reconstruir_grid_espacial()
	if _buffer_pintado.size() != total_actual * 16:
		_sincronizar_buffer_desde_multimesh_o_datos()

	var esc_isla: Vector3 = (isla as Node3D).global_transform.basis.get_scale() if isla is Node3D else Vector3.ONE
	var esc_max_xz: float = maxf(maxf(absf(esc_isla.x), absf(esc_isla.z)), 0.001)
	var esc_pasto: Vector3 = global_transform.basis.get_scale()
	var esc_pasto_min: float = maxf(minf(absf(esc_pasto.x), absf(esc_pasto.z)), 0.001)
	var radio_busq: float = (maxf(radio_local, 0.2) * esc_max_xz + 0.35) / esc_pasto_min

	var local_center: Vector3 = to_local(pos_mundo)
	var min_cx: int = int(floor((local_center.x - radio_busq) / GRID_CELL_SIZE))
	var max_cx: int = int(floor((local_center.x + radio_busq) / GRID_CELL_SIZE))
	var min_cz: int = int(floor((local_center.z - radio_busq) / GRID_CELL_SIZE))
	var max_cz: int = int(floor((local_center.z + radio_busq) / GRID_CELL_SIZE))

	var candidatos_set: Dictionary = {}
	for cx in range(min_cx, max_cx + 1):
		for cz in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if _grid_instancias.has(key):
				for idx in _grid_instancias[key]:
					candidatos_set[idx] = true

	if candidatos_set.is_empty():
		return 0

	var pid_i: int = tabla_plataformas.find(ruta_i) if not ruta_i.is_empty() else -1
	var filtrar_pid: bool = pid_i != -1 and plataformas_pasto_pintado.size() == total_actual

	var uso_fast: bool = false
	if isla.has_method("_compilar_trazos_camino_rapidos") and isla.trazos_pintura_caminos.size() > 16:
		isla._compilar_trazos_camino_rapidos()
		uso_fast = true

	var xf_pasto: Transform3D = global_transform
	var inv_isla: Transform3D = (isla as Node3D).global_transform.affine_inverse() if isla is Node3D else Transform3D.IDENTITY
	var indices_a_borrar: Array[int] = []

	for idx_var in candidatos_set.keys():
		var idx: int = int(idx_var)
		if idx < 0 or idx >= total_actual:
			continue
		if filtrar_pid and plataformas_pasto_pintado[idx] != pid_i:
			continue
		if idx < plataformas_pasto_pintado.size() and _es_id_plataforma_bloqueado(plataformas_pasto_pintado[idx]):
			continue
		var lp: Vector3 = inv_isla * (xf_pasto * datos_pasto_pintado[idx].origin)
		var peso: Vector4 = isla._evaluar_peso_camino(Vector2(lp.x, lp.z))
		if maxf(maxf(peso.x, peso.y), peso.z) >= umbral_peso:
			indices_a_borrar.append(idx)

	if uso_fast and "_cam_fast_activo" in isla:
		isla._cam_fast_activo = false

	if indices_a_borrar.is_empty():
		return 0

	_eliminar_indices_swap_remove(indices_a_borrar)
	return indices_a_borrar.size()

## Exporta las instancias pintadas actuales a un archivo de recurso binario (.res)
## y limpia el arreglo en escena para dejar el archivo .tscn ultraligero.
func guardar_a_recurso_binario(ruta_archivo: String = "", restaurar_multimesh_en_editor: bool = true) -> bool:
	if is_inside_tree() and owner != null and not owner.scene_file_path.is_empty():
		var ruta_esperada: String = _ruta_recurso_esperada_para_escena()
		if ruta_archivo.is_empty():
			ruta_archivo = archivo_datos_pasto
		if not ruta_archivo.is_empty() and ruta_archivo.begins_with("res://scenes/levels/pasto_") and ruta_archivo.ends_with("_datos.res") and not ruta_esperada.is_empty() and ruta_archivo != ruta_esperada:
			push_warning("[GeneradorPasto] Ruta '%s' pertenece a otra escena; redirigiendo a '%s'." % [ruta_archivo, ruta_esperada])
			ruta_archivo = ruta_esperada
			archivo_datos_pasto = ruta_esperada
		limpiar_plataformas_huerfanas()

	var datos = obtener_datos_pintados()
	if datos.is_empty():
		push_warning("[GeneradorPasto] No hay instancias pintadas para exportar.")
		return false
	
	if ruta_archivo.is_empty():
		if not archivo_datos_pasto.is_empty():
			ruta_archivo = archivo_datos_pasto
		elif recurso_datos != null and not recurso_datos.resource_path.is_empty():
			ruta_archivo = recurso_datos.resource_path
		else:
			var prefijo := name.to_lower()
			if owner != null and not owner.scene_file_path.is_empty():
				prefijo = owner.scene_file_path.get_file().get_basename().to_lower().replace(" ", "_")
			elif is_inside_tree() and get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.is_empty():
				prefijo = get_tree().current_scene.scene_file_path.get_file().get_basename().to_lower().replace(" ", "_")
			ruta_archivo = "res://scenes/levels/pasto_" + prefijo + "_datos.res"
	
	var res := RecursoDatosPasto.new()
	res.transforms = (datos as Array[Transform3D]).duplicate()
	var prev_mod := _datos_modificados
	_datos_modificados = true
	res.custom_bordes = _calcular_custom_data_bordes(res.transforms)
	res.firma_bordes = _ultima_firma_bordes
	_sincronizar_tamano_plataforma_ids()
	if plataformas_pasto_pintado.size() == res.transforms.size():
		res.plataforma_ids = plataformas_pasto_pintado.duplicate()
	res.tabla_plataformas = tabla_plataformas.duplicate()
	res.configuracion_plataformas = configuracion_plataformas.duplicate(true)
	var h_pasto_horneado: float = alto_pasto if alto_pasto != null else 0.25
	res.tamano_chunk_horneado = maxf(tamano_chunk, 4.0)
	res.chunks_prehorneados = _generar_datos_chunks(res.transforms, res.custom_bordes, h_pasto_horneado, res.tamano_chunk_horneado)
	res.firma_chunks = _ultima_firma_bordes
	_datos_modificados = prev_mod
	var err := ResourceSaver.save(res, ruta_archivo)
	if err == OK:
		_cache_editor_buffer.erase(ruta_archivo)
		_cache_bordes_runtime.erase(ruta_archivo)
		_cache_chunks_runtime.erase(ruta_archivo)
		if not archivo_datos_pasto.is_empty() and archivo_datos_pasto != ruta_archivo:
			_cache_editor_buffer.erase(archivo_datos_pasto)
			_cache_bordes_runtime.erase(archivo_datos_pasto)
			_cache_chunks_runtime.erase(archivo_datos_pasto)
		if recurso_datos != null:
			_cache_editor_buffer.erase(recurso_datos)
		_recurso_mtimes[ruta_archivo] = FileAccess.get_modified_time(ruta_archivo)
		recurso_datos = res
		archivo_datos_pasto = ruta_archivo
		datos_pasto_pintado.clear()
		_datos_modificados = false
		_actualizar_multimesh_pintado()
		notify_property_list_changed()
		print("[GeneradorPasto] Datos exportados exitosamente a: ", ruta_archivo)
		return true
	else:
		push_error("[GeneradorPasto] Error al guardar recurso binario: ", err)
		return false

func _generar_datos_chunks(transforms: Array[Transform3D], custom_bordes: PackedColorArray, h_pasto: float, tam_chunk: float) -> Array[Dictionary]:
	var res_chunks: Array[Dictionary] = []
	if transforms.is_empty():
		return res_chunks
	var inv_chunk: float = 1.0 / maxf(tam_chunk, 4.0)
	var celdas_idx: Dictionary = {}
	for idx_t in range(transforms.size()):
		var orig: Vector3 = transforms[idx_t].origin
		var key := Vector2i(int(floorf(orig.x * inv_chunk)), int(floorf(orig.z * inv_chunk)))
		var bucket: Array
		if celdas_idx.has(key):
			bucket = celdas_idx[key]
		else:
			bucket = []
			celdas_idx[key] = bucket
		bucket.append(idx_t)

	for key in celdas_idx:
		var idxs: Array = celdas_idx[key]
		var total_chunk: int = idxs.size()
		if total_chunk == 0:
			continue

		var min_px: float = INF
		var min_py: float = INF
		var min_pz: float = INF
		var max_px: float = -INF
		var max_py: float = -INF
		var max_pz: float = -INF

		for idx_var in idxs:
			var orig: Vector3 = transforms[int(idx_var)].origin
			if orig.x < min_px: min_px = orig.x
			if orig.y < min_py: min_py = orig.y
			if orig.z < min_pz: min_pz = orig.z
			if orig.x > max_px: max_px = orig.x
			if orig.y > max_py: max_py = orig.y
			if orig.z > max_pz: max_pz = orig.z

		var min_p := Vector3(min_px - 0.5, min_py - 0.5, min_pz - 0.5)
		var max_p := Vector3(max_px + 0.5, max_py + h_pasto + 0.5, max_pz + 0.5)
		var chunk_center: Vector3 = (min_p + max_p) * 0.5
		var half_size: Vector3 = (max_p - min_p) * 0.5
		var aabb_local := AABB(-half_size, max_p - min_p)

		var buf := PackedFloat32Array()
		buf.resize(total_chunk * 16)
		for i in range(total_chunk):
			var idx_g: int = int(idxs[i])
			var t: Transform3D = transforms[idx_g]
			t.origin -= chunk_center
			_escribir_instancia_en_buffer(buf, i, t, custom_bordes[idx_g])

		res_chunks.append({
			"name": "PastoChunk_%d_%d" % [key.x, key.y],
			"pos": chunk_center,
			"aabb": aabb_local,
			"buffer": buf,
			"count": total_chunk
		})
	return res_chunks

func _instanciar_chunk_node(chunk_name: String, pos: Vector3, aabb_local: AABB, mm: MultiMesh, mat_actual: Material, dist_culling: float) -> MultiMeshInstance3D:
	var chunk_inst := MultiMeshInstance3D.new()
	chunk_inst.name = chunk_name
	chunk_inst.position = pos
	chunk_inst.custom_aabb = aabb_local
	chunk_inst.multimesh = mm
	chunk_inst.material_override = mat_actual
	chunk_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk_inst.ignore_occlusion_culling = true
	chunk_inst.extra_cull_margin = 0.5
	chunk_inst.visibility_range_end = dist_culling
	chunk_inst.visibility_range_end_margin = 6.0
	chunk_inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(chunk_inst)
	_chunks.append(chunk_inst)
	return chunk_inst

func _gcd_int(a: int, b: int) -> int:
	var x := absi(a)
	var y := absi(b)
	while y != 0:
		var t := x % y
		x = y
		y = t
	return x

func _permutar_buffer_instancias(buf: PackedFloat32Array, count: int) -> PackedFloat32Array:
	if count <= 2 or buf.size() != count * 16:
		return buf
	var indices := PackedInt32Array()
	indices.resize(count)
	for i in range(count):
		indices[i] = i
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337 + count * 31
	for i in range(count - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		if j != i:
			var tmp: int = indices[i]
			indices[i] = indices[j]
			indices[j] = tmp
	var out := PackedFloat32Array()
	out.resize(count * 16)
	for i in range(count):
		var src_base: int = indices[i] * 16
		var dst_base: int = i * 16
		for k in range(16):
			out[dst_base + k] = buf[src_base + k]
	return out

func _construir_chunks_runtime(transforms: Array[Transform3D], mesh_a_usar: Mesh) -> void:
	for chunk in _chunks:
		if is_instance_valid(chunk):
			chunk.queue_free()
	_chunks.clear()

	if transforms.is_empty() or mesh_a_usar == null:
		if multimesh:
			multimesh.instance_count = 0
		return

	var h_pasto: float = alto_pasto if alto_pasto != null else 0.25
	var mat_actual = material_override if material_override != null else material_fisico
	var dist_culling: float = _obtener_distancia_culling_efectiva()
	var tam_chunk: float = maxf(tamano_chunk, 4.0)
	var factor_efectivo: float = _obtener_factor_densidad_efectivo()

	var tiene_huerfanas_res: bool = false
	var transforms_validos: Array[Transform3D] = transforms
	if not _datos_modificados and recurso_datos != null and is_inside_tree() and get_parent() != null and not tabla_plataformas.is_empty():
		var ids_huerf: Dictionary = {}
		for pid in range(tabla_plataformas.size()):
			var ruta_p: String = tabla_plataformas[pid]
			if ruta_p.is_empty() or not is_instance_valid(get_node_or_null(ruta_p)):
				ids_huerf[pid] = true
		if not ids_huerf.is_empty() and "plataforma_ids" in recurso_datos:
			tiene_huerfanas_res = true
			var pids_res: PackedInt32Array = recurso_datos.plataforma_ids
			var filtrados: Array[Transform3D] = []
			for i in range(transforms.size()):
				var pid_i: int = pids_res[i] if i < pids_res.size() else -1
				if not ids_huerf.has(pid_i):
					filtrados.append(transforms[i])
			transforms_validos = filtrados
			if transforms_validos.is_empty():
				if multimesh:
					multimesh.instance_count = 0
				return

	# Verificar si existen chunks preconstruidos en caché para este recurso y firma de bordes
	var puede_cachear: bool = (not _datos_modificados) and (not archivo_datos_pasto.is_empty()) and (not tiene_huerfanas_res)
	if puede_cachear and _cache_chunks_runtime.has(archivo_datos_pasto):
		var c_chunks: Dictionary = _cache_chunks_runtime[archivo_datos_pasto]
		var islas_cache: Array[Node] = _obtener_islas_escena() if curvar_en_bordes_isla else ([] as Array[Node])
		var firma_actual: int = _calcular_firma_bordes(transforms_validos, islas_cache)
		_ultima_firma_bordes = firma_actual
		if int(c_chunks.get("firma", -1)) == firma_actual and int(c_chunks.get("total", -1)) == transforms_validos.size() and is_equal_approx(float(c_chunks.get("h_pasto", -1.0)), h_pasto) and is_equal_approx(float(c_chunks.get("tam_chunk", -1.0)), tam_chunk) and c_chunks.get("mesh") == mesh_a_usar:
			var items: Array = c_chunks["items"]
			for item in items:
				var mm_c: MultiMesh = item["mm"]
				if mm_c != null and mm_c.instance_count > 0:
					mm_c.visible_instance_count = clampi(int(round(float(mm_c.instance_count) * factor_efectivo)), 1, mm_c.instance_count)
				_instanciar_chunk_node(item["name"], item["pos"], item["aabb"], mm_c, mat_actual, dist_culling)
			if multimesh:
				multimesh.instance_count = 0
				multimesh.custom_aabb = AABB()
			custom_aabb = AABB()
			return

	# Camino rápido: usar chunks pre-horneados directamente desde el .res si coinciden (PC y Móvil)
	if not tiene_huerfanas_res and not _datos_modificados and recurso_datos != null and "chunks_prehorneados" in recurso_datos:
		var pre_chunks: Array = recurso_datos.chunks_prehorneados
		if not pre_chunks.is_empty() and is_equal_approx(float(recurso_datos.tamano_chunk_horneado), tam_chunk):
			var islas_pre: Array[Node] = _obtener_islas_escena() if curvar_en_bordes_isla else ([] as Array[Node])
			var firma_pre: int = _calcular_firma_bordes(transforms_validos, islas_pre)
			_ultima_firma_bordes = firma_pre
			if int(recurso_datos.firma_chunks) == firma_pre:
				var items_pre: Array = []
				for pc in pre_chunks:
					var count_pc: int = int(pc.get("count", 0))
					var buf_pc: PackedFloat32Array = pc.get("buffer", PackedFloat32Array())
					if count_pc <= 0 or buf_pc.size() != count_pc * 16:
						continue
					var mm_pc := MultiMesh.new()
					mm_pc.transform_format = MultiMesh.TRANSFORM_3D
					mm_pc.use_custom_data = true
					mm_pc.mesh = mesh_a_usar
					mm_pc.instance_count = count_pc
					mm_pc.buffer = _permutar_buffer_instancias(buf_pc, count_pc)
					mm_pc.visible_instance_count = clampi(int(round(float(count_pc) * factor_efectivo)), 1, count_pc)
					var aabb_pc: AABB = pc["aabb"]
					mm_pc.custom_aabb = aabb_pc
					_instanciar_chunk_node(pc["name"], pc["pos"], aabb_pc, mm_pc, mat_actual, dist_culling)
					if puede_cachear:
						items_pre.append({"name": pc["name"], "pos": pc["pos"], "aabb": aabb_pc, "mm": mm_pc})
				if puede_cachear and not items_pre.is_empty():
					if _cache_chunks_runtime.size() >= 16:
						_cache_chunks_runtime.clear()
					_cache_chunks_runtime[archivo_datos_pasto] = {
						"firma": firma_pre,
						"total": transforms_validos.size(),
						"h_pasto": h_pasto,
						"tam_chunk": tam_chunk,
						"mesh": mesh_a_usar,
						"items": items_pre
					}
				if multimesh:
					multimesh.instance_count = 0
					multimesh.custom_aabb = AABB()
				custom_aabb = AABB()
				return

	# Fallback: calcular custom_data de bordes y generar chunks permutados con visible_instance_count
	var custom_bordes: PackedColorArray = _calcular_custom_data_bordes(transforms_validos)
	var datos_chunks: Array[Dictionary] = _generar_datos_chunks(transforms_validos, custom_bordes, h_pasto, tam_chunk)
	var items_cache: Array = []
	for dc in datos_chunks:
		var count_dc: int = int(dc["count"])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh_a_usar
		mm.instance_count = count_dc
		mm.buffer = _permutar_buffer_instancias(dc["buffer"], count_dc)
		mm.visible_instance_count = clampi(int(round(float(count_dc) * factor_efectivo)), 1, count_dc)
		mm.custom_aabb = dc["aabb"]
		_instanciar_chunk_node(dc["name"], dc["pos"], dc["aabb"], mm, mat_actual, dist_culling)
		if puede_cachear:
			items_cache.append({"name": dc["name"], "pos": dc["pos"], "aabb": dc["aabb"], "mm": mm})

	if puede_cachear and _ultima_firma_bordes != 0:
		if _cache_chunks_runtime.size() >= 16:
			_cache_chunks_runtime.clear()
		_cache_chunks_runtime[archivo_datos_pasto] = {
			"firma": _ultima_firma_bordes,
			"total": transforms_validos.size(),
			"h_pasto": h_pasto,
			"tam_chunk": tam_chunk,
			"mesh": mesh_a_usar,
			"items": items_cache
		}

	# Vaciar el multimesh propio y AABB en runtime para permitir Frustum Culling limpio por chunks
	if multimesh:
		multimesh.instance_count = 0
		multimesh.custom_aabb = AABB()
	custom_aabb = AABB()

## Helpers de geometría floral procedural
## COLOR.r = pétalos, COLOR.g = centro/polen, COLOR.b = hojas basales
func _agregar_tallo(st: SurfaceTool, base: Vector3, top: Vector3, hw_base: float, hw_top: float, lean: Vector3) -> void:
	var col_tallo := Color(0.0, 0.0, 0.0, 1.0)
	for p_idx in range(2):
		var ang_p: float = float(p_idx) * (PI * 0.5)
		var dir_w := Vector3(cos(ang_p), 0.0, sin(ang_p))
		for s in range(2):
			var t0: float = float(s) * 0.5
			var t1: float = float(s + 1) * 0.5
			var c0: Vector3 = base.lerp(top, t0) + lean * (t0 * t0)
			var c1: Vector3 = base.lerp(top, t1) + lean * (t1 * t1)
			var hw0: float = lerpf(hw_base, hw_top, t0)
			var hw1: float = lerpf(hw_base, hw_top, t1)
			st.set_color(col_tallo); st.set_uv(Vector2(0.0, t0)); st.add_vertex(c0 - dir_w * hw0)
			st.set_color(col_tallo); st.set_uv(Vector2(1.0, t0)); st.add_vertex(c0 + dir_w * hw0)
			st.set_color(col_tallo); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c1 + dir_w * hw1)
			st.set_color(col_tallo); st.set_uv(Vector2(0.0, t0)); st.add_vertex(c0 - dir_w * hw0)
			st.set_color(col_tallo); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c1 + dir_w * hw1)
			st.set_color(col_tallo); st.set_uv(Vector2(0.0, t1)); st.add_vertex(c1 - dir_w * hw1)

func _agregar_hoja_basal(st: SurfaceTool, origen: Vector3, ang: float, largo: float, ancho: float, elevacion: float) -> void:
	var col_hoja := Color(0.0, 0.0, 1.0, 1.0)
	var dir_r := Vector3(cos(ang), elevacion, sin(ang)).normalized()
	var dir_t := Vector3(-sin(ang), 0.0, cos(ang))
	var p_base := origen
	var p_mid_l := origen + dir_r * (largo * 0.48) - dir_t * (ancho * 0.5) + Vector3(0.0, 0.015, 0.0)
	var p_mid_r := origen + dir_r * (largo * 0.48) + dir_t * (ancho * 0.5) + Vector3(0.0, 0.015, 0.0)
	var p_tip := origen + dir_r * largo - Vector3(0.0, largo * 0.14, 0.0)
	st.set_color(col_hoja); st.set_uv(Vector2(0.0, 0.12)); st.add_vertex(p_base)
	st.set_color(col_hoja); st.set_uv(Vector2(0.55, 0.25)); st.add_vertex(p_mid_l)
	st.set_color(col_hoja); st.set_uv(Vector2(0.55, 0.25)); st.add_vertex(p_mid_r)
	st.set_color(col_hoja); st.set_uv(Vector2(0.55, 0.25)); st.add_vertex(p_mid_l)
	st.set_color(col_hoja); st.set_uv(Vector2(1.0, 0.22)); st.add_vertex(p_tip)
	st.set_color(col_hoja); st.set_uv(Vector2(0.55, 0.25)); st.add_vertex(p_mid_r)

func _agregar_corola_abierta(st: SurfaceTool, centro: Vector3, num_petalos: int, radio: float, ancho: float, inclinacion: float, r_btn: float, h_btn: float) -> void:
	var col_pet := Color(1.0, 0.0, 0.0, 1.0)
	for i in range(num_petalos):
		var ang: float = float(i) * (TAU / float(num_petalos))
		var dir_r := Vector3(cos(ang), inclinacion, sin(ang)).normalized()
		var dir_t := Vector3(-sin(ang), 0.0, cos(ang))
		var p_base := centro + dir_r * (radio * 0.14)
		var p_mid_l := centro + dir_r * (radio * 0.58) - dir_t * (ancho * 0.52) + Vector3(0.0, 0.01, 0.0)
		var p_mid_r := centro + dir_r * (radio * 0.58) + dir_t * (ancho * 0.52) + Vector3(0.0, 0.01, 0.0)
		var p_tip := centro + dir_r * radio + Vector3(0.0, 0.016, 0.0)
		st.set_color(col_pet); st.set_uv(Vector2(0.10, 0.94)); st.add_vertex(p_base)
		st.set_color(col_pet); st.set_uv(Vector2(0.62, 0.98)); st.add_vertex(p_mid_l)
		st.set_color(col_pet); st.set_uv(Vector2(0.62, 0.98)); st.add_vertex(p_mid_r)
		st.set_color(col_pet); st.set_uv(Vector2(0.62, 0.98)); st.add_vertex(p_mid_l)
		st.set_color(col_pet); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_tip)
		st.set_color(col_pet); st.set_uv(Vector2(0.62, 0.98)); st.add_vertex(p_mid_r)

	var col_btn := Color(0.0, 1.0, 0.0, 1.0)
	var apex := centro + Vector3(0.0, h_btn + 0.012, 0.0)
	for i in range(6):
		var a0: float = float(i) * (TAU / 6.0)
		var a1: float = float(i + 1) * (TAU / 6.0)
		var b0 := centro + Vector3(cos(a0) * r_btn, 0.012, sin(a0) * r_btn)
		var b1 := centro + Vector3(cos(a1) * r_btn, 0.012, sin(a1) * r_btn)
		st.set_color(col_btn); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(apex)
		st.set_color(col_btn); st.set_uv(Vector2(0.7, 0.97)); st.add_vertex(b0)
		st.set_color(col_btn); st.set_uv(Vector2(0.7, 0.97)); st.add_vertex(b1)

func _crear_malla_flor_especie(especie: String) -> ArrayMesh:
	var h_cfg: float = clampf(altura_flor, 0.14, 0.9)
	var key_cache: String = "%s_%.3f" % [especie, h_cfg]
	if _mesh_flor_cache.has(key_cache):
		return _mesh_flor_cache[key_cache] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	match especie:
		"margarita":
			var top := Vector3(0.0, h_cfg, 0.0)
			var lean := Vector3(0.022, 0.0, 0.0)
			_agregar_tallo(st, Vector3.ZERO, top, 0.015, 0.010, lean)
			_agregar_hoja_basal(st, Vector3(0.0, 0.04, 0.0), 0.3, h_cfg * 0.42, 0.065, 0.55)
			_agregar_hoja_basal(st, Vector3(0.0, 0.06, 0.0), 3.4, h_cfg * 0.38, 0.060, 0.50)
			_agregar_corola_abierta(st, top + lean, 7, h_cfg * 0.36, h_cfg * 0.14, 0.16, h_cfg * 0.10, h_cfg * 0.06)

		"tulipan":
			var h_t: float = h_cfg * 1.12
			var top := Vector3(0.0, h_t, 0.0)
			var lean := Vector3(0.018, 0.0, 0.012)
			_agregar_tallo(st, Vector3.ZERO, top, 0.018, 0.012, lean)
			_agregar_hoja_basal(st, Vector3(0.0, 0.02, 0.0), 0.8, h_t * 0.58, 0.095, 1.35)
			_agregar_hoja_basal(st, Vector3(0.0, 0.03, 0.0), 3.9, h_t * 0.52, 0.088, 1.28)
			# Cáliz acopado vertical de 4 pétalos en forma de copa/campana
			var centro := top + lean
			var col_pet := Color(1.0, 0.0, 0.0, 1.0)
			var r_cup: float = h_cfg * 0.24
			var h_cup: float = h_cfg * 0.38
			for i in range(4):
				var ang: float = float(i) * (TAU / 4.0) + 0.35
				var dir_r := Vector3(cos(ang), 0.0, sin(ang))
				var dir_t := Vector3(-sin(ang), 0.0, cos(ang))
				var p_base := centro + dir_r * (r_cup * 0.18)
				var p_mid_l := centro + dir_r * (r_cup * 0.92) - dir_t * (r_cup * 0.68) + Vector3(0.0, h_cup * 0.52, 0.0)
				var p_mid_r := centro + dir_r * (r_cup * 0.92) + dir_t * (r_cup * 0.68) + Vector3(0.0, h_cup * 0.52, 0.0)
				var p_tip := centro + dir_r * (r_cup * 0.72) + Vector3(0.0, h_cup, 0.0)
				st.set_color(col_pet); st.set_uv(Vector2(0.05, 0.88)); st.add_vertex(p_base)
				st.set_color(col_pet); st.set_uv(Vector2(0.55, 0.95)); st.add_vertex(p_mid_l)
				st.set_color(col_pet); st.set_uv(Vector2(0.55, 0.95)); st.add_vertex(p_mid_r)
				st.set_color(col_pet); st.set_uv(Vector2(0.55, 0.95)); st.add_vertex(p_mid_l)
				st.set_color(col_pet); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_tip)
				st.set_color(col_pet); st.set_uv(Vector2(0.55, 0.95)); st.add_vertex(p_mid_r)

		"lavanda":
			var h_l: float = h_cfg * 1.38
			var lean := Vector3(0.032, 0.0, 0.0)
			_agregar_tallo(st, Vector3.ZERO, Vector3(0.0, h_l * 0.96, 0.0), 0.014, 0.008, lean)
			_agregar_hoja_basal(st, Vector3(0.0, 0.02, 0.0), 0.5, h_l * 0.30, 0.048, 0.95)
			_agregar_hoja_basal(st, Vector3(0.0, 0.03, 0.0), 3.6, h_l * 0.28, 0.045, 0.85)
			# 4 pisos escalonados de florecitas en espiga
			var col_pet := Color(1.0, 0.0, 0.0, 1.0)
			for nivel in range(4):
				var tn: float = 0.56 + float(nivel) * 0.125
				var pos_n := Vector3(lean.x * tn * tn, h_l * tn, 0.0)
				var esc_n: float = lerpf(1.0, 0.62, float(nivel) / 3.0)
				for k in range(3):
					var ang: float = float(k) * (TAU / 3.0) + float(nivel) * 1.15
					var dir_r := Vector3(cos(ang), 0.45, sin(ang)).normalized()
					var dir_t := Vector3(-sin(ang), 0.0, cos(ang))
					var r_b: float = h_cfg * 0.14 * esc_n
					var w_b: float = h_cfg * 0.085 * esc_n
					var p0 := pos_n + dir_r * 0.008
					var pl := pos_n + dir_r * (r_b * 0.65) - dir_t * w_b + Vector3(0.0, 0.014, 0.0)
					var pr := pos_n + dir_r * (r_b * 0.65) + dir_t * w_b + Vector3(0.0, 0.014, 0.0)
					var pt := pos_n + dir_r * r_b + Vector3(0.0, 0.036 * esc_n, 0.0)
					st.set_color(col_pet); st.set_uv(Vector2(0.15, tn)); st.add_vertex(p0)
					st.set_color(col_pet); st.set_uv(Vector2(0.65, tn + 0.03)); st.add_vertex(pl)
					st.set_color(col_pet); st.set_uv(Vector2(0.65, tn + 0.03)); st.add_vertex(pr)
					st.set_color(col_pet); st.set_uv(Vector2(0.65, tn + 0.03)); st.add_vertex(pl)
					st.set_color(col_pet); st.set_uv(Vector2(1.0, tn + 0.06)); st.add_vertex(pt)
					st.set_color(col_pet); st.set_uv(Vector2(0.65, tn + 0.03)); st.add_vertex(pr)

		_:
			# "ramillete": 3 pequeños brotes ramificados a distintas alturas
			var brotes := [
				{"off": Vector3(0.0, h_cfg * 0.90, 0.0), "lean": Vector3(0.02, 0.0, 0.0), "rad": h_cfg * 0.22},
				{"off": Vector3(0.085, h_cfg * 0.68, 0.045), "lean": Vector3(0.025, 0.0, 0.018), "rad": h_cfg * 0.18},
				{"off": Vector3(-0.075, h_cfg * 0.74, -0.055), "lean": Vector3(-0.02, 0.0, -0.022), "rad": h_cfg * 0.19},
			]
			_agregar_hoja_basal(st, Vector3(0.0, 0.02, 0.0), 1.4, h_cfg * 0.36, 0.062, 0.45)
			_agregar_hoja_basal(st, Vector3(0.0, 0.02, 0.0), 4.5, h_cfg * 0.34, 0.058, 0.42)
			for br in brotes:
				var top_b: Vector3 = br["off"]
				var lean_b: Vector3 = br["lean"]
				var rad_b: float = float(br["rad"])
				_agregar_tallo(st, Vector3.ZERO, top_b, 0.012, 0.008, lean_b)
				_agregar_corola_abierta(st, top_b + lean_b, 5, rad_b, rad_b * 0.56, 0.24, rad_b * 0.28, rad_b * 0.15)

	st.generate_normals()
	var mesh_flor: ArrayMesh = st.commit()
	if mesh_flor != null:
		_mesh_flor_cache[key_cache] = mesh_flor
	return mesh_flor

func _obtener_indices_plataformas_excluidas_flores() -> Dictionary:
	var excluidas: Dictionary = {}
	if not is_inside_tree() or tabla_plataformas.is_empty():
		return excluidas
	for pid in range(tabla_plataformas.size()):
		var ruta_p: String = tabla_plataformas[pid]
		if ruta_p.is_empty():
			continue
		if ruta_p.to_lower().contains("espiritual"):
			excluidas[pid] = true
			continue
		var nodo := get_node_or_null(ruta_p)
		if is_instance_valid(nodo):
			if "tipo_comportamiento" in nodo and int(nodo.tipo_comportamiento) != 0:
				excluidas[pid] = true
			elif "disparador_objetivo" in nodo and nodo.disparador_objetivo != null:
				excluidas[pid] = true
	return excluidas

func _construir_flores(transforms: Array[Transform3D]) -> void:
	if not is_inside_tree():
		return
	# Limpiar antiguo nodo único FloresMultiMesh si existiera de versiones previas
	var antiguo := get_node_or_null("FloresMultiMesh")
	if is_instance_valid(antiguo):
		antiguo.queue_free()

	_asegurar_materiales_especies_flores()

	for esp in ESPECIES_FLORES:
		var id_e: String = str(esp["id"])
		var nombre_e: String = str(esp["nodo"])
		var mm_n: MultiMeshInstance3D = _flores_multimeshes.get(id_e, null)
		if not is_instance_valid(mm_n):
			var existente := get_node_or_null(nombre_e)
			if existente is MultiMeshInstance3D:
				mm_n = existente as MultiMeshInstance3D
			else:
				mm_n = MultiMeshInstance3D.new()
				mm_n.name = nombre_e
				add_child(mm_n)
			_flores_multimeshes[id_e] = mm_n
		# Nunca asignar owner para no inflar la escena .tscn con instancias procedurales
		mm_n.owner = null
		mm_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_n.ignore_occlusion_culling = true
		mm_n.visibility_range_end = 0.0
		mm_n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mm_n.extra_cull_margin = 24.0
		if not mm_n.is_in_group("sin_culling_distancia"):
			mm_n.add_to_group("sin_culling_distancia")

	if not habilitar_flores or proporcion_flores <= 0.0001 or transforms.is_empty():
		for mm_n in obtener_multimeshes_flores():
			if mm_n.multimesh != null:
				mm_n.multimesh.instance_count = 0
			mm_n.visible = false
		return

	var plat_excluidas: Dictionary = _obtener_indices_plataformas_excluidas_flores()
	var pids_arr: PackedInt32Array = PackedInt32Array()
	if not _datos_modificados and recurso_datos != null and "plataforma_ids" in recurso_datos:
		pids_arr = recurso_datos.plataforma_ids
	elif plataformas_pasto_pintado.size() == transforms.size():
		pids_arr = plataformas_pasto_pintado

	# Fallback espacial: excluir también por elipse de islas espirituales/dinámicas si algún id no vino etiquetado
	var islas_excl_nodos: Array[Node3D] = []
	for isla in _obtener_islas_escena():
		if not (isla is Node3D):
			continue
		var es_dinamica: bool = isla.name.to_lower().contains("espiritual")
		if not es_dinamica and "tipo_comportamiento" in isla and int(isla.tipo_comportamiento) != 0:
			es_dinamica = true
		if not es_dinamica and "disparador_objetivo" in isla and isla.disparador_objetivo != null:
			es_dinamica = true
		if es_dinamica:
			islas_excl_nodos.append(isla as Node3D)

	var tf_por_esp := {"margarita": [] as Array[Transform3D], "tulipan": [] as Array[Transform3D], "lavanda": [] as Array[Transform3D], "ramillete": [] as Array[Transform3D]}
	var c_por_esp := {"margarita": [] as Array[Color], "tulipan": [] as Array[Color], "lavanda": [] as Array[Color], "ramillete": [] as Array[Color]}

	var esc_min: float = minf(escala_flores.x, escala_flores.y)
	var esc_max: float = maxf(escala_flores.x, escala_flores.y)
	var prob_base: float = clampf(proporcion_flores, 0.0, 0.35)

	for i in range(transforms.size()):
		if i < pids_arr.size() and plat_excluidas.has(pids_arr[i]):
			continue

		var t_orig: Transform3D = transforms[i]
		var p: Vector3 = t_orig.origin

		if not islas_excl_nodos.is_empty():
			var p_w: Vector3 = to_global(p)
			var en_espiritual := false
			for isla_e in islas_excl_nodos:
				if "ancho" in isla_e and "largo" in isla_e:
					var pl: Vector3 = isla_e.to_local(p_w)
					if absf(pl.y) < 3.5:
						var rx: float = maxf(float(isla_e.ancho) * 0.55, 0.5)
						var rz: float = maxf(float(isla_e.largo) * 0.55, 0.5)
						if Vector2(pl.x / rx, pl.z / rz).length() <= 1.05:
							en_espiritual = true
							break
			if en_espiritual:
				continue

		# Clustering orgánico en parches para que las flores crezcan en grupitos naturales
		var cluster: float = sin(p.x * 0.42 + cos(p.z * 0.37) * 1.3) * cos(p.z * 0.48 - sin(p.x * 0.31) * 1.1)
		var peso_cluster: float = clampf((cluster + 0.55) / 1.45, 0.0, 1.0)
		var h1: float = fposmod(sin(p.x * 127.1 + p.z * 311.7 + float(i) * 0.13) * 43758.5453123, 1.0)
		var umbral: float = prob_base * lerpf(0.28, 2.35, peso_cluster * peso_cluster)
		if h1 > umbral:
			continue

		var h2: float = fposmod(sin(p.x * 269.5 + p.z * 183.3) * 23421.631, 1.0)
		var h3: float = fposmod(sin(p.x * 419.2 + p.z * 371.9) * 15973.311, 1.0)

		# Selector espacial de especie en micro-grupos mezclados (evita concentrar una especie en un solo lado)
		var onda_esp: float = 0.5 + 0.5 * sin(p.x * 1.15 - p.z * 1.25 + cos(p.z * 0.95 + p.x * 0.72) * 1.6)
		var hash_esp: float = fposmod(sin(p.x * 73.1 + p.z * 197.3 + float(i) * 1.37) * 28411.73, 1.0)
		var selector_esp: float = fposmod(lerpf(onda_esp, hash_esp, 0.65), 1.0)
		var id_esp: String = "margarita"
		if selector_esp < 0.28:
			id_esp = "margarita"
		elif selector_esp < 0.53:
			id_esp = "tulipan"
		elif selector_esp < 0.77:
			id_esp = "lavanda"
		else:
			id_esp = "ramillete"

		var s_val: float = lerpf(esc_min, esc_max, h2)
		var up_dir: Vector3 = t_orig.basis.y.normalized()
		if up_dir.length_squared() < 0.001:
			up_dir = Vector3.UP
		var ref_vec: Vector3 = Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
		var right_dir: Vector3 = ref_vec.cross(up_dir).normalized()
		var fwd_dir: Vector3 = up_dir.cross(right_dir).normalized()
		var rot_y: float = h3 * TAU
		var basis_base := Basis(right_dir, up_dir, fwd_dir)
		var basis_flor := (basis_base * Basis(Vector3.UP, rot_y)).scaled(Vector3(s_val, s_val * lerpf(0.86, 1.18, h2), s_val))

		(tf_por_esp[id_esp] as Array[Transform3D]).append(Transform3D(basis_flor, p))
		var tono_parche: float = fposmod(sin(floor(p.x * 0.32) * 19.7 + floor(p.z * 0.32) * 47.3) * 913.17, 1.0)
		var selector_color: float = fposmod(lerpf(tono_parche, h2, 0.42), 0.999)
		(c_por_esp[id_esp] as Array[Color]).append(Color(selector_color, h3, peso_cluster, 1.0))

	var factor_dens: float = _obtener_factor_densidad_efectivo() if not Engine.is_editor_hint() else 1.0
	for esp in ESPECIES_FLORES:
		var id_e: String = str(esp["id"])
		var mm_n: MultiMeshInstance3D = _flores_multimeshes[id_e]
		var arr_t: Array[Transform3D] = tf_por_esp[id_e]
		var arr_c: Array[Color] = c_por_esp[id_e]
		if arr_t.is_empty():
			if mm_n.multimesh != null:
				mm_n.multimesh.instance_count = 0
			mm_n.visible = false
			continue

		var mesh_e := _crear_malla_flor_especie(id_e)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh_e
		var count_f: int = arr_t.size()
		# Barajar Fisher-Yates determinista para que al reducir densidad (Medio/Bajo)
		# las flores se reduzcan de forma uniforme en todas las zonas sin borrar islas enteras.
		if count_f > 2:
			var rng_f := RandomNumberGenerator.new()
			rng_f.seed = 0x5F10E5 + absi(hash(id_e)) + count_f * 31
			for i in range(count_f - 1, 0, -1):
				var j: int = rng_f.randi_range(0, i)
				if j != i:
					var tmp_t: Transform3D = arr_t[i]
					arr_t[i] = arr_t[j]
					arr_t[j] = tmp_t
					var tmp_c: Color = arr_c[i]
					arr_c[i] = arr_c[j]
					arr_c[j] = tmp_c
		mm.instance_count = count_f
		var min_p := Vector3(INF, INF, INF)
		var max_p := Vector3(-INF, -INF, -INF)
		for i in range(count_f):
			var tf: Transform3D = arr_t[i]
			mm.set_instance_transform(i, tf)
			mm.set_instance_custom_data(i, arr_c[i])
			var orig: Vector3 = tf.origin
			min_p.x = minf(min_p.x, orig.x)
			min_p.y = minf(min_p.y, orig.y)
			min_p.z = minf(min_p.z, orig.z)
			max_p.x = maxf(max_p.x, orig.x)
			max_p.y = maxf(max_p.y, orig.y)
			max_p.z = maxf(max_p.z, orig.z)

		var aabb_f := AABB(min_p - Vector3(0.5, 0.2, 0.5), (max_p - min_p) + Vector3(1.0, altura_flor + 1.2, 1.0))
		mm.custom_aabb = aabb_f
		mm_n.custom_aabb = aabb_f
		mm_n.multimesh = mm
		if not Engine.is_editor_hint():
			mm.visible_instance_count = clampi(int(round(float(count_f) * factor_dens)), 1, count_f)
		mm_n.visible = true

	_actualizar_material_flores(material_override == material_espiritual)

## Crea una malla de briznas afiladas en punta indexada con LOD adaptativo (PC vs Móvil)
func _crear_malla_pasto_procedural() -> ArrayMesh:
	var num_briznas: int = max(1, briznas_por_manojo if briznas_por_manojo != null else 1)
	var h_cfg: float = alto_pasto if (alto_pasto != null and alto_pasto > 0.0) else 0.25
	var w_cfg: float = ancho_pasto if (ancho_pasto != null and ancho_pasto > 0.0) else 0.30
	var curva_cfg: float = curvatura_puntas if curvatura_puntas != null else 0.10
	var es_movil: bool = _es_entorno_movil()
	var segmentos: int = clampi(segmentos_brizna_movil if es_movil else segmentos_brizna_pc, 1, 4)
	if es_movil and factor_densidad_movil < 0.99:
		var usar_compensacion_grosor: bool = simular_modo_movil_en_editor
		if not usar_compensacion_grosor:
			var tiene_gfx: bool = false
			if is_inside_tree():
				var gfx = get_tree().root.get_node_or_null("GraphicsConfigManager")
				tiene_gfx = is_instance_valid(gfx) and gfx.has_method("obtener_factor_densidad_pasto")
			usar_compensacion_grosor = not tiene_gfx
		if usar_compensacion_grosor:
			w_cfg *= lerpf(1.0, 1.18, 1.0 - factor_densidad_movil)

	var m_key := "%d_%d_%.4f_%.4f_%.4f" % [num_briznas, segmentos, h_cfg, w_cfg, curva_cfg]
	if _mesh_pasto_cache.has(m_key):
		return _mesh_pasto_cache[m_key] as ArrayMesh

	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rng = RandomNumberGenerator.new()
	rng.seed = 12345 # Semilla constante para que la forma base del mechón sea consistente

	var niveles_t: Array[float] = []
	var anchos_rel: Array[float] = []
	match segmentos:
		1:
			niveles_t = [0.0]
			anchos_rel = [0.50]
		2:
			niveles_t = [0.0, 0.52]
			anchos_rel = [0.50, 0.33]
		3:
			niveles_t = [0.0, 0.35, 0.70]
			anchos_rel = [0.50, 0.40, 0.22]
		_:
			niveles_t = [0.0, 0.28, 0.56, 0.80]
			anchos_rel = [0.50, 0.43, 0.32, 0.17]

	for i in range(num_briznas):
		var angulo_base: float = float(i) * (TAU / float(num_briznas))
		var angulo: float = angulo_base + rng.randf_range(-0.15, 0.15)
		var cos_a: float = cos(angulo)
		var sin_a: float = sin(angulo)

		var perp_x: float = -sin_a
		var perp_z: float = cos_a

		var factor_alto: float = rng.randf_range(0.85, 1.15)
		var h_actual: float = h_cfg * factor_alto
		var curva: float = curva_cfg * factor_alto
		var normal: Vector3 = Vector3(cos_a * 0.45, 0.78, sin_a * 0.45).normalized()

		var pts_l: Array[Vector3] = []
		var pts_r: Array[Vector3] = []

		for k in range(niveles_t.size()):
			var tk: float = niveles_t[k]
			var wk: float = w_cfg * anchos_rel[k]
			var hk: float = h_actual * tk
			var off_k: float = curva * pow(tk, 1.5)
			var centro_k := Vector3(cos_a * off_k, hk, sin_a * off_k)
			pts_l.append(centro_k + Vector3(-perp_x * wk, 0.0, -perp_z * wk))
			pts_r.append(centro_k + Vector3(perp_x * wk, 0.0, perp_z * wk))

		var p_tip := Vector3(cos_a * curva, h_actual, sin_a * curva)

		for k in range(niveles_t.size() - 1):
			var t0: float = niveles_t[k]
			var t1: float = niveles_t[k + 1]
			var bl: Vector3 = pts_l[k]
			var br: Vector3 = pts_r[k]
			var tl: Vector3 = pts_l[k + 1]
			var tr: Vector3 = pts_r[k + 1]

			st.set_normal(normal)
			st.set_uv(Vector2(0.0, t0))
			st.add_vertex(bl)

			st.set_normal(normal)
			st.set_uv(Vector2(1.0, t0))
			st.add_vertex(br)

			st.set_normal(normal)
			st.set_uv(Vector2(0.85, t1))
			st.add_vertex(tr)

			st.set_normal(normal)
			st.set_uv(Vector2(0.0, t0))
			st.add_vertex(bl)

			st.set_normal(normal)
			st.set_uv(Vector2(0.85, t1))
			st.add_vertex(tr)

			st.set_normal(normal)
			st.set_uv(Vector2(0.15, t1))
			st.add_vertex(tl)

		var last_idx: int = niveles_t.size() - 1
		var t_last: float = niveles_t[last_idx]
		st.set_normal(normal)
		st.set_uv(Vector2(0.15, t_last))
		st.add_vertex(pts_l[last_idx])

		st.set_normal(normal)
		st.set_uv(Vector2(0.85, t_last))
		st.add_vertex(pts_r[last_idx])

		st.set_normal(normal)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(p_tip)

	st.index()
	var m_res := st.commit()
	if _mesh_pasto_cache.size() >= 32:
		_mesh_pasto_cache.clear()
	_mesh_pasto_cache[m_key] = m_res
	return m_res

func _sincronizar_todas_las_islas_y_bordes(recargar_desde_disco: bool = false) -> void:
	if recargar_desde_disco and not archivo_datos_pasto.is_empty() and ResourceLoader.exists(archivo_datos_pasto):
		recurso_datos = ResourceLoader.load(archivo_datos_pasto, "", ResourceLoader.CACHE_MODE_REPLACE)
		if recurso_datos != null and "transforms" in recurso_datos:
			datos_pasto_pintado = (recurso_datos.transforms as Array[Transform3D]).duplicate()
			_indices_por_isla.clear()
			_datos_modificados = false
	if modo_distribucion == 0:
		var islas: Array[Node] = _obtener_islas_escena()
		for isla in islas:
			if is_instance_valid(isla):
				if "_silueta_modificada_por_usuario" in isla:
					isla._silueta_modificada_por_usuario = false
				adaptar_a_superficie_isla(isla)
	generar()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if not interactuar_con_personajes:
		return

	if _shader_mat == null and material_override is ShaderMaterial:
		_shader_mat = material_override as ShaderMaterial

	if _shader_mat == null:
		return

	# Reintentar búsqueda de personajes si aún no son válidos (restringido a 1 vez por segundo para evitar GC churn)
	if not is_instance_valid(_jugador_ref) or not is_instance_valid(_fantasma_ref):
		_tiempo_reintento_busqueda += _delta
		if _tiempo_reintento_busqueda >= 1.0:
			_tiempo_reintento_busqueda = 0.0
			_buscar_referencias_personajes()

	# Actualizar posición Jugador solo si se movió (dirty check para evitar llamadas redundantes)
	var pos_j = _jugador_ref.global_position if is_instance_valid(_jugador_ref) else Vector3(0, 9999, 0)
	if pos_j.distance_squared_to(_pos_jugador_ant) > 0.0004:
		_pos_jugador_ant = pos_j
		_shader_mat.set_shader_parameter("posicion_jugador", pos_j)
		for sm_fj in _flores_shaders_activos:
			if is_instance_valid(sm_fj):
				sm_fj.set_shader_parameter("posicion_jugador", pos_j)

	# Actualizar posición Fantasma solo si se movió
	var pos_f = _fantasma_ref.global_position if is_instance_valid(_fantasma_ref) else Vector3(0, 9999, 0)
	if pos_f.distance_squared_to(_pos_fantasma_ant) > 0.0004:
		_pos_fantasma_ant = pos_f
		_shader_mat.set_shader_parameter("posicion_fantasma", pos_f)
		for sm_ff in _flores_shaders_activos:
			if is_instance_valid(sm_ff):
				sm_ff.set_shader_parameter("posicion_fantasma", pos_f)

# ==============================================================================
# GESTIÓN DE PLATAFORMAS, RELLENO AUTOMÁTICO, RECONSTRUCCIÓN Y RALEO
# ==============================================================================

func obtener_ruta_plataforma(nodo: Node) -> String:
	if not is_instance_valid(nodo):
		return ""
	if is_inside_tree() and nodo.is_inside_tree():
		return String(get_path_to(nodo))
	return nodo.name

func obtener_o_crear_id_plataforma(ruta: String) -> int:
	if ruta.is_empty():
		return -1
	var idx: int = tabla_plataformas.find(ruta)
	if idx != -1:
		return idx
	tabla_plataformas.append(ruta)
	return tabla_plataformas.size() - 1

func _es_id_plataforma_bloqueado(plat_id: int) -> bool:
	if plat_id < 0 or plat_id >= tabla_plataformas.size():
		return false
	return es_plataforma_bloqueada(tabla_plataformas[plat_id])

func es_plataforma_bloqueada(nodo_o_ruta: Variant) -> bool:
	var ruta: String = ""
	if nodo_o_ruta is Node:
		ruta = obtener_ruta_plataforma(nodo_o_ruta as Node)
	elif nodo_o_ruta is String:
		ruta = nodo_o_ruta as String
	if ruta.is_empty() or not configuracion_plataformas.has(ruta):
		return false
	var cfg = configuracion_plataformas[ruta]
	return bool(cfg.get("bloqueada", false)) if cfg is Dictionary else false

func establecer_plataforma_bloqueada(nodo_o_ruta: Variant, bloqueada: bool) -> void:
	var ruta: String = ""
	if nodo_o_ruta is Node:
		ruta = obtener_ruta_plataforma(nodo_o_ruta as Node)
	elif nodo_o_ruta is String:
		ruta = nodo_o_ruta as String
	if ruta.is_empty():
		return
	obtener_o_crear_id_plataforma(ruta)
	var cfg: Dictionary = {}
	if configuracion_plataformas.has(ruta) and configuracion_plataformas[ruta] is Dictionary:
		cfg = (configuracion_plataformas[ruta] as Dictionary).duplicate()
	cfg["bloqueada"] = bloqueada
	configuracion_plataformas[ruta] = cfg
	_datos_modificados = true

func _es_nodo_ignorado_plataforma(nodo: Node) -> bool:
	if not is_instance_valid(nodo) or nodo == self:
		return true
	if nodo.name.begins_with("_GizmoPincelPasto") or nodo.name.begins_with("PastoChunk_"):
		return true
	var actual: Node = nodo
	var root_node: Node = get_tree().root if is_inside_tree() else null
	while actual != null and actual != root_node:
		if actual == self or actual is CharacterBody3D:
			return true
		for g in ["vivos", "fantasmas", "personajes", "coleccionables", "interactivos", "faroles", "monedas", "botones", "generador_pasto"]:
			if actual.is_in_group(g):
				return true
		var n: String = actual.name.to_lower()
		if n.begins_with("jugador") or n.begins_with("fantasma") or n.begins_with("farol") \
		   or n.begins_with("moneda") or n.begins_with("cristal") or n.begins_with("boton") \
		   or n.begins_with("interruptor") or n.begins_with("goal") or n.begins_with("puerta") \
		   or n.begins_with("caja_empujable") or n.begins_with("arbol") or n.begins_with("islaslejanas"):
			return true
		actual = actual.get_parent()
	return false

func obtener_plataformas_disponibles() -> Array[Node]:
	var resultado: Array[Node] = []
	var visitados: Dictionary = {}
	var raiz: Node = get_tree().edited_scene_root if (Engine.is_editor_hint() and is_inside_tree()) else (get_tree().current_scene if is_inside_tree() else get_parent())
	if not is_instance_valid(raiz):
		raiz = get_parent()
	if not is_instance_valid(raiz):
		return resultado

	# 1. Primero todas las IslaFlotante
	var islas: Array[Node] = _obtener_islas_escena()
	for isla in islas:
		if is_instance_valid(isla) and not visitados.has(isla) and not _es_nodo_ignorado_plataforma(isla):
			visitados[isla] = true
			resultado.append(isla)

	# 2. Plataformas StaticBody3D / CSGShape3D que no estén dentro de una IslaFlotante ya listada
	var cola: Array[Node] = [raiz]
	while not cola.is_empty():
		var cur: Node = cola.pop_front()
		for hijo in cur.get_children():
			cola.append(hijo)
		if visitados.has(cur) or _es_nodo_ignorado_plataforma(cur):
			continue
		var dentro_de_isla := false
		var p: Node = cur.get_parent()
		while is_instance_valid(p):
			if visitados.has(p) and p.has_method("calcular_altura_en"):
				dentro_de_isla = true
				break
			p = p.get_parent()
		if dentro_de_isla:
			continue
		if cur is StaticBody3D or cur is CSGShape3D:
			visitados[cur] = true
			resultado.append(cur)
	return resultado

func obtener_estadisticas_plataformas() -> Dictionary:
	var conteos: Dictionary = {}
	var datos: Array[Transform3D] = obtener_datos_pintados()
	var total: int = datos.size()
	var plat_ids: PackedInt32Array
	if _datos_modificados or not datos_pasto_pintado.is_empty():
		plat_ids = plataformas_pasto_pintado
	elif recurso_datos != null and "plataforma_ids" in recurso_datos:
		plat_ids = recurso_datos.plataforma_ids
		_cargar_metadatos_plataformas_desde_recurso()
	var n_ids: int = plat_ids.size()
	for i in range(mini(total, n_ids)):
		var pid: int = plat_ids[i]
		if pid >= 0 and pid < tabla_plataformas.size():
			var ruta: String = tabla_plataformas[pid]
			conteos[ruta] = int(conteos.get(ruta, 0)) + 1
	return conteos

func obtener_estadisticas_rendimiento() -> Dictionary:
	var total: int = obtener_datos_pintados().size()
	var num_briznas: int = max(1, briznas_por_manojo if briznas_por_manojo != null else 1)
	var seg_pc: int = clampi(segmentos_brizna_pc, 2, 4)
	var seg_mov: int = clampi(segmentos_brizna_movil, 1, 4)
	var tris_por_brizna_pc: int = (seg_pc * 2 - 1) * num_briznas
	var tris_por_brizna_mov: int = (seg_mov * 2 - 1) * num_briznas
	var inst_movil: int = int(round(float(total) * clampf(factor_densidad_movil, 0.2, 1.0)))
	var estado: String = "optimo"
	if inst_movil > 70000:
		estado = "alto"
	elif inst_movil > 35000:
		estado = "moderado"
	return {
		"total_instancias": total,
		"instancias_movil": inst_movil,
		"triangulos_pc": total * tris_por_brizna_pc,
		"triangulos_movil": inst_movil * tris_por_brizna_mov,
		"estado_movil": estado
	}

func limpiar_plataforma(nodo_plataforma: Node, forzar: bool = false) -> int:
	if not is_instance_valid(nodo_plataforma):
		return 0
	var ruta: String = obtener_ruta_plataforma(nodo_plataforma)
	if not forzar and es_plataforma_bloqueada(ruta):
		return 0
	if modo_distribucion != 0:
		modo_distribucion = 0
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return 0

	var target_id: int = tabla_plataformas.find(ruta)
	var a_borrar_set: Dictionary = {}
	if target_id != -1:
		for i in range(plataformas_pasto_pintado.size()):
			if plataformas_pasto_pintado[i] == target_id:
				a_borrar_set[i] = true

	# Compatibilidad con briznas legadas (id == -1) sobre IslaFlotante
	if nodo_plataforma.has_method("calcular_altura_en"):
		_indices_por_isla.erase(nodo_plataforma)
		var idxs_isla: Array = _obtener_indices_de_isla(nodo_plataforma)
		for idx_v in idxs_isla:
			var idx_i: int = int(idx_v)
			if idx_i < plataformas_pasto_pintado.size() and plataformas_pasto_pintado[idx_i] == -1:
				a_borrar_set[idx_i] = true

	if a_borrar_set.is_empty():
		return 0

	var indices_borrar: Array[int] = []
	for k in a_borrar_set.keys():
		indices_borrar.append(int(k))
	_eliminar_indices_swap_remove(indices_borrar)
	return indices_borrar.size()

func _aabb_local_de_shape(shape: Shape3D) -> Dictionary:
	if shape is BoxShape3D:
		var ext: Vector3 = (shape as BoxShape3D).size * 0.5
		return {"aabb": AABB(-ext, ext * 2.0), "es_cilindro": false}
	elif shape is CylinderShape3D:
		var cyl := shape as CylinderShape3D
		var r: float = cyl.radius
		var hh: float = cyl.height * 0.5
		return {"aabb": AABB(Vector3(-r, -hh, -r), Vector3(r * 2.0, hh * 2.0, r * 2.0)), "es_cilindro": true}
	elif shape is CapsuleShape3D:
		var cap := shape as CapsuleShape3D
		var r: float = cap.radius
		var hh: float = cap.height * 0.5
		return {"aabb": AABB(Vector3(-r, -hh, -r), Vector3(r * 2.0, hh * 2.0, r * 2.0)), "es_cilindro": true}
	elif shape is SphereShape3D:
		var sph := shape as SphereShape3D
		var r: float = sph.radius
		return {"aabb": AABB(Vector3(-r, -r, -r), Vector3(r * 2.0, r * 2.0, r * 2.0)), "es_cilindro": true}
	var dbg_mesh: Mesh = shape.get_debug_mesh() if shape != null else null
	if dbg_mesh != null:
		return {"aabb": dbg_mesh.get_aabb(), "es_cilindro": false}
	return {"aabb": AABB(Vector3(-0.25, -0.25, -0.25), Vector3(0.5, 0.5, 0.5)), "es_cilindro": false}

func _es_hijo_de_area(nodo: Node, raiz_obs: Node) -> bool:
	var actual: Node = nodo.get_parent()
	while actual != null and actual != raiz_obs:
		if actual is Area3D:
			return true
		actual = actual.get_parent()
	return raiz_obs is Area3D and nodo != raiz_obs

func _extraer_huella_obstaculo(nodo_obs: Node3D) -> Array[Dictionary]:
	var huellas: Array[Dictionary] = []
	var cola: Array[Node] = [nodo_obs]
	var col_shapes: Array[CollisionShape3D] = []
	var visuales: Array[VisualInstance3D] = []

	while not cola.is_empty():
		var cur: Node = cola.pop_front()
		for h in cur.get_children():
			cola.append(h)
		if cur is CollisionShape3D:
			var cs := cur as CollisionShape3D
			if not cs.disabled and cs.shape != null and not _es_hijo_de_area(cs, nodo_obs):
				col_shapes.append(cs)
		elif cur is VisualInstance3D and cur.is_visible_in_tree():
			visuales.append(cur as VisualInstance3D)

	if not col_shapes.is_empty():
		for cs in col_shapes:
			var info_s: Dictionary = _aabb_local_de_shape(cs.shape)
			var aabb_loc: AABB = info_s["aabb"]
			var xf: Transform3D = cs.global_transform
			var aabb_g: AABB = xf * aabb_loc
			var rx: float = maxf(0.05, aabb_g.size.x * 0.5)
			var rz: float = maxf(0.05, aabb_g.size.z * 0.5)
			huellas.append({
				"min_x": aabb_g.position.x,
				"max_x": aabb_g.end.x,
				"min_z": aabb_g.position.z,
				"max_z": aabb_g.end.z,
				"min_y": aabb_g.position.y,
				"max_y": aabb_g.end.y,
				"es_cilindro": bool(info_s["es_cilindro"]),
				"cx": aabb_g.position.x + rx,
				"cz": aabb_g.position.z + rz,
				"rx": rx,
				"rz": rz
			})
		return huellas

	# Si el objeto es un Area3D puro sin cuerpo sólido (ej. moneda/cristal flotante), no bloquear el pasto debajo
	if nodo_obs is Area3D:
		return huellas

	if not visuales.is_empty():
		var aabb_v := AABB()
		var tiene_v := false
		for vi in visuales:
			var ab: AABB = vi.global_transform * vi.get_aabb()
			if not tiene_v:
				aabb_v = ab
				tiene_v = true
			else:
				aabb_v = aabb_v.merge(ab)
		if tiene_v:
			var rx_v: float = maxf(0.05, aabb_v.size.x * 0.5)
			var rz_v: float = maxf(0.05, aabb_v.size.z * 0.5)
			huellas.append({
				"min_x": aabb_v.position.x,
				"max_x": aabb_v.end.x,
				"min_z": aabb_v.position.z,
				"max_z": aabb_v.end.z,
				"min_y": aabb_v.position.y,
				"max_y": aabb_v.end.y,
				"es_cilindro": false,
				"cx": aabb_v.position.x + rx_v,
				"cz": aabb_v.position.z + rz_v,
				"rx": rx_v,
				"rz": rz_v
			})
	return huellas

func _recolectar_obstaculos_escena() -> Array[Dictionary]:
	var obs: Array[Dictionary] = []
	if not is_inside_tree():
		return obs
	var raiz: Node = get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
	if not is_instance_valid(raiz):
		raiz = get_parent()
	if not is_instance_valid(raiz):
		return obs
	var visitados: Dictionary = {}
	var cola: Array[Node] = [raiz]
	while not cola.is_empty():
		var cur: Node = cola.pop_front()
		if not (cur is Node3D) or cur == self:
			for h in cur.get_children():
				cola.append(h)
			continue
		var es_obs := false
		for g in ["interactivos", "faroles", "botones"]:
			if cur.is_in_group(g):
				es_obs = true
				break
		if not es_obs:
			var n: String = cur.name.to_lower()
			if n.begins_with("arbol") or n.begins_with("farol") \
			   or n.begins_with("boton") or n.begins_with("interruptor") or n.begins_with("ruina") \
			   or n.begins_with("puerta") or n.begins_with("goal") or n.begins_with("caja_empujable"):
				es_obs = true
		if es_obs and not visitados.has(cur):
			visitados[cur] = true
			for huella in _extraer_huella_obstaculo(cur as Node3D):
				obs.append(huella)
			# No descender dentro de este obstáculo para evitar duplicar sus partes internas
			continue
		for h in cur.get_children():
			cola.append(h)
	return obs

func _punto_en_obstaculo(pos_mundo: Vector3, obs_lista: Array[Dictionary], margen: float) -> bool:
	for obs in obs_lista:
		# Ignorar objetos flotando por encima del suelo o enterrados muy por debajo
		if float(obs["min_y"]) > pos_mundo.y + 0.25 or float(obs["max_y"]) < pos_mundo.y - 0.5:
			continue
		if bool(obs["es_cilindro"]):
			var rx: float = float(obs["rx"]) + margen
			var rz: float = float(obs["rz"]) + margen
			if rx <= 0.001 or rz <= 0.001:
				continue
			var dx: float = (pos_mundo.x - float(obs["cx"])) / rx
			var dz: float = (pos_mundo.z - float(obs["cz"])) / rz
			if (dx * dx + dz * dz) <= 1.0:
				return true
		else:
			if pos_mundo.x >= float(obs["min_x"]) - margen and pos_mundo.x <= float(obs["max_x"]) + margen \
			   and pos_mundo.z >= float(obs["min_z"]) - margen and pos_mundo.z <= float(obs["max_z"]) + margen:
				return true
	return false

func _pertenece_a_plataforma(collider: Object, plataforma: Node) -> bool:
	if not (collider is Node) or not is_instance_valid(plataforma):
		return false
	var actual: Node = collider as Node
	while actual != null:
		if actual == plataforma:
			return true
		actual = actual.get_parent()
	return plataforma.is_ancestor_of(collider as Node)

func _calcular_aabb_global_plataforma(nodo: Node) -> AABB:
	var aabb_total := AABB()
	var tiene := false
	var cola: Array[Node] = [nodo]
	while not cola.is_empty():
		var cur: Node = cola.pop_front()
		for h in cur.get_children():
			cola.append(h)
		if cur is VisualInstance3D and (cur as VisualInstance3D).is_inside_tree():
			var vi := cur as VisualInstance3D
			var ab: AABB = vi.global_transform * vi.get_aabb()
			if not tiene:
				aabb_total = ab
				tiene = true
			else:
				aabb_total = aabb_total.merge(ab)
	if not tiene and nodo is Node3D:
		var gp: Vector3 = (nodo as Node3D).global_position
		aabb_total = AABB(gp - Vector3(5.0, 2.0, 5.0), Vector3(10.0, 4.0, 10.0))
	return aabb_total

func rellenar_plataforma(nodo_plataforma: Node, config: Dictionary = {}) -> int:
	if not is_instance_valid(nodo_plataforma):
		return 0
	var ruta: String = obtener_ruta_plataforma(nodo_plataforma)
	if ruta.is_empty():
		return 0
	if es_plataforma_bloqueada(ruta):
		return 0

	if modo_distribucion != 0:
		modo_distribucion = 0
	_asegurar_datos_editables()

	var cfg_prev: Dictionary = configuracion_plataformas.get(ruta, {}) if configuracion_plataformas.has(ruta) else {}
	var cfg_final: Dictionary = {
		"densidad": float(config.get("densidad", cfg_prev.get("densidad", float(densidad_pincel)))),
		"semilla": int(config.get("semilla", cfg_prev.get("semilla", hash(ruta) & 0x7FFFFFFF))),
		"margen_borde": float(config.get("margen_borde", cfg_prev.get("margen_borde", 0.08))),
		"pendiente_maxima": float(config.get("pendiente_maxima", cfg_prev.get("pendiente_maxima", pendiente_maxima))),
		"evitar_obstaculos": bool(config.get("evitar_obstaculos", cfg_prev.get("evitar_obstaculos", evitar_obstaculos_al_rellenar))),
		"radio_obstaculos": float(config.get("radio_obstaculos", cfg_prev.get("radio_obstaculos", margen_obstaculos))),
		"escala_min": float(config.get("escala_min", cfg_prev.get("escala_min", variacion_escala.x))),
		"escala_max": float(config.get("escala_max", cfg_prev.get("escala_max", variacion_escala.y))),
		"bloqueada": false
	}
	if config.has("preset"):
		cfg_final["preset"] = config["preset"]
	elif cfg_prev.has("preset"):
		cfg_final["preset"] = cfg_prev["preset"]

	limpiar_plataforma(nodo_plataforma, true)
	var plat_id: int = obtener_o_crear_id_plataforma(ruta)
	configuracion_plataformas[ruta] = cfg_final

	var densidad: float = maxf(1.0, float(cfg_final["densidad"]))
	var paso: float = 1.0 / sqrt(densidad)
	var margen_borde: float = float(cfg_final["margen_borde"])
	var pend_max: float = float(cfg_final["pendiente_maxima"])
	var cos_max: float = cos(deg_to_rad(pend_max))
	var rad_max_pend: float = deg_to_rad(pend_max)
	var esc_min: float = float(cfg_final["escala_min"])
	var esc_max: float = maxf(esc_min, float(cfg_final["escala_max"]))
	var evitar_obs: bool = bool(cfg_final["evitar_obstaculos"])
	var margen_obs: float = clampf(float(cfg_final["radio_obstaculos"]), 0.0, 1.5)
	var obstaculos: Array[Dictionary] = _recolectar_obstaculos_escena() if evitar_obs else ([] as Array[Dictionary])
	var obbs_caminos: Array[Dictionary] = _recolectar_caminos_rocas_obb()

	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg_final["semilla"])

	var inv_xf_pasto: Transform3D = global_transform.affine_inverse()
	var inv_basis: Basis = global_transform.basis.inverse() if alinear_con_superficie else Basis()
	var nuevas: Array[Transform3D] = []

	if nodo_plataforma.has_method("evaluar_punto_malla_superficie"):
		if "_perimetro_pts_cache" in nodo_plataforma and nodo_plataforma._perimetro_pts_cache.is_empty() and nodo_plataforma.has_method("regenerar"):
			nodo_plataforma.regenerar()
		var ancho_i: float = float(nodo_plataforma.ancho) if ("ancho" in nodo_plataforma) else 10.0
		var largo_i: float = float(nodo_plataforma.largo) if ("largo" in nodo_plataforma) else 10.0
		var rx: float = ancho_i * 0.5 * 1.15
		var rz: float = largo_i * 0.5 * 1.15
		if "_perimetro_pts_cache" in nodo_plataforma:
			for p_per in nodo_plataforma._perimetro_pts_cache:
				rx = maxf(rx, absf(p_per.x) + 0.5)
				rz = maxf(rz, absf(p_per.z) + 0.5)
		var xf_isla: Transform3D = nodo_plataforma.global_transform
		var basis_isla: Basis = xf_isla.basis
		var cols: int = maxi(1, int(ceil((rx * 2.0) / paso)))
		var rows: int = maxi(1, int(ceil((rz * 2.0) / paso)))
		var filtrar_camino: bool = nodo_plataforma.has_method("_evaluar_peso_camino") and ("trazos_pintura_caminos" in nodo_plataforma) and not nodo_plataforma.trazos_pintura_caminos.is_empty()
		var uso_fast_camino: bool = false
		if filtrar_camino and nodo_plataforma.has_method("_compilar_trazos_camino_rapidos"):
			nodo_plataforma._compilar_trazos_camino_rapidos()
			uso_fast_camino = true

		for r in range(rows):
			for c in range(cols):
				var lx: float = -rx + (float(c) + 0.5 + rng.randf_range(-0.42, 0.42)) * paso
				var lz: float = -rz + (float(r) + 0.5 + rng.randf_range(-0.42, 0.42)) * paso
				var pos_xz := Vector2(lx, lz)
				if nodo_plataforma.has_method("tiene_punto_en_superficie") and not nodo_plataforma.tiene_punto_en_superficie(pos_xz):
					continue
				if filtrar_camino:
					var peso_cam: Vector4 = nodo_plataforma._evaluar_peso_camino(pos_xz)
					if maxf(maxf(peso_cam.x, peso_cam.y), peso_cam.z) >= UMBRAL_PESO_CAMINO_DESPEJE:
						continue
				var info: Dictionary = nodo_plataforma.evaluar_punto_malla_superficie(pos_xz)
				var d_borde: float = float(info.get("dist_borde", 999.0))
				if d_borde < margen_borde:
					continue
				var norm_mundo: Vector3 = (basis_isla * (info.get("normal", Vector3.UP) as Vector3)).normalized()
				if norm_mundo.dot(Vector3.UP) < cos_max:
					continue
				var pos_mundo: Vector3 = xf_isla * Vector3(lx, float(info.get("altura", 0.0)), lz)
				if not obbs_caminos.is_empty() and _punto_en_camino_rocas(pos_mundo, obbs_caminos):
					continue
				if evitar_obs and not obstaculos.is_empty() and _punto_en_obstaculo(pos_mundo, obstaculos, margen_obs):
					continue
				var f_alt: float = _calcular_factor_altura_camino_en(nodo_plataforma, pos_mundo)
				var t_brizna: Transform3D = _crear_transform_brizna(inv_xf_pasto, inv_basis, pos_mundo, norm_mundo, rng, esc_min, esc_max, rad_max_pend, f_alt)
				nuevas.append(t_brizna)

		if uso_fast_camino and "_cam_fast_activo" in nodo_plataforma:
			nodo_plataforma._cam_fast_activo = false
	elif is_inside_tree() and get_world_3d() != null:
		var aabb_g: AABB = _calcular_aabb_global_plataforma(nodo_plataforma)
		var space_state := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		query.collision_mask = capas_colision_permitidas if capas_colision_permitidas > 0 else 0xFFFFFFFF
		var y_top: float = aabb_g.end.y + 1.5
		var y_bot: float = aabb_g.position.y - 1.5
		var cols_g: int = maxi(1, int(ceil(aabb_g.size.x / paso)))
		var rows_g: int = maxi(1, int(ceil(aabb_g.size.z / paso)))

		for r in range(rows_g):
			for c in range(cols_g):
				var wx: float = aabb_g.position.x + (float(c) + 0.5 + rng.randf_range(-0.42, 0.42)) * paso
				var wz: float = aabb_g.position.z + (float(r) + 0.5 + rng.randf_range(-0.42, 0.42)) * paso
				query.from = Vector3(wx, y_top, wz)
				query.to = Vector3(wx, y_bot, wz)
				var hit: Dictionary = space_state.intersect_ray(query)
				if hit.is_empty():
					continue
				if not _pertenece_a_plataforma(hit.collider, nodo_plataforma):
					continue
				var norm_m: Vector3 = hit.normal
				if norm_m.dot(Vector3.UP) < cos_max:
					continue
				var pos_m: Vector3 = hit.position
				if not obbs_caminos.is_empty() and _punto_en_camino_rocas(pos_m, obbs_caminos):
					continue
				if evitar_obs and not obstaculos.is_empty() and _punto_en_obstaculo(pos_m, obstaculos, margen_obs):
					continue
				var f_alt_g: float = _calcular_factor_altura_camino_en(nodo_plataforma, pos_m)
				var t_g: Transform3D = _crear_transform_brizna(inv_xf_pasto, inv_basis, pos_m, norm_m, rng, esc_min, esc_max, rad_max_pend, f_alt_g)
				nuevas.append(t_g)

	if not nuevas.is_empty():
		for t in nuevas:
			datos_pasto_pintado.append(t)
			plataformas_pasto_pintado.append(plat_id)
		_datos_modificados = true
		_anadir_instancias_incrementales(nuevas)

	return nuevas.size()

func _crear_transform_brizna(inv_xf_pasto: Transform3D, inv_basis: Basis, pos_mundo: Vector3, norm_mundo: Vector3, rng: RandomNumberGenerator, esc_min: float, esc_max: float, rad_max_pend: float, factor_altura_y: float = 1.0) -> Transform3D:
	var local_pos: Vector3 = inv_xf_pasto * pos_mundo
	var local_norm: Vector3 = (inv_basis * norm_mundo).normalized() if alinear_con_superficie else Vector3.UP
	var rot_y: float = rng.randf_range(0.0, TAU)
	var factor_esc: float = rng.randf_range(esc_min, esc_max)
	var t := Transform3D()
	if alinear_con_superficie and absf(local_norm.dot(Vector3.UP)) < 0.999:
		var norm_suave: Vector3 = local_norm.lerp(Vector3.UP, 0.35).normalized()
		var eje_rot: Vector3 = Vector3.UP.cross(norm_suave).normalized()
		var angulo_rot: float = minf(Vector3.UP.angle_to(norm_suave), rad_max_pend * 0.65)
		if eje_rot.length_squared() > 0.001:
			t = t.rotated(eje_rot, angulo_rot)
	t = t.rotated_local(Vector3.UP, rot_y)
	var factor_xz: float = lerpf(1.0, factor_altura_y, 0.45)
	t = t.scaled_local(Vector3(factor_esc * factor_xz, factor_esc * factor_altura_y, factor_esc * factor_xz))
	t.origin = local_pos - local_norm * enterramiento_raiz
	return t

func reconstruir_plataforma(nodo_plataforma: Node, overrides: Dictionary = {}) -> int:
	if not is_instance_valid(nodo_plataforma):
		return 0
	var ruta: String = obtener_ruta_plataforma(nodo_plataforma)
	if es_plataforma_bloqueada(ruta):
		return 0
	var cfg: Dictionary = (configuracion_plataformas[ruta] as Dictionary).duplicate() if (configuracion_plataformas.has(ruta) and configuracion_plataformas[ruta] is Dictionary) else {}
	for k in overrides.keys():
		cfg[k] = overrides[k]
	return rellenar_plataforma(nodo_plataforma, cfg)

func reconstruir_todas_las_plataformas(overrides: Dictionary = {}) -> int:
	var total_gen: int = 0
	for plat in obtener_plataformas_disponibles():
		var ruta: String = obtener_ruta_plataforma(plat)
		if configuracion_plataformas.has(ruta) and not es_plataforma_bloqueada(ruta):
			total_gen += reconstruir_plataforma(plat, overrides)
	return total_gen


## Aplica o restaura el degradado de altura del pasto cerca de caminos pintados sobre las briznas existentes.
func aplicar_degradado_altura_caminos() -> int:
	_asegurar_datos_editables()
	if datos_pasto_pintado.is_empty():
		return 0

	_indices_por_isla.clear()
	var islas: Array[Node] = _obtener_islas_escena()
	if islas.is_empty():
		return 0

	var actualizadas: int = 0
	var xf_global: Transform3D = global_transform
	for isla in islas:
		if not is_instance_valid(isla) or not isla.has_method("calcular_factor_altura_cerca_camino"):
			continue
		var indices: Array = _obtener_indices_de_isla(isla)
		if indices.is_empty():
			continue

		var uso_fast: bool = false
		if bajar_altura_cerca_camino and isla.has_method("_compilar_trazos_camino_rapidos"):
			isla._compilar_trazos_camino_rapidos()
			uso_fast = true

		for idx in indices:
			var t: Transform3D = datos_pasto_pintado[idx]
			var current_x: float = t.basis.x.length()
			var current_y: float = t.basis.y.length()
			var current_z: float = t.basis.z.length()
			if current_x <= 0.0001 or current_y <= 0.0001 or current_z <= 0.0001:
				continue
			var base_scale: float = maxf((current_x - 0.45 * current_y) / 0.55, 0.05)
			var factor_alt: float = 1.0
			if bajar_altura_cerca_camino:
				var pos_mundo: Vector3 = xf_global * t.origin
				factor_alt = float(isla.calcular_factor_altura_cerca_camino(pos_mundo, margen_altura_camino, altura_minima_camino))
			var target_y: float = base_scale * factor_alt
			var target_xz: float = base_scale * lerpf(1.0, factor_alt, 0.45)
			if absf(current_y - target_y) > 0.001 or absf(current_x - target_xz) > 0.001:
				t.basis.x = t.basis.x.normalized() * target_xz
				t.basis.y = t.basis.y.normalized() * target_y
				t.basis.z = t.basis.z.normalized() * target_xz
				datos_pasto_pintado[idx] = t
				actualizadas += 1

		if uso_fast and "_cam_fast_activo" in isla:
			isla._cam_fast_activo = false

	if actualizadas > 0:
		_datos_modificados = true
		_actualizar_multimesh_pintado()

	return actualizadas

func ralear_en_posicion(pos_mundo: Vector3, radio: float, intensidad: float = 0.35) -> int:
	if modo_distribucion != 0:
		return 0
	_asegurar_datos_editables()
	var total_actual: int = datos_pasto_pintado.size()
	if total_actual == 0:
		return 0
	if not _grid_valido:
		_reconstruir_grid_espacial()

	var local_center: Vector3 = to_local(pos_mundo)
	var min_cx: int = int(floor((local_center.x - radio) / GRID_CELL_SIZE))
	var max_cx: int = int(floor((local_center.x + radio) / GRID_CELL_SIZE))
	var min_cz: int = int(floor((local_center.z - radio) / GRID_CELL_SIZE))
	var max_cz: int = int(floor((local_center.z + radio) / GRID_CELL_SIZE))

	var candidatos_set: Dictionary = {}
	for cx in range(min_cx, max_cx + 1):
		for cz in range(min_cz, max_cz + 1):
			var key := Vector2i(cx, cz)
			if _grid_instancias.has(key):
				for idx in _grid_instancias[key]:
					candidatos_set[idx] = true

	if candidatos_set.is_empty():
		return 0

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var prob: float = clampf(intensidad, 0.05, 0.95)
	var indices_a_borrar: Array[int] = []
	for idx in candidatos_set.keys():
		if idx >= total_actual:
			continue
		if idx < plataformas_pasto_pintado.size() and _es_id_plataforma_bloqueado(plataformas_pasto_pintado[idx]):
			continue
		var t: Transform3D = datos_pasto_pintado[idx]
		var offset := Vector2(t.origin.x - local_center.x, t.origin.z - local_center.z)
		if _esta_dentro_de_forma(offset, radio, forma_pincel) and rng.randf() < prob:
			indices_a_borrar.append(idx)

	if indices_a_borrar.is_empty():
		return 0
	_eliminar_indices_swap_remove(indices_a_borrar)
	return indices_a_borrar.size()
