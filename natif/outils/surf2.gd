extends SceneTree
func voir(n: Node) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var l := []
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			var b := m as BaseMaterial3D
			l.append("%s%s" % [b.albedo_color.to_html(false) if b else "?", "+tex" if b and b.albedo_texture else ""])
		print(n.name, " skin=", n.skin != null, " ", l)
	for c in n.get_children(): voir(c)
func _init() -> void:
	for f in ["res://tiers/quaternius/Punk.glb", "res://tiers/quaternius/Swat.glb"]:
		var n: Node = (load(f) as PackedScene).instantiate()
		voir(n)
		n.free()
	var n2: Node = (load("res://tiers/tps/level/geometry/models/core.glb") as PackedScene).instantiate()
	var mats := {}
	var anim := n2.find_child("AnimationPlayer", true, false)
	print("core anim ", anim, " ", (anim as AnimationPlayer).get_animation_list() if anim else [])
	var st := [n2]
	var skins := 0
	while not st.is_empty():
		var x: Node = st.pop_back()
		for c in x.get_children(): st.append(c)
		if x is MeshInstance3D:
			if x.skin != null: skins += 1
			for i in x.mesh.get_surface_count(): mats[x.mesh.surface_get_material(i)] = true
	print("core matériaux distincts ", mats.size(), " maillages à squelette ", skins)
	quit()
