extends SceneTree
func compte(n: Node, r: Array) -> void:
	if n is MeshInstance3D and n.mesh != null:
		r[0] += 1
		r[1] += n.mesh.get_surface_count()
	for c in n.get_children(): compte(c, r)
func _init() -> void:
	for f in ["res://tiers/quaternius/Punk.glb", "res://tiers/quaternius/Swat.glb", "res://tiers/tps/player/model/player.glb", "res://tiers/tps/enemies/red_robot/model/red_robot.glb", "res://tiers/quaternius/v/Tank4.glb", "res://tiers/quaternius/v/Rover_2.glb", "res://tiers/tps/level/geometry/models/core.glb", "res://tiers/ph/modeles/quiver_tree_02/quiver_tree_02.gltf", "res://tiers/ph/modeles/moon_rock_01/moon_rock_01.gltf", "res://tiers/ph/modeles/covered_car/covered_car.gltf"]:
		if not ResourceLoader.exists(f):
			print("absent ", f)
			continue
		var n: Node = (load(f) as PackedScene).instantiate()
		var r := [0, 0]
		compte(n, r)
		print(r, "  ", f)
		n.free()
	quit()
