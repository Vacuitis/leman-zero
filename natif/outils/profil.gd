extends SceneTree
# Profil d'un modèle : rayon horizontal maximal par tranche de hauteur (pour trouver le col d'une tourelle).
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var m: Node = (load(a[0]) as PackedScene).instantiate()
	var mi: MeshInstance3D = m.find_children("*", "MeshInstance3D", true, false)[0]
	var arr := mi.mesh.surface_get_arrays(0)
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bb := mi.get_aabb()
	var n := 24
	var r := []
	r.resize(n)
	r.fill(0.0)
	for v in P:
		var k := clampi(int((v.y - bb.position.y) / bb.size.y * n), 0, n - 1)
		r[k] = maxf(r[k], Vector2(v.x, v.z).length())
	print("aabb ", bb, " sommets ", P.size())
	for k in n: print("%2d y=%.2f r=%.2f %s" % [k, bb.position.y + (k + 0.5) * bb.size.y / n, r[k], "#".repeat(int(r[k] * 40))])
	quit()
