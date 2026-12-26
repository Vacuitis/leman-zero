extends Node3D
# Scène de démonstration de la version native : une base sous la pluie, des néons, des unités animées, un échange de tirs.

const TPS := "res://tiers/tps/"
const BLEU := Color(0.15, 0.55, 1.0)
const ROSE := Color(1.0, 0.12, 0.55)
const ORANGE := Color(1.0, 0.45, 0.08)
const CYAN := Color(0.1, 0.95, 1.0)
const VIOLET := Color(0.55, 0.2, 1.0)

var env: Environment
var cam: CamRTS
var soleil: DirectionalLight3D
var pluie_p: GPUParticles3D
var kit: Kit
var mat_sol: ShaderMaterial
var mat_trait := {}
var qualite := 2
var etiquette: Label
var b_qualite: Button
var t_mesure := 0.0
var n_mesure := 0
var auto := true
var t_boum := 3.0
var tex_rond: GradientTexture2D
var robots: Array[Robot] = []
var avance := false

func _ready() -> void:
	randomize()
	_ambiance()
	_sol()
	kit = Kit.new(TPS + "level/geometry/models/props.glb")
	_base()
	_unites()
	_pluie()
	cam = CamRTS.new()
	add_child(cam)
	_interface()
	_regle_qualite(2)
	if OS.get_environment("LZ_SHOT") != "":
		_capture()

# ---------- ambiance ----------
func _ambiance() -> void:
	env = Environment.new()
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.012, 0.014, 0.035)
	ciel.sky_horizon_color = Color(0.10, 0.05, 0.16)
	ciel.ground_bottom_color = Color(0.01, 0.01, 0.02)
	ciel.ground_horizon_color = Color(0.10, 0.05, 0.16)
	ciel.sky_energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = ciel
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.36, 0.62)
	env.ambient_light_energy = 1.1
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.3
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.14, 0.30)
	env.fog_light_energy = 1.0
	env.fog_density = 0.009
	env.fog_sky_affect = 0.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	avance = RenderingServer.get_current_rendering_method() == "forward_plus"
	if avance:
		# Rendu avancé : brume en volume traversée par les lumières, vrais reflets sur le sol mouillé, ombres de contact.
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.007
		env.volumetric_fog_albedo = Color(0.75, 0.8, 1.0)
		env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
		env.volumetric_fog_ambient_inject = 0.15
		env.volumetric_fog_length = 90.0
		env.volumetric_fog_anisotropy = 0.5
		env.fog_density = 0.003
		env.ssr_enabled = true
		env.ssr_max_steps = 56
		env.ssr_fade_in = 0.1
		env.ssr_fade_out = 2.0
		env.ssao_enabled = true
		env.ssao_intensity = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	soleil = DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-52, 140, 0)
	soleil.light_color = Color(0.55, 0.68, 1.0)
	soleil.light_energy = 1.7
	soleil.shadow_enabled = true
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	soleil.directional_shadow_max_distance = 110.0
	soleil.shadow_blur = 1.5
	add_child(soleil)
	tex_rond = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex_rond.gradient = g
	tex_rond.fill = GradientTexture2D.FILL_RADIAL
	tex_rond.fill_from = Vector2(0.5, 0.5)
	tex_rond.fill_to = Vector2(1.0, 0.5)
	tex_rond.width = 64
	tex_rond.height = 64

func _sol() -> void:
	mat_sol = ShaderMaterial.new()
	mat_sol.shader = load("res://jeu/sol.gdshader")
	var s := TPS + "level/textures/structure/set_asphalt_"
	mat_sol.set_shader_parameter("alb", load(s + "albedo.png"))
	mat_sol.set_shader_parameter("nrm", load(s + "normal.png"))
	mat_sol.set_shader_parameter("orm", load(s + "orm.png"))
	mat_sol.set_shader_parameter("bruit", load("res://tex/bruit.png"))
	# Le sol est découpé en dalles : chaque dalle peut recevoir ses propres lumières.
	var dalle := PlaneMesh.new()
	dalle.size = Vector2(10, 10)
	dalle.material = mat_sol
	var mm := MultiMesh.new()
	for i in range(-8, 8):
		for j in range(-8, 8):
			var m := MeshInstance3D.new()
			m.mesh = dalle
			m.position = Vector3(i * 10 + 5, 0, j * 10 + 5)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)

# ---------- décor ----------
func pose(nom: String, p: Vector3, lacet_deg := 0.0, ech := 1.0) -> Node3D:
	var n := kit.piece(nom)
	n.position = p
	n.rotation_degrees.y = lacet_deg
	n.scale = Vector3.ONE * ech
	add_child(n)
	return n

func lampe(p: Vector3, col: Color, portee := 12.0, energie := 2.5) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = portee
	l.light_energy = energie
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	add_child(l)
	return l

func mat_neon(col: Color, force := 5.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = force
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

# Un tube de néon entre deux points, avec sa lumière.
func neon(a: Vector3, b: Vector3, col: Color, lum := true, ep := 0.09) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = ep
	c.bottom_radius = ep
	c.height = a.distance_to(b)
	c.radial_segments = 8
	c.rings = 1
	c.material = mat_neon(col)
	m.mesh = c
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = (a + b) * 0.5
	var d := (b - a).normalized()
	if absf(d.y) < 0.99:
		m.look_at(m.position + d, Vector3.UP)
		m.rotate_object_local(Vector3.RIGHT, PI / 2)
	if lum:
		lampe((a + b) * 0.5 + Vector3(0, 0.3, 0), col, 11.0, 2.2)

func enseigne(texte: String, p: Vector3, lacet_deg: float, col: Color, taille := 220) -> void:
	var l := Label3D.new()
	l.text = texte
	l.font_size = taille
	l.pixel_size = 0.008
	l.modulate = col * 2.5
	l.outline_size = 0
	l.shaded = false
	l.double_sided = true
	l.position = p
	l.rotation_degrees.y = lacet_deg
	add_child(l)
	lampe(p + Vector3(sin(deg_to_rad(lacet_deg)), 0, cos(deg_to_rad(lacet_deg))) * 1.5, col, 9.0, 1.8)

func projecteur(p: Vector3, vers: Vector3, col: Color, ombre: bool) -> void:
	var f := pose("prop_floodlight", p, rad_to_deg(atan2(vers.x - p.x, vers.z - p.z)))
	var s := SpotLight3D.new()
	s.position = p + Vector3(0, 3.3, 0)
	add_child(s)
	s.look_at(vers, Vector3.UP)
	s.light_color = col
	s.light_energy = 9.0
	s.spot_range = 34.0
	s.spot_angle = 38.0
	s.spot_attenuation = 1.1
	s.shadow_enabled = ombre
	s.set_meta("ombre", ombre)
	s.add_to_group("projo")

func fumee(p: Vector3, col: Color, taille := 2.2) -> void:
	var g := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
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
	gr.add_point(0.15, Color(col.r, col.g, col.b, 0.22))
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
	m.albedo_texture = tex_rond
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	g.draw_pass_1 = q
	g.amount = 26
	g.lifetime = 5.0
	g.preprocess = 5.0
	g.position = p
	g.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
	g.add_to_group("fumee")
	add_child(g)

func _base() -> void:
	# Le Noyau : réacteur au centre de la base.
	var noyau: Node3D = (load(TPS + "level/geometry/models/core.glb") as PackedScene).instantiate()
	var acc: Array = []
	_boite(noyau, Transform3D(), acc)
	var a: AABB = acc[0]
	var e := 17.0 / maxf(a.size.x, a.size.z)
	noyau.scale = Vector3.ONE * e
	noyau.position = Vector3(-a.get_center().x * e, -a.position.y * e - 3.2, -a.get_center().z * e)
	_sans_collision(noyau)
	add_child(noyau)
	lampe(Vector3(0, 3.0, 0), CYAN, 16.0, 5.0)
	lampe(Vector3(0, 7.5, 0), CYAN, 14.0, 3.0)
	# Faisceau du Noyau vers le ciel.
	var f := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.25
	c.bottom_radius = 0.55
	c.height = 70.0
	c.radial_segments = 10
	var mf := mat_neon(CYAN, 2.2)
	mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mf.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mf.albedo_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.35)
	c.material = mf
	f.mesh = c
	f.position = Vector3(0, 36.0, 0)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)

	# Quartier des conteneurs (nord-est).
	pose("prop_container2", Vector3(17, 0, -9), 25)
	pose("prop_container3", Vector3(24, 0, -4), -10)
	pose("prop_container4topbottom", Vector3(20, 0, -17), 80)
	pose("prop_container4top", Vector3(20, 3.05, -17), 95)
	pose("prop_container4bare1", Vector3(27, 0, -13), 15)
	pose("prop_cargobox5a", Vector3(14, 0, -15), 10)
	pose("prop_cargobox5b", Vector3(14, 1.1, -15), 18)
	pose("prop_cargobox3", Vector3(12.2, 0, -11.5), 40)
	pose("prop_pellet", Vector3(21.5, 0, -1), 60)
	pose("prop_barrel3", Vector3(15.2, 0, -5.5))
	pose("prop_barrel2", Vector3(16.1, 0, -5.1))
	pose("prop_barrel3", Vector3(15.7, 0, -4.4))
	pose("prop_gastriple", Vector3(11.5, 0, -8.6), 30)
	neon(Vector3(13.6, 3.4, -9.6), Vector3(20.2, 3.4, -6.6), ROSE)
	neon(Vector3(21.5, 6.4, -20.3), Vector3(18.5, 6.4, -13.6), ORANGE)
	enseigne("LUMEN", Vector3(23.6, 4.2, -0.7), -100, ROSE)

	# Dépôt (ouest) : train et caisses.
	pose("Scifitrain_locomotive", Vector3(-25, 0, -4), 100)
	pose("prop_container3", Vector3(-17, 0, 9), 70)
	pose("prop_container2", Vector3(-22, 0, 14), 110)
	pose("prop_container4bare2", Vector3(-15, 0, 16), 30)
	pose("prop_cargolift", Vector3(-13, 0, 4), 200)
	pose("prop_cargobox5a", Vector3(-12, 0, 10), 75)
	pose("prop_cargobox2", Vector3(-12.2, 1.1, 10), 80)
	pose("prop_pellet", Vector3(-10.5, 0, 13.5), 15)
	pose("prop_barrelcart", Vector3(-11.5, 0, 6.8), 140)
	neon(Vector3(-19.6, 3.4, 7.2), Vector3(-17.2, 3.4, 12.6), CYAN)
	neon(Vector3(-28, 0.15, -12), Vector3(-22, 0.15, 6), VIOLET, true, 0.06)
	enseigne("ZÉRO", Vector3(-21.4, 4.4, 16.6), 160, CYAN)
	fumee(Vector3(-24, 3.6, -6), Color(0.6, 0.65, 0.9))

	# Réservoirs du Noyau.
	for k in 3:
		var ang := deg_to_rad(40.0 + k * 120.0)
		var p := Vector3(sin(ang), 0, cos(ang)) * 11.2
		pose("prop_reactorcylinder", p, 0)
		lampe(p + Vector3(0, 2.5, 0) * 1.0 + p.normalized() * 1.2, CYAN, 7.0, 1.6)
	fumee(Vector3(3, 6, -3), Color(0.5, 0.8, 0.9), 3.0)

	# Ligne de front (sud) : deux rangées d'abris.
	for i in 5:
		pose("prop_barrier", Vector3(-9 + i * 4.4, 0, 19.5), 90 + randf_range(-8, 8))
		pose("prop_transitbarrierdirection", Vector3(-8 + i * 4.6, 0, 37.5), 180 + randf_range(-10, 10))
	pose("prop_cargobox5a", Vector3(-12, 0, 21), 5)
	pose("prop_cargobox3", Vector3(11.5, 0, 20.5), 20)
	pose("prop_container4bare1", Vector3(14, 0, 39), 8)
	pose("prop_cargobox5b", Vector3(-11, 0, 39), -12)
	pose("prop_cargobox1_a", Vector3(2, 0, 28), 33)
	pose("prop_barrel3", Vector3(-3, 0, 29))
	neon(Vector3(-10, 0.12, 23.5), Vector3(10, 0.12, 23.5), BLEU, false, 0.05)
	neon(Vector3(-10, 0.12, 34.5), Vector3(10, 0.12, 34.5), ROSE, false, 0.05)
	lampe(Vector3(-6, 1.5, 23.5), BLEU, 10.0, 1.6)
	lampe(Vector3(6, 1.5, 23.5), BLEU, 10.0, 1.6)
	lampe(Vector3(-6, 1.5, 34.5), ROSE, 10.0, 1.6)
	lampe(Vector3(6, 1.5, 34.5), ROSE, 10.0, 1.6)

	# Projecteurs.
	projecteur(Vector3(10, 0, 12), Vector3(0, 0, 4), Color(1.0, 0.85, 0.65), true)
	projecteur(Vector3(-14, 0, -12), Vector3(-4, 0, -2), Color(0.7, 0.8, 1.0), true)
	projecteur(Vector3(26, 0, 4), Vector3(18, 0, -8), Color(1.0, 0.6, 0.85), false)
	projecteur(Vector3(-16, 0, 24), Vector3(-2, 0, 28), Color(0.75, 0.85, 1.0), false)

	# Reflets : une sonde capte les néons pour les flaques et le métal.
	var sonde := ReflectionProbe.new()
	sonde.position = Vector3(0, 6, 6)
	sonde.size = Vector3(90, 30, 100)
	sonde.origin_offset = Vector3(0, -4, 0)
	sonde.update_mode = ReflectionProbe.UPDATE_ONCE
	sonde.box_projection = true
	sonde.intensity = 1.0
	sonde.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	sonde.add_to_group("sonde")
	add_child(sonde)

func _boite(n: Node, xf: Transform3D, acc: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var a: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
		if acc.is_empty(): acc.append(a)
		else: acc[0] = (acc[0] as AABB).merge(a)
	for c in n.get_children():
		if c is Node3D: _boite(c, xf * (c as Node3D).transform, acc)

func _sans_collision(n: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D:
			n.remove_child(c)
			c.free()
		else:
			_sans_collision(c)

# ---------- unités ----------
func _teinte(n: Node, col: Color, cache: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m is StandardMaterial3D:
				if not cache.has(m):
					var d: StandardMaterial3D = m.duplicate()
					d.albedo_color = Color.WHITE.lerp(col, 0.3)
					if d.emission_enabled:
						d.emission = col
						d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						d.emission_energy_multiplier = 6.0
					d.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
					cache[m] = d
				mi.set_surface_override_material(s, cache[m])
	for c in n.get_children(): _teinte(c, col, cache)

func robot(col: Color, p: Vector3, cache: Dictionary) -> Robot:
	var r := Robot.new()
	var m: Node3D = (load(TPS + "player/model/player.glb") as PackedScene).instantiate()
	_teinte(m, col, cache)
	r.position = p
	add_child(r)
	r.installe(m, col, self)
	robots.append(r)
	return r

func colosse(col: Color, p: Vector3) -> Robot:
	var r := Robot.new()
	var m: Node3D = (load(TPS + "enemies/red_robot/model/red_robot.glb") as PackedScene).instantiate()
	r.clip_cours = "Walk"
	r.clip_tir = "Idle"
	r.vitesse = 1.5
	r.cadence = 2.2
	r.gros = true
	r.hauteur_tir = 1.6
	r.position = p
	add_child(r)
	r.installe(m, col, self)
	robots.append(r)
	return r

func _unites() -> void:
	var cb := {}
	var cr := {}
	# Deux lignes qui échangent des tirs.
	for i in 5:
		var b := robot(BLEU, Vector3(-8.5 + i * 4.3, 0, 21.2), cb)
		b.combat = true
		b.rotation.y = 0.0
		var r := robot(ROSE, Vector3(-7.5 + i * 4.5, 0, 36.0), cr)
		r.combat = true
		r.rotation.y = PI
		b.vise = r.position
		r.vise = b.position
	# Une patrouille qui fait le tour de la base en courant.
	var tour := PackedVector3Array([Vector3(13, 0, 13), Vector3(14, 0, -22), Vector3(-9, 0, -16), Vector3(-9, 0, 15)])
	for i in 4:
		var u := robot(BLEU, tour[3] + Vector3((i % 2) * 1.8, 0, (i / 2) * 2.2), cb)
		var ch := PackedVector3Array()
		for q in tour: ch.append(q + Vector3((i % 2) * 1.8, 0, (i / 2) * 2.2))
		u.chemin = ch
	# Deux colosses qui avancent lentement.
	var c1 := colosse(ROSE, Vector3(16, 0, 44))
	c1.chemin = PackedVector3Array([Vector3(18, 0, 30), Vector3(-16, 0, 31), Vector3(-16, 0, 46), Vector3(16, 0, 46)])
	var c2 := colosse(BLEU, Vector3(4, 0, 12))
	c2.chemin = PackedVector3Array([Vector3(8, 0, 14), Vector3(-7, 0, 14)])

# ---------- tirs et explosions ----------
func _mat_trait(col: Color) -> StandardMaterial3D:
	if not mat_trait.has(col): mat_trait[col] = mat_neon(col, 8.0)
	return mat_trait[col]

func eclair(p: Vector3, col: Color, portee: float, energie: float, duree: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = portee
	l.light_energy = energie
	add_child(l)
	var t := create_tween()
	t.tween_property(l, "light_energy", 0.0, duree)
	t.tween_callback(l.queue_free)

func etincelles(p: Vector3, col: Color, n := 14, force := 6.0) -> void:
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
	b.material = _mat_trait(col)
	g.draw_pass_1 = b
	g.amount = n
	g.lifetime = 0.55
	g.one_shot = true
	g.explosiveness = 0.95
	g.position = p
	add_child(g)
	g.emitting = true
	get_tree().create_timer(1.2).timeout.connect(g.queue_free)

func tir(de: Vector3, vers: Vector3, col: Color, gros := false) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.07, 0.07, 1.6) if not gros else Vector3(0.22, 0.22, 2.4)
	b.material = _mat_trait(col)
	m.mesh = b
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = de
	if de.distance_to(vers) > 0.1: m.look_at(vers, Vector3.UP)
	eclair(de, col, 5.0 if not gros else 9.0, 3.0, 0.09)
	var t := create_tween()
	t.tween_property(m, "position", vers, de.distance_to(vers) / (70.0 if not gros else 45.0))
	t.tween_callback(func() -> void:
		m.queue_free()
		etincelles(vers, col, 10 if not gros else 26, 5.0 if not gros else 9.0)
		eclair(vers, col, 6.0 if not gros else 12.0, 4.0 if not gros else 9.0, 0.18 if not gros else 0.4))

func explosion(p: Vector3) -> void:
	eclair(p + Vector3(0, 1.5, 0), Color(1.0, 0.6, 0.25), 22.0, 14.0, 0.7)
	etincelles(p + Vector3(0, 0.3, 0), ORANGE, 50, 14.0)
	var s := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.5
	sp.height = 1.0
	sp.radial_segments = 16
	sp.rings = 8
	var m := mat_neon(Color(1.0, 0.7, 0.3), 9.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sp.material = m
	s.mesh = sp
	s.position = p + Vector3(0, 0.8, 0)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(s, "scale", Vector3.ONE * 7.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(m, "albedo_color", Color(1.0, 0.4, 0.1, 0.0), 0.45)
	t.tween_property(m, "emission_energy_multiplier", 0.0, 0.45)
	t.chain().tween_callback(s.queue_free)

# ---------- pluie ----------
func _pluie() -> void:
	pluie_p = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(34, 0.5, 34)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3.ZERO
	pm.particle_flag_align_y = true
	pluie_p.process_material = pm
	var b := BoxMesh.new()
	b.size = Vector3(0.016, 0.55, 0.016)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.55, 0.65, 0.9, 0.10)
	b.material = m
	pluie_p.draw_pass_1 = b
	pluie_p.amount = 5000
	pluie_p.lifetime = 0.85
	pluie_p.preprocess = 1.0
	pluie_p.visibility_aabb = AABB(Vector3(-40, -30, -40), Vector3(80, 34, 80))
	pluie_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pluie_p)

# ---------- interface ----------
func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size = Vector2(210, 74)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b

func _interface() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	etiquette = Label.new()
	etiquette.add_theme_font_size_override("font_size", 22)
	etiquette.add_theme_color_override("font_outline_color", Color.BLACK)
	etiquette.add_theme_constant_override("outline_size", 6)
	etiquette.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	etiquette.position = Vector2(48, -120)
	etiquette.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cl.add_child(etiquette)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.grow_vertical = Control.GROW_DIRECTION_BEGIN
	h.position = Vector2(-48, -28)
	h.add_theme_constant_override("separation", 14)
	cl.add_child(h)
	b_qualite = _bouton("Qualité", func() -> void:
		auto = false
		_regle_qualite((qualite + 2) % 3))
	h.add_child(b_qualite)
	h.add_child(_bouton("Pluie", func() -> void:
		pluie_p.emitting = not pluie_p.emitting
		mat_sol.set_shader_parameter("pluie", 1.0 if pluie_p.emitting else 0.25)))
	h.add_child(_bouton("Visite guidée", func() -> void:
		cam.visite = not cam.visite))

func _regle_qualite(q: int) -> void:
	qualite = q
	var vp := get_viewport()
	var noms := ["Basse", "Moyenne", "Haute"]
	b_qualite.text = "Qualité : " + noms[q]
	vp.scaling_3d_scale = [0.55, 0.75, 1.0][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][q]
	env.glow_enabled = q >= 1
	soleil.shadow_enabled = q >= 1
	for s in get_tree().get_nodes_in_group("projo"):
		(s as SpotLight3D).shadow_enabled = q == 2 and bool(s.get_meta("ombre"))
	for f in get_tree().get_nodes_in_group("fumee"):
		(f as GPUParticles3D).emitting = q >= 1
	pluie_p.amount = [1200, 2400, 3600][q]

func _process(dt: float) -> void:
	if cam and pluie_p:
		pluie_p.global_position = cam.cible + Vector3(0, 24, 0)
	t_boum -= dt
	if t_boum <= 0.0:
		t_boum = randf_range(3.5, 7.0)
		explosion(Vector3(randf_range(-9, 9), 0, randf_range(26, 32)))
	t_mesure += dt
	n_mesure += 1
	if t_mesure >= 1.0:
		var ips := n_mesure / t_mesure
		var vp := get_viewport().get_visible_rect().size
		etiquette.text = "%d images/s   %s\nLéman Zéro natif, démonstration 2%s\nModèles : J. Linietsky et F. Calabró (CC-BY 3.0)" % [roundi(ips), RenderingServer.get_video_adapter_name(), " (rendu avancé)" if avance else ""]
		# Réglage automatique : si l'image saccade, on descend d'un cran.
		if auto and Engine.get_frames_drawn() > 240 and ips < 40.0 and qualite > 0:
			_regle_qualite(qualite - 1)
		t_mesure = 0.0
		n_mesure = 0

# ---------- captures (pour les essais sans téléphone) ----------
func _capture() -> void:
	cam.visite = false
	var v := OS.get_environment("LZ_CAM").split_floats(",")
	if v.size() >= 6:
		cam.cible = Vector3(v[0], v[1], v[2])
		cam.dist = v[3]
		cam.lacet = v[4]
		cam.tangage = v[5]
	var attente := float(OS.get_environment("LZ_ATTENTE")) if OS.get_environment("LZ_ATTENTE") != "" else 3.0
	await get_tree().create_timer(attente).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_SHOT"))
	get_tree().quit()
