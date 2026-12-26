extends SceneTree
func walk(n: Node) -> void:
	if n is Skeleton3D:
		var s := n as Skeleton3D
		var names: Array = []
		for i in s.get_bone_count():
			var p := s.get_bone_global_rest(i).origin
			names.append("%s(%.2f,%.2f,%.2f)" % [s.get_bone_name(i), p.x, p.y, p.z])
		print(n.get_path(), " ", names)
	for c in n.get_children(): walk(c)
func _init() -> void:
	var n: Node = load(OS.get_cmdline_user_args()[0]).instantiate()
	get_root().add_child(n)
	walk(n)
	quit()
