extends SceneTree
# Prépare un personnage pour la bibliothèque d'animations commune :
#   godot --headless --path . -s outils/retarget.gd -- res://chemin/perso.glb [autre.glb ...]
# puis relancer l'import (godot --headless --path . --import).
# Le script reconnaît les os du squelette d'après leurs noms (hanches, colonne, bras, jambes...),
# écrit la table de correspondance à côté du modèle et règle son import.

func _cote(n: String) -> String:
	if n.ends_with(".l") or n.ends_with("_l") or n.ends_with(" l") or n.begins_with("left") or n.begins_with("l_") or n.contains("left"): return "Left"
	if n.ends_with(".r") or n.ends_with("_r") or n.ends_with(" r") or n.begins_with("right") or n.begins_with("r_") or n.contains("right"): return "Right"
	return ""

func _base(n: String) -> String:
	for suf in [".l", ".r", "_l", "_r", " l", " r"]:
		if n.ends_with(suf): n = n.substr(0, n.length() - 2)
	n = n.replace("left", "").replace("right", "")
	if n.begins_with("l_") or n.begins_with("r_"): n = n.substr(2)
	return n.replace("_", "").replace(".", "").replace(" ", "").replace("-", "")

func _a(n: String, mots: Array) -> bool:
	for m in mots:
		if n.contains(m): return true
	return false

func carte(s: Skeleton3D) -> Dictionary:
	var r := {}
	var colonne: Array = []
	for i in s.get_bone_count():
		var brut := s.get_bone_name(i)
		var n := brut.to_lower()
		for p in ["def-", "mixamorig:", "mixamorig_", "mixamorig", "bip001 ", "bip01 ", "armature_"]:
			if n.begins_with(p): n = n.substr(p.length())
		var c := _cote(n)
		var b := _base(n)
		var cle := ""
		if _a(b, ["index", "middle", "ring", "pinky", "little", "thumb", "finger", "twist", "roll", "ik", "pole", "target", "ctrl", "end"]): continue
		if c == "":
			if _a(b, ["hips", "pelvis"]): cle = "Hips"
			elif _a(b, ["spine", "abdomen", "torso", "chest"]): colonne.append(brut)
			elif b.contains("neck"): cle = "Neck"
			elif b == "head": cle = "Head"
			elif b == "root": cle = "Root"
		else:
			if _a(b, ["shoulder", "clavicle", "collar"]): cle = c + "Shoulder"
			elif _a(b, ["forearm", "lowerarm"]): cle = c + "LowerArm"
			elif _a(b, ["upperarm", "arm"]): cle = c + "UpperArm"
			elif b.contains("hand"): cle = c + "Hand"
			elif _a(b, ["thigh", "upperleg", "upleg"]): cle = c + "UpperLeg"
			elif _a(b, ["shin", "calf", "lowerleg", "leg"]): cle = c + "LowerLeg"
			elif b.contains("toe"): cle = c + "Toes"
			elif b.contains("foot"): cle = c + "Foot"
		if cle != "" and not r.has(cle): r[cle] = brut
	if colonne.size() >= 1: r["Spine"] = colonne[0]
	if colonne.size() == 2: r["Chest"] = colonne[1]
	if colonne.size() >= 3:
		r["Chest"] = colonne[colonne.size() - 2]
		r["UpperChest"] = colonne[colonne.size() - 1]
	return r

func _squelette(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var s := _squelette(c)
		if s: return s
	return null

func _init() -> void:
	for chemin in OS.get_cmdline_user_args():
		var racine: Node = (load(chemin) as PackedScene).instantiate()
		var s := _squelette(racine)
		if s == null:
			print(chemin, " : pas de squelette")
			continue
		var m := carte(s)
		var bm := BoneMap.new()
		bm.profile = SkeletonProfileHumanoid.new()
		for k in m: bm.set_skeleton_bone_name(k, m[k])
		var sortie: String = chemin.get_basename() + ".os.tres"
		ResourceSaver.save(bm, sortie)
		var manque: Array = []
		for k in ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]:
			if not m.has(k): manque.append(k)
		print(chemin, " : ", m.size(), " os reconnus, manquants : ", manque)
		var imp := FileAccess.open(chemin + ".import", FileAccess.READ)
		var lignes := imp.get_as_text().split("\n")
		imp.close()
		var out := PackedStringArray()
		var saute := false
		for l in lignes:
			if l.begins_with("_subresources="):
				out.append('_subresources={"nodes": {"PATH:%s": {"retarget/bone_map": Resource("%s")}}}' % [racine.get_path_to(s), sortie])
				saute = not l.strip_edges().ends_with("}") or l.count("{") != l.count("}")
				continue
			if saute:
				if l.begins_with("}"): saute = false
				continue
			out.append(l)
		var w := FileAccess.open(chemin + ".import", FileAccess.WRITE)
		w.store_string("\n".join(out))
		w.close()
	quit()
