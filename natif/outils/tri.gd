extends SceneTree
func compte(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and n.mesh != null:
		for s in n.mesh.get_surface_count():
			var a = n.mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_INDEX] != null: t += a[Mesh.ARRAY_INDEX].size() / 3
			else: t += a[Mesh.ARRAY_VERTEX].size() / 3
	for c in n.get_children(): t += compte(c)
	return t
func parcours(d: String, r: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".glb") or f.ends_with(".gltf"): r.append(d + "/" + f)
	for s in DirAccess.get_directories_at(d): parcours(d + "/" + s, r)
func _init() -> void:
	var r: Array = []
	parcours("res://tiers", r)
	var l: Array = []
	for f in r:
		var p = load(f)
		if p is PackedScene:
			var n = p.instantiate()
			l.append([compte(n), f])
			n.free()
	l.sort_custom(func(a, b): return a[0] > b[0])
	for x in l.slice(0, 28): print(x[0], "  ", x[1])
	quit()
