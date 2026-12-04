extends Node3D

## Controlador del escenario del Coliseo del Boss.
## Activa el bucle y reproducción automática de la animación de ondeo de las banderas.

@export var nombre_animacion_banderas: StringName = &"Ondeo_Banderas"


func _ready() -> void:
	var modelo: Node = get_node_or_null("ModeloColiseo")
	if modelo == null:
		return

	var anim_player: AnimationPlayer = _buscar_animation_player(modelo)
	if anim_player == null:
		return

	var anim_a_reproducir: StringName = nombre_animacion_banderas
	if not anim_player.has_animation(anim_a_reproducir):
		var lista: PackedStringArray = anim_player.get_animation_list()
		if lista.is_empty():
			return
		anim_a_reproducir = StringName(lista[0])

	var anim: Animation = anim_player.get_animation(anim_a_reproducir)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR

	anim_player.play(anim_a_reproducir)


func _buscar_animation_player(raiz: Node) -> AnimationPlayer:
	if raiz is AnimationPlayer:
		return raiz as AnimationPlayer
	for hijo: Node in raiz.get_children():
		var encontrado: AnimationPlayer = _buscar_animation_player(hijo)
		if encontrado != null:
			return encontrado
	return null
