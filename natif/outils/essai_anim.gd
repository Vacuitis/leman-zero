extends Node3D
# Essai : plusieurs personnages aux squelettes différents jouent le même mouvement de la bibliothèque commune.
func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.22, 0.24, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.9)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); sun.shadow_enabled = true; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); g.mesh = pm; add_child(g)
	var persos := OS.get_environment("LZ_PERSOS").split(",")
	var clips := OS.get_environment("LZ_CLIPS").split(",")
	print("clips disponibles : ", Anims.bibliotheque().get_animation_list())
	for j in clips.size():
		for i in persos.size():
			var m: Node3D = (load(persos[i]) as PackedScene).instantiate()
			m.position = Vector3(i * 1.6, 0, -j * 2.2)
			add_child(m)
			var ap := Anims.equipe(m)
			ap.play(clips[j])
			ap.seek(float(OS.get_environment("LZ_T")), true)
			ap.pause()
	var cam := Camera3D.new(); cam.fov = 35; add_child(cam)
	var cx := (persos.size() - 1) * 0.8
	var cz := -(clips.size() - 1) * 1.1
	cam.position = Vector3(cx + 3.0, 4.2, cz + 8.5)
	cam.look_at(Vector3(cx, 0.9, cz))
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_OUT"))
	get_tree().quit()
