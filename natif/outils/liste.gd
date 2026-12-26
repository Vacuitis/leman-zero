extends SceneTree
# Liste les noeuds d'une scène : godot --headless --path . -s outils/liste.gd -- res://x.glb [profondeur]
func walk(n: Node, depth: int, maxd: int, xf: Transform3D) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	var info := ""
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m: Mesh = (n as MeshInstance3D).mesh
		var a: AABB = t * m.get_aabb()
		var tris := 0
		for s in m.get_surface_count(): tris += m.surface_get_array_index_len(s) / 3
		info = " tris=%d centre=(%.1f,%.1f,%.1f) taille=(%.1f,%.1f,%.1f) surf=%d" % [tris, a.get_center().x, a.get_center().y, a.get_center().z, a.size.x, a.size.y, a.size.z, m.get_surface_count()]
	if depth <= maxd:
		print("  ".repeat(depth), n.name, " [", n.get_class(), "] enfants=", n.get_child_count(), info)
	for c in n.get_children(): walk(c, depth + 1, maxd, t)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n: Node = load(args[0]).instantiate()
	walk(n, 0, int(args[1]) if args.size() > 1 else 99, Transform3D())
	quit()
