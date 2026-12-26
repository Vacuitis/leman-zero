class_name Tac
extends RefCounted
# Règles du combat au tour par tour contre le gardien d'un lieu (sans affichage, pour pouvoir le simuler).
# Camp 0 = l'attaquant (commando et son escorte), camp 1 = le gardien et ses sentinelles.

const W := 9
const H := 6
# Force du gardien selon la taille du groupe, réglée par simulation (outils/essai_tac.gd) pour qu'un jeu moyen gagne une fois sur deux.
const FORCES := [1.02, 1.02, 0.93, 0.87, 0.87, 0.87, 0.87, 0.87]
const CAISSE := 1          # caisse : abrite à moitié des tirs l'unité qui s'y colle
const BARIL := 2           # baril : explose quand on tire dessus, blesse tout ce qui le touche
const SOUFFLE := 0.3       # part des points de vie maximum perdue dans une explosion

var mur := PackedByteArray()
var us: Array = []
var tour := 0             # camp qui joue
var n_tour := 1
var alea := RandomNumberGenerator.new()
var second_souffle := true

static func fiche(camp: int, t: String, nom: String, hp: float, mhp: float, pm: int, po: int, dmg: float, id := 0) -> Dictionary:
	return {"id": id, "camp": camp, "t": t, "n": nom, "x": 0, "y": 0, "hp": hp, "mhp": mhp, "pm": pm, "po": po, "dmg": dmg, "bouge": false, "agi": false, "chef": false}

# Construit le combat à partir des unités de la partie (dictionnaires de Sim).
static func depuis(ents: Array, graine: int, force := -1.0) -> Tac:
	var c := Tac.new()
	if force < 0: force = FORCES[clampi(ents.size(), 1, 7)]
	c.alea.seed = graine
	c.mur.resize(W * H)
	var sh := 0.0
	var sd := 0.0
	var k := 0
	for e in ents:
		var d: Dictionary = Sim.T[e.t]
		var dmg: float = maxf(8.0, d.dmg / maxf(0.25, d.cd) * 2.2)
		if e.t == "explo": dmg *= 1.5
		var u := fiche(0, e.t, d.n, e.hp, e.mhp, clampi(roundi(d.sp * 1.1), 2, 5), 1 if d.range <= 1.5 else clampi(roundi(d.range * 0.6), 2, 4), dmg, e.id)
		u.chef = e.t == "explo"
		u.x = k / H
		u.y = [2, 3, 1, 4, 0, 5][k % H]
		c.us.append(u)
		sh += e.hp
		sd += dmg
		k += 1
	# Le gardien : sa force suit celle du groupe qui l'attaque.
	var n_sent := clampi(ents.size() - 1, 1, 2)
	var hg := sh * force
	var dg := sd * force
	var chef := fiche(1, "gardien", "Gardien", hg * 0.55, hg * 0.55, 3, 1, dg * 0.5)
	chef.chef = true
	chef.x = W - 1
	chef.y = 2
	c.us.append(chef)
	for i in n_sent:
		var s := fiche(1, "sentinelle", "Sentinelle", hg * 0.45 / n_sent, hg * 0.45 / n_sent, 3, 3, dg * 0.5 / n_sent)
		s.x = W - 1 - (i / 3)
		s.y = [4, 1, 5, 0][i]
		c.us.append(s)
	# quelques obstacles au milieu du terrain
	var pose := 0
	var essais := 0
	while pose < 8 and essais < 80:
		essais += 1
		var x := 2 + c.alea.randi() % (W - 4)
		var y := c.alea.randi() % H
		if c.mur[y * W + x] == 0 and c.en(x, y) == null:
			c.mur[y * W + x] = BARIL if pose % 2 == 1 else CAISSE
			pose += 1
	return c

func en(x: int, y: int):
	for u in us:
		if u.hp > 0 and u.x == x and u.y == y: return u
	return null

func libre(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H and mur[y * W + x] == 0 and en(x, y) == null

# Cases que l'unité peut atteindre ce tour : case -> distance.
func atteignables(u: Dictionary) -> Dictionary:
	var r := {Vector2i(u.x, u.y): 0}
	if u.bouge: return r
	var file: Array = [Vector2i(u.x, u.y)]
	while not file.is_empty():
		var p: Vector2i = file.pop_front()
		var d: int = r[p]
		if d >= u.pm: continue
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + v
			if r.has(q) or not libre(q.x, q.y): continue
			r[q] = d + 1
			file.append(q)
	return r

func portee(u: Dictionary, x: int, y: int, v: Dictionary) -> bool:
	var dx := absi(v.x - x)
	var dy := absi(v.y - y)
	if u.po == 1: return maxi(dx, dy) == 1
	return dx + dy <= u.po

func cibles(u: Dictionary, x := -1, y := -1) -> Array:
	if x < 0:
		x = u.x
		y = u.y
	var r: Array = []
	if u.agi: return r
	for v in us:
		if v.hp > 0 and v.camp != u.camp and portee(u, x, y, v): r.append(v)
	return r

func couvert(v: Dictionary) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var x: int = v.x + d.x
		var y: int = v.y + d.y
		if x >= 0 and y >= 0 and x < W and y < H and mur[y * W + x] == CAISSE: return true
	return false

func bouge(u: Dictionary, x: int, y: int) -> void:
	u.x = x
	u.y = y
	u.bouge = true

# Renvoie les dégâts infligés.
func frappe(u: Dictionary, v: Dictionary) -> float:
	var d: float = u.dmg * alea.randf_range(0.85, 1.15)
	if u.po > 1 and couvert(v): d *= 0.5
	v.hp = maxf(0.0, v.hp - d)
	u.agi = true
	u.bouge = true
	return d

# Barils que l'unité peut faire sauter depuis la case (x, y).
func barils(u: Dictionary, x := -1, y := -1) -> Array:
	if x < 0:
		x = u.x
		y = u.y
	var r: Array = []
	if u.agi: return r
	for by in H:
		for bx in W:
			if mur[by * W + bx] != BARIL: continue
			var dx := absi(bx - x)
			var dy := absi(by - y)
			if (maxi(dx, dy) == 1) if u.po == 1 else (dx + dy <= u.po): r.append(Vector2i(bx, by))
	return r

# Unités que toucherait l'explosion du baril (les huit cases autour).
func souffle(b: Vector2i) -> Array:
	var r: Array = []
	for v in us:
		if v.hp > 0 and maxi(absi(v.x - b.x), absi(v.y - b.y)) <= 1: r.append(v)
	return r

# Fait sauter un baril (et ses voisins en chaîne). Renvoie [[unité, dégâts], ...] et remplit `cases` avec les barils détruits.
func explose(u, b: Vector2i, cases: Array) -> Array:
	var r: Array = []
	if u != null:
		u.agi = true
		u.bouge = true
	var file: Array = [b]
	while not file.is_empty():
		var q: Vector2i = file.pop_front()
		if mur[q.y * W + q.x] != BARIL: continue
		mur[q.y * W + q.x] = 0
		cases.append(q)
		for v in souffle(q):
			var d: float = v.mhp * SOUFFLE
			v.hp = maxf(0.0, v.hp - d)
			r.append([v, d])
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var x: int = q.x + dx
				var y: int = q.y + dy
				if x >= 0 and y >= 0 and x < W and y < H and mur[y * W + x] == BARIL: file.append(Vector2i(x, y))
	return r

func reste(camp: int) -> int:
	var c := 0
	for u in us:
		if u.hp > 0 and u.camp == camp: c += 1
	return c

func vainqueur() -> int:
	if reste(0) == 0: return 1
	if reste(1) == 0: return 0
	return -1

func fin_tour() -> void:
	tour = 1 - tour
	if tour == 0: n_tour += 1
	for u in us:
		u.bouge = false
		u.agi = false

# Un coup de l'ordinateur pour une unité : {u, x, y, cible} (cible peut être null).
func coup_ia(u: Dictionary) -> Dictionary:
	var at := atteignables(u)
	var best := {"u": u, "x": u.x, "y": u.y, "cible": null}
	var note := -1e9
	for p in at:
		var cs := cibles(u, p.x, p.y)
		var proche := 99
		var danger := 0
		for v in us:
			if v.hp > 0 and v.camp != u.camp:
				var dd := absi(v.x - p.x) + absi(v.y - p.y)
				proche = mini(proche, dd)
				if dd <= 2: danger += 1
		for b in barils(u, p.x, p.y):
			if maxi(absi(b.x - p.x), absi(b.y - p.y)) <= 1: continue
			var gain := 0.0
			for v in souffle(b):
				if v == u: continue
				gain += (1.0 if v.camp != u.camp else -1.6) * (2.0 if v.hp <= v.mhp * SOUFFLE else 1.0)
			var nb: float = gain * 22.0 + alea.randf() * 2.0
			if gain > 0.5 and nb > note:
				note = nb
				best = {"u": u, "x": p.x, "y": p.y, "cible": null, "baril": b}
		if cs.is_empty():
			var n: float = -proche * 1.0 - at[p] * 0.01
			if n - 100 > note:
				note = n - 100
				best = {"u": u, "x": p.x, "y": p.y, "cible": null}
		else:
			for v in cs:
				var n: float = (60.0 if v.hp <= u.dmg else 0.0) + 30.0 * u.dmg / v.mhp + (8.0 if v.chef else 0.0) - (danger * 3.0 if u.po > 1 else 0.0) + alea.randf() * 2.0
				if n > note:
					note = n
					best = {"u": u, "x": p.x, "y": p.y, "cible": v}
	return best

# Joue une partie entière ordinateur contre ordinateur : renvoie le camp vainqueur.
func auto() -> int:
	while vainqueur() == -1 and n_tour < 60:
		for u in us.duplicate():
			if u.hp <= 0 or u.camp != tour: continue
			var c := coup_ia(u)
			bouge(u, c.x, c.y)
			if c.has("baril"): explose(u, c.baril, [])
			elif c.cible != null: frappe(u, c.cible)
			if vainqueur() != -1: break
		fin_tour()
	var v := vainqueur()
	return v if v != -1 else 1
