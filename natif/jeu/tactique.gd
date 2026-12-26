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

func _ready() -> void:
	m_base = _mat(Color(0.10, 0.11, 0.16), 0.0)
	m_va = _mat(Color(0.1, 0.7, 0.9), 0.9)
	m_tir = _mat(Color(1.0, 0.15, 0.1), 1.4)
	m_sel = _mat(Color(1.0, 0.85, 0.3), 1.2)
	partie.boite(self, Vector3(Tac.W * C + 6, 1.0, Tac.H * C + 6), O + Vector3(0, -0.62, 0), partie.mat_metal(Color(0.05, 0.05, 0.08)), false)
	for y in Tac.H:
		for x in Tac.W:
			cases.append(partie.boite(self, Vector3(C * 0.94, 0.12, C * 0.94), pos(x, y, -0.06), m_base, false))
			if combat.mur[y * Tac.W + x] == 1:
				var r := partie.monde.modele(Monde.ROCHERS[(x * 7 + y * 3) % Monde.ROCHERS.size()], C * 0.95, true)
				r.position = pos(x, y)
				r.rotation.y = x * 1.3 + y
				add_child(r)
	for k in 4:
		partie.lampe(self, O + Vector3((-1 if k % 2 == 0 else 1) * Tac.W * C * 0.45, 5.0, (-1 if k < 2 else 1) * Tac.H * C * 0.45), VIOLET if k % 2 == 1 else Partie.COUL[partie.S.fac[partie.moi]], 16.0, 3.5)
	for u in combat.us:
		u["k"] = fiches.size()
		var f: Dictionary
		if u.camp == 0: f = partie._unite(u.t, partie.moi)
		elif u.t == "gardien":
			f = partie._unite("char", partie.moi, Color(0.5, 0.1, 0.9))
			(f.n as Node3D).scale = Vector3.ONE * 1.25
		else: f = partie._unite("frelon", partie.moi, Color(0.5, 0.1, 0.9))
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
	cam.position = O + Vector3(0, 21.0, 15.5)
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
	var txt := "Touche une de tes unités, puis une case bleue pour avancer ou un ennemi sur case rouge pour frapper. Un rocher voisin protège des tirs."
	if choisi != null and choisi.hp > 0 and combat.tour == 0:
		var at := combat.atteignables(choisi)
		for p in at: (cases[p.y * Tac.W + p.x] as MeshInstance3D).material_override = m_va
		(cases[choisi.y * Tac.W + choisi.x] as MeshInstance3D).material_override = m_sel
		for v in combat.cibles(choisi): (cases[v.y * Tac.W + v.x] as MeshInstance3D).material_override = m_tir
		txt = "%s : %d points de vie, frappe %d, portée %d, déplacement %d.%s" % [choisi.n, ceili(choisi.hp), roundi(choisi.dmg), choisi.po, choisi.pm, "  A déjà frappé ce tour." if choisi.agi else ""]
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
	_rafraichit()
	for u in combat.us.duplicate():
		if u.hp <= 0 or u.camp != 1: continue
		var c := combat.coup_ia(u)
		await _anime_bouge(u, c.x, c.y)
		if c.cible != null: await _anime_frappe(u, c.cible)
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
		for u in combat.us.duplicate():
			if u.hp <= 0 or u.camp != 0: continue
			var c := combat.coup_ia(u)
			await _anime_bouge(u, c.x, c.y)
			if c.cible != null: await _anime_frappe(u, c.cible)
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
	titre.text = ("VICTOIRE ! " + ("Tu gagnes 1 500 lumen." if prime == 0 else "Dix combattants rejoignent ta base.")) if v == 0 else "DÉFAITE. Ton groupe est perdu, le commando reviendra à la base."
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
	if x < 0 or y < 0 or x >= Tac.W or y >= Tac.H: return
	var v = combat.en(x, y)
	if v != null and v.camp == 0:
		choisi = v
	elif choisi != null and choisi.hp > 0:
		if v != null and v in combat.cibles(choisi):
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
			if (t.position - p0).length() < 24.0: _tape(t.position)
		get_viewport().set_input_as_handled()
