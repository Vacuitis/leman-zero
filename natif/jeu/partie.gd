class_name Partie
extends Node3D
# Une partie : fait tourner les règles (Sim) 20 fois par seconde dans un fil à part,
# montre le résultat (unités, bâtiments, tirs) et transmet les ordres donnés au doigt.

const Q := "res://tiers/quaternius/"
const TPS := "res://tiers/tps/"
const COUL := {"crazy": Color(1.0, 0.45, 0.08), "priest": Color(0.2, 0.6, 1.0), "tough": Color(0.45, 1.0, 0.2), "yakuza": Color(1.0, 0.15, 0.6)}
const HUMAIN := {"crazy": "Punk", "priest": "Swat", "tough": "Worker", "yakuza": "Suit"}
const MESHY := "res://tiers/meshy/"
const MELEE := ["chain", "bat", "kat", "ham"]
# Modèles des engins : fichier, longueur en mètres, correction de cap, hauteur de vol.
const ENGINS := {
	"drone": ["drone", 2.0, PI / 2, 0.0],
	"moto": ["moto", 1.9, PI / 2, 0.0],
	"flammeuse": ["flammeuse", 2.1, PI / 2, 0.0],
	"frelon": ["frelon", 2.6, 0.0, 3.2],
	"mortier": ["mortier", 3.0, PI / 2, 0.0],
	"char": ["char", 3.3, PI / 2, 0.0],
	"gardien": ["gardien", 3.6, 0.0, 0.0],
	"sentinelle": ["sentinelle", 1.7, 0.0, 1.3],
}
const SANS_TEINTE := ["flammeuse", "gardien", "sentinelle"]

var S: Sim
var monde: Monde
var cam: CamRTS
var sons: Sons
var voix: Voix
var groupes: Array = [[], []]      # deux groupes d'armée pour les ordres vocaux
var hud: Hud
var opts := {}
var E := 2.0
var moi := 0
var tache := -1
var acc := 0.0
var t_sync := 0.0
var pause := false
var fini := false
var postes_vus: Array = []     # affichage des avant-postes, dans l'ordre de S.postes
var selp := -1                # avant-poste choisi au doigt
var vus := {}                 # id -> fiche d'affichage
var file_ordres: Array = []
var sel: Array = []           # unités choisies
var selb := 0                 # bâtiment choisi
var mode := ""                # "", "pose", "iem", "ultime", "leurre", "zone"
var pose_t := ""
var pose_c := Vector2i.ZERO
var pose_ok := ""
var fantome: MeshInstance3D
var cible_sab := 0
var assaut := true
var mm_anneau: MultiMesh
var mm_barre: MultiMesh
var n_feux := 0
var mm_grade: MultiMesh      # chevrons dorés au-dessus des unités et bâtiments de niveau 2 et 3
var mat_or: StandardMaterial3D
var mats := {}
var n_eclairs := 0
var n_etinc := 0
var Vmoi := PackedByteArray()
var touche := {}
var dernier_tap := {"id": 0, "t": 0.0}
var zone_a := Vector2.ZERO
var zone_b := Vector2.ZERO
var zone_on := false
var qualite := 2
var auto_q := true
var essai_baisse := 0          # instant de la dernière baisse automatique, à juger 5 s plus tard
var ips_avant_baisse := 0.0
var gel_baisse := 0            # pas de nouvelle baisse avant cet instant
var t_mes := 0.0
var n_mes := 0
var ips := 60.0
var portee_vue := 80.0
var n_lent := 0
var n_vite := 0
var plafond_q := 2
var t_montee := -100000
var diag := ""
var ips_min := 999.0
var t_cpu := 0.0
var t_gpu := 0.0
var t_proc := 0.0
var jeu_somme := 0.0
var jeu_pointe := 0.0
var jeu_moy := 0.0
var jeu_max := 0.0
var pluie: GPUParticles3D
var marques: Array = []
var hud_sale := true
var pas_ms := 0.0
var tactique: Tactique = null
var fil := Thread.new()
var sem := Semaphore.new()
var verrou := Mutex.new()
var pas_fini := false
var fil_stop := false

func _ready() -> void:
	var o := opts
	var camps: Array = o.get("fac", ["crazy", "priest"])
	if OS.get_environment("LZ_AUTO") != "":
		o["auto"] = []
		for i in camps.size(): o["auto"].append("normal")
	var garde := {}
	if o.get("charge", false) and FileAccess.file_exists(SAUVEGARDE):
		var fa := FileAccess.open(SAUVEGARDE, FileAccess.READ)
		var v = fa.get_var()
		fa.close()
		if v is Dictionary and v.has("sim"):
			S = Sim.charge(v.sim)
			if S != null: garde = v
	if S == null:
		S = Sim.create({"n": camps.size(), "seed": o.get("seed", randi() % 100000), "fac": camps, "lvl": o.get("lvl", "normal"), "auto": o.get("auto", []), "ech": o.get("ech", 1.0)})
	if OS.get_environment("LZ_NIV") != "":
		for c in S.niv.size():
			for k in S.niv[c]: S.niv[c][k] = int(OS.get_environment("LZ_NIV"))
			S.lv[c] = int(OS.get_environment("LZ_NIV"))
	if OS.get_environment("LZ_TOUT") != "":
		var tout := PackedByteArray()
		tout.resize(S.N * S.N)
		tout.fill(1)
		S.expl[moi] = tout
		S.vis[moi] = tout
	monde = Monde.new()
	add_child(monde)
	monde.prepare(S)
	E = Monde.E
	cam = CamRTS.new()
	cam.visite = false
	cam.limite = S.N * E / 2.0
	cam.dist = 27.0
	cam.lacet = 0.0
	cam.tangage = 0.92
	add_child(cam)
	var p0 = S.start[moi]
	cam.cible = monde.w(p0.x, p0.y)
	cam.cible.y = 0
	if garde.has("cam"):
		cam.cible = garde.cam[0]
		cam.dist = garde.cam[1]
		cam.lacet = garde.cam[2]
	if OS.get_environment("LZ_VILLE") != "" and not monde.quartiers.is_empty():
		var q: Array = monde.quartiers[int(OS.get_environment("LZ_VILLE")) % monde.quartiers.size()]
		cam.cible = monde.w(q[q.size() / 2] % S.N, q[q.size() / 2] / S.N) * Vector3(1, 0, 1)
		print("essai quartiers ", monde.quartiers.size(), " tailles ", monde.quartiers.map(func(c): return c.size()))
	_postes_cree()
	for L in monde.lieux:
		var g := _unite("gardien", moi)
		(g.n as Node3D).position = Vector3(3.2, 0, 3.4)
		(g.n as Node3D).rotation.y = 0.8
		(L.n as Node3D).add_child(g.n)
		_joue(g, "idle")
		L["garde"] = g.n
	if OS.get_environment("LZ_POSTE") != "" and not S.postes.is_empty():      # essai : « n » centre la caméra, « n,niveau » le donne au joueur
		var ap := OS.get_environment("LZ_POSTE").split(",")
		var Pe: Dictionary = S.postes[int(ap[0])]
		if ap.size() > 1:
			Pe.s = moi
			Pe.lv = int(ap[1])
			Pe.hp = S.poste_pv_max(Pe) * 0.7
			_poste_maj(int(ap[0]))
			selp = int(ap[0])
		cam.cible = monde.w(Pe.x, Pe.y) * Vector3(1, 0, 1)
	if OS.get_environment("LZ_POI") != "" and not S.pois.is_empty():
		cam.cible = monde.w(S.pois[int(OS.get_environment("LZ_POI"))].x, S.pois[int(OS.get_environment("LZ_POI"))].y) * Vector3(1, 0, 1)
	_marqueurs()
	_pluie()
	_fantome()
	sons = Sons.new()
	add_child(sons)
	voix = Voix.new()
	add_child(voix)
	voix.entendu.connect(_voix)
	voix.etat.connect(func(m: String) -> void: hud.dit(m))
	if OS.get_environment("LZ_VOIX") != "": get_tree().create_timer(2.0).timeout.connect(func() -> void: _voix(OS.get_environment("LZ_VOIX")))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	hud = Hud.new()
	hud.partie = self
	add_child(hud)
	Vmoi = S.vis[moi]
	var av := int(OS.get_environment("LZ_AVANCE")) if OS.get_environment("LZ_AVANCE") != "" else 0
	for i in av:
		S.step()
		if i < av - 1: S.ev.clear()
	_apres_pas()
	fil.start(_fil_boucle)
	regle_qualite(2)
	if OS.get_environment("LZ_SHOT") != "": _capture()

const SAUVEGARDE := "user://partie.sav"
var t_garde := 0.0

# Écrit la partie sur le téléphone : à la pause, toutes les minutes, et quand l'appli passe à l'arrière-plan.
func sauver() -> void:
	if S == null or fini: return
	if tache != -1:
		for i in 400:
			verrou.lock()
			var f := pas_fini
			verrou.unlock()
			if f: break
			OS.delay_msec(1)
		tache = -1
		_apres_pas()
	if S.over != null or S.gu != null: return
	var fa := FileAccess.open(SAUVEGARDE, FileAccess.WRITE)
	if fa == null: return
	fa.store_var({"sim": S.sauve(), "cam": [cam.cible, cam.dist, cam.lacet]})
	fa.close()
	t_garde = 0.0

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_APPLICATION_PAUSED or quoi == NOTIFICATION_WM_GO_BACK_REQUEST or quoi == NOTIFICATION_WM_CLOSE_REQUEST:
		if fil.is_started(): sauver()
		if quoi == NOTIFICATION_APPLICATION_PAUSED and not pause and not fini and hud != null: action("pause")

func _exit_tree() -> void:
	fil_stop = true
	sem.post()
	fil.wait_to_finish()

# ---------- matériaux et petits outils ----------
func mat_neon(col: Color, force := 5.0) -> StandardMaterial3D:
	var k := "n%s%.1f" % [col.to_html(), force]
	if not mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = force
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mats[k] = m
	return mats[k]

func mat_metal(col := Color(0.16, 0.18, 0.24)) -> StandardMaterial3D:
	var k := "m" + col.to_html()
	if not mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = 0.75
		m.roughness = 0.42
		m.normal_enabled = true
		m.normal_texture = load("res://tiers/ph/sol/hangar_concrete_floor_nor_gl_2k.jpg")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.35, 0.35, 0.35)
		mats[k] = m
	return mats[k]

func _boite_aabb(n: Node, xf: Transform3D, acc0: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		if acc0.is_empty(): acc0.append(a)
		else: acc0[0] = (acc0[0] as AABB).merge(a)
	for c in n.get_children():
		if c is Node3D: _boite_aabb(c, xf * (c as Node3D).transform, acc0)

func _trouve(n: Node, classe: String) -> Node:
	if n.is_class(classe): return n
	for c in n.get_children():
		var r := _trouve(c, classe)
		if r: return r
	return null

func _clip(ap: AnimationPlayer, noms: Array) -> String:
	if ap == null: return ""
	var l := ap.get_animation_list()
	for n in noms:
		for a in l:
			if a == n or a == n + "-cycle" or String(a).ends_with("|" + n): return a
	return ""

func forme(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, ombre := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not ombre: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func boite(parent: Node3D, taille: Vector3, pos: Vector3, mat: Material, ombre := true) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = taille
	return forme(parent, b, pos, mat, ombre)

func cyl(parent: Node3D, r: float, haut: float, pos: Vector3, mat: Material, r2 := -1.0, ombre := true) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if r2 < 0 else r2
	c.height = haut
	c.radial_segments = 14
	c.rings = 1
	return forme(parent, c, pos, mat, ombre)

func enseigne(parent: Node3D, texte: String, pos: Vector3, col: Color, taille := 120) -> Label3D:
	var l := Label3D.new()
	l.text = texte
	l.font_size = taille
	l.pixel_size = 0.008
	l.modulate = col * 2.2
	l.outline_size = 0
	l.shaded = false
	l.double_sided = true
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	parent.add_child(l)
	return l

func lampe(parent: Node3D, pos: Vector3, col: Color, portee := 8.0, energie := 2.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.omni_range = portee * 0.85      # portée réduite : les lampes sont l'effet le plus coûteux mesuré (un tiers de l'image)
	l.light_energy = energie * 1.15
	l.omni_attenuation = 1.3
	parent.add_child(l)
	return l

# ---------- bâtiments ----------
func _conteneur(parent: Node3D, nom: String, longueur: float, pos: Vector3, lacet := 0.0) -> Vector3:
	var n := monde.kit.piece(nom)
	var tz: Vector3 = n.get_meta("taille")
	var e := longueur / maxf(tz.x, tz.z)
	n.scale = Vector3.ONE * e
	n.position = pos
	n.rotation.y = lacet
	parent.add_child(n)
	return tz * e

# Pose un modèle fabriqué (tiers/meshy) centré, au sol, à la largeur voulue. `enfonce` : part de la hauteur enterrée (dalle du modèle).
# La tourelle fabriquée est d'un seul bloc : on la coupe à l'horizontale, le socle reste fixe
# et seule la tête (canons) pivote. Renvoie le nœud qui tourne.
const COUPE_TOURELLE := 0.17
var _tourelle_coupee: Array = []
func _coupe_tourelle(corps: Node3D, piv: Node3D) -> Node3D:
	var trouves := piv.find_children("*", "MeshInstance3D", true, false)
	if trouves.is_empty(): return piv
	var mi: MeshInstance3D = trouves[0]
	if _tourelle_coupee.is_empty():
		var arr := mi.mesh.surface_get_arrays(0)
		var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var bas := PackedInt32Array()
		var haut := PackedInt32Array()
		for i in range(0, I.size(), 3):
			var dessus := P[I[i]].y > COUPE_TOURELLE and P[I[i + 1]].y > COUPE_TOURELLE and P[I[i + 2]].y > COUPE_TOURELLE
			if dessus:
				haut.append(I[i]); haut.append(I[i + 1]); haut.append(I[i + 2])
			else:
				bas.append(I[i]); bas.append(I[i + 1]); bas.append(I[i + 2])
		if haut.size() < 300 or bas.size() < 300: return piv
		for idx in [bas, haut]:
			var a2 := arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = idx
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			am.surface_set_material(0, mi.mesh.surface_get_material(0))
			_tourelle_coupee.append(am)
	var mat0 := mi.get_surface_override_material(0)
	mi.mesh = _tourelle_coupee[0]
	mi.set_surface_override_material(0, mat0)
	var tete := Node3D.new()
	tete.transform = piv.transform
	corps.add_child(tete)
	var m2 := MeshInstance3D.new()
	m2.mesh = _tourelle_coupee[1]
	m2.material_override = mi.material_override
	m2.set_surface_override_material(0, mat0)
	tete.add_child(m2)
	var rel := Transform3D()
	var q: Node = mi
	while q != piv and q != null:
		rel = (q as Node3D).transform * rel
		q = q.get_parent()
	m2.transform = rel
	return tete

func _meshy(parent: Node3D, nom: String, largeur: float, p := Vector3.ZERO, cap := 0.0, enfonce := 0.0, sombre := 0.38, haut_max := 0.0) -> Vector3:
	var src: Node3D = (load(MESHY + nom + ".glb") as PackedScene).instantiate()
	var acc0: Array = []
	_boite_aabb(src, Transform3D(), acc0)
	var bo: AABB = acc0[0]
	var e := largeur / maxf(bo.size.x, bo.size.z)
	if haut_max > 0.0: e = minf(e, haut_max / bo.size.y)      # une tour très haute cacherait les unités derrière elle
	var piv := Node3D.new()
	src.scale = Vector3.ONE * e
	src.position = Vector3(-bo.get_center().x * e, -bo.position.y * e - bo.size.y * e * enfonce, -bo.get_center().z * e)
	piv.add_child(src)
	piv.position = p
	piv.rotation.y = cap
	# un peu assombri : sous la lumière forte du jeu, les textures claires sortaient délavées
	_teinte(src, Color(0.10, 0.10, 0.16), sombre, _cache_teinte("bat" if sombre > 0.3 else "bat_clair"))
	_vif(src, 0.3)
	piv.set_meta("meshy", [nom, largeur, p, cap, enfonce])
	parent.add_child(piv)
	return bo.size * e

# Si un vrai modèle existe pour ce niveau (fichier <nom>_n2.glb ou <nom>_n3.glb), il remplace
# celui du bâtiment. Renvoie vrai dans ce cas : l'habillage simple (mâts, anneau) devient inutile.
func _modele_de_niveau(f: Dictionary, nv: int) -> bool:
	var corps: Node3D = f.corps
	for c in corps.get_children():
		if not c.has_meta("meshy"): continue
		var a: Array = c.get_meta("meshy")
		var base: String = a[0]
		if base.ends_with("_n2") or base.ends_with("_n3"): base = base.substr(0, base.length() - 3)
		var voulu: String = base if nv <= 1 else "%s_n%d" % [base, nv]
		if not ResourceLoader.exists(MESHY + voulu + ".glb"): return a[0] != base
		if voulu == a[0]: return nv > 1
		var rang := c.get_index()
		corps.remove_child(c)
		c.queue_free()
		# les modèles de niveau ont souvent une dalle large : on les agrandit, et le niveau se voit aussi à la taille
		if not f.has("larg0"): f["larg0"] = a[1]
		var taille := _meshy(corps, voulu, f.larg0 * (1.0 if nv <= 1 else (1.12 if nv == 2 else 1.22)), a[2], a[3], a[4], 0.38 if nv <= 1 else 0.22, f.larg0 * 1.45)
		corps.move_child(corps.get_child(corps.get_child_count() - 1), rang)
		f.haut = maxf(f.haut, taille.y + 0.6)
		return nv > 1
	return false

func _faction_de(col: Color) -> String:
	for k in COUL:
		if (COUL[k] as Color).is_equal_approx(col): return k
	return "crazy"

func _batiment(t: String, col: Color) -> Dictionary:
	var r := Node3D.new()
	var corps := Node3D.new()
	r.add_child(corps)
	var f := {"n": r, "corps": corps, "tour": null, "haut": 3.0, "neons": [], "vol": 0.0, "humain": false, "ap": null, "clips": {}}
	var metal := mat_metal()
	var neon := mat_neon(col, 4.0)
	var z: int = Sim.T[t].size
	var L := z * E
	var fac_b := _faction_de(col)
	# dalle de fondation, liseré aux couleurs du camp
	boite(corps, Vector3(L * 0.96, 0.24, L * 0.96), Vector3(0, 0.06, 0), mat_metal(Color(0.10, 0.11, 0.15)), false)
	for k in 4:
		var a := k * PI / 2
		var b := boite(corps, Vector3(L * 0.9, 0.07, 0.07), Vector3(sin(a), 0, cos(a)) * L * 0.47 + Vector3(0, 0.2, 0), neon, false)
		b.rotation.y = a
		f.neons.append(b)
	if t == "noyau":
		var tn := _meshy(corps, "noyau_" + fac_b, L * 0.98, Vector3(0, 0.1, 0), 0.0, 0.02)
		lampe(corps, Vector3(0, 2.5, 0), Monde.CYAN, 14.0, 4.5)
		lampe(corps, Vector3(0, 6.0, 0), col, 13.0, 2.5)
		for k in 4: mat_lumineux(corps, Vector3(cos(k * PI / 2 + PI / 4), 0, sin(k * PI / 2 + PI / 4)) * L * 0.66 + Vector3(0, 0.15, 0), col, 4.6)
		var mf: StandardMaterial3D = mat_neon(col, 2.0).duplicate()
		mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mf.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mf.albedo_color = Color(col.r, col.g, col.b, 0.3)
		var fa := cyl(corps, 0.16, 40.0, Vector3(0, 22, 0), mf, 0.05, false)
		f.neons.append(fa)
		f.haut = tn.y + 0.8
	elif t == "caserne":
		var tz := _meshy(corps, "caserne_" + fac_b, L * 0.96, Vector3(0, 0.1, 0), 0.0, 0.02)
		f.neons.append(enseigne(corps, "CASERNE", Vector3(0, tz.y + 0.9, 0), col, 90))
		lampe(corps, Vector3(0, 2.6, 2.4), col, 9.0, 2.6)
		mat_lumineux(corps, Vector3(-L * 0.44, 0.15, L * 0.44), col)
		mat_lumineux(corps, Vector3(L * 0.44, 0.15, L * 0.44), col)
		f.haut = tz.y + 1.6
	elif t == "usine":
		var tz := _meshy(corps, "usine_" + fac_b, L * 0.96, Vector3(0, 0.1, 0), 0.0, 0.02)
		f.neons.append(enseigne(corps, "USINE", Vector3(0, tz.y + 1.0, 0), col, 110))
		lampe(corps, Vector3(0, 3.2, 3.2), col, 11.0, 3.0)
		mat_lumineux(corps, Vector3(-L * 0.46, 0.15, L * 0.46), col, 4.2)
		mat_lumineux(corps, Vector3(L * 0.46, 0.15, L * 0.46), col, 4.2)
		mat_lumineux(corps, Vector3(L * 0.46, 0.15, -L * 0.46), col, 4.2)
		f.haut = tz.y + 1.8
	elif t == "raffinerie":
		var tr := _meshy(corps, "raffinerie", L * 0.96, Vector3(0, 0.1, 0), 0.0, 0.02)
		f.neons.append(enseigne(corps, "LUMEN", Vector3(0, tr.y + 0.9, 0), Monde.CYAN, 90))
		lampe(corps, Vector3(0, 2.6, 1.6), Monde.CYAN, 11.0, 3.0)
		mat_lumineux(corps, Vector3(-L * 0.45, 0.15, L * 0.45), Monde.CYAN)
		mat_lumineux(corps, Vector3(L * 0.45, 0.15, L * 0.45), col)
		fumee(corps, Vector3(0, tr.y + 0.4, -0.7), Color(0.4, 0.9, 1.0), 1.5)
		f.haut = tr.y + 1.6
	elif t == "tourelle":
		cyl(corps, 0.62, 1.0, Vector3(0, 0.6, 0), metal, 0.48)
		_meshy(corps, "tourelle", 2.2, Vector3(0, 1.05, 0))
		var socle: Node3D = corps.get_child(corps.get_child_count() - 1)
		f.neons.append(cyl(corps, 0.66, 0.08, Vector3(0, 1.05, 0), neon, -1.0, false))
		f.tour = _coupe_tourelle(corps, socle)
		f.haut = 2.6
	_fond(corps, f)
	return f

# Fond les petites pièces fixes d'un bâtiment (dalle, liserés, mâts, cuves...) en deux objets : les néons,
# qui clignotent quand le bâtiment est saboté, et le reste. Mesuré chez Nico le 28.12 : 1 796 objets
# en vue large sur sa base, dont 20 à 40 par bâtiment ; chaque objet coûte à la carte graphique.
# Les modèles fabriqués, la tête de tourelle et les pièces animées (repère « anime ») restent à part.
func _fond(racine: Node3D, f: Dictionary) -> void:
	var lots := [{}, {}]      # [fixe, néons] : matériau -> SurfaceTool
	var a_retirer: Array = []
	var pile: Array = [[racine, Transform3D()]]
	while not pile.is_empty():
		var q: Array = pile.pop_back()
		for c in (q[0] as Node).get_children():
			if not (c is Node3D) or c.has_meta("meshy") or c.has_meta("anime") or c == f.get("tour") or c.has_meta("fondu"): continue
			var t: Transform3D = (q[1] as Transform3D) * (c as Node3D).transform
			if c is MeshInstance3D:
				var mi := c as MeshInstance3D
				if mi.mesh == null or mi.get_child_count() > 0 or mi.skeleton != NodePath("") and mi.skin != null: continue
				var lot: Dictionary = lots[1 if f.neons.has(mi) else 0]
				for i in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(i)
					if not lot.has(mat):
						var st := SurfaceTool.new()
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						lot[mat] = st
					(lot[mat] as SurfaceTool).append_from(mi.mesh, i, t)
				a_retirer.append(mi)
			elif c.get_class() == "Node3D": pile.append([c, t])
	if a_retirer.size() < 3: return
	for k in 2:
		var lot: Dictionary = lots[k]
		if lot.is_empty(): continue
		var am := ArrayMesh.new()
		for mat in lot:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (lot[mat] as SurfaceTool).commit_to_arrays())
			am.surface_set_material(am.get_surface_count() - 1, mat)
		var m := MeshInstance3D.new()
		m.mesh = am
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("fondu", true)
		racine.add_child(m)
		if k == 1: f.neons.append(m)
	for mi in a_retirer:
		f.neons.erase(mi)
		(mi as Node).get_parent().remove_child(mi)
		(mi as Node).queue_free()

var _tex_rond: GradientTexture2D
func _rond() -> GradientTexture2D:
	if _tex_rond != null: return _tex_rond
	_tex_rond = GradientTexture2D.new()
	var g0 := Gradient.new()
	g0.set_color(0, Color(1, 1, 1, 1))
	g0.set_color(1, Color(1, 1, 1, 0))
	_tex_rond.gradient = g0
	_tex_rond.fill = GradientTexture2D.FILL_RADIAL
	_tex_rond.fill_from = Vector2(0.5, 0.5)
	_tex_rond.fill_to = Vector2(1.0, 0.5)
	_tex_rond.width = 64
	_tex_rond.height = 64
	return _tex_rond

var _tex_plein: GradientTexture2D
func _rond_plein() -> GradientTexture2D:
	if _tex_plein != null: return _tex_plein
	var gb := Gradient.new()
	gb.set_color(0, Color(1, 1, 1, 1))
	gb.add_point(0.55, Color(1, 1, 1, 0.9))
	gb.set_color(2, Color(1, 1, 1, 0))
	_tex_plein = GradientTexture2D.new()
	_tex_plein.gradient = gb
	_tex_plein.fill = GradientTexture2D.FILL_RADIAL
	_tex_plein.fill_from = Vector2(0.5, 0.5)
	_tex_plein.fill_to = Vector2(1.0, 0.5)
	_tex_plein.width = 128
	_tex_plein.height = 128
	return _tex_plein

func fumee(parent: Node3D, p: Vector3, col: Color, taille := 1.8, opacite := 0.25, nombre := 14, dense := false) -> void:
	_rond()
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0.25, 1, 0.1)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0.4, 0.25, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var cs := Curve.new()
	cs.add_point(Vector2(0, 0.25))
	cs.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = cs
	pm.scale_curve = ct
	var gr := Gradient.new()
	gr.set_color(0, Color(col.r, col.g, col.b, 0.0))
	gr.add_point(0.15, Color(col.r, col.g, col.b, opacite))
	gr.set_color(2, Color(col.r, col.g, col.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(taille, taille)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _rond_plein() if dense else _tex_rond
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	g.draw_pass_1 = q
	g.amount = nombre
	g.lifetime = 4.0
	g.preprocess = 4.0
	g.position = p
	g.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)

# Mât d'éclairage : un tube de néon vertical et sa lumière, pour que la base brille dans la nuit.
func mat_lumineux(parent: Node3D, p: Vector3, col: Color, haut := 3.4) -> void:
	cyl(parent, 0.06, haut, p + Vector3(0, haut / 2, 0), mat_metal(Color(0.08, 0.08, 0.1)), -1.0, false)
	cyl(parent, 0.09, haut * 0.45, p + Vector3(0, haut * 0.75, 0), mat_neon(col, 5.0), -1.0, false)

func _nomme(n: Node, bout: String) -> Node3D:
	if String(n.name).ends_with(bout) and n is Node3D: return n
	for c in n.get_children():
		var r := _nomme(c, bout)
		if r: return r
	return null

func _sans_collision(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D or c is CollisionShape3D:
			n.remove_child(c)
			c.free()
		else: _sans_collision(c)

# ---------- unités ----------
func _teinte(n: Node, col: Color, force: float, cache: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m is StandardMaterial3D:
				if not cache.has(m):
					var d: StandardMaterial3D = m.duplicate()
					d.albedo_color = (m as StandardMaterial3D).albedo_color.lerp(col, force)
					if d.emission_enabled:
						d.emission = col
						d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						d.emission_energy_multiplier = 5.0
					d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
					cache[m] = d
				mi.set_surface_override_material(s, cache[m])
	for c in n.get_children(): _teinte(c, col, force, cache)

func _arme(t: String, col: Color) -> Node3D:
	var a := Node3D.new()
	var w: String = Sim.T[t].w
	var neon := mat_neon(col, 5.0)
	var sombre := mat_metal(Color(0.08, 0.08, 0.1))
	if w == "bat": cyl(a, 0.035, 0.95, Vector3(0, 0.42, 0), mat_metal(Color(0.5, 0.5, 0.55)), 0.06, false)
	elif w == "ham":
		cyl(a, 0.04, 1.2, Vector3(0, 0.5, 0), sombre, -1.0, false)
		boite(a, Vector3(0.42, 0.26, 0.26), Vector3(0, 1.1, 0), mat_metal(Color(0.5, 0.5, 0.55)), false)
	elif w == "chain" or w == "volt": cyl(a, 0.025, 1.3, Vector3(0, 0.6, 0), neon, -1.0, false)
	elif w == "kat": boite(a, Vector3(0.02, 1.05, 0.06), Vector3(0, 0.55, 0), neon, false)
	elif w == "rail":
		boite(a, Vector3(0.07, 1.25, 0.09), Vector3(0, 0.45, 0), sombre, false)
		boite(a, Vector3(0.03, 1.0, 0.03), Vector3(0.05, 0.55, 0), neon, false)
	elif w == "bolt" or w == "hack":
		cyl(a, 0.025, 1.5, Vector3(0, 0.3, 0), sombre, -1.0, false)
		var s := SphereMesh.new()
		s.radius = 0.11
		s.height = 0.22
		s.radial_segments = 10
		s.rings = 5
		forme(a, s, Vector3(0, 1.1, 0), neon, false)
	else: boite(a, Vector3(0.05, 0.3, 0.09), Vector3(0, 0.12, 0), sombre, false)
	return a

func _unite(t: String, s: int, couleur = null) -> Dictionary:
	var fac: String = S.fac[s]
	var col: Color = COUL[fac] if couleur == null else couleur
	var d: Dictionary = Sim.T.get(t, Sim.T["char"])
	var r := Node3D.new()
	var f := {"n": r, "corps": null, "tour": null, "haut": 1.8, "vol": 0.0, "ap": null, "clips": {}, "humain": false}
	var m: Node3D
	var ap: AnimationPlayer = null
	if ENGINS.has(t):
		var g: Array = ENGINS[t]
		m = (load(MESHY + g[0] + ".glb") as PackedScene).instantiate()
		var acc0: Array = []
		_boite_aabb(m, Transform3D(), acc0)
		var a: AABB = acc0[0]
		var e: float = g[1] / maxf(a.size.x, a.size.z)
		var piv := Node3D.new()
		m.scale = Vector3.ONE * e
		m.position = Vector3(-a.get_center().x * e, -a.position.y * e, -a.get_center().z * e)
		piv.add_child(m)
		piv.rotation.y = g[2]
		m = piv
		f.vol = g[3]
		f.haut = a.size.y * e + 0.3
		ap = _trouve(m, "AnimationPlayer")
		if not (t in SANS_TEINTE): _teinte(m, col, 0.3 if couleur == null else 0.6, _cache_teinte("e" + t + col.to_html()))
	else:
		# Personnages fabriqués pour le jeu (un maillage, un matériau texturé), animés par la bibliothèque commune.
		var commando: bool = t == "explo"
		m = (load(MESHY + (("explo_" + fac) if commando else t) + ".glb") as PackedScene).instantiate()
		var e := 1.25
		if commando: e = 1.5
		elif t == "colosse": e = 1.9
		elif d.req == "lv2": e = 1.4
		elif t == "cogneur": e = 1.38
		m.scale = Vector3.ONE * e
		ap = Anims.equipe(m)
		f.humain = true
		f.haut = 1.9 * e
		if t == "percerail": _teinte(m, col, 0.45, _cache_teinte("pr" + fac))
	_vif(m)
	_ombres(m, qualite >= 2 or not f.humain)
	r.add_child(m)
	f.corps = m
	f.ap = ap
	if ap:
		var rapide: bool = d.sp > 3.0
		f.clips = {
			"move": _clip(ap, ["Sprint" if rapide else "Jog_Fwd", "running_gun", "Run", "Walk", "Tank_Forward"]),
			"idle": _clip(ap, ["Idle", "Idlecombat"]),
			"att": _clip(ap, ["Sword_Attack"] if d.w in MELEE else (["Spell_Simple_Shoot"] if d.w in ["bolt", "hack", "volt"] else ["Pistol_Shoot", "Shoot", "Attack", "Cannon_Fire_Recoil"])),
			"mort": _clip(ap, ["Death01", "Death", "Dead"]),
		}
		for k in ["move", "idle"]:
			if f.clips[k] != "": ap.get_animation(f.clips[k]).loop_mode = Animation.LOOP_LINEAR
	return f

# Ravive un modèle fabriqué : ses propres couleurs éclairent un peu (elles sortaient pâles sous la pluie et la nuit).
var _vifs := {}
func _vif(n: Node, force := 0.45) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m0 := mi.get_surface_override_material(i)
			if m0 == null: m0 = mi.mesh.surface_get_material(i)
			if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture != null:
				if not _vifs.has(m0):
					var d: StandardMaterial3D = m0.duplicate()
					d.emission_enabled = true
					d.emission = Color.BLACK       # seule la texture éclaire : une couleur blanche ici blanchirait tout
					d.emission_texture = d.albedo_texture
					d.emission_energy_multiplier = force * 0.7
					# carte de lumière fabriquée par outils/emi.py : néons, yeux et flammes brillent, le reste à peine
					var ch_emi: String = d.albedo_texture.resource_path.get_basename() + "_emi.webp"
					if ResourceLoader.exists(ch_emi):
						d.emission_texture = load(ch_emi)
						d.emission_energy_multiplier = 2.4
					_vifs[m0] = d
				mi.set_surface_override_material(i, _vifs[m0])
	for c in n.get_children(): _vif(c, force)

# Le bombardier de la frappe ultime : il arrive pendant l'alerte, passe au-dessus de la cible au moment de la frappe, puis s'éloigne.
func _bombardier(x: float, y: float) -> void:
	var b := monde.meshy("bombardier", 15.0, false, 0.0, true)
	var c := monde.w(x, y, 7.5)      # assez bas pour rester sous la caméra
	var dir := Vector3(1, 0, 0.25).normalized()
	b.position = c - dir * 170.0
	b.rotation.y = atan2(dir.x, dir.z)
	add_child(b)
	var tw := b.create_tween()
	tw.tween_property(b, "position", c, Sim.ULT.delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "position", c + dir * 12.0, Sim.ULT.dur)
	tw.tween_property(b, "position", c + dir * 220.0 + Vector3(0, 25, 0), 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.queue_free)

var _teintes := {}
func _cache_teinte(k: String) -> Dictionary:
	if not _teintes.has(k): _teintes[k] = {}
	return _teintes[k]

func _detail(n: Node, biais: float) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).lod_bias = biais
	for c in n.get_children(): _detail(c, biais)

func _ombres(n: Node, oui: bool) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if oui else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _ombres(c, oui)

func _joue(f: Dictionary, k: String, fondu := 0.2, vit := 1.0) -> void:
	if f.ap == null or f.get("clip", "") == k: return
	var c: String = f.clips.get(k, "")
	if c == "":
		if k == "att": return
		c = f.clips.get("idle", "")
		if c == "": return
	f["clip"] = k
	(f.ap as AnimationPlayer).play(c, fondu, vit)
	if k == "move" or k == "idle": (f.ap as AnimationPlayer).seek(randf() * (f.ap as AnimationPlayer).get_animation(c).length)

func _cree(e: Dictionary) -> Dictionary:
	var f: Dictionary
	if e.isb:
		f = _batiment(e.t, COUL[S.fac[e.s]])
		monde.degage(e.tx, e.ty, Sim.T[e.t].size)
	else:
		f = _unite(e.t, e.s)
	f["id"] = e.id
	f["t"] = e.t
	f["s"] = e.s
	f["isb"] = e.isb
	f["z"] = float(Sim.T[e.t].size) if e.isb else float(Sim.T[e.t].r) * 2.0
	f["p0"] = Vector2(e.x, e.y)
	f["p1"] = Vector2(e.x, e.y)
	f["a"] = float(e.a)
	f["a1"] = float(e.a)
	f["ta"] = float(e.ta)
	f["hp"] = 1.0
	f["vu"] = false
	f["connu"] = false
	f["t_att"] = 0.0
	f["mort"] = false
	f["prog"] = 1.0
	f["sab"] = 0
	f["inv"] = false
	_detail(f.n, 0.6)      # modèles de 6 000 à 20 000 triangles : version allégée plus tôt quand ils sont petits à l'écran
	add_child(f.n)
	(f.n as Node3D).position = monde.w(e.x, e.y)
	(f.n as Node3D).visible = false
	vus[e.id] = f
	return f

# ---------- niveaux : ce qui change à l'œil ----------
# Unités : plus grandes à chaque niveau, chevrons dorés au-dessus. Bâtiments : plus hauts,
# mâts lumineux aux angles (niveau 2), puis couronne et anneau holographique (niveau 3).
func _grade(f: Dictionary, nv: int, anime: bool) -> void:
	var n: Node3D = f.n
	if not f.isb:
		var k := 1.0 + 0.09 * (nv - 1)
		n.scale = Vector3(k, k, k)
		if anime and f.get("vu", false): _onde_or(n.position + Vector3(0, 0.2, 0), 0.8)
		return
	var col: Color = COUL[S.fac[f.s]]
	var L: float = f.z * E
	var vrai := _modele_de_niveau(f, nv)
	f["ky"] = 1.0 if vrai else 1.0 + 0.1 * (nv - 1)
	(f.corps as Node3D).scale.x = 1.0 if vrai else 1.0 + 0.04 * (nv - 1)
	(f.corps as Node3D).scale.z = (f.corps as Node3D).scale.x
	var vieux = f.get("grade_n")
	if vieux != null:
		for ne in (vieux as Node3D).get_children(): f.neons.erase(ne)
		(vieux as Node3D).queue_free()
		f["grade_n"] = null
	if vrai:
		if anime and f.get("vu", false): _onde_or(n.position + Vector3(0, 0.4, 0), L * 0.75)
		return
	var g := Node3D.new()
	n.add_child(g)
	f["grade_n"] = g
	var neon := mat_neon(col, 5.0)
	var metal := mat_metal(Color(0.09, 0.10, 0.13))
	var hm: float = L * (0.42 if nv == 2 else 0.62)
	var ep: float = clampf(L * 0.035, 0.09, 0.2)
	for i in 4:
		var c := Vector3((L * 0.47) * (1 if i % 2 == 0 else -1), 0, (L * 0.47) * (1 if i < 2 else -1))
		boite(g, Vector3(ep * 1.6, hm, ep * 1.6), c + Vector3(0, hm / 2.0, 0), metal, false)
		f.neons.append(boite(g, Vector3(ep * 0.9, hm * 0.8, ep * 0.9) + Vector3(ep, 0, ep) * 0.9, c + Vector3(0, hm * 0.55, 0), neon, false))
		f.neons.append(boite(g, Vector3(ep * 2.6, ep * 1.2, ep * 2.6), c + Vector3(0, hm + ep * 0.6, 0), mat_or, false))
	if nv >= 3:
		# liseré doré autour de la dalle et anneau holographique qui tourne au-dessus
		for i in 4:
			var long := Vector3(L * 0.94, ep * 0.7, ep * 0.7) if i < 2 else Vector3(ep * 0.7, ep * 0.7, L * 0.94)
			var ou := Vector3(0, 0.3, L * 0.47 * (1 if i == 0 else -1)) if i < 2 else Vector3(L * 0.47 * (1 if i == 2 else -1), 0.3, 0)
			f.neons.append(boite(g, long, ou, mat_or, false))
		var tm := TorusMesh.new()
		tm.inner_radius = L * 0.36
		tm.outer_radius = L * 0.36 + ep * 0.55
		tm.rings = 28
		tm.ring_segments = 6
		var an := MeshInstance3D.new()
		an.mesh = tm
		an.material_override = neon
		an.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		an.position = Vector3(0, f.haut * f.ky + 0.2, 0)
		an.rotation.x = 0.18
		an.set_meta("anime", true)
		g.add_child(an)
		f.neons.append(an)
		create_tween().bind_node(an).set_loops().tween_property(an, "rotation:y", TAU, 7.0).from(0.0)
	# pièces propres à chaque type de bâtiment, pour que le niveau se lise sans regarder les chiffres
	var H: float = f.haut
	var tt: String = f.get("t", "")
	if tt == "usine":
		# cheminées à l'arrière : deux au niveau 2, trois plus hautes au niveau 3, gueule incandescente
		for i in (2 if nv == 2 else 3):
			var x: float = L * (0.3 - 0.3 * i) if nv == 3 else L * (0.22 - 0.44 * i)
			var hc: float = H * (1.1 if nv == 2 else 1.35 - 0.15 * absf(i - 1.0))
			_cyl(g, L * 0.04, hc, Vector3(x, hc / 2.0, -L * 0.36), mat_metal(Color(0.2, 0.21, 0.25)), 0.72)
			f.neons.append(_cyl(g, L * 0.041, ep * 1.1, Vector3(x, hc * 0.72, -L * 0.36), neon))
			f.neons.append(_cyl(g, L * 0.03, ep * 0.6, Vector3(x, hc + ep * 0.1, -L * 0.36), mat_neon(Color(1.0, 0.45, 0.1), 6.0)))
	elif tt == "raffinerie":
		# cuves de lumen sur les côtés : deux au niveau 2, quatre au niveau 3, bandeau lumineux et dôme doré
		var lumen := mat_neon(Color(0.2, 0.95, 1.0), 5.0)
		for i in (2 if nv == 2 else 4):
			var c := Vector3(L * 0.5 * (1 if i % 2 == 0 else -1), 0, L * (0.0 if nv == 2 else (0.24 if i < 2 else -0.24)))
			var hc: float = H * (0.6 if nv == 2 else 0.78)
			var r: float = L * (0.13 if nv == 2 else 0.115)
			_cyl(g, r, hc, c + Vector3(0, hc / 2.0, 0), metal)
			f.neons.append(_cyl(g, r * 1.04, hc * 0.22, c + Vector3(0, hc * 0.55, 0), lumen))
			f.neons.append(_cyl(g, r * 0.8, ep * 1.2, c + Vector3(0, hc + ep * 0.5, 0), mat_or if nv == 3 else lumen))
	elif tt == "tourelle":
		# plaques de blindage inclinées autour du socle ; au niveau 3, pointes dorées
		for i in 4:
			var ang := PI / 4.0 + i * PI / 2.0
			var pl := boite(g, Vector3(L * 0.5, H * (0.3 if nv == 2 else 0.42), ep * 1.4), Vector3(sin(ang), 0, cos(ang)) * L * 0.5 + Vector3(0, H * 0.17, 0), metal, false)
			pl.rotation = Vector3(-0.35, ang, 0)
			if nv >= 3:
				var liser := boite(g, Vector3(L * 0.5, ep * 0.7, ep * 1.7), Vector3(sin(ang), 0, cos(ang)) * L * 0.46 + Vector3(0, H * 0.38, 0), mat_or, false)
				liser.rotation = Vector3(-0.35, ang, 0)
				f.neons.append(liser)
	_fond(g, f)
	if anime and f.get("vu", false): _onde_or(n.position + Vector3(0, 0.4, 0), L * 0.75)

# Chantier : tant que le bâtiment se construit, une cage holographique à sa taille finale et un plan
# lumineux qui monte avec l'avancement. Deux objets sans ombre par chantier, retirés à la fin.
var sh_chantier: Shader

func _chantier(f: Dictionary, pr: float, col: Color) -> void:
	var ch = f.get("chantier")
	if pr >= 1.0:
		if ch != null:
			(ch as Node3D).queue_free()
			f["chantier"] = null
			if f.get("vu", false): _onde_or((f.n as Node3D).position + Vector3(0, 0.3, 0), f.z * E * 0.7)
		return
	var L: float = f.z * E * 0.96
	var H: float = f.haut * f.get("ky", 1.0)
	if ch == null:
		if sh_chantier == null:
			sh_chantier = Shader.new()
			sh_chantier.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;\nuniform vec3 teinte : source_color = vec3(0.2, 0.9, 1.0);\nuniform vec3 taille = vec3(1.0);\nvarying vec3 pl;\nvoid vertex() { pl = VERTEX; }\nvoid fragment() {\n\tvec3 q = (pl / taille + 0.5);\n\tvec3 g = abs(fract(pl * 1.1 + vec3(0.0, TIME * 0.25, 0.0)) - 0.5);\n\tfloat ligne = max(max(step(0.46, g.x), step(0.46, g.y)), step(0.46, g.z));\n\tvec3 b = min(q, 1.0 - q) * taille;\n\tfloat arete = step(min(min(b.x + b.y, b.y + b.z), b.x + b.z), 0.12);\n\tALBEDO = teinte * (0.015 + 0.10 * ligne + 0.7 * arete);\n}\n"
		var g := Node3D.new()
		(f.n as Node3D).add_child(g)
		var cage := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(L, H, L)
		cage.mesh = bm
		var m := ShaderMaterial.new()
		m.shader = sh_chantier
		var lum: float = maxf(0.45, col.r * 0.3 + col.g * 0.6 + col.b * 0.1)      # teintes claires (Priests) : même éclat que les autres
		m.set_shader_parameter("teinte", Vector3(col.r, col.g, col.b) * (0.45 / lum))
		m.set_shader_parameter("taille", bm.size)
		cage.material_override = m
		cage.position.y = H / 2.0 + 0.05
		cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(cage)
		var plan := Node3D.new()
		g.add_child(plan)
		for i in 4:      # cadre lumineux qui monte : quatre barres, pas un plan plein qui cacherait le bâtiment
			var lg := Vector3(L * 1.04, 0.09, 0.09) if i < 2 else Vector3(0.09, 0.09, L * 1.04)
			var ou := Vector3(0, 0, L * 0.52 * (1 if i == 0 else -1)) if i < 2 else Vector3(L * 0.52 * (1 if i == 2 else -1), 0, 0)
			boite(plan, lg, ou, mat_neon(col, 5.0), false)
		plan.name = "plan"
		f["chantier"] = g
		ch = g
	((ch as Node3D).get_node("plan") as Node3D).position.y = 0.1 + H * pr

# ---------- avant-postes ----------
const GRIS_NEUTRE := Color(0.8, 0.82, 0.9)

func _postes_cree() -> void:
	for i in S.postes.size():
		var P: Dictionary = S.postes[i]
		var n := Node3D.new()
		n.position = monde.w(P.x, P.y)
		add_child(n)
		monde.degage(int(P.x) - 2, int(P.y) - 2, 5)
		var fixe := Node3D.new()
		n.add_child(fixe)
		var sombre := mat_metal(Color(0.11, 0.12, 0.16))
		var c8 := cyl(fixe, 4.3, 0.5, Vector3(0, 0.25, 0), sombre, 4.6, false)
		(c8.mesh as CylinderMesh).radial_segments = 8
		_meshy(fixe, "caserne_tough_n2", 4.8, Vector3(0, 0.45, 0), 0.0, 0.02, 0.3, 5.0)
		cyl(fixe, 0.09, 8.0, Vector3(0, 4.4, -1.6), sombre, -1.0, false)
		# pièces à la couleur du propriétaire : un seul matériau, recoloré à chaque prise
		var mat: StandardMaterial3D = mat_neon(GRIS_NEUTRE, 4.0).duplicate()
		boite(n, Vector3(1.9, 1.0, 0.06), Vector3(1.0, 7.7, -1.6), mat, false)
		boite(n, Vector3(1.9, 0.14, 0.08), Vector3(1.0, 7.0, -1.6), mat_neon(Color(1.0, 0.78, 0.2), 4.0), false)
		var mfa: StandardMaterial3D = mat.duplicate()
		mfa.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mfa.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var fais := cyl(n, 0.13, 30.0, Vector3(0, 23.5, -1.6), mfa, 0.04, false)
		var tm := TorusMesh.new()
		tm.inner_radius = Sim.POSTE_R * E - 0.12
		tm.outer_radius = Sim.POSTE_R * E
		tm.rings = 48
		tm.ring_segments = 4
		var an := forme(n, tm, Vector3(0, 0.12, 0), mat, false)
		an.scale.y = 0.2
		for k in 8:
			var a := k * PI / 4 + PI / 8
			var b := boite(n, Vector3(1.6, 0.1, 0.1), Vector3(sin(a), 0, cos(a)) * 4.35 + Vector3(0, 0.52, 0), mat, false)
			b.rotation.y = a + PI / 2
		var tours: Array = []
		for k in 4:
			var a := k * PI / 2 + PI / 4
			var piv := Node3D.new()
			piv.position = Vector3(sin(a), 0, cos(a)) * 3.4 + Vector3(0, 0.5, 0)
			piv.rotation.y = a
			_meshy(piv, "tourelle", 1.7, Vector3.ZERO)
			n.add_child(piv)
			tours.append(piv)
		var blindage := Node3D.new()
		n.add_child(blindage)
		for k in 8:
			var a := k * PI / 4
			var pl := boite(blindage, Vector3(2.6, 1.5, 0.22), Vector3(sin(a), 0, cos(a)) * 4.55 + Vector3(0, 0.9, 0), mat_metal(Color(0.34, 0.36, 0.42)), false)
			pl.rotation = Vector3(-0.3, a, 0)
			var li := boite(blindage, Vector3(2.6, 0.12, 0.26), Vector3(sin(a), 0, cos(a)) * 4.32 + Vector3(0, 1.62, 0), mat, false)
			li.rotation = Vector3(-0.3, a, 0)
			var ch := boite(blindage, Vector3(0.9, 0.5, 0.26), Vector3(sin(a), 0, cos(a)) * 4.6 + Vector3(0, 0.75, 0), mat_neon(Color(1.0, 0.78, 0.2), 4.0), false)
			ch.rotation = Vector3(-0.3, a, 0)
		var atelier := Node3D.new()
		n.add_child(atelier)
		var vert := mat_neon(Color(0.3, 1.0, 0.5), 5.0)
		boite(atelier, Vector3(1.5, 0.4, 0.12), Vector3(0, 6.2, 1.2), vert, false)
		boite(atelier, Vector3(0.4, 1.5, 0.12), Vector3(0, 6.2, 1.2), vert, false)
		var texte := enseigne(n, "AVANT-POSTE", Vector3(0, 9.3, 0), GRIS_NEUTRE, 110)
		var lum := lampe(n, Vector3(0, 4.5, 2.5), GRIS_NEUTRE, 12.0, 2.5)
		_detail(n, 0.6)
		postes_vus.append({"n": n, "mat": mat, "faisceau": mfa, "tours": tours, "blindage": blindage, "atelier": atelier, "texte": texte, "lampe": lum})
		_poste_maj(i)

func _poste_maj(i: int) -> void:
	var P: Dictionary = S.postes[i]
	var v: Dictionary = postes_vus[i]
	var col: Color = COUL[S.fac[P.s]] if P.s >= 0 else GRIS_NEUTRE
	(v.mat as StandardMaterial3D).albedo_color = col
	(v.mat as StandardMaterial3D).emission = col
	(v.faisceau as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.28 if P.s >= 0 else 0.1)
	(v.faisceau as StandardMaterial3D).emission = col
	(v.texte as Label3D).modulate = col
	(v.lampe as OmniLight3D).light_color = col
	for k in 4: (v.tours[k] as Node3D).visible = k % 2 == 0 or (P.s >= 0 and P.lv >= 1)
	(v.blindage as Node3D).visible = P.s >= 0 and P.lv >= 2
	(v.atelier as Node3D).visible = P.s >= 0 and P.lv >= 3

func _poste_evenement(q: Dictionary) -> void:
	var P: Dictionary = S.postes[q.i]
	var ici := monde.w(P.x, P.y)
	if q.k == "ptir":
		if not _vu(P.x, P.y) and not _vu(q.x, q.y): return
		var col: Color = COUL[S.fac[P.s]] if P.s >= 0 else GRIS_NEUTRE
		var vers := monde.w(q.x, q.y, 0.9)
		var a := atan2(vers.x - ici.x, vers.z - ici.z)
		# la tourelle visible la plus proche de la cible pivote et tire
		var v0: Dictionary = postes_vus[q.i]
		var mieux: Node3D = null
		for tp in v0.tours:
			if (tp as Node3D).visible and (mieux == null or (tp as Node3D).global_position.distance_squared_to(vers) < mieux.global_position.distance_squared_to(vers)): mieux = tp
		var bouche := ici + Vector3(sin(a) * 3.2, 2.0, cos(a) * 3.2)
		if mieux != null:
			mieux.rotation.y = atan2(vers.x - mieux.global_position.x, vers.z - mieux.global_position.z) + PI / 2
			bouche = mieux.global_position + Vector3(0, 1.5, 0)
		rayon(bouche, vers, col.lerp(Color.WHITE, 0.4), 0.1)
		sons.joue("a_poste", ici, -6.0, 0.12)
		var cible = vus.get(q.id)
		if P.s == moi or (cible != null and cible.s == moi): sons.assaut()
		return
	_poste_maj(q.i)
	_onde_or(ici + Vector3(0, 0.4, 0), 5.0)
	if q.k == "poste":
		sons.joue("capture" if q.s == moi else "pose", ici if q.s != moi else null, -2.0)
		if q.s == moi: hud.dit("Avant-poste pris ! Il te rapporte du lumen et surveille les environs.", true)
		elif q.old == moi:
			hud.dit("Tu as perdu un avant-poste !", true)
			if selp == q.i: selp = -1
		elif _vu(P.x, P.y): hud.dit("L'ennemi a pris un avant-poste")
	hud_sale = true

func _cyl(parent: Node3D, r: float, h: float, p: Vector3, mat: Material, fuseau := 1.0) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r * fuseau
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	var m := MeshInstance3D.new()
	m.mesh = cm
	m.material_override = mat
	m.position = p
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _onde_or(p: Vector3, rayon: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = rayon * 0.92
	tm.outer_radius = rayon
	tm.rings = 24
	tm.ring_segments = 5
	var o := MeshInstance3D.new()
	o.mesh = tm
	o.material_override = mat_or
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.position = p
	o.scale = Vector3(0.3, 1, 0.3)
	add_child(o)
	var tw := create_tween().bind_node(o).set_parallel()
	tw.tween_property(o, "scale", Vector3(1.25, 1, 1.25), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(o, "position:y", p.y + rayon * 1.6, 0.9)
	tw.chain().tween_callback(o.queue_free)

func _evol_vue(q: Dictionary) -> void:
	var nom: String = Sim.T[q.t].n
	if q.s == moi:
		var quoi := {"caserne": "ton infanterie passe au niveau %d", "usine": "tes engins passent au niveau %d", "raffinerie": "le lumen rapporte plus (niveau %d)", "tourelle": "tes tourelles frappent plus fort (niveau %d)"}
		hud.dit("%s niveau %d : %s" % [nom, q.l, quoi[q.t] % q.l], true)
		sons.joue("evol")
	elif q.t == "caserne" or q.t == "usine":
		hud.dit("L'ennemi fait évoluer : %s niveau %d" % [nom, q.l])

# ---------- synchronisation avec les règles ----------
func ordre(c: Callable) -> void:
	if fini: return
	file_ordres.append(c)
	hud_sale = true

func _pas() -> void:
	var t0 := Time.get_ticks_usec()
	S.step()
	pas_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _fil_boucle() -> void:
	while true:
		sem.wait()
		if fil_stop: return
		_pas()
		verrou.lock()
		pas_fini = true
		verrou.unlock()

func _process(dt: float) -> void:
	var t_debut := Time.get_ticks_usec()
	if sons != null and cam != null: sons.centre = cam.cible
	if tache != -1:
		verrou.lock()
		var f := pas_fini
		verrou.unlock()
		if f:
			tache = -1
			_apres_pas()
	if tache == -1:
		if not file_ordres.is_empty():
			for c in file_ordres: (c as Callable).call()
			file_ordres.clear()
			hud_sale = true
		if hud_sale: _maj_hud()
		if not pause and S.over == null and tactique == null: acc = minf(acc + dt, 0.25)
		if acc >= Sim.DT and not pause and S.over == null and tactique == null:
			acc -= Sim.DT
			tache = 1
			pas_fini = false
			sem.post()
	t_garde += dt
	if t_garde > 60.0 and not pause and not fini: sauver()
	t_sync += dt
	_affiche(dt)
	# temps réellement passé dans le code du jeu pour cette image (moyenne et pointe sur une seconde)
	var d_ms := (Time.get_ticks_usec() - t_debut) / 1000.0
	jeu_somme += d_ms
	jeu_pointe = maxf(jeu_pointe, d_ms)
	_mesure(dt)

func _apres_pas() -> void:
	t_sync = 0.0
	Vmoi = S.vis[moi]
	for e in S.ents:
		var f = vus.get(e.id)
		if f == null: f = _cree(e)
		f.p0 = f.p1
		f.p1 = Vector2(e.x, e.y)
		f.a1 = float(e.a)
		f.ta = float(e.ta)
		f.hp = e.hp / maxf(1.0, e.mhp)
		var nv := S.niveau(e)
		if f.get("nv", 1) != nv: _grade(f, nv, f.has("nv"))
		f["nv"] = nv
		if f.s != e.s:
			f.s = e.s
		var visible_ici: bool = e.s == moi or S.sees(moi, e)
		if e.t == "explo" and e.s != moi and e.inv > S.t: visible_ici = false
		f.inv = e.t == "explo" and e.inv > S.t
		if e.isb:
			if visible_ici: f.connu = true
			f.vu = f.connu
			f.prog = e.prog
			f.sab = e.sab
			f["fix"] = e.fix
			f["emp"] = e.emp > S.t
			f["nq"] = e.q.size()
		else: f.vu = visible_ici
	for q in S.ev: _evenement(q)
	S.ev.clear()
	if S.tick % 5 == 1: monde.maj_brouillard()
	if S.tick % 20 == 3:
		monde.maj_cristaux()
		monde.maj_lieux(COUL)
	if S.terrain_change:
		S.terrain_change = false
		monde.maree()
	if mode == "pose": pose_ok = S.why_not(moi, pose_t)
	if mode == "pose" and pose_ok == "": pose_ok = S.can_place(moi, pose_t, pose_c.x, pose_c.y)
	if S.tick % 4 == 0: hud_sale = true
	if S.duel != null and tactique == null and S.duel.s == moi: _ouvre_duel()
	if S.over != null and not fini:
		fini = true
		DirAccess.remove_absolute(SAUVEGARDE)
		hud.fin(S.over.win == moi, S)
		cam.bloque = true
		cam.dist = clampf(cam.dist, 24.0, 34.0)

func _affiche(dt: float) -> void:
	if fini: cam.lacet += dt * 0.12      # fin de partie : la caméra tourne lentement autour du champ de bataille
	portee_vue = cam.dist * 1.9 + 14.0
	# Ombres du soleil : portée réglée sur ce que la caméra montre (plus nettes de près, moins d'objets
	# redessinés), et un seul palier en vue large. Mesuré : les ombres faisaient la moitié des triangles.
	var po: float = clampf(cam.dist * 2.0 + 12.0, 40.0, 120.0 if qualite == 2 else 80.0)
	if absf(po - monde.soleil.directional_shadow_max_distance) > 3.0: monde.soleil.directional_shadow_max_distance = po
	var paliers := DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if qualite == 2 and cam.dist < 34.0 else DirectionalLight3D.SHADOW_ORTHOGONAL
	if monde.soleil.directional_shadow_mode != paliers: monde.soleil.directional_shadow_mode = paliers
	var k := clampf(t_sync / Sim.DT, 0.0, 1.0)
	var na := 0
	var nb := 0
	var ng := 0
	var temps := Time.get_ticks_msec() / 1000.0
	for id in vus:
		var f: Dictionary = vus[id]
		var n: Node3D = f.n
		if f.mort: continue
		var p: Vector2 = (f.p0 as Vector2).lerp(f.p1, k)
		# Hors de l'écran ou dans le brouillard : ni affichage ni animation (gros gain de calcul sur téléphone).
		var actif: bool = f.vu
		if actif and not f.isb:
			var pw := monde.w(p.x, p.y)
			actif = Vector2(pw.x - cam.cible.x, pw.z - cam.cible.z).length() < portee_vue
		n.visible = actif
		if actif != f.get("actif", true):
			f["actif"] = actif
			if f.get("ap") != null: (f.ap as AnimationPlayer).active = actif
			if not actif: n.position = monde.w(p.x, p.y, f.get("vol", 0.0))
		if not actif: continue
		var choisi: bool = sel.has(id) or selb == id
		var col: Color = COUL[S.fac[f.s]]
		if f.isb:
			var c: Node3D = f.corps
			var pr: float = f.prog
			c.scale.y = (0.12 + 0.88 * pr) * f.get("ky", 1.0)
			_chantier(f, pr, col)
			if f.tour:
				var tr: Node3D = f.tour
				if not f.has("tour0"):
					f["tour0"] = tr.global_basis
					f["ta_v"] = float(f.ta)
				f.ta_v = lerp_angle(f.ta_v, f.ta, minf(1.0, dt * 8.0))
				tr.global_basis = Basis(Vector3.UP, PI / 2 - f.ta_v) * (f.tour0 as Basis)
			# bâtiment très abîmé : flammes, qui cessent une fois réparé. Peu de particules et 4 foyers
			# au plus : les grandes particules transparentes coûtent cher à la carte graphique d'un téléphone.
			var brule = f.get("brule")
			if f.hp < 0.5 and f.prog >= 1.0 and brule == null and qualite > 0 and n_feux < 4:
				var hb := Node3D.new()
				n.add_child(hb)
				var Lb: float = f.z * E
				fumee(hb, Vector3(-Lb * 0.15, f.haut * 0.5, Lb * 0.1), Color(1.0, 0.45, 0.08), 1.2, 0.9, 9)
				if qualite == 2: fumee(hb, Vector3(-Lb * 0.1, f.haut * 0.8, Lb * 0.05), Color(0.03, 0.03, 0.035), 2.0, 0.6, 8, true)
				f["brule"] = hb
				n_feux += 1
			elif brule != null and (f.hp > 0.62 or qualite == 0):
				(brule as Node3D).queue_free()
				f["brule"] = null
				n_feux -= 1
			var eteint: bool = f.sab == 1 or f.get("emp", false)
			var cligne: bool = eteint and fmod(temps * 3.0 + id, 1.0) < 0.6
			for ne in f.neons: (ne as Node3D).visible = not eteint or not cligne
		else:
			var pos := monde.w(p.x, p.y, f.vol)
			n.position = pos
			f.a = lerp_angle(f.a, f.a1, minf(1.0, dt * 10.0))
			n.rotation.y = PI / 2 - f.a
			var bouge: bool = (f.p1 as Vector2).distance_to(f.p0) > 0.004
			if f.t_att > 0:
				f.t_att -= dt
				_joue(f, "att", 0.08, 1.4)
			elif bouge: _joue(f, "move")
			else: _joue(f, "idle")
			if f.inv: n.visible = fmod(temps * 6.0, 1.0) < 0.5
		# anneau au sol aux couleurs du camp
		if na < 300:
			var ray: float = (f.z * 0.62 * E) if f.isb else maxf(0.6, f.z * E * 0.85)
			var pa := monde.w(p.x, p.y, 0.1)
			if f.isb: pa.y = maxf(pa.y, 0.34)
			mm_anneau.set_instance_transform(na, Transform3D(Basis().scaled(Vector3(ray, 1, ray)), pa))
			mm_anneau.set_instance_color(na, Color(1, 1, 1, 1.0) if choisi else Color(col.r, col.g, col.b, 0.0 if f.isb else 0.55))
			na += 1
		if ng < 300 and f.get("nv", 1) > 1:
			var tg: float = 1.05 if f.isb else 0.5
			var pg := monde.w(p.x, p.y, f.haut * f.get("ky", 1.0) + f.vol + (2.3 if f.isb else 0.9))
			mm_grade.set_instance_transform(ng, Transform3D(Basis().scaled(Vector3(tg, tg, 1)), pg))
			mm_grade.set_instance_custom_data(ng, Color(float(f.nv - 1), 0, 0, 0))
			ng += 1
		if nb < 300 and (choisi or f.hp < 0.995 or (f.isb and f.prog < 1.0)):
			var larg: float = clampf(f.z * E * 0.9, 1.0, 5.0)
			var pb := monde.w(p.x, p.y, f.haut + f.vol + 0.5)
			mm_barre.set_instance_transform(nb, Transform3D(Basis().scaled(Vector3(larg, 0.26, 1)), pb))
			mm_barre.set_instance_custom_data(nb, Color(f.hp, f.prog if f.isb else 1.0, 0, 0))
			nb += 1
	for i in S.postes.size():
		var P: Dictionary = S.postes[i]
		var pm: float = S.poste_pv_max(P)
		if nb < 300 and (P.hp < pm * 0.995 or selp == i):
			mm_barre.set_instance_transform(nb, Transform3D(Basis().scaled(Vector3(5.0, 0.3, 1)), monde.w(P.x, P.y, 10.6)))
			mm_barre.set_instance_custom_data(nb, Color(clampf(P.hp / pm, 0.0, 1.0), 1.0, 0, 0))
			nb += 1
	mm_anneau.visible_instance_count = na
	mm_grade.visible_instance_count = ng
	mm_barre.visible_instance_count = nb
	if pluie: pluie.global_position = cam.cible + Vector3(0, 22, 0)
	if mode == "pose":
		var c := _sol_ecran(get_viewport().get_visible_rect().size * Vector2(0.5, 0.42))
		var z: int = Sim.T[pose_t].size
		pose_c = Vector2i(int(floor(c.x - z / 2.0 + 0.5)), int(floor(c.y - z / 2.0 + 0.5)))
		fantome.visible = true
		fantome.position = monde.w(pose_c.x + z / 2.0, pose_c.y + z / 2.0, 0.6)
		fantome.scale = Vector3(z * E, 1.2, z * E)
		(fantome.material_override as StandardMaterial3D).albedo_color = Color(0.2, 1.0, 0.4, 0.4) if pose_ok == "" else Color(1.0, 0.2, 0.15, 0.4)
	else: fantome.visible = false
	for i in range(marques.size() - 1, -1, -1):
		var m: Dictionary = marques[i]
		if temps > m.fin:
			(m.n as Node).queue_free()
			marques.remove_at(i)
		else:
			var u := fmod(temps * 1.5, 1.0)
			(m.n as Node3D).scale = Vector3.ONE * m.r * (0.85 + 0.15 * u)

# ---------- combat au tour par tour contre un gardien ----------
func _ouvre_duel() -> void:
	var gr: Array = []
	for id in S.duel.ids:
		var e = S.map.get(id)
		if e != null and e.hp > 0: gr.append(e)
	if gr.is_empty():
		S.duel_fin(false, [])
		return
	sauver_si_possible()
	tactique = Tactique.new()
	tactique.partie = self
	tactique.combat = Tac.depuis(gr, S.tick + S.graine, -1.0, [Sim.FACTIONS[S.fac[moi]].troops[0], Sim.FACTIONS[S.fac[moi]].troops[1]])
	add_child(tactique)
	sons.joue_musique("m_tactique")
	hud.racine.visible = false
	cam.bloque = true
	sel = []
	selb = 0
	mode = ""

func duel_termine(gagne: bool, morts: Array) -> void:
	S.duel_fin(gagne, morts)
	tactique.queue_free()
	tactique = null
	sons.joue_musique("musique")
	cam.cam.make_current()
	cam.bloque = false
	hud.racine.visible = true
	hud_sale = true

func sauver_si_possible() -> void:
	if tache == -1 and S.over == null and S.gu == null:
		var fa := FileAccess.open(SAUVEGARDE, FileAccess.WRITE)
		if fa != null:
			fa.store_var({"sim": S.sauve(), "cam": [cam.cible, cam.dist, cam.lacet]})
			fa.close()

# ---------- effets ----------
func _vu(x: float, y: float) -> bool:
	var N := S.N
	return Vmoi[clampi(int(y), 0, N - 1) * N + clampi(int(x), 0, N - 1)] == 1

func eclair(p: Vector3, col: Color, portee: float, energie: float, duree: float) -> void:
	if n_eclairs >= [1, 2, 4][qualite]: return    # chaque éclair est une lampe de plus à calculer sur tout ce qu'il touche
	n_eclairs += 1
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = portee
	l.light_energy = energie
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, duree)
	t.tween_callback(func() -> void:
		n_eclairs -= 1
		l.queue_free())

func etincelles(p: Vector3, col: Color, n := 12, force := 6.0) -> void:
	if n_etinc >= (24 if qualite == 2 else 10): return
	n_etinc += 1
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 75.0
	pm.initial_velocity_min = force * 0.4
	pm.initial_velocity_max = force
	pm.gravity = Vector3(0, -14, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.particle_flag_align_y = true
	g.process_material = pm
	var b := BoxMesh.new()
	b.size = Vector3(0.035, 0.32, 0.035)
	b.material = mat_neon(col, 8.0)
	g.draw_pass_1 = b
	g.amount = n
	g.lifetime = 0.55
	g.one_shot = true
	g.explosiveness = 0.95
	g.position = p
	add_child(g)
	g.emitting = true
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		n_etinc -= 1
		g.queue_free())

func tracer(de: Vector3, vers: Vector3, col: Color, gros := false, vitesse := 70.0) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(0.07, 0.07, 1.6) if not gros else Vector3(0.2, 0.2, 2.2)
	var m := forme(self, b, de, mat_neon(col, 8.0), false)
	if de.distance_to(vers) > 0.1: m.look_at(vers, Vector3.UP)
	eclair(de, col, 5.0 if not gros else 9.0, 3.0, 0.09)
	var t := create_tween()
	t.tween_property(m, "position", vers, de.distance_to(vers) / vitesse)
	t.tween_callback(func() -> void:
		m.queue_free()
		etincelles(vers, col, 8 if not gros else 22, 5.0 if not gros else 9.0))

func rayon(de: Vector3, vers: Vector3, col: Color, ep := 0.09, duree := 0.16) -> void:
	var d := de.distance_to(vers)
	if d < 0.2: return
	var b := BoxMesh.new()
	b.size = Vector3(ep, ep, d)
	var mat: StandardMaterial3D = mat_neon(col, 9.0).duplicate()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var m := forme(self, b, (de + vers) * 0.5, mat, false)
	m.look_at(vers, Vector3.UP)
	var t := create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, duree)
	t.tween_callback(m.queue_free)
	etincelles(vers, col, 6, 4.0)

# ---------- effets d'armes propres aux factions ----------
func _mat_add(col: Color, force := 8.0) -> StandardMaterial3D:
	var k := "add%s%.1f" % [col.to_html(), force]
	if not mats.has(k):
		var m: StandardMaterial3D = mat_neon(col, force).duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats[k] = m
	return mats[k]

# Éclair en zigzag : un ruban brisé, cœur blanc et halo de couleur, qui tressaute puis s'éteint.
func foudre(de: Vector3, vers: Vector3, col: Color, ep := 0.11, duree := 0.2) -> void:
	var d := de.distance_to(vers)
	if d < 0.3: return
	var axe := (vers - de) / d
	var cote := axe.cross(Vector3.UP)
	if cote.length() < 0.01: cote = Vector3.RIGHT
	cote = cote.normalized()
	var n := clampi(int(d / 0.7), 3, 9)
	var pts: Array = [de]
	for i in range(1, n):
		var k := float(i) / n
		pts.append(de.lerp(vers, k) + cote * randf_range(-0.38, 0.38) + Vector3(0, randf_range(-0.2, 0.3), 0))
	pts.append(vers)
	var im := ImmediateMesh.new()
	for passe in 2:
		var l: float = ep * (2.6 if passe == 0 else 0.9)
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat_add(col if passe == 0 else Color(0.92, 0.96, 1.0), 7.0 if passe == 0 else 11.0))
		for q in pts:
			im.surface_add_vertex((q as Vector3) + cote * l + Vector3(0, l * 0.5, 0))
			im.surface_add_vertex((q as Vector3) - cote * l - Vector3(0, l * 0.5, 0))
		im.surface_end()
	var m := MeshInstance3D.new()
	m.mesh = im
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	var t := create_tween().bind_node(m)
	t.tween_interval(duree * 0.35)
	t.tween_callback(func() -> void: m.visible = false)
	t.tween_interval(duree * 0.15)
	t.tween_callback(func() -> void: m.visible = true)
	t.tween_interval(duree * 0.5)
	t.tween_callback(m.queue_free)
	etincelles(vers, col.lerp(Color.WHITE, 0.4), 7, 4.5)

var _boule: SphereMesh
func _sphere() -> SphereMesh:
	if _boule == null:
		_boule = SphereMesh.new()
		_boule.radius = 0.5
		_boule.height = 1.0
		_boule.radial_segments = 10
		_boule.rings = 5
	return _boule

# Orbe d'énergie des Priests : une boule lumineuse et sa traîne, qui éclate en anneau à l'arrivée.
func orbe(de: Vector3, vers: Vector3, col: Color, taille := 0.34, vitesse := 26.0) -> void:
	var r := Node3D.new()
	r.position = de
	add_child(r)
	var c := forme(r, _sphere(), Vector3.ZERO, _mat_add(Color(0.9, 0.97, 1.0), 11.0), false)
	c.scale = Vector3.ONE * taille
	var h := forme(r, _sphere(), Vector3.ZERO, _mat_add(col, 6.0), false)
	h.scale = Vector3.ONE * taille * 2.1
	if de.distance_to(vers) > 0.1:
		r.look_at(vers, Vector3.UP)
		var tr := forme(r, _sphere(), Vector3(0, 0, taille * 2.2), _mat_add(col, 5.0), false)
		tr.scale = Vector3(taille * 0.9, taille * 0.9, taille * 5.0)
	var t := create_tween().bind_node(r)
	t.tween_property(r, "position", vers, de.distance_to(vers) / vitesse)
	t.tween_callback(func() -> void:
		r.queue_free()
		onde(vers, col, taille * 3.2, 0.28)
		etincelles(vers, col, 8, 4.0))

# Anneau qui s'ouvre à plat (impact, onde de choc).
func onde(p: Vector3, col: Color, rayon: float, duree := 0.35, debout := false) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.84
	tm.outer_radius = 1.0
	tm.rings = 20
	tm.ring_segments = 4
	var o := forme(self, tm, p, _mat_add(col, 8.0), false)
	o.scale = Vector3(0.15, 0.4, 0.15) * rayon
	if debout: o.rotation.x = PI / 2
	var t := create_tween().bind_node(o).set_parallel()
	t.tween_property(o, "scale", Vector3(1, 0.25, 1) * rayon, duree).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.chain().tween_property(o, "scale", Vector3(1.1, 0.0, 1.1) * rayon, duree * 0.4)
	t.chain().tween_callback(o.queue_free)

# Jet de flammes : des bouffées qui grossissent en avançant, jaune au départ, rouge au bout.
func flammes(de: Vector3, vers: Vector3) -> void:
	var cols := [Color(1.0, 0.85, 0.35), Color(1.0, 0.55, 0.12), Color(1.0, 0.3, 0.06), Color(0.8, 0.14, 0.03)]
	for i in 4:
		var b := forme(self, _sphere(), de, _mat_add(cols[i], 7.0 - i), false)
		b.scale = Vector3.ONE * 0.2
		b.visible = false
		var k := 0.35 + 0.22 * i
		var but := de.lerp(vers, k) + Vector3(randf_range(-0.25, 0.25), 0.15 * i, randf_range(-0.25, 0.25))
		var t := create_tween().bind_node(b)
		t.tween_interval(0.04 * i)
		t.tween_callback(func() -> void: b.visible = true)
		t.set_parallel()
		t.tween_property(b, "position", but, 0.3)
		t.tween_property(b, "scale", Vector3.ONE * (0.6 + 0.35 * i), 0.3).set_ease(Tween.EASE_OUT)
		t.set_parallel(false)
		t.tween_property(b, "scale", Vector3.ONE * 0.05, 0.14)
		t.tween_callback(b.queue_free)
	eclair(vers, Color(1.0, 0.5, 0.1), 5.0, 2.5, 0.2)

# Coup de lame : un croissant clair qui balaie la cible.
func taillade(p: Vector3, col: Color, sens: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.66
	tm.outer_radius = 1.0
	tm.rings = 16
	tm.ring_segments = 4
	var o := forme(self, tm, p + Vector3(0, 0.3, 0), _mat_add(col.lerp(Color.WHITE, 0.6), 10.0), false)
	o.rotation = Vector3(1.15, sens, 0.5)
	o.scale = Vector3(1.0, 0.2, 0.3)
	var t := create_tween().bind_node(o).set_parallel()
	t.tween_property(o, "rotation:y", sens + 2.4, 0.16)
	t.tween_property(o, "scale", Vector3(1.4, 0.16, 0.36), 0.16)
	t.chain().tween_property(o, "scale", Vector3(1.3, 0.0, 0.0), 0.07)
	t.chain().tween_callback(o.queue_free)

# Débris de métal projetés par une destruction : ils retombent et disparaissent.
func debris(p: Vector3, n := 14, force := 9.0, gros := 0.3) -> void:
	if qualite == 0: return
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 60.0
	pm.initial_velocity_min = force * 0.45
	pm.initial_velocity_max = force
	pm.gravity = Vector3(0, -16, 0)
	pm.angular_velocity_min = -400.0
	pm.angular_velocity_max = 400.0
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = gros * 2.0
	g.process_material = pm
	var b := BoxMesh.new()
	b.size = Vector3(gros, gros * 0.7, gros * 0.8)
	b.material = mat_metal(Color(0.03, 0.03, 0.035))
	g.draw_pass_1 = b
	g.amount = n
	g.lifetime = 1.5
	g.one_shot = true
	g.explosiveness = 1.0
	g.position = p
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	g.emitting = true
	get_tree().create_timer(2.2).timeout.connect(g.queue_free)

# Trace de brûlure laissée au sol, qui s'efface lentement. Vingt au plus : la plus ancienne est retirée.
var _brulures: Array = []
var _mat_brulure: StandardMaterial3D
func brulure(p: Vector3, rayon: float) -> void:
	if _mat_brulure == null:
		_mat_brulure = StandardMaterial3D.new()
		_mat_brulure.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_brulure.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# disque plein au centre, bord fondu (le dégradé simple était trop pâle pour se voir sur le sol)
		_mat_brulure.albedo_texture = _rond_plein()
		_mat_brulure.albedo_color = Color(0.015, 0.012, 0.01, 0.88)
		_mat_brulure.render_priority = 1
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2) * rayon
	var m := forme(self, q, Vector3(p.x, p.y + 0.3 + _brulures.size() * 0.004, p.z), _mat_brulure, false)
	m.rotation.y = randf() * TAU
	_brulures.append(m)
	if _brulures.size() > 20:
		var vieux: MeshInstance3D = _brulures.pop_front()
		if is_instance_valid(vieux): vieux.queue_free()

func explosion(p: Vector3, taille := 1.0) -> void:
	if sons != null: sons.joue("explosion" if taille > 0.8 else "impact", p, 2.0 if taille > 1.4 else 0.0, 0.12)
	eclair(p + Vector3(0, 1.5, 0), Color(1.0, 0.6, 0.25), 12.0 * taille + 6.0, 10.0, 0.6)
	etincelles(p + Vector3(0, 0.3, 0), Color(1.0, 0.5, 0.1), int(26 * taille) + 10, 8.0 + 4.0 * taille)
	var sp := SphereMesh.new()
	sp.radius = 0.5
	sp.height = 1.0
	sp.radial_segments = 14
	sp.rings = 7
	var m: StandardMaterial3D = mat_neon(Color(1.0, 0.7, 0.3), 9.0).duplicate()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var s := forme(self, sp, p + Vector3(0, 0.8, 0), m, false)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(s, "scale", Vector3.ONE * 5.0 * taille, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(m, "albedo_color", Color(1.0, 0.4, 0.1, 0.0), 0.45)
	t.tween_property(m, "emission_energy_multiplier", 0.0, 0.45)
	t.chain().tween_callback(s.queue_free)

func texte_flottant(p: Vector3, txt: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 64
	l.pixel_size = 0.012
	l.modulate = col * 1.6
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.position = p
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "position", p + Vector3(0, 2.2, 0), 1.1)
	t.tween_callback(l.queue_free)

func marque(x: float, y: float, r: float, col: Color, duree: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.93
	t.outer_radius = 1.0
	t.rings = 40
	t.ring_segments = 4
	var n := forme(self, t, monde.w(x, y, 0.25), mat_neon(col, 6.0), false)
	n.scale = Vector3.ONE * r
	marques.append({"n": n, "r": r, "fin": Time.get_ticks_msec() / 1000.0 + duree})

func _evenement(q: Dictionary) -> void:
	var k: String = q.k
	if k == "shot":
		var f = vus.get(q.id)
		if f != null: f.t_att = 0.45
		if not (_vu(q.x, q.y) or _vu(q.x2, q.y2)): return
		var col: Color = COUL[S.fac[q.s]]
		var h0 := 1.3
		if f != null: h0 = f.haut * 0.6 + f.vol
		var de := monde.w(q.x, q.y, h0)
		var vers := monde.w(q.x2, q.y2, 3.2 if q.a2 == 1 else (1.6 if q.b2 == 1 else 1.0))
		var w0: String = q.w
		# une hauteur de son par arme, pour qu'on reconnaisse à l'oreille qui tire
		var ton: float = {"can": 0.8, "mis": 1.25, "pla": 0.55, "rail": 0.6, "las": 1.0, "volt": 0.75, "bolt": 1.35, "arc": 1.6, "hack": 0.45, "bat": 0.8, "chain": 1.4, "kat": 1.8, "flam": 0.5, "ham": 0.55, "pist": 1.0}.get(w0, 1.0)
		if sons.flux.has("a_" + w0): sons.joue("a_" + w0, de, -5.0, 0.1)
		else: sons.joue("canon" if w0 in ["can", "mis", "pla"] else ("laser" if w0 in ["rail", "las", "volt", "bolt", "arc", "hack"] else ("choc" if w0 in ["bat", "chain", "kat", "flam", "ham"] else "tir")), de, -4.0, 0.07, ton)
		var w: String = q.w
		var sol := monde.w(q.x2, q.y2, 0.25)
		if w == "chain":      # chaîne électrifiée des Crazy
			foudre(de, vers, Color(1.0, 0.75, 0.25), 0.07, 0.16)
		elif w == "bat":      # batte des Tough : choc au sol
			onde(sol, col.lerp(Color.WHITE, 0.3), 0.9, 0.22)
			etincelles(vers, col, 6, 3.5)
		elif w == "ham":      # masse du Colosse : grande onde de choc
			onde(sol, col.lerp(Color.WHITE, 0.2), 2.3, 0.4)
			onde(sol, Color(1.0, 0.9, 0.7), 1.3, 0.28)
			etincelles(vers, col, 16, 6.0)
		elif w == "kat":      # katana des Yakuzas
			taillade(vers, col, atan2(q.x2 - q.x, q.y2 - q.y))
			etincelles(vers, Color(1.0, 0.95, 0.9), 4, 3.0)
		elif w == "rail":
			rayon(de, vers, col.lerp(Color.WHITE, 0.4), 0.2, 0.22)
			rayon(de, vers, Color(1, 1, 1), 0.07, 0.3)
			onde(vers, col, 0.7, 0.2, true)
		elif w == "las": rayon(de, vers, col.lerp(Color.WHITE, 0.4), 0.08)
		elif w == "bolt": orbe(de, vers, Color(0.3, 0.65, 1.0))      # magie bleue des Priests
		elif w == "volt": foudre(de, vers, Color(0.45, 0.7, 1.0), 0.13, 0.24)
		elif w == "arc": foudre(de, vers, col.lerp(Color(0.6, 0.8, 1.0), 0.4), 0.08, 0.16)
		elif w == "flam": flammes(de, vers)
		elif w == "can" or w == "mis": tracer(de, vers, col, true, 45.0)
		elif w == "pla": tracer(de + Vector3(0, 1.0, 0), vers, Color(0.7, 0.3, 1.0), true, 16.0)
		elif w == "hack": rayon(de, vers, Color(0.7, 0.3, 1.0), 0.05, 0.3)
		else: tracer(de, vers, col)
	elif k == "die":
		if not _vu(q.x, q.y): return
		if q.b:
			explosion(monde.w(q.x, q.y, 1.0), 0.9 + q.z * 0.5)
			debris(monde.w(q.x, q.y, 1.2), 10 + int(q.z) * 8, 9.0 + q.z, 0.34)
			brulure(monde.w(q.x, q.y, 0.0), q.z * E * 0.75)
		elif Sim.T[q.t].arm != "inf" or q.t == "explo":
			explosion(monde.w(q.x, q.y, 0.5), 0.6)
			if q.t != "explo":
				debris(monde.w(q.x, q.y, 0.7), 8, 6.5, 0.2)
				brulure(monde.w(q.x, q.y, 0.0), 1.5)
		var f = vus.get(q.id)
		if f != null and f.humain: f["tombe"] = true
	elif k == "gone":
		var f = vus.get(q.id)
		if f == null: return
		if f.get("brule") != null: n_feux -= 1
		vus.erase(q.id)
		sel.erase(q.id)
		if selb == q.id: selb = 0
		var n: Node3D = f.n
		if f.get("tombe", false) and f.vu and f.clips.get("mort", "") != "":
			f.mort = true
			(f.ap as AnimationPlayer).play(f.clips.mort, 0.1)
			var t := create_tween()
			t.tween_interval(2.6)
			t.tween_property(n, "position:y", n.position.y - 1.2, 1.2)
			t.tween_callback(n.queue_free)
		else: n.queue_free()
	elif k == "boom":
		if _vu(q.x, q.y): explosion(monde.w(q.x, q.y, 3.0 if q.a == 1 else 0.4), 1.6 if q.big == 1 else clampf(q.r * 0.5, 0.35, 1.2))
	elif k == "hack":
		if _vu(q.x, q.y) or _vu(q.x2, q.y2): rayon(monde.w(q.x, q.y, 1.5), monde.w(q.x2, q.y2, 1.5), Color(0.75, 0.3, 1.0), 0.05, 0.25)
	elif k == "cash":
		if q.s == moi: texte_flottant(monde.w(q.x, q.y, 2.0), "+%d" % q.v, Monde.CYAN)
	elif k == "built":
		if q.s == moi:
			hud.dit(Sim.T[q.t].n + " : construction terminée")
			sons.joue("pose")
	elif k == "ready":
		pass
	elif k == "evol":
		_evol_vue(q)
	elif k == "ptir" or k == "poste" or k == "pdef": _poste_evenement(q)
	elif k == "level":
		if q.s == moi: hud.dit("Noyau niveau %d atteint" % q.l, true)
		else: hud.dit("L'ennemi passe au niveau %d" % q.l)
	elif k == "tech":
		if q.s == moi: hud.dit(Sim.RESEARCH[q.t].n + " : acquis", true)
	elif k == "sab":
		if q.s == moi:
			hud.dit("Sabotage réussi : %s ennemi hors service" % Sim.T[q.t].n, true)
			explosion(monde.w(q.x, q.y, 1.0), 0.8)
		elif _vu(q.x, q.y): etincelles(monde.w(q.x, q.y, 1.5), Color(1, 0.2, 0.1), 20, 6.0)
	elif k == "fixed":
		if q.s == moi: hud.dit(Sim.T[q.t].n + " remis en état")
	elif k == "perm":
		if q.s == moi: hud.dit("Tourelle posée sur ordre permanent" + (" (reste %d)" % q.n if q.n > 0 else ", ordre terminé"))
	elif k == "respawn":
		if q.s == moi:
			hud.dit("Le commando est de retour à la base", true)
			sons.joue("charge")
	elif k == "capa":
		if q.s == moi or _vu(q.x, q.y):
			marque(q.x, q.y, 3.0 if q.f == "crazy" else 1.2, COUL[q.f], q.d)
			if q.f == "crazy": explosion(monde.w(q.x, q.y, 0.5), 0.5)
	elif k == "ultwarn":
		marque(q.x, q.y, Sim.ULT.r * E, Color(1.0, 0.1, 0.1), Sim.ULT.delay + Sim.ULT.dur)
		hud.dit("ALERTE : frappe ultime en approche !" if q.s != moi else "Frappe ultime lancée", true)
		_bombardier(q.x, q.y)
	elif k == "ult":
		for i in 7:
			var a := i * 0.9
			var rr := 0.0 if i == 0 else Sim.ULT.r * 0.55
			get_tree().create_timer(i * 0.3).timeout.connect(explosion.bind(monde.w(q.x + cos(a) * rr, q.y + sin(a) * rr, 1.0), 2.4))
	elif k == "emp":
		if _vu(q.x, q.y):
			eclair(monde.w(q.x, q.y, 3.0), Color(0.4, 0.6, 1.0), 26.0, 12.0, 0.9)
			marque(q.x, q.y, 4.2 * E, Color(0.4, 0.6, 1.0), 1.2)
	elif k == "duel":
		pass
	elif k == "poi":
		if q.s == moi: hud.dit("Lieu conquis !" if q.win else "Le gardien a tenu bon : ton groupe est perdu", true)
		else: hud.dit("L'ennemi a pris un lieu gardé" if q.win else "Un commando ennemi a échoué face à un gardien")
	elif k == "prime":
		if q.s == moi: hud.dit("Butin : 2 000 lumen" if q.p == 0 else "Butin : dix combattants te rejoignent sur place", true)
	elif k == "tidewarn": hud.dit("Marée de lumen dans 25 secondes : les rives vont bouger", true)
	elif k == "tide": hud.dit("La marée de lumen redessine les rives", true)
	elif k == "sdwarn": hud.dit("Réserves épuisées : mort subite dans 3 minutes", true)
	elif k == "wave":
		if q.s != moi: hud.dit("L'ennemi lance une attaque")
	elif k == "elim":
		if q.s != moi: hud.dit("%s éliminés" % Sim.FACTIONS[S.fac[q.s]].n, true)
	elif k == "place":
		if _vu(q.x, q.y): etincelles(monde.w(q.x, q.y, 0.5), COUL[S.fac[q.s]], 16, 5.0)

# ---------- repères au sol, barres de vie, pluie, fantôme ----------
func _marqueurs() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;\nvoid fragment() {\n\tfloat d = length(UV - 0.5) * 2.0;\n\tfloat a = smoothstep(0.74, 0.84, d) * (1.0 - smoothstep(0.93, 1.0, d));\n\tALBEDO = COLOR.rgb * 1.6;\n\tALPHA = a * COLOR.a;\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	q.material = m
	mm_anneau = MultiMesh.new()
	mm_anneau.transform_format = MultiMesh.TRANSFORM_3D
	mm_anneau.use_colors = true
	mm_anneau.mesh = q
	mm_anneau.instance_count = 300
	mm_anneau.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm_anneau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 60, 800))
	add_child(mi)
	var b := QuadMesh.new()
	b.size = Vector2(1, 1)
	var sh2 := Shader.new()
	sh2.code = "shader_type spatial;\nrender_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;\nvarying float vie;\nvarying float prog;\nvoid vertex() {\n\tvie = INSTANCE_CUSTOM.r;\n\tprog = INSTANCE_CUSTOM.g;\n\tvec3 ech = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);\n\tMODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);\n\tMODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(ech.x, 0.0, 0.0, 0.0), vec4(0.0, ech.y, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));\n}\nvoid fragment() {\n\tvec3 c = mix(vec3(1.0, 0.08, 0.04), mix(vec3(1.0, 0.72, 0.05), vec3(0.08, 0.95, 0.2), smoothstep(0.5, 0.75, vie)), smoothstep(0.2, 0.45, vie));\n\tif (prog < 0.999) c = vec3(1.0, 0.8, 0.2);\n\tfloat plein = step(UV.x, prog < 0.999 ? prog : vie);\n\tfloat bord = step(UV.y, 0.2) + step(0.8, UV.y) + step(UV.x, 0.025) + step(0.975, UV.x);\n\tfloat cran = step(abs(fract(UV.x * 4.0 + 0.5) - 0.5), 0.02) * step(0.02, UV.x) * step(UV.x, 0.98);\n\tvec3 fond = mix(vec3(0.16, 0.02, 0.02), c * 0.75, plein);\n\tfond *= 1.0 - 0.35 * step(0.5, UV.y);\n\tALBEDO = mix(fond, vec3(0.0), clamp(bord + cran, 0.0, 1.0));\n\tALPHA = 0.96;\n}\n"
	var m2 := ShaderMaterial.new()
	m2.shader = sh2
	m2.render_priority = 5
	b.material = m2
	mat_or = mat_neon(Color(1.0, 0.78, 0.2), 5.0)
	var qg := QuadMesh.new()
	qg.size = Vector2(1, 1)
	var sh3 := Shader.new()
	sh3.code = "shader_type spatial;\nrender_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;\nvarying float nb;\nvoid vertex() {\n\tnb = INSTANCE_CUSTOM.r;\n\tvec3 ech = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);\n\tMODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);\n\tMODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(ech.x, 0.0, 0.0, 0.0), vec4(0.0, ech.y, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));\n}\nvoid fragment() {\n\tfloat x = abs(UV.x - 0.5);\n\tfloat a = 0.0;\n\tfloat b = 0.0;\n\tfor (int i = 0; i < 2; i++) {\n\t\tif (float(i) < nb - 0.5) {\n\t\t\tfloat y0 = (nb > 1.5 ? 0.14 : 0.3) + 0.36 * float(i);\n\t\t\tfloat d = abs(UV.y - (y0 + x * 0.75));\n\t\t\tfloat dans = step(x, 0.44);\n\t\t\ta = max(a, dans * step(d, 0.085));\n\t\t\tb = max(b, step(x, 0.48) * step(d, 0.14));\n\t\t}\n\t}\n\tALBEDO = mix(vec3(0.02), vec3(1.9, 1.35, 0.25), a);\n\tALPHA = max(a, b * 0.85);\n}\n"
	var m3 := ShaderMaterial.new()
	m3.shader = sh3
	m3.render_priority = 6
	qg.material = m3
	mm_grade = MultiMesh.new()
	mm_grade.transform_format = MultiMesh.TRANSFORM_3D
	mm_grade.use_custom_data = true
	mm_grade.mesh = qg
	mm_grade.instance_count = 300
	mm_grade.visible_instance_count = 0
	var mi3 := MultiMeshInstance3D.new()
	mi3.multimesh = mm_grade
	mi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi3.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 60, 800))
	add_child(mi3)
	mm_barre = MultiMesh.new()
	mm_barre.transform_format = MultiMesh.TRANSFORM_3D
	mm_barre.use_custom_data = true
	mm_barre.mesh = b
	mm_barre.instance_count = 300
	mm_barre.visible_instance_count = 0
	var mi2 := MultiMeshInstance3D.new()
	mi2.multimesh = mm_barre
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi2.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 60, 800))
	add_child(mi2)

func _fantome() -> void:
	var b := BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.2, 1, 0.4, 0.4)
	fantome = forme(self, b, Vector3.ZERO, m, false)
	fantome.visible = false

func _pluie() -> void:
	pluie = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(34, 0.5, 34)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pluie.process_material = pm
	var b := BoxMesh.new()
	b.size = Vector3(0.016, 0.55, 0.016)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.55, 0.65, 0.9, 0.09)
	b.material = m
	pluie.draw_pass_1 = b
	pluie.amount = 2600
	pluie.lifetime = 0.8
	pluie.preprocess = 1.0
	pluie.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 34, 80))
	pluie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pluie)

func regle_qualite(q: int) -> void:
	qualite = q
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.72, 0.9][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][q]
	monde.env.glow_enabled = q >= 1
	monde.soleil.shadow_enabled = q >= 1
	monde.soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	monde.soleil.directional_shadow_max_distance = 120.0 if q == 2 else 80.0
	for l in get_tree().get_nodes_in_group("lampes_deco"): (l as Node3D).visible = q >= 1
	pluie.amount = [800, 1600, 2600][q]
	hud_sale = true

func _mesure(dt: float) -> void:
	t_mes += dt
	n_mes += 1
	if t_mes >= 1.0:
		ips = n_mes / t_mes
		jeu_moy = jeu_somme / maxf(1.0, n_mes)
		jeu_max = jeu_pointe
		jeu_somme = 0.0
		jeu_pointe = 0.0
		if not pause and Engine.get_frames_drawn() > 30:
			ips_min = minf(ips_min, ips)
			var rid := get_viewport().get_viewport_rid()
			t_cpu = lerpf(t_cpu, RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu(), 0.3)
			t_gpu = lerpf(t_gpu, RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.3)
			t_proc = lerpf(t_proc, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.3)
			diag = "Mesures : %d images/s (pire %d), qualité %s\njeu %.1f ms (pointe %.0f), préparation de l'image %.0f ms, carte graphique %.0f ms\n%d objets, %d appels, %d k triangles, règles %.0f ms" % [roundi(ips), roundi(ips_min), ["basse", "moyenne", "haute"][qualite], jeu_moy, jeu_max, t_cpu, t_gpu, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), pas_ms]
		# Qualité automatique : on baisse après 3 secondes de suite sous 38 images/s (un à-coup isolé ne compte pas),
		# on retente le cran du dessus après 20 secondes très fluides, et on y renonce s'il a déjà échoué.
		if auto_q and not pause and Engine.get_frames_drawn() > 300:
			# Une baisse qui ne rapporte rien est annulée : mesuré chez Nico le 28.12, la qualité basse
			# donnait 33 images/s là où la haute en donnait 45, la cause du ralentissement était ailleurs.
			var maint := Time.get_ticks_msec()
			if essai_baisse > 0 and maint - essai_baisse > 5000:
				essai_baisse = 0
				if ips < ips_avant_baisse * 1.12 and qualite < 2:
					regle_qualite(qualite + 1)
					gel_baisse = maint + 90000
					n_lent = 0
			if ips < 34.0:
				n_lent += 1
				n_vite = 0
				if n_lent >= 3 and qualite > 0 and maint > gel_baisse and essai_baisse == 0:
					if maint - t_montee < 30000: plafond_q = qualite - 1
					ips_avant_baisse = ips
					essai_baisse = maint
					regle_qualite(qualite - 1)
					n_lent = 0
			else:
				n_lent = 0
				n_vite = n_vite + 1 if ips > 57.0 else 0
				if n_vite >= 20 and qualite < plafond_q:
					regle_qualite(qualite + 1)
					t_montee = Time.get_ticks_msec()
					n_vite = 0
		t_mes = 0.0
		n_mes = 0
		hud_sale = true

# ---------- désigner au doigt ----------
func _sol_ecran(pos: Vector2) -> Vector2:
	var o := cam.cam.project_ray_origin(pos)
	var d := cam.cam.project_ray_normal(pos)
	var y := 0.0
	var p := o
	for i in 4:
		if absf(d.y) < 0.001: break
		p = o + d * ((y - o.y) / d.y)
		var c := monde.case_de(p)
		y = maxf(monde.h(c.x, c.y), -0.3)
	return monde.case_de(p)

func _pique(pos: Vector2) -> Dictionary:
	var best := {}
	var bd := 1e9
	for id in vus:
		var f: Dictionary = vus[id]
		if not f.vu or f.mort or f.isb: continue
		var p3: Vector3 = (f.n as Node3D).position + Vector3(0, f.haut * 0.5, 0)
		if cam.cam.is_position_behind(p3): continue
		var d := cam.cam.unproject_position(p3).distance_to(pos)
		var seuil: float = 46.0 + 400.0 * f.z / cam.dist
		if d < seuil and d < bd:
			bd = d
			best = f
	if not best.is_empty(): return best
	var c := _sol_ecran(pos)
	for id in vus:
		var f: Dictionary = vus[id]
		if not f.isb or not f.vu: continue
		var p: Vector2 = f.p1
		if absf(c.x - p.x) <= f.z / 2.0 + 0.25 and absf(c.y - p.y) <= f.z / 2.0 + 0.25: return f
	return {}

func _a_commando() -> int:
	for id in sel:
		var f = vus.get(id)
		if f != null and f.t == "explo": return id
	return 0

func _tape(pos: Vector2) -> void:
	if fini or pause: return
	var c := _sol_ecran(pos)
	var N := S.N
	c.x = clampf(c.x, 0.5, N - 0.5)
	c.y = clampf(c.y, 0.5, N - 0.5)
	if mode == "pose": return
	if mode == "iem":
		mode = ""
		ordre(func() -> void:
			if not S.emp_fire(moi, c.x, c.y): hud.dit("Impulsion impossible ici : zone non visible"))
		return
	if mode == "ultime":
		mode = ""
		ordre(func() -> void:
			if not S.ult_fire(moi, c.x, c.y): hud.dit("Frappe impossible ici : zone inexplorée"))
		return
	if mode == "leurre":
		mode = ""
		ordre(func() -> void: S.capa_fire(moi, c.x, c.y))
		return
	selp = -1
	for i in S.postes.size():
		var P: Dictionary = S.postes[i]
		if Sim.hyp(P.x - c.x, P.y - c.y) > 2.8: continue
		if P.s == moi and sel.is_empty():
			selp = i
			selb = 0
			hud_sale = true
			return
		if P.s != moi and not sel.is_empty():
			var ids1 := sel.duplicate()
			ordre(func() -> void: S.order(moi, ids1, "amove", P.x, P.y + 3.4))
			_parle("attaque")
			marque(P.x, P.y, Sim.POSTE_R, Color(1, 0.2, 0.15), 1.0)
			hud.dit("Assaut de l'avant-poste : tes unités doivent rester dans le cercle")
			return
		if P.s != moi:
			hud.dit("Avant-poste %s : envoie des unités armées dans le cercle pour le prendre" % ("neutre" if P.s < 0 else "ennemi"))
			return
	if _a_commando() != 0:
		for i in S.pois.size():
			var P: Dictionary = S.pois[i]
			if P.etat == 0 and Sim.hyp(P.x - c.x, P.y - c.y) < 2.2:
				var ids0 := sel.duplicate()
				ordre(func() -> void: S.order(moi, ids0, "poi", P.x, P.y, i))
				marque(P.x, P.y, 2.4, Color(0.7, 0.3, 1.0), 1.0)
				hud.dit("Le commando et son escorte vont affronter le gardien")
				return
	var f := _pique(pos)
	var temps := Time.get_ticks_msec() / 1000.0
	cible_sab = 0
	if not f.is_empty() and f.s == moi:
		if f.isb:
			selb = f.id
			sel = []
		else:
			selb = 0
			if dernier_tap.id == f.id and temps - dernier_tap.t < 0.45:
				sel = []
				for id in vus:
					var g: Dictionary = vus[id]
					if g.s == moi and not g.isb and g.t == f.t and not cam.cam.is_position_behind((g.n as Node3D).position):
						var e := cam.cam.unproject_position((g.n as Node3D).position)
						if get_viewport().get_visible_rect().has_point(e): sel.append(id)
			else: sel = [f.id]
			dernier_tap = {"id": f.id, "t": temps}
			_parle("choix")
		hud_sale = true
		return
	if not f.is_empty() and not sel.is_empty():
		var ids := sel.duplicate()
		var cid: int = f.id
		if f.isb and _a_commando() != 0:
			cible_sab = cid
			ids.erase(_a_commando())
		ordre(func() -> void: S.order(moi, ids, "attack", 0, 0, cid))
		_parle("attaque")
		marque(f.p1.x, f.p1.y, maxf(1.0, f.z * E * 0.7), Color(1, 0.2, 0.15), 0.7)
		return
	if not sel.is_empty():
		var ids := sel.duplicate()
		var recolte: bool = S.crm[int(c.y) * N + int(c.x)] > 0
		var k := "harvest" if recolte else ("amove" if assaut else "move")
		ordre(func() -> void: S.order(moi, ids, k, c.x, c.y))
		_parle("attaque" if k == "amove" else "ordre")
		marque(c.x, c.y, 0.9, Color(0.3, 1.0, 0.5) if not assaut or recolte else Color(1.0, 0.75, 0.2), 0.6)
		return
	if selb != 0:
		var b := selb
		ordre(func() -> void: S.rally(moi, b, c.x, c.y))
		marque(c.x, c.y, 0.8, Color(0.4, 0.7, 1.0), 0.8)

func _parle(genre: String) -> void:
	if sons != null: sons.parle(S.fac[moi], genre)

func _zone_fin() -> void:
	var r := Rect2(zone_a, zone_b - zone_a).abs()
	sel = []
	selb = 0
	if r.size.length() > 20:
		for id in vus:
			var f: Dictionary = vus[id]
			if f.s != moi or f.isb or f.t == "drone" or not f.vu: continue
			var p3: Vector3 = (f.n as Node3D).position
			if cam.cam.is_position_behind(p3): continue
			if r.has_point(cam.cam.unproject_position(p3)): sel.append(id)
		if not sel.is_empty(): _parle("choix")
	mode = ""
	cam.bloque = false
	zone_on = false
	hud.zone(Rect2())
	hud_sale = true

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if mode == "zone":
			if t.pressed:
				zone_a = t.position
				zone_b = t.position
				zone_on = true
			elif zone_on: _zone_fin()
			return
		if t.pressed: touche[t.index] = {"p": t.position, "t": Time.get_ticks_msec(), "seul": touche.is_empty()}
		elif touche.has(t.index):
			var q: Dictionary = touche[t.index]
			touche.erase(t.index)
			if q.seul and touche.is_empty() and (t.position - q.p).length() < 16.0 and Time.get_ticks_msec() - q.t < 400: _tape(t.position)
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if mode == "zone" and zone_on:
			zone_b = d.position
			hud.zone(Rect2(zone_a, zone_b - zone_a).abs())
		elif touche.size() > 1:
			for k in touche: touche[k].seul = false

# ---------- actions venues de l'interface ----------
# ---------- ordres vocaux ----------
func _armee() -> Array:
	var l: Array = []
	for e in S.ents:
		if e.s == moi and not e.isb and e.hp > 0 and e.t != "drone" and e.t != "explo": l.append(e.id)
	l.sort()
	return l

func _groupe(g: int) -> Array:
	var tous := _armee()
	if g <= 0: return tous
	var pris := {}
	for k in 2:
		groupes[k] = (groupes[k] as Array).filter(func(id): return id in tous)
		for id in groupes[k]: pris[id] = true
	for id in tous:
		if not pris.has(id): (groupes[0] if groupes[0].size() <= groupes[1].size() else groupes[1]).append(id)
	return groupes[g - 1]

func _lieu(dir: String) -> Vector2:
	var N := float(S.N)
	var m := {"n": Vector2(0.5, 0.14), "s": Vector2(0.5, 0.86), "o": Vector2(0.14, 0.5), "e": Vector2(0.86, 0.5), "c": Vector2(0.5, 0.5), "no": Vector2(0.16, 0.16), "ne": Vector2(0.84, 0.16), "so": Vector2(0.16, 0.84), "se": Vector2(0.84, 0.84)}
	if m.has(dir): return m[dir] * N
	var ici := Vector2(S.start[moi].x, S.start[moi].y)
	if dir == "base": return ici
	var best := ici
	var bd := 1e9
	for s in S.n:
		if s == moi or S.dead[s] != 0: continue
		var p := Vector2(S.start[s].x, S.start[s].y)
		if p.distance_to(ici) < bd:
			bd = p.distance_to(ici)
			best = p
	return best

func _voix(texte: String) -> void:
	if fini or S == null: return
	hud.dit("« %s »" % texte, true)
	var cs := Voix.comprend(texte)
	if cs.is_empty():
		hud.dit("Ordre non compris. Exemples : « groupe un au nord », « trois tourelles », « tout le monde attaque »")
		return
	ordre(_voix_fait.bind(cs))

# Exécuté entre deux pas des règles.
func _voix_fait(cs: Array) -> void:
	var noms := {"n": "nord", "s": "sud", "o": "ouest", "e": "est", "c": "centre", "no": "nord-ouest", "ne": "nord-est", "so": "sud-ouest", "se": "sud-est", "base": "base", "ennemi": "base ennemie"}
	for c in cs:
		match c.k:
			"pause":
				if not pause: action("pause")
			"cam": action("base")
			"groupes":
				var tous := _armee()
				groupes = [[], []]
				for i in tous.size(): groupes[i % 2].append(tous[i])
				hud.dit("Deux groupes : %d et %d unités" % [groupes[0].size(), groupes[1].size()])
			"halte":
				var ids := _groupe(c.g).duplicate()
				S.order(moi, ids, "stop")
				hud.dit("Halte")
			"va":
				var ids: Array = []
				if c.g == -1:
					var com = S.commando(moi)
					if com != null: ids = [com.id]
				else: ids = _groupe(c.g).duplicate()
				if ids.is_empty():
					hud.dit("Aucune unité pour cet ordre")
					continue
				var p := _lieu(c.dir)
				var k: String = "amove" if c.att else "move"
				S.order(moi, ids, k, p.x, p.y)
				marque(p.x, p.y, 1.4, Color(1.0, 0.75, 0.2) if c.att else Color(0.3, 1.0, 0.5), 1.2)
				hud.dit("%s : %s vers %s (%d unités)" % ["Commando" if c.g == -1 else ("Armée" if c.g == 0 else "Groupe %d" % c.g), "assaut" if c.att else "marche", noms.get(c.dir, c.dir), ids.size()])
			"perm":
				var q: String = c.q
				var v = c.n if q == "tour" else c.v
				S.ordre_perm(moi, q, v)
				if q == "tour": hud.dit("Ordre permanent : %d tourelle(s) autour de la base dès que possible" % c.n if c.n > 0 else "Ordre des tourelles annulé")
				else: hud.dit("Ordre permanent « %s » : %s" % [{"troupe": "troupes en continu", "engin": "engins en continu", "repare": "réparer tout seul"}[q], "activé" if c.v else "arrêté"])
			"bati":
				var t: String = c.t
				var w := S.bati_auto(moi, t)
				hud.dit(Sim.T[t].n + (" : mise en chantier" if w == "" else " : " + w))

func action(k: String, arg = null) -> void:
	if fini and k != "menu": return
	if sons != null: sons.joue("clic", null, -4.0, 0.03)
	match k:
		"pause":
			pause = not pause
			hud.montre_pause(pause)
			if pause: sauver()
		"menu":
			sauver()
			var m: Node = (load("res://menu.tscn") as PackedScene).instantiate()
			get_tree().root.add_child(m)
			queue_free()
		"abandon":
			pause = false
			hud.montre_pause(false)
			ordre(func() -> void: S.giveup(moi))
			hud.dit("Autodestruction de la base engagée", true)
		"micro":
			voix.ecoute()
		"son":
			sons.regle(not sons.actif)
			hud.b_son.text = "Son : " + ("oui" if sons.actif else "non")
		"qualite":
			auto_q = false
			regle_qualite((qualite + 2) % 3)
		"armee":
			# Un second appui sur « Armée » (ou un appui quand le commando est déjà choisi) ajoute le commando au groupe.
			var avec := false
			for id in sel:
				var f0 = vus.get(id)
				if f0 != null and f0.s == moi and not f0.isb: avec = true
			mode = ""
			cam.bloque = false
			sel = []
			selb = 0
			for id in vus:
				var f: Dictionary = vus[id]
				if f.s == moi and not f.isb and f.t != "drone" and not f.mort and (avec or f.t != "explo"): sel.append(id)
			if not sel.is_empty(): _parle("choix")
			hud.dit("Armée et commando sélectionnés" if avec else "Armée sélectionnée (appuie encore pour ajouter le commando)")
		"zone":
			mode = "" if mode == "zone" else "zone"
			cam.bloque = mode == "zone"
		"assaut": assaut = not assaut
		"pdef":
			var ip := selp
			ordre(func() -> void:
				var w := S.poste_defense(moi, ip)
				if w != "": hud.dit(w))
		"prallie":
			var ip := selp
			ordre(func() -> void: S.poste_rallie(moi, ip))
			hud.dit("Tes nouvelles unités rejoindront cet avant-poste")
		"desel":
			selp = -1
			sel = []
			selb = 0
			cible_sab = 0
			mode = ""
			cam.bloque = false
		"stop":
			var ids := sel.duplicate()
			ordre(func() -> void: S.order(moi, ids, "stop"))
		"commando":
			mode = ""
			cam.bloque = false
			for id in vus:
				var f: Dictionary = vus[id]
				if f.s == moi and f.t == "explo":
					sel = [id]
					selb = 0
					cam.cible = (f.n as Node3D).position * Vector3(1, 0, 1)
		"base":
			var p0 = S.start[moi]
			cam.cible = monde.w(p0.x, p0.y) * Vector3(1, 0, 1)
		"capa":
			if S.fac[moi] == "crazy":
				mode = "leurre"
				hud.dit("Touche l'endroit où lancer le leurre")
			else: ordre(func() -> void: S.capa_fire(moi))
		"saboter":
			var cid := cible_sab
			var com := _a_commando()
			cible_sab = 0
			if com != 0 and cid != 0: ordre(func() -> void: S.order(moi, [com], "sab", 0, 0, cid))
		"iem":
			mode = "iem"
			hud.dit("Touche la cible de l'impulsion")
		"ultime":
			mode = "ultime"
			hud.dit("Touche la cible de la frappe ultime")
		"reparer":
			var b := selb
			ordre(func() -> void: S.repair(moi, b))
		"remettre":
			var b := selb
			ordre(func() -> void: S.fixer(moi, b))
		"evoluer":
			var b := selb
			ordre(func() -> void:
				var eb = S.map.get(b)
				if eb == null: return
				var w := S.evolue(moi, eb.t, b)
				if w != "": hud.dit(w))
		"vendre":
			var b := selb
			selb = 0
			ordre(func() -> void: S.sell(moi, b))
		"carte":
			var t: String = arg
			if t.begins_with("p:"):
				ordre(func() -> void: S.ordre_perm(moi, t.substr(2)))
			elif t.begins_with("e:"):
				ordre(func() -> void:
					var w := S.evolue(moi, t.substr(2))
					if w != "": hud.dit(w))
			elif Sim.T.has(t) and Sim.T[t].b == 1:
				mode = "pose"
				pose_t = t
				pose_ok = "…"
				sel = []
				selb = 0
			else:
				ordre(func() -> void:
					var w := S.train(moi, t)
					if w != "": hud.dit(w))
		"annule_carte":
			var t: String = arg
			ordre(func() -> void: S.cancel(moi, t))
		"poser":
			var t := pose_t
			var c := pose_c
			ordre(func() -> void:
				var w := S.place(moi, t, c.x, c.y)
				if w != "": hud.dit(w)
				else: mode = "")
		"annuler_pose": mode = ""
		"va":
			var v: Vector2 = arg
			cam.cible = monde.w(v.x, v.y) * Vector3(1, 0, 1)
	hud_sale = true

func _maj_hud() -> void:
	hud_sale = false
	hud.maj()

# ---------- captures (pour les essais sans téléphone) ----------
func _capture() -> void:
	if OS.get_environment("LZ_COMBAT") != "":      # essai : centre la caméra sur le dernier combat
		var dern = null
		for e in S.ents:
			if dern == null or e.lh > dern.lh: dern = e
		if dern != null: cam.cible = monde.w(dern.x, dern.y)
	var v := OS.get_environment("LZ_CAM").split_floats(",")
	if v.size() >= 6:
		cam.cible += Vector3(v[0], v[1], v[2])
		cam.dist = v[3]
		cam.lacet = v[4]
		cam.tangage = v[5]
	var ex := OS.get_environment("LZ_EXP")
	if ex == "abime":
		for e in S.ents:
			if e.isb: e.hp = e.mhp * 0.4
	if ex == "sansombre": monde.soleil.shadow_enabled = false
	if ex == "haute":      # essai : qualité haute figée (en local la qualité automatique tombe toujours en basse)
		auto_q = false
		regle_qualite(2)
	if ex == "ortho": monde.soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	if ex == "sanslueur": monde.env.glow_enabled = false
	if ex == "sanspluie": pluie.visible = false
	if ex == "sansmsaa": get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if ex == "sanslampes":
		var pile: Array = [self]
		while not pile.is_empty():
			var x: Node = pile.pop_back()
			for c in x.get_children(): pile.append(c)
			if x is OmniLight3D or x is SpotLight3D: (x as Light3D).visible = false
	if ex == "solsimple": monde.mat_sol.set_shader_parameter("simple", true)
	if ex == "sansdecor":
		for d in monde.decor: (d.n as Node3D).visible = false
	if ex == "sansunites":
		for id in vus: (vus[id].n as Node3D).visible = false
	var attente := float(OS.get_environment("LZ_ATTENTE")) if OS.get_environment("LZ_ATTENTE") != "" else 3.0
	for q in OS.get_environment("LZ_TAPS").split(";", false):
		await get_tree().create_timer(0.5).timeout
		var a := q.split(":")
		if a[0] == "bomb":
			var cc := monde.case_de(cam.cible)
			_bombardier(cc.x, cc.y)
		elif a[0] == "fin":      # essai : écran de fin (victoire)
			fini = true
			S.over = {"win": moi, "t": S.t, "sd": 0}
			hud.fin(true, S)
		elif a[0] == "boum":      # essai : destruction d'un bâtiment fictif sous la caméra
			var cb := monde.case_de(cam.cible)
			_evenement({"k": "die", "b": true, "z": 3, "t": "usine", "x": cb.x + 3.0, "y": cb.y + 3.0, "id": -5, "s": 0})
			_evenement({"k": "die", "b": false, "z": 0, "t": "char", "x": cb.x - 3.0, "y": cb.y + 3.0, "id": -6, "s": 0})
		elif a[0] == "fx":      # essai : tous les effets d'armes côte à côte, relancés en boucle
			Engine.time_scale = 0.15      # au ralenti, sinon les effets sont plus brefs qu'une image d'essai
			var tm := Timer.new()
			tm.wait_time = 0.11
			add_child(tm)
			tm.timeout.connect(func() -> void:
				var cc := monde.case_de(cam.cible)
				var noms := ["chain", "bat", "ham", "kat", "rail", "bolt", "volt", "arc", "flam"]
				for i in noms.size():
					var x: float = cc.x - 8.0 + i * 2.0
					_evenement({"k": "shot", "w": noms[i], "s": i % S.n, "id": 0, "t": "char", "x": x, "y": cc.y + 2.0, "x2": x + 0.4, "y2": cc.y - (1.0 if noms[i] in MELEE else 2.2), "id2": 0, "a2": 0, "b2": 0}))
			tm.start()
		elif a[0] == "duel":
			S.duel = {"s": moi, "poi": 0, "ids": S.ents.filter(func(e): return e.s == moi and not e.isb and e.t != "drone").map(func(e): return e.id)}
		elif a[0] == "t": tactique._tape(Vector2(float(a[1]), float(a[2])))
		elif a[0] == "tfin": tactique._fin_tour()
		elif a[0] == "tauto":
			await tactique._auto()
			await get_tree().create_timer(3.5).timeout
		elif a[0] == "a": action(a[1], a[2] if a.size() > 2 else null)
		elif a[0] == "h": hud._carte_touchee(q.substr(2))      # essai : appui sur une carte, comme au doigt
		elif a[0] == "cam": cam.cible += Vector3(float(a[1]), 0, float(a[2]))
		else:
			var xy := q.split_floats(",")
			_tape(Vector2(xy[0], xy[1]))
		print("essai ", q, " sel=", sel, " selb=", selb, " mode=", mode, " pose=", pose_ok, " lumen=", int(S.money[moi]))
	await get_tree().create_timer(attente).timeout
	print("images/s ", ips, " pas ", pas_ms, " ms, entités ", S.ents.size(), " tick ", S.tick, " majs ", hud.n_maj, " tache ", tache, " acc ", acc, " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " appels ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objets ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " gpu_ms ", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), " cpu_ms ", RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
	if OS.get_environment("LZ_RECENSE") != "":      # essai : nombre de maillages par famille
		var fam := {}
		for id in vus:
			var f: Dictionary = vus[id]
			var k: String = ("bat " if f.isb else "unite ") + str(f.t)
			fam[k] = fam.get(k, 0) + (f.n as Node).find_children("*", "GeometryInstance3D", true, false).size()
		for c in monde.get_children(): fam["monde " + c.name.left(14)] = fam.get("monde " + c.name.left(14), 0) + c.find_children("*", "GeometryInstance3D", true, false).size() + (1 if c is GeometryInstance3D else 0)
		for c in get_children():
			if c != monde: fam["partie " + c.get_class()] = fam.get("partie " + c.get_class(), 0) + c.find_children("*", "GeometryInstance3D", true, false).size() + (1 if c is GeometryInstance3D else 0)
		var cles := fam.keys()
		cles.sort_custom(func(x, y): return fam[x] > fam[y])
		for k in cles.slice(0, 22): print("essai recense ", k, " ", fam[k])
	print("essai objets ", int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), " appels ", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), " ktri ", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0))
	get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_SHOT"))
	get_tree().quit()
