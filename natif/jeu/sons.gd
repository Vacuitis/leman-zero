class_name Sons
extends Node
# Sons du jeu : une réserve de haut-parleurs réutilisés, le volume baisse avec la distance au centre de l'écran.

const DOSSIER := "res://sons/"
const NOMS := ["tir", "canon", "explosion", "impact", "choc", "charge", "laser", "pose", "clic", "retire"]
var flux := {}
var voix: Array = []
var dernier := {}
var musique: AudioStreamPlayer
var pluie: AudioStreamPlayer
var centre := Vector3.ZERO           # point regardé par la caméra
var actif := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NOMS: flux[n] = load(DOSSIER + n + ".ogg")
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		voix.append(p)
	musique = _boucle("musique", -15.0)
	pluie = _boucle("pluie", -20.0)

func _boucle(nom: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(DOSSIER + nom + ".ogg")
	s.loop = true
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play()
	return p

func regle(oui: bool) -> void:
	actif = oui
	musique.stream_paused = not oui
	pluie.stream_paused = not oui

# Joue un son. `ou` = position dans le monde (null = son d'interface, toujours plein volume).
func joue(nom: String, ou = null, db := 0.0, ecart := 0.07) -> void:
	if not actif or not flux.has(nom): return
	var t := Time.get_ticks_msec() / 1000.0
	if t - float(dernier.get(nom, -9.0)) < ecart: return
	if ou != null:
		var d: float = (ou as Vector3).distance_to(centre)
		if d > 90.0: return
		db -= d * 0.28
	dernier[nom] = t
	for p in voix:
		if not (p as AudioStreamPlayer).playing:
			p.stream = flux[nom]
			p.volume_db = db - 6.0
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return
