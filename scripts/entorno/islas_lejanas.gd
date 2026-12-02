@tool
extends Node3D
class_name IslasLejanas

## ==============================================================================
## GENERADOR DE ARCHIPIÉLAGO DE ISLAS LEJANAS (GPU INSTANCING) - PROYECTO LIMBO
## Renderiza decenas de islas flotantes esparcidas en 3D en el horizonte en solo
## 6 draw calls (MultiMeshInstance3D), incluyendo ruinas antiguas, pilares y arcos.
## ==============================================================================

const SHADER_ISLAS_LEJANAS = preload("res://shaders/entorno/islas_lejanas.gdshader")
const NOMBRES_ARQUETIPOS := [
	"MM_IslaClasica",
	"MM_IslaMontana",
	"MM_IslaArboleda",
	"MM_IslaAguja",
	"MM_IslaPilares",
	"MM_IslaRuinasArco"
]

const TAG_ROCA: float = 0.12
const TAG_PASTO: float = 0.38
const TAG_COPA: float = 0.62
const TAG_RUINA: float = 0.88

@export_group("Distribución y Cantidad")
@export_range(4, 128, 1) var cantidad_islas: int = 52:
	set(valor):
		cantidad_islas = clampi(valor, 4, 128)
		_solicitar_regeneracion()

## Distancia mínima adicional fuera de la elipse de exclusión (metros).
@export_range(5.0, 150.0, 1.0) var radio_minimo: float = 24.0:
	set(valor):
		radio_minimo = maxf(valor, 1.0)
		_solicitar_regeneracion()

## Distancia máxima adicional fuera de la elipse de exclusión (metros).
@export_range(20.0, 380.0, 1.0) var radio_maximo: float = 210.0:
	set(valor):
		radio_maximo = maxf(valor, radio_minimo + 10.0)
		_solicitar_regeneracion()

## Centro horizontal (X, Z) de la elipse jugable a mantener libre de islas lejanas.
@export var zona_exclusion_centro: Vector2 = Vector2(-5.0, -5.0):
	set(valor):
		zona_exclusion_centro = valor
		_solicitar_regeneracion()

## Ancho y largo total (X, Z) de la zona jugable a excluir.
@export var zona_exclusion_tamano: Vector2 = Vector2(95.0, 165.0):
	set(valor):
		zona_exclusion_tamano = Vector2(maxf(valor.x, 10.0), maxf(valor.y, 10.0))
		_solicitar_regeneracion()

@export_group("Altura, Escala y Flotación")
@export_range(-140.0, 40.0, 1.0) var altura_minima: float = -65.0:
	set(valor):
		altura_minima = valor
		_solicitar_regeneracion()

@export_range(-20.0, 160.0, 1.0) var altura_maxima: float = 78.0:
	set(valor):
		altura_maxima = valor
		_solicitar_regeneracion()

@export_range(0.3, 4.0, 0.05) var escala_minima: float = 0.70:
	set(valor):
		escala_minima = maxf(valor, 0.2)
		_solicitar_regeneracion()

@export_range(0.5, 6.0, 0.05) var escala_maxima: float = 3.4:
	set(valor):
		escala_maxima = maxf(valor, escala_minima)
		_solicitar_regeneracion()

@export_range(0.0, 2.0, 0.05) var amplitud_flotacion: float = 0.45:
	set(valor):
		amplitud_flotacion = maxf(valor, 0.0)
		_solicitar_regeneracion()

@export var semilla: int = 77742:
	set(valor):
		semilla = valor
		_solicitar_regeneracion()

@export_group("Reino y Acciones")
@export var vista_fantasma_en_editor: bool = false:
	set(valor):
		vista_fantasma_en_editor = valor
		_actualizar_estado_reino()

@export var regenerar_ahora: bool = false:
	set(valor):
		if valor:
			regenerar()
			regenerar_ahora = false

@export var nueva_semilla_aleatoria: bool = false:
	set(valor):
		if valor:
			semilla = randi()
			nueva_semilla_aleatoria = false

var _material_compartido: ShaderMaterial = null
var _mallas_arquetipos: Array[ArrayMesh] = []
var _multimeshes: Array[MultiMeshInstance3D] = []
var _posiciones_generadas: PackedVector3Array = PackedVector3Array()
var _regeneracion_pendiente: bool = false


func _ready() -> void:
	if not is_in_group("islas_lejanas"):
		add_to_group("islas_lejanas")
	if not is_in_group("islas"):
		add_to_group("islas")

	_asegurar_material()
	_construir_mallas_arquetipos()
	_asegurar_multimeshes()
	regenerar()

	if not Engine.is_editor_hint():
		var red_mgr: Node = get_node_or_null("/root/RedManager")
		if is_instance_valid(red_mgr):
			if red_mgr.has_signal("reino_cambiado") and not red_mgr.reino_cambiado.is_connected(_on_reino_cambiado):
				red_mgr.reino_cambiado.connect(_on_reino_cambiado)
			if red_mgr.has_signal("personaje_cambiado") and not red_mgr.personaje_cambiado.is_connected(_on_personaje_cambiado):
				red_mgr.personaje_cambiado.connect(_on_personaje_cambiado)
		_actualizar_estado_reino()


func obtener_posiciones_islas() -> PackedVector3Array:
	return _posiciones_generadas


func _on_reino_cambiado(_es_fantasma: bool) -> void:
	_actualizar_estado_reino()


func _on_personaje_cambiado(_nuevo_pj: String) -> void:
	_actualizar_estado_reino()


func _actualizar_estado_reino() -> void:
	_asegurar_material()
	if _material_compartido == null:
		return
	var es_fant: bool = vista_fantasma_en_editor
	if not Engine.is_editor_hint():
		var red_mgr: Node = get_node_or_null("/root/RedManager")
		if is_instance_valid(red_mgr):
			if red_mgr.has_method("es_reino_espiritual_activo"):
				es_fant = red_mgr.es_reino_espiritual_activo()
			elif "es_un_jugador" in red_mgr and red_mgr.es_un_jugador and "personaje_activo_solo" in red_mgr:
				es_fant = (red_mgr.personaje_activo_solo == "fantasma")
	_material_compartido.set_shader_parameter("es_reino_fantasma", es_fant)


func _solicitar_regeneracion() -> void:
	if not is_node_ready() or _regeneracion_pendiente:
		return
	_regeneracion_pendiente = true
	call_deferred("_ejecutar_regeneracion_diferida")


func _ejecutar_regeneracion_diferida() -> void:
	_regeneracion_pendiente = false
	if is_inside_tree():
		regenerar()


func _asegurar_material() -> void:
	if _material_compartido == null:
		_material_compartido = ShaderMaterial.new()
		_material_compartido.shader = SHADER_ISLAS_LEJANAS


func _asegurar_multimeshes() -> void:
	var n_arq: int = NOMBRES_ARQUETIPOS.size()
	if _multimeshes.size() == n_arq:
		var todos_validos: bool = true
		for mm_inst in _multimeshes:
			if not is_instance_valid(mm_inst):
				todos_validos = false
				break
		if todos_validos:
			return

	_multimeshes.clear()
	for idx in range(n_arq):
		var nombre: String = NOMBRES_ARQUETIPOS[idx]
		var existente: MultiMeshInstance3D = get_node_or_null(nombre) as MultiMeshInstance3D
		if existente == null:
			existente = MultiMeshInstance3D.new()
			existente.name = nombre
			add_child(existente)
		existente.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		existente.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		existente.ignore_occlusion_culling = true
		existente.extra_cull_margin = 30.0
		existente.visibility_range_begin = 0.0
		existente.visibility_range_end = 0.0
		existente.material_override = _material_compartido
		if not existente.is_in_group("islas_lejanas"):
			existente.add_to_group("islas_lejanas")
		if existente.multimesh == null:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = _mallas_arquetipos[idx]
			existente.multimesh = mm
		elif existente.multimesh.mesh == null:
			existente.multimesh.mesh = _mallas_arquetipos[idx]
		_multimeshes.append(existente)


func _esta_fuera_de_exclusion(pos: Vector3, rx_excl: float, rz_excl: float, margen: float) -> bool:
	var dx: float = (pos.x - zona_exclusion_centro.x) / (rx_excl + margen)
	var dz: float = (pos.z - zona_exclusion_centro.y) / (rz_excl + margen)
	return (dx * dx + dz * dz) >= 1.0


func _elegir_altura_estrato(rng: RandomNumberGenerator, estrato: int, h_min: float, h_max: float) -> float:
	var rango: float = maxf(h_max - h_min, 1.0)
	match estrato % 3:
		0:
			# Abismo inferior
			return h_min + rango * rng.randf_range(0.0, 0.36)
		1:
			# Horizonte medio
			return h_min + rango * rng.randf_range(0.32, 0.68)
		_:
			# Cielo superior
			return h_min + rango * rng.randf_range(0.64, 1.0)


func regenerar() -> void:
	_asegurar_material()
	_construir_mallas_arquetipos()
	_asegurar_multimeshes()

	var rng := RandomNumberGenerator.new()
	rng.seed = semilla

	var n_arq: int = NOMBRES_ARQUETIPOS.size()
	var buckets_tf: Array[Array] = []
	var buckets_custom: Array[Array] = []
	for _a in range(n_arq):
		buckets_tf.append([])
		buckets_custom.append([])

	var posiciones_usadas: Array[Vector3] = []
	var escalas_usadas: Array[float] = []
	_posiciones_generadas = PackedVector3Array()

	var rx_excl: float = zona_exclusion_tamano.x * 0.5
	var rz_excl: float = zona_exclusion_tamano.y * 0.5
	var r_min_eff: float = maxf(radio_minimo, 1.0)
	var r_max_eff: float = maxf(radio_maximo, r_min_eff + 10.0)
	var h_min: float = minf(altura_minima, altura_maxima)
	var h_max: float = maxf(altura_minima, altura_maxima)

	# 1. Crear 7 anclas de archipiélagos distribuidas irregularmente en 3D
	var num_anclas: int = 7
	var anclas_pos: Array[Vector3] = []
	var anclas_t: Array[float] = []
	for a_idx in range(num_anclas):
		var ang_a: float = rng.randf_range(0.0, TAU)
		var t_a: float = sqrt(rng.randf())
		var extra_a: float = lerpf(r_min_eff + 12.0, r_max_eff * 0.88, t_a)
		var pos_a := Vector3(
			zona_exclusion_centro.x + cos(ang_a) * (rx_excl + extra_a),
			_elegir_altura_estrato(rng, a_idx, h_min, h_max),
			zona_exclusion_centro.y + sin(ang_a) * (rz_excl + extra_a)
		)
		anclas_pos.append(pos_a)
		anclas_t.append(t_a)

	# 2. Distribuir ~60% en mini-archipiélagos alrededor de anclas y ~40% independientes por todo el cielo
	var cant_clusters: int = int(roundf(float(cantidad_islas) * 0.60))

	for i in range(cantidad_islas):
		var pos_3d := Vector3.ZERO
		var t_dist: float = 0.5
		var esc_base: float = 1.0
		var es_cluster: bool = i < cant_clusters
		var aceptada: bool = false

		for _intento in range(20):
			var cand := Vector3.ZERO
			if es_cluster:
				var a_idx: int = i % num_anclas
				var es_heroe_ancla: bool = (i < num_anclas)
				var ancla: Vector3 = anclas_pos[a_idx]
				t_dist = anclas_t[a_idx]
				if es_heroe_ancla:
					cand = ancla
					esc_base = lerpf(escala_minima * 1.15, escala_maxima, clampf(0.35 + t_dist * 0.65, 0.0, 1.0))
				else:
					var ang_off: float = rng.randf_range(0.0, TAU)
					var dist_off: float = rng.randf_range(16.0, 44.0)
					cand = ancla + Vector3(
						cos(ang_off) * dist_off,
						rng.randf_range(-18.0, 18.0),
						sin(ang_off) * dist_off
					)
					cand.y = clampf(cand.y, h_min, h_max)
					esc_base = lerpf(escala_minima, escala_maxima * 0.68, rng.randf())
			else:
				var ang: float = rng.randf_range(0.0, TAU)
				t_dist = sqrt(rng.randf())
				var extra_r: float = lerpf(r_min_eff, r_max_eff, t_dist)
				cand = Vector3(
					zona_exclusion_centro.x + cos(ang) * (rx_excl + extra_r),
					_elegir_altura_estrato(rng, i, h_min, h_max),
					zona_exclusion_centro.y + sin(ang) * (rz_excl + extra_r)
				)
				esc_base = lerpf(escala_minima, escala_maxima, clampf(0.20 + t_dist * 0.80 + rng.randf_range(-0.15, 0.15), 0.0, 1.0))

			if not _esta_fuera_de_exclusion(cand, rx_excl, rz_excl, r_min_eff * 0.85):
				continue

			var muy_cerca: bool = false
			for p_idx in range(posiciones_usadas.size()):
				var sep_min: float = (esc_base + escalas_usadas[p_idx]) * 8.5
				if cand.distance_squared_to(posiciones_usadas[p_idx]) < sep_min * sep_min:
					muy_cerca = true
					break
			if not muy_cerca:
				pos_3d = cand
				aceptada = true
				break

		if not aceptada:
			var ang_fb: float = rng.randf_range(0.0, TAU)
			t_dist = sqrt(rng.randf())
			var extra_fb: float = lerpf(r_min_eff, r_max_eff, t_dist)
			pos_3d = Vector3(
				zona_exclusion_centro.x + cos(ang_fb) * (rx_excl + extra_fb),
				_elegir_altura_estrato(rng, i, h_min, h_max),
				zona_exclusion_centro.y + sin(ang_fb) * (rz_excl + extra_fb)
			)
			esc_base = lerpf(escala_minima, escala_maxima, t_dist)

		posiciones_usadas.append(pos_3d)
		escalas_usadas.append(esc_base)
		_posiciones_generadas.append(pos_3d)

		var esc_vec := Vector3(
			esc_base * rng.randf_range(0.85, 1.25),
			esc_base * rng.randf_range(0.82, 1.22),
			esc_base * rng.randf_range(0.85, 1.25)
		)

		var rot_euler := Vector3(
			rng.randf_range(-0.05, 0.05),
			rng.randf_range(0.0, TAU),
			rng.randf_range(-0.05, 0.05)
		)
		var basis := Basis.from_euler(rot_euler).scaled(esc_vec)
		var tf := Transform3D(basis, pos_3d)

		# x=fase, y=amplitud, z=velocidad, w=tinte tonal (-1..1)
		var custom_data := Color(
			rng.randf_range(0.0, TAU),
			amplitud_flotacion * rng.randf_range(0.55, 1.35),
			rng.randf_range(0.45, 0.95),
			rng.randf_range(-1.0, 1.0)
		)

		# Ponderar arquetipos: más islas clásicas/montañas/ruinas y variedad equilibrada
		var roll: float = rng.randf()
		var arq_idx: int
		if roll < 0.22:
			arq_idx = 0
		elif roll < 0.40:
			arq_idx = 1
		elif roll < 0.56:
			arq_idx = 2
		elif roll < 0.68:
			arq_idx = 3
		elif roll < 0.85:
			arq_idx = 4
		else:
			arq_idx = 5

		buckets_tf[arq_idx].append(tf)
		buckets_custom[arq_idx].append(custom_data)

	var r_max_box: float = maxf(rx_excl, rz_excl) + r_max_eff + 80.0
	var aabb_anillo := AABB(
		Vector3(zona_exclusion_centro.x - r_max_box, h_min - 50.0, zona_exclusion_centro.y - r_max_box),
		Vector3(r_max_box * 2.0, (h_max - h_min) + 100.0, r_max_box * 2.0)
	)

	for arq in range(n_arq):
		var mm_inst: MultiMeshInstance3D = _multimeshes[arq]
		mm_inst.custom_aabb = aabb_anillo
		var mm: MultiMesh = mm_inst.multimesh
		mm.mesh = _mallas_arquetipos[arq]
		var tfs: Array = buckets_tf[arq]
		var customs: Array = buckets_custom[arq]
		var cnt: int = tfs.size()
		mm.instance_count = cnt
		for j in range(cnt):
			mm.set_instance_transform(j, tfs[j] as Transform3D)
			mm.set_instance_custom_data(j, customs[j] as Color)

	_actualizar_estado_reino()


func _construir_mallas_arquetipos() -> void:
	_mallas_arquetipos.clear()
	_mallas_arquetipos.append(_crear_arquetipo_clasica(101))
	_mallas_arquetipos.append(_crear_arquetipo_montana(202))
	_mallas_arquetipos.append(_crear_arquetipo_arboleda(303))
	_mallas_arquetipos.append(_crear_arquetipo_aguja(404))
	_mallas_arquetipos.append(_crear_arquetipo_pilares(505))
	_mallas_arquetipos.append(_crear_arquetipo_ruinas_arco(606))


func _crear_cuerpo_isla_base(st: SurfaceTool, rng: RandomNumberGenerator, segs: int, rx: float, rz: float, prof: float, solo_roca: bool, tipo_fondo: int = 0) -> Array[Vector3]:
	var rim: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	var ring2: Array[Vector3] = []

	for i in range(segs):
		var ang: float = (float(i) / float(segs)) * TAU
		var f_r: float = rng.randf_range(0.82, 1.18)
		var px: float = cos(ang) * rx * f_r
		var pz: float = sin(ang) * rz * f_r
		var py: float = rng.randf_range(-0.18, 0.18)
		rim.append(Vector3(px, py, pz))

		var f1: float = rng.randf_range(0.76, 0.92) if tipo_fondo != 2 else rng.randf_range(0.82, 0.96)
		ring1.append(Vector3(px * f1, -prof * rng.randf_range(0.28, 0.42), pz * f1))

		var f2: float
		var y2: float
		if tipo_fondo == 2:
			f2 = rng.randf_range(0.56, 0.78)
			y2 = -prof * rng.randf_range(0.58, 0.78)
		elif tipo_fondo == 1:
			f2 = rng.randf_range(0.44, 0.64)
			y2 = -prof * rng.randf_range(0.56, 0.72)
		else:
			f2 = rng.randf_range(0.36, 0.56)
			y2 = -prof * rng.randf_range(0.64, 0.80)
		ring2.append(Vector3(px * f2, y2, pz * f2))

	var centro_top := Vector3(0.0, rng.randf_range(0.05, 0.30), 0.0)
	var tag_top: float = TAG_ROCA if solo_roca else TAG_PASTO

	for i in range(segs):
		var next_i: int = (i + 1) % segs
		# Tapa superior (pasto o roca, normal +Y)
		_add_tri(st, centro_top, rim[i], rim[next_i], tag_top, rng)
		# Acantilado superior -> anillo 1 (normal hacia afuera)
		_add_tri(st, rim[i], ring1[i], rim[next_i], TAG_ROCA, rng)
		_add_tri(st, rim[next_i], ring1[i], ring1[next_i], TAG_ROCA, rng)
		# Anillo 1 -> anillo 2
		_add_tri(st, ring1[i], ring2[i], ring1[next_i], TAG_ROCA, rng)
		_add_tri(st, ring1[next_i], ring2[i], ring2[next_i], TAG_ROCA, rng)

	if tipo_fondo == 1 and segs >= 6:
		# Fondo bifurcado en 2 raíces/picos asimétricos con hendidura intermedia
		@warning_ignore("integer_division")
		var half: int = segs / 2
		var dir_a: Vector3 = (ring2[0] + ring2[half / 2] + ring2[half]) * 0.3333
		var dir_b: Vector3 = (ring2[half] + ring2[mini(segs - 1, half + half / 2)] + ring2[0]) * 0.3333
		var pico_a := Vector3(dir_a.x * 0.72, -prof * rng.randf_range(0.95, 1.10), dir_a.z * 0.72)
		var pico_b := Vector3(dir_b.x * 0.72, -prof * rng.randf_range(0.75, 0.92), dir_b.z * 0.72)
		var cleft_mid := (ring2[0] + ring2[half]) * 0.5
		cleft_mid.y = lerpf(ring2[0].y, ring2[half].y, 0.5) - prof * 0.04

		for i in range(0, half):
			_add_tri(st, ring2[i], pico_a, ring2[i + 1], TAG_ROCA, rng)
		_add_tri(st, ring2[half], pico_a, cleft_mid, TAG_ROCA, rng)
		_add_tri(st, cleft_mid, pico_a, ring2[0], TAG_ROCA, rng)

		for i in range(half, segs):
			var next_i: int = (i + 1) % segs
			_add_tri(st, ring2[i], pico_b, ring2[next_i], TAG_ROCA, rng)
		_add_tri(st, ring2[0], pico_b, cleft_mid, TAG_ROCA, rng)
		_add_tri(st, cleft_mid, pico_b, ring2[half], TAG_ROCA, rng)
	elif tipo_fondo == 2:
		# Base ancha/escalonada con diente rocoso descentrado
		var centro_bot := Vector3(
			rng.randf_range(-rx * 0.24, rx * 0.24),
			-prof * rng.randf_range(0.78, 0.90),
			rng.randf_range(-rz * 0.24, rz * 0.24)
		)
		for i in range(segs):
			var next_i: int = (i + 1) % segs
			_add_tri(st, ring2[i], centro_bot, ring2[next_i], TAG_ROCA, rng)
	else:
		# Punta única asimétrica descentrada
		var pico := Vector3(
			rng.randf_range(-rx * 0.34, rx * 0.34),
			-prof,
			rng.randf_range(-rz * 0.34, rz * 0.34)
		)
		for i in range(segs):
			var next_i: int = (i + 1) % segs
			_add_tri(st, ring2[i], pico, ring2[next_i], TAG_ROCA, rng)

	return rim


func _crear_arquetipo_clasica(sub_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crear_cuerpo_isla_base(st, rng, 8, 5.2, 4.4, 5.8, false, 0)
	_add_octaedro(st, Vector3(1.1, -7.2, -0.6), Vector3(0.75, 0.95, 0.70), TAG_ROCA, rng)
	_add_octaedro(st, Vector3(-1.4, -5.8, 1.2), Vector3(0.45, 0.58, 0.42), TAG_ROCA, rng)
	return st.commit()


func _crear_arquetipo_montana(sub_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = _crear_cuerpo_isla_base(st, rng, 8, 6.2, 5.6, 6.8, false, 1)

	var cumbre := Vector3(rng.randf_range(-0.8, 0.8), 4.8, rng.randf_range(-0.8, 0.8))
	var base_mtn: Array[Vector3] = []
	for i in range(8):
		base_mtn.append(rim[i] * rng.randf_range(0.55, 0.74) + Vector3(0.0, 0.15, 0.0))
	for i in range(8):
		var next_i: int = (i + 1) % 8
		var mid_i: Vector3 = base_mtn[i].lerp(cumbre, 0.45) + Vector3(0.0, rng.randf_range(0.2, 0.6), 0.0)
		var mid_n: Vector3 = base_mtn[next_i].lerp(cumbre, 0.45)
		_add_tri(st, base_mtn[i], base_mtn[next_i], mid_i, TAG_PASTO, rng)
		_add_tri(st, base_mtn[next_i], mid_n, mid_i, TAG_PASTO, rng)
		_add_tri(st, mid_i, mid_n, cumbre, TAG_ROCA, rng)

	return st.commit()


func _crear_arquetipo_arboleda(sub_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crear_cuerpo_isla_base(st, rng, 8, 5.6, 4.9, 6.0, false, 2)

	_add_octaedro(st, Vector3(-1.4, 1.45, 0.8), Vector3(1.15, 1.35, 1.15), TAG_COPA, rng)
	_add_octaedro(st, Vector3(1.5, 1.20, -0.7), Vector3(0.95, 1.15, 0.95), TAG_COPA, rng)
	_add_octaedro(st, Vector3(0.2, 1.65, 1.6), Vector3(1.25, 1.45, 1.25), TAG_COPA, rng)
	return st.commit()


func _crear_arquetipo_aguja(sub_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = _crear_cuerpo_isla_base(st, rng, 7, 3.6, 3.2, 8.2, true)
	var aguja_top := Vector3(rng.randf_range(-0.4, 0.4), 3.4, rng.randf_range(-0.4, 0.4))
	for i in range(7):
		var next_i: int = (i + 1) % 7
		_add_tri(st, rim[i], rim[next_i], aguja_top, TAG_ROCA, rng)
	return st.commit()


func _crear_arquetipo_pilares(sub_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crear_cuerpo_isla_base(st, rng, 8, 6.0, 5.4, 6.4, false, 1)

	# Basamento escalonado antiguo
	_add_caja(st, Vector3(0.0, 0.35, 0.0), Vector3(4.2, 0.45, 3.6), Vector3(0.0, 0.15, 0.0), TAG_RUINA, rng)
	# 2 pilares altos intactos con capitel
	_add_caja(st, Vector3(-1.3, 1.85, -0.9), Vector3(0.55, 2.6, 0.55), Vector3(0.02, 0.1, -0.02), TAG_RUINA, rng)
	_add_caja(st, Vector3(-1.3, 3.25, -0.9), Vector3(0.85, 0.28, 0.85), Vector3(0.02, 0.1, -0.02), TAG_RUINA, rng)

	_add_caja(st, Vector3(1.3, 1.75, -0.8), Vector3(0.55, 2.4, 0.55), Vector3(-0.03, 0.2, 0.03), TAG_RUINA, rng)
	_add_caja(st, Vector3(1.3, 3.05, -0.8), Vector3(0.85, 0.28, 0.85), Vector3(-0.03, 0.2, 0.03), TAG_RUINA, rng)

	# 1 pilar quebrado a media altura y 1 columna caída
	_add_caja(st, Vector3(-1.1, 1.15, 1.0), Vector3(0.55, 1.2, 0.55), Vector3(0.05, -0.1, 0.04), TAG_RUINA, rng)
	_add_caja(st, Vector3(1.0, 0.72, 1.1), Vector3(1.6, 0.48, 0.48), Vector3(0.05, 0.55, -0.08), TAG_RUINA, rng)
	return st.commit()


func _crear_arquetipo_ruinas_arco(sub_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sub_seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crear_cuerpo_isla_base(st, rng, 8, 6.4, 5.2, 6.6, false, 2)

	# Arco monumental de piedra antigua
	_add_caja(st, Vector3(-1.4, 1.85, -0.4), Vector3(0.75, 3.4, 0.75), Vector3.ZERO, TAG_RUINA, rng)
	_add_caja(st, Vector3(1.4, 1.85, -0.4), Vector3(0.75, 3.4, 0.75), Vector3.ZERO, TAG_RUINA, rng)
	_add_caja(st, Vector3(0.0, 3.80, -0.4), Vector3(4.1, 0.65, 0.95), Vector3(0.0, 0.0, 0.02), TAG_RUINA, rng)

	# Obelisco inclinado cercano
	_add_caja(st, Vector3(2.5, 1.25, 1.2), Vector3(0.60, 2.2, 0.60), Vector3(0.08, 0.35, -0.10), TAG_RUINA, rng)
	# Fragmento flotante debajo
	_add_octaedro(st, Vector3(-0.9, -7.8, 0.8), Vector3(0.65, 0.85, 0.65), TAG_ROCA, rng)
	return st.commit()


func _add_caja(st: SurfaceTool, centro: Vector3, tamano: Vector3, rot: Vector3, mat_tag: float, rng: RandomNumberGenerator) -> void:
	var hx: float = tamano.x * 0.5
	var hy: float = tamano.y * 0.5
	var hz: float = tamano.z * 0.5
	var b := Basis.from_euler(rot)

	var p000: Vector3 = centro + b * Vector3(-hx, -hy, -hz)
	var p100: Vector3 = centro + b * Vector3(hx, -hy, -hz)
	var p010: Vector3 = centro + b * Vector3(-hx, hy, -hz)
	var p110: Vector3 = centro + b * Vector3(hx, hy, -hz)
	var p001: Vector3 = centro + b * Vector3(-hx, -hy, hz)
	var p101: Vector3 = centro + b * Vector3(hx, -hy, hz)
	var p011: Vector3 = centro + b * Vector3(-hx, hy, hz)
	var p111: Vector3 = centro + b * Vector3(hx, hy, hz)

	# +Y / -Y
	_add_tri(st, p010, p110, p111, mat_tag, rng)
	_add_tri(st, p010, p111, p011, mat_tag, rng)
	_add_tri(st, p000, p001, p101, mat_tag, rng)
	_add_tri(st, p000, p101, p100, mat_tag, rng)
	# +X / -X
	_add_tri(st, p100, p101, p111, mat_tag, rng)
	_add_tri(st, p100, p111, p110, mat_tag, rng)
	_add_tri(st, p000, p010, p011, mat_tag, rng)
	_add_tri(st, p000, p011, p001, mat_tag, rng)
	# +Z / -Z
	_add_tri(st, p001, p011, p111, mat_tag, rng)
	_add_tri(st, p001, p111, p101, mat_tag, rng)
	_add_tri(st, p000, p100, p110, mat_tag, rng)
	_add_tri(st, p000, p110, p010, mat_tag, rng)


func _add_octaedro(st: SurfaceTool, centro: Vector3, radio: Vector3, mat_tag: float, rng: RandomNumberGenerator) -> void:
	var top := centro + Vector3(0.0, radio.y, 0.0)
	var bot := centro - Vector3(0.0, radio.y, 0.0)
	var px := centro + Vector3(radio.x, 0.0, 0.0)
	var nx := centro - Vector3(radio.x, 0.0, 0.0)
	var pz := centro + Vector3(0.0, 0.0, radio.z)
	var nz := centro - Vector3(0.0, 0.0, radio.z)

	_add_tri(st, px, top, nz, mat_tag, rng)
	_add_tri(st, nz, top, nx, mat_tag, rng)
	_add_tri(st, nx, top, pz, mat_tag, rng)
	_add_tri(st, pz, top, px, mat_tag, rng)

	_add_tri(st, nz, bot, px, mat_tag, rng)
	_add_tri(st, nx, bot, nz, mat_tag, rng)
	_add_tri(st, pz, bot, nx, mat_tag, rng)
	_add_tri(st, px, bot, pz, mat_tag, rng)


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, mat_tag: float, rng: RandomNumberGenerator) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	if normal.length_squared() < 0.0001:
		return
	var dir_luz := Vector3(0.38, 0.62, 0.68).normalized()
	var sombra: float = clampf(0.84 + normal.dot(dir_luz) * 0.24 + (rng.randf() - 0.5) * 0.10, 0.58, 1.14)
	var col := Color(mat_tag, sombra, 0.0, 1.0)
	st.set_color(col)
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(normal)
	st.add_vertex(c)
