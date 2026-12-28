class_name Sim
extends RefCounted
# Léman Zéro : règles du jeu, sans affichage. Portage de la version web (sim.js), simplifié à cinq bâtiments.
# Le Noyau porte l'énergie, les améliorations et les niveaux ; plus de Réacteur ni de Labo.

const DT := 1.0 / 20.0
const RES := 100
const CAP := 50
const BIG := 0.5
const ULT := {"r": 6.0, "delay": 9.0, "dur": 3.0, "dmg": 2600.0}
const SIZE := {2: 72, 3: 90, 4: 104}
const BUILD := ["raffinerie", "caserne", "usine", "tourelle", "noyau"]

static var T := {
	"noyau": {"b": 1, "n": "Noyau", "size": 3, "hp": 2400, "cost": 2000, "time": 60, "sight": 9, "arm": "bld", "d": "Cœur de la base. Produit drones et Explorateur, porte les améliorations et les niveaux."},
	"raffinerie": {"b": 1, "n": "Raffinerie", "size": 3, "hp": 1000, "cost": 700, "time": 18, "sight": 6, "arm": "bld", "d": "Reçoit le lumen, livrée avec un drone. Se pose aussi loin de la base, en terrain exploré."},
	"caserne": {"b": 1, "n": "Caserne", "size": 2, "hp": 800, "cost": 400, "time": 14, "sight": 6, "arm": "bld", "d": "Produit et soigne l'infanterie."},
	"usine": {"b": 1, "n": "Usine", "size": 3, "hp": 1100, "cost": 800, "time": 22, "sight": 6, "arm": "bld", "req": "raffinerie", "d": "Produit et répare motos, chars et drones de combat."},
	"tourelle": {"b": 1, "n": "Tourelle", "size": 1, "hp": 520, "cost": 350, "time": 10, "sight": 8, "arm": "bld", "req": "caserne", "w": "las", "dmg": 26, "cd": 0.9, "range": 6.5, "air": 1, "d": "Laser défensif, efficace contre tout, y compris les volants."},

	"drone": {"n": "Drone récolteur", "at": "noyau", "hp": 320, "sp": 2.3, "cost": 400, "time": 12, "sight": 5, "arm": "veh", "r": 0.42, "cls": "g", "d": "Récolte le lumen tout seul. À protéger."},
	"explo": {"n": "Commando", "at": "noyau", "uniq": 1, "hp": 650, "sp": 3.7, "cost": 350, "time": 14, "sight": 12, "arm": "inf", "r": 0.3, "cls": "h", "w": "pist", "dmg": 9, "cd": 0.3, "range": 5.2, "air": 1, "run": 1, "regen": 0.04, "d": "Commando unique. Rapide, résistant, voit loin, se soigne seul. Sabote un seul bâtiment ennemi par partie. Revient à la base 45 s après sa mort."},
	"chaineur": {"n": "Enchaîné", "at": "caserne", "hp": 105, "sp": 2.7, "cost": 80, "time": 5, "sight": 7, "arm": "inf", "r": 0.24, "cls": "g", "w": "chain", "dmg": 13, "cd": 0.6, "range": 1.0, "d": "Motard à crête qui fouette à la chaîne électrifiée. Rapide, redoutable au contact."},
	"acolyte": {"n": "Acolyte", "at": "caserne", "hp": 60, "sp": 1.9, "cost": 100, "time": 5, "sight": 8, "arm": "inf", "r": 0.24, "cls": "g", "w": "bolt", "dmg": 11, "cd": 0.7, "range": 5.6, "air": 1, "d": "Mage masqué aux yeux bleus. Tire des éclairs de loin, fragile au contact."},
	"cogneur": {"n": "Cogneur", "at": "caserne", "hp": 170, "sp": 1.9, "cost": 100, "time": 6, "sight": 7, "arm": "inf", "r": 0.28, "cls": "g", "w": "bat", "dmg": 21, "cd": 0.9, "range": 1.0, "d": "Colosse tatoué de métal, armé d'une batte. Encaisse beaucoup."},
	"kobun": {"n": "Kobun", "at": "caserne", "hp": 75, "sp": 2.3, "cost": 80, "time": 5, "sight": 7, "arm": "inf", "r": 0.24, "cls": "g", "w": "pist", "dmg": 6, "cd": 0.28, "range": 4.3, "air": 1, "d": "Homme de main tatoué, un pistolet dans chaque main."},
	"percerail": {"n": "Percerail", "at": "caserne", "hp": 58, "sp": 1.8, "cost": 140, "time": 8, "sight": 7, "arm": "inf", "r": 0.24, "cls": "g", "w": "rail", "dmg": 28, "cd": 1.8, "range": 6, "air": 1, "d": "Robot bipède au canon électromagnétique. Tueur de chars, fragile."},
	"dynamo": {"n": "Dynamo", "at": "caserne", "hp": 130, "sp": 2.2, "cost": 280, "time": 13, "sight": 8, "arm": "inf", "r": 0.28, "cls": "g", "w": "volt", "dmg": 20, "cd": 1.1, "range": 3.4, "air": 1, "jump": 2, "req": "lv2", "d": "Son fouet lance un arc qui rebondit sur trois cibles."},
	"pirate": {"n": "Hiérophante", "at": "caserne", "hp": 70, "sp": 2.0, "cost": 300, "time": 14, "sight": 8, "arm": "inf", "r": 0.26, "cls": "g", "w": "hack", "dmg": 0, "cd": 10, "range": 5.5, "air": 1, "req": "lv2", "d": "Prend le contrôle d'un véhicule ou volant ennemi en 4 secondes."},
	"colosse": {"n": "Colosse", "pp": 2, "at": "caserne", "hp": 460, "sp": 1.6, "cost": 320, "time": 15, "sight": 7, "arm": "inf", "r": 0.4, "cls": "g", "w": "ham", "dmg": 58, "cd": 1.4, "range": 1.1, "aoe": 1.1, "req": "lv2", "d": "Géant à la masse d'acier. Chaque coup frappe tout ce qui l'entoure. Occupe 2 places."},
	"lame": {"n": "Lame fantôme", "at": "caserne", "hp": 100, "sp": 3.3, "cost": 260, "time": 12, "sight": 8, "arm": "inf", "r": 0.24, "cls": "g", "w": "kat", "dmg": 36, "cd": 0.6, "range": 1.0, "req": "lv2", "d": "Assassin au katana, le plus rapide à pied."},
	"moto": {"n": "Moto Ion", "pp": 2, "at": "usine", "hp": 140, "sp": 4.4, "cost": 190, "time": 9, "sight": 9, "arm": "veh", "r": 0.36, "cls": "h", "w": "arc", "dmg": 11, "cd": 0.5, "range": 3.8, "air": 1, "run": 1, "d": "Très rapide, traverse l'eau, tire en roulant. Occupe 2 places."},
	"char": {"n": "Mastodonte", "pp": 3, "at": "usine", "hp": 500, "sp": 1.6, "cost": 480, "time": 16, "sight": 7, "arm": "veh", "r": 0.55, "cls": "g", "w": "can", "dmg": 42, "cd": 1.6, "range": 5, "tur": 1, "run": 1, "d": "Char lourd. Encaisse et perce, mais ne vise pas les volants. Occupe 3 places."},
	"flammeuse": {"n": "Cracheuse", "pp": 2, "at": "usine", "hp": 175, "sp": 4.2, "cost": 200, "time": 10, "sight": 8, "arm": "veh", "r": 0.36, "cls": "h", "w": "flam", "dmg": 13, "cd": 0.4, "range": 2.6, "aoe": 1.1, "run": 1, "d": "Moto qui crache des flammes. Occupe 2 places."},
	"frelon": {"n": "Frelon", "pp": 2, "at": "usine", "hp": 170, "sp": 3.2, "cost": 380, "time": 15, "sight": 9, "arm": "air", "r": 0.45, "cls": "a", "w": "mis", "dmg": 24, "cd": 1.3, "range": 4.2, "air": 1, "run": 1, "d": "Drone de combat volant. Occupe 2 places."},
	"mortier": {"n": "Mortier plasma", "pp": 3, "at": "usine", "hp": 180, "sp": 1.4, "cost": 450, "time": 18, "sight": 7, "arm": "veh", "r": 0.5, "cls": "g", "w": "pla", "dmg": 62, "cd": 4, "range": 9.5, "min": 2.5, "splash": 1.7, "req": "lv2", "d": "Artillerie de siège à très longue portée. Occupe 3 places."},
}
const DEFAUTS := {"b": 0, "size": 0, "w": "", "dmg": 0, "cd": 0.0, "range": 0.0, "air": 0, "run": 0, "regen": 0.0, "uniq": 0, "pp": 1, "aoe": 0.0, "jump": 0, "min": 0.0, "splash": 0.0, "tur": 0, "req": "", "at": "", "r": 0.0, "cls": "", "sp": 0.0}
static var RESEARCH := {
	"blindage": {"n": "Nanoblindage", "cost": 700, "time": 40, "d": "Vos unités subissent 20 % de dégâts en moins."},
	"surtension": {"n": "Surtension", "cost": 700, "time": 40, "d": "Vos unités infligent 20 % de dégâts en plus."},
	"soutes": {"n": "Soutes élargies", "cost": 500, "time": 30, "d": "Les drones rapportent 30 % de lumen en plus."},
}
static var CORE := {
	"noyau2": {"n": "Noyau niveau 2", "cost": 1200, "time": 60, "req": "usine", "d": "Débloque les unités d'élite, les améliorations et l'impulsion IEM."},
	"noyau3": {"n": "Noyau niveau 3", "cost": 2500, "time": 90, "req": "", "d": "Stade final : débloque l'ultime, utilisable une seule fois."},
}
const MULT := {
	"kin": {"inf": 1, "veh": 0.45, "bld": 0.35, "air": 1.0},
	"rail": {"inf": 0.5, "veh": 1.5, "bld": 0.7, "air": 1.1},
	"arc": {"inf": 1.1, "veh": 0.6, "bld": 0.35, "air": 0.7},
	"can": {"inf": 0.8, "veh": 1, "bld": 1, "air": 0},
	"mis": {"inf": 0.8, "veh": 1.1, "bld": 0.7, "air": 0.9},
	"pla": {"inf": 1.2, "veh": 0.8, "bld": 1.8, "air": 0},
	"las": {"inf": 1, "veh": 1, "bld": 1, "air": 1.2},
	"chain": {"inf": 1.2, "veh": 0.7, "bld": 0.4, "air": 0},
	"bat": {"inf": 1, "veh": 1.1, "bld": 1.1, "air": 0},
	"bolt": {"inf": 1, "veh": 0.6, "bld": 0.4, "air": 1.1},
	"pist": {"inf": 1, "veh": 0.45, "bld": 0.3, "air": 1},
	"flam": {"inf": 1.4, "veh": 0.5, "bld": 1.2, "air": 0},
	"kat": {"inf": 1.4, "veh": 0.6, "bld": 0.4, "air": 0},
	"volt": {"inf": 1, "veh": 1.1, "bld": 0.5, "air": 1},
	"ham": {"inf": 1, "veh": 1.3, "bld": 1.5, "air": 0},
	"hack": {"inf": 0, "veh": 1, "bld": 0, "air": 1},
}
static var FACTIONS := {
	"crazy": {"n": "The Crazy", "sp": 1.07, "hp": 1.0, "mk": 1.0, "eco": 1.0, "bonus": "Unités 7 % plus rapides", "troops": ["chaineur", "percerail", "dynamo"], "moto": "flammeuse",
		"ult": {"n": "Tempête de feu", "dmg": 2100.0, "burn": 8.0, "stun": 0.0, "bld": 1.0, "unit": 1.0, "core": 0.4}},
	"priest": {"n": "The Priests", "sp": 1.0, "hp": 1.05, "mk": 1.15, "eco": 1.0, "bonus": "Production 15 % plus rapide, unités 5 % plus résistantes", "troops": ["acolyte", "percerail", "pirate"], "moto": "moto",
		"ult": {"n": "Jugement", "dmg": 2300.0, "burn": 0.0, "stun": 12.0, "bld": 1.0, "unit": 1.0, "core": 0.4}},
	"tough": {"n": "The Tough", "sp": 1.0, "hp": 1.1, "mk": 1.0, "eco": 1.0, "bonus": "Unités 10 % plus résistantes", "troops": ["cogneur", "percerail", "colosse"], "moto": "moto",
		"ult": {"n": "Marteau", "dmg": 2600.0, "burn": 0.0, "stun": 0.0, "bld": 1.25, "unit": 0.7, "core": 0.65}},
	"yakuza": {"n": "The Yakuzas", "sp": 1.0, "hp": 1.0, "mk": 1.0, "eco": 1.08, "bonus": "Récolte de lumen +8 %", "troops": ["kobun", "percerail", "lame"], "moto": "moto",
		"ult": {"n": "Pluie de lames", "dmg": 2600.0, "burn": 0.0, "stun": 0.0, "bld": 0.8, "unit": 1.7, "core": 0.4}},
}
const LEVELS := {
	"facile": {"n": "Facile", "inc": 0.75, "think": 2.0, "first": 360.0, "base": 450.0, "grow": 220.0, "drones": 3, "tur": 2, "core": 780.0},
	"normal": {"n": "Normal", "inc": 1.0, "think": 1.0, "first": 270.0, "base": 900.0, "grow": 420.0, "drones": 6, "tur": 5, "core": 400.0},
	"difficile": {"n": "Difficile", "inc": 1.3, "think": 0.6, "first": 200.0, "base": 1100.0, "grow": 600.0, "drones": 8, "tur": 7, "core": 320.0},
}
static var _pret := false

static func prepare() -> void:
	if _pret: return
	_pret = true
	for k in T:
		var d: Dictionary = T[k]
		d["k"] = k
		for q in DEFAUTS:
			if not d.has(q): d[q] = DEFAUTS[q]
		if d.b: d.hp = roundi(d.hp * 1.45)
	for k in FACTIONS:
		FACTIONS[k]["veh"] = ["drone", FACTIONS[k].moto, "char", "frelon", "mortier"]

static func allowed(f: String, t: String) -> bool:
	return T[t].b == 1 or t == "explo" or t in FACTIONS[f].troops or t in FACTIONS[f].veh

# ---------- évolution des bâtiments et des unités (3 niveaux) ----------
# Un type de bâtiment évolue pour tout le camp ; les unités qu'il produit suivent son niveau.
const EVOL := {2: {"c": 1.0, "t": 30.0}, 3: {"c": 1.75, "t": 50.0}}
const EVOL_PV_U := 0.2     # points de vie des unités par niveau
const EVOL_DG_U := 0.15    # dégâts des unités par niveau
const EVOL_PV_B := 0.25    # points de vie des bâtiments par niveau
const EVOL_DG_B := 0.25    # dégâts de la tourelle par niveau
const EVOL_REV := 0.15     # revenu de la raffinerie par niveau

static func evol_cout(tt: String, n: int) -> int:
	return roundi(T[tt].cost * EVOL[n].c / 10.0) * 10

func niveau_type(s: int, tt: String) -> int:
	if tt == "noyau": return lv[s]
	return niv[s].get(tt, 1)

func niveau(e: Dictionary) -> int:
	if e.s < 0 or e.s >= niv.size() or not T.has(e.t): return 1
	if e.isb: return niveau_type(e.s, e.t)
	var at: String = T[e.t].get("at", "")
	return niveau_type(e.s, at) if at != "" else 1

func _evol_en_cours(s: int, tt: String) -> bool:
	for e in ents:
		if e.s == s and e.isb:
			for q in e.q:
				if q.t == "evol" and q.b == tt: return true
	return false

func evol_pourquoi(s: int, tt: String) -> String:
	if not niv[s].has(tt): return "Ne peut pas évoluer"
	var n: int = niv[s][tt] + 1
	if n > 3: return "Niveau maximal"
	if not has(s, tt): return "Requiert " + T[tt].n
	if n == 3 and lv[s] < 2: return "Requiert Noyau niveau 2"
	if _evol_en_cours(s, tt): return "En cours"
	if money[s] < evol_cout(tt, n): return "Lumen insuffisant"
	return ""

func evolue(s: int, tt: String, id := 0) -> String:
	var w := evol_pourquoi(s, tt)
	if w != "": return w
	var b = map.get(id) if id != 0 else null
	if b != null and (b.s != s or b.t != tt or b.prog < 1): b = null
	if b == null:
		for e in ents:
			if e.s == s and e.t == tt and e.prog >= 1 and (b == null or e.q.size() < b.q.size()): b = e
	if b == null: return "Requiert " + T[tt].n
	var n: int = niv[s][tt] + 1
	var c := evol_cout(tt, n)
	money[s] -= c
	b.q.append({"t": "evol", "b": tt, "c": c, "l": float(EVOL[n].t), "m": float(EVOL[n].t)})
	return ""

# Applique un niveau gagné : points de vie des bâtiments du type et des unités qu'il produit.
func _evol_applique(s: int, tt: String, n: int) -> void:
	var ru := (1.0 + EVOL_PV_U * (n - 1)) / (1.0 + EVOL_PV_U * (n - 2))
	for e in ents:
		if e.s != s or e.hp <= 0: continue
		if e.isb:
			if e.t == tt and tt != "noyau":
				var plus: float = T[tt].hp * EVOL_PV_B
				e.mhp += plus
				e.hp += plus
		elif T.has(e.t) and T[e.t].get("at", "") == tt:
			e.mhp *= ru
			e.hp *= ru

static func def(t: String) -> Dictionary:
	if T.has(t): return T[t]
	if RESEARCH.has(t): return RESEARCH[t]
	return CORE[t]

# ---------- état ----------
var n := 2
var N := 72
var t := 0.0
var tick := 0
var nid := 1
var ents: Array = []
var proj: Array = []
var over = null
var dead: Array = []
var fac: Array = []
var lvl := "normal"
var auto: Array = []
var money: Array = []
var inc: Array = []
var up: Array = []
var emp: Array = []
var lv: Array = []
var niv: Array = []      # par camp : niveau (1 à 3) de chaque type de bâtiment évolutif
var ult: Array = []
var strikes: Array = []
var st: Array = []
var ai: Array = []
var res: Array = []
var tide_at := 0.0
var sd := 0.0
var ech := 1.0                       # taille de carte choisie : 1 normale, 1.3 grande, 1.6 immense
var gu = null
var start: Array = []
var fields: Array = []
var props: Array = []
var ter := PackedByteArray()
var cr := PackedFloat32Array()
var crm := PackedFloat32Array()
var occ := PackedInt32Array()
var vis: Array = []
var expl: Array = []
var map := {}
var ev: Array = []
var crl := PackedInt32Array()
var cells: Array = []
var cw := 0
var rng := RandomNumberGenerator.new()
var grille_g: AStarGrid2D
var grille_h: AStarGrid2D
var terrain_change := false
var pois: Array = []
# Avant-postes : positions fortes à prendre sur la carte (demande de Nico du 28.12). Pas d'écran à part :
# les unités armées proches l'entament, il riposte, et il passe au camp qui l'a fait tomber. Tenu, il
# rapporte du lumen, voit autour de lui et peut recevoir trois niveaux de défense.
var postes: Array = []
const POSTE_PV := 1500.0
const POSTE_PV_NEUTRE := 700.0
const POSTE_R := 5.0            # rayon d'assaut : il faut rester à portée pour l'entamer
const POSTE_TIR := 6.5          # portée de ses canons une fois tenu (4,5 quand il est neutre)
const POSTE_DPS := 24.0         # dégâts par seconde de ses canons, par cible
const POSTE_REV := 3.0          # lumen par seconde
const POSTE_PART := 0.6         # part des dégâts des unités qui porte sur l'avant-poste
const POSTE_DEF := [{"c": 400, "n": "Canons doublés", "d": "Deux cibles à la fois et tirs 60 % plus forts."}, {"c": 700, "n": "Blindage", "d": "Résistance portée de 1 500 à 2 600."}, {"c": 1100, "n": "Atelier de campagne", "d": "Soigne et répare tes unités proches, 6 points par seconde."}]
var duel = null
var sab_fait: Array = []
var perm: Array = []                 # ordres permanents par camp : {tour, troupe, engin, repare}
var resp: Array = []
var cap_t: Array = []
const CAPA := {"crazy": {"n": "Leurre", "d": 10.0}, "priest": {"n": "Invisible", "d": 8.0}, "tough": {"n": "Blindage", "d": 6.0}, "yakuza": {"n": "Sprint", "d": 6.0}}

func rnd() -> float:
	return rng.randf()

static func hyp(x: float, y: float) -> float:
	return sqrt(x * x + y * y)

# ---------- carte aléatoire ----------
func _bruit(cell: int) -> Callable:
	var g := int(ceil(float(N) / cell)) + 2
	var v := PackedFloat32Array()
	for i in g * g: v.append(rnd())
	return func(x: int, y: int) -> float:
		var fx := float(x) / cell
		var fy := float(y) / cell
		var ix := int(fx)
		var iy := int(fy)
		var u := fx - ix
		var w := fy - iy
		u = u * u * (3 - 2 * u)
		w = w * w * (3 - 2 * w)
		var a := v[iy * g + ix]
		var b := v[iy * g + ix + 1]
		var c := v[(iy + 1) * g + ix]
		var d := v[(iy + 1) * g + ix + 1]
		return a + (b - a) * u + (c - a) * w + (a - b - c + d) * u * w

func _img(x: int, y: int) -> Array:
	if n <= 2: return [Vector2i(x, y), Vector2i(N - 1 - x, N - 1 - y)]
	return [Vector2i(x, y), Vector2i(N - 1 - y, x), Vector2i(N - 1 - x, N - 1 - y), Vector2i(y, N - 1 - x)]

func _pose(x: int, y: int, v: int) -> void:
	if x >= 0 and y >= 0 and x < N and y < N:
		for p in _img(x, y): ter[p.y * N + p.x] = v

func _clear(cx: int, cy: int, r: int) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r: _pose(cx + x, cy + y, 0)

func _field(cx: int, cy: int, tiles: int, amt: float) -> void:
	_clear(cx, cy, 3)
	var c: Array = []
	for y in range(-3, 4):
		for x in range(-3, 4): c.append([x, y, hyp(x, y) + rnd() * 1.3])
	c.sort_custom(func(a, b): return a[2] < b[2])
	for i in tiles:
		var x: int = cx + c[i][0]
		var y: int = cy + c[i][1]
		if x < 1 or y < 1 or x >= N - 1 or y >= N - 1: continue
		for p in _img(x, y):
			var q: int = p.y * N + p.x
			ter[q] = 0
			cr[q] = amt
			crm[q] = amt
	for p in _img(cx, cy): fields.append({"x": p.x + 0.5, "y": p.y + 0.5})

func _reach(sx: int, sy: int) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(N * N)
	var pile := PackedInt32Array([sy * N + sx])
	seen[pile[0]] = 1
	while pile.size() > 0:
		var i := pile[pile.size() - 1]
		pile.remove_at(pile.size() - 1)
		var x := i % N
		var y := i / N
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var u: int = x + d.x
			var v: int = y + d.y
			if u >= 0 and v >= 0 and u < N and v < N:
				var j := v * N + u
				if seen[j] == 0 and ter[j] == 0:
					seen[j] = 1
					pile.append(j)
	return seen

func _carve(x0: int, y0: int, x1: int, y1: int) -> void:
	var L := hyp(x1 - x0, y1 - y0)
	if L < 0.5: return
	var nx := -(y1 - y0) / L
	var ny := (x1 - x0) / L
	var amp := (rnd() - 0.5) * 12
	for i in int(L * 2) + 1:
		var tt := i / (L * 2)
		var o := sin(tt * PI) * amp
		var x := int(clampf(x0 + (x1 - x0) * tt + nx * o, 2, N - 3))
		var y := int(clampf(y0 + (y1 - y0) * tt + ny * o, 2, N - 3))
		for a in range(-1, 2):
			for b in range(-1, 2): _pose(x + a, y + b, 0)
	props = props.filter(func(p): return ter[int(p.y) * N + int(p.x)] == 3)

func gen_map() -> void:
	ter.resize(N * N)
	cr.resize(N * N)
	crm.resize(N * N)
	var Q := 4 if n > 2 else 2
	var m := 9 + rnd() * 3
	var far := N - 1 - m
	var k := rnd()
	var fsx: float
	var fsy: float
	if k < 0.4:
		fsx = m; fsy = far
	elif k < 0.8:
		fsx = far; fsy = far
	elif k < 0.9:
		fsx = N * (0.35 + rnd() * 0.3); fsy = far
	else:
		fsx = m; fsy = N * (0.4 + rnd() * 0.2)
	var sx := int(fsx)
	var sy := int(fsy)
	start = []
	for p in _img(sx, sy): start.append({"x": p.x, "y": p.y})
	var n1 := _bruit(9)
	var n2 := _bruit(4)
	var n3 := _bruit(11)
	var n4 := _bruit(5)
	var rock := 0.60 + rnd() * 0.05
	var wat := 0.62 + rnd() * 0.06
	for y in N:
		for x in N:
			var r: float = n1.call(x, y) * 0.7 + n2.call(x, y) * 0.3
			var w: float = n3.call(x, y) * 0.75 + n4.call(x, y) * 0.25
			_pose(x, y, 1 if r > rock else (2 if w > wat else 0))
	props = []
	var i := 0
	var tries := 0
	while i < 3 and tries < 80:
		tries += 1
		var x := 6 + int(rnd() * (N - 12))
		var y := 6 + int(rnd() * (N - 12))
		var h := rnd() < 0.5
		var pres := false
		for q in start:
			if hyp(x - q.x, y - q.y) < 14: pres = true
		if pres or hyp(x - N / 2.0, y - N / 2.0) < 7: continue
		for a in range(-2, 3):
			for b in range(-1, 2): _pose(x + (a if h else b), y + (b if h else a), 3 if b == 0 else 0)
		var an := (0.0 if h else PI / 2) + (PI if rnd() < 0.5 else 0.0)
		var im := _img(x, y)
		for j in im.size(): props.append({"k": "bateau", "x": im[j].x + 0.5, "y": im[j].y + 0.5, "a": an + j * TAU / Q})
		i += 1
	_clear(sx, sy, 8)
	fields = []
	var toC := atan2(N / 2.0 - sy, N / 2.0 - sx)
	var side := 1.0 if rnd() < 0.5 else -1.0
	_field(roundi(sx + cos(toC + side * 1.0) * 7.5), roundi(sy + sin(toC + side * 1.0) * 7.5), 14, 600)
	var extra := roundi(N / (18.0 if Q == 2 else 30.0))
	var placed := 0
	var tr := 0
	while tr < 400 and placed < extra:
		tr += 1
		var x := 5 + int(rnd() * (N - 10))
		var y := 5 + int(rnd() * (N - 10))
		var bad := hyp(x - N / 2.0, y - N / 2.0) < 6.5
		for f in fields:
			if hyp(f.x - x, f.y - y) < 12: bad = true
		for q in start:
			if hyp(q.x - x, q.y - y) < 14: bad = true
		for p in props:
			if hyp(p.x - x, p.y - y) < 6: bad = true
		if bad: continue
		_field(x, y, 9 + int(rnd() * 4), 700)
		placed += 1
	var cibles: Array = fields.duplicate()
	for j in range(1, start.size()): cibles.append(start[j])
	for g in cibles:
		var s := _reach(sx, sy)
		if s[int(g.y) * N + int(g.x)] == 0: _carve(sx, sy, int(g.x), int(g.y))
	for j in range(1, mini(3, start.size())): _carve(sx, sy, start[j].x, start[j].y)
	for j in N * N:
		if cr[j] > 0 and ter[j] != 0:
			cr[j] = 0
			crm[j] = 0
	for j in N * N:
		if ter[j] == 3:
			var seul := true
			for p in props:
				if hyp(p.x - (j % N) - 0.5, p.y - (j / N) - 0.5) < 3: seul = false
			if seul: ter[j] = 0
	# lieux gardés : une grotte, un hangar... à prendre avec le commando
	pois = []
	var np := (2 if n == 2 else 3) + (1 if ech > 1.15 else 0) + (1 if ech > 1.45 else 0)
	var te := 0
	while pois.size() < np and te < 600:
		te += 1
		var x := 6 + int(rnd() * (N - 12))
		var y := 6 + int(rnd() * (N - 12))
		var bad := false
		for a in range(-1, 2):
			for b in range(-1, 2):
				var j := (y + b) * N + x + a
				if ter[j] != 0 or crm[j] > 0: bad = true
		for q in start:
			if hyp(q.x - x, q.y - y) < 18: bad = true
		for f in fields:
			if hyp(f.x - x, f.y - y) < 6: bad = true
		for q in pois:
			if hyp(q.x - x, q.y - y) < 14: bad = true
		if bad: continue
		pois.append({"x": x + 0.5, "y": y + 0.5, "k": "grotte" if pois.size() % 2 == 0 else "hangar", "etat": 0, "s": -1, "prime": 1 if rnd() < 0.5 else 0})
	# avant-postes : loin des bases, et en duel à peu près à égale distance des deux camps
	postes = []
	var npo := 2 + (1 if n > 2 else 0) + (1 if ech > 1.9 else 0)
	if OS.get_environment("LZ_SANS_POSTES") != "": npo = 0      # essai : comparer l'équilibre avec et sans avant-postes
	te = 0
	while postes.size() < npo and te < 900:
		te += 1
		var x := 7 + int(rnd() * (N - 14))
		var y := 7 + int(rnd() * (N - 14))
		var bad := false
		for a in range(-2, 3):
			for b in range(-2, 3):
				var j := (y + b) * N + x + a
				if ter[j] != 0 or crm[j] > 0: bad = true
		var dmin := 1e9
		var dmax := 0.0
		for q in start:
			var dq := hyp(q.x - x, q.y - y)
			dmin = minf(dmin, dq)
			dmax = maxf(dmax, dq)
		if dmin < 22 or (te < 600 and dmax - dmin > 0.3 * dmax): bad = true
		for f in fields:
			if hyp(f.x - x, f.y - y) < 8: bad = true
		for q in pois:
			if hyp(q.x - x, q.y - y) < 10: bad = true
		for q in postes:
			if hyp(q.x - x, q.y - y) < 18: bad = true
		if bad: continue
		postes.append({"x": x + 0.5, "y": y + 0.5, "s": -1, "hp": POSTE_PV_NEUTRE, "lv": 0, "lt": -99.0})
	var k0 := int(rnd() * Q)
	var s2: Array = []
	var f2: Array = []
	for j in Q:
		s2.append(start[(j + k0) % Q])
		f2.append(fields[(j + k0) % Q])
	for j in range(Q, fields.size()): f2.append(fields[j])
	start = s2
	fields = f2

# ---------- sauvegarde ----------
const A_GARDER := ["n", "N", "t", "tick", "nid", "ents", "proj", "over", "dead", "fac", "lvl", "auto", "money", "inc", "up", "emp", "lv", "ult", "strikes", "st", "ai", "res", "tide_at", "sd", "gu", "start", "fields", "props", "ter", "cr", "crm", "occ", "vis", "expl", "crl", "sab_fait", "resp", "cap_t", "graine", "pois", "duel", "ech", "perm", "niv", "postes"]
var graine := 1

# Tout l'état de la partie, en un bloc d'octets à écrire dans un fichier.
func sauve() -> PackedByteArray:
	var d := {"rng": rng.state, "version": 2}
	for k in A_GARDER: d[k] = get(k)
	return var_to_bytes(d)

static func charge(octets: PackedByteArray) -> Sim:
	prepare()
	var d = bytes_to_var(octets)
	if not (d is Dictionary) or d.get("version", 0) != 2: return null
	var S := Sim.new()
	for k in A_GARDER:
		if d.has(k): S.set(k, d[k])
	S.rng.seed = S.graine
	S.rng.state = d.rng
	S.map = {}
	for e in S.ents: S.map[e.id] = e
	while S.niv.size() < S.n: S.niv.append({"caserne": 1, "usine": 1, "raffinerie": 1, "tourelle": 1})
	S.ev = []
	S.cw = int(ceil(S.N / 4.0))
	S.cells = []
	for i in S.cw * S.cw: S.cells.append([])
	S.grille_g = S._grille()
	S.grille_h = S._grille()
	S._maj_grilles()
	return S

# ---------- partie ----------
static func create(o: Dictionary) -> Sim:
	prepare()
	var S := Sim.new()
	S.n = o.get("n", 2)
	S.graine = o.get("seed", 1)
	S.rng.seed = S.graine
	S.ech = o.get("ech", 1.0)
	S.N = o.get("N", int(round(SIZE[S.n] * S.ech / 2.0)) * 2)
	S.lvl = o.get("lvl", "normal")
	S.fac = o.get("fac", FACTIONS.keys().slice(0, S.n))
	for s in S.n:
		S.dead.append(0.0)
		S.money.append(1300.0)
		S.inc.append(1.0)
		S.up.append({})
		S.emp.append(0.0)
		S.lv.append(1)
		S.niv.append({"caserne": 1, "usine": 1, "raffinerie": 1, "tourelle": 1})
		S.ult.append(0.0)
		S.st.append({"kill": 0, "lost": 0, "lum": 0.0, "made": 0, "razed": 0})
		S.ai.append(null)
		S.sab_fait.append(0)
		S.perm.append({"tour": 0, "troupe": false, "engin": false, "repare": false})
		S.resp.append(0.0)
		S.cap_t.append(20.0)
		S.res.append(int((130 if S.n == 2 else RES + (S.n - 2) * 50) * S.ech * S.ech))
	S.auto = o.get("auto", [])
	if S.auto.is_empty():
		for s in S.n: S.auto.append(S.lvl if s > 0 else "")
	S.gen_map()
	S.init()
	S.tide_at = round((400.0 if S.n > 2 else 230.0) + S.rnd() * 80)
	for s in S.n:
		var l: String = S.auto[s]
		if l != "":
			S.ai[s] = {"l": l, "next": s * 0.13, "wave": 0, "seen": {}, "seenB": {}, "gv": 0.0, "razed": {}, "foe": -1, "raid": 0.0}
			S.inc[s] = LEVELS[l].inc
		S.inc[s] *= FACTIONS[S.fac[s]].eco
	for s in S.n:
		var p = S.start[s]
		var b = S.add_building(s, "noyau", p.x - 1, p.y - 1, true)
		var f = S.fields[s]
		var a := atan2(f.y - b.y, f.x - b.x)
		for i in 2:
			var u = S.spawn(s, "drone", b.x + cos(a) * 2.6 + i * 0.6, b.y + sin(a) * 2.6)
			u.o = S._o("harvest")
		S.spawn(s, "explo", b.x - cos(a) * 3.6, b.y - sin(a) * 3.6)
		for i in 3: S.spawn(s, FACTIONS[S.fac[s]].troops[0], b.x - cos(a) * 2.6 + i * 0.7, b.y - sin(a) * 2.6)
	S.vision()
	return S

func init() -> void:
	var nn := N * N
	occ.resize(nn)
	vis = []
	expl = []
	for s in n:
		var v := PackedByteArray()
		v.resize(nn)
		vis.append(v)
		var e := PackedByteArray()
		e.resize(nn)
		expl.append(e)
	map = {}
	ev = []
	crl = PackedInt32Array()
	for i in nn:
		if crm[i] > 0: crl.append(i)
	cw = int(ceil(N / 4.0))
	cells = []
	for i in cw * cw: cells.append([])
	grille_g = _grille()
	grille_h = _grille()
	_maj_grilles()

func _grille() -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, N, N)
	g.cell_size = Vector2(1, 1)
	g.offset = Vector2(0.5, 0.5)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	return g

func _maj_grilles() -> void:
	for y in N:
		for x in N:
			var i := y * N + x
			var tt := ter[i]
			var o := occ[i] != 0
			grille_g.set_point_solid(Vector2i(x, y), o or tt != 0)
			grille_h.set_point_solid(Vector2i(x, y), o or not (tt == 0 or tt == 2))

func _o(k: String) -> Dictionary:
	return {"k": k, "x": 0.0, "y": 0.0, "xy": false, "id": 0, "c": -1, "st": "", "w": 0.0, "f": 0, "ref": 0}

func stamp(b: Dictionary, v: int) -> void:
	var z: int = T[b.t].size
	for y in z:
		for x in z:
			var px: int = b.tx + x
			var py: int = b.ty + y
			occ[py * N + px] = v
			var tt := ter[py * N + px]
			grille_g.set_point_solid(Vector2i(px, py), v != 0 or tt != 0)
			grille_h.set_point_solid(Vector2i(px, py), v != 0 or not (tt == 0 or tt == 2))

func _ent(tt: String, s: int) -> Dictionary:
	var e := {"id": nid, "t": tt, "s": s, "x": 0.0, "y": 0.0, "px": 0.0, "py": 0.0, "hp": 0.0, "mhp": 0.0, "a": 0.0, "ta": 0.0, "cd": 0.0, "emp": 0.0, "lh": -99.0,
		"kl": 0, "o": _o("idle"), "hx": 0.0, "hy": 0.0, "load": 0.0, "path": null, "pi": 0, "want": null, "goal": null, "tg": 0, "sk": 0.0, "rt": 0.0,
		"lx": 0.0, "ly": 0.0, "lxy": false, "lb": 0, "g": 0, "hk": 0, "hp0": 0.0, "cap": 0.0, "ox": -9.0, "oy": -9.0, "scrap": 0,
		"sab": 0, "fix": 0.0, "inv": 0.0, "shield": 0.0, "sprint": 0.0, "lure": 0.0, "isb": false, "tx": 0, "ty": 0, "prog": 1.0, "q": [], "rxy": false, "rx": 0.0, "ry": 0.0, "rep": false, "sold": 0}
	nid += 1
	return e

func add_building(s: int, tt: String, tx: int, ty: int, done: bool) -> Dictionary:
	var d: Dictionary = T[tt]
	var b := _ent(tt, s)
	b.isb = true
	b.tx = tx
	b.ty = ty
	b.x = tx + d.size / 2.0
	b.y = ty + d.size / 2.0
	b.mhp = float(d.hp) * (1.0 + EVOL_PV_B * (niveau_type(s, tt) - 1) if tt != "noyau" and s >= 0 and s < niv.size() else 1.0)
	b.hp = b.mhp if done else b.mhp * 0.1
	b.prog = 1.0 if done else 0.0
	b.ta = atan2(N / 2.0 - b.y, N / 2.0 - b.x)
	ents.append(b)
	map[b.id] = b
	stamp(b, b.id)
	for u in ents:
		if not u.isb and T[u.t].cls != "a" and u.x > tx - 0.1 and u.x < tx + d.size + 0.1 and u.y > ty - 0.1 and u.y < ty + d.size + 0.1:
			var p = free_near(u.x, u.y, T[u.t].cls)
			if p != null:
				u.x = p.x
				u.y = p.y
			u.path = null
	for u in ents:
		if u.path != null and u.goal != null: u.want = u.goal.duplicate()
	return b

func spawn(s: int, tt: String, x: float, y: float) -> Dictionary:
	var d: Dictionary = T[tt]
	var f: Dictionary = FACTIONS[fac[s]]
	var p = free_near(x, y, d.cls)
	if p == null: p = Vector2(x, y)
	var u := _ent(tt, s)
	u.x = p.x
	u.y = p.y
	u.px = p.x
	u.py = p.y
	u.mhp = d.hp * f.hp * (1.0 + EVOL_PV_U * (niveau_type(s, d.at) - 1) if d.get("at", "") != "" and s < niv.size() else 1.0)
	u.hp = u.mhp
	u.a = rnd() * 6
	u.hx = p.x
	u.hy = p.y
	ents.append(u)
	map[u.id] = u
	return u

func passable(x: int, y: int, cls: String) -> bool:
	if x < 0 or y < 0 or x >= N or y >= N: return false
	if cls == "a": return true
	var i := y * N + x
	var tt := ter[i]
	return occ[i] == 0 and (tt == 0 or (tt == 2 and cls == "h"))

func free_near(x: float, y: float, cls: String, taken = null):
	var cx := int(x)
	var cy := int(y)
	if taken == null and passable(cx, cy, cls): return Vector2(x, y)
	for r in 14:
		var best = null
		var bd := 1e9
		for b in range(-r, r + 1):
			for a in range(-r, r + 1):
				if maxi(absi(a), absi(b)) != r: continue
				var u := cx + a
				var v := cy + b
				if not passable(u, v, cls) or (taken != null and taken.has(v * N + u)): continue
				var d := hyp(u + 0.5 - x, v + 0.5 - y)
				if d < bd:
					bd = d
					best = Vector2(u + 0.5, v + 0.5)
		if best != null: return best
	return null

# ---------- recherche de chemin ----------
func find_path(x0: float, y0: float, gx: float, gy: float, reach: float, cls: String) -> Array:
	if cls == "a": return [Vector2(gx, gy)]
	var grille := grille_h if cls == "h" else grille_g
	var a := Vector2i(clampi(int(x0), 0, N - 1), clampi(int(y0), 0, N - 1))
	var b := Vector2i(clampi(int(gx), 0, N - 1), clampi(int(gy), 0, N - 1))
	if grille.is_point_solid(a):
		var p = free_near(x0, y0, cls, {})
		if p == null: return []
		a = Vector2i(int(p.x), int(p.y))
	var brut := grille.get_point_path(a, b, true)
	if brut.is_empty(): return []
	var P: Array = Array(brut)
	P[0] = Vector2(x0, y0)
	var but := Vector2(gx, gy)
	var fin: Vector2 = brut[brut.size() - 1]
	var atteint := int(fin.x) == b.x and int(fin.y) == b.y
	var seuil := maxf(reach, 0.72)
	for i in P.size():
		if (P[i] as Vector2).distance_to(but) <= seuil:
			if i < P.size() - 1:
				P.resize(i + 1)
				atteint = true
			break
	if atteint and reach < 0.1 and P.size() > 1: P[P.size() - 1] = but
	var out: Array = []
	var i := 0
	while i < P.size() - 1:
		var j := mini(P.size() - 1, i + 16)
		while j > i + 1 and not line(P[i], P[j], cls): j -= 1
		out.append(P[j])
		i = j
	if P.size() == 1 and reach < 0.1 and atteint: out.append(but)
	return out

func line(a: Vector2, b: Vector2, cls: String) -> bool:
	if cls == "a": return true
	var dx := b.x - a.x
	var dy := b.y - a.y
	var L := hyp(dx, dy)
	var nb := int(ceil(L * 4))
	var Ls := L if L > 0 else 1.0
	var ox := -dy / Ls * 0.33
	var oy := dx / Ls * 0.33
	for i in range(1, nb + 1):
		var x := a.x + dx * i / nb
		var y := a.y + dy * i / nb
		if not passable(int(x + ox), int(y + oy), cls) or not passable(int(x - ox), int(y - oy), cls): return false
	return true

func go(u: Dictionary, x: float, y: float, reach := 0.0) -> void:
	u.want = {"x": x, "y": y, "r": reach}

func halt(u: Dictionary) -> void:
	u.path = null
	u.want = null
	u.goal = null

# ---------- vision ----------
func _lit(V: PackedByteArray, E: PackedByteArray, cx: int, cy: int, r: int) -> void:
	for y in range(maxi(0, cy - r), mini(N - 1, cy + r) + 1):
		var w := int(sqrt(r * r - (y - cy) * (y - cy)))
		var a := y * N + maxi(0, cx - w)
		var b := y * N + mini(N - 1, cx + w) + 1
		for i in range(a, b):
			V[i] = 1
			E[i] = 1

func vision() -> void:
	for s in n: (vis[s] as PackedByteArray).fill(0)
	var nb: Array = []
	var core: Array = []
	for s in n:
		nb.append(0)
		core.append(0)
	for e in ents:
		if e.isb:
			nb[e.s] += 1
			if e.t == "noyau": core[e.s] = 1
	# Les tableaux compacts sont copiés à la lecture : on travaille sur des copies locales puis on les repose.
	var V: Array = []
	var E: Array = []
	for s in n:
		V.append(vis[s])
		E.append(expl[s])
	for e in ents:
		var d: Dictionary = T[e.t]
		var vv: PackedByteArray = V[e.s]
		var ee: PackedByteArray = E[e.s]
		_lit(vv, ee, int(e.x), int(e.y), 3 if (e.isb and e.prog < 1) else int(d.sight))
		V[e.s] = vv
		E[e.s] = ee
		if e.isb and core[e.s] == 0 and nb[e.s] <= 3:
			for s in n:
				if s != e.s:
					var v2: PackedByteArray = V[s]
					var e2: PackedByteArray = E[s]
					_lit(v2, e2, int(e.x), int(e.y), 2)
					V[s] = v2
					E[s] = e2
	for P in postes:
		if P.s >= 0 and dead[P.s] == 0:
			var v3: PackedByteArray = V[P.s]
			var e3: PackedByteArray = E[P.s]
			_lit(v3, e3, int(P.x), int(P.y), 8)
			V[P.s] = v3
			E[P.s] = e3
	for s in n:
		vis[s] = V[s]
		expl[s] = E[s]

func sees(s: int, e: Dictionary) -> bool:
	var V: PackedByteArray = vis[s]
	if V[clampi(int(e.y), 0, N - 1) * N + clampi(int(e.x), 0, N - 1)] == 1: return true
	if e.get("rev", 0.0) > t: return true
	if e.isb:
		var z: int = T[e.t].size
		if z > 1:
			return V[e.ty * N + e.tx] == 1 or V[e.ty * N + e.tx + z - 1] == 1 or V[(e.ty + z - 1) * N + e.tx] == 1 or V[(e.ty + z - 1) * N + e.tx + z - 1] == 1
	return false

func dist(u: Dictionary, e: Dictionary) -> float:
	var z: int = T[e.t].size
	if z == 0: return maxf(0.0, hyp(u.x - e.x, u.y - e.y) - T[e.t].r * 0.5)
	return hyp(maxf(0.0, absf(u.x - e.x) - z / 2.0), maxf(0.0, absf(u.y - e.y) - z / 2.0))

# ---------- combat ----------
func can_hit(u: Dictionary, e: Dictionary) -> bool:
	var d: Dictionary = T[u.t]
	var f: Dictionary = T[e.t]
	if d.w == "" or e.s == u.s or e.hp <= 0: return false
	if e.t == "explo":
		if u.lure > t: return false
		if e.inv > t and not (u.t == "tourelle" and dist(u, e) < 3.5): return false
	if d.w == "hack": return f.b == 0 and (f.arm == "veh" or f.arm == "air")
	return MULT[d.w][f.arm] > 0

func hurt(e: Dictionary, v: float, by, side: int) -> void:
	if e.hp <= 0: return
	if not e.isb and up[e.s].has("blindage"): v *= 0.8
	if e.shield > t: v *= 0.12
	if e.sprint > t: v *= 0.3
	e.hp -= v
	e.lh = t
	if by != null:
		e.lx = by.x
		e.ly = by.y
		e.lxy = true
		e.lb = by.id
	ev.append({"k": "hit", "id": e.id, "s": e.s, "x": e.x, "y": e.y, "b": e.isb})
	if e.hp <= 0:
		st[e.s].lost += 1
		var qui: int = by.s if by != null else side
		if qui >= 0:
			if e.isb: st[qui].razed += 1
			else: st[qui].kill += 1
		if by != null and not by.isb: by.kl += 1
		ev.append({"k": "die", "id": e.id, "t": e.t, "s": e.s, "a": e.a, "x": e.x, "y": e.y, "b": e.isb, "z": T[e.t].size if e.isb else T[e.t].r * 2})

func power1(u: Dictionary) -> float:
	var m := 1.0
	if not u.isb and up[u.s].has("surtension"): m *= 1.2
	m *= 1.0 + (EVOL_DG_B if u.isb else EVOL_DG_U) * (niveau(u) - 1)
	if u.kl >= 3: m *= 1.15
	return m

func shoot(u: Dictionary, e: Dictionary) -> void:
	var d: Dictionary = T[u.t]
	var fe: Dictionary = T[e.t]
	var v: float = d.dmg * power1(u) * MULT[d.w][fe.arm]
	u.cd = d.cd * (0.92 + rnd() * 0.16)
	u["rev"] = t + 2.5     # qui tire se dévoile un instant, même depuis le brouillard
	ev.append({"k": "shot", "w": d.w, "s": u.s, "id": u.id, "t": u.t, "x": u.x, "y": u.y, "x2": e.x, "y2": e.y, "id2": e.id, "a2": 1 if fe.arm == "air" else 0, "b2": fe.b})
	if d.w == "pla":
		var fl := 0.5 + hyp(e.x - u.x, e.y - u.y) * 0.1
		proj.append({"at": t + fl, "x": e.x, "y": e.y, "d": d.dmg * power1(u), "r": d.splash, "s": u.s, "id": u.id, "tg": 0})
	elif d.w == "mis":
		proj.append({"at": t + hyp(e.x - u.x, e.y - u.y) * 0.09, "tg": e.id, "d": v, "s": u.s, "id": u.id, "x": 0.0, "y": 0.0, "r": 0.0})
	else:
		hurt(e, v, u, u.s)
		if d.aoe > 0:
			for f in near(e, d.aoe):
				if f != e and f.s != u.s and MULT[d.w][T[f.t].arm] > 0 and dist(e, f) < d.aoe:
					hurt(f, d.dmg * power1(u) * MULT[d.w][T[f.t].arm] * 0.6, u, u.s)
		if d.jump > 0:
			var from := e
			var fait := {e.id: true}
			for k in d.jump:
				var nx = null
				var bd := 2.8
				for f in near(from, 3):
					if f.s != u.s and f.hp > 0 and not fait.has(f.id) and sees(u.s, f):
						var q := dist(from, f)
						if q < bd:
							bd = q
							nx = f
				if nx == null: break
				fait[nx.id] = true
				hurt(nx, d.dmg * power1(u) * MULT[d.w][T[nx.t].arm] * 0.6, u, u.s)
				ev.append({"k": "shot", "w": "volt", "s": u.s, "id": 0, "t": u.t, "x": from.x, "y": from.y, "x2": nx.x, "y2": nx.y, "id2": nx.id, "a2": 1 if T[nx.t].arm == "air" else 0, "b2": 0})
				from = nx

func near(p: Dictionary, rad: float) -> Array:
	var out: Array = []
	var r := int(ceil(rad / 4.0))
	var cx := int(p.x / 4.0)
	var cy := int(p.y / 4.0)
	for y in range(maxi(0, cy - r), mini(cw - 1, cy + r) + 1):
		for x in range(maxi(0, cx - r), mini(cw - 1, cx + r) + 1):
			out.append_array(cells[y * cw + x])
	return out

func acquire(u: Dictionary, rayon: float):
	var best = null
	var bs := 1e9
	var d: Dictionary = T[u.t]
	var r := int(ceil(rayon / 4.0)) + 1
	var cx := int(u.x / 4.0)
	var cy := int(u.y / 4.0)
	for y in range(maxi(0, cy - r), mini(cw - 1, cy + r) + 1):
		for x in range(maxi(0, cx - r), mini(cw - 1, cx + r) + 1):
			for e in cells[y * cw + x]:
				if e.s == u.s or not can_hit(u, e): continue
				var q := dist(u, e)
				if q > rayon or (d.min > 0 and q < d.min): continue
				if not sees(u.s, e): continue
				var f: Dictionary = T[e.t]
				var sc := q
				if f.b == 1 and f.w == "": sc += 7
				if e.t == "drone": sc += -3.0 if (d.cls == "h" or u.t == "lame") else 2.0
				if d.w != "hack": sc -= MULT[d.w][f.arm] * 1.5
				else: sc -= f.cost / 200.0
				if u.tg == e.id: sc -= 1.2
				sc += e.hp / e.mhp
				if sc < bs:
					bs = sc
					best = e
	return best

static func turn_to(a: float, b: float, m: float) -> float:
	var d := b - a
	d = atan2(sin(d), cos(d))
	return b if absf(d) < m else a + signf(d) * m

func engage(u: Dictionary, e: Dictionary, chase: bool) -> bool:
	var d: Dictionary = T[u.t]
	var q := dist(u, e)
	var aim := atan2(e.y - u.y, e.x - u.x)
	if q <= d.range and not (d.min > 0 and q < d.min):
		if chase: halt(u)
		u.ta = turn_to(u.ta, aim, 0.4)
		if d.tur == 0 and u.path == null: u.a = turn_to(u.a, aim, 0.35)
		if d.w == "hack":
			if u.cd <= 0:
				if u.hk != e.id:
					u.hk = e.id
					u.hp0 = 0.0
				u.hp0 += DT
				if (tick & 3) == 0: ev.append({"k": "hack", "s": u.s, "x": u.x, "y": u.y, "x2": e.x, "y2": e.y, "a2": 1 if T[e.t].arm == "air" else 0, "p": u.hp0 / 4})
				if u.hp0 >= 4:
					st[e.s].lost += 1
					st[u.s].kill += 1
					e.s = u.s
					u.kl += 1
					halt(e)
					e.tg = 0
					e.o = _o("harvest") if e.t == "drone" else _o("idle")
					e.hx = e.x
					e.hy = e.y
					e.g = 0
					u.cd = d.cd
					u.hk = 0
					ev.append({"k": "conv", "s": u.s, "x": e.x, "y": e.y, "t": e.t, "id": e.id})
					return false
		elif u.cd <= 0: shoot(u, e)
	elif chase:
		if d.min > 0 and q < d.min:
			if u.path == null and u.want == null: go(u, u.x - cos(aim) * 3, u.y - sin(aim) * 3)
		elif u.want == null and (u.path == null or u.goal == null or hyp(u.goal.x - e.x, u.goal.y - e.y) > 1.2):
			if t > u.rt:
				u.rt = t + 0.5
				go(u, e.x, e.y, d.range * 0.88 + (0.0 if u.isb else T[e.t].size / 2.0))
	return true

# ---------- récolte ----------
func pick_crystal(u: Dictionary, ref) -> int:
	var claim := {}
	for e in ents:
		if e.t == "drone" and e != u and e.o.k == "harvest" and e.o.c >= 0 and e.s == u.s: claim[e.o.c] = true
	var best := -1
	var bs := 1e9
	var E: PackedByteArray = expl[u.s]
	for i in crl:
		if cr[i] < 40 or E[i] == 0 or claim.has(i) or occ[i] != 0: continue
		var x := i % N + 0.5
		var y := i / N + 0.5
		var sc: float = hyp(x - u.x, y - u.y) * 0.6 + (hyp(x - ref.x, y - ref.y) if ref != null else 0.0)
		if sc < bs:
			bs = sc
			best = i
	return best

func near_ref(u: Dictionary):
	var b = null
	var d := 1e9
	for e in ents:
		if e.s == u.s and (e.t == "raffinerie" or e.t == "noyau") and e.prog >= 1 and e.sab == 0:
			var q := hyp(e.x - u.x, e.y - u.y)
			if q < d:
				d = q
				b = e
	return b

func harvest(u: Dictionary) -> void:
	var o: Dictionary = u.o
	var cap := 130.0 if up[u.s].has("soutes") else 100.0
	if o.w > 0 and t < o.w: return
	if o.st == "": o.st = "back" if u.load >= cap else "find"
	if o.st == "find":
		var ref = near_ref(u)
		var c: int = o.c if (o.c >= 0 and cr[o.c] >= 40 and occ[o.c] == 0) else pick_crystal(u, ref)
		if c < 0:
			o.c = -1
			if u.load > 0: o.st = "back"
			else: o.w = t + 3
			return
		o.c = c
		o.st = "go"
		go(u, c % N + 0.5, c / N + 0.5)
	elif o.st == "go":
		if cr[o.c] <= 1 or occ[o.c] != 0:
			o.c = -1
			o.st = "find"
			return
		if hyp(u.x - (o.c % N) - 0.5, u.y - (o.c / N) - 0.5) < 0.9:
			o.st = "dig"
			halt(u)
		elif u.path == null and u.want == null:
			o.f += 1
			if o.f > 4:
				o.f = 0
				o.c = -1
				o.w = t + 1
			o.st = "find"
	elif o.st == "dig":
		var v := minf(17 * DT, minf(cr[o.c], cap - u.load))
		cr[o.c] -= v
		u.load += v
		if (tick + u.id) % 8 == 0: ev.append({"k": "dig", "x": o.c % N + 0.5, "y": o.c / N + 0.5, "id": u.id})
		if u.load >= cap - 0.01: o.st = "back"
		elif cr[o.c] <= 0.5:
			o.c = -1
			o.st = "find"
	elif o.st == "back":
		var ref = near_ref(u)
		if ref == null:
			o.w = t + 2
			return
		if dist(u, ref) < 0.95:
			halt(u)
			o.st = "drop"
			o.w = t + 0.8
			o.ref = ref.id
		elif u.path == null and u.want == null: go(u, ref.x, ref.y, T[ref.t].size / 2.0 + 0.65)
	elif o.st == "drop":
		var v: float = u.load * inc[u.s] * (1.0 + EVOL_REV * (niv[u.s].raffinerie - 1))
		money[u.s] += v
		st[u.s].lum += v
		u.load = 0.0
		o.st = "find"
		ev.append({"k": "cash", "s": u.s, "x": u.x, "y": u.y, "v": roundi(v)})

# ---------- commandes, communes au joueur et à l'ordinateur ----------
func has(s: int, tt: String) -> bool:
	for e in ents:
		if e.s == s and e.t == tt and e.prog >= 1: return true
	return false

func pop(s: int) -> int:
	var c := 0
	for e in ents:
		if e.s == s:
			if not e.isb: c += T[e.t].pp
			else:
				for q in e.q:
					if T.has(q.t): c += T[q.t].pp
	return c

func _en_file(s: int, tt: String) -> bool:
	for e in ents:
		if e.s == s and e.isb:
			for q in e.q:
				if q.t == tt: return true
	return false

func can_place(s: int, tt: String, tx: int, ty: int, margin := false) -> String:
	var d: Dictionary = T[tt]
	var z: int = d.size
	if tx < 1 or ty < 1 or tx + z > N - 1 or ty + z > N - 1: return "Hors de la carte"
	var E: PackedByteArray = expl[s]
	for y in z:
		for x in z:
			var i := (ty + y) * N + tx + x
			if E[i] == 0: return "Zone inexplorée"
			if ter[i] != 0: return "Terrain impraticable"
			if occ[i] != 0: return "Emplacement occupé"
			if crm[i] > 0: return "Gisement de lumen"
	if margin:
		for y in range(-1, z + 1):
			for x in range(-1, z + 1):
				var i := (ty + y) * N + tx + x
				if occ[i] != 0 or crm[i] > 0: return "Trop serré"
	var cx := tx + z / 2.0
	var cy := ty + z / 2.0
	for q in pois:
		if absf(q.x - cx) < z / 2.0 + 1.6 and absf(q.y - cy) < z / 2.0 + 1.6: return "Lieu gardé"
	var lim := 18.0 if tt == "raffinerie" else 7.0
	var ok := false
	var any := false
	var V: PackedByteArray = vis[s]
	for e in ents:
		if e.isb:
			if e.s == s:
				any = true
				if e.prog >= 1 and hyp(e.x - cx, e.y - cy) - T[e.t].size / 2.0 - z / 2.0 <= lim: ok = true
		elif e.s != s and T[e.t].cls != "a" and V[int(e.y) * N + int(e.x)] == 1 and e.x > tx - 0.2 and e.x < tx + z + 0.2 and e.y > ty - 0.2 and e.y < ty + z + 0.2:
			return "Ennemi sur place"
	return "" if (ok or not any) else "Trop loin de la base"

func why_not(s: int, tt: String) -> String:
	var d := def(tt)
	if CORE.has(tt):
		var l := 2 if tt == "noyau2" else 3
		if lv[s] >= l: return "Acquis"
		if lv[s] < l - 1: return "Requiert niveau 2"
		if not has(s, "noyau"): return "Requiert Noyau"
		if d.req != "" and not has(s, d.req): return "Requiert " + T[d.req].n
		if _en_file(s, tt): return "En cours"
	elif T.has(tt):
		if not allowed(fac[s], tt): return "Réservé à une autre faction"
		if d.at != "" and not has(s, d.at): return "Requiert " + T[d.at].n
		if d.req == "lv2":
			if lv[s] < 2: return "Requiert Noyau niveau 2"
		elif d.req != "" and not has(s, d.req): return "Requiert " + T[d.req].n
		if d.b == 0 and pop(s) + d.pp > CAP: return "Maximum %d unités" % CAP
		if d.b == 0 and tt != "drone" and res[s] < d.pp: return "Réserve épuisée"
		if tt == "explo": return "Revient seul à la base"
		if d.uniq == 1:
			for e in ents:
				if e.s == s and e.t == tt: return "Un seul à la fois"
			if _en_file(s, tt): return "Un seul à la fois"
	else:
		if lv[s] < 2: return "Requiert Noyau niveau 2"
		if up[s].has(tt): return "Acquis"
		if _en_file(s, tt): return "En cours"
	if money[s] < d.cost: return "Lumen insuffisant"
	return ""

func place(s: int, tt: String, tx: int, ty: int) -> String:
	var w := why_not(s, tt)
	if w == "": w = can_place(s, tt, tx, ty)
	if w != "": return w
	money[s] -= T[tt].cost
	var b := add_building(s, tt, tx, ty, false)
	ev.append({"k": "place", "s": s, "x": b.x, "y": b.y, "id": b.id})
	return ""

func train(s: int, tt: String) -> String:
	var w := why_not(s, tt)
	if w != "": return w
	var d := def(tt)
	var at: String = d.at if T.has(tt) else "noyau"
	var b = null
	for e in ents:
		if e.s == s and e.t == at and e.prog >= 1 and (b == null or e.q.size() < b.q.size()): b = e
	if b == null: return "Requiert " + T[at].n
	if b.q.size() >= 8: return "File pleine"
	money[s] -= d.cost
	b.q.append({"t": tt, "l": float(d.time), "m": float(d.time)})
	if T.has(tt) and tt != "drone": res[s] -= T[tt].pp
	return ""

func cancel(s: int, tt: String) -> void:
	var be = null
	var bi := -1
	for e in ents:
		if e.s == s and e.isb:
			for i in range(e.q.size() - 1, -1, -1):
				if e.q[i].t == tt:
					if be == null or i > bi:
						be = e
						bi = i
					break
	if be == null: return
	be.q.remove_at(bi)
	money[s] += def(tt).cost
	if T.has(tt) and tt != "drone": res[s] += T[tt].pp

func order(s: int, ids: Array, k: String, x := 0.0, y := 0.0, tid := 0) -> void:
	var us: Array = []
	for i in ids:
		var u = map.get(i)
		if u != null and u.s == s and not u.isb and u.hp > 0: us.append(u)
	if us.is_empty(): return
	var tg = map.get(tid) if tid != 0 else null
	if k == "move" or k == "amove":
		var pris_g := {}
		var pris_a := {}
		us.sort_custom(func(a, b):
			var ha: float = T[a.t].hp
			var hb: float = T[b.t].hp
			if ha != hb: return ha > hb
			return hyp(a.x - x, a.y - y) < hyp(b.x - x, b.y - y))
		for u in us:
			var c: String = T[u.t].cls
			var pris: Dictionary = pris_a if c == "a" else pris_g
			var p = free_near(x, y, c) if us.size() == 1 else free_near(x, y, c, pris)
			if p == null: p = Vector2(u.x, u.y)
			pris[int(p.y) * N + int(p.x)] = true
			var o := _o("move" if (u.t == "drone" or T[u.t].w == "") else k)
			o.x = p.x
			o.y = p.y
			o.xy = true
			u.o = o
			u.tg = 0
			u.sk = 0.0
			go(u, p.x, p.y)
	else:
		for u in us:
			u.tg = 0
			halt(u)
			if k == "poi":
				if u.t == "explo" and tid >= 0 and tid < pois.size() and pois[tid].etat == 0:
					var o := _o("poi")
					o.id = tid
					u.o = o
				else:
					var o := _o("move")
					o.x = x
					o.y = y
					o.xy = true
					u.o = o
				go(u, x, y, 1.5)
			elif k == "sab":
				if u.t == "explo" and tg != null and tg.isb and tg.s != s and sab_fait[s] == 0:
					var o := _o("sab")
					o.id = tid
					u.o = o
					go(u, tg.x, tg.y, T[tg.t].size / 2.0 + 1.0)
			elif k == "attack" and tg != null and can_hit(u, tg):
				var o := _o("attack")
				o.id = tid
				u.o = o
			elif k == "attack" and tg != null:
				if u.t == "drone": u.o = _o("harvest")
				else:
					var o := _o("amove")
					o.x = tg.x
					o.y = tg.y
					o.xy = true
					u.o = o
					go(u, tg.x, tg.y, 3)
			elif k == "harvest" and u.t == "drone":
				var o := _o("harvest")
				var i := int(y) * N + int(x)
				if cr[i] > 1: o.c = i
				u.o = o
			elif k == "harvest":
				var o := _o("amove")
				o.x = x
				o.y = y
				o.xy = true
				u.o = o
				go(u, x, y)
			else:
				u.o = _o("idle")
				u.hx = u.x
				u.hy = u.y

func rally(s: int, id: int, x: float, y: float) -> void:
	var b = map.get(id)
	if b != null and b.s == s:
		b.rx = x
		b.ry = y
		b.rxy = true

# Ordres permanents du joueur, exécutés une fois par seconde dès que les moyens le permettent.
func _perm(s: int) -> void:
	var o: Dictionary = perm[s]
	var me = null
	var file_c := 0
	var file_u := 0
	for e in ents:
		if e.s != s or not e.isb or e.hp <= 0: continue
		if e.t == "noyau": me = e
		elif e.t == "caserne": file_c += e.q.size()
		elif e.t == "usine": file_u += e.q.size()
		if o.repare and e.prog >= 1 and not e.rep and e.hp < e.mhp * 0.75: e.rep = true
	if me == null: return
	if o.tour > 0 and why_not(s, "tourelle") == "" and money[s] >= T["tourelle"].cost:
		var a := rnd() * TAU
		var p = spot(s, "tourelle", me.x + cos(a) * 6.0, me.y + sin(a) * 6.0, 4, false)
		if p != null and place(s, "tourelle", p.x, p.y) == "":
			o.tour -= 1
			ev.append({"k": "perm", "s": s, "q": "tour", "n": o.tour})
		return
	var f: Dictionary = FACTIONS[fac[s]]
	if o.troupe and file_c == 0 and money[s] >= T[f.troops[0]].cost + 150: train(s, f.troops[0])
	if o.engin and file_u == 0 and money[s] >= T[f.moto].cost + 300: train(s, f.moto)

func ordre_perm(s: int, quoi: String, v = null) -> void:
	if s >= perm.size(): return
	var o: Dictionary = perm[s]
	if quoi == "tour": o.tour = int(v) if v != null else (0 if o.tour > 0 else 3)
	else: o[quoi] = bool(v) if v != null else not o[quoi]

# Pose un bâtiment au mieux près du Noyau (ordre vocal). Renvoie "" ou la raison du refus.
func bati_auto(s: int, tt: String) -> String:
	var w := why_not(s, tt)
	if w != "": return w
	for e in ents:
		if e.s == s and e.isb and e.t == "noyau":
			var p = spot(s, tt, e.x, e.y, 11, true)
			if p == null: p = spot(s, tt, e.x, e.y, 11, false)
			if p == null: return "Pas de place près de la base"
			return place(s, tt, p.x, p.y)
	return "Plus de Noyau"

func repair(s: int, id: int) -> void:
	var b = map.get(id)
	if b != null and b.s == s and b.isb: b.rep = not b.rep

func scrap(s: int, ids: Array) -> int:
	var v := 0
	for id in ids:
		var u = map.get(id)
		if u == null or u.s != s or u.isb or u.hp <= 0 or u.t == "explo": continue
		v += roundi(T[u.t].cost * 0.5 * u.hp / u.mhp)
		u.hp = 0.0
		u.scrap = 1
	money[s] += v
	if v > 0: ev.append({"k": "scrap", "s": s, "v": v})
	return v

func sell(s: int, id: int) -> void:
	var b = map.get(id)
	if b == null or b.s != s or not b.isb or b.sold == 1: return
	for q in b.q: money[s] += q.c if q.has("c") else def(q.t).cost
	money[s] += roundi(T[b.t].cost * 0.5 * b.hp / b.mhp)
	b.sold = 1
	b.hp = 0.0
	ev.append({"k": "sell", "x": b.x, "y": b.y, "s": s})

# Remise en état d'un bâtiment saboté : dure autant que sa construction.
func fixer(s: int, id: int) -> void:
	var b = map.get(id)
	if b != null and b.s == s and b.isb and b.sab == 1 and b.fix <= 0: b.fix = float(T[b.t].time)

func poste_pv_max(P: Dictionary) -> float:
	if P.s < 0: return POSTE_PV_NEUTRE
	return 2600.0 if P.lv >= 2 else POSTE_PV

# Deux fois par seconde : tirs de l'avant-poste, assaut des unités à portée, prise, revenu, soins.
func _postes() -> void:
	var pas := DT * 10
	for i in postes.size():
		var P: Dictionary = postes[i]
		if P.s >= 0 and dead[P.s] == 1:
			P.s = -1
			P.lv = 0
			P.hp = minf(P.hp, POSTE_PV_NEUTRE)
		var portee: float = POSTE_TIR if P.s >= 0 else 4.5
		var cibles: Array = []
		var degats := {}
		var amis: Array = []
		for e in ents:
			if e.isb or e.hp <= 0: continue
			var d := hyp(e.x - P.x, e.y - P.y)
			if d > portee: continue
			if e.s == P.s:
				if d < POSTE_R: amis.append(e)
				continue
			if e.inv > t: continue
			var d0: Dictionary = T[e.t]
			if d0.w == "" or d0.w == "hack": continue      # drones de récolte : ni visés ni assaillants
			cibles.append([d, e])
			if d < POSTE_R: degats[e.s] = degats.get(e.s, 0.0) + power1(e) / maxf(0.2, d0.cd) * POSTE_PART * pas
		if not cibles.is_empty():
			cibles.sort_custom(func(a, b): return a[0] < b[0])
			var dps: float = POSTE_DPS * (0.7 if P.s < 0 else (1.6 if P.lv >= 1 else 1.0))
			for k in mini(cibles.size(), 2 if P.lv >= 1 and P.s >= 0 else 1):
				var e: Dictionary = cibles[k][1]
				ev.append({"k": "ptir", "i": i, "x": e.x, "y": e.y, "id": e.id})
				hurt(e, dps * pas, null, P.s)
		var total := 0.0
		var meneur := -1
		for s2 in degats:
			total += degats[s2]
			if meneur < 0 or degats[s2] > degats[meneur]: meneur = s2
		if total > 0.0:
			P.hp -= total
			P.lt = t
			if P.hp <= 0:
				var avant: int = P.s
				P.s = meneur
				P.lv = 0
				P.hp = POSTE_PV * 0.4
				st[meneur].razed += 1
				ev.append({"k": "poste", "i": i, "s": meneur, "old": avant, "x": P.x, "y": P.y})
		elif P.s >= 0:
			if t - P.lt > 6.0: P.hp = minf(poste_pv_max(P), P.hp + poste_pv_max(P) * 0.012 * pas)
		if P.s >= 0:
			money[P.s] += POSTE_REV * pas * FACTIONS[fac[P.s]].eco
			st[P.s].lum += POSTE_REV * pas
			if P.lv >= 3:
				for e in amis:
					if e.hp < e.mhp: e.hp = minf(e.mhp, e.hp + 6.0 * pas)

func poste_pourquoi(s: int, i: int) -> String:
	if i < 0 or i >= postes.size() or postes[i].s != s: return "Cet avant-poste n'est pas à toi"
	if postes[i].lv >= 3: return "Défenses au maximum"
	if money[s] < POSTE_DEF[postes[i].lv].c: return "Lumen insuffisant"
	return ""

func poste_defense(s: int, i: int) -> String:
	var w := poste_pourquoi(s, i)
	if w != "": return w
	var P: Dictionary = postes[i]
	money[s] -= POSTE_DEF[P.lv].c
	P.lv += 1
	if P.lv == 2: P.hp += 1100.0
	ev.append({"k": "pdef", "i": i, "s": s, "lv": P.lv, "x": P.x, "y": P.y})
	return ""

# Point de renfort : les unités qui sortent des casernes et des usines rejoignent l'avant-poste.
func poste_rallie(s: int, i: int) -> void:
	if i < 0 or i >= postes.size() or postes[i].s != s: return
	for e in ents:
		if e.s == s and e.isb and (e.t == "caserne" or e.t == "usine"): rally(s, e.id, postes[i].x, postes[i].y + 3.6)

func _poi_gagne(s: int, P: Dictionary) -> void:
	P.etat = 1
	P.s = s
	if P.prime == 0: money[s] += 2000
	else:
		# les dix combattants libérés apparaissent sur place, prêts à suivre le commando
		for i in 10: spawn(s, FACTIONS[fac[s]].troops[0], P.x + cos(i * 0.63) * 2.6, P.y + sin(i * 0.63) * 2.6)
	ev.append({"k": "prime", "s": s, "p": P.prime, "x": P.x, "y": P.y})

# Fin du combat au tour par tour joué par le joueur : `morts` = unités perdues pendant le combat.
func duel_fin(gagne: bool, morts: Array) -> void:
	if duel == null: return
	var P: Dictionary = pois[duel.poi]
	for id in (morts if gagne else duel.ids):
		var e = map.get(id)
		if e != null: e.hp = 0.0
	if gagne: _poi_gagne(duel.s, P)
	ev.append({"k": "poi", "s": duel.s, "win": gagne, "x": P.x, "y": P.y})
	duel = null

func commando(s: int):
	for e in ents:
		if e.s == s and e.t == "explo": return e
	return null

func capa_ready(s: int) -> bool:
	return t >= cap_t[s] and commando(s) != null

# Capacité du commando, propre à chaque faction. x, y ne servent qu'au leurre.
func capa_fire(s: int, x := 0.0, y := 0.0) -> bool:
	var u = commando(s)
	if u == null or t < cap_t[s]: return false
	var f: String = fac[s]
	var dur: float = CAPA[f].d
	cap_t[s] = t + 90.0
	if f == "priest": u.inv = t + dur
	elif f == "tough": u.shield = t + dur
	elif f == "yakuza": u.sprint = t + dur
	else:
		var q := hyp(x - u.x, y - u.y)
		if q > 10:
			x = u.x + (x - u.x) * 10 / q
			y = u.y + (y - u.y) * 10 / q
		for e in ents:
			if e.s != s and hyp(e.x - x, e.y - y) < 11:
				e.lure = t + dur
				if e.tg == u.id: e.tg = 0
				if not e.isb and e.t != "drone" and T[e.t].w != "" and e.o.k != "sab":
					var o := _o("amove")
					o.x = x
					o.y = y
					o.xy = true
					e.o = o
					go(e, x, y, 1.5)
	ev.append({"k": "capa", "s": s, "f": f, "x": x if f == "crazy" else u.x, "y": y if f == "crazy" else u.y, "id": u.id, "d": dur})
	return true

func giveup(s: int) -> void:
	if gu == null and dead[s] == 0 and over == null: gu = {"s": s, "t": t}

func ult_ready(s: int) -> bool:
	return lv[s] >= 3 and ult[s] == 0 and has(s, "noyau")

func ult_fire(s: int, x: float, y: float) -> bool:
	if not ult_ready(s) or (expl[s] as PackedByteArray)[int(y) * N + int(x)] == 0: return false
	ult[s] = t
	strikes.append({"s": s, "x": x, "y": y, "at": t + ULT.delay, "go": 0, "st": 0})
	ev.append({"k": "ultwarn", "s": s, "x": x, "y": y})
	return true

func emp_ready(s: int) -> bool:
	return lv[s] >= 2 and t >= emp[s] and has(s, "noyau")

func emp_fire(s: int, x: float, y: float) -> bool:
	if not emp_ready(s) or (vis[s] as PackedByteArray)[int(y) * N + int(x)] == 0: return false
	emp[s] = t + 100
	for e in ents:
		if e.s != s and hyp(e.x - x, e.y - y) < 4.2 + T[e.t].size / 2.0: e.emp = t + (10.0 if e.isb else 7.0)
	ev.append({"k": "emp", "s": s, "x": x, "y": y})
	return true

# ---------- marée de lumen ----------
func _voisin(old: PackedByteArray, i: int, v: int) -> bool:
	var x := i % N
	var y := i / N
	return (x > 0 and old[i - 1] == v) or (x < N - 1 and old[i + 1] == v) or (y > 0 and old[i - N] == v) or (y < N - 1 and old[i + N] == v)

func tide() -> void:
	var c := (N - 1) / 2.0
	var old := ter.duplicate()
	var nouv := ter.duplicate()
	var flood := PackedInt32Array()
	for passe in 3:
		for i in N * N:
			var band := int(floor(hyp(i % N - c, i / N - c) / 7.0)) & 1
			if band == 0 and old[i] == 0 and occ[i] == 0 and cr[i] == 0 and _voisin(old, i, 2):
				var x := i % N + 0.5
				var y := i / N + 0.5
				var garde := false
				for p in start:
					if hyp(p.x - x, p.y - y) < 10: garde = true
				for f in fields:
					if hyp(f.x - x, f.y - y) < 5: garde = true
				if not garde:
					nouv[i] = 2
					flood.append(i)
			elif band == 1 and old[i] == 2 and _voisin(old, i, 0): nouv[i] = 0
		old = nouv.duplicate()
	var avant := ter
	ter = nouv
	var seen := _reach(int(start[0].x), int(start[0].y))
	var ok := true
	for p in start:
		# une base est entourée de son Noyau : on teste une case voisine du départ
		var touche := false
		for d in range(-3, 4):
			for e in range(-3, 4):
				var xx: int = int(p.x) + d
				var yy: int = int(p.y) + e
				if xx >= 0 and yy >= 0 and xx < N and yy < N and seen[yy * N + xx] == 1: touche = true
		if not touche: ok = false
	if not ok:
		for i in flood: nouv[i] = 0
		ter = nouv
	_maj_grilles()
	terrain_change = true
	for u in ents:
		if not u.isb and T[u.t].cls == "g" and ter[int(u.y) * N + int(u.x)] == 2:
			var p = free_near(u.x, u.y, "g")
			if p != null:
				u.x = p.x
				u.y = p.y
	for u in ents:
		if u.path != null:
			if u.goal != null: u.want = u.goal.duplicate()
			u.path = null
	ev.append({"k": "tide"})

# ---------- un pas de simulation ----------
func step() -> void:
	tick += 1
	t += DT
	if tick % 20 == 0:
		for s in mini(n, perm.size()):
			if dead[s] == 0 and auto[s] == "": _perm(s)
	if ev.size() > 800: ev = ev.slice(400)
	if tide_at > 0:
		if tick == roundi((tide_at - 25) / DT): ev.append({"k": "tidewarn"})
		if t >= tide_at:
			tide_at = -1
			tide()
	for c in cells: (c as Array).clear()
	for e in ents: (cells[clampi(int(e.y / 4.0), 0, cw - 1) * cw + clampi(int(e.x / 4.0), 0, cw - 1)] as Array).append(e)
	if tick % 5 == 0: vision()
	if tick % 10 == 0: _postes()
	if tick % 20 == 0:
		for i in crl:
			if cr[i] < crm[i]: cr[i] = minf(crm[i], cr[i] + 0.45)
	for s in n:
		if ai[s] != null and dead[s] == 0 and t >= ai[s].next:
			ai[s].next = t + LEVELS[ai[s].l].think
			think(s)
	for e in ents.duplicate():
		if e.hp > 0:
			if e.isb: step_b(e)
			else: step_u(e)
	# frappes ultimes
	for i in range(strikes.size() - 1, -1, -1):
		var k: Dictionary = strikes[i]
		if t < k.at: continue
		if k.go == 0:
			k.go = 1
			ev.append({"k": "ult", "s": k.s, "x": k.x, "y": k.y})
		var U: Dictionary = FACTIONS[fac[k.s]].ult
		var hot: bool = t <= k.at + ULT.dur
		if tick % 5 == 0:
			for e in ents:
				if e.s != k.s:
					var q := dist(k, e)
					if q >= ULT.r: continue
					if hot:
						var coef: float = U.core if e.t == "noyau" else (U.bld if e.isb else U.unit)
						hurt(e, U.dmg * (1 - 0.5 * q / ULT.r) * coef * 5 * DT / ULT.dur, null, k.s)
					elif e.t != "noyau" and U.burn > 0: hurt(e, (45.0 if e.isb else 70.0) * 5 * DT, null, k.s)
		if not hot and U.stun > 0 and k.st == 0:
			k.st = 1
			for e in ents:
				if e.s != k.s and e.hp > 0 and dist(k, e) < ULT.r * 1.4: e.emp = maxf(e.emp, t + (4.0 if e.t == "noyau" else U.stun))
			ev.append({"k": "emp", "s": k.s, "x": k.x, "y": k.y})
		if t > k.at + ULT.dur + U.burn: strikes.remove_at(i)
	# projectiles
	for i in range(proj.size() - 1, -1, -1):
		var p: Dictionary = proj[i]
		if t < p.at: continue
		proj.remove_at(i)
		var by = map.get(p.id)
		if p.tg != 0:
			var e = map.get(p.tg)
			if e != null:
				hurt(e, p.d, by, p.s)
				ev.append({"k": "boom", "x": e.x, "y": e.y, "r": 0.5, "a": 1 if T[e.t].arm == "air" else 0, "s": p.s, "big": 0})
		else:
			for e in ents:
				if e.s != p.s and T[e.t].arm != "air":
					var q := dist(p, e)
					if q < p.r: hurt(e, p.d * MULT.pla[T[e.t].arm] * (1 - 0.5 * q / p.r), by, p.s)
			ev.append({"k": "boom", "x": p.x, "y": p.y, "r": p.r, "a": 0, "s": p.s, "big": 0})
	# calcul des chemins, avec un budget par pas
	var budget := 14
	var L := ents.size()
	for j in L:
		if budget == 0: break
		var u: Dictionary = ents[(j + tick * 7) % L]
		if u.want == null: continue
		budget -= 1
		var w: Dictionary = u.want
		var c: String = T[u.t].cls
		u.want = null
		var gx: float = w.x
		var gy: float = w.y
		if w.r == 0:
			var g = free_near(w.x, w.y, c)
			if g != null:
				gx = g.x
				gy = g.y
		u.goal = {"x": gx, "y": gy, "r": w.r}
		var ch := find_path(u.x, u.y, gx, gy, w.r, c)
		u.pi = 0
		u.path = ch if not ch.is_empty() else null
	separate()
	# retour du commando
	for s in n:
		if resp[s] > 0 and t >= resp[s] and dead[s] == 0 and over == null:
			resp[s] = 0.0
			var chez = null
			for e in ents:
				if e.s == s and e.isb and (chez == null or e.t == "noyau"): chez = e
			if chez != null:
				var u := spawn(s, "explo", chez.x, chez.y + T[chez.t].size / 2.0 + 1.2)
				ev.append({"k": "respawn", "s": s, "x": u.x, "y": u.y, "id": u.id})
	# mort subite
	if over == null and tick % 40 == 0:
		var live: Array = []
		for i in n:
			if dead[i] == 0: live.append(i)
		var vide := true
		for i in live:
			if res[i] >= 1: vide = false
		if live.size() > 1 and (t > 3000 * ech * ech or vide):
			if sd == 0:
				sd = t + 180
				ev.append({"k": "sdwarn"})
			elif t >= sd:
				var best := -1
				var bv := -1.0
				for i in live:
					var sc := 0.0
					for e in ents:
						if e.s == i: sc += e.hp
					if sc > bv:
						bv = sc
						best = i
				over = {"win": best, "t": t, "sd": 1}
				ev.append({"k": "over"})
	# abandon : autodestruction de la base, bâtiment après bâtiment
	if gu != null and over == null and t >= gu.t:
		var b = null
		var premier = null
		for e in ents:
			if e.s == gu.s and e.hp > 0 and e.isb:
				if premier == null: premier = e
				if e.t != "noyau" and b == null: b = e
		if b == null: b = premier
		if b == null:
			for e in ents:
				if e.s == gu.s: e.hp = 0.0
			gu = null
		else:
			var core: bool = b.t == "noyau"
			var r: float = 7.0 if core else T[b.t].size / 2.0 + 2.6
			for e in ents:
				if e.s != gu.s:
					var q := dist(b, e)
					if q < r: hurt(e, (900.0 if core else 260.0) * (1 - 0.5 * q / r) * (0.5 if e.isb else 1.0), null, gu.s)
			ev.append({"k": "boom", "x": b.x, "y": b.y, "r": r * 0.8, "a": 0, "s": gu.s, "big": 1})
			if core: ev.append({"k": "ult", "s": gu.s, "x": b.x, "y": b.y})
			ev.append({"k": "die", "id": b.id, "t": b.t, "s": b.s, "a": 0.0, "x": b.x, "y": b.y, "b": true, "z": T[b.t].size})
			b.hp = 0.0
			gu.t = t + (0.1 if core else 0.35)
			if core:
				for e in ents:
					if e.s == gu.s: e.hp = 0.0
	# morts
	var y_a_mort := false
	for e in ents:
		if e.hp <= 0:
			y_a_mort = true
			break
	if y_a_mort:
		var vivants: Array = []
		for e in ents:
			if e.hp <= 0:
				if e.t == "explo": resp[e.s] = t + 45.0
				map.erase(e.id)
				if e.isb: stamp(e, 0)
				ev.append({"k": "gone", "id": e.id})
			else: vivants.append(e)
		ents = vivants
		if over == null:
			for s in n:
				if dead[s] != 0: continue
				var tient := false
				for e in ents:
					if e.s == s and e.isb and e.t != "tourelle":
						tient = true
						break
				if tient: continue
				dead[s] = t
				ev.append({"k": "elim", "s": s})
				var reste: Array = []
				for e in ents:
					if e.s == s:
						e.hp = 0.0
						map.erase(e.id)
						if e.isb: stamp(e, 0)
						ev.append({"k": "die", "id": e.id, "t": e.t, "s": s, "a": e.a, "x": e.x, "y": e.y, "b": e.isb, "z": T[e.t].size if e.isb else T[e.t].r * 2})
						ev.append({"k": "gone", "id": e.id})
					else: reste.append(e)
				ents = reste
				var alive: Array = []
				for i in n:
					if dead[i] == 0: alive.append(i)
				if alive.size() == 1 or (s == 0 and auto[0] == ""):
					over = {"win": alive[0] if alive.size() == 1 else -1, "t": t, "sd": 0}
					ev.append({"k": "over"})
					break

func step_b(b: Dictionary) -> void:
	var d: Dictionary = T[b.t]
	if b.prog < 1:
		b.prog = minf(1.0, b.prog + DT / d.time)
		b.hp = minf(b.mhp, b.hp + b.mhp * 0.9 * DT / d.time)
		if b.prog >= 1:
			ev.append({"k": "built", "s": b.s, "t": b.t, "x": b.x, "y": b.y, "id": b.id, "cap": 0})
			if b.t == "raffinerie":
				var u := spawn(b.s, "drone", b.x, b.y + 2)
				u.o = _o("harvest")
		return
	if b.sab == 1:
		if b.fix > 0:
			b.fix -= DT
			if b.fix <= 0:
				b.sab = 0
				b.fix = 0.0
				ev.append({"k": "fixed", "s": b.s, "x": b.x, "y": b.y, "id": b.id, "t": b.t})
		return
	if b.rep:
		if b.hp >= b.mhp or money[b.s] < 1: b.rep = false
		else:
			b.hp = minf(b.mhp, b.hp + 30 * DT)
			money[b.s] -= 5 * DT
	if b.emp > t: return
	if not b.q.is_empty():
		var q: Dictionary = b.q[0]
		q.l -= DT * FACTIONS[fac[b.s]].mk
		if q.l <= 0:
			b.q.pop_front()
			if q.t == "evol":
				niv[b.s][q.b] = mini(3, niv[b.s][q.b] + 1)
				_evol_applique(b.s, q.b, niv[b.s][q.b])
				ev.append({"k": "evol", "s": b.s, "t": q.b, "l": niv[b.s][q.b], "x": b.x, "y": b.y, "id": b.id})
			elif CORE.has(q.t):
				lv[b.s] = 2 if q.t == "noyau2" else 3
				b.mhp += 800
				b.hp += 800
				_evol_applique(b.s, "noyau", lv[b.s])
				ev.append({"k": "level", "s": b.s, "l": lv[b.s], "x": b.x, "y": b.y, "id": b.id})
			elif RESEARCH.has(q.t):
				up[b.s][q.t] = 1
				ev.append({"k": "tech", "s": b.s, "t": q.t})
			else:
				var rx: float = b.rx if b.rxy else b.x + (N / 2.0 - b.x) * 0.08
				var ry: float = b.ry if b.rxy else b.y + d.size / 2.0 + 1.5
				var a := atan2(ry - b.y, rx - b.x)
				var u := spawn(b.s, q.t, b.x + cos(a) * (d.size / 2.0 + 0.7), b.y + sin(a) * (d.size / 2.0 + 0.7))
				u.a = a
				st[b.s].made += 1
				if q.t == "drone" and not b.rxy: u.o = _o("harvest")
				else: order(b.s, [u.id], "harvest" if (q.t == "drone" and crm[int(ry) * N + int(rx)] > 0) else "amove", rx, ry)
				ev.append({"k": "ready", "s": b.s, "t": q.t, "x": u.x, "y": u.y})
	if d.w != "":
		b.cd -= DT
		var e = map.get(b.tg) if b.tg != 0 else null
		if e == null or e.hp <= 0 or dist(b, e) > d.range or not can_hit(b, e) or (tick + b.id) % 20 == 0:
			if (tick + b.id) % 6 == 0:
				e = acquire(b, d.range)
				b.tg = e.id if e != null else 0
			else: e = null
		if e != null: engage(b, e, false)
	if (b.t == "caserne" or b.t == "usine") and (tick + b.id) % 10 == 0:
		for u in ents:
			if u.s == b.s and not u.isb and u.hp < u.mhp and (T[u.t].arm == "inf") == (b.t == "caserne") and t - u.lh > 3 and hyp(u.x - b.x, u.y - b.y) < 5:
				u.hp = minf(u.mhp, u.hp + u.mhp * 0.02)

func _repos(u: Dictionary) -> void:
	u.o = _o("idle")
	u.hx = u.x
	u.hy = u.y

func step_u(u: Dictionary) -> void:
	var d: Dictionary = T[u.t]
	var o: Dictionary = u.o
	u.px = u.x
	u.py = u.y
	if u.emp > t: return
	if u.cd > 0: u.cd -= DT
	if u.kl >= 3 and t - u.lh > 5 and u.hp < u.mhp: u.hp = minf(u.mhp, u.hp + u.mhp * 0.01 * DT)
	if d.regen > 0 and t - u.lh > 4 and u.hp < u.mhp: u.hp = minf(u.mhp, u.hp + u.mhp * d.regen * DT)
	if o.k == "sab":
		var cible = map.get(o.id)
		if cible == null or cible.s == u.s or sab_fait[u.s] == 1 or cible.sab == 1:
			_repos(u)
			u.cap = 0.0
		else:
			var z: float = T[cible.t].size / 2.0 + 1.7
			if absf(cible.x - u.x) < z and absf(cible.y - u.y) < z and cible.prog >= 1:
				halt(u)
				u.cap += DT
				if (tick & 3) == 0: ev.append({"k": "hack", "s": u.s, "x": u.x, "y": u.y, "x2": cible.x, "y2": cible.y, "a2": 0, "p": u.cap / 5})
				if u.cap >= 5:
					u.cap = 0.0
					sab_fait[u.s] = 1
					cible.sab = 1
					cible.fix = 0.0
					cible.tg = 0
					ev.append({"k": "sab", "s": u.s, "s2": cible.s, "x": cible.x, "y": cible.y, "id": cible.id, "t": cible.t})
					_repos(u)
			else:
				u.cap = 0.0
				if u.path == null and u.want == null: go(u, cible.x, cible.y, T[cible.t].size / 2.0 + 1.0)
	if o.k == "poi":
		var P: Dictionary = pois[o.id]
		if P.etat != 0 or duel != null: _repos(u)
		elif hyp(u.x - P.x, u.y - P.y) < 2.4:
			halt(u)
			_repos(u)
			var gr: Array = [u]
			var autres: Array = []
			for e in near(u, 5.0):
				if e.s == u.s and not e.isb and e.t != "drone" and e.t != "explo" and e.hp > 0: autres.append(e)
			autres.sort_custom(func(a, b): return hyp(a.x - u.x, a.y - u.y) < hyp(b.x - u.x, b.y - u.y))
			# Trois combattants au plus : le commando, le plus puissant et le plus mobile de l'escorte.
			if autres.size() <= 2: gr.append_array(autres)
			else:
				var fort = autres[0]
				for e in autres:
					if e.hp * T[e.t].dmg / maxf(0.25, T[e.t].cd) > fort.hp * T[fort.t].dmg / maxf(0.25, T[fort.t].cd): fort = e
				var vif = null
				for e in autres:
					if e != fort and (vif == null or T[e.t].sp > T[vif.t].sp): vif = e
				gr.append(fort)
				gr.append(vif)
			var ids: Array = []
			for e in gr: ids.append(e.id)
			if ai[u.s] != null:
				# les autres camps ne jouent pas le combat : une chance sur deux
				var gagne := rnd() < 0.5
				if gagne: _poi_gagne(u.s, P)
				else:
					for e in gr: e.hp = 0.0
				ev.append({"k": "poi", "s": u.s, "win": gagne, "x": P.x, "y": P.y})
			else:
				duel = {"s": u.s, "poi": o.id, "ids": ids}
				ev.append({"k": "duel", "s": u.s, "x": P.x, "y": P.y})
		elif u.path == null and u.want == null: go(u, P.x, P.y, 1.5)
	if o.k == "harvest": harvest(u)
	elif o.k == "sab" or o.k == "poi": pass
	elif d.w != "":
		var e = map.get(u.tg) if u.tg != 0 else null
		if e != null and (not can_hit(u, e) or not sees(u.s, e)): e = null
		var look: bool = (tick + u.id) % 8 == 0
		if o.k == "attack":
			var g = map.get(o.id)
			if g == null or not can_hit(u, g):
				_repos(u)
				u.tg = 0
				halt(u)
			elif sees(u.s, g):
				o.x = g.x
				o.y = g.y
				o.xy = true
				u.tg = g.id
				engage(u, g, true)
			elif not o.xy or (u.path == null and u.want == null):
				if o.xy and hyp(u.x - o.x, u.y - o.y) < 3: _repos(u)
				else:
					o.x = g.x
					o.y = g.y
					o.xy = true
					go(u, g.x, g.y, 2)
		elif o.k == "move":
			if d.run == 1:
				if look or e == null: e = acquire(u, d.range) if look else null
				u.tg = e.id if e != null else 0
				if e != null: engage(u, e, false)
			if u.path == null and u.want == null: _repos(u)
		else:
			if look:
				var nn = acquire(u, maxf(d.range, d.sight))
				if nn == null and o.k == "idle" and t - u.lh < 1 and u.lb != 0:
					var a = map.get(u.lb)
					if a != null and can_hit(u, a) and sees(u.s, a): nn = a
				if nn != null and o.k == "idle" and hyp(nn.x - u.hx, nn.y - u.hy) > d.sight + 3 + T[nn.t].size: nn = null
				e = nn
				u.tg = nn.id if nn != null else 0
			if e != null: engage(u, e, true)
			elif u.path == null and u.want == null:
				if o.k == "amove":
					if hyp(u.x - o.x, u.y - o.y) < 1.2 or u.sk > 3:
						_repos(u)
						u.sk = 0.0
					else:
						u.sk += 0.34
						go(u, o.x, o.y)
				elif hyp(u.x - u.hx, u.y - u.hy) > 2:
					if u.sk > 3:
						u.hx = u.x
						u.hy = u.y
						u.sk = 0.0
					else:
						u.sk += 1
						go(u, u.hx, u.hy)
	elif o.k == "move" and u.path == null and u.want == null: _repos(u)
	# déplacement
	if u.path != null:
		var left: float = d.sp * FACTIONS[fac[u.s]].sp * DT * (1.8 if u.sprint > t else 1.0)
		var p: Vector2 = u.path[u.pi]
		var dx: float = p.x - u.x
		var dy: float = p.y - u.y
		var L := hyp(dx, dy)
		var last: bool = u.pi == u.path.size() - 1
		if L < (0.12 if last else 0.35) or L < left:
			if last:
				if passable(int(p.x), int(p.y), d.cls) and L < left:
					u.x = p.x
					u.y = p.y
				u.path = null
			else: u.pi += 1
		else:
			var an := atan2(dy, dx)
			u.a = turn_to(u.a, an, 0.5 if d.arm == "inf" else 0.22)
			if u.tg == 0: u.ta = turn_to(u.ta, an, 0.2)
			var diff := absf(atan2(sin(an - u.a), cos(an - u.a)))
			if diff > 1: left *= 0.35
			var nx: float = u.x + dx / L * left
			var ny: float = u.y + dy / L * left
			if d.cls == "a" or passable(int(nx), int(ny), d.cls) or not passable(int(u.x), int(u.y), d.cls):
				u.x = nx
				u.y = ny
			elif passable(int(nx), int(u.y), d.cls): u.x = nx
			elif passable(int(u.x), int(ny), d.cls): u.y = ny
		if (tick + u.id) % 20 == 0:
			if u.path != null and hyp(u.x - u.ox, u.y - u.oy) < d.sp * 0.15:
				u.sk += 1
				if u.sk > 3 and u.o.k != "harvest" and u.goal != null and hyp(u.x - u.goal.x, u.y - u.goal.y) < 4:
					halt(u)
					if u.o.k == "move" or u.o.k == "amove": _repos(u)
					u.sk = 0.0
				elif u.goal != null: u.want = u.goal.duplicate()
			elif u.sk > 0: u.sk = 0.0
			u.ox = u.x
			u.oy = u.y

func _pousse(u: Dictionary, x: float, y: float) -> void:
	var c: String = T[u.t].cls
	if u.emp > t: return
	if passable(int(u.x + x), int(u.y), c): u.x += x
	if passable(int(u.x), int(u.y + y), c): u.y += y

func separate() -> void:
	for cy in cw:
		for cx in cw:
			for a in cells[cy * cw + cx]:
				if a.isb or a.hp <= 0: continue
				var A: Dictionary = T[a.t]
				for y in range(cy, mini(cw - 1, cy + 1) + 1):
					for x in range(maxi(0, cx - 1), mini(cw - 1, cx + 1) + 1):
						if y == cy and x < cx: continue
						for b in cells[y * cw + x]:
							if b.isb or b.hp <= 0 or a == b or (y == cy and x == cx and b.id < a.id): continue
							var B: Dictionary = T[b.t]
							if (A.cls == "a") != (B.cls == "a"): continue
							if a.o.k == "harvest" or b.o.k == "harvest": continue
							var dx: float = b.x - a.x
							var dy: float = b.y - a.y
							var R: float = A.r + B.r
							var q := dx * dx + dy * dy
							if q >= R * R: continue
							var L := sqrt(q)
							var Lr := L
							if L < 0.01:
								dx = cos(a.id)
								dy = sin(a.id)
								L = 1.0
							var m := (R - Lr) * 0.4 / L
							var ka: float = B.r * B.r / (A.r * A.r + B.r * B.r)
							_pousse(a, -dx * m * ka, -dy * m * ka)
							_pousse(b, dx * m * (1 - ka), dy * m * (1 - ka))
	for u in ents:
		if not u.isb:
			u.x = clampf(u.x, 0.3, N - 0.3)
			u.y = clampf(u.y, 0.3, N - 0.3)

# ---------- adversaire ----------
func spot(s: int, tt: String, ox: float, oy: float, rmax: int, margin: bool):
	var z: int = T[tt].size
	var best = null
	var bd := 1e9
	for y in range(-rmax, rmax + 1):
		for x in range(-rmax, rmax + 1):
			var d := hyp(x, y) + rnd() * 0.8
			if d >= bd: continue
			var tx := roundi(ox + x - z / 2.0)
			var ty := roundi(oy + y - z / 2.0)
			if can_place(s, tt, tx, ty, margin) == "":
				bd = d
				best = Vector2i(tx, ty)
	return best

func _cible_ia(A: Dictionary, s: int, from, foe: Dictionary) -> Dictionary:
	var b = null
	var bd := 1e9
	for id in A.seenB:
		var q: Dictionary = A.seenB[id]
		if q.s != A.foe: continue
		var d: float = hyp(q.x - from.x, q.y - from.y) + (6.0 if q.t == "tourelle" else 0.0)
		if d < bd:
			bd = d
			b = q
	if b != null: return b
	if (vis[s] as PackedByteArray)[int(foe.y) * N + int(foe.x)] == 0 and not A.razed.has(A.foe): return foe
	A.razed[A.foe] = 1
	var f: Dictionary = fields[int(rnd() * fields.size())]
	return {"x": clampf(f.x + (rnd() - 0.5) * 16, 2, N - 3), "y": clampf(f.y + (rnd() - 0.5) * 16, 2, N - 3)}

func _pick(s: int, liste: Array):
	var b = null
	var bs := 0.0
	for it in liste:
		var y := why_not(s, it[0])
		if y != "" and y != "Lumen insuffisant": continue
		var sc: float = it[1] * (0.5 + rnd())
		if sc > bs:
			bs = sc
			b = it[0]
	return b

func think(s: int) -> void:
	var A: Dictionary = ai[s]
	var L: Dictionary = LEVELS[A.l]
	var me: Dictionary = start[s]
	var FA: Dictionary = FACTIONS[fac[s]]
	var U1: String = FA.troops[0]
	var U3: String = FA.troops[2]
	var MO: String = FA.moto
	if A.foe < 0 or dead[A.foe] != 0:
		var bf := -1
		var bdf := 1e9
		for i in n:
			if i != s and dead[i] == 0:
				var dd: float = hyp(start[i].x - me.x, start[i].y - me.y) * (0.6 + rnd())
				if dd < bdf:
					bdf = dd
					bf = i
		A.foe = bf
	if A.foe < 0: return
	var foe: Dictionary = start[A.foe]
	var nb := {}
	var mine: Array = []
	var blds: Array = []
	for e in ents:
		if e.s == s:
			nb[e.t] = nb.get(e.t, 0) + 1
			if e.isb:
				blds.append(e)
				if e.prog < 1: nb["wip"] = nb.get("wip", 0) + 1
				for q in e.q: nb[q.t] = nb.get(q.t, 0) + 1
			elif T[e.t].w != "": mine.append(e)
		elif sees(s, e):
			A.seen[e.id] = {"t": e.t, "at": t}
			if e.isb: A.seenB[e.id] = {"x": e.x, "y": e.y, "t": e.t, "s": e.s}
	var m: float = money[s]
	var V: PackedByteArray = vis[s]
	for id in A.seenB.keys():
		var b: Dictionary = A.seenB[id]
		if (V[int(b.y) * N + int(b.x)] == 1 and not map.has(id)) or dead[b.s] != 0 or (map.has(id) and map[id].s == s): A.seenB.erase(id)
	for id in A.seen.keys():
		if t - A.seen[id].at > 90 or not map.has(id): A.seen.erase(id)

	# économie et construction
	var want := ""
	var home := 0.0
	for i in crl:
		if hyp(i % N - me.x, i / N - me.y) < 15: home += cr[i]
	var refs: Array = blds.filter(func(b): return b.t == "raffinerie")
	var c := func(k: String) -> int: return nb.get(k, 0)
	if c.call("noyau") == 0: want = "noyau" if m > 2000 else ""
	else:
		if refs.is_empty(): want = "raffinerie"
		elif c.call("caserne") == 0: want = "caserne"
		elif c.call("usine") == 0: want = "usine"
		elif c.call("tourelle") < 1 and t > 200: want = "tourelle"
		elif refs.size() < (2 if A.l == "facile" else 3) and (t > 280 + refs.size() * 200 or home < 2500): want = "raffinerie"
		elif c.call("tourelle") < minf(L.tur, 1 + t / 150): want = "tourelle"
		elif m > 1600 and c.call("usine") < 2 and A.l != "facile": want = "usine"
		elif m > 1600 and c.call("caserne") < 2: want = "caserne"
	var reserve := 0.0
	if want != "" and c.call("wip") < 2:
		var pourquoi := why_not(s, want)
		if m >= T[want].cost and pourquoi == "":
			var p = null
			if want == "raffinerie":
				var fs: Array = []
				for f in fields:
					var a := 0.0
					for i in crl:
						if hyp(i % N - f.x, i / N - f.y) < 5: a += cr[i]
					var pres := false
					for r in refs:
						if hyp(r.x - f.x, r.y - f.y) < 8: pres = true
					fs.append({"f": f, "sc": hyp(f.x - me.x, f.y - me.y) + (1e3 if pres else 0.0) + (500.0 if a < 1500 else 0.0) + (300.0 if hyp(f.x - foe.x, f.y - foe.y) < 18 else 0.0)})
				fs.sort_custom(func(a, b): return a.sc < b.sc)
				for q in fs.slice(0, 3):
					if q.sc > 250: break
					p = spot(s, want, q.f.x, q.f.y, 6, false)
					if p != null: break
			elif want == "tourelle":
				var b: Dictionary = refs[int(rnd() * refs.size())] if (not refs.is_empty() and rnd() < 0.5) else me
				var a := atan2(foe.y - b.y, foe.x - b.x) + (rnd() - 0.5) * 1.4
				p = spot(s, want, b.x + cos(a) * 5, b.y + sin(a) * 5, 4, false)
			else:
				p = spot(s, want, me.x, me.y, 11, true)
				if p == null: p = spot(s, want, me.x, me.y, 11, false)
			if p != null and place(s, want, p.x, p.y) == "": m = money[s]
		elif not pourquoi.begins_with("Requiert"): reserve = T[want].cost
	for b in blds:
		if b.prog >= 1 and not b.rep and b.hp < b.mhp * 0.75 and m > 150: b.rep = true
	var file_noyau := false
	for b in blds:
		if b.t == "noyau" and not b.q.is_empty(): file_noyau = true
	if c.call("drone") < mini(L.drones, 1 + refs.size() * 3) and m >= 400 and not file_noyau:
		train(s, "drone")
		m = money[s]
	if lv[s] >= 2 and A.l != "facile" and m > 1100 and not file_noyau:
		for r in ["surtension", "blindage", "soutes"]:
			if train(s, r) == "":
				m = money[s]
				break

	# évolution des bâtiments : caserne et usine d'abord, puis raffinerie et tourelles
	if t > L.core * 0.45 and m > 500:
		for tt in ["caserne", "usine", "raffinerie", "tourelle"]:
			var nn: int = niv[s][tt] + 1
			if nn > 3 or (nn == 3 and A.l == "facile") or (tt == "tourelle" and c.call("tourelle") < 2): continue
			if m >= evol_cout(tt, nn) + (250 if nn == 2 else 500) and evolue(s, tt) == "":
				m = money[s]
				break

	# niveaux du Noyau et ultime
	if lv[s] < 3 and c.call("usine") > 0 and t > (L.core * 0.8 if lv[s] < 2 else L.core + 200):
		var k := "noyau2" if lv[s] < 2 else "noyau3"
		var y := why_not(s, k)
		if y == "":
			train(s, k)
			m = money[s]
		elif y == "Lumen insuffisant": reserve = maxf(reserve, CORE[k].cost * 0.8)
	if ult_ready(s):
		var bb = null
		var bv := 0.0
		for q in A.seenB.values():
			var v := 0.0
			for p in A.seenB.values():
				if p.s == q.s and hyp(p.x - q.x, p.y - q.y) < 5: v += 700.0 if p.t == "noyau" else float(T[p.t].cost)
			if v > bv:
				bv = v
				bb = q
		if bb != null and bv >= 2200: ult_fire(s, bb.x, bb.y)

	# troupes : composition adaptée à ce qui a été aperçu
	var val := 0.0
	for u in mine: val += T[u.t].cost
	var inf := 1.0
	var veh := 1.0
	var air := 0.0
	for id in A.seen:
		var q: Dictionary = T[A.seen[id].t]
		if q.b == 0 and q.w != "":
			if q.arm == "inf": inf += q.cost
			if q.arm == "veh": veh += q.cost
			if q.arm == "air": air += q.cost
	var tot := inf + veh + air
	if reserve > 0 and val < 500 + t * 0.8: reserve *= 0.0 if val < 250 else 0.5
	for b in blds:
		if b.prog < 1 or b.q.size() > 1: continue
		var k = null
		if b.t == "caserne":
			var w3: float
			if U3 == "pirate": w3 = 0.7 * veh / tot if c.call(U3) < 2 else 0.0
			else: w3 = 0.9 if c.call(U3) < 8 else 0.3
			k = _pick(s, [[U1, 0.8 + inf / tot + (2.0 if T[U1].air == 1 else 0.0) * air / tot], ["percerail", 0.5 + 1.6 * veh / tot + (0.6 if T[U1].air == 1 else 2.4) * air / tot], [U3, w3]])
		if b.t == "usine":
			k = _pick(s, [[MO, 0.6 + 0.5 * inf / tot if c.call(MO) < 5 else 0.1], ["char", 1.1], ["frelon", 0.6 if t > 260 else 0.0], ["mortier", 0.7 if c.call("mortier") < 3 else 0.0]])
		if k != null and m - reserve >= T[k].cost and train(s, k) == "": m = money[s]

	# sabotage : repérer et réparer chez soi, envoyer le commando chez l'ennemi une fois par partie
	for b in ents:
		if b.s == s and b.isb and b.sab == 1 and b.fix <= 0 and rnd() < LEVELS[A.l].think / 12.0: fixer(s, b.id)
	var cmd = commando(s)
	if cmd != null and sab_fait[s] == 0 and t > 240 and cmd.o.k != "sab" and cmd.o.k != "poi":
		var but = null
		var note := -1.0
		for id in A.seenB:
			var e = map.get(id)
			if e == null or e.s == s or e.prog < 1: continue
			var v: float = {"usine": 4.0, "caserne": 3.0, "noyau": 2.5, "raffinerie": 2.0, "tourelle": 0.2}[e.t] + rnd()
			if v > note:
				note = v
				but = e
		if but != null:
			cmd.g = 8
			order(s, [cmd.id], "sab", 0, 0, but.id)
	if cmd != null and cmd.o.k != "sab" and cmd.o.k != "poi" and t > A.get("poi_t", 170.0):
		A["poi_t"] = t + 200.0 + rnd() * 120.0
		var meilleur := -1
		var md := 1e9
		for i in pois.size():
			var q := hyp(pois[i].x - cmd.x, pois[i].y - cmd.y)
			if pois[i].etat == 0 and q < md:
				md = q
				meilleur = i
		if meilleur >= 0:
			cmd.g = 8
			order(s, [cmd.id], "poi", pois[meilleur].x, pois[meilleur].y, meilleur)
	if cmd != null and cmd.g == 8 and cmd.o.k != "sab" and cmd.o.k != "poi" and sab_fait[s] == 1: cmd.g = 0
	if cmd != null and cmd.o.k == "sab" and t - cmd.lh < 1.0 and capa_ready(s):
		var a2 := atan2(cmd.y - me.y, cmd.x - me.x) + PI / 2
		capa_fire(s, cmd.x + cos(a2) * 8, cmd.y + sin(a2) * 8)
	var sc = null
	for u in mine:
		if u.g == 9: sc = u
	var E: PackedByteArray = expl[s]
	var hid: Array = fields.filter(func(f): return E[int(f.y) * N + int(f.x)] == 0 and hyp(f.x - foe.x, f.y - foe.y) > 14)
	hid.sort_custom(func(a, b): return hyp(a.x - me.x, a.y - me.y) < hyp(b.x - me.x, b.y - me.y))
	if sc == null and not hid.is_empty() and t > 25:
		for typ in ["explo", MO, U1]:
			for u in mine:
				if u.t == typ and u.g == 0:
					sc = u
					break
			if sc != null: break
		if sc != null:
			sc.g = 9
			sc.o = _o("idle")
	if sc != null:
		if hid.is_empty():
			sc.g = 0
			order(s, [sc.id], "move", me.x, me.y)
		elif sc.o.k == "idle": order(s, [sc.id], "move", hid[0].x, hid[0].y)

	# défense
	var alert = null
	for e in ents:
		if e.s == s and (e.isb or e.t == "drone") and t - e.lh < 3 and e.lxy:
			alert = e
			if e.isb: break
	var pool: Array = mine.filter(func(u): return u.g == 0)
	var atk: Array = mine.filter(func(u): return u.g == 1)
	if alert != null:
		var ids: Array = []
		for u in pool:
			if u.o.k == "idle" and u.tg == 0: ids.append(u.id)
		if not ids.is_empty(): order(s, ids, "amove", alert.lx, alert.ly)
		if alert.isb and A.l != "facile":
			var th := 0.0
			for e in ents:
				if e.s != s and T[e.t].w != "" and not e.isb and hyp(e.x - alert.x, e.y - alert.y) < 10: th += T[e.t].cost
			if th > 500:
				var back: Array = []
				for u in atk:
					if u.tg == 0:
						u.g = 0
						back.append(u.id)
				if not back.is_empty(): order(s, back, "amove", alert.lx, alert.ly)
	else:
		var a := atan2(foe.y - me.y, foe.x - me.x)
		var gx: float = me.x + cos(a) * 6
		var gy: float = me.y + sin(a) * 6
		var ids: Array = []
		for u in pool:
			if u.o.k == "idle" and u.tg == 0 and hyp(u.x - gx, u.y - gy) > 8: ids.append(u.id)
		if not ids.is_empty(): order(s, ids, "amove", gx, gy)

	# avant-postes : un détachement va prendre le plus proche qui n'est pas à nous, puis rentre dans le rang
	var det: Array = mine.filter(func(u): return u.g == 3)
	var but := -1
	var dbut := 1e9
	for i in postes.size():
		var P: Dictionary = postes[i]
		if P.s == s: continue
		var dm := hyp(P.x - me.x, P.y - me.y)
		if dm < dbut and dm < hyp(P.x - foe.x, P.y - foe.y) * 1.25:
			dbut = dm
			but = i
	if but < 0 or alert != null:
		for u in det: u.g = 0
	else:
		if det.size() < 3 and t > 90 and pool.size() >= 6:
			var prix := 0.0
			for u in pool:
				if prix > 1300 or u.t == "explo": continue
				u.g = 3
				det.append(u)
				prix += T[u.t].cost
			pool = mine.filter(func(u): return u.g == 0)
		var ids3: Array = []
		for u in det:
			if u.tg == 0 and (u.o.k == "idle" or hyp(u.o.get("x", u.x) - postes[but].x, u.o.get("y", u.y) - postes[but].y) > 5) and hyp(u.x - postes[but].x, u.y - postes[but].y) > 4.4: ids3.append(u.id)
		if not ids3.is_empty(): order(s, ids3, "amove", postes[but].x, postes[but].y + 3.4)
	for i in postes.size():
		if postes[i].s == s and postes[i].lv < (1 if A.l == "facile" else 3) and money[s] > POSTE_DEF[postes[i].lv].c + 900: poste_defense(s, i)

	# offensive par vagues
	var pv := 0.0
	var av := 0.0
	for u in pool: pv += T[u.t].cost
	for u in atk: av += T[u.t].cost
	var big := 1 + (n - 2) * BIG
	var need := minf(6500.0, (L.base + A.wave * L.grow) * big)
	var full: bool = pop(s) >= CAP - 5 or res[s] < 3
	if alert == null and t > L.first * big and (pv >= need or full) and not (not atk.is_empty() and av > A.gv * 0.6 and pv < need):
		var tous: Array = []
		for u in pool:
			u.g = 1
			tous.append(u.id)
		for u in atk: tous.append(u.id)
		A.gv = pv + av
		A.wave += 1
		var au_hasard := false
		if n > 2:
			var pw: Array = []
			for i in n: pw.append(0.0)
			for e in ents:
				if e.hp > 0: pw[e.s] += T[e.t].cost
			var top := -1
			for i in n:
				if dead[i] == 0 and (top < 0 or pw[i] > pw[top]): top = i
			var somme := 0.0
			var nr := 0
			for i in n:
				if i != top and dead[i] == 0:
					somme += pw[i]
					nr += 1
			var avg := somme / maxi(1, nr)
			if top != s and nr > 1 and pw[top] > avg * 1.35:
				if A.foe != top: ev.append({"k": "pact", "s": s, "v": top})
				A.foe = top
			elif rnd() < 0.5:
				A.foe = -1
				au_hasard = true
		var g: Dictionary = foe if au_hasard else _cible_ia(A, s, me, foe)
		if not tous.is_empty(): order(s, tous, "amove", g.x, g.y)
		ev.append({"k": "wave", "s": s})
	elif not atk.is_empty():
		if av < A.gv * 0.3 and A.seenB.size() > 2 and A.l != "facile":
			var ids: Array = []
			for u in atk:
				u.g = 0
				ids.append(u.id)
			order(s, ids, "move", me.x, me.y)
		else:
			var idle: Array = atk.filter(func(u): return u.o.k == "idle" and u.tg == 0)
			if not idle.is_empty() and A.foe >= 0:
				var g := _cible_ia(A, s, idle[0], foe)
				order(s, idle.map(func(u): return u.id), "amove", g.x, g.y)
	# raid de motos sur l'économie adverse
	if A.l != "facile" and t > 240 and t > A.raid and A.foe >= 0:
		var mo: Array = pool.filter(func(u): return u.t == MO)
		if mo.size() >= 3:
			A.raid = t + 150
			var f: Dictionary = fields[A.foe]
			for u in mo: u.g = 1
			order(s, mo.map(func(u): return u.id), "amove", f.x, f.y)
	# impulsion IEM sur un groupe serré
	if emp_ready(s) and A.l != "facile":
		for e in ents:
			if e.s != s and T[e.t].w != "" and sees(s, e):
				var k := 0.0
				for f in near(e, 4.0):
					if f.s != s and T[f.t].w != "" and hyp(f.x - e.x, f.y - e.y) < 4: k += T[f.t].cost
				if k >= 1100:
					var proche := false
					for u in mine:
						if hyp(u.x - e.x, u.y - e.y) < 9: proche = true
					if proche:
						emp_fire(s, e.x, e.y)
						break
