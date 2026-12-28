extends Node
# Fabrique les portraits des cartes de production : natif/portraits/<nom>.png (fond transparent).
# xvfb-run godot --path . --rendering-driver vulkan --rendering-method mobile res://outils/portraits.tscn
const NOMS := ["chaineur", "percerail", "dynamo", "acolyte", "pirate", "cogneur", "colosse", "kobun", "lame",
	"moto", "flammeuse", "char", "frelon", "mortier", "drone", "tourelle", "raffinerie",
	"explo_crazy", "explo_priest", "explo_tough", "explo_yakuza"]
const FACS := ["crazy", "priest", "tough", "yakuza"]

func _ready() -> void:
	var noms: Array = NOMS.duplicate()
	for f in FACS:
		for b in ["noyau", "caserne", "usine"]: noms.append(b + "_" + f)
		for b in ["noyau", "caserne"]:
			noms.append(b + "_" + f + "_n2")
			noms.append(b + "_" + f + "_n3")
	var vp := SubViewport.new()
	vp.size = Vector2i(384, 384)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.85)
	env.ambient_light_energy = 1.5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.45
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, -38, 0)
	sol.light_energy = 2.6
	vp.add_child(sol)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var menu = load("res://menu.gd").new()
	for nom in noms:
		var perso: bool = ResourceLoader.exists("res://tiers/meshy/" + nom + ".os.tres")
		var m: Node3D = menu._modele(nom, 2.0, perso, Vector3.ZERO, 0.55 if perso else -0.6)
		if m.get_child_count() == 0:
			print("absent ", nom)
			continue
		vp.add_child(m)
		var acc: Array = []
		menu._boite3(m, Transform3D(), acc)
		var a: AABB = acc[0]
		var c := a.get_center()
		var r: float = maxf(a.size.y, maxf(a.size.x, a.size.z)) * 0.62
		var d: float = r / tan(deg_to_rad(15.0)) * 1.04
		cam.position = c + Vector3(0, d * (0.18 if perso else 0.5), d).normalized() * d
		cam.look_at(c)
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(160, 160, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://portraits/" + nom + ".png")
		m.queue_free()
		await get_tree().process_frame
	print("portraits faits : ", noms.size())
	get_tree().quit()
