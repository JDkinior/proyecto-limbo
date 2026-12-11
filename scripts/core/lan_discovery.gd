extends Node
class_name LanDiscovery

# Autodescubrimiento de partidas en red local (LAN) via UDP broadcast.
# Extraído de RedManager para reducir responsabilidad.

signal servidor_encontrado(ip: String, port: int, name: String)
signal servidores_actualizados(servidores: Dictionary)

const DISCOVERY_PORTS = [7001, 7002, 7003, 7004, 7005]

var udp_broadcaster: PacketPeerUDP
var udp_listener: PacketPeerUDP
var puerto_escucha_actual = 0
var broadcast_timer: float = 0.0
var servidores_descubiertos: Dictionary = {} # { ip: { name: String, port: int, modo: String, jugadores: int, time: float } }

var mi_instance_id: int = randi()
var _broadcast_info: Dictionary = {}


func _ready() -> void:
	set_process(false)


func configurar_broadcast(ip_local: String, port: int, nombre: String, modo: String = "historia", jugadores: int = 1) -> void:
	_broadcast_info = {
		"ip": ip_local,
		"port": port,
		"name": nombre,
		"modo": modo,
		"jugadores": jugadores,
		"id": mi_instance_id
	}


func _actualizar_estado_process() -> void:
	set_process(udp_broadcaster != null or udp_listener != null)


func _process(delta: float) -> void:
	_procesar_broadcaster(delta)
	_procesar_listener()


func _procesar_broadcaster(delta: float) -> void:
	if not udp_broadcaster:
		return
	broadcast_timer += delta
	if broadcast_timer >= 1.5:
		broadcast_timer = 0.0
		var packet = JSON.stringify(_broadcast_info).to_utf8_buffer()
		
		# Calcular subnet broadcast (ej. 192.168.1.255) para saltar bloqueos de routers/Android
		var mi_ip = _broadcast_info.get("ip", "")
		var subnet_bcast = "255.255.255.255"
		if mi_ip.count(".") == 3:
			var parts = mi_ip.split(".")
			subnet_bcast = parts[0] + "." + parts[1] + "." + parts[2] + ".255"
			
		for port in DISCOVERY_PORTS:
			udp_broadcaster.set_dest_address("255.255.255.255", port)
			udp_broadcaster.put_packet(packet)
			
			if subnet_bcast != "255.255.255.255":
				udp_broadcaster.set_dest_address(subnet_bcast, port)
				udp_broadcaster.put_packet(packet)


func _procesar_listener() -> void:
	if not udp_listener:
		return
	var hubo_cambios := false
	while udp_listener.get_available_packet_count() > 0:
		var packet = udp_listener.get_packet()
		var ip = udp_listener.get_packet_ip()
		var data_str = packet.get_string_from_utf8()
		var data = JSON.parse_string(data_str)
		if data and typeof(data) == TYPE_DICTIONARY:
			var server_ip = ip
			var server_name = str(data.get("name", "Servidor Local"))
			var server_port = int(data.get("port", 7000))
			var server_modo = str(data.get("modo", "historia"))
			var server_jugadores = int(data.get("jugadores", 1))
			var sender_id = int(data.get("id", 0))
			
			# Evitar agregarse a uno mismo (misma instancia de Godot)
			if sender_id != mi_instance_id:
				# Si estamos en la misma PC, usamos localhost para que ENet funcione mejor localmente
				var connect_ip = server_ip
				if server_ip == _broadcast_info.get("ip", ""):
					connect_ip = "127.0.0.1"
					
				servidores_descubiertos[connect_ip] = {
					"name": server_name,
					"port": server_port,
					"modo": server_modo,
					"jugadores": server_jugadores,
					"time": Time.get_ticks_msec()
				}
				hubo_cambios = true
				servidor_encontrado.emit(connect_ip, server_port, server_name)
	
	# Limpiar servidores obsoletos (más de 5 segundos sin paquetes)
	var ahora = Time.get_ticks_msec()
	var keys = servidores_descubiertos.keys()
	for k in keys:
		if ahora - servidores_descubiertos[k]["time"] > 5000:
			servidores_descubiertos.erase(k)
			hubo_cambios = true

	if hubo_cambios:
		servidores_actualizados.emit(servidores_descubiertos)


func iniciar_broadcaster() -> void:
	if udp_broadcaster:
		udp_broadcaster.close()
	udp_broadcaster = PacketPeerUDP.new()
	udp_broadcaster.set_broadcast_enabled(true)
	broadcast_timer = 1.5 # Enviar primer paquete en el siguiente frame
	_actualizar_estado_process()
	print("[LAN] Emisor de descubrimiento iniciado.")


func detener_broadcaster() -> void:
	if udp_broadcaster:
		udp_broadcaster.close()
		udp_broadcaster = null
		_actualizar_estado_process()
		print("[LAN] Emisor de descubrimiento detenido.")


func iniciar_listener() -> void:
	detener_listener()
	servidores_descubiertos.clear()
	udp_listener = PacketPeerUDP.new()
	
	var success = false
	for port in DISCOVERY_PORTS:
		var err = udp_listener.bind(port)
		if err == OK:
			puerto_escucha_actual = port
			success = true
			print("[LAN] Receptor de descubrimiento iniciado en puerto: ", port)
			break
			
	if not success:
		print("[LAN] Error: No se pudo enlazar a ningún puerto de descubrimiento.")
		udp_listener = null

	_actualizar_estado_process()
	servidores_actualizados.emit(servidores_descubiertos)


func detener_listener() -> void:
	if udp_listener:
		udp_listener.close()
		udp_listener = null
		_actualizar_estado_process()
		print("[LAN] Receptor de descubrimiento detenido.")
