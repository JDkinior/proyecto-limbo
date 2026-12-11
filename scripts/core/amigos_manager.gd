extends RefCounted
class_name AmigosManager

## Sistema de amigos persistente (formato v2 con soporte Online EOS PUID + LAN IP).
## Mantiene retrocompatibilidad y migración automática desde v1 ({ nombre: ip }).

const AMIGOS_FILE := "user://amigos.json"


static func es_ip_valida(texto: String) -> bool:
	var limpio := texto.strip_edges()
	if limpio.is_empty():
		return false
	if limpio.to_lower() == "localhost":
		return true
	var partes := limpio.split(".")
	if partes.size() != 4:
		return false
	for p in partes:
		if p.is_empty() or not p.is_valid_int():
			return false
		var num := int(p)
		if num < 0 or num > 255:
			return false
	return true


static func es_puid_valido(texto: String) -> bool:
	var limpio := texto.strip_edges()
	if limpio.length() < 12 or " " in limpio or "." in limpio:
		return false
	for i in range(limpio.length()):
		var c := limpio.unicode_at(i)
		var es_digito := (c >= 48 and c <= 57)
		var es_mayus := (c >= 65 and c <= 90)
		var es_minus := (c >= 97 and c <= 122)
		var es_guion := (c == 45 or c == 95)
		if not (es_digito or es_mayus or es_minus or es_guion):
			return false
	return true


static func _normalizar_entrada(nombre: String, raw: Variant) -> Dictionary:
	var entrada := {
		"nombre": nombre,
		"puid": "",
		"ip": "",
		"favorito": false,
		"ultimo_juego": 0,
	}
	if typeof(raw) == TYPE_STRING:
		var val := str(raw).strip_edges()
		if es_ip_valida(val):
			entrada["ip"] = val
		elif not val.is_empty():
			entrada["puid"] = val
	elif typeof(raw) == TYPE_DICTIONARY:
		entrada["nombre"] = str(raw.get("nombre", nombre)).strip_edges()
		if entrada["nombre"].is_empty():
			entrada["nombre"] = nombre
		entrada["puid"] = str(raw.get("puid", "")).strip_edges()
		entrada["ip"] = str(raw.get("ip", "")).strip_edges()
		entrada["favorito"] = bool(raw.get("favorito", false))
		entrada["ultimo_juego"] = int(raw.get("ultimo_juego", 0))
	return entrada


static func cargar(ruta_archivo: String = AMIGOS_FILE) -> Dictionary:
	if not FileAccess.file_exists(ruta_archivo):
		return {}
	var file := FileAccess.open(ruta_archivo, FileAccess.READ)
	if not file:
		return {}
	var text := file.get_as_text()
	file.close()

	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}

	var raw_dict: Dictionary = json.data
	var resultado: Dictionary = {}
	var requiere_migracion := false

	for clave in raw_dict.keys():
		var nombre := str(clave).strip_edges()
		if nombre.is_empty():
			requiere_migracion = true
			continue
		var val = raw_dict[clave]
		if typeof(val) != TYPE_DICTIONARY:
			requiere_migracion = true
		resultado[nombre] = _normalizar_entrada(nombre, val)

	if requiere_migracion:
		guardar(resultado, ruta_archivo)

	return resultado


static func guardar(amigos: Dictionary, ruta_archivo: String = AMIGOS_FILE) -> void:
	var file := FileAccess.open(ruta_archivo, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(amigos, "\t"))
		file.close()


static func agregar_o_actualizar(
	nombre: String,
	direccion_o_puid: String,
	ip_extra: String = "",
	ruta_archivo: String = AMIGOS_FILE
) -> Dictionary:
	var nombre_limpio := nombre.strip_edges()
	var dato_limpio := direccion_o_puid.strip_edges()
	var ip_extra_limpia := ip_extra.strip_edges()
	if nombre_limpio.is_empty():
		return {}

	var amigos := cargar(ruta_archivo)
	var actual: Dictionary = amigos.get(nombre_limpio, _normalizar_entrada(nombre_limpio, {}))

	if not dato_limpio.is_empty():
		if es_ip_valida(dato_limpio):
			actual["ip"] = dato_limpio
		elif es_puid_valido(dato_limpio):
			actual["puid"] = dato_limpio
		else:
			# Fallback si el usuario escribió un hostname LAN personalizado
			actual["ip"] = dato_limpio

	if not ip_extra_limpia.is_empty() and es_ip_valida(ip_extra_limpia):
		actual["ip"] = ip_extra_limpia

	actual["nombre"] = nombre_limpio
	amigos[nombre_limpio] = actual
	guardar(amigos, ruta_archivo)
	return actual


static func agregar(nombre: String, ip: String, ruta_archivo: String = AMIGOS_FILE) -> void:
	agregar_o_actualizar(nombre, ip, "", ruta_archivo)


static func eliminar(nombre: String, ruta_archivo: String = AMIGOS_FILE) -> void:
	var amigos := cargar(ruta_archivo)
	if amigos.has(nombre):
		amigos.erase(nombre)
		guardar(amigos, ruta_archivo)


static func alternar_favorito(nombre: String, ruta_archivo: String = AMIGOS_FILE) -> bool:
	var amigos := cargar(ruta_archivo)
	if not amigos.has(nombre):
		return false
	var entrada: Dictionary = amigos[nombre]
	var nuevo_estado := not bool(entrada.get("favorito", false))
	entrada["favorito"] = nuevo_estado
	amigos[nombre] = entrada
	guardar(amigos, ruta_archivo)
	return nuevo_estado


static func registrar_partida_jugada(nombre: String, ruta_archivo: String = AMIGOS_FILE) -> void:
	var amigos := cargar(ruta_archivo)
	if not amigos.has(nombre):
		return
	var entrada: Dictionary = amigos[nombre]
	entrada["ultimo_juego"] = int(Time.get_unix_time_from_system())
	amigos[nombre] = entrada
	guardar(amigos, ruta_archivo)


static func buscar_por_puid(puid: String, ruta_archivo: String = AMIGOS_FILE) -> String:
	var puid_limpio := puid.strip_edges()
	if puid_limpio.is_empty():
		return ""
	var amigos := cargar(ruta_archivo)
	for nombre in amigos.keys():
		var entrada: Dictionary = amigos[nombre]
		if str(entrada.get("puid", "")) == puid_limpio:
			return str(nombre)
	return ""


static func obtener_lista_ordenada(ruta_archivo: String = AMIGOS_FILE) -> Array[Dictionary]:
	var amigos := cargar(ruta_archivo)
	var lista: Array[Dictionary] = []
	for nombre in amigos.keys():
		lista.append(amigos[nombre])
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fav_a := bool(a.get("favorito", false))
		var fav_b := bool(b.get("favorito", false))
		if fav_a != fav_b:
			return fav_a
		return str(a.get("nombre", "")).naturalnocasecmp_to(str(b.get("nombre", ""))) < 0
	)
	return lista
