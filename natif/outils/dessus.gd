extends Node3D
# Vue de dessus de plusieurs modèles pour repérer leur avant : +X vers la droite de l'image, +Z vers le bas.
func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.32, 0.38)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.2
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); add_child(sun)
	var noms := OS.get_environment("LZ_PERSOS").split(",")
	var col := 5
	for i in noms.size():
		var m: Node3D = (load("res://tiers/meshy/" + noms[i] + ".glb") as PackedScene).instantiate()
		m.position = Vector3((i % col) * 2.4, 0, (i / col) * 2.4)
		add_child(m)
	var cam := Camera3D.new(); add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.4 * ceil(noms.size() / float(col)) + 0.4
	cam.position = Vector3((col - 1) * 1.2, 20, (ceil(noms.size() / float(col)) - 1) * 1.2)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_OUT"))
	get_tree().quit()
