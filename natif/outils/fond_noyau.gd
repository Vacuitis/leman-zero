extends SceneTree
# Fabrique jeu/noyau_fondu.res : le réacteur (151 pièces, 647 surfaces) fondu en un maillage d'une surface par matériau.
func _init() -> void:
	var n: Node3D = (load("res://tiers/tps/level/geometry/models/core.glb") as PackedScene).instantiate()
	var t0 := Time.get_ticks_msec()
	var m := Fonte.par_materiau(n)
	var tri := 0
	for s in m.get_surface_count(): tri += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	print("surfaces ", m.get_surface_count(), " triangles ", tri, " en ", Time.get_ticks_msec() - t0, " ms, enregistrement ", ResourceSaver.save(m, "res://jeu/noyau_fondu.res", ResourceSaver.FLAG_COMPRESS))
	n.free()
	quit()
