class_name Anims
extends RefCounted
# Bibliothèque d'animations commune : n'importe quel personnage préparé par outils/retarget.gd peut jouer ces mouvements.

const SOURCE := "res://tiers/ual/AnimationLibrary_Godot_Standard.gltf"
static var _lib: AnimationLibrary

static func _cherche(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var a := _cherche(c)
		if a: return a
	return null

static func bibliotheque() -> AnimationLibrary:
	if _lib == null:
		var src: Node = (load(SOURCE) as PackedScene).instantiate()
		var ap := _cherche(src)
		_lib = ap.get_animation_library(ap.get_animation_library_list()[0])
		src.free()
	return _lib

# Donne à `modele` un lecteur d'animations branché sur la bibliothèque commune.
static func equipe(modele: Node) -> AnimationPlayer:
	var ap := AnimationPlayer.new()
	ap.name = "Mouvements"
	modele.add_child(ap)
	ap.owner = modele
	ap.add_animation_library("", bibliotheque())
	return ap
