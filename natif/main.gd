extends Node3D

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.05)
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 8, 10)
	add_child(cam)
	cam.look_at(Vector3.ZERO)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	g.mesh = pm
	add_child(g)
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	b.position.y = 0.5
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission = Color(1, 0.1, 0.6)
	m.emission_energy_multiplier = 3.0
	b.material_override = m
	add_child(b)
	if OS.get_environment("LZ_SHOT") != "":
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_SHOT"))
		get_tree().quit()
