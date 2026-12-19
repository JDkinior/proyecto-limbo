@tool
extends StaticBody3D
class_name IslaFlotante

## ==============================================================================
## GENERADOR PROCEDURAL DE ISLAS FLOTANTES LOW-POLY (GODOT 4) - PROYECTO LIMBO
## Genera geometría 3D procedural estilizada con superficie transitable dorada,
## faldón perimetral de pasto colgante, cuerpo rocoso facetado con múltiples picos
## y rocas satélite flotantes. Adaptado a la iluminación y filtros de Reino Vivo y Fantasma.
## ==============================================================================

enum PresetTamano {
	PERSONALIZADA,
	PEQUENA,
	MEDIANA,
	GRANDE
}

enum EstiloMontana {
	COLINA_SUAVE,
	PICO_ROCOSO,
	MESETA_TERRAZA,
	CORDILLERA_CRESTA,
	CRATER_VALLE
}

enum ModoPincelTerreno {
	ELEVAR,
	HUNDIR,
	APLANAR_TERRAZA,
	SUAVIZAR,
	REDUCIR_A_BASE
}

enum FormaPincelTerreno {
	CONICA_LOWPOLY,
	MESETA_PLANA,
	CUPULA_SUAVE
}

enum EstiloMeseta {
	TERRAZAS_CONCENTRICAS,  ## Niveles concéntricos escalonados en anillos transitables
	ESCALONADO_DIRECCIONAL, ## Gradas y repisas escalonadas en una dirección
	PLATAFORMAS_ORGANICAS,  ## Bloques y plataformas discretas distribuidas por el terreno
	MESETA_CENTRAL_ELEVADA  ## Meseta principal prominente en el centro rodeada de niveles inferiores
}

enum TipoComportamiento {
	ESTANDAR,   ## Isla flotante fija normal (Estructura Global).
	COLAPSO,    ## Se estremece y cae al abismo al ser pisada, luego reaparece.
	ESPIRITUAL, ## Conectada a mecanismos espirituales (Aura/Presión), intangible para el Vivo hasta activarse.
	POSEIBLE    ## Plataforma procedural que puede ser poseída por el Fantasma para volar/moverse como taxi.
}

enum ModoEjes {
	HORIZONTAL,             ## Movimiento en plano horizontal (XZ) adaptado a la cámara. Altura fija y estable.
	VERTICAL,               ## Movimiento en eje vertical (Y). W / Stick arriba = Subir, S / Stick abajo = Bajar.
	HORIZONTAL_Y_VERTICAL,  ## Movimiento combinado: Stick vertical (W/S) sube/baja (Y), Stick horizontal (A/D) mueve lateralmente.
	RIEL_DIRECCIONAL,       ## Movimiento guiado a lo largo de un riel definido por 'direccion_riel'.
	VUELO_LIBRE = 0         ## Alias de compatibilidad con VUELO_LIBRE
}

# Alias de compatibilidad
const ModoVuelo = ModoEjes
const VUELO_LIBRE = ModoEjes.HORIZONTAL

# Señales de eventos funcionales de plataforma
signal plataforma_colapsando
signal plataforma_restaurada
signal estado_espiritual_cambiado(activo: bool)
signal aviso_desactivacion_iniciado
signal aviso_desactivacion_cancelado
signal posesion_iniciada(fantasma: Node3D)
signal posesion_terminada()
signal estado_posesion_actualizado(esta_poseido: bool)

@export_group("Tipo de Plataforma y Comportamiento")
## Selecciona el comportamiento funcional de la isla:
## - ESTANDAR: Terreno flotante firme normal (Capa 1 Estructura Global).
## - COLAPSO: Se desmorona y cae temporalmente al ser pisada por el jugador.
## - ESPIRITUAL: Isla translúcida del plano espiritual que se activa con mecanismos.
## - POSEIBLE: Plataforma procedural que puede ser poseída por el Fantasma.
@export var tipo_comportamiento: TipoComportamiento = TipoComportamiento.ESTANDAR:
	set(valor):
		tipo_comportamiento = valor
		if valor == TipoComportamiento.POSEIBLE:
			puede_ser_poseida = true
		if is_inside_tree():
			_al_cambiar_tipo_comportamiento()

## Activa si la plataforma procedural puede ser poseída por el Fantasma (reemplaza plataformas y taxis de bloques rígidos).
@export var puede_ser_poseida: bool = false:
	set(valor):
		puede_ser_poseida = valor
		if valor and tipo_comportamiento == TipoComportamiento.ESTANDAR:
			tipo_comportamiento = TipoComportamiento.POSEIBLE
		elif not valor and tipo_comportamiento == TipoComportamiento.POSEIBLE:
			tipo_comportamiento = TipoComportamiento.ESTANDAR
		if is_inside_tree():
			_al_cambiar_tipo_comportamiento()

@export_subgroup("Mecánica Colapso")
## Segundos de vibración y advertencia antes de que la isla caiga.
@export_range(0.1, 5.0, 0.1) var delay_antes_caida: float = 0.6

## Cuánto tarda en caer y desaparecer en el abismo (segundos).
@export_range(0.2, 5.0, 0.1) var duracion_caida: float = 1.0

## Distancia vertical en metros que desciende durante la caída.
@export_range(1.0, 25.0, 0.5) var distancia_caida: float = 5.0

## Tiempo que permanece oculta antes de reaparecer (segundos).
@export_range(1.0, 30.0, 0.5) var tiempo_respawn: float = 8.0

## Material opcional de alerta o emisión durante el temblor previo.
@export var material_alerta: Material = null

## Material opcional normal (para compatibilidad con escenas de colapso existentes).
@export var material_normal: Material = null:
	set(valor):
		material_normal = valor
		if valor != null:
			material_roca = valor
			material_hierba = valor

@export_subgroup("Mecánica Espiritual")
## Disparador principal (InterruptorAura, BotonPresion, Palanca, etc.)
@export var disparador_objetivo: Node3D = null

## Lista opcional de disparadores adicionales para activar la plataforma.
@export var disparadores_objetivo: Array[Node3D] = []

## Lógica de combinación: OR (cualquiera activa) o AND (todos requeridos).
@export var condicion_combinacion: ElementoInteractivoBase.CondicionCombinacion = ElementoInteractivoBase.CondicionCombinacion.CONDICION_O

## Opacidad cuando la plataforma está activada por el mecanismo (sólida para el Vivo y Fantasma).
@export_range(0.0, 1.0, 0.05) var opacidad_activa: float = 1.0:
	set(valor):
		opacidad_activa = clampf(valor, 0.0, 1.0)
		if tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
			_actualizar_materiales()

## Opacidad cuando la plataforma está inactiva (sólida solo para el Fantasma).
@export_range(0.0, 1.0, 0.05) var opacidad_inactiva: float = 0.45:
	set(valor):
		opacidad_inactiva = clampf(valor, 0.0, 1.0)
		if tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
			_actualizar_materiales()

## Material con shader espiritual personalizado (por defecto usa m_isla_espiritual.tres).
@export var material_espiritual: Material = null:
	set(valor):
		material_espiritual = valor
		_mat_espiritual_instancia = null
		if tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
			_actualizar_materiales()

## Si está activo, la plataforma parpadeará antes de desactivarse en lugar de desaparecer de inmediato.
@export var parpadear_al_desactivar: bool = true

## Cantidad de parpadeos lentos al iniciar el aviso de desactivación.
@export_range(1, 8, 1) var ciclos_parpadeo_lento: int = 3

## Duración de cada ciclo de parpadeo lento (segundos).
@export_range(0.2, 2.0, 0.05) var duracion_pulso_lento: float = 0.6

## Cantidad de parpadeos rápidos previos a la desaparición.
@export_range(2, 12, 1) var ciclos_parpadeo_rapido: int = 5

## Duración de cada ciclo de parpadeo rápido (segundos).
@export_range(0.08, 0.6, 0.02) var duracion_pulso_rapido: float = 0.2

## Opacidad mínima que alcanza la plataforma durante el parpadeo de aviso.
@export_range(0.05, 0.8, 0.05) var opacidad_minima_parpadeo: float = 0.2

@export_subgroup("Mecánica Posesión")
## Define en qué ejes se desplaza la plataforma al mover la palanca / teclas de dirección.
@export var modo_ejes: ModoEjes = ModoEjes.HORIZONTAL:
	get:
		return _modo_ejes_interno
	set(val):
		_modo_ejes_interno = val

var _modo_ejes_interno: ModoEjes = ModoEjes.HORIZONTAL

## Propiedad de compatibilidad con modo_vuelo anterior
var modo_vuelo: ModoEjes:
	get:
		return _modo_ejes_interno
	set(val):
		_modo_ejes_interno = val

## Dirección 3D del riel si el modo es RIEL_DIRECCIONAL.
@export var direccion_riel: Vector3 = Vector3.FORWARD
## Distancia máxima que puede alejarse del punto de origen a lo largo del riel.
@export var distancia_maxima_riel: float = 35.0

## Radio máximo horizontal desde la posición de inicio (0 = sin límite).
@export var radio_maximo_horizontal: float = 40.0:
	get:
		return _radio_maximo_horizontal_interno
	set(val):
		_radio_maximo_horizontal_interno = val

var _radio_maximo_horizontal_interno: float = 40.0

## Propiedad de compatibilidad con radio_maximo_vuelo anterior
var radio_maximo_vuelo: float:
	get:
		return _radio_maximo_horizontal_interno
	set(val):
		_radio_maximo_horizontal_interno = val

## Altura máxima permitida sobre el punto de inicio (modo VERTICAL).
@export var altura_maxima_relativa: float = 12.0
## Descenso máximo permitido bajo el punto de inicio.
@export var descenso_maximo_relativo: float = 8.0

@export var velocidad_crucero: float = 11.5
@export var velocidad_turbo: float = 16.0
@export var aceleracion: float = 24.0
@export var friccion: float = 18.0
@export var inclinacion_curva_maxima: float = 18.0
@export var cabeceo_aceleracion_maximo: float = 10.0

## Tiempo en segundos que espera quieta tras desposeer antes de regresar al reposo.
@export var tiempo_espera_retorno: float = 3.5
## Velocidad a la que regresa al reposo.
@export var velocidad_retorno_reposo: float = 1.8
## Fuerza con la que el fantasma sale disparado hacia arriba al salir.
@export var fuerza_eyeccion_fantasma: float = 10.5

@export var nombre_objeto: String = "Plataforma Procedural"
@export var distancia_camara_posesion: float = 7.5
@export var altura_spring_arm_posesion: float = 2.4
@export var pitch_defecto_posesion: float = -0.26
@export var v_offset_camara_posesion: float = 0.0
@export var multiplicador_distancia_shorts: float = 1.25

@export var nodo_cabeza: Node3D = null
@export var nodo_ojos: Node3D = null
@export var marcador_foco_camara: Marker3D = null
@export var marcador_punto_eyeccion: Marker3D = null
@export var area_deteccion_posesion: Area3D = null
@export var area_deteccion_pasajeros: Area3D = null
@export var particulas_propulsion: CPUParticles3D = null

@export_group("Presets de Tamaño")
## Selecciona un preset predefinido o personaliza los parámetros individualmente.
@export var preset: PresetTamano = PresetTamano.MEDIANA:
	set(valor):
		preset = valor
		_aplicar_preset(valor)
		if is_node_ready():
			_solicitar_regeneracion(true)

@export_group("Dimensiones de la Isla")
## Ancho total aproximado de la isla en el eje X (metros).
@export_range(2.0, 80.0, 0.5, "or_greater") var ancho: float = 12.0:
	set(valor):
		ancho = maxf(valor, 2.0)
		_marcar_cambio_manual(is_node_ready())

## Largo total aproximado de la isla en el eje Z (metros).
@export_range(2.0, 80.0, 0.5, "or_greater") var largo: float = 14.0:
	set(valor):
		largo = maxf(valor, 2.0)
		_marcar_cambio_manual(is_node_ready())

## Profundidad vertical del cuerpo rocoso hacia abajo en el eje Y (metros).
@export_range(1.0, 60.0, 0.5, "or_greater") var profundidad_roca: float = 8.5:
	set(valor):
		profundidad_roca = maxf(valor, 1.0)
		_marcar_cambio_manual()

@export_group("Silueta y Complejidad")
## Nivel de irregularidad del perímetro (0 = elipse suave, 1 = silueta muy orgánica/quebrada).
@export_range(0.0, 1.0, 0.02) var irregularidad_contorno: float = 0.38:
	set(valor):
		irregularidad_contorno = clampf(valor, 0.0, 1.0)
		_marcar_cambio_manual(is_node_ready())

## Cantidad de subdivisiones angulares del perímetro exterior.
@export_range(12, 64, 1) var segmentos_perimetro: int = 24:
	set(valor):
		segmentos_perimetro = clampi(valor, 12, 64)
		_marcar_cambio_manual(is_node_ready())

## Cantidad de niveles verticales en el cuerpo rocoso inferior.
@export_range(3, 16, 1) var anillos_roca: int = 6:
	set(valor):
		anillos_roca = clampi(valor, 3, 16)
		_marcar_cambio_manual()

## Cantidad de anillos concéntricos en la superficie transitable superior.
@export_range(1, 8, 1) var anillos_superficie: int = 3:
	set(valor):
		anillos_superficie = clampi(valor, 1, 8)
		_marcar_cambio_manual()

## Intensidad de la rugosidad y desplazamiento de vértices para acentuar facetas low-poly.
@export_range(0.0, 1.0, 0.02) var intensidad_variacion: float = 0.42:
	set(valor):
		intensidad_variacion = clampf(valor, 0.0, 1.0)
		_marcar_cambio_manual(is_node_ready())

## Semilla pseudoaleatoria. Mismo valor = exactamente la misma geometría y distribución.
@export var semilla: int = 12345:
	set(valor):
		semilla = valor
		_solicitar_regeneracion(is_node_ready())

@export_group("Picos y Morfología Rocosa")
## Cantidad de picos/estalactitas inferiores (1 = punta única, 2-3 = múltiples picos asimétricos con grietas).
@export_range(1, 4, 1) var cantidad_picos_rocosos: int = 3:
	set(valor):
		cantidad_picos_rocosos = clampi(valor, 1, 4)
		_marcar_cambio_manual()

## Dispersión y separación de los picos secundarios respecto al centro.
@export_range(0.1, 0.8, 0.05) var dispersion_picos: float = 0.35:
	set(valor):
		dispersion_picos = clampf(valor, 0.1, 0.8)
		_marcar_cambio_manual()

## Subdivide los quads en centroides 3D para romper caras cuadradas en triángulos irregulares facetados.
@export var facetado_triangular_irregular: bool = false:
	set(valor):
		facetado_triangular_irregular = valor
		_solicitar_regeneracion()

## Activa el suavizado automático por secciones (estilo Shade Auto Smooth de Blender) en las rocas.
## Agrupa caras adyacentes según el ángulo umbral para dar volumen suave por sección conservando las aristas de roca.
@export var suavizado_automatico_roca: bool = true:
	set(valor):
		suavizado_automatico_roca = valor
		_solicitar_regeneracion()

## Ángulo umbral en grados para el suavizado automático por secciones (caras con ángulo menor se suavizan juntas; mayor mantiene arista marcada).
@export_range(15.0, 75.0, 0.5) var angulo_suavizado_roca: float = 54.5:
	set(valor):
		angulo_suavizado_roca = clampf(valor, 15.0, 75.0)
		_solicitar_regeneracion()

## Intensidad del volumen suave dentro de cada sección de roca (0.0 = facetas planas por sección, 1.0 = volumen curvo máximo por sección).
@export_range(0.0, 1.0, 0.05) var intensidad_suavizado_roca: float = 0.85:
	set(valor):
		intensidad_suavizado_roca = clampf(valor, 0.0, 1.0)
		_solicitar_regeneracion()

@export_group("Superficie y Pasto")
## Si está activo, la isla tiene cubierta de hierba/pasto dorado superior.
## Si está inactivo, la isla se genera como una formación rocosa pura (sin pasto).
@export var generar_pasto: bool = true:
	set(valor):
		generar_pasto = valor
		_ultimo_estado_fantasma_mat = -1
		_solicitar_regeneracion()
		_actualizar_materiales()

## Si está activo, muestra la tonalidad de pasto en las mesetas y terrazas en la distancia (sin costo de geometría).
## Si está inactivo, la plataforma se muestra como roca pura (ideal para islas rocosas o acantilados sin vegetación).
@export var pasto_distancia: bool = true:
	set(valor):
		pasto_distancia = valor
		_ultimo_estado_fantasma_mat = -1
		_actualizar_materiales()

## Altura base relativa de la superficie superior transitable.
@export_range(-5.0, 15.0, 0.1) var altura_superficie: float = 0.0:
	set(valor):
		altura_superficie = valor
		_marcar_cambio_manual()

## Variación vertical de ondulación del terreno superior (mantiene la transitabilidad plana para el pasto).
@export_range(0.0, 1.0, 0.02) var variacion_superficie: float = 0.08:
	set(valor):
		variacion_superficie = clampf(valor, 0.0, 1.0)
		_marcar_cambio_manual()

@export_subgroup("Montículos y Relieve Suave")
## Activa la generación procedural de montículos y lomas suaves naturales sobre la superficie.
@export var habilitar_monticulos: bool = false:
	set(valor):
		habilitar_monticulos = valor
		_marcar_cambio_manual()

## Altura máxima de los montículos naturales sobre la superficie base (metros).
@export_range(0.2, 6.0, 0.05, "or_greater") var altura_monticulos: float = 1.35:
	set(valor):
		altura_monticulos = maxf(valor, 0.05)
		_marcar_cambio_manual()

## Escala horizontal de las lomas y montículos (mayor = montículos más amplios y espaciados).
@export_range(0.3, 3.0, 0.05) var escala_monticulos: float = 1.0:
	set(valor):
		escala_monticulos = clampf(valor, 0.2, 5.0)
		_marcar_cambio_manual()

## Nivel de variación e irregularidad orgánica entre alturas y formas de los montículos.
@export_range(0.0, 1.0, 0.05) var irregularidad_monticulos: float = 0.45:
	set(valor):
		irregularidad_monticulos = clampf(valor, 0.0, 1.0)
		_marcar_cambio_manual()

## Atenuación de los montículos cerca del borde para mantener un acantilado perimetral limpio.
@export_range(0.0, 1.0, 0.05) var suavizado_borde_monticulos: float = 0.55:
	set(valor):
		suavizado_borde_monticulos = clampf(valor, 0.0, 1.0)
		_marcar_cambio_manual()

@export_subgroup("Mesetas y Niveles de Superficie")
## Activa la división de la superficie en múltiples niveles y mesetas transitables estilizadas.
@export var habilitar_mesetas_superficie: bool = false:
	set(valor):
		habilitar_mesetas_superficie = valor
		_marcar_cambio_manual()

## Estilo morfológico del escalonamiento y distribución de las mesetas.
@export var estilo_mesetas_superficie: EstiloMeseta = EstiloMeseta.TERRAZAS_CONCENTRICAS:
	set(valor):
		estilo_mesetas_superficie = valor
		_marcar_cambio_manual()

## Cantidad de niveles o repisas planas en la superficie (de 2 a 6 niveles).
@export_range(2, 6, 1) var cantidad_niveles_meseta: int = 3:
	set(valor):
		cantidad_niveles_meseta = clampi(valor, 2, 6)
		_marcar_cambio_manual()

## Desnivel o altura vertical máxima total acumulada entre los niveles de meseta (metros).
@export_range(0.5, 10.0, 0.2, "or_greater") var altura_desnivel_mesetas: float = 2.0:
	set(valor):
		altura_desnivel_mesetas = maxf(valor, 0.1)
		_marcar_cambio_manual()

## Nitidez del escalón o corte entre niveles (1.0 = corte vertical estilo repisa/acantilado, 0.2 = rampa suave inclinada).
@export_range(0.1, 1.0, 0.05) var nitidez_escalon_mesetas: float = 0.75:
	set(valor):
		nitidez_escalon_mesetas = clampf(valor, 0.1, 1.0)
		_marcar_cambio_manual()

## Orientación angular en grados para los estilos direccionales o de ladera.
@export_range(0.0, 360.0, 5.0) var angulo_mesetas: float = 45.0:
	set(valor):
		angulo_mesetas = wrapf(valor, 0.0, 360.0)
		_marcar_cambio_manual()

## Escala o tamaño de las zonas de meseta (mayor = plataformas más amplias).
@export_range(0.3, 3.0, 0.1) var escala_mesetas: float = 1.0:
	set(valor):
		escala_mesetas = clampf(valor, 0.2, 5.0)
		_marcar_cambio_manual()

## Genera el faldón/fleco perimetral de mechones de pasto estilizados que caen sobre la roca.
@export var generar_faldon_pasto: bool = false:
	set(valor):
		generar_faldon_pasto = valor
		_solicitar_regeneracion()

## Caída vertical hacia abajo de las hojas del faldón de pasto (metros).
@export_range(0.2, 1.8, 0.05) var longitud_faldon_pasto: float = 0.65:
	set(valor):
		longitud_faldon_pasto = clampf(valor, 0.2, 1.8)
		_solicitar_regeneracion()

## Vuelo/saliente horizontal hacia afuera del faldón de pasto (metros).
@export_range(0.1, 1.2, 0.05) var vuelo_faldon_pasto: float = 0.38:
	set(valor):
		vuelo_faldon_pasto = clampf(valor, 0.1, 1.2)
		_solicitar_regeneracion()

@export_group("Montañas y Relieve Procedural")
## Activa la generación de montañas, colinas o cordilleras sobre la superficie de la isla.
@export var habilitar_montanas: bool = false:
	set(valor):
		habilitar_montanas = valor
		_solicitar_regeneracion()

## Estilo morfológico de la elevación o montaña.
@export var estilo_montana: EstiloMontana = EstiloMontana.PICO_ROCOSO:
	set(valor):
		estilo_montana = valor
		_solicitar_regeneracion()

## Altura máxima de la montaña o relieve sobre la superficie (metros).
@export_range(0.5, 25.0, 0.5, "or_greater") var altura_montana: float = 4.5:
	set(valor):
		altura_montana = maxf(valor, 0.2)
		_solicitar_regeneracion()

## Radio de la base de la montaña en el terreno (metros).
@export_range(1.0, 40.0, 0.5, "or_greater") var radio_montana: float = 6.0:
	set(valor):
		radio_montana = maxf(valor, 0.5)
		_solicitar_regeneracion()

## Desplazamiento normalizado del centro de la montaña respecto al centro de la isla (-1.0 a 1.0).
@export var posicion_montana: Vector2 = Vector2.ZERO:
	set(valor):
		posicion_montana = valor
		_solicitar_regeneracion()

## Cantidad de cumbres o picos secundarios distribuidos sobre el macizo montañoso.
@export_range(1, 4, 1) var cantidad_picos_montana: int = 1:
	set(valor):
		cantidad_picos_montana = clampi(valor, 1, 4)
		_solicitar_regeneracion()

## Escala las laderas en descansillos y terrazas horizontales low-poly para transitabilidad del jugador.
@export var escalonamiento_terrazas: bool = true:
	set(valor):
		escalonamiento_terrazas = valor
		_solicitar_regeneracion()

## Cantidad de niveles o repisas de terraza en la pendiente.
@export_range(2, 8, 1) var niveles_terraza: int = 3:
	set(valor):
		niveles_terraza = clampi(valor, 2, 8)
		_solicitar_regeneracion()

## Rugosidad y facetas angulares adicionales en las laderas de la montaña.
@export_range(0.0, 1.0, 0.05) var rugosidad_montana: float = 0.20:
	set(valor):
		rugosidad_montana = clampf(valor, 0.0, 1.0)
		_solicitar_regeneracion()

## Si está activo y la isla tiene pasto, las laderas escarpadas de la montaña muestran roca expuesta.
@export var roca_en_pendientes: bool = true:
	set(valor):
		roca_en_pendientes = valor
		_solicitar_regeneracion()

## Ángulo de inclinación (en grados) a partir del cual una ladera muestra roca en vez de pasto.
@export_range(25.0, 75.0, 5.0) var angulo_corte_roca: float = 45.0:
	set(valor):
		angulo_corte_roca = clampf(valor, 20.0, 80.0)
		_solicitar_regeneracion()

@export_group("Pincel de Esculpido 3D (Editor)")
## Activa la herramienta de pincel en el visor 3D para esculpir montañas/valles con clic y arrastre.
@export var activar_pincel_terreno: bool = false:
	set(valor):
		if activar_pincel_terreno == valor:
			return
		activar_pincel_terreno = valor
		if valor:
			if activar_pincel_camino:
				activar_pincel_camino = false
		notify_property_list_changed()

## Modo de acción del pincel al hacer clic en el terreno.
@export var modo_pincel_terreno: ModoPincelTerreno = ModoPincelTerreno.ELEVAR:
	set(valor):
		modo_pincel_terreno = valor

## Forma de la huella del pincel.
@export var forma_pincel_terreno: FormaPincelTerreno = FormaPincelTerreno.CONICA_LOWPOLY

## Radio del pincel de esculpido en metros.
@export_range(0.5, 20.0, 0.2, "or_greater") var radio_pincel_terreno: float = 3.5

## Intensidad o altura añadida por cada aplicación del pincel (metros).
@export_range(0.1, 10.0, 0.2, "or_greater") var fuerza_pincel_terreno: float = 1.2

## Registro de trazos de deformación manuales guardados en la escena.
@export var deformaciones_escultura: Array[Dictionary] = []

## Botón en el Inspector para borrar todas las deformaciones manuales y reiniciar el terreno.
@export var limpiar_deformaciones: bool = false:
	set(valor):
		if valor:
			limpiar_esculpido()
			limpiar_deformaciones = false
			notify_property_list_changed()

@export_group("Pintura de Caminos (Editor)")
## Activa la herramienta de pincel para pintar senderos de tierra, roca o pasto directamente en el visor 3D.
@export var activar_pincel_camino: bool = false:
	set(valor):
		if activar_pincel_camino == valor:
			return
		activar_pincel_camino = valor
		if valor:
			if activar_pincel_terreno:
				activar_pincel_terreno = false
		notify_property_list_changed()

## Modo de acción del pincel: Pintar tierra clara, Pintar tierra oscura, Pintar roca base, Pintar pasto, o Borrar para restaurar base.
@export_enum("Pintar Tierra Clara", "Pintar Tierra Oscura", "Pintar Base (Roca)", "Pintar Pasto (Césped)", "Borrar (Restaurar Base)") var modo_accion_camino: int = 0:
	set(valor):
		modo_accion_camino = valor

## Radio del pincel de caminos en metros.
@export_range(0.3, 15.0, 0.1, "or_greater") var radio_pincel_camino: float = 2.0

## Intensidad o opacidad de pintura por pasada (0.1 a 1.0).
@export_range(0.1, 1.0, 0.05) var fuerza_pincel_camino: float = 0.65

## Si está activo, pintar caminos (tierra o roca) borra automáticamente el pasto 3D en la zona pintada.
@export var despejar_pasto_al_pintar_camino: bool = true

## Trazos de pintura de caminos guardados en la escena.
@export var trazos_pintura_caminos: Array[Dictionary] = []

## Botón en el Inspector para borrar todos los caminos de tierra y restaurar césped puro.
@export var limpiar_todo_el_camino: bool = false:
	set(valor):
		if valor:
			limpiar_caminos()
			limpiar_todo_el_camino = false
			notify_property_list_changed()

## Variable interna de compatibilidad (oculta del inspector para evitar botones duplicados).
var limpiar_caminos_boton: bool = false:
	set(valor):
		if valor:
			limpiar_caminos()
			limpiar_caminos_boton = false
			notify_property_list_changed()

@export_group("Rocas Satélite Flotantes")
## Genera pequeños fragmentos de roca flotando suspendidos bajo la punta inferior.
@export var generar_rocas_satelite: bool = true:
	set(valor):
		generar_rocas_satelite = valor
		_solicitar_regeneracion()

## Cantidad de rocas flotantes secundarias alrededor y debajo de la isla.
@export_range(0, 8, 1) var cantidad_rocas_satelite: int = 4:
	set(valor):
		cantidad_rocas_satelite = clampi(valor, 0, 8)
		_solicitar_regeneracion()

@export_group("Decoración Procedural")
## Activa la distribución automática de elementos dentro de la superficie transitable.
@export var generar_decoracion: bool = false:
	set(valor):
		generar_decoracion = valor
		_solicitar_actualizacion_decoracion()

## Densidad de objetos decorativos sobre la isla.
@export_range(0.0, 1.0, 0.05) var densidad_decoracion: float = 0.4:
	set(valor):
		densidad_decoracion = clampf(valor, 0.0, 1.0)
		if generar_decoracion:
			_solicitar_actualizacion_decoracion()

## Incluir árboles estilizados otoñales en la decoración.
@export var incluir_arboles: bool = true:
	set(valor):
		incluir_arboles = valor
		if generar_decoracion:
			_solicitar_actualizacion_decoracion()

## Incluir monolitos de cristales luminosos.
@export var incluir_cristales: bool = true:
	set(valor):
		incluir_cristales = valor
		if generar_decoracion:
			_solicitar_actualizacion_decoracion()

## Incluir faroles cálidos.
@export var incluir_faroles: bool = false:
	set(valor):
		incluir_faroles = valor
		if generar_decoracion:
			_solicitar_actualizacion_decoracion()

## Margen mínimo desde el borde exterior para no colocar objetos al filo del precipicio.
@export_range(0.5, 5.0, 0.1) var margen_borde: float = 1.5:
	set(valor):
		margen_borde = valor
		if generar_decoracion:
			_solicitar_actualizacion_decoracion()

## Radio despejado en el centro para dar espacio libre al jugador y mecánicas.
@export_range(0.0, 6.0, 0.2) var radio_despeje_centro: float = 1.2:
	set(valor):
		radio_despeje_centro = valor
		if generar_decoracion:
			_solicitar_actualizacion_decoracion()

@export_group("Materiales")
## Material estilizado para la superficie superior de hierba dorada (Reino Vivo).
@export var material_hierba: Material = null:
	set(valor):
		material_hierba = valor
		_actualizar_materiales()

## Material estilizado para el cuerpo rocoso inferior y fragmentos flotantes (Reino Vivo).
@export var material_roca: Material = null:
	set(valor):
		material_roca = valor
		_actualizar_materiales()

## Material estilizado para la superficie superior en el Reino Fantasma (azul oscuro grisáceo).
@export var material_hierba_fantasma: Material = null:
	set(valor):
		material_hierba_fantasma = valor
		_actualizar_materiales()

## Material estilizado para el cuerpo rocoso inferior en el Reino Fantasma (azul oscuro grisáceo).
@export var material_roca_fantasma: Material = null:
	set(valor):
		material_roca_fantasma = valor
		_actualizar_materiales()

## Permite previsualizar los materiales del Reino Fantasma directamente en el editor 3D.
@export var vista_fantasma_en_editor: bool = false:
	set(valor):
		vista_fantasma_en_editor = valor
		_actualizar_materiales()

@export_group("Acciones de Edición")
## Haz clic en la casilla para forzar la regeneración inmediata de la isla.
@export var regenerar_ahora: bool = false:
	set(valor):
		if valor:
			regenerar()
			regenerar_ahora = false

## Genera una nueva semilla aleatoria y reconstruye la geometría.
@export var nueva_semilla_aleatoria: bool = false:
	set(valor):
		if valor:
			semilla = randi()
			nueva_semilla_aleatoria = false

# Nodos internos administrados
var _mesh_instance: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null
var _decoracion_nodo: Node3D = null

# Control de regeneración diferida
var _regeneracion_pendiente: bool = false
var _decoracion_actualizacion_pendiente: bool = false
var _aplicando_preset: bool = false
var _esculpiendo_activo: bool = false
var _ultimo_trazo_pos: Vector2 = Vector2.INF
var _ultimo_trazo_radio: float = -1.0
var _necesita_notificar_pasto_completo: bool = false
var _silueta_modificada_por_usuario: bool = false
var _col_caras_cache: PackedVector3Array = PackedVector3Array()
var _perimetro_pts_cache: Array[Vector3] = []
var _perimetro_pts_anterior: Array[Vector3] = []
var _anillos_sup_cache: Array[Array] = []
var _vertice_centro_cache: Vector3 = Vector3.ZERO
var _global_transform_anterior: Transform3D = Transform3D.IDENTITY
var _tris_roca_buffer: Array = []
var _ultimo_estado_fantasma_mat: int = -1
var _borde_uv_actualizado_v2: bool = true
var _en_ready_inicial: bool = false

static var _runtime_geom_cache: Dictionary = {}

# Buffers planos temporales durante regenerar() para evitar Dictionary.get() en cada vértice
var _esc_fast_activo: bool = false
var _esc_min_x: float = 0.0
var _esc_max_x: float = 0.0
var _esc_min_z: float = 0.0
var _esc_max_z: float = 0.0
var _esc_pos: PackedVector2Array = PackedVector2Array()
var _esc_r: PackedFloat32Array = PackedFloat32Array()
var _esc_r2: PackedFloat32Array = PackedFloat32Array()
var _esc_fuerza: PackedFloat32Array = PackedFloat32Array()
var _esc_modo: PackedInt32Array = PackedInt32Array()
var _esc_forma: PackedInt32Array = PackedInt32Array()
var _esc_limitar: PackedByteArray = PackedByteArray()

var _cam_fast_activo: bool = false
var _cam_min_x: float = 0.0
var _cam_max_x: float = 0.0
var _cam_min_z: float = 0.0
var _cam_max_z: float = 0.0
var _cam_pos: PackedVector2Array = PackedVector2Array()
var _cam_r: PackedFloat32Array = PackedFloat32Array()
var _cam_inv_r2: PackedFloat32Array = PackedFloat32Array()
var _cam_fuerza: PackedFloat32Array = PackedFloat32Array()
var _cam_tipo: PackedInt32Array = PackedInt32Array()
var _cam_borrar: PackedByteArray = PackedByteArray()

# Caché rápida de pintura de caminos (actualización incremental de UV/UV2 sin reconstruir geometría)
var _paint_cache_mesh: ArrayMesh = null
var _paint_surface_arrays: Array = []
var _paint_surface_material: Material = null
var _paint_uv: PackedVector2Array = PackedVector2Array()
var _paint_uv2: PackedVector2Array = PackedVector2Array()
var _paint_sup_indices: PackedInt32Array = PackedInt32Array()
var _paint_sup_x: PackedFloat32Array = PackedFloat32Array()
var _paint_sup_z: PackedFloat32Array = PackedFloat32Array()
var _paint_uv_pendiente: bool = false
var _paint_recalculo_completo: bool = false
var _paint_trazos_pendientes: Array[Dictionary] = []

# Caché interna de cúpulas procedurales para montículos suaves
var _monticulos_cache_clave: Array = []
var _monticulos_pos: PackedVector2Array = PackedVector2Array()
var _monticulos_rad: PackedVector2Array = PackedVector2Array()
var _monticulos_rot_cs: PackedVector2Array = PackedVector2Array()
var _monticulos_alt: PackedFloat32Array = PackedFloat32Array()

# Preload de materiales y decoración por defecto
const MAT_HIERBA_DEFAULT = preload("res://assets/materiales/entorno/m_isla_hierba.tres")
const MAT_ROCA_DEFAULT = preload("res://assets/materiales/entorno/m_isla_roca.tres")
const MAT_ROCA_PURA = preload("res://assets/materiales/entorno/m_isla_roca_pura.tres")
const MAT_ESPIRITUAL_DEFAULT = preload("res://assets/materiales/entorno/m_isla_espiritual.tres")
const MAT_HIERBA_FANTASMA_DEFAULT = preload("res://assets/materiales/entorno/m_isla_hierba_fantasma.tres")
const MAT_ROCA_FANTASMA_DEFAULT = preload("res://assets/materiales/entorno/m_isla_roca_fantasma.tres")
const MAT_ROCA_FANTASMA_PURA = preload("res://assets/materiales/entorno/m_isla_roca_fantasma_pura.tres")

# Variables internas para modo Colapso
var _estado_colapso: String = "normal"   # "normal", "temblando", "caida", "oculta"
var _posicion_inicial_colapso: Vector3 = Vector3.ZERO
var _timer_colapso: float = 0.0
var _area_colapso: Area3D = null
var esta_congelada: bool = false

# Variables internas para modo Espiritual
var esta_activo: bool = false
var _estados_disparadores: Dictionary = {}
var _mat_espiritual_instancia: ShaderMaterial = null
var _tween_opacidad: Tween = null
var _tween_aviso: Tween = null
var _fase_aviso_activa: bool = false
var _opacidad_actual: float = 1.0
var _materiales_cacheados: Dictionary = {}

# Variables internas para modo Posesión / Taxi Procedural
var fantasma_poseedor: Node3D = null
var esta_poseido: bool = false
var es_candidato_posesion: bool = false
var velocity: Vector3 = Vector3.ZERO
var posicion_origen: Vector3 = Vector3.ZERO
var _posicion_al_desposeer: Vector3 = Vector3.ZERO
var _temporizador_espera_retorno: float = 0.0
var _inclinacion_roll_actual: float = 0.0
var _inclinacion_pitch_actual: float = 0.0
var _vivo_a_bordo: bool = false
var _tiempo_flotacion: float = 0.0
var _material_posesion_instancia: ShaderMaterial = null
var _material_indicador_instancia: ShaderMaterial = null
var _mat_orig_mesh_override: Material = null
var _tween_resalte: Tween = null

const SHADER_POSESION = preload("res://shaders/components/posesion/isla_espectral_poseida.gdshader")
const SHADER_INDICADOR = preload("res://shaders/components/posesion/indicador_objeto_poseible.gdshader")
const MAT_ISLA_ESPECTRAL_POSEIDA = preload("res://assets/materiales/entorno/m_isla_espectral_poseida.tres")

var puede_ser_poseido: bool:
	get:
		return puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE
	set(val):
		puede_ser_poseida = val

## Retorna true si la plataforma se encuentra en la secuencia de parpadeo previo a desactivarse.
var esta_en_aviso_desactivacion: bool:
	get:
		return _fase_aviso_activa

# Paleta cromática oficial de Proyecto Limbo
# Pasto / Césped dorado: calibrado para integrarse con pasto_fisico_mat.tres y pasto_estilizado.gdshader
# Color del suelo superior y faldón coincidente con el tono dorado brillante de las puntas del pasto
const COLOR_PASTO_TERRENO = Color(0.46, 0.32, 0.06, 1.0)
const COLOR_PASTO_MECHON = Color(0.66, 0.49, 0.07, 1.0)

# Roca: coincide exactamente con StandardMaterial3D_floor_vivo del bloque derecho
const COLOR_ROCA_BASE = Color(0.54901963, 0.4392157, 0.32156864, 1.0) # Terracota / caramelo cálido

const ESCENAS_ARBOLES := [
	preload("res://scenes/entorno/arboles/arbol_1.tscn"),
	preload("res://scenes/entorno/arboles/arbol_2.tscn"),
	preload("res://scenes/entorno/arboles/arbol_3.tscn"),
	preload("res://scenes/entorno/arboles/arbol_4.tscn")
]
const ESCENA_CRISTALES = preload("res://scenes/entorno/cristales/cristales.tscn")
const ESCENA_FAROL = preload("res://scenes/entorno/iluminacion/farol.tscn")


func _init() -> void:
	if puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
		collision_layer = (1 << 0) | (1 << 1) | (1 << 2)
		collision_mask = 0
		return
	match tipo_comportamiento:
		TipoComportamiento.COLAPSO:
			collision_layer = 1
			collision_mask = 1
		TipoComportamiento.ESPIRITUAL:
			collision_layer = 1 << 2
			collision_mask = 1 << 2
		TipoComportamiento.POSEIBLE:
			collision_layer = (1 << 0) | (1 << 1) | (1 << 2)
			collision_mask = 0
		TipoComportamiento.ESTANDAR:
			collision_layer = 1
			collision_mask = 0


func _enter_tree() -> void:
	if not is_in_group("islas"):
		add_to_group("islas")
	if puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
		if not is_in_group("objetos_poseibles"):
			add_to_group("objetos_poseibles")
	set_notify_transform(true)
	_global_transform_anterior = global_transform


func _ready() -> void:
	if activar_pincel_camino and activar_pincel_terreno:
		activar_pincel_terreno = false
	if not is_in_group("islas"):
		add_to_group("islas")
	_asegurar_nodos_hijos()
	if material_hierba == null:
		material_hierba = MAT_HIERBA_DEFAULT
	if material_roca == null:
		material_roca = MAT_ROCA_DEFAULT
	_en_ready_inicial = true
	regenerar()
	_en_ready_inicial = false

	_posicion_inicial_colapso = global_position
	posicion_origen = global_position
	if puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
		_asegurar_nodos_posesion()
		if not is_in_group("objetos_poseibles"):
			add_to_group("objetos_poseibles")
	if Engine.is_editor_hint():
		set_notify_transform(true)
	_global_transform_anterior = global_transform

	if not Engine.is_editor_hint():
		set_notify_transform(false)
		var red_mgr = get_node_or_null("/root/RedManager")
		if is_instance_valid(red_mgr):
			if red_mgr.has_signal("reino_cambiado") and not red_mgr.reino_cambiado.is_connected(_on_reino_cambiado):
				red_mgr.reino_cambiado.connect(_on_reino_cambiado)
			if red_mgr.has_signal("personaje_solo_cambiado") and not red_mgr.personaje_solo_cambiado.is_connected(_on_personaje_cambiado):
				red_mgr.personaje_solo_cambiado.connect(_on_personaje_cambiado)
		_actualizar_materiales()

		match tipo_comportamiento:
			TipoComportamiento.COLAPSO:
				_asegurar_area_colapso()
				collision_layer = 1
				collision_mask = 1
			TipoComportamiento.ESPIRITUAL:
				_inicializar_modo_espiritual()
				set_physics_process(false)
			TipoComportamiento.POSEIBLE:
				_asegurar_nodos_posesion()
				collision_layer = (1 << 0) | (1 << 1) | (1 << 2)
				collision_mask = 0
			TipoComportamiento.ESTANDAR:
				if puede_ser_poseida:
					_asegurar_nodos_posesion()
					collision_layer = (1 << 0) | (1 << 1) | (1 << 2)
				else:
					collision_layer = 1
					set_physics_process(false)
				collision_mask = 0
	else:
		_actualizar_materiales()
		if tipo_comportamiento == TipoComportamiento.COLAPSO:
			_asegurar_area_colapso()
		elif tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
			collision_layer = 1 << 2
			collision_mask = 1 << 2
		elif puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
			collision_layer = (1 << 0) | (1 << 1) | (1 << 2)
			collision_mask = 0
			_asegurar_nodos_posesion()


func _on_reino_cambiado(_es_fantasma: bool) -> void:
	_actualizar_materiales()


func _on_personaje_cambiado(_nuevo_pj: String) -> void:
	_actualizar_materiales()


func _detectar_es_fantasma() -> bool:
	if Engine.is_editor_hint():
		return vista_fantasma_en_editor

	var red_mgr = get_node_or_null("/root/RedManager")
	if is_instance_valid(red_mgr):
		if red_mgr.has_method("es_reino_espiritual_activo"):
			return red_mgr.es_reino_espiritual_activo()
		if "es_un_jugador" in red_mgr and red_mgr.es_un_jugador and "personaje_activo_solo" in red_mgr:
			return red_mgr.personaje_activo_solo == "fantasma"
		if "peer_personajes" in red_mgr and red_mgr.has_method("get_mi_peer_id"):
			var mi_id = red_mgr.get_mi_peer_id()
			if red_mgr.peer_personajes.has(mi_id):
				return red_mgr.peer_personajes[mi_id] == "fantasma"

	var cam = get_viewport().get_camera_3d() if is_inside_tree() else null
	if is_instance_valid(cam):
		if cam.name.contains("Transicion"):
			if is_instance_valid(red_mgr) and "transicion_en_progreso" in red_mgr and red_mgr.transicion_en_progreso:
				return (cam.cull_mask & (1 << 2)) != 0
		var nodo = cam.get_parent()
		while is_instance_valid(nodo):
			if nodo.is_in_group("fantasmas") or nodo.name.to_lower().contains("fantasma"):
				return true
			if nodo.is_in_group("vivos") or nodo.name.to_lower().contains("jugador") or nodo.name.to_lower().contains("vivo"):
				return false
			nodo = nodo.get_parent()

	return false


func _notification(what: int) -> void:
	if not Engine.is_editor_hint():
		return
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		if is_node_ready() and _global_transform_anterior.basis.determinant() != 0.0:
			var delta_pos = global_position - _global_transform_anterior.origin
			var rot_diff = global_transform.basis * _global_transform_anterior.basis.inverse()
			if delta_pos.length_squared() > 0.00001 or not rot_diff.is_equal_approx(Basis()):
				_notificar_movimiento_pasto(_global_transform_anterior, global_transform)
		_global_transform_anterior = global_transform


## Notifica a los generadores de pasto que esta isla se ha movido o rotado en el espacio
func _notificar_movimiento_pasto(ant: Transform3D, act: Transform3D) -> void:
	if not Engine.is_editor_hint() or not is_inside_tree() or get_tree() == null:
		return
	var visitados: Dictionary = {}
	for n in get_tree().get_nodes_in_group("generador_pasto"):
		if is_instance_valid(n) and not visitados.has(n):
			visitados[n] = true
			if n.has_method("mover_pasto_con_isla"):
				n.mover_pasto_con_isla(self, ant, act)
	for c in get_children():
		if is_instance_valid(c) and not visitados.has(c) and c.has_method("mover_pasto_con_isla"):
			visitados[c] = true
			c.mover_pasto_con_isla(self, ant, act)
	if get_parent() != null:
		for s in get_parent().get_children():
			if is_instance_valid(s) and not visitados.has(s) and s.has_method("mover_pasto_con_isla"):
				visitados[s] = true
				s.mover_pasto_con_isla(self, ant, act)
	if owner != null:
		for o in owner.find_children("*", "MultiMeshInstance3D", true, false):
			if is_instance_valid(o) and not visitados.has(o) and o.has_method("mover_pasto_con_isla"):
				visitados[o] = true
				o.mover_pasto_con_isla(self, ant, act)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if tipo_comportamiento == TipoComportamiento.COLAPSO:
		_procesar_fisica_colapso(delta)
	elif puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
		_procesar_fisica_posesion(delta)


func _marcar_cambio_manual(cambio_silueta: bool = false) -> void:
	if not _aplicando_preset and preset != PresetTamano.PERSONALIZADA:
		preset = PresetTamano.PERSONALIZADA
	_solicitar_regeneracion(cambio_silueta)


func _solicitar_regeneracion(notificar_todo_el_pasto: bool = false) -> void:
	if notificar_todo_el_pasto:
		_necesita_notificar_pasto_completo = true
		if is_node_ready():
			_silueta_modificada_por_usuario = true
	if not is_inside_tree():
		return
	if _regeneracion_pendiente:
		return
	_regeneracion_pendiente = true
	call_deferred("_ejecutar_regeneracion_diferida")


func _ejecutar_regeneracion_diferida() -> void:
	_regeneracion_pendiente = false
	if is_inside_tree():
		regenerar()


func _solicitar_actualizacion_decoracion() -> void:
	if not is_inside_tree():
		return
	if _decoracion_actualizacion_pendiente:
		return
	_decoracion_actualizacion_pendiente = true
	call_deferred("_ejecutar_actualizacion_decoracion_diferida")


func _ejecutar_actualizacion_decoracion_diferida() -> void:
	_decoracion_actualizacion_pendiente = false
	if is_inside_tree():
		_regenerar_solo_decoracion()


func _regenerar_solo_decoracion() -> void:
	_asegurar_nodos_hijos()
	if _decoracion_nodo == null:
		return

	if not generar_decoracion:
		for hijo in _decoracion_nodo.get_children():
			hijo.queue_free()
			_decoracion_nodo.remove_child(hijo)
		return

	if _perimetro_pts_cache.is_empty():
		regenerar()
		return

	var rng_decoracion = RandomNumberGenerator.new()
	rng_decoracion.seed = semilla + 303
	_actualizar_decoracion(rng_decoracion, _perimetro_pts_cache, [])


func _asegurar_nodos_hijos() -> void:
	if _mesh_instance == null:
		_mesh_instance = get_node_or_null("MeshInstance3D") as MeshInstance3D
		if _mesh_instance == null:
			_mesh_instance = MeshInstance3D.new()
			_mesh_instance.name = "MeshInstance3D"
			add_child(_mesh_instance)
			var root = get_tree().edited_scene_root if (Engine.is_editor_hint() and is_inside_tree() and get_tree()) else null
			if root != null and root.is_ancestor_of(_mesh_instance):
				_mesh_instance.owner = root

	if _mesh_instance != null:
		_mesh_instance.ignore_occlusion_culling = false
		_mesh_instance.extra_cull_margin = 1.5
		_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	if _collision_shape == null:
		_collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
		if _collision_shape == null:
			_collision_shape = CollisionShape3D.new()
			_collision_shape.name = "CollisionShape3D"
			add_child(_collision_shape)
			var root = get_tree().edited_scene_root if (Engine.is_editor_hint() and is_inside_tree() and get_tree()) else null
			if root != null and root.is_ancestor_of(_collision_shape):
				_collision_shape.owner = root

	if _decoracion_nodo == null:
		_decoracion_nodo = get_node_or_null("Decoracion") as Node3D
		if _decoracion_nodo == null:
			_decoracion_nodo = Node3D.new()
			_decoracion_nodo.name = "Decoracion"
			add_child(_decoracion_nodo)
			var root = get_tree().edited_scene_root if (Engine.is_editor_hint() and is_inside_tree() and get_tree()) else null
			if root != null and root.is_ancestor_of(_decoracion_nodo):
				_decoracion_nodo.owner = root


func _aplicar_preset(tipo: PresetTamano) -> void:
	_aplicando_preset = true
	match tipo:
		PresetTamano.PEQUENA:
			ancho = 6.5
			largo = 6.5
			profundidad_roca = 5.5
			irregularidad_contorno = 0.28
			segmentos_perimetro = 18
			anillos_roca = 5
			anillos_superficie = 2
			intensidad_variacion = 0.35
			altura_superficie = 0.0
			variacion_superficie = 0.06
			cantidad_picos_rocosos = 2
			dispersion_picos = 0.28
			generar_faldon_pasto = false
			longitud_faldon_pasto = 0.50
			vuelo_faldon_pasto = 0.30
			cantidad_rocas_satelite = 2
			margen_borde = 1.0
			radio_despeje_centro = 0.8
		PresetTamano.MEDIANA:
			ancho = 12.0
			largo = 14.0
			profundidad_roca = 9.0
			irregularidad_contorno = 0.38
			segmentos_perimetro = 24
			anillos_roca = 6
			anillos_superficie = 3
			intensidad_variacion = 0.42
			altura_superficie = 0.0
			variacion_superficie = 0.08
			cantidad_picos_rocosos = 3
			dispersion_picos = 0.35
			generar_faldon_pasto = false
			longitud_faldon_pasto = 0.65
			vuelo_faldon_pasto = 0.38
			cantidad_rocas_satelite = 4
			margen_borde = 1.5
			radio_despeje_centro = 1.2
		PresetTamano.GRANDE:
			ancho = 22.0
			largo = 26.0
			profundidad_roca = 14.5
			irregularidad_contorno = 0.48
			segmentos_perimetro = 32
			anillos_roca = 8
			anillos_superficie = 4
			intensidad_variacion = 0.48
			altura_superficie = 0.0
			variacion_superficie = 0.12
			cantidad_picos_rocosos = 4
			dispersion_picos = 0.42
			generar_faldon_pasto = false
			longitud_faldon_pasto = 0.80
			vuelo_faldon_pasto = 0.48
			cantidad_rocas_satelite = 6
			margen_borde = 2.0
			radio_despeje_centro = 1.8
		PresetTamano.PERSONALIZADA:
			pass
	_aplicando_preset = false
	_solicitar_regeneracion()


## Reconstruye completamente la geometría, colisiones y decoración de la isla.
func regenerar() -> void:
	_invalidar_cache_pintura_malla()
	_borde_uv_actualizado_v2 = true
	_ultimo_estado_fantasma_mat = -1
	_asegurar_nodos_hijos()

	var usar_cache_runtime: bool = not _esculpiendo_activo
	var firma_bytes := PackedByteArray()
	var firma_hash: int = 0
	if usar_cache_runtime:
		firma_bytes = _construir_firma_geometria_bytes()
		firma_hash = hash(firma_bytes)
		if _runtime_geom_cache.has(firma_hash):
			var entry: Dictionary = _runtime_geom_cache[firma_hash]
			if entry.get("bytes") == firma_bytes:
				var cached_perim: Array[Vector3] = entry["perimetro_pts"]
				if not _perimetro_pts_cache.is_empty():
					_perimetro_pts_anterior = _perimetro_pts_cache.duplicate()
				_perimetro_pts_cache = cached_perim
				_vertice_centro_cache = entry["vertice_centro"]
				_anillos_sup_cache = entry["anillos_sup"]
				_col_caras_cache = entry["col_caras"]

				var cached_mesh: ArrayMesh = entry["mesh"]
				_mesh_instance.mesh = cached_mesh
				_actualizar_materiales()
				_mesh_instance.custom_aabb = entry["custom_aabb"]

				if _collision_shape != null:
					var cached_shape: ConcavePolygonShape3D = entry["col_shape"]
					_collision_shape.shape = cached_shape
					_collision_shape.disabled = (cached_shape == null)

				if puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
					_adaptar_ojos_a_geometria()

				if tipo_comportamiento == TipoComportamiento.COLAPSO:
					_asegurar_area_colapso()
				elif tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
					_asegurar_material_espiritual()

				var rng_deco_cached = RandomNumberGenerator.new()
				rng_deco_cached.seed = semilla + 303
				_actualizar_decoracion(rng_deco_cached, cached_perim, entry["perimetro_radios"])
				return

	_compilar_trazos_rapidos()

	# 1. Configurar generadores deterministas aislados por subsistema
	# para garantizar determinismo geométrico absoluto: el esculpido o la pintura
	# de caminos en la superficie jamás alterarán la forma de la roca o sus picos inferiores.
	var rng_silueta = RandomNumberGenerator.new()
	rng_silueta.seed = semilla

	var rng_top = RandomNumberGenerator.new()
	rng_top.seed = semilla + 202

	var rng_roca = RandomNumberGenerator.new()
	rng_roca.seed = semilla + 101

	var rng_decoracion = RandomNumberGenerator.new()
	rng_decoracion.seed = semilla + 303

	# 1. Parámetros armónicos deterministas de silueta perimetral
	var arm_amp1: float = rng_silueta.randf_range(0.75, 1.05)
	var arm_phase1: float = rng_silueta.randf_range(0.0, TAU)
	var arm_amp2: float = rng_silueta.randf_range(0.55, 0.90)
	var arm_phase2: float = rng_silueta.randf_range(0.0, TAU)
	var arm_amp3: float = rng_silueta.randf_range(0.35, 0.70)
	var arm_phase3: float = rng_silueta.randf_range(0.0, TAU)
	var arm_amp4: float = rng_silueta.randf_range(0.20, 0.50)
	var arm_phase4: float = rng_silueta.randf_range(0.0, TAU)

	# 2. Vértices del perímetro 2D exterior (preserva ángulo paramétrico elíptico exacto)
	var radio_x_base: float = ancho * 0.5
	var radio_z_base: float = largo * 0.5
	var perimetro_pts: Array[Vector3] = []
	var perimetro_radios: Array[float] = []

	for i in range(segmentos_perimetro):
		var ang: float = (float(i) / float(segmentos_perimetro)) * TAU

		# Modulación armónica balanceada de 4 frecuencias (lóbulos orgánicos naturales)
		var factor_armonico: float = (
			0.50 * arm_amp1 * sin(2.0 * ang + arm_phase1) +
			0.28 * arm_amp2 * cos(3.0 * ang + arm_phase2) +
			0.14 * arm_amp3 * sin(4.0 * ang + arm_phase3) +
			0.08 * arm_amp4 * cos(6.0 * ang + arm_phase4)
		)

		# Ruido 2D coherente periódico sobre el círculo unitario + faceta low-poly nítida
		var p_circ := Vector2(cos(ang), sin(ang)) * 1.85
		var ruido_contorno: float = _fbm_2d(p_circ, 3, semilla + 41) * (irregularidad_contorno * 0.42)
		var jitter_local: float = (rng_silueta.randf() - 0.5) * 2.0 * (intensidad_variacion * 0.16)
		var factor_radio: float = clampf(1.0 + (factor_armonico * irregularidad_contorno) + ruido_contorno + jitter_local, 0.50, 1.42)

		var px: float = cos(ang) * radio_x_base * factor_radio
		var pz: float = sin(ang) * radio_z_base * factor_radio
		var py: float = _calcular_altura_superficie_interna(Vector2(px, pz))

		perimetro_pts.append(Vector3(px, py, pz))
		perimetro_radios.append(Vector2(px, pz).length())

	if not _perimetro_pts_cache.is_empty():
		_perimetro_pts_anterior = _perimetro_pts_cache.duplicate()
	_perimetro_pts_cache = perimetro_pts

	# 3. Construir la malla como una única superficie monolítica
	var mesh = ArrayMesh.new()
	var st_roca = SurfaceTool.new()
	var col_caras: PackedVector3Array = PackedVector3Array()
	var espesor_suelo = minf(2.5, maxf(1.8, profundidad_roca * 0.4))

	st_roca.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tris_roca_buffer.clear()

	# ==========================================================================
	# SUPERFICIE SUPERIOR (Terreno Transitable: Pasto o Roca según generar_pasto)
	# ==========================================================================
	var tiene_relieve: bool = habilitar_montanas or not deformaciones_escultura.is_empty() or habilitar_mesetas_superficie or habilitar_monticulos
	var num_anillos_sup: int = anillos_superficie
	var sub_ang: int = 1
	if tiene_relieve:
		if habilitar_montanas:
			num_anillos_sup = maxi(anillos_superficie, clampi(int(ceilf(maxf(ancho, largo) * 0.5 / 0.85)), 24, 36))
		elif habilitar_monticulos:
			num_anillos_sup = maxi(anillos_superficie, clampi(int(ceilf(maxf(ancho, largo) * 0.5 / 1.15)), 18, 32))
		else:
			num_anillos_sup = maxi(anillos_superficie, 20)
		var perim_aprox: float = PI * (ancho + largo) * 0.5
		var seg_len: float = perim_aprox / maxf(float(segmentos_perimetro), 1.0)
		sub_ang = clampi(int(ceilf(seg_len / 1.25)), 2, 4)

	var n_seg_sup: int = segmentos_perimetro * sub_ang
	var perimetro_sup_pts: Array[Vector3] = []
	if sub_ang == 1:
		perimetro_sup_pts = perimetro_pts
	else:
		for i in range(segmentos_perimetro):
			var next_i: int = (i + 1) % segmentos_perimetro
			var p_a: Vector3 = perimetro_pts[i]
			var p_b: Vector3 = perimetro_pts[next_i]
			for s in range(sub_ang):
				var frac_s: float = float(s) / float(sub_ang)
				perimetro_sup_pts.append(p_a.lerp(p_b, frac_s))

	var y_centro = _calcular_altura_superficie_interna(Vector2.ZERO)
	var vertice_centro = Vector3(0.0, y_centro, 0.0)
	var anillos_sup_pts: Array[Array] = []

	for an in range(1, num_anillos_sup + 1):
		var t_anillo = float(an) / float(num_anillos_sup)
		var pts_anillo: Array[Vector3] = []
		if an == num_anillos_sup:
			for j in range(n_seg_sup):
				pts_anillo.append(perimetro_sup_pts[j])
		else:
			for j in range(n_seg_sup):
				var base_p = perimetro_sup_pts[j]
				var px = base_p.x * t_anillo
				var pz = base_p.z * t_anillo
				var pos_xz = Vector2(px, pz)
				var py = _calcular_altura_superficie_interna(pos_xz)
				pts_anillo.append(Vector3(px, py, pz))
		anillos_sup_pts.append(pts_anillo)

	_vertice_centro_cache = vertice_centro
	_anillos_sup_cache = anillos_sup_pts

	var cos_corte_roca = cos(deg_to_rad(angulo_corte_roca))

	# Triangulación de la tapa central
	var primer_anillo = anillos_sup_pts[0]
	for j in range(n_seg_sup):
		var next_j = (j + 1) % n_seg_sup
		var v0 = vertice_centro
		var v1 = primer_anillo[j]
		var v2 = primer_anillo[next_j]

		_anadir_triangulo_roca_lowpoly(st_roca, v0, v2, v1, rng_top, 1.05, false, Vector3.ZERO, 0, true)

		# Colisión: cara superior (+Y) y losa inferior (-Y) para solidez física absoluta
		col_caras.append(v0); col_caras.append(v2); col_caras.append(v1)
		var v0_b = v0 - Vector3(0.0, espesor_suelo, 0.0)
		var v1_b = v1 - Vector3(0.0, espesor_suelo, 0.0)
		var v2_b = v2 - Vector3(0.0, espesor_suelo, 0.0)
		col_caras.append(v0_b); col_caras.append(v1_b); col_caras.append(v2_b)

	for an in range(num_anillos_sup - 1):
		var r_in = anillos_sup_pts[an]
		var r_out = anillos_sup_pts[an + 1]
		for j in range(n_seg_sup):
			var next_j = (j + 1) % n_seg_sup
			var p_in0 = r_in[j]
			var p_in1 = r_in[next_j]
			var p_out0 = r_out[j]
			var p_out1 = r_out[next_j]

			var in0_b = p_in0 - Vector3(0.0, espesor_suelo, 0.0)
			var in1_b = p_in1 - Vector3(0.0, espesor_suelo, 0.0)
			var out0_b = p_out0 - Vector3(0.0, espesor_suelo, 0.0)
			var out1_b = p_out1 - Vector3(0.0, espesor_suelo, 0.0)

			# Diagonal adaptativa según la menor diferencia de altura para evitar dientes de sierra en laderas
			if absf(p_in0.y - p_out1.y) <= absf(p_in1.y - p_out0.y):
				_anadir_triangulo_roca_lowpoly(st_roca, p_in0, p_out1, p_out0, rng_top, 1.04, false, Vector3.ZERO, 0, true)
				_anadir_triangulo_roca_lowpoly(st_roca, p_in0, p_in1, p_out1, rng_top, 1.04, false, Vector3.ZERO, 0, true)

				col_caras.append(p_in0); col_caras.append(p_out1); col_caras.append(p_out0)
				col_caras.append(p_in0); col_caras.append(p_in1); col_caras.append(p_out1)

				col_caras.append(in0_b); col_caras.append(out0_b); col_caras.append(out1_b)
				col_caras.append(in0_b); col_caras.append(out1_b); col_caras.append(in1_b)
			else:
				_anadir_triangulo_roca_lowpoly(st_roca, p_in0, p_in1, p_out0, rng_top, 1.04, false, Vector3.ZERO, 0, true)
				_anadir_triangulo_roca_lowpoly(st_roca, p_in1, p_out1, p_out0, rng_top, 1.04, false, Vector3.ZERO, 0, true)

				col_caras.append(p_in0); col_caras.append(p_in1); col_caras.append(p_out0)
				col_caras.append(p_in1); col_caras.append(p_out1); col_caras.append(p_out0)

				col_caras.append(in0_b); col_caras.append(out0_b); col_caras.append(in1_b)
				col_caras.append(in1_b); col_caras.append(out0_b); col_caras.append(out1_b)

	# Pared perimetral de la losa sólida superior (sellado volumétrico impenetrable)
	var ultimo_anillo_sup = anillos_sup_pts[num_anillos_sup - 1]
	for j in range(n_seg_sup):
		var next_j = (j + 1) % n_seg_sup
		var top0 = ultimo_anillo_sup[j]
		var top1 = ultimo_anillo_sup[next_j]
		var bot0 = top0 - Vector3(0.0, espesor_suelo, 0.0)
		var bot1 = top1 - Vector3(0.0, espesor_suelo, 0.0)
		col_caras.append(top0); col_caras.append(top1); col_caras.append(bot1)
		col_caras.append(top0); col_caras.append(bot1); col_caras.append(bot0)

	# --------------------------------------------------------------------------
	# FALDÓN / FLECO PERIMETRAL DE PASTO O TRANSICIÓN ROCOSA DIRECTA
	# --------------------------------------------------------------------------
	# UNIÓN DIRECTA Y MONOLÍTICA (MANTIENE LA FORMA PURA DE LA ISLA):
	# El cuerpo rocoso conecta directamente con el borde superior perimetral exacto
	# --------------------------------------------------------------------------
	var rim_roca_pts: Array[Vector3] = []
	for i in range(segmentos_perimetro):
		rim_roca_pts.append(ultimo_anillo_sup[i * sub_ang])

	# ==========================================================================
	# SUPERFICIE 1: CUERPO ROCOSO CON MÚLTIPLES PICOS Y FACETAS IRREGULARES
	# ==========================================================================
	# Generación determinista de picos inferiores asimétricos contenidos dentro del perímetro real
	var plenitud_base: float = rng_roca.randf()
	var picos: Array[Vector3] = []
	var disp_eff: float = clampf(dispersion_picos, 0.15, 0.68)
	var ang_p0: float = rng_roca.randf_range(0.0, TAU)
	var r_p0_frac: float = rng_roca.randf_range(0.18, 0.34) if cantidad_picos_rocosos >= 2 else rng_roca.randf_range(0.12, 0.24)
	var r_p0: float = _estimar_radio_en_angulo(ang_p0, perimetro_pts) * r_p0_frac
	var p0_x: float = cos(ang_p0) * r_p0
	var p0_z: float = sin(ang_p0) * r_p0
	var p0_y: float = -profundidad_roca * rng_roca.randf_range(0.98, 1.12)
	var p_main: Vector3 = Vector3(p0_x, p0_y, p0_z)
	picos.append(p_main)

	var ratio_elong: float = maxf(ancho, largo) / maxf(minf(ancho, largo), 0.5)
	if cantidad_picos_rocosos >= 2:
		for k in range(1, cantidad_picos_rocosos):
			var ang_k: float = (float(k) / float(cantidad_picos_rocosos)) * TAU + rng_roca.randf_range(-0.30, 0.30)
			if ratio_elong > 1.5:
				if largo > ancho:
					ang_k = lerpf(ang_k, PI * 0.5 if sin(ang_k) >= 0.0 else -PI * 0.5, 0.28)
				else:
					ang_k = lerpf(ang_k, 0.0 if cos(ang_k) >= 0.0 else PI, 0.28)
			var dist_x_k: float = (ancho * 0.5) * disp_eff * rng_roca.randf_range(0.55, 0.95)
			var dist_z_k: float = (largo * 0.5) * disp_eff * rng_roca.randf_range(0.55, 0.95)
			var cand_xz := Vector2(cos(ang_k) * dist_x_k, sin(ang_k) * dist_z_k)
			if cand_xz.length() > 0.0001:
				var max_r_cand: float = _estimar_radio_en_angulo(atan2(cand_xz.y, cand_xz.x), perimetro_pts) * 0.68
				if cand_xz.length() > max_r_cand:
					cand_xz = cand_xz.normalized() * max_r_cand
			var pk_y: float = -profundidad_roca * rng_roca.randf_range(0.66, 0.98)
			picos.append(Vector3(cand_xz.x, pk_y, cand_xz.y))

		# Ordenar los picos cíclicamente alrededor del origen para garantizar un fondo 100% cerrado
		picos.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			var ang_a = atan2(a.z, a.x)
			var ang_b = atan2(b.z, b.x)
			return ang_a < ang_b
		)

	# Perfil vertical coherente de bloques poligonales grandes (2 a 3 segmentos de ancho por plano)
	var var_roca: float = maxf(intensidad_variacion, 0.38)
	var cortes_col := PackedFloat32Array()
	cortes_col.resize(segmentos_perimetro)
	var slab_y_off := PackedFloat32Array()
	slab_y_off.resize(segmentos_perimetro)
	var seg_cursor: int = 0
	var slab_saliente: bool = true
	while seg_cursor < segmentos_perimetro:
		var slab_len: int = mini(rng_roca.randi_range(2, 3), segmentos_perimetro - seg_cursor)
		var base_corte: float
		var base_y_slab: float
		if slab_saliente:
			base_corte = rng_roca.randf_range(0.94, 1.00)
			base_y_slab = rng_roca.randf_range(-0.18, 0.14)
		else:
			var receso: float = rng_roca.randf_range(0.14, 0.28) * clampf(var_roca / 0.40, 0.85, 1.35)
			base_corte = clampf(1.0 - receso, 0.72, 0.86)
			base_y_slab = rng_roca.randf_range(-0.26, 0.22)
		var pendiente_slab: float = rng_roca.randf_range(-0.07, 0.07)
		for s in range(slab_len):
			var idx_s: int = seg_cursor + s
			var frac_slab: float = (float(s) / maxf(float(slab_len - 1), 1.0)) - 0.5
			cortes_col[idx_s] = clampf(base_corte + pendiente_slab * frac_slab, 0.70, 1.00)
			slab_y_off[idx_s] = base_y_slab
		seg_cursor += slab_len
		slab_saliente = not slab_saliente

	# Generación de niveles de roca con acantilado vertical, bloques limpios y transición suave entre picos
	var niveles_roca_pts: Array[Array] = []
	niveles_roca_pts.append(rim_roca_pts)
	var half_x: float = maxf(ancho * 0.5, 0.5)
	var half_z: float = maxf(largo * 0.5, 0.5)

	for an in range(1, anillos_roca):
		var t: float = float(an) / float(anillos_roca)
		var y_base: float = -t * profundidad_roca * 0.82
		var pts_nivel: Array[Vector3] = []

		# Desfase angular sutil en unidades de segmento para romper columnas alineadas
		var twist_seg: float = sin(float(an) * 1.8) * 0.42 * intensidad_variacion

		# Perfil variado de isla flotante (desde base ancha/escalonada hasta raíz más estrecha) + pared de acantilado
		var factor_clasico: float
		var factor_mid_objetivo: float = lerpf(0.58, 0.74, plenitud_base)
		var factor_bot_objetivo: float = lerpf(0.24, 0.44, plenitud_base)
		if t < 0.28:
			factor_clasico = lerpf(0.96, 0.90, t / 0.28)
		elif t < 0.68:
			var t_mid: float = (t - 0.28) / 0.40
			factor_clasico = lerpf(0.90, factor_mid_objetivo, pow(t_mid, 0.88))
		else:
			var t_low: float = (t - 0.68) / 0.32
			factor_clasico = lerpf(factor_mid_objetivo, factor_bot_objetivo, t_low)

		var w_cliff: float = 1.0 - smoothstep(0.35, 0.82, t)
		var d_y: float = t * profundidad_roca * 0.82
		var inset_cliff: float = d_y * 0.62
		var paso_y: float = (profundidad_roca * 0.82) / float(anillos_roca)
		var exp_blend: float = lerpf(2.5, 22.0, pow(t, 1.35))
		var t_attract: float = smoothstep(0.05, 0.72, t)

		for i in range(segmentos_perimetro):
			# Interpolación directa sobre la curva real del perímetro
			var f_idx: float = fposmod(float(i) + twist_seg, float(segmentos_perimetro))
			var idx0: int = int(floorf(f_idx)) % segmentos_perimetro
			var idx1: int = (idx0 + 1) % segmentos_perimetro
			var frac_idx: float = f_idx - floorf(f_idx)
			var rim_p: Vector3 = rim_roca_pts[idx0].lerp(rim_roca_pts[idx1], frac_idx)
			var rim_xz := Vector2(rim_p.x, rim_p.z)
			var r_rim: float = maxf(rim_xz.length(), 0.5)

			var factor_cliff: float = clampf(1.0 - (inset_cliff / r_rim), 0.14, 0.96)
			var factor_radio_i: float = lerpf(factor_clasico, maxf(factor_clasico, factor_cliff), w_cliff)

			# Mezcla angular suave entre picos para formar raíces múltiples y alturas diferenciadas
			var dir_elipse := Vector2(rim_xz.x / half_x, rim_xz.y / half_z).normalized()
			var pk_blend_xz := Vector2.ZERO
			var pk_y_blend: float = 0.0
			var suma_w: float = 0.0
			for pk in picos:
				var dir_pk := Vector2(pk.x / half_x, pk.z / half_z).normalized()
				var w: float = pow(maxf(0.0, (dir_elipse.dot(dir_pk) + 1.0) * 0.5), exp_blend)
				pk_blend_xz += Vector2(pk.x, pk.z) * w
				pk_y_blend += pk.y * w
				suma_w += w
			if suma_w > 0.0001:
				pk_blend_xz /= suma_w
				pk_y_blend /= suma_w
			else:
				pk_y_blend = -profundidad_roca
			pk_blend_xz = Vector2.ZERO.lerp(pk_blend_xz, t_attract)

			# Cortes rocosos cincelados escalados en metros + contención estricta bajo el perímetro
			var ruido_r: float = 1.0 + (rng_roca.randf() - 0.5) * 0.42 * var_roca
			var corte_eff: float = lerpf(1.0, cortes_col[i], clampf(t * 4.5, 0.35, 1.0))
			var carve_rel: float = (1.0 - corte_eff) * minf(1.0, (profundidad_roca * 1.5) / r_rim)
			var max_factor_seguro: float = minf(0.97, factor_radio_i * 1.02)
			var factor_final: float = clampf((factor_radio_i - carve_rel) * ruido_r, 0.08, max_factor_seguro)

			var pos_xz_final: Vector2 = pk_blend_xz.lerp(rim_xz, factor_final)

			# Desplazamiento 3D escalonado por bloque rocoso y profundidad guiada por la raíz cercana
			var y_base_i: float = t * lerpf(-profundidad_roca * 0.80, pk_y_blend * 0.82, smoothstep(0.20, 1.0, t))
			var stagger_y: float = (slab_y_off[i] + ((i % 2) * 2.0 - 1.0) * 0.24) * paso_y * var_roca
			var ruido_y: float = (rng_roca.randf() - 0.5) * paso_y * 0.42 * var_roca
			var py_calc: float = y_base_i + stagger_y + ruido_y
			var y_max_seguro: float = niveles_roca_pts[an - 1][i].y - maxf(0.06, paso_y * 0.25)
			var py: float = minf(py_calc, y_max_seguro)

			pts_nivel.append(Vector3(pos_xz_final.x, py, pos_xz_final.y))

		niveles_roca_pts.append(pts_nivel)

	# --------------------------------------------------------------------------
	# TRIANGULACIÓN FACETADA IRREGULAR (Elimina caras cuadradas monótonas)
	# --------------------------------------------------------------------------
	for an in range(anillos_roca - 1):
		var r_up = niveles_roca_pts[an]
		var r_down = niveles_roca_pts[an + 1]

		for i in range(segmentos_perimetro):
			var next_i = (i + 1) % segmentos_perimetro
			var u0 = r_up[i]
			var u1 = r_up[next_i]
			var d0 = r_down[i]
			var d1 = r_down[next_i]

			if an == 0 and sub_ang > 1:
				# Costura hermética sin uniones en T entre el borde subdividido y el primer anillo rocoso
				var mid_s: int = sub_ang / 2
				for s in range(mid_s):
					var r0: Vector3 = perimetro_sup_pts[i * sub_ang + s]
					var r1: Vector3 = perimetro_sup_pts[(i * sub_ang + s + 1) % n_seg_sup]
					_anadir_triangulo_roca_lowpoly(st_roca, r0, r1, d0, rng_roca)
					col_caras.append(r0); col_caras.append(r1); col_caras.append(d0)
				var r_mid: Vector3 = perimetro_sup_pts[(i * sub_ang + mid_s) % n_seg_sup]
				_anadir_triangulo_roca_lowpoly(st_roca, r_mid, d1, d0, rng_roca)
				col_caras.append(r_mid); col_caras.append(d1); col_caras.append(d0)
				for s in range(mid_s, sub_ang):
					var r0: Vector3 = perimetro_sup_pts[i * sub_ang + s]
					var r1: Vector3 = perimetro_sup_pts[(i * sub_ang + s + 1) % n_seg_sup]
					_anadir_triangulo_roca_lowpoly(st_roca, r0, r1, d1, rng_roca)
					col_caras.append(r0); col_caras.append(r1); col_caras.append(d1)
			elif facetado_triangular_irregular:
				# Inserta un vértice centroide 3D desplazado hacia afuera/adentro
				# transformando cada cuadrilátero monótono en 4 triángulos facetados únicos
				var centroide = (u0 + u1 + d0 + d1) * 0.25
				var normal_aprox = ((u1 - u0).cross(d0 - u0)).normalized()
				var escala_jitter = 0.25 if an == 0 else 0.65
				var jitter_3d = normal_aprox * (rng_roca.randf() - 0.5) * escala_jitter * intensidad_variacion
				var v_c = centroide + jitter_3d
				if an == 0:
					v_c.y = minf(v_c.y, minf(u0.y, u1.y) - 0.05)

				_anadir_triangulo_roca_lowpoly(st_roca, u0, u1, v_c, rng_roca)
				_anadir_triangulo_roca_lowpoly(st_roca, u1, d1, v_c, rng_roca)
				_anadir_triangulo_roca_lowpoly(st_roca, d1, d0, v_c, rng_roca)
				_anadir_triangulo_roca_lowpoly(st_roca, d0, u0, v_c, rng_roca)

				col_caras.append(u0); col_caras.append(u1); col_caras.append(v_c)
				col_caras.append(u1); col_caras.append(d1); col_caras.append(v_c)
				col_caras.append(d1); col_caras.append(d0); col_caras.append(v_c)
				col_caras.append(d0); col_caras.append(u0); col_caras.append(v_c)
			else:
				_anadir_triangulo_roca_lowpoly(st_roca, u0, u1, d0, rng_roca)
				_anadir_triangulo_roca_lowpoly(st_roca, u1, d1, d0, rng_roca)

				col_caras.append(u0); col_caras.append(u1); col_caras.append(d0)
				col_caras.append(u1); col_caras.append(d1); col_caras.append(d0)

	# --------------------------------------------------------------------------
	# CONEXIÓN DEL ÚLTIMO NIVEL A LOS MÚLTIPLES PICOS (100% CERRADO Y WATERTIGHT)
	# --------------------------------------------------------------------------
	var ultimo_nivel_roca = niveles_roca_pts[anillos_roca - 1]

	# Asignar cada segmento del último nivel al pico dominante por dirección elíptica
	var asignaciones_picos: Array[int] = []
	var min_ultimo_y: float = INF
	for i in range(segmentos_perimetro):
		var next_i = (i + 1) % segmentos_perimetro
		var u0 = ultimo_nivel_roca[i]
		var u1 = ultimo_nivel_roca[next_i]
		min_ultimo_y = minf(min_ultimo_y, u0.y)
		var punto_medio = (u0 + u1) * 0.5
		var dir_seg := Vector2(punto_medio.x / half_x, punto_medio.z / half_z).normalized()

		var best_idx: int = 0
		var max_dot_seg: float = -999.0
		for k in range(picos.size()):
			var pk_k: Vector3 = picos[k]
			var dir_pk := Vector2(pk_k.x / half_x, pk_k.z / half_z).normalized()
			var d_val: float = dir_seg.dot(dir_pk)
			if d_val > max_dot_seg:
				max_dot_seg = d_val
				best_idx = k
		asignaciones_picos.append(best_idx)

	# Centroide interior para sellar la hendidura central entre picos
	var c_mid = Vector3.ZERO
	if picos.size() > 1:
		for pk in picos:
			c_mid += pk
		c_mid /= float(picos.size())
		c_mid.y = minf(c_mid.y + profundidad_roca * 0.12, min_ultimo_y - 0.12) # Rehundido sin invertir normales

	# Triangulación de la base hacia los picos con caras de puente y hendidura en transiciones (100% cerrado)
	for i in range(segmentos_perimetro):
		var next_i = (i + 1) % segmentos_perimetro
		var u0 = ultimo_nivel_roca[i]
		var u1 = ultimo_nivel_roca[next_i]
		var idx_curr = asignaciones_picos[i]
		var idx_next = asignaciones_picos[next_i]
		var pk_curr = picos[idx_curr]
		var pk_next = picos[idx_next]

		# Cara principal hacia el pico asignado (Normal hacia afuera)
		_anadir_triangulo_roca_lowpoly(st_roca, u0, u1, pk_curr, rng_roca)
		col_caras.append(u0); col_caras.append(u1); col_caras.append(pk_curr)

		# Si el siguiente segmento conecta a un pico distinto, cerrar la brecha con cara de puente
		# y sellar la hendidura central directamente para garantizar una malla hermética sin aristas abiertas
		if idx_curr != idx_next:
			_anadir_triangulo_roca_lowpoly(st_roca, u1, pk_next, pk_curr, rng_roca)
			col_caras.append(u1); col_caras.append(pk_next); col_caras.append(pk_curr)

			_anadir_triangulo_roca_lowpoly(st_roca, pk_curr, pk_next, c_mid, rng_roca, 0.78)
			col_caras.append(pk_curr); col_caras.append(pk_next); col_caras.append(c_mid)

	# ==========================================================================
	# ROCAS SATÉLITE FLOTANTES (Fragmentos suspendidos bajo la isla)
	# ==========================================================================
	if generar_rocas_satelite and cantidad_rocas_satelite > 0:
		var dim_min = minf(ancho, largo)
		for s in range(cantidad_rocas_satelite):
			var ang_sat = (float(s) / float(cantidad_rocas_satelite)) * TAU + rng_roca.randf_range(-0.35, 0.35)
			var pico_ref = picos[s % picos.size()]

			# Tamaño escalado y proporcional al tamaño de la isla (evita rocas gigantes desproporcionadas)
			var tam_sat = clampf(dim_min * rng_roca.randf_range(0.045, 0.075), 0.18, 0.60)

			var dist_sat: float
			var y_sat: float

			if s % 2 == 0:
				# Flotando suspendida en el aire debajo del pico inferior (abismo, 100% fuera de la malla)
				y_sat = pico_ref.y - rng_roca.randf_range(0.50 + tam_sat, maxf(profundidad_roca * 0.28, 1.2) + tam_sat)
				dist_sat = rng_roca.randf_range(0.15, maxf(dim_min * 0.08, 0.55))
			else:
				# Flotando suspendida en el aire en el perímetro exterior con holgura segura
				var t_h: float = rng_roca.randf_range(0.35, 0.75)
				y_sat = -t_h * profundidad_roca
				var r_perim_sat: float = _estimar_radio_en_angulo(ang_sat, perimetro_pts)
				var radio_cuerpo_aprox: float = r_perim_sat * lerpf(0.85, 0.30, t_h)
				dist_sat = radio_cuerpo_aprox + tam_sat + rng_roca.randf_range(0.9, 1.8)

			var centro_sat = Vector3(
				pico_ref.x + cos(ang_sat) * dist_sat,
				y_sat,
				pico_ref.z + sin(ang_sat) * dist_sat
			)
			_generar_roca_satelite_mesh(st_roca, rng_roca, centro_sat, tam_sat, s)

	# 4. Finalizar mallas con materiales asignados y suavizado automático por secciones (Auto Smooth)
	if suavizado_automatico_roca and not _tris_roca_buffer.is_empty():
		_procesar_suavizado_automatico_roca(st_roca)
	st_roca.index()
	var mat_roca = material_roca if material_roca != null else (MAT_ROCA_DEFAULT if (generar_pasto and pasto_distancia) else MAT_ROCA_PURA)
	st_roca.set_material(mat_roca)

	mesh = st_roca.commit()

	_mesh_instance.mesh = mesh
	_actualizar_materiales()
	
	# Asegurar AABB amplio para evitar culling de cámara en cualquier ángulo
	var bbox_mesh = mesh.get_aabb()
	_mesh_instance.custom_aabb = bbox_mesh.grow(4.0)

	# 5. Generar colisión sólida e impenetrable
	_col_caras_cache = col_caras
	if not _esculpiendo_activo:
		_actualizar_colision(col_caras)
	if puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE:
		_adaptar_ojos_a_geometria()

	# 6. Sincronizar área de colapso o material espiritual si corresponde
	if tipo_comportamiento == TipoComportamiento.COLAPSO:
		_asegurar_area_colapso()
	elif tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
		_asegurar_material_espiritual()

	# 7. Generar decoración procedural si está habilitada
	if not _esculpiendo_activo:
		_actualizar_decoracion(rng_decoracion, perimetro_pts, perimetro_radios)

	_limpiar_trazos_rapidos()

	if usar_cache_runtime and not firma_bytes.is_empty():
		if _runtime_geom_cache.size() >= 64:
			_runtime_geom_cache.clear()
		var cached_shape: ConcavePolygonShape3D = (_collision_shape.shape as ConcavePolygonShape3D) if (_collision_shape != null and _collision_shape.shape is ConcavePolygonShape3D) else null
		_runtime_geom_cache[firma_hash] = {
			"bytes": firma_bytes,
			"mesh": mesh,
			"custom_aabb": _mesh_instance.custom_aabb,
			"perimetro_pts": perimetro_pts,
			"perimetro_radios": perimetro_radios,
			"vertice_centro": vertice_centro,
			"anillos_sup": anillos_sup_pts,
			"col_caras": col_caras,
			"col_shape": cached_shape
		}

	# 8. Sincronizar y adaptar generadores de pasto sobre esta isla (solo en editor al editar)
	if Engine.is_editor_hint() and not _en_ready_inicial:
		if _ultimo_trazo_radio > 0.0 and _ultimo_trazo_pos.x != INF:
			_notificar_generadores_pasto(_ultimo_trazo_pos, _ultimo_trazo_radio)
			_ultimo_trazo_radio = -1.0
			_ultimo_trazo_pos = Vector2.INF
		else:
			_necesita_notificar_pasto_completo = false
			_notificar_generadores_pasto()


func _actualizar_materiales() -> void:
	if _mesh_instance == null or _mesh_instance.mesh == null:
		return
	
	# Solo adquiere el material espiritual azul cuando está efectivamente poseído
	if (puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE) and esta_poseido:
		_mesh_instance.set_surface_override_material(0, MAT_ISLA_ESPECTRAL_POSEIDA)
		if _mesh_instance.mesh.get_surface_count() > 1:
			_mesh_instance.set_surface_override_material(1, MAT_ISLA_ESPECTRAL_POSEIDA)
		_mesh_instance.material_override = MAT_ISLA_ESPECTRAL_POSEIDA
		return
	
	if _mesh_instance.material_override == MAT_ISLA_ESPECTRAL_POSEIDA:
		_mesh_instance.material_override = null
	if _mesh_instance.get_surface_override_material(0) == MAT_ISLA_ESPECTRAL_POSEIDA:
		_ultimo_estado_fantasma_mat = -1

	if tipo_comportamiento == TipoComportamiento.ESPIRITUAL:
		_asegurar_material_espiritual()
		_mesh_instance.set_surface_override_material(0, _mat_espiritual_instancia)
		if _mesh_instance.mesh.get_surface_count() > 1:
			_mesh_instance.set_surface_override_material(1, _mat_espiritual_instancia)
		return

	var es_fant := _detectar_es_fantasma()
	var estado_actual := 1 if es_fant else 0
	_ultimo_estado_fantasma_mat = estado_actual

	var mat_roca: Material
	var mat_pasto: Material

	if es_fant:
		if not generar_pasto:
			mat_roca = MAT_ROCA_FANTASMA_PURA if (material_roca_fantasma == null or material_roca_fantasma == MAT_ROCA_FANTASMA_DEFAULT) else material_roca_fantasma
		elif material_roca_fantasma != null:
			mat_roca = material_roca_fantasma
		else:
			mat_roca = MAT_ROCA_FANTASMA_DEFAULT if pasto_distancia else MAT_ROCA_FANTASMA_PURA
		mat_pasto = material_hierba_fantasma if material_hierba_fantasma != null else MAT_HIERBA_FANTASMA_DEFAULT
	else:
		if not generar_pasto:
			mat_roca = MAT_ROCA_PURA if (material_roca == null or material_roca == MAT_ROCA_DEFAULT) else material_roca
		elif material_roca != null:
			mat_roca = material_roca
		else:
			mat_roca = MAT_ROCA_DEFAULT if pasto_distancia else MAT_ROCA_PURA
		mat_pasto = material_hierba if material_hierba != null else MAT_HIERBA_DEFAULT

	if _mesh_instance.mesh.get_surface_count() == 1:
		if _mesh_instance.get_surface_override_material(0) != mat_roca:
			_mesh_instance.set_surface_override_material(0, mat_roca)
	else:
		if generar_pasto:
			if _mesh_instance.get_surface_override_material(0) != mat_pasto:
				_mesh_instance.set_surface_override_material(0, mat_pasto)
			if _mesh_instance.get_surface_override_material(1) != mat_roca:
				_mesh_instance.set_surface_override_material(1, mat_roca)
		else:
			if _mesh_instance.get_surface_override_material(0) != mat_roca:
				_mesh_instance.set_surface_override_material(0, mat_roca)
			if _mesh_instance.mesh.get_surface_count() > 1 and _mesh_instance.get_surface_override_material(1) != null:
				_mesh_instance.set_surface_override_material(1, null)
				_mesh_instance.set_surface_override_material(1, null)


func _actualizar_colision(caras: PackedVector3Array) -> void:
	if _collision_shape == null:
		return
	if caras.size() >= 3:
		var trimesh_shape = ConcavePolygonShape3D.new()
		trimesh_shape.backface_collision = true
		trimesh_shape.set_faces(caras)
		_collision_shape.shape = trimesh_shape
		_collision_shape.disabled = false
	else:
		_collision_shape.shape = null


## Añade un triángulo low-poly plano con su propia normal calculada y color por vértice puro
func _anadir_triangulo_lowpoly(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal = (b - a).cross(c - a).normalized()
	if normal.length_squared() < 0.0001:
		return

	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(Vector2(a.x * 0.1, a.z * 0.1))
	st.set_uv2(Vector2.ZERO)
	st.add_vertex(a)

	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(Vector2(c.x * 0.1, c.z * 0.1))
	st.set_uv2(Vector2.ZERO)
	st.add_vertex(c)

	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(Vector2(b.x * 0.1, b.z * 0.1))
	st.set_uv2(Vector2.ZERO)
	st.add_vertex(b)


## Añade un triángulo de pasto low-poly calculando e inyectando en UV2 (x = tierra, y = roca) para Height Blend
func _anadir_triangulo_pasto_lowpoly(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal = (b - a).cross(c - a).normalized()
	if normal.length_squared() < 0.0001:
		return

	var peso_a = _evaluar_peso_camino(Vector2(a.x, a.z))
	var peso_b = _evaluar_peso_camino(Vector2(b.x, b.z))
	var peso_c = _evaluar_peso_camino(Vector2(c.x, c.z))

	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(Vector2(peso_a.z, peso_a.w))
	st.set_uv2(Vector2(peso_a.x, peso_a.y))
	st.add_vertex(a)

	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(Vector2(peso_c.z, peso_c.w))
	st.set_uv2(Vector2(peso_c.x, peso_c.y))
	st.add_vertex(c)

	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(Vector2(peso_b.z, peso_b.w))
	st.set_uv2(Vector2(peso_b.x, peso_b.y))
	st.add_vertex(b)


## Añade un cuadrilátero dividido en dos triángulos con facetas planas hacia afuera
func _anadir_quad_lowpoly(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3, color: Color, diagonal_alt: bool = false) -> void:
	if diagonal_alt:
		_anadir_triangulo_lowpoly(st, v0, v1, v2, color)
		_anadir_triangulo_lowpoly(st, v0, v2, v3, color)
	else:
		_anadir_triangulo_lowpoly(st, v0, v1, v3, color)
		_anadir_triangulo_lowpoly(st, v1, v2, v3, color)


## Genera una pequeña roca satélite low-poly cerrada (poliedro irregular sin aristas afiladas artificiales)
func _generar_roca_satelite_mesh(st: SurfaceTool, rng: RandomNumberGenerator, centro: Vector3, radio: float, sat_idx: int = 0) -> void:
	var v_top = centro + Vector3((rng.randf() - 0.5) * radio * 0.35, radio * rng.randf_range(0.85, 1.25), (rng.randf() - 0.5) * radio * 0.35)
	var v_bot = centro + Vector3((rng.randf() - 0.5) * radio * 0.35, -radio * rng.randf_range(0.90, 1.30), (rng.randf() - 0.5) * radio * 0.35)
	
	var num_pts = 5
	var r_up: Array[Vector3] = []
	var r_down: Array[Vector3] = []
	
	var offset_ang = rng.randf_range(0.0, TAU)
	for i in range(num_pts):
		var frac = float(i) / float(num_pts)
		var ang_up = frac * TAU + offset_ang + rng.randf_range(-0.18, 0.18)
		var ang_down = (frac + 0.5 / float(num_pts)) * TAU + offset_ang + rng.randf_range(-0.18, 0.18)
		
		var rad_up = radio * rng.randf_range(0.70, 1.15)
		var y_up = centro.y + radio * rng.randf_range(0.12, 0.38)
		r_up.append(Vector3(centro.x + cos(ang_up) * rad_up, y_up, centro.z + sin(ang_up) * rad_up))
		
		var rad_down = radio * rng.randf_range(0.65, 1.10)
		var y_down = centro.y - radio * rng.randf_range(0.12, 0.38)
		r_down.append(Vector3(centro.x + cos(ang_down) * rad_down, y_down, centro.z + sin(ang_down) * rad_down))
		
	# Tapa superior
	for i in range(num_pts):
		var next_i = (i + 1) % num_pts
		_anadir_triangulo_roca_lowpoly(st, v_top, r_up[next_i], r_up[i], rng, 0.98, true, centro, sat_idx)
		
	# Cinturón lateral facetado (rompe el ecuador y elimina la arista horizontal continua)
	for i in range(num_pts):
		var next_i = (i + 1) % num_pts
		var u0 = r_up[i]
		var u1 = r_up[next_i]
		var d0 = r_down[i]
		var d1 = r_down[next_i]
		
		# Triángulo superior del antiprisma (apuntando hacia abajo)
		_anadir_triangulo_roca_lowpoly(st, u0, u1, d0, rng, 0.92, true, centro, sat_idx)
		# Triángulo inferior del antiprisma (apuntando hacia arriba)
		_anadir_triangulo_roca_lowpoly(st, d0, u1, d1, rng, 0.88, true, centro, sat_idx)
			
	# Tapa inferior
	for i in range(num_pts):
		var next_i = (i + 1) % num_pts
		_anadir_triangulo_roca_lowpoly(st, v_bot, r_down[i], r_down[next_i], rng, 0.82, true, centro, sat_idx)


## Devuelve la distancia vertical (en metros) por debajo del borde superior del acantilado en (x, z) + 1.0 (offset > 0 para distinguir de mallas sin UV)
func _obtener_profundidad_borde_acantilado(pos: Vector3) -> float:
	var n_pts: int = _perimetro_pts_cache.size()
	if n_pts == 0:
		return 1.0 + maxf(-pos.y, 0.0)
	var ang: float = fposmod(atan2(pos.z / maxf(largo, 0.01), pos.x / maxf(ancho, 0.01)), TAU)
	var f_idx: float = (ang / TAU) * float(n_pts)
	var idx_base: int = int(floorf(f_idx))
	var i0: int = idx_base % n_pts
	var i1: int = (i0 + 1) % n_pts
	var frac: float = f_idx - float(idx_base)
	var rim_y: float = lerpf(_perimetro_pts_cache[i0].y, _perimetro_pts_cache[i1].y, frac)
	return 1.0 + maxf(rim_y - pos.y, 0.0)


## Añade un triángulo facetado a la malla de roca calculando su sombreado low-poly
## (o almacenándolo en el buffer de secciones cuando suavizado_automatico_roca está activo)
func _anadir_triangulo_roca_lowpoly(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, rng: RandomNumberGenerator, factor_extra: float = 1.0, es_satelite: bool = false, centro_sat: Vector3 = Vector3.ZERO, sat_idx: int = 0, es_superficie: bool = false) -> void:
	var normal = (b - a).cross(c - a).normalized()
	if normal.length_squared() < 0.0001:
		return

	# Consumir siempre la muestra del RNG para mantener determinismo exacto en toda la isla
	var jitter_tri = (rng.randf() - 0.5) * 0.28

	if suavizado_automatico_roca:
		_tris_roca_buffer.append([a, b, c, normal, factor_extra, jitter_tri, es_satelite, centro_sat, sat_idx, es_superficie])
		return

	# 1. Gradiente de profundidad vertical (la roca es más oscura y profunda en la base/puntas)
	var y_mid = (a.y + b.y + c.y) / 3.0
	var t_prof = clampf(-y_mid / maxf(profundidad_roca, 0.1), 0.0, 1.0)
	var f_prof = lerpf(1.05, 0.68, pow(t_prof, 0.85))

	# 2. Oclusión ambiental hemisférica y contraste de dirección según la normal
	var f_hemi = clampf(0.86 + normal.y * 0.22 + normal.x * 0.08 - normal.z * 0.06, 0.62, 1.18)

	# 3. Variación low-poly facetada nítida por triángulo (contraste visible entre facetas adyacentes)
	var mult = f_prof * f_hemi * (1.0 + jitter_tri) * factor_extra

	# 4. Modulación tonal cálida (terracota / caramelo idéntico a StandardMaterial3D_floor_vivo)
	var n_sats: float = maxf(float(cantidad_rocas_satelite - 1), 1.0)
	var fase_sat: float = 0.05 + 0.35 * (float(sat_idx) / n_sats)
	var col = Color(
		clampf(COLOR_ROCA_BASE.r * mult, 0.18, 0.78),
		clampf(COLOR_ROCA_BASE.g * mult * (0.96 if mult < 0.85 else 1.02), 0.14, 0.65),
		clampf(COLOR_ROCA_BASE.b * mult * (0.90 if mult < 0.85 else 1.04), 0.09, 0.55),
		fase_sat if es_satelite else (1.0 if es_superficie else 0.55)
	)

	st.set_color(col)
	st.set_normal(normal)
	if es_satelite:
		st.set_uv(Vector2(a.y - centro_sat.y, 0.0))
		st.set_uv2(Vector2(a.x - centro_sat.x, a.z - centro_sat.z))
	elif es_superficie:
		var peso_a = _evaluar_peso_camino(Vector2(a.x, a.z))
		st.set_uv(Vector2(peso_a.z, peso_a.w))
		st.set_uv2(Vector2(peso_a.x, peso_a.y))
	else:
		st.set_uv(Vector2(_obtener_profundidad_borde_acantilado(a), 0.0))
		st.set_uv2(Vector2.ZERO)
	st.add_vertex(a)

	st.set_color(col)
	st.set_normal(normal)
	if es_satelite:
		st.set_uv(Vector2(c.y - centro_sat.y, 0.0))
		st.set_uv2(Vector2(c.x - centro_sat.x, c.z - centro_sat.z))
	elif es_superficie:
		var peso_c = _evaluar_peso_camino(Vector2(c.x, c.z))
		st.set_uv(Vector2(peso_c.z, peso_c.w))
		st.set_uv2(Vector2(peso_c.x, peso_c.y))
	else:
		st.set_uv(Vector2(_obtener_profundidad_borde_acantilado(c), 0.0))
		st.set_uv2(Vector2.ZERO)
	st.add_vertex(c)

	st.set_color(col)
	st.set_normal(normal)
	if es_satelite:
		st.set_uv(Vector2(b.y - centro_sat.y, 0.0))
		st.set_uv2(Vector2(b.x - centro_sat.x, b.z - centro_sat.z))
	elif es_superficie:
		var peso_b = _evaluar_peso_camino(Vector2(b.x, b.z))
		st.set_uv(Vector2(peso_b.z, peso_b.w))
		st.set_uv2(Vector2(peso_b.x, peso_b.y))
	else:
		st.set_uv(Vector2(_obtener_profundidad_borde_acantilado(b), 0.0))
		st.set_uv2(Vector2.ZERO)
	st.add_vertex(b)


## Procesa el buffer de triángulos de roca aplicando suavizado automático por secciones
## (equivalente a Shade Auto Smooth / Smooth by Angle de Blender):
## - Agrupa triángulos adyacentes cuyo ángulo diedro sea menor o igual a angulo_suavizado_roca
##   en secciones continuas sin costuras internas.
## - Conserva aristas duras (split normals) entre secciones distintas para mantener la forma rocosa.
## - Interpola normales ponderadas por ángulo dentro de cada sección con un sutil acolchado
##   volumétrico 3D para dar volumen suave sin perder la estructura facetada de roca.
func _procesar_suavizado_automatico_roca(st: SurfaceTool) -> void:
	var num_tris := _tris_roca_buffer.size()
	if num_tris == 0:
		return

	var cos_umbral := cos(deg_to_rad(angulo_suavizado_roca))
	var cos_umbral_roca := cos(deg_to_rad(minf(angulo_suavizado_roca, 22.0)))
	var max_par_rad := deg_to_rad(minf(angulo_suavizado_roca * 1.03, 56.0))
	var cos_max_par := cos(max_par_rad)
	var k_smooth := clampf(intensidad_suavizado_roca, 0.0, 1.0)

	# 1. Soldar vértices por posición espacial cuantizada (precisión de 1 mm)
	var pos_to_vid := {}
	var vert_pos: Array[Vector3] = []

	var tri_v0 := PackedInt32Array()
	var tri_v1 := PackedInt32Array()
	var tri_v2 := PackedInt32Array()
	tri_v0.resize(num_tris)
	tri_v1.resize(num_tris)
	tri_v2.resize(num_tris)

	var tri_normals := PackedVector3Array()
	tri_normals.resize(num_tris)
	var tri_areas := PackedFloat32Array()
	tri_areas.resize(num_tris)
	var tri_factors := PackedFloat32Array()
	tri_factors.resize(num_tris)
	var tri_es_tapa := PackedByteArray()
	tri_es_tapa.resize(num_tris)
	var tri_es_superficie := PackedByteArray()
	tri_es_superficie.resize(num_tris)
	var tri_es_satelite := PackedByteArray()
	tri_es_satelite.resize(num_tris)
	var tri_centros_sat := PackedVector3Array()
	tri_centros_sat.resize(num_tris)
	var tri_ids_sat := PackedInt32Array()
	tri_ids_sat.resize(num_tris)

	var edge_to_tris := {}

	for t in range(num_tris):
		var item: Array = _tris_roca_buffer[t]
		var item_len := item.size()
		var a: Vector3 = item[0]
		var b: Vector3 = item[1]
		var c: Vector3 = item[2]
		var n: Vector3 = item[3]
		var f_extra: float = item[4]
		var es_sat: bool = item[6] if item_len > 6 else false
		var centro_sat: Vector3 = item[7] if item_len > 7 else Vector3.ZERO
		var sat_idx: int = item[8] if item_len > 8 else 0
		var es_sup: bool = item[9] if item_len > 9 else false

		var ka := Vector3i(roundi(a.x * 1000.0), roundi(a.y * 1000.0), roundi(a.z * 1000.0))
		var va: int
		if pos_to_vid.has(ka):
			va = pos_to_vid[ka]
		else:
			va = vert_pos.size()
			pos_to_vid[ka] = va
			vert_pos.append(a)

		var kb := Vector3i(roundi(b.x * 1000.0), roundi(b.y * 1000.0), roundi(b.z * 1000.0))
		var vb: int
		if pos_to_vid.has(kb):
			vb = pos_to_vid[kb]
		else:
			vb = vert_pos.size()
			pos_to_vid[kb] = vb
			vert_pos.append(b)

		var kc := Vector3i(roundi(c.x * 1000.0), roundi(c.y * 1000.0), roundi(c.z * 1000.0))
		var vc: int
		if pos_to_vid.has(kc):
			vc = pos_to_vid[kc]
		else:
			vc = vert_pos.size()
			pos_to_vid[kc] = vc
			vert_pos.append(c)

		tri_v0[t] = va
		tri_v1[t] = vb
		tri_v2[t] = vc

		var area := maxf((b - a).cross(c - a).length() * 0.5, 0.0001)
		var y_mid := (a.y + b.y + c.y) / 3.0
		var es_tapa := (n.y > 0.82) and (y_mid > altura_superficie - 0.45)

		tri_normals[t] = n
		tri_areas[t] = area
		tri_factors[t] = f_extra
		tri_es_tapa[t] = 1 if es_tapa else 0
		tri_es_superficie[t] = 1 if es_sup else 0
		tri_es_satelite[t] = 1 if es_sat else 0
		tri_centros_sat[t] = centro_sat
		tri_ids_sat[t] = sat_idx if es_sat else -1

		var ek0: int = (va << 20) | vb if va < vb else (vb << 20) | va
		if edge_to_tris.has(ek0):
			(edge_to_tris[ek0] as Array).append(t)
		else:
			edge_to_tris[ek0] = [t]

		var ek1: int = (vb << 20) | vc if vb < vc else (vc << 20) | vb
		if edge_to_tris.has(ek1):
			(edge_to_tris[ek1] as Array).append(t)
		else:
			edge_to_tris[ek1] = [t]

		var ek2: int = (vc << 20) | va if vc < va else (va << 20) | vc
		if edge_to_tris.has(ek2):
			(edge_to_tris[ek2] as Array).append(t)
		else:
			edge_to_tris[ek2] = [t]

	# 1.5. Regularizar pliegues en Z (triángulos invertidos en Y por stagger_y entre anillos inferiores)
	var geo_normals := tri_normals.duplicate()
	var reg_normals := tri_normals.duplicate()
	var y_umbral_pliegue := altura_superficie - 0.38
	for t in range(num_tris):
		if tri_es_tapa[t] != 0 or tri_normals[t].y <= -0.05:
			continue
		var va := tri_v0[t]
		var vb := tri_v1[t]
		var vc := tri_v2[t]
		var y_tri := (vert_pos[va].y + vert_pos[vb].y + vert_pos[vc].y) / 3.0
		if y_tri > y_umbral_pliegue:
			continue
		var down_cnt := 0
		var down_sum := Vector3.ZERO
		for e in range(3):
			var v1: int = va if e == 0 else (vb if e == 1 else vc)
			var v2: int = vb if e == 0 else (vc if e == 1 else va)
			var e_key: int = (v1 << 20) | v2 if v1 < v2 else (v2 << 20) | v1
			for t_nb in edge_to_tris[e_key]:
				if t_nb != t and tri_es_tapa[t_nb] == 0 and tri_normals[t_nb].y < -0.20:
					down_cnt += 1
					down_sum += tri_normals[t_nb] * tri_areas[t_nb]
		if down_cnt >= 2 and down_sum.length_squared() > 0.0001:
			var cand_reg := (tri_normals[t] * 0.10 + down_sum.normalized() * 0.90).normalized()
			if cand_reg.dot(geo_normals[t]) >= 0.25:
				reg_normals[t] = cand_reg
	tri_normals = reg_normals

	# 2. Clasificar aristas entre triángulos adyacentes y agrupar por Complete-Linkage
	var smooth_edges: Array = []
	var sharp_adj: Array = []
	sharp_adj.resize(num_tris)

	for e_key in edge_to_tris:
		var t_list: Array = edge_to_tris[e_key]
		var n_list := t_list.size()
		for i in range(n_list):
			var t0: int = t_list[i]
			for j in range(i + 1, n_list):
				var t1: int = t_list[j]
				if tri_es_tapa[t0] != tri_es_tapa[t1] or tri_es_superficie[t0] != tri_es_superficie[t1] or tri_ids_sat[t0] != tri_ids_sat[t1]:
					if sharp_adj[t0] == null:
						sharp_adj[t0] = [t1]
					else:
						(sharp_adj[t0] as Array).append(t1)
					if sharp_adj[t1] == null:
						sharp_adj[t1] = [t0]
					else:
						(sharp_adj[t1] as Array).append(t0)
					continue
				var dot_n := tri_normals[t0].dot(tri_normals[t1])
				var es_corte_roca := (tri_es_superficie[t0] == 0 or tri_es_superficie[t1] == 0) or (tri_normals[t0].y < 0.65 or tri_normals[t1].y < 0.65)
				var umbral_arista := cos_umbral_roca if es_corte_roca else cos_umbral
				if dot_n >= umbral_arista:
					smooth_edges.append([dot_n, t0, t1])
				else:
					if sharp_adj[t0] == null:
						sharp_adj[t0] = [t1]
					else:
						(sharp_adj[t0] as Array).append(t1)
					if sharp_adj[t1] == null:
						sharp_adj[t1] = [t0]
					else:
						(sharp_adj[t1] as Array).append(t0)

	smooth_edges.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] > b[0]
	)

	var parent := PackedInt32Array()
	parent.resize(num_tris)
	var sec_members: Array = []
	sec_members.resize(num_tris)
	var sec_sharp_members: Array = []
	sec_sharp_members.resize(num_tris)
	var sec_norm_sum := PackedVector3Array()
	sec_norm_sum.resize(num_tris)
	var cone_axis := PackedVector3Array()
	cone_axis.resize(num_tris)
	var cone_ang := PackedFloat32Array()
	cone_ang.resize(num_tris)

	for t in range(num_tris):
		parent[t] = t
		sec_members[t] = [t]
		if sharp_adj[t] != null:
			sec_sharp_members[t] = [t]
		var n_t := tri_normals[t]
		sec_norm_sum[t] = n_t * tri_areas[t]
		cone_axis[t] = n_t
		cone_ang[t] = 0.0

	for edge in smooth_edges:
		var r0: int = edge[1]
		while parent[r0] != r0:
			parent[r0] = parent[parent[r0]]
			r0 = parent[r0]
		var r1: int = edge[2]
		while parent[r1] != r1:
			parent[r1] = parent[parent[r1]]
			r1 = parent[r1]
		if r0 == r1:
			continue

		# Verificar aristas duras solo entre miembros con aristas duras
		var compatible := true
		var sm0 = sec_sharp_members[r0]
		var sm1 = sec_sharp_members[r1]
		if sm0 != null and sm1 != null:
			var sm0_arr: Array = sm0
			var sm1_arr: Array = sm1
			var check_arr: Array
			var target_r: int
			if sm0_arr.size() <= sm1_arr.size():
				check_arr = sm0_arr
				target_r = r1
			else:
				check_arr = sm1_arr
				target_r = r0
			for m_s in check_arr:
				var nb_sharps: Array = sharp_adj[m_s]
				for nb in nb_sharps:
					var rn: int = nb
					while parent[rn] != rn:
						parent[rn] = parent[parent[rn]]
						rn = parent[rn]
					if rn == target_r:
						compatible = false
						break
				if not compatible:
					break
		if not compatible:
			continue

		# Filtro por cono envolvente de normales (acotación esférica exacta)
		var ax0 := cone_axis[r0]
		var ax1 := cone_axis[r1]
		var ang0 := cone_ang[r0]
		var ang1 := cone_ang[r1]
		var ang_ax := acos(clampf(ax0.dot(ax1), -1.0, 1.0))

		if ang_ax + ang0 + ang1 >= max_par_rad - 0.0001:
			if ang_ax - ang0 - ang1 > max_par_rad + 0.0001:
				continue
			var mem0_chk: Array = sec_members[r0]
			var mem1_chk: Array = sec_members[r1]
			for m0 in mem0_chk:
				var n0 := tri_normals[m0]
				for m1 in mem1_chk:
					if n0.dot(tri_normals[m1]) < cos_max_par:
						compatible = false
						break
				if not compatible:
					break
			if not compatible:
				continue

		var mem0: Array = sec_members[r0]
		var mem1: Array = sec_members[r1]
		if mem0.size() < mem1.size():
			var tmp := r0
			r0 = r1
			r1 = tmp
			mem0 = sec_members[r0]
			mem1 = sec_members[r1]
			var tmp_ax := ax0
			ax0 = ax1
			ax1 = tmp_ax
			var tmp_ang := ang0
			ang0 = ang1
			ang1 = tmp_ang

		parent[r1] = r0
		sec_norm_sum[r0] += sec_norm_sum[r1]
		mem0.append_array(mem1)
		sec_members[r1] = []

		if sec_sharp_members[r1] != null:
			if sec_sharp_members[r0] == null:
				sec_sharp_members[r0] = sec_sharp_members[r1]
			else:
				(sec_sharp_members[r0] as Array).append_array(sec_sharp_members[r1] as Array)
			sec_sharp_members[r1] = null

		var new_ax := ax0 + ax1
		if new_ax.length_squared() < 0.000001:
			cone_ang[r0] = PI
		else:
			new_ax = new_ax.normalized()
			var da0 := acos(clampf(new_ax.dot(ax0), -1.0, 1.0))
			var da1 := acos(clampf(new_ax.dot(ax1), -1.0, 1.0))
			cone_axis[r0] = new_ax
			cone_ang[r0] = maxf(da0 + ang0, da1 + ang1) + 0.000001

	# 3. Absorber triángulos huérfanos aislados
	var tri_sec := PackedInt32Array()
	tri_sec.resize(num_tris)
	for t in range(num_tris):
		var r := t
		while parent[r] != r:
			parent[r] = parent[parent[r]]
			r = parent[r]
		tri_sec[t] = r

	var cos_orphan_min := cos(deg_to_rad(minf(angulo_suavizado_roca + 24.0, 78.0)))
	var cos_orphan_roca := cos(deg_to_rad(minf(angulo_suavizado_roca, 32.0)))
	for t in range(num_tris):
		var r_curr := tri_sec[t]
		while parent[r_curr] != r_curr:
			r_curr = parent[r_curr]
		if (sec_members[r_curr] as Array).size() != 1:
			continue
		var best_sec := -1
		var va := tri_v0[t]
		var vb := tri_v1[t]
		var vc := tri_v2[t]
		var t_tapa := tri_es_tapa[t]
		var t_sup := tri_es_superficie[t]
		var t_sat := tri_ids_sat[t]
		var n_t := tri_normals[t]
		var best_dot := cos_orphan_roca if (t_sup == 0 or n_t.y < 0.65) else cos_orphan_min
		for e in range(3):
			var v1: int = va if e == 0 else (vb if e == 1 else vc)
			var v2: int = vb if e == 0 else (vc if e == 1 else va)
			var e_key: int = (v1 << 20) | v2 if v1 < v2 else (v2 << 20) | v1
			for t_nb in edge_to_tris[e_key]:
				if t_nb == t or tri_es_tapa[t_nb] != t_tapa or tri_es_superficie[t_nb] != t_sup or tri_ids_sat[t_nb] != t_sat:
					continue
				var r_nb := tri_sec[t_nb]
				while parent[r_nb] != r_nb:
					r_nb = parent[r_nb]
				var n_nb_sec := sec_norm_sum[r_nb].normalized()
				var d_nb := n_t.dot(n_nb_sec)
				if d_nb > best_dot:
					best_dot = d_nb
					best_sec = r_nb
		if best_sec != -1 and best_sec != r_curr:
			parent[r_curr] = best_sec
			sec_norm_sum[best_sec] += sec_norm_sum[r_curr]
			(sec_members[best_sec] as Array).append(t)
			sec_members[r_curr] = []
			tri_sec[t] = best_sec

	# 4. Calcular propiedades geométricas de cada sección
	var sec_mean_normal := PackedVector3Array()
	sec_mean_normal.resize(num_tris)
	var sec_centroid := PackedVector3Array()
	sec_centroid.resize(num_tris)
	var sec_radius := PackedFloat32Array()
	sec_radius.resize(num_tris)
	var sec_factor := PackedFloat32Array()
	sec_factor.resize(num_tris)

	for t in range(num_tris):
		var r := tri_sec[t]
		while parent[r] != r:
			parent[r] = parent[parent[r]]
			r = parent[r]
		tri_sec[t] = r

	for r in range(num_tris):
		var mem: Array = sec_members[r]
		if mem.is_empty():
			continue
		var n_mean := sec_norm_sum[r].normalized()
		if n_mean.length_squared() < 0.0001:
			n_mean = tri_normals[mem[0]]
		sec_mean_normal[r] = n_mean

		var c_sum := Vector3.ZERO
		var a_sum := 0.0
		var f_sum := 0.0
		for tm in mem:
			var area_m := tri_areas[tm]
			var c_tri := (vert_pos[tri_v0[tm]] + vert_pos[tri_v1[tm]] + vert_pos[tri_v2[tm]]) / 3.0
			c_sum += c_tri * area_m
			a_sum += area_m
			f_sum += tri_factors[tm] * area_m
		var inv_a := 1.0 / maxf(a_sum, 0.0001)
		var c_sec := c_sum * inv_a
		sec_centroid[r] = c_sec
		sec_factor[r] = f_sum * inv_a

		var r_max_sq := 0.25 * 0.25
		for tm in mem:
			var d0 := vert_pos[tri_v0[tm]].distance_squared_to(c_sec)
			if d0 > r_max_sq: r_max_sq = d0
			var d1 := vert_pos[tri_v1[tm]].distance_squared_to(c_sec)
			if d1 > r_max_sq: r_max_sq = d1
			var d2 := vert_pos[tri_v2[tm]].distance_squared_to(c_sec)
			if d2 > r_max_sq: r_max_sq = d2
		sec_radius[r] = sqrt(r_max_sq)

	# 4.5. Calcular normales de vértice ponderadas por ángulo interior de esquina
	var sv_angle_norm := {}
	var sv_neighbors := {}
	for t in range(num_tris):
		var sec_id := tri_sec[t]
		var va := tri_v0[t]
		var vb := tri_v1[t]
		var vc := tri_v2[t]
		var n_t := tri_normals[t]
		var p0 := vert_pos[va]
		var p1 := vert_pos[vb]
		var p2 := vert_pos[vc]
		var e01 := (p1 - p0).normalized()
		var e02 := (p2 - p0).normalized()
		var e12 := (p2 - p1).normalized()
		var w0 := maxf(acos(clampf(e01.dot(e02), -1.0, 1.0)), 0.05)
		var w1 := maxf(acos(clampf((-e01).dot(e12), -1.0, 1.0)), 0.05)
		var w2 := maxf(acos(clampf((-e02).dot(-e12), -1.0, 1.0)), 0.05)

		var sv0: int = (sec_id << 20) | va
		var sv1: int = (sec_id << 20) | vb
		var sv2: int = (sec_id << 20) | vc

		if sv_angle_norm.has(sv0):
			sv_angle_norm[sv0] += n_t * w0
		else:
			sv_angle_norm[sv0] = n_t * w0
			sv_neighbors[sv0] = []
		if sv_angle_norm.has(sv1):
			sv_angle_norm[sv1] += n_t * w1
		else:
			sv_angle_norm[sv1] = n_t * w1
			sv_neighbors[sv1] = []
		if sv_angle_norm.has(sv2):
			sv_angle_norm[sv2] += n_t * w2
		else:
			sv_angle_norm[sv2] = n_t * w2
			sv_neighbors[sv2] = []

		var nb0: Array = sv_neighbors[sv0]
		var nb1: Array = sv_neighbors[sv1]
		var nb2: Array = sv_neighbors[sv2]
		if not nb0.has(sv1): nb0.append(sv1)
		if not nb1.has(sv0): nb1.append(sv0)
		if not nb1.has(sv2): nb1.append(sv2)
		if not nb2.has(sv1): nb2.append(sv1)
		if not nb2.has(sv0): nb2.append(sv0)
		if not nb0.has(sv2): nb0.append(sv2)

	for sv_key in sv_angle_norm.keys():
		var n_a: Vector3 = (sv_angle_norm[sv_key] as Vector3).normalized()
		if n_a.length_squared() < 0.0001:
			n_a = sec_mean_normal[sv_key >> 20]
		sv_angle_norm[sv_key] = n_a

	# Suavizado Laplaciano ligero dentro de cada sección
	var sv_smooth_norm := {}
	for sv_key in sv_angle_norm.keys():
		var n_center: Vector3 = sv_angle_norm[sv_key]
		var nbs: Array = sv_neighbors[sv_key]
		var n_nb_cnt := nbs.size()
		if n_nb_cnt > 0:
			var n_nb_sum := Vector3.ZERO
			for nb_key in nbs:
				n_nb_sum += sv_angle_norm[nb_key] as Vector3
			sv_smooth_norm[sv_key] = (n_center * 0.68 + (n_nb_sum / float(n_nb_cnt)) * 0.32).normalized()
		else:
			sv_smooth_norm[sv_key] = n_center

	# 5. Evaluar normales y sombreado volumétrico por cada par (sec_id, vid)
	var cache_sec_vert := {}
	var cache_vert_peso_camino := {}
	var cache_vert_prof_borde := {}
	var prof_max := maxf(profundidad_roca, 0.1)
	var base_piedra := Color(0.312, 0.358, 0.735, 1.0)
	var base_roca := COLOR_ROCA_BASE.lerp(base_piedra, 0.94 * k_smooth)
	var dir_luz_vol := Vector3(0.38, 0.62, 0.68).normalized()
	var dir_rim := Vector3(-0.78, 0.36, 0.51).normalized()
	var n_sats: float = maxf(float(cantidad_rocas_satelite - 1), 1.0)

	for t in range(num_tris):
		var sec_id := tri_sec[t]
		var va := tri_v0[t]
		var vb := tri_v1[t]
		var vc := tri_v2[t]
		var n_sec := sec_mean_normal[sec_id]
		var c_sec := sec_centroid[sec_id]
		var r_sec := sec_radius[sec_id]
		var f_sec := sec_factor[sec_id]
		var geo_n := geo_normals[t]
		var is_sat := tri_es_satelite[t] != 0
		var is_sup := tri_es_superficie[t] != 0
		var c_sat := tri_centros_sat[t]
		var sat_id := tri_ids_sat[t]

		for k_ord in range(3):
			var vid: int = va if k_ord == 0 else (vc if k_ord == 1 else vb)
			var sv_key: int = (sec_id << 20) | vid
			var sv_data: Array
			if cache_sec_vert.has(sv_key):
				sv_data = cache_sec_vert[sv_key]
			else:
				var v_p := vert_pos[vid]
				var n_angle: Vector3 = sv_smooth_norm[sv_key]

				var rel_p := (v_p - c_sec) / r_sec
				var n_vol := (n_sec * 0.20 + Vector3(rel_p.x * 0.08, rel_p.y * 0.12, rel_p.z * 0.08) * k_smooth)
				var n_final := (n_angle * 0.82 + n_vol * 0.18).normalized()
				if n_final.length_squared() < 0.0001:
					n_final = n_angle

				var y_eval := lerpf(c_sec.y, v_p.y, 0.48)
				var t_prof := clampf(-y_eval / prof_max, 0.0, 1.0)
				var f_prof := lerpf(0.95, 0.64, pow(t_prof, 0.85))
				var dot_sec := n_sec.dot(dir_luz_vol)
				var dn_sec := n_angle - n_sec
				var dot_intra := dn_sec.dot(dir_rim) * 0.62 + rel_p.dot(dir_rim) * 0.14
				var ang_n: float = atan2(n_sec.z, n_sec.x)
				var fill_360: float = sin(ang_n * 2.0 + 0.65) * 0.16 + cos(ang_n * 3.0 - 0.4) * 0.09
				var f_hemi := clampf(0.84 + dot_sec * 0.18 + n_sec.y * 0.10 + fill_360 + dot_intra * k_smooth, 0.58, 1.16)

				var f_dosel := 1.0
				var b_sun_comp := 1.0
				if n_sec.x * 0.56 + n_sec.z * 0.83 > 0.72 and n_sec.y > -0.55:
					b_sun_comp = 0.86
				if y_eval < -0.35 and n_final.y > 0.0:
					var t_d := clampf((-y_eval - 0.35) / 0.65, 0.0, 1.0) * clampf(n_final.y / 0.65, 0.0, 1.0)
					f_dosel = lerpf(1.0, 0.48, t_d)
					b_sun_comp = lerpf(b_sun_comp, 0.74, t_d)

				var peso_sombra: float = clampf(-dot_sec, 0.0, 1.0)
				var amp_jitter: float = lerpf(0.15, 0.24, peso_sombra)
				var jitter_sec: float = (_hash_2d(sec_id, semilla & 0xffff, 919) - 0.5) * amp_jitter if (not is_sup and not is_sat) else 0.0
				var tinte_b: float = 1.0 + (_hash_2d(sec_id, semilla & 0xffff, 1301) - 0.5) * 0.10 * peso_sombra if (not is_sup and not is_sat) else 1.0
				b_sun_comp *= tinte_b
				var mult := f_prof * f_hemi * f_dosel * f_sec * (1.0 + jitter_sec)
				var fase_sat: float = 0.05 + 0.35 * (float(sat_id) / n_sats)

				var col_v := Color(
					clampf(base_roca.r * mult, 0.12, 0.92),
					clampf(base_roca.g * mult, 0.13, 0.92),
					clampf(base_roca.b * mult * b_sun_comp, 0.15, 0.96),
					fase_sat if is_sat else 1.0
				)

				sv_data = [n_final, col_v, is_sat, c_sat]
				cache_sec_vert[sv_key] = sv_data

			var p_vert := vert_pos[vid]
			var n_emit: Vector3 = sv_data[0]
			if n_emit.dot(geo_n) < 0.35:
				n_emit = (n_emit * 0.25 + geo_n * 0.75).normalized()
				if n_emit.dot(geo_n) < 0.20:
					n_emit = geo_n

			var col_emit := sv_data[1] as Color
			if not sv_data[2]:
				col_emit.a = 1.0 if is_sup else 0.55
			st.set_color(col_emit)
			st.set_normal(n_emit)
			if sv_data[2]:
				var c_sat_vert: Vector3 = sv_data[3]
				st.set_uv(Vector2(p_vert.y - c_sat_vert.y, 0.0))
				st.set_uv2(Vector2(p_vert.x - c_sat_vert.x, p_vert.z - c_sat_vert.z))
			elif is_sup:
				var peso_p: Vector4
				if cache_vert_peso_camino.has(vid):
					peso_p = cache_vert_peso_camino[vid]
				else:
					peso_p = _evaluar_peso_camino(Vector2(p_vert.x, p_vert.z))
					cache_vert_peso_camino[vid] = peso_p
				st.set_uv(Vector2(peso_p.z, peso_p.w))
				st.set_uv2(Vector2(peso_p.x, peso_p.y))
			else:
				var prof_b: float
				if cache_vert_prof_borde.has(vid):
					prof_b = cache_vert_prof_borde[vid]
				else:
					prof_b = _obtener_profundidad_borde_acantilado(p_vert)
					cache_vert_prof_borde[vid] = prof_b
				st.set_uv(Vector2(prof_b, 0.0))
				st.set_uv2(Vector2.ZERO)
			st.add_vertex(p_vert)




## ==============================================================================
## SISTEMA DE CÁLCULO DE RELIEVE, MONTAÑAS Y ESCULPIDO
## ==============================================================================

## ==============================================================================
## FUNCIONES DE RUIDO PROCEDURAL 2D Y MÁSCARAS DETERMINISTAS
## ==============================================================================

func _hash_2d(ix: int, iz: int, seed_val: int) -> float:
	var h: int = (ix * 374761393 + iz * 668265263 + seed_val * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 16)) & 0x7fffffff
	return float(h) / 2147483647.0


func _ruido_valor_2d(p: Vector2, seed_val: int) -> float:
	var ix: int = int(floorf(p.x))
	var iz: int = int(floorf(p.y))
	var fx: float = p.x - float(ix)
	var fz: float = p.y - float(iz)
	# Interpolación quíntica C2-continua para evitar artefactos en las derivadas
	var ux: float = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
	var uz: float = fz * fz * fz * (fz * (fz * 6.0 - 15.0) + 10.0)

	var v00: float = _hash_2d(ix, iz, seed_val)
	var v10: float = _hash_2d(ix + 1, iz, seed_val)
	var v01: float = _hash_2d(ix, iz + 1, seed_val)
	var v11: float = _hash_2d(ix + 1, iz + 1, seed_val)

	var nx0: float = lerpf(v00, v10, ux)
	var nx1: float = lerpf(v01, v11, ux)
	return lerpf(nx0, nx1, uz) * 2.0 - 1.0


func _fbm_2d(p: Vector2, octavas: int, seed_val: int, lacunaridad: float = 2.05, ganancia: float = 0.5) -> float:
	var suma: float = 0.0
	var amplitud: float = 1.0
	var norma: float = 0.0
	var pos: Vector2 = p
	for oct in range(octavas):
		suma += _ruido_valor_2d(pos, seed_val + oct * 1013) * amplitud
		norma += amplitud
		amplitud *= ganancia
		# Rotación 2D (0.8, -0.6; 0.6, 0.8) para eliminar alineaciones con ejes
		pos = Vector2(pos.x * 0.8 - pos.y * 0.6, pos.x * 0.6 + pos.y * 0.8) * lacunaridad
	return suma / maxf(norma, 0.0001)


func _ridged_fbm_2d(p: Vector2, octavas: int, seed_val: int) -> float:
	var suma: float = 0.0
	var amplitud: float = 0.5
	var peso: float = 1.0
	var norma: float = 0.0
	var pos: Vector2 = p
	for oct in range(octavas):
		var n: float = _ruido_valor_2d(pos, seed_val + oct * 1597)
		var cresta: float = 1.0 - absf(n)
		cresta = cresta * cresta * peso
		peso = clampf(cresta * 2.0, 0.0, 1.0)
		suma += cresta * amplitud
		norma += amplitud
		amplitud *= 0.5
		pos = Vector2(pos.x * 0.8 - pos.y * 0.6, pos.x * 0.6 + pos.y * 0.8) * 2.1
	return clampf(suma / maxf(norma, 0.0001), 0.0, 1.0)


func _smooth_max(a: float, b: float, k: float) -> float:
	if k <= 0.0001:
		return maxf(a, b)
	var h: float = clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(a, b, h) + k * h * (1.0 - h)


func _calcular_mascara_borde_isla(pos_xz: Vector2) -> float:
	var r_elipse: float = Vector2(
		pos_xz.x / maxf(ancho * 0.5, 0.5),
		pos_xz.y / maxf(largo * 0.5, 0.5)
	).length()
	return 1.0 - smoothstep(0.76, 1.02, r_elipse)


## Calcula la altura del terreno (Y local) en una coordenada horizontal (X, Z).
func calcular_altura_en(pos_xz: Vector2) -> float:
	return _calcular_altura_superficie_interna(pos_xz)


## Calcula la normal aproximada de la superficie en una coordenada horizontal (X, Z).
func calcular_normal_superficie_en(pos_xz: Vector2) -> Vector3:
	var eps = 0.35
	var h_x1 = calcular_altura_en(pos_xz + Vector2(eps, 0.0))
	var h_x0 = calcular_altura_en(pos_xz - Vector2(eps, 0.0))
	var h_z1 = calcular_altura_en(pos_xz + Vector2(0.0, eps))
	var h_z0 = calcular_altura_en(pos_xz - Vector2(0.0, eps))
	var dx = (h_x1 - h_x0) / (2.0 * eps)
	var dz = (h_z1 - h_z0) / (2.0 * eps)
	return Vector3(-dx, 1.0, -dz).normalized()


## Función interna determinista de cálculo de altura total
func _calcular_altura_superficie_interna(pos_xz: Vector2) -> float:
	var y: float = altura_superficie

	# 1. Ondulación orgánica multiescala con ruido FBM 2D atenuado cerca del borde
	if variacion_superficie > 0.0001:
		var escala_base: float = 2.4 / maxf(maxf(ancho, largo), 4.0)
		var n_suave: float = _fbm_2d(pos_xz * escala_base, 3, semilla + 11)
		var n_detalle: float = _fbm_2d(pos_xz * escala_base * 2.35, 2, semilla + 29) * 0.35
		var mask_borde: float = lerpf(0.30, 1.0, _calcular_mascara_borde_isla(pos_xz))
		y += (n_suave + n_detalle) * (variacion_superficie * 0.65 * mask_borde)

	# 2. Montículos y Relieve Suave
	var h_relieve = 0.0
	if habilitar_monticulos:
		h_relieve += _evaluar_monticulos_superficie(pos_xz)

	# 3. Mesetas y Terrazas de Superficie
	if habilitar_mesetas_superficie:
		h_relieve += _evaluar_mesetas_superficie(pos_xz)

	# 4. Montañas y Relieve Procedural
	if habilitar_montanas:
		h_relieve += _evaluar_relieve_procedural(pos_xz)

	y += h_relieve

	# 5. Deformaciones manuales esculpidas con pincel
	if not deformaciones_escultura.is_empty():
		y += _evaluar_deformaciones_escultura(pos_xz, h_relieve)

	return y


## Genera y cachea cúpulas elípticas suaves distribuidas con Mitchell's Best-Candidate (blue noise)
func _asegurar_cache_monticulos() -> void:
	var clave := [semilla, ancho, largo, altura_monticulos, escala_monticulos, irregularidad_monticulos]
	if _monticulos_cache_clave == clave and _monticulos_pos.size() > 0:
		return

	_monticulos_cache_clave = clave
	_monticulos_pos.clear()
	_monticulos_rad.clear()
	_monticulos_rot_cs.clear()
	_monticulos_alt.clear()

	var rx: float = ancho * 0.5
	var rz: float = largo * 0.5
	var dim_min: float = minf(ancho, largo)
	var area_elipse: float = PI * rx * rz
	var radio_base: float = clampf(dim_min * 0.36, 2.8, 9.0) * maxf(escala_monticulos, 0.3)
	var area_domo: float = PI * radio_base * radio_base
	var cantidad: int = clampi(int(roundf((area_elipse / maxf(area_domo, 1.0)) * 1.55)), 3, 18)

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla + 619

	for i in range(cantidad):
		var mejor_pos := Vector2.ZERO
		var mejor_dist_sq: float = -1.0
		var num_candidatos: int = 1 if i == 0 else 16

		for _c in range(num_candidatos):
			var u: float = sqrt(rng.randf()) * 0.78
			var ang: float = rng.randf() * TAU
			var cand := Vector2(cos(ang) * rx * u, sin(ang) * rz * u)

			if i == 0:
				mejor_pos = cand
				break

			var min_d2: float = INF
			for j in range(_monticulos_pos.size()):
				var d2: float = cand.distance_squared_to(_monticulos_pos[j])
				if d2 < min_d2:
					min_d2 = d2

			if min_d2 > mejor_dist_sq:
				mejor_dist_sq = min_d2
				mejor_pos = cand

		var factor_r: float = rng.randf_range(0.80, 1.25)
		var elong: float = rng.randf_range(1.0, 1.0 + 0.45 * irregularidad_monticulos)
		var rad_a: float = radio_base * factor_r * elong
		var rad_b: float = radio_base * factor_r / sqrt(elong)
		var rot: float = rng.randf() * TAU

		var h_base: float = rng.randf_range(0.72, 1.02) if i < maxi(2, cantidad / 2) else rng.randf_range(0.36, 0.72)
		var h_final: float = lerpf(0.85, h_base, clampf(0.35 + irregularidad_monticulos * 0.65, 0.0, 1.0)) * altura_monticulos

		_monticulos_pos.append(mejor_pos)
		_monticulos_rad.append(Vector2(rad_a, rad_b))
		_monticulos_rot_cs.append(Vector2(cos(rot), sin(rot)))
		_monticulos_alt.append(h_final)


## Evalúa montículos suaves tipo cúpula (perfil CUPULA_SUAVE (1-t²)²) fusionados con _smooth_max
func _evaluar_monticulos_superficie(pos_xz: Vector2) -> float:
	_asegurar_cache_monticulos()

	var h_total: float = 0.0
	var k_blend: float = maxf(altura_monticulos * 0.35, 0.12)
	var n_monticulos: int = _monticulos_pos.size()

	for i in range(n_monticulos):
		var d: Vector2 = pos_xz - _monticulos_pos[i]
		var cs: Vector2 = _monticulos_rot_cs[i]
		var rad: Vector2 = _monticulos_rad[i]
		var lx: float = (d.x * cs.x + d.y * cs.y) / rad.x
		var lz: float = (-d.x * cs.y + d.y * cs.x) / rad.y
		var t2: float = lx * lx + lz * lz
		if t2 >= 1.0:
			continue

		var w: float = 1.0 - t2
		var dome_h: float = _monticulos_alt[i] * (w * w)
		if h_total <= 0.0001:
			h_total = dome_h
		else:
			h_total = _smooth_max(h_total, dome_h, k_blend)

	var mask_borde: float = lerpf(1.0 - suavizado_borde_monticulos, 1.0, _calcular_mascara_borde_isla(pos_xz))
	return h_total * mask_borde


## Evalúa la elevación escalonada según el estilo de meseta configurado
func _evaluar_mesetas_superficie(pos_xz: Vector2) -> float:
	var r_actual = pos_xz.length()
	var r_max = maxf(ancho, largo) * 0.5
	var t_radio = clampf(r_actual / maxf(r_max, 0.1), 0.0, 1.0)
	var ang = atan2(pos_xz.y, pos_xz.x)
	var esc = maxf(escala_mesetas, 0.2)

	var v_norm = 0.0

	match estilo_mesetas_superficie:
		EstiloMeseta.TERRAZAS_CONCENTRICAS:
			# Anillos concéntricos que escalonan hacia el centro con erosión orgánica 2D
			var jitter_ring: float = _fbm_2d(pos_xz * (2.6 / maxf(r_max, 1.0)), 2, semilla + 311) * 0.14
			v_norm = clampf(1.0 - t_radio + jitter_ring, 0.0, 1.0)

		EstiloMeseta.ESCALONADO_DIRECCIONAL:
			# Gradas escalonadas en una dirección angular (repisas y terrazas de ladera)
			var rad_dir: float = deg_to_rad(angulo_mesetas)
			var dir := Vector2(cos(rad_dir), sin(rad_dir))
			var proj_eje: float = (pos_xz.x * dir.x + pos_xz.y * dir.y) / (r_max * 0.95 / esc)
			var jitter_dir: float = _fbm_2d(pos_xz * (2.2 / maxf(r_max, 1.0)), 2, semilla + 317) * 0.12
			v_norm = clampf((proj_eje + 1.0) * 0.5 + jitter_dir, 0.0, 1.0)

		EstiloMeseta.PLATAFORMAS_ORGANICAS:
			# Plataformas y bloques a diferentes alturas distribuidas por la isla
			var esc_plat: float = 1.65 * esc / maxf(r_max, 1.0)
			var n_plat: float = _fbm_2d(pos_xz * esc_plat, 3, semilla + 331)
			v_norm = clampf(n_plat * 0.65 + 0.5, 0.0, 1.0)

		EstiloMeseta.MESETA_CENTRAL_ELEVADA:
			# Meseta prominente en el centro rodeada de terrazas perimetrales
			var jitter_mesa: float = _fbm_2d(pos_xz * (2.4 / maxf(r_max, 1.0)), 2, semilla + 347) * 0.16
			var t_mesa: float = clampf((t_radio - 0.40 + jitter_mesa) / 0.60, 0.0, 1.0)
			v_norm = clampf(1.0 - t_mesa, 0.0, 1.0)

	var num_niv = maxi(cantidad_niveles_meseta, 2)
	# Mapear v_norm (0.0..1.0) a los niveles discretos de terraza
	var escalon_idx = v_norm * float(num_niv - 1)
	var n_fl = floor(escalon_idx)
	var frac = escalon_idx - n_fl

	# Control de nitidez del escalón (ancho de la rampa vs meseta plana)
	var ancho_rampa = clampf(1.0 - nitidez_escalon_mesetas * 0.88, 0.05, 1.0)
	var ramp = smoothstep(1.0 - ancho_rampa, 1.0, frac)

	var nivel_final = (n_fl + ramp) / float(num_niv - 1)
	return nivel_final * altura_desnivel_mesetas


func _evaluar_perfil_montana(pos_rel: Vector2, r_eff: float, estilo: EstiloMontana, sub_seed: int) -> float:
	var inv_r: float = 1.0 / maxf(r_eff, 0.5)
	var p_norm: Vector2 = pos_rel * inv_r

	# Deformación de dominio (domain warping) 2D suave para siluetas orgánicas sin agujas
	var warp_amp: float = 0.08 + rugosidad_montana * 0.12
	var warp := Vector2(
		_fbm_2d(p_norm * 1.4 + Vector2(3.7, 1.9), 2, sub_seed + 17),
		_fbm_2d(p_norm * 1.4 + Vector2(-2.3, 5.1), 2, sub_seed + 31)
	) * warp_amp
	var p_warp: Vector2 = p_norm + warp
	var t: float = p_warp.length()
	if t >= 1.15 and estilo != EstiloMontana.CORDILLERA_CRESTA:
		return 0.0

	var t_clamp: float = clampf(t, 0.0, 1.0)
	var pie_suave: float = 1.0 - smoothstep(0.55, 1.0, t_clamp)
	var h_factor: float = 0.0

	match estilo:
		EstiloMontana.COLINA_SUAVE:
			var base_colina: float = pow(1.0 - t_clamp * t_clamp, 2.0) * pie_suave
			var ond_colina: float = _fbm_2d(p_warp * 1.6, 3, sub_seed + 53) * (0.10 + rugosidad_montana * 0.12)
			h_factor = maxf(0.0, base_colina * (1.0 + ond_colina))

		EstiloMontana.PICO_ROCOSO:
			var hombros_anchos: float = pow(1.0 - t_clamp * t_clamp, 1.35)
			var pico_alpino: float = pow(1.0 - t_clamp, 1.10)
			var perfil_alpino: float = lerpf(hombros_anchos, pico_alpino, 0.45) * (0.45 + 0.55 * pie_suave)
			var crestas: float = _ridged_fbm_2d(p_warp * 1.45, 2, sub_seed + 71)
			var detalle_laderas: float = _fbm_2d(p_warp * 1.8, 2, sub_seed + 89) * 0.08 * rugosidad_montana
			var peso_cresta: float = (1.0 - t_clamp * 0.70) * (0.20 + rugosidad_montana * 0.30)
			h_factor = clampf(perfil_alpino * (0.84 + crestas * peso_cresta + detalle_laderas), 0.0, 1.18)

		EstiloMontana.MESETA_TERRAZA:
			var ondulacion_cima: float = _fbm_2d(p_warp * 1.5, 2, sub_seed + 103) * (0.06 + rugosidad_montana * 0.07)
			if t_clamp < 0.42:
				h_factor = 1.0 + ondulacion_cima * (1.0 - t_clamp * 0.5)
			else:
				var t_caida: float = (t_clamp - 0.42) / 0.58
				var erosion_ladera: float = _ridged_fbm_2d(p_warp * 1.7, 2, sub_seed + 113) * 0.12 * (0.3 + rugosidad_montana)
				h_factor = maxf(0.0, (1.0 - smoothstep(0.0, 1.0, t_caida)) * (1.0 + erosion_ladera + ondulacion_cima * 0.4))

		EstiloMontana.CORDILLERA_CRESTA:
			# Orientar la cordillera según el eje largo natural de la isla + variación determinista
			var ang_base: float = (PI * 0.5) if largo >= ancho else 0.0
			var ang_rot: float = ang_base + _hash_2d(sub_seed, 19, semilla) * 0.70 - 0.35
			var ca: float = cos(-ang_rot)
			var sa: float = sin(-ang_rot)
			var p_rot := Vector2(
				p_warp.x * ca - p_warp.y * sa,
				p_warp.x * sa + p_warp.y * ca
			)
			# Espina serpenteante orgánica con laderas suaves
			var desvio_espina: float = sin(p_rot.x * 2.1 + float(sub_seed % 37)) * 0.12 + _fbm_2d(Vector2(p_rot.x * 1.5, 1.3), 2, sub_seed + 131) * 0.14
			var t_eje: float = clampf(absf(p_rot.y - desvio_espina) / 0.58, 0.0, 1.0)
			var t_long: float = clampf(absf(p_rot.x) / 1.12, 0.0, 1.0)
			var envolvente_long: float = 1.0 - smoothstep(0.18, 1.0, t_long)
			var cresta_cord: float = _ridged_fbm_2d(p_rot * 1.65, 2, sub_seed + 149)
			var perfil_trans: float = (1.0 - smoothstep(0.0, 1.0, t_eje)) * pow(1.0 - t_eje, 0.75)
			h_factor = clampf(perfil_trans * envolvente_long * (0.82 + cresta_cord * (0.20 + rugosidad_montana * 0.32)), 0.0, 1.20)

		EstiloMontana.CRATER_VALLE:
			var ang_crater: float = atan2(p_warp.y, p_warp.x)
			var ang_brecha: float = _hash_2d(sub_seed, 43, semilla) * TAU
			var diff_brecha: float = absf(wrapf(ang_crater - ang_brecha, -PI, PI))
			var factor_brecha: float = 1.0 - 0.42 * exp(-(diff_brecha * diff_brecha) / 0.32)
			var var_borde: float = (0.88 + 0.24 * _fbm_2d(Vector2(cos(ang_crater), sin(ang_crater)) * 1.5, 2, sub_seed + 167)) * factor_brecha
			if t_clamp < 0.36:
				var t_cuenca: float = t_clamp / 0.36
				h_factor = lerpf(-0.40, 0.0, t_cuenca * t_cuenca)
			elif t_clamp < 0.66:
				var t_subida: float = (t_clamp - 0.36) / 0.30
				h_factor = lerpf(0.0, var_borde, smoothstep(0.0, 1.0, t_subida))
			else:
				var t_bajada: float = (t_clamp - 0.66) / 0.34
				h_factor = lerpf(var_borde, 0.0, smoothstep(0.0, 1.0, t_bajada))

	return h_factor


func _evaluar_relieve_procedural(pos_xz: Vector2) -> float:
	var centro_mtn := Vector2(posicion_montana.x * ancho * 0.38, posicion_montana.y * largo * 0.38)
	var r_eff: float = maxf(radio_montana, maxf(0.8, altura_montana * 0.72))

	var delta_h: float = _evaluar_perfil_montana(pos_xz - centro_mtn, r_eff, estilo_montana, semilla + 503) * altura_montana

	# Picos secundarios deterministas con collados suaves (_smooth_max)
	if cantidad_picos_montana >= 2:
		var k_collado: float = maxf(altura_montana * 0.18, 0.15)
		for pk_i in range(1, cantidad_picos_montana):
			var sub_seed: int = semilla + pk_i * 9973
			var jitter_ang: float = sin(float(sub_seed) * 1.3) * 0.45
			var ang_sub: float = (float(pk_i) / float(cantidad_picos_montana)) * TAU + jitter_ang
			var dist_sub: float = r_eff * (0.46 + absf(cos(float(sub_seed) * 2.1)) * 0.30)
			var centro_sub: Vector2 = centro_mtn + Vector2(cos(ang_sub), sin(ang_sub)) * dist_sub
			var r_sub: float = r_eff * (0.46 + absf(sin(float(sub_seed) * 3.7)) * 0.24)
			var h_sub_factor: float = 0.52 + absf(cos(float(sub_seed) * 4.9)) * 0.28
			var h_sub: float = _evaluar_perfil_montana(pos_xz - centro_sub, r_sub, estilo_montana, sub_seed) * (altura_montana * h_sub_factor)
			if delta_h >= 0.0 and h_sub >= 0.0:
				delta_h = _smooth_max(delta_h, h_sub, k_collado)
			else:
				delta_h = maxf(delta_h, h_sub)

	# Escalonamiento geológico en repisas transitables suaves después de combinar picos
	if escalonamiento_terrazas and niveles_terraza >= 2 and delta_h > 0.1:
		var h_paso: float = altura_montana / float(niveles_terraza)
		var jitter_estrato: float = _fbm_2d(pos_xz * (1.3 / r_eff), 2, semilla + 811) * (0.08 + rugosidad_montana * 0.10)
		var n: float = delta_h / h_paso + jitter_estrato
		var n_fl: float = floorf(n)
		var frac: float = n - n_fl
		var ramp: float = smoothstep(0.42, 1.0, frac)
		var h_terrazado: float = maxf(0.0, (n_fl + ramp - jitter_estrato) * h_paso)
		delta_h = lerpf(delta_h, h_terrazado, 0.55)

	# Atenuación suave cerca del borde de la isla para evitar cortes bruscos en el acantilado
	var mask_borde: float = lerpf(0.12, 1.0, _calcular_mascara_borde_isla(pos_xz))
	return delta_h * mask_borde


func _construir_firma_geometria_bytes() -> PackedByteArray:
	var mat_id: String = material_roca.resource_path if (material_roca != null and not material_roca.resource_path.is_empty()) else (str(material_roca.get_instance_id()) if material_roca != null else "")
	return var_to_bytes([
		ancho, largo, profundidad_roca,
		irregularidad_contorno, segmentos_perimetro, anillos_roca, anillos_superficie, intensidad_variacion, semilla,
		cantidad_picos_rocosos, dispersion_picos, facetado_triangular_irregular, suavizado_automatico_roca, angulo_suavizado_roca, intensidad_suavizado_roca,
		generar_pasto, pasto_distancia, altura_superficie, variacion_superficie,
		habilitar_monticulos, altura_monticulos, escala_monticulos, irregularidad_monticulos, suavizado_borde_monticulos,
		habilitar_mesetas_superficie, estilo_mesetas_superficie, cantidad_niveles_meseta, altura_desnivel_mesetas, nitidez_escalon_mesetas, angulo_mesetas, escala_mesetas,
		generar_faldon_pasto, longitud_faldon_pasto, vuelo_faldon_pasto,
		habilitar_montanas, estilo_montana, altura_montana, radio_montana, posicion_montana, cantidad_picos_montana, escalonamiento_terrazas, niveles_terraza, rugosidad_montana, roca_en_pendientes, angulo_corte_roca,
		generar_rocas_satelite, cantidad_rocas_satelite,
		mat_id,
		deformaciones_escultura,
		trazos_pintura_caminos
	])


func _compilar_trazos_rapidos() -> void:
	var n_esc: int = deformaciones_escultura.size()
	if n_esc > 0:
		_esc_pos.resize(n_esc)
		_esc_r.resize(n_esc)
		_esc_r2.resize(n_esc)
		_esc_fuerza.resize(n_esc)
		_esc_modo.resize(n_esc)
		_esc_forma.resize(n_esc)
		_esc_limitar.resize(n_esc)
		var min_x: float = INF
		var max_x: float = -INF
		var min_z: float = INF
		var max_z: float = -INF
		for i in range(n_esc):
			var d: Dictionary = deformaciones_escultura[i]
			var pos_c: Vector2 = d.get("pos", Vector2.ZERO)
			var r: float = float(d.get("radio", 3.0))
			var modo: int = int(d.get("modo", 0))
			_esc_pos[i] = pos_c
			_esc_r[i] = r
			_esc_r2[i] = r * r
			_esc_fuerza[i] = float(d.get("fuerza", 1.0))
			_esc_modo[i] = modo
			_esc_forma[i] = int(d.get("forma", 0))
			_esc_limitar[i] = 1 if (bool(d.get("limitar_a_cero", false)) or (modo == 4)) else 0
			min_x = minf(min_x, pos_c.x - r)
			max_x = maxf(max_x, pos_c.x + r)
			min_z = minf(min_z, pos_c.y - r)
			max_z = maxf(max_z, pos_c.y + r)
		_esc_min_x = min_x
		_esc_max_x = max_x
		_esc_min_z = min_z
		_esc_max_z = max_z
		_esc_fast_activo = true
	else:
		_esc_fast_activo = false

	_compilar_trazos_camino_rapidos()


func _compilar_trazos_camino_rapidos() -> void:
	var n_cam_raw: int = trazos_pintura_caminos.size()
	if n_cam_raw > 0:
		_cam_pos.resize(n_cam_raw)
		_cam_r.resize(n_cam_raw)
		_cam_inv_r2.resize(n_cam_raw)
		_cam_fuerza.resize(n_cam_raw)
		_cam_tipo.resize(n_cam_raw)
		_cam_borrar.resize(n_cam_raw)
		var min_cx: float = INF
		var max_cx: float = -INF
		var min_cz: float = INF
		var max_cz: float = -INF
		var count_cam: int = 0
		for i in range(n_cam_raw):
			var t: Dictionary = trazos_pintura_caminos[i]
			var r: float = float(t.get("radio", 2.0))
			if r <= 0.0001:
				continue
			var raw_pos = t.get("pos", Vector2.ZERO)
			var pos_c := Vector2.ZERO
			if raw_pos is Vector2:
				pos_c = raw_pos
			elif raw_pos is Dictionary:
				pos_c = Vector2(float(raw_pos.get("x", 0.0)), float(raw_pos.get("y", 0.0)))
			_cam_pos[count_cam] = pos_c
			_cam_r[count_cam] = r
			_cam_inv_r2[count_cam] = 1.0 / (r * r)
			_cam_fuerza[count_cam] = float(t.get("fuerza", 0.65))
			_cam_tipo[count_cam] = int(t.get("tipo", 0))
			_cam_borrar[count_cam] = 1 if bool(t.get("borrar", false)) else 0
			min_cx = minf(min_cx, pos_c.x - r)
			max_cx = maxf(max_cx, pos_c.x + r)
			min_cz = minf(min_cz, pos_c.y - r)
			max_cz = maxf(max_cz, pos_c.y + r)
			count_cam += 1
		if count_cam < n_cam_raw:
			_cam_pos.resize(count_cam)
			_cam_r.resize(count_cam)
			_cam_inv_r2.resize(count_cam)
			_cam_fuerza.resize(count_cam)
			_cam_tipo.resize(count_cam)
			_cam_borrar.resize(count_cam)
		_cam_min_x = min_cx
		_cam_max_x = max_cx
		_cam_min_z = min_cz
		_cam_max_z = max_cz
		_cam_fast_activo = true
	else:
		_cam_fast_activo = false


func _limpiar_trazos_rapidos() -> void:
	_esc_fast_activo = false
	_cam_fast_activo = false


func _evaluar_deformaciones_escultura(pos_xz: Vector2, h_relieve_base: float = 0.0) -> float:
	if _esc_fast_activo:
		if pos_xz.x <= _esc_min_x or pos_xz.x >= _esc_max_x or pos_xz.y <= _esc_min_z or pos_xz.y >= _esc_max_z:
			return 0.0
		var delta_total_fast := 0.0
		var n_esc := _esc_pos.size()
		for i in range(n_esc):
			var pos_c: Vector2 = _esc_pos[i]
			var r: float = _esc_r[i]
			var dx := pos_xz.x - pos_c.x
			if absf(dx) >= r:
				continue
			var dz := pos_xz.y - pos_c.y
			if absf(dz) >= r:
				continue
			var d2 := dx * dx + dz * dz
			if d2 >= _esc_r2[i]:
				continue

			var t := sqrt(d2) / r
			var falloff := 0.0
			match _esc_forma[i]:
				0:
					falloff = 1.0 - t
				1:
					falloff = 1.0 if t < 0.55 else (1.0 - (t - 0.55) / 0.45)
				2:
					falloff = (1.0 - t * t) * (1.0 - t * t)

			var paso := _esc_fuerza[i] * falloff
			var modo: int = _esc_modo[i]
			var limitar_a_cero: bool = (_esc_limitar[i] != 0)
			match modo:
				0:
					delta_total_fast += paso
				1:
					if limitar_a_cero:
						var target_delta := -h_relieve_base if (h_relieve_base > 0.0) else 0.0
						if delta_total_fast > target_delta:
							var blend := clampf(paso * 1.5, 0.0, 1.0)
							delta_total_fast = maxf(target_delta, lerpf(delta_total_fast, target_delta, blend))
					else:
						delta_total_fast -= paso
				2:
					delta_total_fast += paso * 0.5
				3:
					delta_total_fast = lerpf(delta_total_fast, 0.0, clampf(paso * 0.5, 0.0, 0.8))
				4:
					var target_delta4 := -h_relieve_base if (h_relieve_base > 0.0) else 0.0
					if delta_total_fast > target_delta4:
						var blend4 := clampf(paso * 1.5, 0.0, 1.0)
						delta_total_fast = maxf(target_delta4, lerpf(delta_total_fast, target_delta4, blend4))
		return delta_total_fast

	var delta_total = 0.0
	for d in deformaciones_escultura:
		var pos_c: Vector2 = d.get("pos", Vector2.ZERO)
		var r: float = d.get("radio", 3.0)
		var dx = pos_xz.x - pos_c.x
		if abs(dx) >= r:
			continue
		var dz = pos_xz.y - pos_c.y
		if abs(dz) >= r:
			continue
		var d2 = dx * dx + dz * dz
		if d2 >= r * r:
			continue

		var dist = sqrt(d2)
		var t = dist / r
		var falloff = 0.0
		var forma: int = d.get("forma", 0)

		match forma:
			0: # Cónica Low-Poly
				falloff = 1.0 - t
			1: # Meseta Plana
				falloff = 1.0 if t < 0.55 else (1.0 - (t - 0.55) / 0.45)
			2: # Cúpula Suave
				falloff = (1.0 - t * t) * (1.0 - t * t)

		var f: float = d.get("fuerza", 1.0)
		var paso = f * falloff
		var modo: int = d.get("modo", 0)
		var limitar_a_cero: bool = d.get("limitar_a_cero", false) or (modo == 4)

		match modo:
			0: # Elevar
				delta_total += paso
			1: # Hundir (extrusión hacia adentro del terreno)
				if limitar_a_cero:
					var target_delta = -h_relieve_base if (h_relieve_base > 0.0) else 0.0
					if delta_total > target_delta:
						var blend = clampf(paso * 1.5, 0.0, 1.0)
						delta_total = maxf(target_delta, lerpf(delta_total, target_delta, blend))
				else:
					delta_total -= paso
			2: # Aplanar / Terraza
				delta_total += paso * 0.5
			3: # Suavizar
				delta_total = lerpf(delta_total, 0.0, clampf(paso * 0.5, 0.0, 0.8))
			4: # Reducir a Base (vuelve a la superficie original suavemente sin crear hoyos, pozos ni bordes)
				var target_delta = -h_relieve_base if (h_relieve_base > 0.0) else 0.0
				if delta_total > target_delta:
					var blend = clampf(paso * 1.5, 0.0, 1.0)
					delta_total = maxf(target_delta, lerpf(delta_total, target_delta, blend))

	return delta_total


func aplicar_trazo_esculpido(pos_mundo: Vector3, radio: float, fuerza: float, modo: int, forma: int = 0, limitar_a_cero: bool = false) -> void:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	var pos_xz = Vector2(pos_local.x, pos_local.z)

	var nuevo_trazo = {
		"pos": pos_xz,
		"radio": maxf(radio, 0.3),
		"fuerza": fuerza,
		"modo": modo,
		"forma": forma,
		"limitar_a_cero": limitar_a_cero or (modo == 4)
	}
	deformaciones_escultura.append(nuevo_trazo)
	_ultimo_trazo_pos = pos_xz
	_ultimo_trazo_radio = maxf(radio, 0.3)
	_solicitar_regeneracion()


## Finaliza el trazo continuo del pincel, reconstruyendo la colisión física sin congelar el editor
func finalizar_arrastre_escultura() -> void:
	_esculpiendo_activo = false
	if not _col_caras_cache.is_empty():
		_actualizar_colision(_col_caras_cache)
	elif not _regeneracion_pendiente:
		_solicitar_regeneracion()


## Fuerza la regeneración completa de la geometría y sincroniza todo el pasto (utilizado en Deshacer/Rehacer)
func regenerar_completo_con_pasto() -> void:
	_necesita_notificar_pasto_completo = true
	regenerar()


func limpiar_esculpido() -> void:
	deformaciones_escultura.clear()
	_solicitar_regeneracion(true)


func deshacer_ultimo_trazo() -> void:
	if not deformaciones_escultura.is_empty():
		deformaciones_escultura.pop_back()
		_solicitar_regeneracion(true)


## ==============================================================================
## SISTEMA DE PINTURA DE CAMINOS Y SUPERFICIES (HEIGHT BLEND)
## ==============================================================================
func _evaluar_peso_camino(pos_xz: Vector2) -> Vector4:
	if _cam_fast_activo:
		var n_cam := _cam_pos.size()
		if n_cam == 0:
			return Vector4.ZERO
		if pos_xz.x <= _cam_min_x or pos_xz.x >= _cam_max_x or pos_xz.y <= _cam_min_z or pos_xz.y >= _cam_max_z:
			return Vector4.ZERO
		var ftc: float = 0.0
		var fto: float = 0.0
		var froca: float = 0.0
		var fpasto: float = 0.0
		for i in range(n_cam):
			var pos_c: Vector2 = _cam_pos[i]
			var r: float = _cam_r[i]
			var dx := pos_xz.x - pos_c.x
			if absf(dx) >= r:
				continue
			var dz := pos_xz.y - pos_c.y
			if absf(dz) >= r:
				continue
			var d2 := dx * dx + dz * dz
			if d2 >= r * r:
				continue
			var falloff := 1.0 - (d2 * _cam_inv_r2[i])
			falloff = falloff * falloff
			var f := _cam_fuerza[i]
			var tipo := _cam_tipo[i]
			if _cam_borrar[i] != 0 or tipo == 4:
				var factor_borrado := clampf(f * 2.5 * falloff, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - factor_borrado))
				fto = maxf(0.0, fto * (1.0 - factor_borrado))
				froca = maxf(0.0, froca * (1.0 - factor_borrado))
				fpasto = maxf(0.0, fpasto * (1.0 - factor_borrado))
			elif tipo == 0:
				var delta := f * falloff
				ftc = clampf(ftc + delta, 0.0, 1.0)
				fto = maxf(0.0, fto * (1.0 - delta))
				froca = maxf(0.0, froca * (1.0 - delta))
				fpasto = maxf(0.0, fpasto * (1.0 - delta))
			elif tipo == 1:
				var delta := f * falloff
				fto = clampf(fto + delta, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - delta))
				froca = maxf(0.0, froca * (1.0 - delta))
				fpasto = maxf(0.0, fpasto * (1.0 - delta))
			elif tipo == 2:
				var delta := f * falloff
				froca = clampf(froca + delta, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - delta))
				fto = maxf(0.0, fto * (1.0 - delta))
				fpasto = maxf(0.0, fpasto * (1.0 - delta))
			elif tipo == 3:
				var delta := f * falloff
				fpasto = clampf(fpasto + delta, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - delta))
				fto = maxf(0.0, fto * (1.0 - delta))
				froca = maxf(0.0, froca * (1.0 - delta))
		return Vector4(clampf(ftc, 0.0, 1.0), clampf(fto, 0.0, 1.0), clampf(froca, 0.0, 1.0), clampf(fpasto, 0.0, 1.0))

	if trazos_pintura_caminos.is_empty():
		return Vector4.ZERO
	var peso_tc: float = 0.0
	var peso_to: float = 0.0
	var peso_roca: float = 0.0
	var peso_pasto: float = 0.0
	for t in trazos_pintura_caminos:
		var raw_pos = t.get("pos", Vector2.ZERO)
		var pos_c: Vector2 = Vector2.ZERO
		if raw_pos is Vector2:
			pos_c = raw_pos
		elif raw_pos is Dictionary:
			pos_c = Vector2(float(raw_pos.get("x", 0.0)), float(raw_pos.get("y", 0.0)))
		var r: float = float(t.get("radio", 2.0))
		if r <= 0.0001:
			continue
		var dx = pos_xz.x - pos_c.x
		if abs(dx) >= r:
			continue
		var dz = pos_xz.y - pos_c.y
		if abs(dz) >= r:
			continue
		var d2 = dx * dx + dz * dz
		if d2 >= r * r:
			continue

		var dist = sqrt(d2)
		var norm_d = dist / r
		var falloff = (1.0 - norm_d * norm_d)
		falloff = falloff * falloff
		var f: float = float(t.get("fuerza", 0.65))
		var borrar: bool = bool(t.get("borrar", false))
		var tipo: int = int(t.get("tipo", 0))

		if borrar or tipo == 4:
			var factor_borrado: float = clampf(f * 2.5 * falloff, 0.0, 1.0)
			peso_tc = maxf(0.0, peso_tc * (1.0 - factor_borrado))
			peso_to = maxf(0.0, peso_to * (1.0 - factor_borrado))
			peso_roca = maxf(0.0, peso_roca * (1.0 - factor_borrado))
			peso_pasto = maxf(0.0, peso_pasto * (1.0 - factor_borrado))
		elif tipo == 0: # TIERRA CLARA
			var delta = f * falloff
			peso_tc = clampf(peso_tc + delta, 0.0, 1.0)
			peso_to = maxf(0.0, peso_to * (1.0 - delta))
			peso_roca = maxf(0.0, peso_roca * (1.0 - delta))
			peso_pasto = maxf(0.0, peso_pasto * (1.0 - delta))
		elif tipo == 1: # TIERRA OSCURA
			var delta = f * falloff
			peso_to = clampf(peso_to + delta, 0.0, 1.0)
			peso_tc = maxf(0.0, peso_tc * (1.0 - delta))
			peso_roca = maxf(0.0, peso_roca * (1.0 - delta))
			peso_pasto = maxf(0.0, peso_pasto * (1.0 - delta))
		elif tipo == 2: # ROCA BASE
			var delta = f * falloff
			peso_roca = clampf(peso_roca + delta, 0.0, 1.0)
			peso_tc = maxf(0.0, peso_tc * (1.0 - delta))
			peso_to = maxf(0.0, peso_to * (1.0 - delta))
			peso_pasto = maxf(0.0, peso_pasto * (1.0 - delta))
		elif tipo == 3: # PASTO (CESPED)
			var delta = f * falloff
			peso_pasto = clampf(peso_pasto + delta, 0.0, 1.0)
			peso_tc = maxf(0.0, peso_tc * (1.0 - delta))
			peso_to = maxf(0.0, peso_to * (1.0 - delta))
			peso_roca = maxf(0.0, peso_roca * (1.0 - delta))

	return Vector4(clampf(peso_tc, 0.0, 1.0), clampf(peso_to, 0.0, 1.0), clampf(peso_roca, 0.0, 1.0), clampf(peso_pasto, 0.0, 1.0))


## Consulta el peso del camino de tierra (máximo entre tierra clara y tierra oscura) (0.0 a 1.0) en una coordenada global
func calcular_peso_camino_en(pos_mundo: Vector3) -> float:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	var p = _evaluar_peso_camino(Vector2(pos_local.x, pos_local.z))
	return maxf(p.x, p.y)


## Consulta el peso de tierra clara (0.0 a 1.0) en una coordenada global
func calcular_peso_tierra_clara_en(pos_mundo: Vector3) -> float:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	return _evaluar_peso_camino(Vector2(pos_local.x, pos_local.z)).x


## Consulta el peso de tierra oscura (0.0 a 1.0) en una coordenada global
func calcular_peso_tierra_oscura_en(pos_mundo: Vector3) -> float:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	return _evaluar_peso_camino(Vector2(pos_local.x, pos_local.z)).y


## Consulta el peso de la roca base pintada (0.0 a 1.0) en una coordenada global
func calcular_peso_roca_en(pos_mundo: Vector3) -> float:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	return _evaluar_peso_camino(Vector2(pos_local.x, pos_local.z)).z


## Consulta el peso del pasto pintado (0.0 a 1.0) en una coordenada global
func calcular_peso_pasto_en(pos_mundo: Vector3) -> float:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	return _evaluar_peso_camino(Vector2(pos_local.x, pos_local.z)).w


## Consulta los cuatro pesos (x = tierra clara, y = tierra oscura, z = roca, w = pasto) en una coordenada global
func calcular_pesos_superficie_en(pos_mundo: Vector3) -> Vector4:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	return _evaluar_peso_camino(Vector2(pos_local.x, pos_local.z))


## Calcula el factor multiplicador de altura de pasto [altura_minima, 1.0] según cercanía a un camino pintado.
## Devuelve 1.0 si no hay caminos o está más allá de margen_exterior metros del borde del camino.
func calcular_factor_altura_cerca_camino(pos_mundo: Vector3, margen_exterior: float = 1.2, altura_minima: float = 0.25) -> float:
	if trazos_pintura_caminos.is_empty():
		return 1.0

	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	var pos_xz := Vector2(pos_local.x, pos_local.z)
	var min_h: float = clampf(altura_minima, 0.05, 1.0)

	var pesos: Vector4 = _evaluar_peso_camino(pos_xz)
	var peso_camino: float = maxf(pesos.x, pesos.y)
	var prox_peso: float = clampf(peso_camino / 0.35, 0.0, 1.0)
	if prox_peso >= 1.0:
		return min_h

	var prox_ext: float = 0.0
	if margen_exterior > 0.001:
		if _cam_fast_activo:
			var n_cam: int = _cam_pos.size()
			for i in range(n_cam):
				if _cam_borrar[i] != 0:
					continue
				var tipo: int = _cam_tipo[i]
				if tipo != 0 and tipo != 1:
					continue
				var r: float = _cam_r[i]
				if r <= 0.0001:
					continue
				var r_vis: float = r * 0.72
				var r_lim: float = r_vis + margen_exterior
				var pos_c: Vector2 = _cam_pos[i]
				var dx: float = pos_xz.x - pos_c.x
				if absf(dx) >= r_lim:
					continue
				var dz: float = pos_xz.y - pos_c.y
				if absf(dz) >= r_lim:
					continue
				var dist: float = sqrt(dx * dx + dz * dz)
				var dist_borde: float = maxf(0.0, dist - r_vis)
				if dist_borde < margen_exterior:
					var p_c: Vector4 = _evaluar_peso_camino(pos_c)
					if maxf(p_c.x, p_c.y) > 0.05:
						var t: float = 1.0 - (dist_borde / margen_exterior)
						if t > prox_ext:
							prox_ext = t
		else:
			for tr in trazos_pintura_caminos:
				if bool(tr.get("borrar", false)):
					continue
				var tipo: int = int(tr.get("tipo", 0))
				if tipo != 0 and tipo != 1:
					continue
				var r: float = float(tr.get("radio", 2.0))
				if r <= 0.0001:
					continue
				var raw_pos = tr.get("pos", Vector2.ZERO)
				var pos_c := Vector2.ZERO
				if raw_pos is Vector2:
					pos_c = raw_pos
				elif raw_pos is Dictionary:
					pos_c = Vector2(float(raw_pos.get("x", 0.0)), float(raw_pos.get("y", 0.0)))
				var r_vis: float = r * 0.72
				var r_lim: float = r_vis + margen_exterior
				var dx: float = pos_xz.x - pos_c.x
				if absf(dx) >= r_lim:
					continue
				var dz: float = pos_xz.y - pos_c.y
				if absf(dz) >= r_lim:
					continue
				var dist: float = sqrt(dx * dx + dz * dz)
				var dist_borde: float = maxf(0.0, dist - r_vis)
				if dist_borde < margen_exterior:
					var p_c: Vector4 = _evaluar_peso_camino(pos_c)
					if maxf(p_c.x, p_c.y) > 0.05:
						var t: float = 1.0 - (dist_borde / margen_exterior)
						if t > prox_ext:
							prox_ext = t

	var prox: float = clampf(maxf(prox_peso, prox_ext), 0.0, 1.0)
	var s: float = prox * prox * (3.0 - 2.0 * prox)
	return lerpf(1.0, min_h, s)


func _invalidar_cache_pintura_malla() -> void:
	_paint_cache_mesh = null
	_paint_surface_arrays.clear()
	_paint_surface_material = null
	_paint_uv.clear()
	_paint_uv2.clear()
	_paint_sup_indices.clear()
	_paint_sup_x.clear()
	_paint_sup_z.clear()
	_paint_trazos_pendientes.clear()
	_paint_uv_pendiente = false
	_paint_recalculo_completo = false


func _asegurar_cache_pintura_malla() -> bool:
	if _mesh_instance == null or not (_mesh_instance.mesh is ArrayMesh):
		return false
	var src_mesh: ArrayMesh = _mesh_instance.mesh as ArrayMesh
	if src_mesh.get_surface_count() == 0:
		return false
	if _paint_cache_mesh != null and _paint_cache_mesh == src_mesh and not _paint_surface_arrays.is_empty():
		return true

	var arrays: Array = src_mesh.surface_get_arrays(0)
	if arrays.size() <= Mesh.ARRAY_TEX_UV2:
		return false
	var verts = arrays[Mesh.ARRAY_VERTEX]
	var colors = arrays[Mesh.ARRAY_COLOR]
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	var uv2s = arrays[Mesh.ARRAY_TEX_UV2]
	if not (verts is PackedVector3Array) or not (colors is PackedColorArray) or not (uvs is PackedVector2Array) or not (uv2s is PackedVector2Array):
		return false
	var n: int = (verts as PackedVector3Array).size()
	if n == 0 or (colors as PackedColorArray).size() != n or (uvs as PackedVector2Array).size() != n or (uv2s as PackedVector2Array).size() != n:
		return false

	_paint_surface_arrays = arrays
	_paint_surface_material = src_mesh.surface_get_material(0)
	_paint_uv = (uvs as PackedVector2Array).duplicate()
	_paint_uv2 = (uv2s as PackedVector2Array).duplicate()

	var verts_arr := verts as PackedVector3Array
	var cols_arr := colors as PackedColorArray
	var sup_idx_tmp := PackedInt32Array()
	var sup_x_tmp := PackedFloat32Array()
	var sup_z_tmp := PackedFloat32Array()
	sup_idx_tmp.resize(n)
	sup_x_tmp.resize(n)
	sup_z_tmp.resize(n)
	var sup_count: int = 0
	for i in range(n):
		if cols_arr[i].a > 0.8:
			sup_idx_tmp[sup_count] = i
			var v: Vector3 = verts_arr[i]
			sup_x_tmp[sup_count] = v.x
			sup_z_tmp[sup_count] = v.z
			sup_count += 1
	sup_idx_tmp.resize(sup_count)
	sup_x_tmp.resize(sup_count)
	sup_z_tmp.resize(sup_count)
	_paint_sup_indices = sup_idx_tmp
	_paint_sup_x = sup_x_tmp
	_paint_sup_z = sup_z_tmp

	_paint_cache_mesh = ArrayMesh.new()
	return true


func _subir_cache_pintura_a_malla() -> void:
	if _mesh_instance == null or _paint_cache_mesh == null:
		return
	var prev_override: Material = _mesh_instance.get_surface_override_material(0)
	_paint_surface_arrays[Mesh.ARRAY_TEX_UV] = _paint_uv
	_paint_surface_arrays[Mesh.ARRAY_TEX_UV2] = _paint_uv2
	_paint_cache_mesh.clear_surfaces()
	_paint_cache_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _paint_surface_arrays)
	if _paint_surface_material != null:
		_paint_cache_mesh.surface_set_material(0, _paint_surface_material)
	if _mesh_instance.mesh != _paint_cache_mesh:
		_mesh_instance.mesh = _paint_cache_mesh
	if prev_override != null and _mesh_instance.get_surface_override_material(0) != prev_override:
		_mesh_instance.set_surface_override_material(0, prev_override)


func _aplicar_lote_trazos_camino_incremental(lote: Array[Dictionary]) -> bool:
	var n_lote: int = lote.size()
	if n_lote == 0 or _paint_sup_indices.is_empty():
		return false

	var l_x := PackedFloat32Array()
	var l_z := PackedFloat32Array()
	var l_r := PackedFloat32Array()
	var l_r2 := PackedFloat32Array()
	var l_inv_r2 := PackedFloat32Array()
	var l_f := PackedFloat32Array()
	var l_tipo := PackedInt32Array()
	var l_borrar := PackedByteArray()
	l_x.resize(n_lote)
	l_z.resize(n_lote)
	l_r.resize(n_lote)
	l_r2.resize(n_lote)
	l_inv_r2.resize(n_lote)
	l_f.resize(n_lote)
	l_tipo.resize(n_lote)
	l_borrar.resize(n_lote)

	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	var valid_count: int = 0

	for i in range(n_lote):
		var t: Dictionary = lote[i]
		var r: float = float(t.get("radio", 2.0))
		if r <= 0.0001:
			continue
		var raw_pos = t.get("pos", Vector2.ZERO)
		var pos_c := Vector2.ZERO
		if raw_pos is Vector2:
			pos_c = raw_pos
		elif raw_pos is Dictionary:
			pos_c = Vector2(float(raw_pos.get("x", 0.0)), float(raw_pos.get("y", 0.0)))
		l_x[valid_count] = pos_c.x
		l_z[valid_count] = pos_c.y
		l_r[valid_count] = r
		var r2: float = r * r
		l_r2[valid_count] = r2
		l_inv_r2[valid_count] = 1.0 / r2
		l_f[valid_count] = float(t.get("fuerza", 0.65))
		l_tipo[valid_count] = int(t.get("tipo", 0))
		l_borrar[valid_count] = 1 if bool(t.get("borrar", false)) else 0
		min_x = minf(min_x, pos_c.x - r)
		max_x = maxf(max_x, pos_c.x + r)
		min_z = minf(min_z, pos_c.y - r)
		max_z = maxf(max_z, pos_c.y + r)
		valid_count += 1

	if valid_count == 0:
		return false

	var hubo_cambios: bool = false
	var n_sup: int = _paint_sup_indices.size()
	for i in range(n_sup):
		var px: float = _paint_sup_x[i]
		if px <= min_x or px >= max_x:
			continue
		var pz: float = _paint_sup_z[i]
		if pz <= min_z or pz >= max_z:
			continue

		var v_idx: int = _paint_sup_indices[i]
		var uv: Vector2 = _paint_uv[v_idx]
		var uv2: Vector2 = _paint_uv2[v_idx]
		var ftc: float = uv2.x
		var fto: float = uv2.y
		var froca: float = uv.x
		var fpasto: float = uv.y
		var modificado: bool = false

		for j in range(valid_count):
			var r: float = l_r[j]
			var dx: float = px - l_x[j]
			if absf(dx) >= r:
				continue
			var dz: float = pz - l_z[j]
			if absf(dz) >= r:
				continue
			var d2: float = dx * dx + dz * dz
			if d2 >= l_r2[j]:
				continue

			var falloff: float = 1.0 - (d2 * l_inv_r2[j])
			falloff = falloff * falloff
			var f: float = l_f[j]
			var tipo: int = l_tipo[j]
			if l_borrar[j] != 0 or tipo == 4:
				var factor_borrado: float = clampf(f * 2.5 * falloff, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - factor_borrado))
				fto = maxf(0.0, fto * (1.0 - factor_borrado))
				froca = maxf(0.0, froca * (1.0 - factor_borrado))
				fpasto = maxf(0.0, fpasto * (1.0 - factor_borrado))
				modificado = true
			elif tipo == 0:
				var delta: float = f * falloff
				ftc = clampf(ftc + delta, 0.0, 1.0)
				fto = maxf(0.0, fto * (1.0 - delta))
				froca = maxf(0.0, froca * (1.0 - delta))
				fpasto = maxf(0.0, fpasto * (1.0 - delta))
				modificado = true
			elif tipo == 1:
				var delta: float = f * falloff
				fto = clampf(fto + delta, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - delta))
				froca = maxf(0.0, froca * (1.0 - delta))
				fpasto = maxf(0.0, fpasto * (1.0 - delta))
				modificado = true
			elif tipo == 2:
				var delta: float = f * falloff
				froca = clampf(froca + delta, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - delta))
				fto = maxf(0.0, fto * (1.0 - delta))
				fpasto = maxf(0.0, fpasto * (1.0 - delta))
				modificado = true
			elif tipo == 3:
				var delta: float = f * falloff
				fpasto = clampf(fpasto + delta, 0.0, 1.0)
				ftc = maxf(0.0, ftc * (1.0 - delta))
				fto = maxf(0.0, fto * (1.0 - delta))
				froca = maxf(0.0, froca * (1.0 - delta))
				modificado = true

		if modificado:
			_paint_uv[v_idx] = Vector2(clampf(froca, 0.0, 1.0), clampf(fpasto, 0.0, 1.0))
			_paint_uv2[v_idx] = Vector2(clampf(ftc, 0.0, 1.0), clampf(fto, 0.0, 1.0))
			hubo_cambios = true

	return hubo_cambios


func _recalcular_uv_pintura_completo() -> void:
	if not _asegurar_cache_pintura_malla():
		regenerar()
		return

	var n_sup: int = _paint_sup_indices.size()
	if trazos_pintura_caminos.is_empty():
		for i in range(n_sup):
			var v_idx: int = _paint_sup_indices[i]
			_paint_uv[v_idx] = Vector2.ZERO
			_paint_uv2[v_idx] = Vector2.ZERO
	else:
		_compilar_trazos_camino_rapidos()
		for i in range(n_sup):
			var v_idx: int = _paint_sup_indices[i]
			var peso: Vector4 = _evaluar_peso_camino(Vector2(_paint_sup_x[i], _paint_sup_z[i]))
			_paint_uv[v_idx] = Vector2(peso.z, peso.w)
			_paint_uv2[v_idx] = Vector2(peso.x, peso.y)
		_cam_fast_activo = false

	_subir_cache_pintura_a_malla()


func _solicitar_actualizacion_pintura_caminos(recalculo_completo: bool = false) -> void:
	if recalculo_completo:
		_paint_recalculo_completo = true
		_paint_trazos_pendientes.clear()
	if not is_inside_tree() or _regeneracion_pendiente:
		return
	if _paint_uv_pendiente:
		return
	_paint_uv_pendiente = true
	call_deferred("_ejecutar_actualizacion_pintura_diferida")


func _ejecutar_actualizacion_pintura_diferida() -> void:
	_paint_uv_pendiente = false
	if not is_inside_tree() or _regeneracion_pendiente:
		_paint_trazos_pendientes.clear()
		_paint_recalculo_completo = false
		return

	if _paint_recalculo_completo:
		_paint_recalculo_completo = false
		_paint_trazos_pendientes.clear()
		_recalcular_uv_pintura_completo()
		return

	if _paint_trazos_pendientes.is_empty():
		return

	if not _asegurar_cache_pintura_malla():
		_paint_trazos_pendientes.clear()
		regenerar()
		return

	var lote: Array[Dictionary] = _paint_trazos_pendientes.duplicate()
	_paint_trazos_pendientes.clear()
	if _aplicar_lote_trazos_camino_incremental(lote):
		_subir_cache_pintura_a_malla()


## Recalcula únicamente los UV/UV2 de caminos sin reconstruir la geometría ni la colisión de la isla.
func refrescar_pintura_caminos() -> void:
	_paint_trazos_pendientes.clear()
	_paint_recalculo_completo = false
	_paint_uv_pendiente = false
	_recalcular_uv_pintura_completo()


func aplicar_trazo_camino(pos_mundo: Vector3, radio: float, fuerza: float, borrar: bool = false, tipo: int = 0) -> void:
	var pos_local = to_local(pos_mundo) if is_inside_tree() else (pos_mundo - position)
	var pos_xz = Vector2(pos_local.x, pos_local.z)

	var nuevo_trazo = {
		"pos": pos_xz,
		"radio": maxf(radio, 0.2),
		"fuerza": clampf(fuerza, 0.05, 1.0),
		"borrar": borrar,
		"tipo": tipo
	}
	trazos_pintura_caminos.append(nuevo_trazo)
	if is_inside_tree() and not _regeneracion_pendiente:
		if not _paint_recalculo_completo:
			_paint_trazos_pendientes.append(nuevo_trazo)
		_solicitar_actualizacion_pintura_caminos(false)
	if despejar_pasto_al_pintar_camino and not borrar and tipo != 3 and is_inside_tree():
		var radio_cam: float = maxf(radio, 0.2)
		for gen in obtener_generadores_pasto_escena():
			if is_instance_valid(gen) and gen.has_method("despejar_pasto_en_trazo_camino"):
				gen.despejar_pasto_en_trazo_camino(self, pos_mundo, radio_cam)


func limpiar_caminos() -> void:
	trazos_pintura_caminos.clear()
	refrescar_pintura_caminos()


func deshacer_ultimo_trazo_camino() -> void:
	if not trazos_pintura_caminos.is_empty():
		trazos_pintura_caminos.pop_back()
		_solicitar_actualizacion_pintura_caminos(true)


## Genera variaciones sutiles de color ámbar-dorado para las facetas de pasto estilizado.
## Calibrado para coincidir con el tono cálido de PastoArea en pantalla (RGB [235-248, 178-195, 60-70]).
func _color_pasto(rng: RandomNumberGenerator, _indice: int, factor_mult: float = 1.0) -> Color:
	var blend = clampf(factor_mult - 1.0, 0.0, 1.0)
	var col_base = COLOR_PASTO_TERRENO.lerp(COLOR_PASTO_MECHON, blend)
	var jitter = (rng.randf() - 0.5) * 0.035
	return Color(
		clampf(col_base.r * factor_mult + jitter, 0.35, 0.75),
		clampf(col_base.g * factor_mult + jitter * 0.75, 0.22, 0.58),
		clampf(col_base.b * factor_mult + jitter * 0.20, 0.03, 0.12),
		1.0
	)


## Genera variaciones de color cálido terroso / caramelo idéntico al bloque derecho
func _color_roca(rng: RandomNumberGenerator, _indice: int, factor_mult: float = 1.0) -> Color:
	var jitter = (rng.randf() - 0.5) * 0.24 # Variación low-poly facetada (±12%)
	var mult = factor_mult * (1.0 + jitter)
	return Color(
		clampf(COLOR_ROCA_BASE.r * mult, 0.20, 0.75),
		clampf(COLOR_ROCA_BASE.g * mult * (0.96 if mult < 0.85 else 1.02), 0.15, 0.65),
		clampf(COLOR_ROCA_BASE.b * mult * (0.90 if mult < 0.85 else 1.04), 0.10, 0.55),
		1.0
	)


## ==============================================================================
## SISTEMA DE DECORACIÓN PROCEDURAL RESPETUOSO
## ==============================================================================
func _actualizar_decoracion(rng: RandomNumberGenerator, perimetro_pts: Array[Vector3], _perimetro_radios: Array[float]) -> void:
	if _decoracion_nodo == null:
		return

	# Limpiar elementos generados previamente
	for hijo in _decoracion_nodo.get_children():
		hijo.queue_free()
		_decoracion_nodo.remove_child(hijo)

	if not generar_decoracion:
		return

	var radio_x = ancho * 0.5
	var radio_z = largo * 0.5
	var margen_seguro = maxf(margen_borde, 0.8)

	var area_aprox = PI * radio_x * radio_z
	var max_objetos = clampi(int(area_aprox * 0.048 * densidad_decoracion), 1, 35)

	var puntos_ocupados: Array[Vector2] = []
	var dist_minima_entre_objetos = 2.4

	var pool_escenas: Array[PackedScene] = []
	if incluir_arboles:
		pool_escenas.append_array(ESCENAS_ARBOLES)
	if incluir_cristales:
		pool_escenas.append(ESCENA_CRISTALES)
	if incluir_faroles:
		pool_escenas.append(ESCENA_FAROL)

	if pool_escenas.is_empty():
		return

	var intentos = max_objetos * 6
	for _it in range(intentos):
		if puntos_ocupados.size() >= max_objetos:
			break

		var ang = rng.randf_range(0.0, TAU)
		var r_norm = sqrt(rng.randf())
		
		var limite_radio = _estimar_radio_en_angulo(ang, perimetro_pts) - margen_seguro
		if limite_radio <= radio_despeje_centro:
			continue

		var r_candidato = radio_despeje_centro + r_norm * (limite_radio - radio_despeje_centro)
		var pos_xz = Vector2(cos(ang) * r_candidato, sin(ang) * r_candidato)

		var muy_cerca = false
		for pt in puntos_ocupados:
			if pt.distance_to(pos_xz) < dist_minima_entre_objetos:
				muy_cerca = true
				break
		if muy_cerca:
			continue

		# Comprobar pendiente y normal ANTES de instanciar la escena
		var norm = calcular_normal_superficie_en(pos_xz)
		if norm.y < 0.72:
			continue

		var pos_y = calcular_altura_en(pos_xz)
		puntos_ocupados.append(pos_xz)

		var escena_elegida = pool_escenas[rng.randi() % pool_escenas.size()]
		var instancia = escena_elegida.instantiate() as Node3D
		if instancia == null:
			continue

		instancia.position = Vector3(pos_xz.x, pos_y, pos_xz.y)
		instancia.rotation.y = rng.randf_range(0.0, TAU)
		
		var escala_var = rng.randf_range(0.85, 1.2)
		instancia.scale = Vector3.ONE * escala_var

		_decoracion_nodo.add_child(instancia)
		if Engine.is_editor_hint() and is_inside_tree() and get_tree():
			var root = get_tree().edited_scene_root
			if root != null and root.is_ancestor_of(instancia):
				instancia.owner = root

		# Garantizar que las fuentes de luz decorativas proyecten sombras y no traspasen la roca
		if escena_elegida == ESCENA_FAROL or escena_elegida == ESCENA_CRISTALES:
			for hijo_luz in instancia.find_children("*", "Light3D", true, false):
				var luz = hijo_luz as Light3D
				if luz != null:
					luz.shadow_enabled = true
					luz.shadow_bias = 0.05
					luz.shadow_normal_bias = 1.0
					if luz is OmniLight3D:
						var omni = luz as OmniLight3D
						omni.omni_range = minf(omni.omni_range, maxf(ancho, largo) * 0.75 + 1.2)


func _estimar_radio_en_angulo(ang: float, perimetro_pts: Array[Vector3]) -> float:
	var n: int = perimetro_pts.size()
	if n == 0:
		return 1.0
	var dir_rayo := Vector2(cos(ang), sin(ang))
	# Los vértices del perímetro usan el ángulo paramétrico elíptico atan2(z / largo, x / ancho)
	var ang_param: float = fposmod(atan2(dir_rayo.y / maxf(largo, 0.01), dir_rayo.x / maxf(ancho, 0.01)), TAU)
	var fracc: float = (ang_param / TAU) * float(n)
	var idx_base: int = int(floorf(fracc))
	var idx: int = idx_base % n
	var next_idx: int = (idx + 1) % n
	
	var p0 := Vector2(perimetro_pts[idx].x, perimetro_pts[idx].z)
	var p1 := Vector2(perimetro_pts[next_idx].x, perimetro_pts[next_idx].z)
	var edge: Vector2 = p1 - p0
	# Intersección exacta del rayo desde el origen con la cuerda recta del polígono (p0 -> p1)
	var denom: float = dir_rayo.x * edge.y - dir_rayo.y * edge.x
	var num: float = p0.x * edge.y - p0.y * edge.x
	if absf(denom) > 0.00001:
		var r_cuerda: float = num / denom
		if r_cuerda > 0.01:
			return r_cuerda

	var t: float = fracc - float(idx_base)
	return lerpf(p0.length(), p1.length(), t)


## Evalúa en una sola pasada geométrica la altura exacta sobre la cara triangular real de la malla,
## la normal de esa faceta, la distancia exacta a la cuerda del borde exterior y la normal saliente del borde.
## Retorna Dictionary o llena valores para posicionar y curvar el pasto con 0mm de error respecto a la malla low-poly.
func evaluar_punto_malla_superficie(pos_xz: Vector2) -> Dictionary:
	if _perimetro_pts_cache.is_empty() or _anillos_sup_cache.is_empty():
		regenerar()
	var n_seg: int = _perimetro_pts_cache.size()
	var n_anillos: int = _anillos_sup_cache.size()
	if n_seg == 0 or n_anillos == 0:
		var h_fb: float = _calcular_altura_superficie_interna(pos_xz)
		var norm_fb: Vector3 = calcular_normal_superficie_en(pos_xz)
		var r_fb: float = pos_xz.length()
		var dir_fb: Vector2 = (pos_xz / r_fb) if r_fb > 0.001 else Vector2(1.0, 0.0)
		return {
			"altura": h_fb,
			"normal": norm_fb,
			"dist_borde": 1.0,
			"t_radial": 0.5,
			"r_cuerda": maxf(r_fb, 1.0),
			"dir_afuera": dir_fb
		}

	var r_actual: float = pos_xz.length()
	# Ángulo paramétrico elíptico exacto con el que se construyeron los sectores en regenerar()
	var ang_param: float = fposmod(atan2(pos_xz.y / maxf(largo, 0.01), pos_xz.x / maxf(ancho, 0.01)), TAU) if r_actual > 0.0001 else 0.0
	var fracc_ang: float = (ang_param / TAU) * float(n_seg)
	var idx_base: int = int(floorf(fracc_ang))
	var i0: int = idx_base % n_seg
	var i1: int = (i0 + 1) % n_seg

	var b0: Vector3 = _perimetro_pts_cache[i0]
	var b1: Vector3 = _perimetro_pts_cache[i1]
	var b0_xz := Vector2(b0.x, b0.z)
	var b1_xz := Vector2(b1.x, b1.z)

	# Coordenadas baricéntricas (u, v) de pos_xz respecto al sector triangular (Origen, b0_xz, b1_xz):
	# pos_xz = u * b0_xz + v * b1_xz
	var det: float = b0_xz.x * b1_xz.y - b0_xz.y * b1_xz.x
	var u_sec: float = 0.0
	var v_sec: float = 0.0
	if absf(det) > 0.00001 and r_actual > 0.0001:
		u_sec = (pos_xz.x * b1_xz.y - pos_xz.y * b1_xz.x) / det
		v_sec = (b0_xz.x * pos_xz.y - b0_xz.y * pos_xz.x) / det
		u_sec = maxf(u_sec, 0.0)
		v_sec = maxf(v_sec, 0.0)

	# Fracción radial exacta (0 en el centro -> 1.0 en la cuerda recta del borde exterior b0..b1)
	var t_radial: float = u_sec + v_sec
	var s_ang: float = (v_sec / t_radial) if t_radial > 0.00001 else (fracc_ang - float(idx_base))
	s_ang = clampf(s_ang, 0.0, 1.0)

	var punto_borde_xz: Vector2 = b0_xz.lerp(b1_xz, s_ang)
	var r_cuerda: float = punto_borde_xz.length()
	var dist_borde: float = (1.0 - t_radial) * r_cuerda

	# Dirección perpendicular saliente de la arista del borde mezclada con la dirección radial
	var edge_xz: Vector2 = b1_xz - b0_xz
	var norm_arista := Vector2(edge_xz.y, -edge_xz.x)
	if norm_arista.dot(b0_xz + b1_xz) < 0.0:
		norm_arista = -norm_arista
	if norm_arista.length_squared() > 0.00001:
		norm_arista = norm_arista.normalized()
	else:
		norm_arista = (punto_borde_xz / maxf(r_cuerda, 0.001))
	var dir_radial: Vector2 = (punto_borde_xz / maxf(r_cuerda, 0.001))
	var dir_afuera: Vector2 = (norm_arista * 0.65 + dir_radial * 0.35).normalized()

	# Evaluar el triángulo exacto de la malla superior en el anillo correspondiente
	var n_seg_sup: int = _anillos_sup_cache[0].size()
	var sub_ang: int = maxi(n_seg_sup / n_seg, 1)
	var f_sub: float = s_ang * float(sub_ang)
	var sub_idx: int = clampi(int(floorf(f_sub)), 0, sub_ang - 1)
	var s_sub: float = clampf(f_sub - float(sub_idx), 0.0, 1.0)
	var j0: int = (i0 * sub_ang + sub_idx) % n_seg_sup
	var j1: int = (j0 + 1) % n_seg_sup

	var t_clamped: float = clampf(t_radial, 0.0, 1.0)
	var esc_anillo: float = t_clamped * float(n_anillos)
	var an_idx: int = clampi(int(floorf(esc_anillo)), 0, n_anillos - 1)
	var u_ring: float = clampf(esc_anillo - float(an_idx), 0.0, 1.0)

	var altura_malla: float = _vertice_centro_cache.y
	var normal_malla: Vector3 = Vector3.UP

	if an_idx == 0:
		# Tapa central: triángulo (v0 = centro, v1 = ring0[j0], v2 = ring0[j1])
		var ring0: Array = _anillos_sup_cache[0]
		var v0: Vector3 = _vertice_centro_cache
		var v1: Vector3 = ring0[j0]
		var v2: Vector3 = ring0[j1]
		var w1: float = u_ring * (1.0 - s_sub)
		var w2: float = u_ring * s_sub
		var w0: float = 1.0 - u_ring
		altura_malla = w0 * v0.y + w1 * v1.y + w2 * v2.y
		var n_tri: Vector3 = (v2 - v0).cross(v1 - v0)
		if n_tri.length_squared() > 0.000001:
			normal_malla = n_tri.normalized()
	else:
		# Anillo trapezoidal entre r_in (an_idx - 1) y r_out (an_idx):
		# Resolvemos las coordenadas baricéntricas 2D exactas dentro del trapecio real
		var r_in: Array = _anillos_sup_cache[an_idx - 1]
		var r_out: Array = _anillos_sup_cache[an_idx]
		var p_in0: Vector3 = r_in[j0]
		var p_in1: Vector3 = r_in[j1]
		var p_out0: Vector3 = r_out[j0]
		var p_out1: Vector3 = r_out[j1]

		var t_in: float = float(an_idx) / float(n_anillos)
		var t_out: float = float(an_idx + 1) / float(n_anillos)
		var u_c: float = t_clamped * (1.0 - s_sub)
		var v_c: float = t_clamped * s_sub

		if absf(p_in0.y - p_out1.y) <= absf(p_in1.y - p_out0.y):
			# Diagonal (p_in0 -> p_out1): (u_c / t_in) + (v_c / t_out) = 1.0
			var diag_val: float = (u_c / t_in) + (v_c / t_out)
			if diag_val >= 1.0:
				var w_out1: float = clampf(v_c / t_out, 0.0, 1.0)
				var w_out0: float = clampf((u_c - t_in * (1.0 - w_out1)) / maxf(t_out - t_in, 0.00001), 0.0, 1.0 - w_out1)
				var w_in0: float = 1.0 - w_out0 - w_out1
				altura_malla = w_in0 * p_in0.y + w_out0 * p_out0.y + w_out1 * p_out1.y
				var n_t1: Vector3 = (p_out1 - p_in0).cross(p_out0 - p_in0)
				if n_t1.length_squared() > 0.000001:
					normal_malla = n_t1.normalized()
			else:
				var w_in0_2: float = clampf(u_c / t_in, 0.0, 1.0)
				var w_out1_2: float = clampf((v_c - t_in * (1.0 - w_in0_2)) / maxf(t_out - t_in, 0.00001), 0.0, 1.0 - w_in0_2)
				var w_in1_2: float = 1.0 - w_in0_2 - w_out1_2
				altura_malla = w_in0_2 * p_in0.y + w_in1_2 * p_in1.y + w_out1_2 * p_out1.y
				var n_t2: Vector3 = (p_in1 - p_in0).cross(p_out1 - p_in0)
				if n_t2.length_squared() > 0.000001:
					normal_malla = n_t2.normalized()
		else:
			# Diagonal (p_in1 -> p_out0): (u_c / t_out) + (v_c / t_in) = 1.0
			var diag_alt: float = (u_c / t_out) + (v_c / t_in)
			if diag_alt >= 1.0:
				var w_out0_a: float = clampf(u_c / t_out, 0.0, 1.0)
				var w_out1_a: float = clampf((v_c - t_in * (1.0 - w_out0_a)) / maxf(t_out - t_in, 0.00001), 0.0, 1.0 - w_out0_a)
				var w_in1_a: float = 1.0 - w_out0_a - w_out1_a
				altura_malla = w_in1_a * p_in1.y + w_out0_a * p_out0.y + w_out1_a * p_out1.y
				var n_ta1: Vector3 = (p_out1 - p_in1).cross(p_out0 - p_in1)
				if n_ta1.length_squared() > 0.000001:
					normal_malla = n_ta1.normalized()
			else:
				var w_in1_b: float = clampf(v_c / t_in, 0.0, 1.0)
				var w_out0_b: float = clampf((u_c - t_in * (1.0 - w_in1_b)) / maxf(t_out - t_in, 0.00001), 0.0, 1.0 - w_in1_b)
				var w_in0_b: float = 1.0 - w_in1_b - w_out0_b
				altura_malla = w_in0_b * p_in0.y + w_in1_b * p_in1.y + w_out0_b * p_out0.y
				var n_ta2: Vector3 = (p_in1 - p_in0).cross(p_out0 - p_in0)
				if n_ta2.length_squared() > 0.000001:
					normal_malla = n_ta2.normalized()

	# Normal continua y suave de la superficie para que la vegetación mantenga una orientación armónica
	# y no se abra en direcciones opuestas entre triángulos low-poly adyacentes formando surcos.
	var norm_suave: Vector3 = calcular_normal_superficie_en(pos_xz)
	if norm_suave.y < 0.0:
		norm_suave = -norm_suave
	if norm_suave.length_squared() > 0.0001:
		normal_malla = norm_suave

	return {
		"altura": altura_malla,
		"normal": normal_malla,
		"dist_borde": dist_borde,
		"t_radial": t_radial,
		"r_cuerda": r_cuerda,
		"dir_afuera": dir_afuera,
		"punto_borde_xz": punto_borde_xz
	}


## Comprueba si una coordenada local XZ se encuentra sobre la superficie superior de la isla
func tiene_punto_en_superficie(pos_xz: Vector2) -> bool:
	if _perimetro_pts_cache.is_empty():
		var rx = ancho * 0.5 * 1.15
		var rz = largo * 0.5 * 1.15
		return (pos_xz.x * pos_xz.x) / (rx * rx) + (pos_xz.y * pos_xz.y) / (rz * rz) <= 1.05

	var ang = atan2(pos_xz.y, pos_xz.x)
	var r_max = _estimar_radio_en_angulo(ang, _perimetro_pts_cache) + 0.15
	return pos_xz.length() <= r_max


## Recolecta todos los nodos GeneradorPasto válidos de la escena actual.
func obtener_generadores_pasto_escena() -> Array[Node]:
	var visitados: Dictionary = {}
	var lista: Array[Node] = []

	if is_inside_tree() and get_tree() != null:
		for n in get_tree().get_nodes_in_group("generador_pasto"):
			if is_instance_valid(n) and not visitados.has(n):
				visitados[n] = true
				lista.append(n)

	for c in get_children():
		if is_instance_valid(c) and not visitados.has(c) and c.has_method("despejar_pasto_en_trazo_camino"):
			visitados[c] = true
			lista.append(c)

	if get_parent() != null:
		for s in get_parent().get_children():
			if is_instance_valid(s) and not visitados.has(s) and s.has_method("despejar_pasto_en_trazo_camino"):
				visitados[s] = true
				lista.append(s)

	if is_instance_valid(owner):
		for o in owner.find_children("*", "MultiMeshInstance3D", true, false):
			if is_instance_valid(o) and not visitados.has(o) and o.has_method("despejar_pasto_en_trazo_camino"):
				visitados[o] = true
				lista.append(o)

	return lista


## Notifica y adapta automáticamente todos los nodos GeneradorPasto en la escena para que su briznas sigan el relieve
func _notificar_generadores_pasto(centro: Vector2 = Vector2.INF, radio: float = -1.0) -> void:
	if not is_inside_tree() or get_tree() == null:
		return

	for gen in obtener_generadores_pasto_escena():
		if is_instance_valid(gen) and gen.has_method("adaptar_a_superficie_isla"):
			gen.adaptar_a_superficie_isla(self, centro, radio)


## ==============================================================================
## COMPORTAMIENTO FUNCIONAL DE PLATAFORMA (COLAPSO Y ESPIRITUAL)
## ==============================================================================

func _al_cambiar_tipo_comportamiento() -> void:
	match tipo_comportamiento:
		TipoComportamiento.COLAPSO:
			collision_layer = 1
			collision_mask = 1
			_asegurar_area_colapso()
		TipoComportamiento.ESPIRITUAL:
			collision_layer = 1 << 2
			collision_mask = 1 << 2
			if is_instance_valid(_area_colapso):
				_area_colapso.queue_free()
				_area_colapso = null
		TipoComportamiento.POSEIBLE:
			collision_layer = (1 << 0) | (1 << 1) | (1 << 2)
			collision_mask = 0
			if is_instance_valid(_area_colapso):
				_area_colapso.queue_free()
				_area_colapso = null
			_asegurar_nodos_posesion()
		TipoComportamiento.ESTANDAR:
			collision_layer = (1 << 0) | (1 << 1) | (1 << 2) if puede_ser_poseida else 1
			collision_mask = 0
			if is_instance_valid(_area_colapso):
				_area_colapso.queue_free()
				_area_colapso = null
			if puede_ser_poseida:
				_asegurar_nodos_posesion()
	_actualizar_materiales()
	notify_property_list_changed()


## -----------------------------------------------------------------------------
## MECÁNICAS DE PLATAFORMA ESPIRITUAL
## -----------------------------------------------------------------------------

func _asegurar_material_espiritual() -> void:
	if _mat_espiritual_instancia == null:
		var mat_base = material_espiritual if material_espiritual != null else MAT_ESPIRITUAL_DEFAULT
		if mat_base is ShaderMaterial:
			_mat_espiritual_instancia = mat_base.duplicate() as ShaderMaterial
		else:
			_mat_espiritual_instancia = MAT_ESPIRITUAL_DEFAULT.duplicate() as ShaderMaterial

	var span_y = profundidad_roca + maxf(0.0, altura_superficie + (altura_montana if habilitar_montanas else 0.0) + (altura_monticulos if habilitar_monticulos else 0.0))
	_mat_espiritual_instancia.set_shader_parameter("altura_caja", span_y)
	_mat_espiritual_instancia.set_shader_parameter("desfase_y", (profundidad_roca - maxf(0.0, altura_superficie)) * 0.5)
	var opac = opacidad_activa if (esta_activo or Engine.is_editor_hint()) else opacidad_inactiva
	_mat_espiritual_instancia.set_shader_parameter("opacidad_global", opac)


func _inicializar_modo_espiritual() -> void:
	collision_layer = 1 << 2  # Capa 3: Plano_Espiritual
	collision_mask = 1 << 2
	_opacidad_actual = opacidad_inactiva
	_cachear_materiales(self)

	var nodos_disparadores: Array[Node3D] = []
	var disp_unido = _resolver_nodo(disparador_objetivo)
	if disp_unido and not disp_unido in nodos_disparadores:
		nodos_disparadores.append(disp_unido)
	for item in disparadores_objetivo:
		var n = _resolver_nodo(item)
		if n and not n in nodos_disparadores:
			nodos_disparadores.append(n)

	_actualizar_materiales()

	if nodos_disparadores.is_empty():
		actualizar_comportamiento(esta_activo)
		return

	for disp in nodos_disparadores:
		_estados_disparadores[disp] = false
		var conectado = false
		var callable_activado = Callable(self, "_on_disparador_estado_cambiado").bind(disp, true)
		var callable_desactivado = Callable(self, "_on_disparador_estado_cambiado").bind(disp, false)

		if disp.has_signal("signal_activado"):
			if not disp.is_connected("signal_activado", callable_activado):
				disp.connect("signal_activado", callable_activado)
			conectado = true
		else:
			push_error("[%s] ERROR: El disparador '%s' no tiene la señal 'signal_activado'." % [name, disp.name])

		if disp.has_signal("signal_desactivado"):
			if not disp.is_connected("signal_desactivado", callable_desactivado):
				disp.connect("signal_desactivado", callable_desactivado)

		if conectado:
			print("[%s] Isla Espiritual conectada dinámicamente al disparador: %s" % [name, disp.name])

	actualizar_comportamiento(false)


func activar_por_luz(activo: bool) -> void:
	actualizar_comportamiento(activo)

func activar_mecanismo(activo: bool) -> void:
	actualizar_comportamiento(activo)

func actualizar_comportamiento(activo: bool) -> void:
	if tipo_comportamiento != TipoComportamiento.ESPIRITUAL:
		return

	if not activo and esta_congelada:
		return

	var era_tangible_vivo = esta_activo or _fase_aviso_activa
	esta_activo = activo

	if activo:
		_cancelar_aviso_desactivacion()
		# Activa: sólida para el Vivo (Capa 2) y el Fantasma (Capa 3)
		collision_layer = (1 << 1) | (1 << 2)
		collision_mask = (1 << 1) | (1 << 2)
		_transicionar_opacidad_espiritual(opacidad_activa)
		if not era_tangible_vivo and is_inside_tree() and not Engine.is_editor_hint():
			ElementoInteractivoBase.notificar_camara_mecanismo_activado(self)
		estado_espiritual_cambiado.emit(true)
	else:
		if _fase_aviso_activa:
			return # Ya está en progreso la secuencia de aviso
		if era_tangible_vivo and parpadear_al_desactivar and is_inside_tree() and not Engine.is_editor_hint():
			_iniciar_aviso_desactivacion()
		else:
			_cancelar_aviso_desactivacion()
			_notificar_desactivacion_a_personajes()
			# Inactiva: intangible para el Vivo, pero sólida para el Fantasma (Capa 3)
			collision_layer = 1 << 2
			collision_mask = 1 << 2
			_transicionar_opacidad_espiritual(opacidad_inactiva)
			estado_espiritual_cambiado.emit(false)


func _iniciar_aviso_desactivacion() -> void:
	_cancelar_aviso_desactivacion()
	_fase_aviso_activa = true
	aviso_desactivacion_iniciado.emit()

	# Asegurar solidez física para ambos personajes durante todo el aviso
	collision_layer = (1 << 1) | (1 << 2)
	collision_mask = (1 << 1) | (1 << 2)

	_tween_aviso = create_tween()
	_tween_aviso.set_trans(Tween.TRANS_SINE)
	_tween_aviso.set_ease(Tween.EASE_IN_OUT)

	var opac_alta = opacidad_activa
	var opac_baja = clampf(opacidad_minima_parpadeo, 0.0, opac_alta * 0.85)

	# 1. PARPADEO LENTO (Aviso inicial espaciado con fade suave)
	var medio_lento = maxf(0.06, duracion_pulso_lento * 0.5)
	for i in range(ciclos_parpadeo_lento):
		_tween_aviso.tween_method(_aplicar_opacidad_espiritual, opac_alta, opac_baja, medio_lento)
		_tween_aviso.tween_method(_aplicar_opacidad_espiritual, opac_baja, opac_alta, medio_lento)

	# 2. PARPADEO RÁPIDO (Aviso urgente acelerado con fade rápido)
	var medio_rapido = maxf(0.03, duracion_pulso_rapido * 0.5)
	for i in range(ciclos_parpadeo_rapido):
		_tween_aviso.tween_method(_aplicar_opacidad_espiritual, opac_alta, opac_baja, medio_rapido)
		_tween_aviso.tween_method(_aplicar_opacidad_espiritual, opac_baja, opac_alta, medio_rapido)

	# 3. FADE FINAL A ESTADO INACTIVO Y DESACTIVACIÓN DEFINITIVA
	_tween_aviso.tween_method(_aplicar_opacidad_espiritual, opac_alta, opacidad_inactiva, 0.4)
	_tween_aviso.tween_callback(_finalizar_desactivacion_espiritual)


func _finalizar_desactivacion_espiritual() -> void:
	_fase_aviso_activa = false
	_notificar_desactivacion_a_personajes()
	# Ahora sí se vuelve intangible para el Vivo, pero permanece sólida para el Fantasma (Capa 3)
	collision_layer = 1 << 2
	collision_mask = 1 << 2
	_aplicar_opacidad_espiritual(opacidad_inactiva)
	estado_espiritual_cambiado.emit(false)


func _cancelar_aviso_desactivacion() -> void:
	if _tween_aviso and _tween_aviso.is_valid():
		_tween_aviso.kill()
	_tween_aviso = null
	if _fase_aviso_activa:
		_fase_aviso_activa = false
		aviso_desactivacion_cancelado.emit()


## Notifica a los personajes que estuvieran apoyados en la plataforma que esta se ha desactivado
func _notificar_desactivacion_a_personajes() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	var tree = get_tree()
	if not tree:
		return
	var jugadores = tree.get_nodes_in_group("jugadores")
	for p in jugadores:
		if is_instance_valid(p) and p.has_method("al_desactivarse_plataforma_soporte"):
			p.al_desactivarse_plataforma_soporte(self)


## Retorna si la plataforma es actualmente tangible para el jugador Vivo (activa o en fase de aviso)
func esta_tangible_para_vivo() -> bool:
	return (collision_layer & (1 << 1)) != 0


## Alias de compatibilidad para esta_tangible_para_vivo
func es_tangible_para_vivo() -> bool:
	return esta_tangible_para_vivo()


func _transicionar_opacidad_espiritual(opacidad_meta: float) -> void:
	if _tween_aviso and _tween_aviso.is_valid():
		_tween_aviso.kill()
		_tween_aviso = null

	if _tween_opacidad and _tween_opacidad.is_valid():
		_tween_opacidad.kill()
		_tween_opacidad = null

	if not is_inside_tree() or Engine.is_editor_hint():
		_aplicar_opacidad_espiritual(opacidad_meta)
		return

	_tween_opacidad = create_tween()
	_tween_opacidad.set_trans(Tween.TRANS_SINE)
	_tween_opacidad.set_ease(Tween.EASE_OUT)
	_tween_opacidad.tween_method(_aplicar_opacidad_espiritual, _opacidad_actual, opacidad_meta, 0.4)


func _aplicar_opacidad_espiritual(opacidad: float) -> void:
	_opacidad_actual = clampf(opacidad, 0.0, 1.0)
	if _mat_espiritual_instancia:
		_mat_espiritual_instancia.set_shader_parameter("opacidad_global", _opacidad_actual)
	_cambiar_opacidad_recursivo(self, _opacidad_actual)


@rpc("any_peer", "call_local", "reliable")
func rpc_sincronizar_estado(activo: bool) -> void:
	actualizar_comportamiento(activo)
	print("[%s] Sincronización P2P: Estado general actualizado a -> %s" % [name, "ACTIVO" if activo else "INACTIVO"])


func _on_disparador_estado_cambiado(disp: Node3D, activo: bool) -> void:
	_estados_disparadores[disp] = activo

	var condicion_cumplida = false
	if condicion_combinacion == ElementoInteractivoBase.CondicionCombinacion.CONDICION_O:
		for estado in _estados_disparadores.values():
			if estado:
				condicion_cumplida = true
				break
	else:
		condicion_cumplida = true
		for estado in _estados_disparadores.values():
			if not estado:
				condicion_cumplida = false
				break

	if condicion_cumplida != esta_activo or (condicion_cumplida and _fase_aviso_activa):
		if multiplayer and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			rpc_sincronizar_estado.rpc(condicion_cumplida)
		else:
			rpc_sincronizar_estado(condicion_cumplida)


func _resolver_nodo(target: Variant) -> Node3D:
	if target is Node3D:
		return target
	elif target is NodePath and not (target as NodePath).is_empty():
		var n = get_node_or_null(target)
		if n is Node3D:
			return n
	return null


func _cachear_materiales(nodo: Node) -> void:
	if nodo is MeshInstance3D and nodo != _mesh_instance:
		var cache_entry = {"override": null, "surfaces": []}
		if nodo.material_override:
			cache_entry["override"] = nodo.material_override.duplicate()
			nodo.material_override = cache_entry["override"]
		if nodo.get_mesh():
			for i in range(nodo.get_mesh().get_surface_count()):
				var material = nodo.get_active_material(i)
				if not material:
					material = nodo.get_mesh().surface_get_material(i)
				if material:
					var mat_dup = material.duplicate()
					nodo.set_surface_override_material(i, mat_dup)
					cache_entry["surfaces"].append(mat_dup)
				else:
					cache_entry["surfaces"].append(null)
		_materiales_cacheados[nodo] = cache_entry
	for hijo in nodo.get_children():
		_cachear_materiales(hijo)


func _cambiar_opacidad_recursivo(nodo: Node, opacidad: float) -> void:
	if nodo is MeshInstance3D and nodo != _mesh_instance:
		nodo.visible = (opacidad > 0.001)
		if _materiales_cacheados.has(nodo):
			var cache = _materiales_cacheados[nodo]
			if cache["override"]:
				_aplicar_opacidad_a_material(cache["override"], opacidad)
			for mat in cache["surfaces"]:
				if mat:
					_aplicar_opacidad_a_material(mat, opacidad)
		else:
			if nodo.material_override:
				_aplicar_opacidad_a_material(nodo.material_override, opacidad)
	for hijo in nodo.get_children():
		_cambiar_opacidad_recursivo(hijo, opacidad)


func _aplicar_opacidad_a_material(mat: Material, opacidad: float) -> void:
	if mat is ShaderMaterial:
		mat.set_shader_parameter("opacidad_global", opacidad)
	elif mat is BaseMaterial3D:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var color = mat.albedo_color
		color.a = opacidad
		mat.albedo_color = color


## -----------------------------------------------------------------------------
## MECÁNICAS DE PLATAFORMA COLAPSO
## -----------------------------------------------------------------------------

func _asegurar_area_colapso() -> void:
	if not is_inside_tree():
		return

	if tipo_comportamiento != TipoComportamiento.COLAPSO:
		if is_instance_valid(_area_colapso):
			_area_colapso.queue_free()
			_area_colapso = null
		return

	if _area_colapso == null:
		_area_colapso = get_node_or_null("AreaDeteccionColapso") as Area3D
		if _area_colapso == null:
			_area_colapso = get_node_or_null("Area3D") as Area3D
		if _area_colapso == null:
			_area_colapso = Area3D.new()
			_area_colapso.name = "AreaDeteccionColapso"
			add_child(_area_colapso)

	_area_colapso.collision_layer = 0
	_area_colapso.collision_mask = 7 # Detecta capas 1 (Global), 2 (Vivo) y 3 (Fantasma)
	_area_colapso.monitoring = true
	_area_colapso.visible = true

	var col_shape = _area_colapso.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col_shape == null:
		col_shape = CollisionShape3D.new()
		col_shape.name = "CollisionShape3D"
		_area_colapso.add_child(col_shape)

	var cylinder = col_shape.shape as CylinderShape3D
	if cylinder == null:
		cylinder = CylinderShape3D.new()
		col_shape.shape = cylinder

	cylinder.radius = maxf(1.0, minf(ancho, largo) * 0.48)
	cylinder.height = 1.2
	col_shape.position = Vector3(0.0, altura_superficie + 0.6, 0.0)

	if not _area_colapso.body_entered.is_connected(_on_area_colapso_body_entered):
		_area_colapso.body_entered.connect(_on_area_colapso_body_entered)


func _on_area_colapso_body_entered(body: Node) -> void:
	if _estado_colapso != "normal" or esta_congelada:
		return
	if body is Fantasma or body is Jugador or body.name == "Fantasma" or body.name == "Jugador":
		_iniciar_temblor_colapso()


func _iniciar_temblor_colapso() -> void:
	_estado_colapso = "temblando"
	_timer_colapso = 0.0
	plataforma_colapsando.emit()
	var am_pt = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_pt):
		am_pt.reproducir_3d("plataforma_temblar", global_position, -3.0)
	if material_alerta and is_instance_valid(_mesh_instance):
		_mesh_instance.set_surface_override_material(0, material_alerta)
		if _mesh_instance.mesh and _mesh_instance.mesh.get_surface_count() > 1:
			_mesh_instance.set_surface_override_material(1, material_alerta)


func _iniciar_caida_colapso() -> void:
	_estado_colapso = "caida"
	_timer_colapso = 0.0
	_notificar_desactivacion_a_personajes()
	var am_pc = get_node_or_null("/root/AudioManager") if (not Engine.is_editor_hint() and is_inside_tree()) else null
	if is_instance_valid(am_pc):
		am_pc.reproducir_3d("plataforma_colapso", global_position, -1.5)
	if is_instance_valid(_collision_shape):
		_collision_shape.set_deferred("disabled", true)


func _ocultar_colapso() -> void:
	_estado_colapso = "oculta"
	_timer_colapso = 0.0
	visible = false


func _restaurar_colapso() -> void:
	_estado_colapso = "normal"
	visible = true
	global_position = _posicion_inicial_colapso
	if is_instance_valid(_collision_shape):
		_collision_shape.set_deferred("disabled", false)
	_actualizar_materiales()
	plataforma_restaurada.emit()


func aplicar_estasis(congelado: bool) -> void:
	if congelado:
		congelar_estasis()
	else:
		descongelar_estasis()

func congelar_estasis(_duracion: float = 0.0) -> void:
	esta_congelada = true
	if _tween_aviso and _tween_aviso.is_valid():
		_tween_aviso.pause()
	if _tween_opacidad and _tween_opacidad.is_valid():
		_tween_opacidad.pause()


func descongelar_estasis() -> void:
	esta_congelada = false
	if _tween_aviso and _tween_aviso.is_valid():
		_tween_aviso.play()
	if _tween_opacidad and _tween_opacidad.is_valid():
		_tween_opacidad.play()


func _procesar_fisica_colapso(delta: float) -> void:
	if esta_congelada:
		return

	match _estado_colapso:
		"temblando":
			_timer_colapso += delta
			global_position.x = _posicion_inicial_colapso.x + sin(_timer_colapso * 42.0) * 0.06
			global_position.z = _posicion_inicial_colapso.z + cos(_timer_colapso * 36.0) * 0.04
			if _timer_colapso >= delay_antes_caida:
				_iniciar_caida_colapso()

		"caida":
			_timer_colapso += delta
			var progreso = _timer_colapso / maxf(0.01, duracion_caida)
			global_position.y = _posicion_inicial_colapso.y - (progreso * progreso * distancia_caida)
			if progreso >= 1.0:
				_ocultar_colapso()

		"oculta":
			_timer_colapso += delta
			if _timer_colapso >= tiempo_respawn:
				_restaurar_colapso()


## -----------------------------------------------------------------------------
## MECÁNICAS DE PLATAFORMA POSESIÓN / TAXI PROCEDURAL
## -----------------------------------------------------------------------------

func _asegurar_materiales_posesion() -> void:
	if not _material_posesion_instancia:
		_material_posesion_instancia = MAT_ISLA_ESPECTRAL_POSEIDA
	if not _material_indicador_instancia:
		_material_indicador_instancia = ShaderMaterial.new()
		_material_indicador_instancia.shader = SHADER_INDICADOR
		_material_indicador_instancia.set_shader_parameter("intensidad", 0.0)


func obtener_punto_y_normal_superficie_frontal(pos_x: float, pos_y: float) -> Dictionary:
	var mejor_z: float = -INF
	var mejor_norm: Vector3 = Vector3(0.0, 0.0, -1.0)
	var encontrado: bool = false
	
	if not _col_caras_cache.is_empty():
		var ray_orig = Vector3(pos_x, pos_y, -(maxf(ancho, largo) + 4.0))
		var ray_dir = Vector3(0.0, 0.0, 1.0)
		var n_caras = _col_caras_cache.size()
		var n_tris = n_caras / 3
		var min_t = INF
		
		for t_idx in range(n_tris):
			var i = t_idx * 3
			var v0 = _col_caras_cache[i]
			var v1 = _col_caras_cache[i + 1]
			var v2 = _col_caras_cache[i + 2]
			
			var edge1 = v1 - v0
			var edge2 = v2 - v0
			var h = ray_dir.cross(edge2)
			var a = edge1.dot(h)
			if absf(a) < 0.00001:
				continue
			var f = 1.0 / a
			var s = ray_orig - v0
			var u = f * s.dot(h)
			if u < 0.0 or u > 1.0:
				continue
			var q = s.cross(edge1)
			var v = f * ray_dir.dot(q)
			if v < 0.0 or u + v > 1.0:
				continue
			var t = f * edge2.dot(q)
			if t > 0.0001 and t < min_t:
				min_t = t
				var hit_pt = ray_orig + ray_dir * t
				var norm = edge1.cross(edge2).normalized()
				mejor_z = hit_pt.z
				mejor_norm = norm
				encontrado = true
	
	if not encontrado:
		var fallback_r = largo * 0.5
		if not _perimetro_pts_cache.is_empty():
			var ang = atan2(-fallback_r, pos_x)
			fallback_r = _estimar_radio_en_angulo(ang, _perimetro_pts_cache)
		mejor_z = -fallback_r
		mejor_norm = Vector3(0.0, 0.0, -1.0)
	
	return {"z": mejor_z, "normal": mejor_norm}


func _adaptar_ojos_a_geometria() -> void:
	if not is_instance_valid(nodo_ojos):
		return
	
	# Separación nítida proporcional al ancho para que siempre sean dos ojos distintos
	var sep = clampf(ancho * 0.22, 0.85, 1.45)
	# Ojos centrados en la cara frontal vertical de la roca (más abajo para coincidir con la indicación)
	var altura_ojos = altura_superficie - 0.45
	var hit_izq = obtener_punto_y_normal_superficie_frontal(-sep * 0.5, altura_ojos)
	var hit_der = obtener_punto_y_normal_superficie_frontal(sep * 0.5, altura_ojos)
	
	var z_izq: float = hit_izq.z
	var z_der: float = hit_der.z
	var z_medio: float = (z_izq + z_der) * 0.5
	
	nodo_ojos.position = Vector3(0.0, altura_ojos, z_medio - 0.04)
	nodo_ojos.rotation = Vector3(0.0, PI, 0.0)
	nodo_ojos.visible = esta_poseido
	
	# Posicionar el copete en la parte delantera de la superficie superior, justo detrás del borde frontal sobre los ojos
	if is_instance_valid(nodo_cabeza):
		var z_copete = clampf(z_medio + 0.55, -largo * 0.45, -0.65)
		nodo_cabeza.position = Vector3(0.0, altura_superficie, z_copete)
		nodo_cabeza.rotation = Vector3(0.0, PI, 0.0)
	
	# Cálculo analítico directo de las posiciones relativas (evita colapso por scale==0 en affine_inverse)
	var pos_izq_rel = Vector3(sep * 0.5, 0.0, -(z_izq - z_medio))
	var pos_der_rel = Vector3(-sep * 0.5, 0.0, -(z_der - z_medio))
	
	# Los ojos se mantienen siempre verticales y paralelos al frente (sin rotarse según la inclinación de la faceta)
	var rot_izq = Vector3.ZERO
	var rot_der = Vector3.ZERO
	
	var escala_tam = clampf(sqrt(maxf(ancho, largo) / 4.2), 0.95, 1.35)
	
	if nodo_ojos.has_method("adaptar_a_superficie"):
		nodo_ojos.adaptar_a_superficie(pos_izq_rel, rot_izq, pos_der_rel, rot_der, escala_tam)


func _asegurar_nodos_posesion() -> void:
	if not (puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE):
		return
	
	if not is_in_group("objetos_poseibles"):
		add_to_group("objetos_poseibles")
	
	_asegurar_materiales_posesion()
	
	if nodo_cabeza == null:
		nodo_cabeza = get_node_or_null("CabezaFantasmaEmergente") as Node3D
		if nodo_cabeza == null and not Engine.is_editor_hint():
			var escena_cabeza = load("res://scenes/components/posesion/cabeza_fantasma_emergente.tscn") as PackedScene
			if escena_cabeza:
				nodo_cabeza = escena_cabeza.instantiate() as Node3D
				nodo_cabeza.name = "CabezaFantasmaEmergente"
				add_child(nodo_cabeza)
	
	if is_instance_valid(nodo_cabeza):
		var z_copete = -clampf(largo * 0.42, 1.20, 2.50)
		if not _col_caras_cache.is_empty():
			var hit_centro = obtener_punto_y_normal_superficie_frontal(0.0, altura_superficie - 0.45)
			z_copete = clampf(hit_centro.z + 0.55, -largo * 0.45, -0.65)
		nodo_cabeza.position = Vector3(0.0, altura_superficie, z_copete)
		nodo_cabeza.rotation = Vector3(0.0, PI, 0.0)
		nodo_cabeza.visible = esta_poseido
		if not esta_poseido:
			nodo_cabeza.scale = Vector3(0.01, 0.01, 0.01)

	if nodo_ojos == null:
		nodo_ojos = get_node_or_null("OjosPosesion") as Node3D
		if nodo_ojos == null and not Engine.is_editor_hint():
			var escena_ojos = load("res://scenes/components/posesion/ojos_posesion.tscn") as PackedScene
			if escena_ojos:
				nodo_ojos = escena_ojos.instantiate() as Node3D
				nodo_ojos.name = "OjosPosesion"
				add_child(nodo_ojos)
	
	if is_instance_valid(nodo_ojos):
		_adaptar_ojos_a_geometria()
	
	if area_deteccion_posesion == null:
		area_deteccion_posesion = get_node_or_null("AreaPosesion") as Area3D
		if area_deteccion_posesion == null and not Engine.is_editor_hint():
			area_deteccion_posesion = Area3D.new()
			area_deteccion_posesion.name = "AreaPosesion"
			area_deteccion_posesion.collision_layer = 0
			area_deteccion_posesion.collision_mask = 1 << 2
			var col = CollisionShape3D.new()
			var sphere = SphereShape3D.new()
			sphere.radius = maxf(ancho, largo) * 0.65 + 1.5
			col.shape = sphere
			area_deteccion_posesion.add_child(col)
			add_child(area_deteccion_posesion)
	
	if area_deteccion_pasajeros == null:
		area_deteccion_pasajeros = get_node_or_null("ZonaPasajeros") as Area3D
		if area_deteccion_pasajeros == null and not Engine.is_editor_hint():
			area_deteccion_pasajeros = Area3D.new()
			area_deteccion_pasajeros.name = "ZonaPasajeros"
			area_deteccion_pasajeros.collision_layer = 0
			area_deteccion_pasajeros.collision_mask = 1 << 1
			var col = CollisionShape3D.new()
			var box = BoxShape3D.new()
			box.size = Vector3(ancho * 0.8, 1.4, largo * 0.8)
			col.shape = box
			col.position = Vector3(0.0, 0.7, 0.0)
			area_deteccion_pasajeros.add_child(col)
			add_child(area_deteccion_pasajeros)
	
	if is_instance_valid(area_deteccion_pasajeros) and area_deteccion_pasajeros is Area3D:
		if not area_deteccion_pasajeros.body_entered.is_connected(_on_cuerpo_pasajero_entro):
			area_deteccion_pasajeros.body_entered.connect(_on_cuerpo_pasajero_entro)
		if not area_deteccion_pasajeros.body_exited.is_connected(_on_cuerpo_pasajero_salio):
			area_deteccion_pasajeros.body_exited.connect(_on_cuerpo_pasajero_salio)
	
	if marcador_foco_camara == null:
		marcador_foco_camara = get_node_or_null("FocoCamara") as Marker3D
		if marcador_foco_camara == null and not Engine.is_editor_hint():
			marcador_foco_camara = Marker3D.new()
			marcador_foco_camara.name = "FocoCamara"
			marcador_foco_camara.position = Vector3(0.0, 0.8, 0.0)
			add_child(marcador_foco_camara)
	
	if marcador_punto_eyeccion == null:
		marcador_punto_eyeccion = get_node_or_null("PuntoEyeccion") as Marker3D
		if marcador_punto_eyeccion == null and not Engine.is_editor_hint():
			marcador_punto_eyeccion = Marker3D.new()
			marcador_punto_eyeccion.name = "PuntoEyeccion"
			marcador_punto_eyeccion.position = Vector3(0.0, 1.8, 0.0)
			add_child(marcador_punto_eyeccion)


func obtener_distancia_camara_adaptada() -> float:
	return distancia_camara_posesion * multiplicador_distancia_shorts


func obtener_altura_camara_adaptada() -> float:
	return altura_spring_arm_posesion


func obtener_pitch_camara_adaptado() -> float:
	return pitch_defecto_posesion


func obtener_v_offset_camara_adaptado() -> float:
	return v_offset_camara_posesion


func obtener_posicion_foco_camara() -> Vector3:
	if is_instance_valid(marcador_foco_camara):
		return marcador_foco_camara.global_position
	return global_position + Vector3(0.0, altura_spring_arm_posesion * 0.4, 0.0)


func obtener_punto_eyeccion() -> Vector3:
	if is_instance_valid(marcador_punto_eyeccion):
		return marcador_punto_eyeccion.global_position
	return global_position + Vector3(0.0, 1.8, 0.0)


func establecer_resalte_candidato(activo: bool) -> void:
	if not (puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE):
		return
	if es_candidato_posesion == activo:
		return
	es_candidato_posesion = activo
	_aplicar_efectos_resalte_candidato(activo)


func _aplicar_efectos_resalte_candidato(activo: bool) -> void:
	if Engine.is_editor_hint():
		return
	_asegurar_materiales_posesion()
	if not is_instance_valid(_material_indicador_instancia):
		return
	
	if is_instance_valid(_tween_resalte):
		_tween_resalte.kill()
	
	if is_instance_valid(_mesh_instance):
		if activo and not esta_poseido and (puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE):
			_mesh_instance.material_overlay = _material_indicador_instancia
			_tween_resalte = create_tween()
			if _tween_resalte:
				var valor_actual: float = _material_indicador_instancia.get_shader_parameter("intensidad") if _material_indicador_instancia else 0.0
				_tween_resalte.tween_method(_actualizar_intensidad_indicador, valor_actual, 1.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_tween_resalte = create_tween()
			if _tween_resalte:
				var valor_actual: float = _material_indicador_instancia.get_shader_parameter("intensidad") if _material_indicador_instancia else 1.0
				_tween_resalte.tween_method(_actualizar_intensidad_indicador, valor_actual, 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
				_tween_resalte.finished.connect(_limpiar_overlay_indicador)


func _actualizar_intensidad_indicador(val: float) -> void:
	if is_instance_valid(_material_indicador_instancia):
		_material_indicador_instancia.set_shader_parameter("intensidad", val)


func _limpiar_overlay_indicador() -> void:
	if not es_candidato_posesion and is_instance_valid(_mesh_instance):
		if _mesh_instance.material_overlay == _material_indicador_instancia:
			_mesh_instance.material_overlay = null


func iniciar_posesion(fantasma: Node3D) -> bool:
	if not (puede_ser_poseida or tipo_comportamiento == TipoComportamiento.POSEIBLE) or esta_poseido:
		return false
	
	establecer_resalte_candidato(false)
	if is_instance_valid(_mesh_instance):
		_mesh_instance.material_overlay = null
	
	fantasma_poseedor = fantasma
	esta_poseido = true
	_posicion_al_desposeer = global_position
	_temporizador_espera_retorno = 0.0
	
	_actualizar_materiales()
	_adaptar_ojos_a_geometria()
	
	if is_instance_valid(nodo_cabeza):
		if nodo_cabeza.has_method("emerger"):
			nodo_cabeza.emerger()
		else:
			nodo_cabeza.visible = true
			nodo_cabeza.scale = Vector3.ONE
	
	if is_instance_valid(nodo_ojos):
		if nodo_ojos.has_method("aparecer"):
			nodo_ojos.aparecer()
		elif nodo_ojos.has_method("activar_expresion_sorpresa"):
			nodo_ojos.activar_expresion_sorpresa()
		else:
			nodo_ojos.visible = true
			nodo_ojos.scale = Vector3.ONE
	
	if is_instance_valid(particulas_propulsion):
		particulas_propulsion.emitting = true
	
	_al_iniciar_posesion()
	
	posesion_iniciada.emit(fantasma)
	estado_posesion_actualizado.emit(true)
	return true


func terminar_posesion() -> void:
	if not esta_poseido:
		return
	
	var fantasma_saliente = fantasma_poseedor
	esta_poseido = false
	fantasma_poseedor = null
	
	_actualizar_materiales()
	_adaptar_ojos_a_geometria()
	
	if is_instance_valid(nodo_cabeza):
		if nodo_cabeza.has_method("ocultar_suave"):
			nodo_cabeza.ocultar_suave()
		else:
			nodo_cabeza.visible = false
	
	if is_instance_valid(nodo_ojos):
		if nodo_ojos.has_method("desaparecer"):
			nodo_ojos.desaparecer()
		else:
			nodo_ojos.visible = false
	
	if is_instance_valid(particulas_propulsion):
		particulas_propulsion.emitting = false
	
	velocity = Vector3.ZERO
	constant_linear_velocity = Vector3.ZERO
	_posicion_al_desposeer = global_position
	_temporizador_espera_retorno = tiempo_espera_retorno
	
	_al_terminar_posesion()
	
	posesion_terminada.emit()
	estado_posesion_actualizado.emit(false)
	
	if is_instance_valid(fantasma_saliente):
		var pos_salida = obtener_punto_eyeccion()
		fantasma_saliente.global_position = pos_salida
		if "velocity" in fantasma_saliente:
			fantasma_saliente.velocity = Vector3.UP * fuerza_eyeccion_fantasma
		if not Engine.is_editor_hint() and fantasma_saliente.has_method("_iniciar_animacion_salto_fantasma"):
			fantasma_saliente._iniciar_animacion_salto_fantasma()


func _aplicar_efectos_visuales_posesion(activar: bool) -> void:
	if not is_instance_valid(_mesh_instance):
		return
	_asegurar_materiales_posesion()
	if activar:
		_mat_orig_mesh_override = _mesh_instance.material_override
		_mesh_instance.material_override = _material_posesion_instancia
	else:
		_mesh_instance.material_override = _mat_orig_mesh_override
		_mat_orig_mesh_override = null


func procesar_input_posesion(delta: float, input_dir: Vector2, acciones: Dictionary) -> void:
	if not esta_poseido:
		return
	
	var camara_rot_y = 0.0
	if is_instance_valid(fantasma_poseedor) and fantasma_poseedor.has_method("obtener_pivote_camara"):
		var pivote = fantasma_poseedor.obtener_pivote_camara()
		if is_instance_valid(pivote):
			camara_rot_y = pivote.rotation.y
	
	var es_turbo = acciones.get("turbo", false) or acciones.get("efecto", false) or acciones.get("saltar", false)
	var vel_objetivo_max = velocidad_turbo if es_turbo else velocidad_crucero
	
	if acciones.get("saltar_just_pressed", false) or acciones.get("efecto_just_pressed", false):
		if is_instance_valid(particulas_propulsion):
			particulas_propulsion.restart()
		if is_instance_valid(nodo_ojos) and nodo_ojos.has_method("activar_expresion_sorpresa"):
			nodo_ojos.activar_expresion_sorpresa()
	
	var vel_horizontal_obj = Vector2.ZERO
	var vel_vertical_obj = 0.0
	var direccion_inclinacion = Vector3.ZERO
	
	match _modo_ejes_interno:
		ModoEjes.HORIZONTAL:
			if input_dir.length_squared() > 0.001:
				var dir_cam = Vector3(input_dir.x, 0.0, input_dir.y).rotated(Vector3.UP, camara_rot_y).normalized()
				vel_horizontal_obj = Vector2(dir_cam.x, dir_cam.z) * vel_objetivo_max
				direccion_inclinacion = dir_cam
			
			var offset_y = global_position.y - posicion_origen.y
			vel_vertical_obj = -offset_y * 6.0
			
		ModoEjes.VERTICAL:
			var input_vertical = -input_dir.y
			if absf(input_vertical) > 0.05:
				vel_vertical_obj = input_vertical * vel_objetivo_max
			else:
				vel_vertical_obj = 0.0
				
			var offset_x = global_position.x - posicion_origen.x
			var offset_z = global_position.z - posicion_origen.z
			vel_horizontal_obj = Vector2(-offset_x * 5.0, -offset_z * 5.0)
			
		ModoEjes.HORIZONTAL_Y_VERTICAL:
			if absf(input_dir.x) > 0.05:
				var dir_lat = Vector3.RIGHT.rotated(Vector3.UP, camara_rot_y) * input_dir.x
				vel_horizontal_obj = Vector2(dir_lat.x, dir_lat.z) * vel_objetivo_max
				direccion_inclinacion = dir_lat
			
			if absf(input_dir.y) > 0.05:
				vel_vertical_obj = -input_dir.y * vel_objetivo_max
				
		ModoEjes.RIEL_DIRECCIONAL:
			var dir_riel_norm = direccion_riel.normalized()
			var input_proyectado = -input_dir.y
			var dir_deseada = dir_riel_norm * input_proyectado
			vel_horizontal_obj = Vector2(dir_deseada.x, dir_deseada.z) * vel_objetivo_max
			vel_vertical_obj = dir_deseada.y * vel_objetivo_max
			direccion_inclinacion = dir_deseada
	
	velocity.x = move_toward(velocity.x, vel_horizontal_obj.x, aceleracion * delta)
	velocity.z = move_toward(velocity.z, vel_horizontal_obj.y, aceleracion * delta)
	velocity.y = move_toward(velocity.y, vel_vertical_obj, aceleracion * delta)
	
	_aplicar_restricciones_limites(delta)
	
	constant_linear_velocity = velocity
	global_position += velocity * delta
	
	if _modo_ejes_interno == ModoEjes.HORIZONTAL:
		_actualizar_inclinacion_vehicular(delta, direccion_inclinacion)
	else:
		rotation.x = lerp_angle(rotation.x, 0.0, 8.0 * delta)
		rotation.z = lerp_angle(rotation.z, 0.0, 8.0 * delta)
	
	var acelerando = (vel_horizontal_obj.length_squared() > 0.001 or absf(vel_vertical_obj) > 0.001)
	_actualizar_efectos_vehiculo(vel_objetivo_max, acelerando)


func _procesar_fisica_posesion(delta: float) -> void:
	if not esta_poseido:
		_procesar_flotacion_reposo(delta)


func _procesar_flotacion_reposo(delta: float) -> void:
	_tiempo_flotacion += delta * 1.8
	var ondulacion = sin(_tiempo_flotacion) * 0.15
	
	if _temporizador_espera_retorno > 0.0:
		_temporizador_espera_retorno -= delta
		var pos_espera = _posicion_al_desposeer + Vector3(0.0, ondulacion, 0.0)
		var diff_espera = pos_espera - global_position
		velocity = velocity.lerp(diff_espera * 3.0, 4.0 * delta)
	else:
		var pos_meta = posicion_origen + Vector3(0.0, ondulacion, 0.0)
		var dir_hacia_origen = pos_meta - global_position
		var dist_hacia_origen = dir_hacia_origen.length()
		
		if dist_hacia_origen > 0.05:
			var dir_norm = dir_hacia_origen.normalized()
			var vel_deseada = dir_norm * minf(dist_hacia_origen * 1.2, velocidad_retorno_reposo)
			velocity = velocity.move_toward(vel_deseada, 2.5 * delta)
		else:
			velocity = velocity.lerp(Vector3(0.0, ondulacion, 0.0), 4.0 * delta)
			
	constant_linear_velocity = velocity
	global_position += velocity * delta
	
	rotation.z = lerp_angle(rotation.z, 0.0, 6.0 * delta)
	rotation.x = lerp_angle(rotation.x, 0.0, 6.0 * delta)


func _aplicar_restricciones_limites(_delta: float) -> void:
	match _modo_ejes_interno:
		ModoEjes.HORIZONTAL:
			if _radio_maximo_horizontal_interno > 0.0:
				var offset_origen = global_position - posicion_origen
				var dist_h = Vector2(offset_origen.x, offset_origen.z).length()
				if dist_h > _radio_maximo_horizontal_interno:
					var normal_retorno = -Vector3(offset_origen.x, 0.0, offset_origen.z).normalized()
					var exceso = dist_h - _radio_maximo_horizontal_interno
					velocity += normal_retorno * (exceso * 12.0)
					
		ModoEjes.VERTICAL:
			var alt_rel = global_position.y - posicion_origen.y
			if altura_maxima_relativa > 0.0 and alt_rel > altura_maxima_relativa and velocity.y > 0.0:
				var exceso = alt_rel - altura_maxima_relativa
				velocity.y = -exceso * 8.0
			elif descenso_maximo_relativo > 0.0 and alt_rel < -descenso_maximo_relativo and velocity.y < 0.0:
				var exceso = -descenso_maximo_relativo - alt_rel
				velocity.y = exceso * 8.0
				
		ModoEjes.HORIZONTAL_Y_VERTICAL:
			if _radio_maximo_horizontal_interno > 0.0:
				var offset_origen = global_position - posicion_origen
				var dist_h = Vector2(offset_origen.x, offset_origen.z).length()
				if dist_h > _radio_maximo_horizontal_interno:
					var normal_retorno = -Vector3(offset_origen.x, 0.0, offset_origen.z).normalized()
					var exceso = dist_h - _radio_maximo_horizontal_interno
					velocity += normal_retorno * (exceso * 12.0)
			var alt_rel = global_position.y - posicion_origen.y
			if altura_maxima_relativa > 0.0 and alt_rel > altura_maxima_relativa and velocity.y > 0.0:
				velocity.y = -(alt_rel - altura_maxima_relativa) * 8.0
			elif descenso_maximo_relativo > 0.0 and alt_rel < -descenso_maximo_relativo and velocity.y < 0.0:
				velocity.y = (-descenso_maximo_relativo - alt_rel) * 8.0
				
		ModoEjes.RIEL_DIRECCIONAL:
			var dir_norm = direccion_riel.normalized()
			var offset_origen = global_position - posicion_origen
			var dist_riel = offset_origen.dot(dir_norm)
			if absf(dist_riel) > distancia_maxima_riel:
				var exceso = absf(dist_riel) - distancia_maxima_riel
				velocity -= dir_norm * (signf(dist_riel) * exceso * 15.0)


func _actualizar_inclinacion_vehicular(delta: float, direccion_deseada: Vector3) -> void:
	var vel_h = Vector2(velocity.x, velocity.z).length()
	var factor_vel = clampf(vel_h / velocidad_crucero, 0.0, 1.0)
	
	if direccion_deseada.length_squared() > 0.05:
		var angulo_meta = atan2(-direccion_deseada.x, -direccion_deseada.z)
		rotation.y = lerp_angle(rotation.y, angulo_meta, 8.0 * delta)
	
	var obj_roll = 0.0
	var diff_ang = wrapf(rotation.y - rotation.y, -PI, PI)
	obj_roll = clampf(-diff_ang * 2.0, -deg_to_rad(inclinacion_curva_maxima), deg_to_rad(inclinacion_curva_maxima))
	_inclinacion_roll_actual = lerpf(_inclinacion_roll_actual, obj_roll, 6.0 * delta)
	rotation.z = _inclinacion_roll_actual
	
	var acel_fwd = factor_vel * deg_to_rad(cabeceo_aceleracion_maximo)
	_inclinacion_pitch_actual = lerpf(_inclinacion_pitch_actual, acel_fwd, 8.0 * delta)
	rotation.x = _inclinacion_pitch_actual


func _actualizar_efectos_vehiculo(vel_max: float, acelerando: bool = true) -> void:
	var vel_actual = velocity.length()
	var vel_relativa = clampf(vel_actual / maxf(vel_max, 0.001), 0.0, 1.0)
	
	if is_instance_valid(nodo_ojos) and nodo_ojos.has_method("actualizar_mirada"):
		var dir_local = global_transform.basis.inverse() * velocity
		nodo_ojos.actualizar_mirada(dir_local.normalized(), vel_relativa)
	
	if is_instance_valid(nodo_cabeza) and nodo_cabeza.has_method("actualizar_movimiento"):
		nodo_cabeza.actualizar_movimiento(vel_relativa, acelerando)
	
	if is_instance_valid(particulas_propulsion):
		var propulsando = acelerando and vel_relativa > 0.15
		particulas_propulsion.emitting = propulsando
		if propulsando:
			particulas_propulsion.initial_velocity_min = lerpf(1.5, 4.5, vel_relativa)
			particulas_propulsion.initial_velocity_max = lerpf(2.5, 7.0, vel_relativa)


func _on_cuerpo_pasajero_entro(body: Node3D) -> void:
	if body.is_in_group("jugadores") and not body.is_in_group("fantasmas"):
		_vivo_a_bordo = true


func _on_cuerpo_pasajero_salio(body: Node3D) -> void:
	if body.is_in_group("jugadores") and not body.is_in_group("fantasmas"):
		_vivo_a_bordo = false


func esta_vivo_a_bordo() -> bool:
	return _vivo_a_bordo


func _al_iniciar_posesion() -> void:
	pass


func _al_terminar_posesion() -> void:
	pass
