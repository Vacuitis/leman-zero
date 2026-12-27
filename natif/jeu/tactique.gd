class_name Tactique
extends Node3D
# Écran du combat au tour par tour contre le gardien d'un lieu. La partie est figée pendant ce temps.

const C := 2.3                       # taille d'une case, en mètres
const O := Vector3(0, 220, 0)        # l'arène flotte loin au-dessus de la carte
const VIOLET := Color(0.7, 0.3, 1.0)

var partie: Partie
var combat: Tac
var cam: Camera3D
var cases: Array = []
var fiches: Array = []               # fiche d'affichage de chaque unité, dans l'ordre de combat.us
var choisi = null
var occupe := false
var fini := false
var ui: CanvasLayer
var titre: Label
var aide: Label
var b_fin: Button
var b_souffle: Button
var m_base: StandardMaterial3D
var m_va: StandardMaterial3D
var m_tir: StandardMaterial3D
var m_sel: StandardMaterial3D
var touche := {}
var objets := {}                    # case -> décor de l'obstacle posé dessus

func pos(x: float, y: float, h := 0.0) -> Vector3:
	return O + Vector3((x - (Tac.W - 1) / 2.0) * C, h, (y - (Tac.H - 1) / 2.0) * C)

func _mat(col: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.5
	m.roughness = 0.4
	if e > 0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = e
	return m

func _piece(parent: Node3D, nom: String, larg: float, p: Vector3) -> void:
	var n := partie.monde.kit.piece(nom)
	var tz: Vector3 = n.get_meta("taille")
	n.scale = Vector3.ONE * larg / maxf(tz.x, tz.z)
	n.position = p
	parent.add_child(n)

func _voile_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m

# Décor autour du plateau : ruines, rochers, épaves, troncs, lampadaires. Rien sur les cases elles-mêmes.
func _alentours() -> void:
	var alea := RandomNumberGenerator.new()
	alea.seed = 77 + int(partie.S.duel.poi)
	var lx := Tac.W * C / 2.0
	var lz := Tac.H * C / 2.0
	var noms := ["moon_rock_01", "moon_rock_04", "rock_07", "rock_09", "namaqualand_boulder_04", "tree_stump_01", "dead_tree_trunk_02", "moon_rock_06", "shrub_03", "quiver_tree_02"]
	for k in 34:
		var a := k / 34.0 * TAU + alea.randf_range(-0.1, 0.1)
		var p := Vector3(cos(a) * (lx + alea.randf_range(2.4, 9.0)), 0, sin(a) * (lz + alea.randf_range(2.2, 7.0)))
		if absf(p.x) < lx + 1.2 and absf(p.z) < lz + 1.2: continue
		var nom: String = noms[alea.randi() % noms.size()]
		var r := partie.monde.modele(nom, alea.randf_range(3.5, 5.0) if nom == "quiver_tree_02" else alea.randf_range(1.4, 3.4), true)
		r.position = O + p
		r.rotation.y = alea.randf() * TAU
		add_child(r)
	# grands décors fabriqués, en arrière-plan et sur les côtés (jamais devant, pour ne pas cacher le plateau)
	var grands := [["ruine2", 7.5, false, Vector3(-lx * 0.5, 0, -lz - 5.2), 0.0], ["bateau1", 7.5, false, Vector3(lx * 0.45, 0, -lz - 5.4), 0.4], ["pylone", 11.0, true, Vector3(-lx - 6.5, 0, -lz - 2.0), 0.6], ["epave_camion", 6.5, false, Vector3(-lx - 6.5, 0, lz * 0.3), 1.3], ["citerne", 4.5, false, Vector3(lx + 5.5, 0, -lz * 0.4), 0.0], ["epave_char", 5.5, false, Vector3(lx + 6.5, 0, lz * 0.7), 2.2], ["enseigne1", 6.5, true, Vector3(lx + 2.6, 0, -lz - 2.6), -0.5], ["enseigne2", 7.0, true, Vector3(-lx - 2.6, 0, -lz - 3.0), 0.5], ["epave_voiture", 4.2, false, Vector3(-lx * 0.02, 0, -lz - 3.4), 0.3], ["ruine1", 14.0, true, Vector3(lx + 9.0, 0, -lz - 10.0), 0.3]]
	for g in grands:
		var r := partie.monde.meshy(g[0], g[1], g[2], 0.04)
		r.position = O + g[3]
		r.rotation.y = g[4]
		add_child(r)
	for k in 2:
		var r := partie.monde.modele("street_lamp_01" if k % 2 == 0 else "street_lamp_02", 1.2, false)
		r.scale *= 2.0
		r.position = O + Vector3((-1 if k % 2 == 0 else 1) * (lx + 1.6), 0, -lz - 1.4)
		add_child(r)

func _ready() -> void:
	# sol de la cour : béton sale autour, dalles fissurées sous les pieds (deux teintes en damier)
	var m_cour := StandardMaterial3D.new()
	m_cour.albedo_texture = load("res://tiers/ph/sol/mud_cracked_dry_riverbed_002_diff_2k.jpg")
	m_cour.normal_enabled = true
	m_cour.normal_texture = load("res://tiers/ph/sol/mud_cracked_dry_riverbed_002_nor_gl_2k.jpg")
	m_cour.albedo_color = Color(0.62, 0.58, 0.60)
	m_cour.uv1_triplanar = true
	m_cour.uv1_scale = Vector3(0.12, 0.12, 0.12)
	m_cour.roughness = 0.85
	partie.boite(self, Vector3(Tac.W * C + 46, 1.0, Tac.H * C + 40), O + Vector3(0, -0.62, 0), m_cour, false)
	var dalles: Array = []
	for k in 2:
		var md := StandardMaterial3D.new()
		md.albedo_texture = load("res://tiers/ph/sol/cracked_concrete_wall_diff_1k.jpg")
		md.normal_enabled = true
		md.normal_texture = load("res://tiers/ph/sol/cracked_concrete_wall_nor_gl_1k.jpg")
		md.albedo_color = Color(0.40, 0.42, 0.50) if k == 0 else Color(0.30, 0.32, 0.40)
		md.uv1_triplanar = true
		md.uv1_world_triplanar = true
		md.uv1_scale = Vector3(0.2, 0.2, 0.2)
		md.roughness = 0.7
		md.metallic = 0.15
		dalles.append(md)
	var m_voile := StandardMaterial3D.new()
	m_voile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_voile.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_voile.albedo_color = Color(0, 0, 0, 0)
	m_base = m_voile
	m_va = _voile_mat(Color(0.2, 0.85, 1.0, 0.42))
	m_tir = _voile_mat(Color(1.0, 0.15, 0.1, 0.5))
	m_sel = _voile_mat(Color(1.0, 0.85, 0.3, 0.8))
	var m_rouge := partie.mat_neon(Color(1.0, 0.25, 0.1), 2.5)
	# Les dalles : deux objets seulement (un par teinte) au lieu d'un par case.
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(C * 0.96, 0.14, C * 0.96)
		bm.material = dalles[k]
		mm.mesh = bm
		mm.instance_count = (Tac.W * Tac.H + 1 - k) / 2
		var n := 0
		for y in Tac.H:
			for x in Tac.W:
				if (x + y) % 2 != k: continue
				mm.set_instance_transform(n, Transform3D(Basis(), pos(x, y, -0.07)))
				n += 1
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for y in Tac.H:
		for x in Tac.W:
			var q := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(C * 0.9, C * 0.9)
			q.mesh = pm
			q.position = pos(x, y, 0.03)
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.material_override = m_base
			add_child(q)
			cases.append(q)
			var genre: int = combat.mur[y * Tac.W + x]
			if genre != 0:
				var r := Node3D.new()
				r.position = pos(x, y)
				r.rotation.y = x * 1.3 + y
				add_child(r)
				objets[Vector2i(x, y)] = r
				if genre == Tac.CAISSE:
					_piece(r, ["prop_cargobox5a", "prop_cargobox5b", "prop_cargobox1_a"][(x + y) % 3], C * 0.8, Vector3.ZERO)
					_piece(r, "prop_smallbox", C * 0.36, Vector3(C * 0.2, 0, C * 0.34))
				else:
					for k in 3: _piece(r, "prop_barrel", C * 0.34, Vector3(cos(k * 2.1) * C * 0.2, 0, sin(k * 2.1) * C * 0.2))
					partie.cyl(r, C * 0.4, 0.05, Vector3(0, 0.04, 0), m_rouge, -1.0, false)
					partie.lampe(r, Vector3(0, 1.6, 0), Color(1.0, 0.3, 0.1), 3.5, 1.2)
	_alentours()
	for k in 4:
		partie.lampe(self, O + Vector3((-1 if k % 2 == 0 else 1) * Tac.W * C * 0.45, 5.0, (-1 if k < 2 else 1) * Tac.H * C * 0.45), VIOLET if k % 2 == 1 else Partie.COUL[partie.S.fac[partie.moi]], 16.0, 1.6)
	for u in combat.us:
		u["k"] = fiches.size()
		var f: Dictionary
		if u.camp == 0: f = partie._unite(u.t, partie.moi)
		else: f = partie._unite(u.t, partie.moi)
		add_child(f.n)
		(f.n as Node3D).position = pos(u.x, u.y, f.vol * 0.4)
		(f.n as Node3D).rotation.y = PI / 2 if u.camp == 0 else -PI / 2
		(f.n as Node3D).scale *= 1.35
		partie._joue(f, "idle")
		var l := Label3D.new()
		l.font_size = 56
		l.pixel_size = 0.011
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.shaded = false
		l.outline_size = 14
		l.position = Vector3(0, f.haut + 0.7, 0)
		(f.n as Node3D).add_child(l)
		f["vie"] = l
		fiches.append(f)
	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.position = O + Vector3(0, 23.6, 17.4)
	cam.look_at(O + Vector3(0, 0, 0.8))
	cam.make_current()
	_interface()
	_rafraichit()

func _interface() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	titre = Label.new()
	titre.add_theme_font_size_override("font_size", 30)
	titre.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	titre.add_theme_constant_override("outline_size", 8)
	titre.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.set_anchors_preset(Control.PRESET_TOP_WIDE)
	titre.offset_top = 14
	ui.add_child(titre)
	aide = Label.new()
	aide.add_theme_font_size_override("font_size", 20)
	aide.add_theme_constant_override("outline_size", 6)
	aide.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	aide.anchor_top = 1.0
	aide.anchor_bottom = 1.0
	aide.anchor_right = 1.0
	aide.offset_left = 70
	aide.offset_top = -120
	aide.offset_right = -650
	aide.offset_bottom = -14
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aide.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ui.add_child(aide)
	var h := HBoxContainer.new()
	h.anchor_left = 1.0
	h.anchor_right = 1.0
	h.anchor_top = 1.0
	h.anchor_bottom = 1.0
	h.offset_left = -640
	h.offset_right = -60
	h.offset_top = -86
	h.offset_bottom = -12
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 10)
	ui.add_child(h)
	b_souffle = partie.hud.bouton("Second souffle\n(commando, 1 fois)", _souffle, Vector2(190, 70), Color(1.0, 0.8, 0.25))
	h.add_child(b_souffle)
	h.add_child(partie.hud.bouton("Combat\nautomatique", _auto, Vector2(150, 70)))
	b_fin = partie.hud.bouton("FIN DU TOUR", _fin_tour, Vector2(190, 70), Color(0.3, 1.0, 0.5))
	h.add_child(b_fin)

func _rafraichit() -> void:
	for u in combat.us:
		var f: Dictionary = fiches[u.k]
		var l: Label3D = f.vie
		(f.n as Node3D).visible = u.hp > 0
		l.text = "%d" % ceili(u.hp)
		l.modulate = Color(0.4, 1.0, 0.5) if u.camp == 0 else Color(1.0, 0.45, 0.4)
		if u.camp == 0 and u.bouge and u.agi: l.modulate = Color(0.55, 0.6, 0.6)
	for c in cases: (c as MeshInstance3D).material_override = m_base
	var txt := "Touche une de tes unités, puis une case bleue pour avancer ou un ennemi sur case rouge pour frapper. Une caisse voisine protège à moitié des tirs. Un baril visé explose et blesse tout ce qui le touche, amis compris."
	if choisi != null and choisi.hp > 0 and combat.tour == 0:
		var at := combat.atteignables(choisi)
		for p in at: (cases[p.y * Tac.W + p.x] as MeshInstance3D).material_override = m_va
		(cases[choisi.y * Tac.W + choisi.x] as MeshInstance3D).material_override = m_sel
		for v in combat.cibles(choisi): (cases[v.y * Tac.W + v.x] as MeshInstance3D).material_override = m_tir
		for b in combat.barils(choisi): (cases[b.y * Tac.W + b.x] as MeshInstance3D).material_override = m_tir
		txt = "%s : %d points de vie, frappe %d, portée %d, déplacement %d.%s" % [choisi.n, ceili(choisi.hp), roundi(choisi.dmg), choisi.po, choisi.pm, "  A déjà frappé ce tour." if choisi.agi else ""]
	for c in cases: (c as MeshInstance3D).visible = (c as MeshInstance3D).material_override != m_base      # un voile vide ne coûte plus rien
	aide.text = txt
	titre.text = ("Combat contre le gardien, tour %d : à toi" % combat.n_tour) if combat.tour == 0 else "Le gardien joue…"
	b_fin.disabled = combat.tour != 0 or occupe
	b_souffle.visible = combat.second_souffle
	b_souffle.disabled = combat.tour != 0 or occupe

func _tourne(u: Dictionary, x: float, y: float) -> void:
	var n: Node3D = fiches[u.k].n
	n.rotation.y = PI / 2 - atan2(y - u.y, x - u.x)

func _anime_bouge(u: Dictionary, x: int, y: int) -> void:
	var f: Dictionary = fiches[u.k]
	if x == u.x and y == u.y: return
	_tourne(u, x, y)
	partie._joue(f, "move")
	combat.bouge(u, x, y)
	var t := create_tween()
	t.tween_property(f.n, "position", pos(x, y, f.vol * 0.4), 0.38)
	await t.finished
	partie._joue(f, "idle")

func _anime_frappe(u: Dictionary, v: Dictionary) -> void:
	var f: Dictionary = fiches[u.k]
	_tourne(u, v.x, v.y)
	f["clip"] = ""
	partie._joue(f, "att", 0.05, 1.3)
	var col: Color = Partie.COUL[partie.S.fac[partie.moi]] if u.camp == 0 else VIOLET
	var de: Vector3 = (f.n as Node3D).position + Vector3(0, f.haut * 0.6, 0)
	var vers: Vector3 = (fiches[v.k].n as Node3D).position + Vector3(0, 1.0, 0)
	if u.po > 1: partie.rayon(de, vers, col.lerp(Color.WHITE, 0.3), 0.1, 0.25)
	else: partie.etincelles(vers, col, 14, 5.0)
	var d := combat.frappe(u, v)
	partie.texte_flottant(vers + Vector3(0, 1.2, 0), "-%d" % roundi(d), Color(1.0, 0.5, 0.3))
	await get_tree().create_timer(0.42).timeout
	if v.hp <= 0: partie.explosion((fiches[v.k].n as Node3D).position + Vector3(0, 0.5, 0), 0.6)
	partie._joue(f, "idle")
	_rafraichit()

func _anime_baril(u: Dictionary, b: Vector2i) -> void:
	var f: Dictionary = fiches[u.k]
	_tourne(u, b.x, b.y)
	f["clip"] = ""
	partie._joue(f, "att", 0.05, 1.3)
	var de: Vector3 = (f.n as Node3D).position + Vector3(0, f.haut * 0.6, 0)
	if u.po > 1: partie.rayon(de, pos(b.x, b.y, 0.6), Color(1.0, 0.8, 0.5), 0.1, 0.25)
	await get_tree().create_timer(0.25).timeout
	var cases_b: Array = []
	var touches := combat.explose(u, b, cases_b)
	for q in cases_b:
		partie.explosion(pos(q.x, q.y, 0.5), 1.5)
		if objets.has(q):
			(objets[q] as Node3D).queue_free()
			objets.erase(q)
	for t in touches:
		var v: Dictionary = t[0]
		partie.texte_flottant((fiches[v.k].n as Node3D).position + Vector3(0, 2.2, 0), "-%d" % roundi(t[1]), Color(1.0, 0.5, 0.3))
	await get_tree().create_timer(0.5).timeout
	partie._joue(f, "idle")
	_rafraichit()

func _souffle() -> void:
	if occupe or fini or combat.tour != 0 or not combat.second_souffle: return
	for u in combat.us:
		if u.camp == 0 and u.chef and u.hp > 0:
			combat.second_souffle = false
			u.bouge = false
			u.agi = false
			choisi = u
			partie.marque(0, 0, 0.01, Color.WHITE, 0.1)
	_rafraichit()

func _fin_tour() -> void:
	if occupe or fini or combat.tour != 0: return
	occupe = true
	choisi = null
	combat.fin_tour()
	combat.prepare_tour(1)
	_rafraichit()
	for u in combat.us.duplicate():
		if u.hp <= 0 or u.camp != 1: continue
		var c := combat.coup_ia(u)
		await _anime_bouge(u, c.x, c.y)
		if c.has("baril"): await _anime_baril(u, c.baril)
		elif c.cible != null: await _anime_frappe(u, c.cible)
		if combat.vainqueur() != -1: break
	if combat.vainqueur() == -1: combat.fin_tour()
	occupe = false
	_rafraichit()
	_verifie()

# Laisse l'ordinateur jouer tes unités jusqu'au bout (pour qui ne veut pas jouer le combat).
func _auto() -> void:
	while not fini:
		if occupe or combat.tour != 0: return
		occupe = true
		choisi = null
		combat.prepare_tour(0)
		for u in combat.us.duplicate():
			if u.hp <= 0 or u.camp != 0: continue
			var c := combat.coup_ia(u)
			await _anime_bouge(u, c.x, c.y)
			if c.has("baril"): await _anime_baril(u, c.baril)
			elif c.cible != null: await _anime_frappe(u, c.cible)
			if combat.vainqueur() != -1: break
		occupe = false
		_verifie()
		if fini: return
		await _fin_tour()

func _verifie() -> void:
	var v := combat.vainqueur()
	if v == -1 or fini: return
	fini = true
	occupe = true
	var prime: int = partie.S.pois[partie.S.duel.poi].prime
	titre.text = ("VICTOIRE ! " + ("Tu gagnes 2 000 lumen." if prime == 0 else "Dix combattants te rejoignent sur place.")) if v == 0 else "DÉFAITE. Ton groupe est perdu, le commando reviendra à la base."
	titre.add_theme_font_size_override("font_size", 40)
	aide.text = ""
	await get_tree().create_timer(2.6).timeout
	var morts: Array = []
	for u in combat.us:
		if u.camp == 0 and u.hp <= 0: morts.append(u.id)
	partie.duel_termine(v == 0, morts)

func _tape(p: Vector2) -> void:
	if occupe or fini or combat.tour != 0: return
	var o := cam.project_ray_origin(p)
	var d := cam.project_ray_normal(p)
	if absf(d.y) < 0.001: return
	var q := o + d * ((O.y - o.y) / d.y) - O
	var x := roundi(q.x / C + (Tac.W - 1) / 2.0)
	var y := roundi(q.z / C + (Tac.H - 1) / 2.0)
	var v = combat.en(x, y) if not (x < 0 or y < 0 or x >= Tac.W or y >= Tac.H) else null
	# On touche d'instinct le corps du personnage, pas la dalle sous ses pieds : on cherche donc d'abord l'unité la plus proche du doigt.
	var utile: bool = v != null or (choisi != null and (Vector2i(x, y) in combat.barils(choisi) or (not choisi.bouge and combat.atteignables(choisi).has(Vector2i(x, y)))))
	var meilleur := 26.0 if utile else 75.0
	for u in combat.us:
		if u.hp <= 0: continue
		var f: Dictionary = fiches[u.k]
		for h in [0.15, 0.5, 0.9]:
			var e := cam.unproject_position((f.n as Node3D).position + Vector3(0, f.haut * 1.35 * h, 0)).distance_to(p)
			if e < meilleur and (u.camp == 0 or (choisi != null and u in combat.cibles(choisi))):
				meilleur = e
				v = u
	if v == null and (x < 0 or y < 0 or x >= Tac.W or y >= Tac.H): return
	if v != null and v.camp == 0:
		choisi = v
	elif choisi != null and choisi.hp > 0:
		if v == null and Vector2i(x, y) in combat.barils(choisi):
			occupe = true
			await _anime_baril(choisi, Vector2i(x, y))
			occupe = false
		elif v != null and v in combat.cibles(choisi):
			occupe = true
			await _anime_frappe(choisi, v)
			occupe = false
		elif v == null and combat.atteignables(choisi).has(Vector2i(x, y)) and not choisi.bouge:
			occupe = true
			await _anime_bouge(choisi, x, y)
			occupe = false
	_rafraichit()
	_verifie()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed: touche[t.index] = t.position
		elif touche.has(t.index):
			var p0: Vector2 = touche[t.index]
			touche.erase(t.index)
			if (t.position - p0).length() < 40.0: _tape(t.position)
		get_viewport().set_input_as_handled()
