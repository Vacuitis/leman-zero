class_name Fonte
extends RefCounted
# Fond plusieurs morceaux de modèle en un seul objet, pour diminuer le nombre d'appels de dessin (le frein principal sur téléphone).

static var _cache := {}
static var _mat: StandardMaterial3D

static func mat_peint() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.75
	return _mat

# Personnage à squelette fait de plusieurs morceaux unis (sans texture) : un seul maillage, la couleur passe dans les sommets.
# `teinte` + `force` : touche de couleur de faction. Renvoie false si le modèle ne s'y prête pas (il reste alors tel quel).
static func humain(m: Node3D, cle: String, teinte: Color, force: float) -> bool:
	var mis: Array = []
	_cherche(m, mis)
	if mis.size() < 2: return false
	var premier: MeshInstance3D = mis[0]
	for q in mis:
		var mi: MeshInstance3D = q
		if mi.skin == null or mi.get_parent() != premier.get_parent() or not _memes_os(mi.skin, premier.skin) or mi.transform != premier.transform: return false
	if not _cache.has(cle):
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var b := PackedInt32Array()
		var w := PackedFloat32Array()
		var ix := PackedInt32Array()
		for q in mis:
			var mesh: Mesh = (q as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(s)
				var mat := mesh.surface_get_material(s) as BaseMaterial3D
				if mat == null or mat.albedo_texture != null or a[Mesh.ARRAY_BONES] == null: return false
				var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				if (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() != av.size() * 4: return false
				var base := v.size()
				v.append_array(av)
				n.append_array(a[Mesh.ARRAY_NORMAL])
				b.append_array(a[Mesh.ARRAY_BONES])
				w.append_array(a[Mesh.ARRAY_WEIGHTS])
				var col := mat.albedo_color.lerp(teinte, force)
				var cc := PackedColorArray()
				cc.resize(av.size())
				cc.fill(col)
				c.append_array(cc)
				var ai = a[Mesh.ARRAY_INDEX]
				if ai == null:
					for i in av.size(): ix.append(base + i)
				else:
					for i in (ai as PackedInt32Array): ix.append(base + i)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_BONES] = b
		arr[Mesh.ARRAY_WEIGHTS] = w
		arr[Mesh.ARRAY_INDEX] = ix
		# Pas de versions allégées ici : la simplification automatique écrase les personnages à squelette (essayé, ils devenaient des éclats plats).
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, mat_peint())
		_cache[cle] = am
	premier.mesh = _cache[cle]
	for s in 16: 
		if s < premier.get_surface_override_material_count(): premier.set_surface_override_material(s, null)
	for i in range(1, mis.size()): (mis[i] as Node).free()
	return true

static func _cherche(n: Node, r: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null: r.append(n)
	for c in n.get_children(): _cherche(c, r)

static func _memes_os(a: Skin, b: Skin) -> bool:
	if a == b: return true
	if a.get_bind_count() != b.get_bind_count(): return false
	for i in a.get_bind_count():
		if a.get_bind_name(i) != b.get_bind_name(i) or a.get_bind_bone(i) != b.get_bind_bone(i) or not a.get_bind_pose(i).is_equal_approx(b.get_bind_pose(i)): return false
	return true

# Modèle fixe fait de très nombreuses pièces : un seul maillage, une surface par matériau, avec versions allégées pour la distance.
static func par_materiau(racine: Node3D) -> ArrayMesh:
	var outils := {}
	var ordre: Array = []
	var pile: Array = [[racine, Transform3D()]]
	while not pile.is_empty():
		var q: Array = pile.pop_back()
		var n: Node = q[0]
		var t: Transform3D = q[1]
		for c in n.get_children():
			pile.append([c, t * (c as Node3D).transform if c is Node3D else t])
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
			var mi := n as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(s)
				if not outils.has(mat):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					outils[mat] = st
					ordre.append(mat)
				(outils[mat] as SurfaceTool).append_from(mi.mesh, s, t)
	var im := ImporterMesh.new()
	for mat in ordre:
		var st: SurfaceTool = outils[mat]
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, mat, "s%d" % im.get_surface_count())
	im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()
