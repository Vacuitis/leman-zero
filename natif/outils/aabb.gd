extends SceneTree
func _bb(n: Node, t: Transform3D, acc: Array) -> void:
	if n is Node3D: t = t * (n as Node3D).transform
	if n is MeshInstance3D:
		var a: AABB = t * (n as MeshInstance3D).get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children(): _bb(c, t, acc)
func _init() -> void:
	for f in DirAccess.get_files_at("res://tiers/meshy"):
		if not f.ends_with(".glb"): continue
		var m: Node = (load("res://tiers/meshy/" + f) as PackedScene).instantiate()
		var acc := [null]
		_bb(m, Transform3D(), acc)
		print(f, " pos ", (acc[0] as AABB).position.snapped(Vector3.ONE * 0.01), " taille ", (acc[0] as AABB).size.snapped(Vector3.ONE * 0.01))
		m.free()
	quit()
