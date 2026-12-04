extends Resource
class_name RecursoDatosPasto

## Recurso binario para almacenar matrices de transformación del pasto pintado.
## Al guardarse como archivo '.res', Godot almacena los datos de forma binaria pura,
## eliminando el inflado de texto en archivos .tscn y acelerando la carga instantánea.
@export var transforms: Array[Transform3D] = []
@export var custom_bordes: PackedColorArray = PackedColorArray()
@export var firma_bordes: int = 0

## Asociación por brizna a plataformas (-1 = manual / legado, >= 0 = índice en tabla_plataformas)
@export var plataforma_ids: PackedInt32Array = PackedInt32Array()
@export var tabla_plataformas: PackedStringArray = PackedStringArray()
## Configuración guardada por plataforma (ruta -> Dictionary) para reconstrucción no destructiva
@export var configuracion_plataformas: Dictionary = {}

## Chunks pre-horneados para carga instantánea en móvil sin reconstruir buffers en GDScript
@export var chunks_prehorneados: Array[Dictionary] = []
@export var firma_chunks: int = 0
@export var tamano_chunk_horneado: float = 12.0
