extends Node3D
# LZ_GLB=a.glb,b.glb  LZ_OUT=out.png  LZ_ANIM=name (optionnel) LZ_T=temps
func aabb_of(n: Node, acc: Array, xf: Transform3D) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		if acc.is_empty(): acc.append(a)
		else: acc[0] = (acc[0] as AABB).merge(a)
	for c in n.get_children(): aabb_of(c, acc, t)

func stats(n: Node, d: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m: Mesh = (n as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			d.tris += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			var mat := m.surface_get_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture: d.tex += 1
	if n is AnimationPlayer:
		for a in (n as AnimationPlayer).get_animation_list():
			d.anims.append("%s(%.2f)" % [a, (n as AnimationPlayer).get_animation(a).length])
		var want := OS.get_environment("LZ_ANIM")
		if want != "" and (n as AnimationPlayer).has_animation(want):
			(n as AnimationPlayer).play(want)
			(n as AnimationPlayer).seek(float(OS.get_environment("LZ_T")), true)
	if n is Skeleton3D: d.bones = (n as Skeleton3D).get_bone_count()
	for c in n.get_children(): stats(c, d)

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.25, 0.27, 0.32)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.8)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); sun.shadow_enabled = true; add_child(sun)
	var files := OS.get_environment("LZ_GLB").split(",")
	var x := 0.0
	var maxh := 0.0
	for f in files:
		var ps = load(f)
		if ps == null:
			print("ECHEC ", f); continue
		var n: Node = ps.instantiate()
		add_child(n)
		var acc: Array = []
		aabb_of(n, acc, Transform3D())
		var d := {"tris": 0, "tex": 0, "anims": [], "bones": 0}
		stats(n, d)
		var a: AABB = acc[0] if not acc.is_empty() else AABB()
		print(f.get_file(), " taille=", a.size, " tris=", d.tris, " tex=", d.tex, " os=", d.bones, " anims=", d.anims)
		var s: float = 2.0 / max(a.size.y, 0.001)
		if OS.get_environment("LZ_FIT") == "w": s = 6.0 / max(a.size.x, a.size.y, a.size.z)
		(n as Node3D).scale = Vector3.ONE * s
		var w: float = a.size.x * s
		(n as Node3D).position = Vector3(x + w / 2 - a.get_center().x * s, -a.position.y * s, -a.get_center().z * s)
		x += w + 0.6
		maxh = max(maxh, a.size.y * s)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.35, 0.36, 0.4); g.material_override = gm; add_child(g)
	var cam := Camera3D.new(); cam.fov = 35; add_child(cam)
	var cx := (x - 0.6) / 2
	var dist: float = max(x * 1.25, 4.5)
	cam.position = Vector3(cx + dist * 0.35, maxh * 0.5 + dist * 0.45, dist)
	cam.look_at(Vector3(cx, maxh * 0.45, 0))
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_OUT"))
	get_tree().quit()
