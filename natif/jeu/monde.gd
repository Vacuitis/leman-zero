class_name Monde
extends Node3D
# Le décor d'une partie : ciel, lumière, relief, eau, rochers, végétation, épaves, gisements de lumen, voile sur les zones non vues.

const E := 2.0            # mètres par case
const PH := "res://tiers/ph/modeles/"
const SOLS := "res://tiers/ph/sol/"
const ROCHERS := ["moon_rock_01", "moon_rock_02", "moon_rock_03", "moon_rock_04", "moon_rock_05", "moon_rock_06", "moon_rock_07", "rock_07", "rock_09", "namaqualand_boulder_04"]
const CYAN := Color(0.1, 0.95, 1.0)

var S: Sim
var N := 72
var env: Environment
var soleil: DirectionalLight3D
var hc := PackedFloat32Array()
var mat_sol: ShaderMaterial
var mat_eau: ShaderMaterial
var img_brume: Image
var tex_brume: Array = []
var i_brume := 0
var t_brume := 1.0
var decor: Array = []          # {n: Node3D, i: case} encore cachés par le voile
var decor_case := {}           # case -> [Node3D]
var mm_cristal: MultiMesh
var cristal_de := {}           # case -> [indices]
var cristal_xf := {}           # indice -> Transform3D
var cristal_v := PackedFloat32Array()
var modeles := {}
var alea := RandomNumberGenerator.new()
var kit: Kit
var qualite := 2
var lieux: Array = []
var ville := PackedByteArray()      # 1 = case de ville en ruine (prise sur les zones rocheuses)
var quartiers: Array = []

func prepare(sim: Sim) -> void:
	S = sim
	N = S.N
	alea.seed = S.graine + 77
	kit = Kit.new("res://tiers/tps/level/geometry/models/props.glb")
	_ambiance()
	_villes()
	_hauteurs()
	_terrain()
	_eau()
	_decor()
	_cristaux()
	_lieux()
	_quartiers()
	_horizon()
	maj_brouillard(true)

# ---------- repères ----------
func h(x: float, y: float) -> float:
	var fx := x - 0.5
	var fy := y - 0.5
	var x0 := int(floor(fx))
	var y0 := int(floor(fy))
	var tx := smoothstep(0.2, 0.8, fx - x0)
	var ty := smoothstep(0.2, 0.8, fy - y0)
	return lerpf(lerpf(_hc(x0, y0), _hc(x0 + 1, y0), tx), lerpf(_hc(x0, y0 + 1), _hc(x0 + 1, y0 + 1), tx), ty)

func _hc(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= N or y >= N: return 3.4 + 1.6 * sin(x * 0.7) * cos(y * 0.6)
	return hc[y * N + x]

func _ter(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= N or y >= N: return 1
	return S.ter[y * N + x]

# Position dans le monde d'un point de la carte (en cases).
func w(x: float, y: float, dessus := 0.0) -> Vector3:
	return Vector3((x - N / 2.0) * E, maxf(h(x, y), -0.3) + dessus, (y - N / 2.0) * E)

func case_de(p: Vector3) -> Vector2:
	return Vector2(p.x / E + N / 2.0, p.z / E + N / 2.0)

# ---------- ciel et lumière ----------
func _ambiance() -> void:
	env = Environment.new()
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.02, 0.025, 0.06)
	ciel.sky_horizon_color = Color(0.16, 0.09, 0.24)
	ciel.ground_bottom_color = Color(0.02, 0.02, 0.04)
	ciel.ground_horizon_color = Color(0.16, 0.09, 0.24)
	var sky := Sky.new()
	sky.sky_material = ciel
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.60, 0.74)
	env.ambient_light_energy = 2.3
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.65
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.20, 0.40)
	env.fog_light_energy = 1.0
	env.fog_density = 0.004
	env.fog_height = 0.6
	env.fog_height_density = 0.12
	env.fog_sky_affect = 0.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.14
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	soleil = DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-50, 140, 0)
	soleil.light_color = Color(0.66, 0.76, 1.0)
	soleil.light_energy = 2.8
	soleil.shadow_enabled = true
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	soleil.directional_shadow_max_distance = 120.0
	soleil.shadow_blur = 1.5
	add_child(soleil)

# ---------- relief ----------
func _hauteurs() -> void:
	hc.resize(N * N)
	var br := FastNoiseLite.new()
	br.seed = S.graine
	br.frequency = 0.11
	for y in N:
		for x in N:
			var t := S.ter[y * N + x]
			var v := 0.0
			if t == 1 and ville[y * N + x] == 1: v = 0.32
			elif t == 1: v = 2.3 + (br.get_noise_2d(x, y) + 1.0) * 1.3
			elif t == 2: v = -1.1
			else: v = br.get_noise_2d(x * 2.3, y * 2.3) * 0.10
			hc[y * N + x] = v

func _tex(n: String) -> Texture2D:
	return load(SOLS + n) as Texture2D

func _terrain() -> void:
	mat_sol = ShaderMaterial.new()
	mat_sol.shader = load("res://jeu/terrain.gdshader")
	mat_sol.set_shader_parameter("sol_a", _tex("mud_cracked_dry_riverbed_002_diff_2k.jpg"))
	mat_sol.set_shader_parameter("sol_n", _tex("mud_cracked_dry_riverbed_002_nor_gl_2k.jpg"))
	mat_sol.set_shader_parameter("roc_a", _tex("dark_rock_02_diff_2k.jpg"))
	mat_sol.set_shader_parameter("roc_n", _tex("dark_rock_02_nor_gl_2k.jpg"))
	mat_sol.set_shader_parameter("bruit", load("res://tex/bruit.png"))
	mat_sol.set_shader_parameter("ville_a", _tex("dirty_concrete_diff_1k.jpg"))
	mat_sol.set_shader_parameter("taille", N * E)
	var bord := 10
	var pas := 12
	var c0 := -bord
	while c0 < N + bord:
		var r0 := -bord
		while r0 < N + bord:
			_dalle(c0, r0, mini(pas, N + bord - c0), mini(pas, N + bord - r0))
			r0 += pas
		c0 += pas

func _dalle(cx: int, cy: int, lx: int, ly: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := lx * 2 + 1
	var ny := ly * 2 + 1
	for j in ny:
		for i in nx:
			var x := cx + i * 0.5
			var y := cy + j * 0.5
			var hh := h(x, y)
			var e := 0.25
			var n := Vector3(h(x - e, y) - h(x + e, y), 2 * e * E, h(x, y - e) - h(x, y + e)).normalized()
			var roc := 0.0
			var eau := 0.0
			var vil := 0.0
			for d in [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
				var qx := int(floor(x + d.x))
				var qy := int(floor(y + d.y))
				var tt := _ter(qx, qy)
				if tt == 1 and qx >= 0 and qy >= 0 and qx < N and qy < N and ville[qy * N + qx] == 1: vil += 0.25
				elif tt == 1: roc += 0.25
				if tt == 2: eau += 0.25
			roc = maxf(roc, clampf(hh / 2.2, 0.0, 1.0))
			st.set_color(Color(roc, clampf(eau + clampf(-hh * 1.5, 0.0, 1.0), 0.0, 1.0), vil, 1))
			st.set_normal(n)
			st.add_vertex(Vector3((x - N / 2.0) * E, hh, (y - N / 2.0) * E))
	for j in ny - 1:
		for i in nx - 1:
			var a := j * nx + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + nx)
			st.add_index(a + 1); st.add_index(a + nx + 1); st.add_index(a + nx)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat_sol
	add_child(mi)

func _eau() -> void:
	mat_eau = ShaderMaterial.new()
	mat_eau.shader = load("res://jeu/eau.gdshader")
	mat_eau.set_shader_parameter("bruit", load("res://tex/bruit.png"))
	mat_eau.set_shader_parameter("taille", N * E)
	var im := Image.create(N, N, false, Image.FORMAT_L8)
	for y in N:
		for x in N: im.set_pixel(x, y, Color.WHITE if _ter(x, y) == 2 else Color.BLACK)
	im.resize(N * 4, N * 4, Image.INTERPOLATE_CUBIC)
	mat_eau.set_shader_parameter("rive", ImageTexture.create_from_image(im))
	var p := PlaneMesh.new()
	p.size = Vector2((N + 20) * E, (N + 20) * E)
	var mi := MeshInstance3D.new()
	mi.mesh = p
	mi.material_override = mat_eau
	mi.position.y = -0.42
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ---------- modèles de décor ----------
func _boite(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		if acc.is_empty(): acc.append(a)
		else: acc[0] = (acc[0] as AABB).merge(a)
	for c in n.get_children():
		if c is Node3D: _boite(c, xf * (c as Node3D).transform, acc)

func _ombres(n: Node, oui: bool) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if oui else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _ombres(c, oui)

var _sombres := {}
func _assombrit(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D:
				if not _sombres.has(m):
					var d: StandardMaterial3D = m.duplicate()
					d.albedo_color = Color(0.42, 0.42, 0.50)
					_sombres[m] = d
				mi.set_surface_override_material(i, _sombres[m])
	for c in n.get_children(): _assombrit(c)

# Copie d'un modèle Poly Haven, mise à la taille voulue (plus grande dimension horizontale, en mètres), posée au sol.
# Le décor photoréaliste est très détaillé : vu de haut, on bascule plus tôt vers ses versions allégées.
func _detail(n: Node, biais: float) -> void:
	if n is GeometryInstance3D: (n as GeometryInstance3D).lod_bias = biais
	for c in n.get_children(): _detail(c, biais)

func modele(nom: String, taille: float, ombre := false) -> Node3D:
	if not modeles.has(nom):
		var sc := load(PH + nom + "/" + nom + ".gltf") as PackedScene
		var n: Node3D = sc.instantiate()
		var acc: Array = []
		_boite(n, Transform3D(), acc)
		modeles[nom] = [sc, acc[0]]
		n.free()
	var a: AABB = modeles[nom][1]
	var m: Node3D = (modeles[nom][0] as PackedScene).instantiate()
	var e := taille / maxf(a.size.x, a.size.z)
	m.scale = Vector3.ONE * e
	m.position = Vector3(-a.get_center().x * e, -a.position.y * e, -a.get_center().z * e)
	_ombres(m, ombre)
	_detail(m, 0.4)
	if nom.begins_with("moon_rock"): _assombrit(m)
	var r := Node3D.new()
	r.add_child(m)
	return r

# Modèle fabriqué pour le jeu (tiers/meshy). `taille` = largeur au sol, ou hauteur si `en_hauteur`. `socle` : part de la hauteur enterrée.
var _vifs := {}
func meshy(nom: String, taille: float, en_hauteur := false, socle := 0.0, ombre := true) -> Node3D:
	var cle := "meshy:" + nom
	if not modeles.has(cle):
		var sc := load("res://tiers/meshy/" + nom + ".glb") as PackedScene
		var n: Node3D = sc.instantiate()
		var acc: Array = []
		_boite(n, Transform3D(), acc)
		modeles[cle] = [sc, acc[0]]
		n.free()
	var a: AABB = modeles[cle][1]
	var m: Node3D = (modeles[cle][0] as PackedScene).instantiate()
	var e := taille / (a.size.y if en_hauteur else maxf(a.size.x, a.size.z))
	m.scale = Vector3.ONE * e
	m.position = Vector3(-a.get_center().x * e, -a.position.y * e - a.size.y * e * socle, -a.get_center().z * e)
	_ombres(m, ombre)
	_detail(m, 0.45)
	_vif(m)
	var r := Node3D.new()
	r.add_child(m)
	r.set_meta("haut", a.size.y * e * (1.0 - socle))
	return r

# Les couleurs du modèle éclairent un peu par elles-mêmes, pour rester lisibles la nuit.
func _vif(n: Node, force := 0.3) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m0 := mi.mesh.surface_get_material(i)
			if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture != null:
				if not _vifs.has(m0):
					var d: StandardMaterial3D = m0.duplicate()
					d.emission_enabled = true
					d.emission = Color.BLACK
					d.emission_texture = d.albedo_texture
					d.emission_energy_multiplier = force
					# carte de lumière fabriquée par outils/emi.py : néons, yeux et flammes brillent, le reste à peine
					var ch_emi: String = d.albedo_texture.resource_path.get_basename() + "_emi.webp"
					if ResourceLoader.exists(ch_emi):
						d.emission_texture = load(ch_emi)
						d.emission_energy_multiplier = 2.4
					_vifs[m0] = d
				mi.set_surface_override_material(i, _vifs[m0])
	for c in n.get_children(): _vif(c, force)

func _pose(n: Node3D, x: float, y: float, enfonce := 0.0, cache := true) -> void:
	n.position = w(x, y, -enfonce)
	n.rotation.y = alea.randf() * TAU
	add_child(n)
	var i := clampi(int(y), 0, N - 1) * N + clampi(int(x), 0, N - 1)
	if not decor_case.has(i): decor_case[i] = []
	decor_case[i].append(n)
	if cache:
		n.visible = false
		decor.append({"n": n, "i": i})

const EPAVES := [["bateau1", 7.5, 0.06], ["epave_camion", 6.0, 0.04], ["epave_char", 5.0, 0.0], ["bateau2", 6.5, 0.08], ["citerne", 4.0, 0.05], ["epave_voiture", 4.2, 0.0]]

func _decor() -> void:
	var loin := func(x: int, y: int, d: float) -> bool:
		for q in S.start:
			if Sim.hyp(q.x - x, q.y - y) < d: return false
		return true
	var nb_roc := 0
	var nb_grand := 0
	for y in range(-3, N + 3):
		for x in range(-3, N + 3):
			var t := _ter(x, y)
			var dans := x >= 0 and y >= 0 and x < N and y < N
			var i := y * N + x
			if t == 1 and dans and ville[i] == 1: continue
			if t == 1:
				var bordure := _ter(x + 1, y) != 1 or _ter(x - 1, y) != 1 or _ter(x, y + 1) != 1 or _ter(x, y - 1) != 1
				var p := alea.randf()
				if (bordure and p < 0.20) or p < 0.035:
					if nb_roc > 320: continue
					nb_roc += 1
					var gros := alea.randf() < 0.25
					var r := modele(ROCHERS[alea.randi() % ROCHERS.size()], alea.randf_range(4.5, 7.0) if gros else alea.randf_range(2.2, 4.0), gros)
					_pose(r, x + alea.randf(), y + alea.randf(), 0.5, dans)
			elif t == 0 and dans:
				if S.crm[i] > 0: continue
				var p := alea.randf()
				var pres_roc := _ter(x + 1, y) == 1 or _ter(x - 1, y) == 1 or _ter(x, y + 1) == 1 or _ter(x, y - 1) == 1
				var pres_eau := _ter(x + 1, y) == 2 or _ter(x - 1, y) == 2 or _ter(x, y + 1) == 2 or _ter(x, y - 1) == 2
				if pres_eau and p < 0.5:
					for k in 1 + alea.randi() % 3: _pose(modele("fern_02" if alea.randf() < 0.6 else "shrub_03", alea.randf_range(0.9, 1.6)), x + alea.randf(), y + alea.randf(), 0.05)
				elif pres_roc and p < 0.16:
					_pose(modele(ROCHERS[alea.randi() % 7], alea.randf_range(0.6, 1.3)), x + alea.randf(), y + alea.randf(), 0.12)
				elif p < 0.045:
					for k in 1 + alea.randi() % 2: _pose(modele("shrub_03", alea.randf_range(1.0, 1.8)), x + alea.randf(), y + alea.randf(), 0.05)
				elif p < 0.057 and loin.call(x, y, 7.0):
					_pose(modele("quiver_tree_02", alea.randf_range(2.2, 3.4), true), x + 0.5, y + 0.5, 0.05)
				elif p < 0.063 and loin.call(x, y, 7.0):
					_pose(modele("tree_stump_01" if alea.randf() < 0.5 else "dead_tree_trunk_02", alea.randf_range(1.6, 3.2)), x + 0.5, y + 0.5, 0.1)
				elif p < 0.068 and loin.call(x, y, 7.0):
					_pose(modele("old_tyre" if alea.randf() < 0.5 else "Barrel_01", alea.randf_range(0.8, 1.1)), x + 0.5, y + 0.5, 0.03)
				elif p < 0.0705 and loin.call(x, y, 9.0) and nb_grand < 14:
					nb_grand += 1
					var q := alea.randi() % 3
					_pose(meshy(["pylone", "enseigne1", "enseigne2"][q], [9.0, 6.0, 6.5][q], true), x + 0.5, y + 0.5, 0.05)
	# Épaves : convois abandonnés au fond du lac.
	var n_epave := alea.randi() % 6
	for pr in S.props:
		var a: float = pr.a
		var d := Vector2(cos(a), sin(a))
		# une grosse épave par convoi : camion, char, voiture, bateaux échoués du Léman, citerne
		var genre: Array = EPAVES[n_epave % EPAVES.size()]
		n_epave += 1
		var ep := meshy(genre[0], genre[1], false, genre[2])
		_pose(ep, pr.x, pr.y, 0.0)
		ep.rotation.y = -a + alea.randf_range(-0.3, 0.3)
		_pose(modele("Barrel_01", 0.9), pr.x + d.y * 0.8, pr.y - d.x * 0.8, 0.02)
		_pose(modele("old_tyre", 1.0), pr.x - d.y * 0.9 + d.x, pr.y + d.x * 0.9, 0.02)
	# Lampadaires près des gisements : repères lumineux dans la nuit.
	for f in S.fields:
		var x: float = f.x + 2.5
		var y: float = f.y + 2.5
		if _ter(int(x), int(y)) != 0: continue
		var l := modele("street_lamp_01", 0.9)
		l.scale = Vector3.ONE * 1.5
		_pose(l, x, y, 0.0)
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.72, 0.4)
		o.light_energy = 3.0
		o.omni_range = 9.5
		o.add_to_group("lampes_deco")
		o.position = Vector3(0, 5.2, 0)
		l.add_child(o)
	print("décor : ", decor_case.size(), " cases garnies, ", nb_roc, " rochers")

# Retire le décor sous un bâtiment.
func degage(tx: int, ty: int, z: int) -> void:
	for y in range(ty, ty + z):
		for x in range(tx, tx + z):
			var i := y * N + x
			if decor_case.has(i):
				for n in decor_case[i]: (n as Node3D).queue_free()
				decor_case.erase(i)
	decor = decor.filter(func(d): return is_instance_valid(d.n) and not (d.n as Node).is_queued_for_deletion())

# ---------- villes désaffectées ----------
# Une zone rocheuse sur deux devient un quartier en ruine : même obstacle pour le jeu, autre décor.
func _villes() -> void:
	ville.resize(N * N)
	ville.fill(0)
	var vu := PackedByteArray()
	vu.resize(N * N)
	var rang := 0
	for i0 in N * N:
		if S.ter[i0] != 1 or vu[i0] == 1: continue
		var comp: Array = [i0]
		vu[i0] = 1
		var k := 0
		var bord := false
		while k < comp.size():
			var i: int = comp[k]
			k += 1
			var x := i % N
			var y := i / N
			if x < 2 or y < 2 or x > N - 3 or y > N - 3: bord = true
			for d in [1, -1, N, -N]:
				var j: int = i + d
				if j < 0 or j >= N * N or (d == 1 and x == N - 1) or (d == -1 and x == 0): continue
				if S.ter[j] == 1 and vu[j] == 0:
					vu[j] = 1
					comp.append(j)
		if comp.size() < 8 or comp.size() > 160 or bord: continue
		rang += 1
		if rang % 2 == 0: continue
		for i in comp: ville[i] = 1
		quartiers.append(comp)

func _quartiers() -> void:
	var n_ens := 0
	for comp in quartiers:
		var v := Ville.new(alea)
		var n_ruine := 0
		var n_objets := 0
		var pris := {}
		var cx := 0.0
		var cy := 0.0
		for i in comp:
			cx += i % N
			cy += i / N
		cx /= comp.size()
		cy /= comp.size()
		for i in comp:
			if pris.has(i): continue
			var x: int = i % N
			var y: int = i / N
			var bloc: bool = x < N - 1 and y < N - 1 and ville[i + 1] == 1 and ville[i + N] == 1 and ville[i + N + 1] == 1 and not pris.has(i + 1) and not pris.has(i + N) and not pris.has(i + N + 1)
			if bloc and alea.randf() < 0.75:
				for j in [i, i + 1, i + N, i + N + 1]: pris[j] = true
				var p := w(x + 1.0, y + 1.0)
				p.y = 0.3
				if n_ruine < 9 and alea.randf() < 0.8:
					# immeuble en ruine fabriqué (détaillé) : quelques-uns par quartier, le reste est généré
					n_ruine += 1
					var q := alea.randi() % 3
					var ru := meshy(["ruine1", "ruine2", "ruine3"][q], [11.0, 5.2, 9.0][q] * alea.randf_range(0.9, 1.15), q != 1, 0.03 if q == 1 else 0.0)
					ru.position = p - Vector3(0, 0.3, 0)
					ru.rotation.y = (alea.randi() % 4) * PI / 2 + alea.randf_range(-0.15, 0.15)
					ru.scale = Vector3(1.0, alea.randf_range(0.8, 1.3), 1.0)      # hauteurs variées, pour ne pas reconnaître trois fois le même immeuble
					ru.visible = false
					add_child(ru)
					decor.append({"n": ru, "i": i})
					continue
				v.immeuble(p, alea.randf_range(2.9, 3.5), 2 + alea.randi() % 3, alea.randf_range(-0.12, 0.12))
				if alea.randf() < 0.3: v.enseigne_verticale(p + Vector3(1.9, 1.5, 1.9), alea.randf_range(2.5, 4.5), alea.randi() % 3)
			else:
				pris[i] = true
				if alea.randf() < 0.45:
					var p := w(x + 0.5, y + 0.5)
					p.y = 0.3
					if n_objets < 7:
						# petite case de ville : une épave ou une citerne détaillée plutôt qu'un bloc gris
						n_objets += 1
						var k := alea.randi() % 3
						var ob := meshy(["epave_voiture", "citerne", "epave_camion"][k], [3.3, 3.0, 4.6][k] * alea.randf_range(0.9, 1.1))
						ob.position = p - Vector3(0, 0.3, 0)
						ob.rotation.y = alea.randf() * TAU
						ob.visible = false
						add_child(ob)
						decor.append({"n": ob, "i": i})
					else: v.debris(p, alea.randf() * TAU)
		var mi := v.termine()
		add_child(mi)
		mi.visible = false
		for k in 6: decor.append({"n": mi, "i": comp[(k * 7919) % comp.size()]})
		var o := OmniLight3D.new()
		o.light_color = Ville.LUEURS[quartiers.find(comp) % 3]
		o.light_energy = 3.0
		o.omni_range = 12.0
		o.add_to_group("lampes_deco")
		o.position = w(cx + 0.5, cy + 0.5, 5.0)
		mi.add_child(o)
		if n_ens < 6:
			n_ens += 1
			var l := Label3D.new()
			l.text = Ville.MOTS[alea.randi() % Ville.MOTS.size()]
			l.font_size = 120
			l.pixel_size = 0.009
			l.modulate = Ville.LUEURS[alea.randi() % 3] * 2.4
			l.shaded = false
			l.double_sided = true
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			l.position = w(cx + 0.5, cy + 0.5, 9.5)
			mi.add_child(l)

# Silhouettes de tours au-delà des bords de la carte : la ville morte à l'horizon.
func _horizon() -> void:
	for cote in 4:
		var v := Ville.new(alea)
		for k in 11:
			var u := (k + alea.randf()) / 11.0 * (N + 14) - 7
			var prof := alea.randf_range(5.0, 9.0)
			var x := u
			var y := -prof
			if cote == 1:
				x = N + prof; y = u
			elif cote == 2:
				x = u; y = N + prof
			elif cote == 3:
				x = -prof; y = u
			var p := Vector3((x - N / 2.0) * E, 2.6, (y - N / 2.0) * E)
			v.immeuble(p, alea.randf_range(5.0, 8.0), 5 + alea.randi() % 7, alea.randf_range(-0.2, 0.2))
		var mi := v.termine()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------- lieux gardés ----------
func _lieux() -> void:
	var violet := Color(0.7, 0.3, 1.0)
	for i in S.pois.size():
		var P: Dictionary = S.pois[i]
		var r := Node3D.new()
		r.add_child(meshy("grotte" if P.k == "grotte" else "hangar", 8.0, false, 0.04))
		var o := OmniLight3D.new()
		o.light_color = violet
		o.light_energy = 4.0
		o.omni_range = 8.5
		o.add_to_group("lampes_deco")
		o.position = Vector3(0, 2.6, 0)
		r.add_child(o)
		var l := Label3D.new()
		l.text = "LIEU GARDÉ"
		l.font_size = 110
		l.pixel_size = 0.008
		l.modulate = violet * 2.2
		l.shaded = false
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		l.position = Vector3(0, 5.6, 0)
		r.add_child(l)
		var fa := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.05
		cy.bottom_radius = 0.2
		cy.height = 30.0
		cy.radial_segments = 8
		var mf := StandardMaterial3D.new()
		mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mf.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mf.albedo_color = Color(violet.r, violet.g, violet.b, 0.35)
		cy.material = mf
		fa.mesh = cy
		fa.position = Vector3(0, 16, 0)
		fa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(fa)
		_pose(r, P.x, P.y, 0.0)
		r.rotation.y = 0.0
		lieux.append({"n": r, "lampe": o, "texte": l, "faisceau": mf, "etat": 0})

func maj_lieux(couleurs: Dictionary) -> void:
	for i in lieux.size():
		var P: Dictionary = S.pois[i]
		var L: Dictionary = lieux[i]
		if P.etat == L.etat: continue
		L.etat = P.etat
		var col: Color = couleurs[S.fac[P.s]]
		(L.lampe as OmniLight3D).light_color = col
		(L.texte as Label3D).text = "CONQUIS"
		if L.has("garde"): (L.garde as Node3D).visible = false
		(L.texte as Label3D).modulate = col * 2.2
		(L.faisceau as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.2)

# ---------- lumen ----------
func _cristaux() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = 0.22
	c.height = 1.0
	c.radial_segments = 5
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.35, 0.42)
	m.emission_enabled = true
	m.emission = CYAN
	m.emission_energy_multiplier = 2.6
	m.roughness = 0.15
	m.metallic = 0.4
	c.material = m
	mm_cristal = MultiMesh.new()
	mm_cristal.transform_format = MultiMesh.TRANSFORM_3D
	mm_cristal.mesh = c
	mm_cristal.instance_count = S.crl.size() * 3
	cristal_v.resize(N * N)
	var k := 0
	for i in S.crl:
		cristal_de[i] = []
		for j in 3:
			var x := (i % N) + alea.randf_range(0.15, 0.85)
			var y := (i / N) + alea.randf_range(0.15, 0.85)
			var hh := alea.randf_range(0.7, 1.9)
			var b := Basis.from_euler(Vector3(alea.randf_range(-0.35, 0.35), alea.randf() * TAU, alea.randf_range(-0.35, 0.35))).scaled(Vector3(1.6, hh, 1.6))
			cristal_xf[k] = Transform3D(b, w(x, y, hh * 0.4))
			cristal_de[i].append(k)
			k += 1
		cristal_v[i] = -1.0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm_cristal
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for f in S.fields:
		var o := OmniLight3D.new()
		o.light_color = CYAN
		o.light_energy = 2.2
		o.omni_range = 7.5
		o.add_to_group("lampes_deco")
		o.position = w(f.x, f.y, 2.2)
		add_child(o)
	maj_cristaux()

func maj_cristaux() -> void:
	var E0: PackedByteArray = S.expl[0]
	for i in S.crl:
		var v: float = clampf(S.cr[i] / maxf(1.0, S.crm[i]), 0.0, 1.0) if E0[i] == 1 else 0.0
		if absf(v - cristal_v[i]) < 0.08 and not (v == 0.0 and cristal_v[i] != 0.0): continue
		cristal_v[i] = v
		for k in cristal_de[i]:
			var t: Transform3D = cristal_xf[k]
			var e := 0.0 if v <= 0.0 else 0.35 + 0.65 * v
			mm_cristal.set_instance_transform(k, Transform3D(t.basis.scaled(Vector3(e, e, e)), t.origin - Vector3(0, (1 - e) * 0.5, 0)))

# ---------- voile sur les zones non vues ----------
func maj_brouillard(direct := false) -> void:
	var V: PackedByteArray = S.vis[0]
	var X: PackedByteArray = S.expl[0]
	var d := PackedByteArray()
	d.resize(N * N)
	for i in N * N: d[i] = 255 if V[i] == 1 else (120 if X[i] == 1 else 0)
	img_brume = Image.create_from_data(N, N, false, Image.FORMAT_L8, d)
	if tex_brume.is_empty():
		tex_brume = [ImageTexture.create_from_image(img_brume), ImageTexture.create_from_image(img_brume)]
	i_brume = 1 - i_brume
	(tex_brume[i_brume] as ImageTexture).update(img_brume)
	for m in [mat_sol, mat_eau]:
		m.set_shader_parameter("brume0", tex_brume[1 - i_brume])
		m.set_shader_parameter("brume1", tex_brume[i_brume])
		m.set_shader_parameter("melange", 1.0 if direct else 0.0)
	t_brume = 1.0 if direct else 0.0
	if not decor.is_empty():
		var reste: Array = []
		for q in decor:
			if X[q.i] == 1: (q.n as Node3D).visible = true
			else: reste.append(q)
		decor = reste

func _process(dt: float) -> void:
	if t_brume < 1.0:
		t_brume = minf(1.0, t_brume + dt * 4.0)
		mat_sol.set_shader_parameter("melange", t_brume)
		mat_eau.set_shader_parameter("melange", t_brume)

# La marée a déplacé les rives : on refait le relief.
func maree() -> void:
	for c in get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == mat_sol: c.queue_free()
	_hauteurs()
	_terrain()
