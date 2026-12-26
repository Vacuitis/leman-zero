class_name Robot
extends Node3D
# Une unité animée : patrouille en courant, ou tient sa position et tire.

var anim: AnimationPlayer
var skel: Skeleton3D
var os_main := -1
var chemin := PackedVector3Array()
var etape := 0
var vitesse := 4.3
var combat := false
var vise := Vector3.ZERO
var recharge := 0.0
var cadence := 0.9
var couleur := Color.CYAN
var demo: Node
var clip_cours := "running_gun"
var clip_tir := "Idlecombat"
var hauteur_tir := 1.2
var gros := false
var courant := ""

func _trouve(n: Node) -> void:
	if n is AnimationPlayer and anim == null: anim = n
	if n is Skeleton3D and skel == null: skel = n
	for c in n.get_children(): _trouve(c)

func _clip(nom: String) -> String:
	if anim == null: return ""
	if anim.has_animation(nom): return nom
	if anim.has_animation(nom + "-cycle"): return nom + "-cycle"
	return ""

func installe(modele: Node3D, col: Color, d: Node) -> void:
	demo = d
	couleur = col
	add_child(modele)
	_trouve(modele)
	if skel: os_main = skel.find_bone("hand.R")
	for nom in [clip_cours, clip_tir]:
		var c := _clip(nom)
		if c != "": anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	recharge = randf() * cadence

func joue(nom: String, vit := 1.0) -> void:
	var c := _clip(nom)
	if c == "" or courant == c: return
	courant = c
	anim.play(c, 0.3, vit)
	anim.seek(randf() * anim.get_animation(c).length)

func bouche() -> Vector3:
	if skel and os_main >= 0:
		return skel.global_transform * skel.get_bone_global_pose(os_main).origin
	return global_position + Vector3(0, hauteur_tir, 0) + global_transform.basis.z * 1.2

func _tourne(vers: Vector3, dt: float, k := 8.0) -> void:
	var d := vers - global_position
	d.y = 0
	if d.length() < 0.01: return
	var a := atan2(d.x, d.z)
	rotation.y = lerp_angle(rotation.y, a, clampf(dt * k, 0, 1))

func _process(dt: float) -> void:
	if combat:
		joue(clip_tir)
		_tourne(vise, dt)
		recharge -= dt
		if recharge <= 0.0:
			recharge = cadence * randf_range(0.7, 1.4)
			var b := bouche()
			var c := vise + Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.6), randf_range(-0.6, 0.6))
			demo.call("tir", b, c, couleur, gros)
	elif chemin.size() > 0:
		joue(clip_cours)
		var but := chemin[etape]
		var d := but - global_position
		d.y = 0
		if d.length() < 0.6:
			etape = (etape + 1) % chemin.size()
		else:
			_tourne(but, dt, 5.0 if not gros else 1.5)
			global_position += global_transform.basis.z * vitesse * dt
