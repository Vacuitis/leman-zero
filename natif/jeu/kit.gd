class_name Kit
extends RefCounted
# Sort des pièces de décor (conteneur, baril, projecteur...) d'un grand modèle qui en contient des centaines.

var racine: Node3D
var cache := {}

func _init(chemin: String) -> void:
	racine = (load(chemin) as PackedScene).instantiate()

func _boite(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		if acc.is_empty(): acc.append(a)
		else: acc[0] = (acc[0] as AABB).merge(a)
	for c in n.get_children():
		if c is Node3D: _boite(c, xf * (c as Node3D).transform, acc)

func _nettoie(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D or c is CollisionShape3D:
			n.remove_child(c)
			c.free()
		else:
			_nettoie(c)

# Renvoie une copie de la pièce dont le nom commence par `prefixe`, posée au sol et centrée.
func piece(prefixe: String) -> Node3D:
	if not cache.has(prefixe):
		var src: Node3D = null
		for c in racine.get_children():
			if String(c.name).begins_with(prefixe) and c is MeshInstance3D:
				src = c
				break
		if src == null:
			push_warning("Pièce introuvable : " + prefixe)
			return Node3D.new()
		var m: Node3D = src.duplicate()
		_nettoie(m)
		m.transform = Transform3D()
		var acc: Array = []
		_boite(m, Transform3D(), acc)
		var a: AABB = acc[0]
		m.position = Vector3(-a.get_center().x, -a.position.y, -a.get_center().z)
		var h := Node3D.new()
		h.add_child(m)
		h.set_meta("taille", a.size)
		cache[prefixe] = h
	var r: Node3D = (cache[prefixe] as Node3D).duplicate()
	r.set_meta("taille", (cache[prefixe] as Node3D).get_meta("taille"))
	return r
