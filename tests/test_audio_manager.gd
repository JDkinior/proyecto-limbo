extends SceneTree

func _init() -> void:
	var script := load("res://scripts/core/audio_manager.gd")
	if script == null:
		printerr("FAIL: No se pudo cargar audio_manager.gd")
		quit(1)
		return

	var am: Node = script.new()
	var catalogo: Dictionary = am.get("CATALOGO_SFX")
	if catalogo.is_empty():
		printerr("FAIL: CATALOGO_SFX esta vacio")
		quit(1)
		return

	var faltantes: Array[String] = []
	var total_archivos := 0
	for clave in catalogo.keys():
		var entrada: Variant = catalogo[clave]
		var rutas: Array = entrada if entrada is Array else [entrada]
		for rel in rutas:
			total_archivos += 1
			var full := "res://assets/audio/sfx/" + str(rel)
			if not ResourceLoader.exists(full):
				faltantes.append(full)
			else:
				var stream := load(full) as AudioStream
				if stream == null:
					faltantes.append(full + " (load null)")

	am.free()

	if not faltantes.is_empty():
		printerr("FAIL: Archivos de audio faltantes o invalidos (%d):" % faltantes.size())
		for f in faltantes:
			printerr("  - " + f)
		quit(1)
		return

	print("OK: AudioManager verifico %d claves y %d archivos de audio cozy." % [catalogo.size(), total_archivos])
	quit(0)
