class_name Ville
extends RefCounted
# Villes désaffectées : immeubles en ruine générés par le code (béton fissuré, tôle, vitres, quelques fenêtres encore allumées).
# Tout un quartier est fondu en un seul objet pour rester léger à afficher.

const SOLS := "res://tiers/ph/sol/"
const LUEURS := [Color(1.0, 0.72, 0.35), Color(0.2, 0.9, 1.0), Color(1.0, 0.2, 0.6)]
const MOTS := ["HÔTEL", "BAR", "NOVA", "24H", "RAMEN", "KARAOKÉ", "LÉMAN", "MOTEL", "GARAGE", "PHARMA"]

static var _mats: Array = []

static func mats() -> Array:
	if _mats.is_empty():
		var beton := StandardMaterial3D.new()
		beton.albedo_texture = load(SOLS + "cracked_concrete_wall_diff_1k.jpg")
		beton.normal_enabled = true
		beton.normal_texture = load(SOLS + "cracked_concrete_wall_nor_gl_1k.jpg")
		beton.albedo_color = Color(0.36, 0.37, 0.45)
		beton.uv1_triplanar = true
		beton.uv1_world_triplanar = true
		beton.uv1_scale = Vector3(0.13, 0.13, 0.13)
		beton.roughness = 0.9
		var tole := StandardMaterial3D.new()
		tole.albedo_texture = load(SOLS + "corrugated_iron_02_diff_1k.jpg")
		tole.normal_enabled = true
		tole.normal_texture = load(SOLS + "corrugated_iron_02_nor_gl_1k.jpg")
		tole.uv1_triplanar = true
		tole.uv1_world_triplanar = true
		tole.uv1_scale = Vector3(0.4, 0.4, 0.4)
		tole.metallic = 0.6
		tole.roughness = 0.55
		var verre := StandardMaterial3D.new()
		verre.albedo_color = Color(0.02, 0.03, 0.05)
		verre.metallic = 0.4
		verre.roughness = 0.12
		_mats = [beton, tole, verre]
		for c in LUEURS:
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 2.4
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mats.append(m)
	return _mats

var st: Array = []
var alea: RandomNumberGenerator

func _init(a: RandomNumberGenerator) -> void:
	alea = a
	for i in 6:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append(s)

func boite(mat: int, taille: Vector3, centre: Vector3, lacet := 0.0) -> void:
	var b := BoxMesh.new()
	b.size = taille
	(st[mat] as SurfaceTool).append_from(b, 0, Transform3D(Basis(Vector3.UP, lacet), centre))

func cylindre(mat: int, rayon: float, haut: float, centre: Vector3, couche := false) -> void:
	var c := CylinderMesh.new()
	c.top_radius = rayon
	c.bottom_radius = rayon
	c.height = haut
	c.radial_segments = 8
	c.rings = 1
	var b := Basis(Vector3.FORWARD, PI / 2) if couche else Basis()
	(st[mat] as SurfaceTool).append_from(c, 0, Transform3D(b, centre))

# Un immeuble en ruine : `larg` de côté, `etages` niveaux, posé en `p` (centre au sol).
func immeuble(p: Vector3, larg: float, etages: int, lacet: float) -> void:
	var he := 2.3
	var haut := etages * he
	var b := Basis(Vector3.UP, lacet)
	boite(0, Vector3(larg, haut, larg), p + Vector3(0, haut / 2, 0), lacet)
	# socle et rez-de-chaussée : rideaux de tôle baissés, auvent
	boite(0, Vector3(larg * 1.06, 0.5, larg * 1.06), p + Vector3(0, 0.25, 0), lacet)
	var cf := alea.randi() % 4
	for cote in 4:
		var bc := Basis(Vector3.UP, lacet + cote * PI / 2)
		boite(1, Vector3(larg * 0.6, 1.5, 0.08), p + bc * Vector3(0, 1.25, larg / 2 + 0.02), lacet + cote * PI / 2)
		if cote == cf: boite(3 + alea.randi() % 3, Vector3(larg * 0.66, 0.1, 0.1), p + bc * Vector3(0, 2.1, larg / 2 + 0.12), lacet + cote * PI / 2)
		# piliers d'angle
		boite(0, Vector3(0.26, haut, 0.26), p + bc * Vector3(larg / 2, haut / 2, larg / 2), lacet)
	for e in range(1, etages + 1): boite(0, Vector3(larg * 1.05, 0.16, larg * 1.05), p + Vector3(0, e * he, 0), lacet)
	# sommet éventré : pans de mur en escalier, dalle à nu, fers à béton
	var sx := 1.0 if alea.randf() < 0.5 else -1.0
	var sz := 1.0 if alea.randf() < 0.5 else -1.0
	var h1 := he * alea.randf_range(0.9, 1.9)
	boite(0, Vector3(larg, h1, 0.3), p + b * Vector3(0, haut + h1 / 2, sz * (larg / 2 - 0.15)), lacet)
	boite(0, Vector3(0.3, h1 * 0.7, larg * 0.7), p + b * Vector3(sx * (larg / 2 - 0.15), haut + h1 * 0.35, sz * larg * 0.15), lacet)
	boite(0, Vector3(larg * 0.45, h1 * 0.45, 0.3), p + b * Vector3(-sx * larg * 0.27, haut + h1 * 0.22, -sz * (larg / 2 - 0.15)), lacet)
	boite(0, Vector3(larg * 0.55, 0.14, larg * 0.5), p + b * Vector3(sx * larg * 0.2, haut + h1 * 0.62, sz * larg * 0.22), lacet + 0.04)
	for k in 5:
		var q: Vector3 = b * Vector3(alea.randf_range(-0.45, 0.45) * larg, haut + h1 * alea.randf_range(0.5, 1.0), sz * (larg / 2 - 0.15))
		boite(1, Vector3(0.04, alea.randf_range(0.5, 1.1), 0.04), p + q + Vector3(0, 0.4, 0), lacet + alea.randf_range(-0.3, 0.3))
	# fenêtres : vitres noires, quelques-unes éclairées, quelques volets de tôle
	var nf := maxi(3, int(larg / 0.95))
	for e in range(1, etages):
		for cote in 4:
			var bc := Basis(Vector3.UP, lacet + cote * PI / 2)
			for k in nf:
				var r := alea.randf()
				if r < 0.1: continue
				var x := (k + 0.5) / nf * larg - larg / 2
				var c: Vector3 = p + bc * Vector3(x, e * he + 1.2, larg / 2 + 0.01)
				var mat := 2
				if r < 0.17: mat = 3 + alea.randi() % 3
				elif r < 0.3: mat = 1
				boite(mat, Vector3(larg / nf * 0.55, 1.0, 0.06), c, lacet + cote * PI / 2)
				if r > 0.86: boite(0, Vector3(larg / nf * 0.7, 0.08, 0.34), c + bc * Vector3(0, -0.6, 0.16), lacet + cote * PI / 2)
	# escalier de secours en zigzag sur une façade
	if etages >= 3 and alea.randf() < 0.7:
		var bc := Basis(Vector3.UP, lacet + (cf + 1) * PI / 2)
		for e in range(1, etages):
			boite(1, Vector3(larg * 0.5, 0.06, 0.6), p + bc * Vector3(0, e * he + 0.2, larg / 2 + 0.34), lacet + (cf + 1) * PI / 2)
			boite(1, Vector3(larg * 0.5, 0.05, 0.05), p + bc * Vector3(0, e * he + 1.1, larg / 2 + 0.62), lacet + (cf + 1) * PI / 2)
			var esc := BoxMesh.new()
			esc.size = Vector3(0.1, 0.06, he * 1.25)
			var sens := 1.0 if e % 2 == 0 else -1.0
			(st[1] as SurfaceTool).append_from(esc, 0, Transform3D(bc * Basis(Vector3.RIGHT, sens * 1.05) , p + bc * Vector3(sens * larg * 0.2, e * he - he / 2 + 0.2, larg / 2 + 0.34)))
	# toit : citerne, bloc technique, antenne, tuyau le long de la façade
	if alea.randf() < 0.55:
		var pc: Vector3 = p + b * Vector3(-sx * larg * 0.22, haut + 0.95, -sz * larg * 0.05)
		cylindre(1, 0.55, 1.1, pc)
		for k in 3: boite(1, Vector3(0.06, 0.5, 0.06), pc + Vector3(cos(k * 2.1) * 0.4, -0.75, sin(k * 2.1) * 0.4), 0.0)
	if alea.randf() < 0.6: boite(1, Vector3(0.9, 0.6, 0.7), p + b * Vector3(-sx * larg * 0.2, haut + 0.4, -sz * larg * 0.3), lacet)
	if alea.randf() < 0.5: boite(1, Vector3(0.07, 3.2, 0.07), p + b * Vector3(sx * larg * 0.3, haut + h1 + 1.2, sz * (larg / 2 - 0.15)), lacet)
	cylindre(1, 0.07, haut, p + b * Vector3(-sx * (larg / 2 + 0.1), haut / 2, sz * larg * 0.3))

# Un reste de mur ou un abri de tôle, pour les cases isolées.
func debris(p: Vector3, lacet: float) -> void:
	if alea.randf() < 0.75:
		var h := alea.randf_range(1.4, 3.4)
		boite(0, Vector3(1.9, h, 0.32), p + Vector3(0, h / 2, 0), lacet)
		boite(0, Vector3(0.32, h * 0.6, 1.3), p + Basis(Vector3.UP, lacet) * Vector3(0.8, h * 0.3, 0.6), lacet)
	else:
		boite(1, Vector3(1.8, 1.7, 1.5), p + Vector3(0, 0.85, 0), lacet)
		boite(1, Vector3(2.1, 0.08, 1.8), p + Vector3(0, 1.75, 0), lacet + 0.05)

func enseigne_verticale(p: Vector3, haut: float, coul: int) -> void:
	boite(3 + coul, Vector3(0.14, haut, 0.5), p + Vector3(0, haut / 2, 0), alea.randf() * TAU)

func termine() -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var k := 0
	var m := mats()
	for i in 6:
		var avant := mesh.get_surface_count()
		(st[i] as SurfaceTool).commit(mesh)
		if mesh.get_surface_count() > avant:
			mesh.surface_set_material(k, m[i])
			k += 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi
