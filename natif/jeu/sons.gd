class_name Sons
extends Node
# Sons du jeu : une réserve de haut-parleurs réutilisés, le volume baisse avec la distance au centre de l'écran.

const DOSSIER := "res://sons/"
const NOMS := ["tir", "canon", "explosion", "impact", "choc", "charge", "laser", "pose", "clic", "retire", "tonnerre",
	"a_pist", "a_can", "a_mis", "a_pla", "a_rail", "a_las", "a_volt", "a_arc", "a_bolt", "a_hack", "a_bat", "a_chain", "a_kat", "a_flam", "a_ham", "a_poste",
	"evol", "capture", "alerte"]
# répliques des unités : une voix par faction, 4 phrases par genre (choix, ordre, attaque), fichiers sons/voix/<faction>_<genre>_<n>.ogg
const GENRES := ["choix", "ordre", "attaque"]
var repliques := {}
var parleur: AudioStreamPlayer
var t_parle := -9.0
var derniere := ""
var voix_on := true
# musiques : la principale, celle du tour par tour, celle d'un avant-poste assailli ; une seule s'entend, fondu entre elles
var musiques := {}
var ambiance := "musique"
var t_assaut := 0.0
var flux := {}
var voix: Array = []
var dernier := {}
var musique: AudioStreamPlayer
var pluie: AudioStreamPlayer
var vent: AudioStreamPlayer
var bourdon: AudioStreamPlayer
var t_tonnerre := 12.0
var centre := Vector3.ZERO           # point regardé par la caméra
var actif := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NOMS: flux[n] = load(DOSSIER + n + ".ogg")
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		voix.append(p)
	for f in ["crazy", "priest", "tough", "yakuza"]:
		for g in GENRES:
			var l: Array = []
			for i in 4:
				var ch := "%svoix/%s_%s_%d.ogg" % [DOSSIER, f, g, i + 1]
				if ResourceLoader.exists(ch): l.append(load(ch))
			repliques[f + "_" + g] = l
	parleur = AudioStreamPlayer.new()
	add_child(parleur)
	musique = _boucle("musique", -15.0)
	musiques["musique"] = musique
	for n in ["m_tactique", "m_assaut"]:
		if ResourceLoader.exists(DOSSIER + n + ".ogg"):
			musiques[n] = _boucle(n, -60.0)
			(musiques[n] as AudioStreamPlayer).stream_paused = true
	# ambiance : la pluie était presque inaudible (enregistrée très bas), remontée ; vent et bourdon de la ville en fond
	pluie = _boucle("pluie", -13.0)
	vent = _boucle("vent", -19.0)
	bourdon = _boucle("bourdon", -15.0)

func _process(dt: float) -> void:
	# fondu des musiques (même en pause, pour le tour par tour)
	if actif:
		for n in musiques:
			var p: AudioStreamPlayer = musiques[n]
			var but := -15.0 if n == ambiance else -60.0
			if n == ambiance and p.stream_paused:
				p.stream_paused = false
				if n != "musique": p.seek(0.0)
			p.volume_db = move_toward(p.volume_db, but, dt * (40.0 if but > p.volume_db else 22.0))
			if n != ambiance and p.volume_db <= -59.0 and not p.stream_paused: p.stream_paused = true
	if t_assaut > 0.0:
		t_assaut -= dt
		if t_assaut <= 0.0 and ambiance == "m_assaut": ambiance = "musique"
	if not actif or get_tree().paused: return
	t_tonnerre -= dt
	if t_tonnerre <= 0.0:
		t_tonnerre = randf_range(22.0, 55.0)
		joue("tonnerre", null, randf_range(-9.0, -3.0), 1.0, randf_range(0.7, 1.1))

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
	for n in musiques: (musiques[n] as AudioStreamPlayer).stream_paused = not oui or n != ambiance
	pluie.stream_paused = not oui
	vent.stream_paused = not oui
	bourdon.stream_paused = not oui

# Joue un son. `ou` = position dans le monde (null = son d'interface, toujours plein volume).
func joue(nom: String, ou = null, db := 0.0, ecart := 0.07, ton := 1.0) -> void:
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
			p.pitch_scale = ton * randf_range(0.93, 1.07)
			p.play()
			return

# Fait parler une unité de la faction `fac`. Une seule voix à la fois, pas deux fois la même phrase de suite,
# et un silence minimal entre deux répliques pour ne pas lasser (plus long pour une simple sélection).
func parle(fac: String, genre: String) -> void:
	if not actif or not voix_on: return
	var l: Array = repliques.get(fac + "_" + genre, [])
	if l.is_empty(): return
	var t := Time.get_ticks_msec() / 1000.0
	if t - t_parle < (4.0 if genre == "choix" else 2.2): return
	if parleur.playing and genre == "choix": return
	var i := randi() % l.size()
	var cle := "%s_%s_%d" % [fac, genre, i]
	if cle == derniere: i = (i + 1) % l.size()
	derniere = "%s_%s_%d" % [fac, genre, i]
	t_parle = t
	parleur.stream = l[i]
	parleur.volume_db = -3.0
	parleur.play()
	if OS.has_environment("LZ_SHOT"): print("voix ", derniere)

# Change de musique : "musique", "m_tactique" ou "m_assaut".
func joue_musique(nom: String) -> void:
	if musiques.has(nom): ambiance = nom

# Un avant-poste du joueur tire, ou le joueur en assaille un : musique d'assaut tant que ça dure (12 s après le dernier tir).
func assaut() -> void:
	if ambiance == "m_tactique" or not musiques.has("m_assaut"): return
	ambiance = "m_assaut"
	t_assaut = 12.0
