extends Control
# Écran d'accueil : choix de la faction, de la difficulté et du nombre d'ennemis.

const FACS := ["crazy", "priest", "tough", "yakuza"]
const NIV := ["facile", "normal", "difficile"]
var fac := 0
var niv := 1
var enn := 1
var carte := 0
var b_carte: Array = []
const ECH := [1.8, 2.1, 2.4]
var b_fac: Array = []
var b_niv: Array = []
var b_enn: Array = []
var bonus: Label
var vitrine: Node3D          # scène 3D à droite du menu : le Noyau et les combattants de la faction choisie
var plateau: Node3D
var vitrine_fac := -1

# ---------- vitrine 3D ----------
func _boite3(n: Node, t: Transform3D, acc: Array) -> void:
	if n is Node3D: t = t * (n as Node3D).transform
	if n is MeshInstance3D:
		var a: AABB = t * (n as MeshInstance3D).get_aabb()
		if acc.is_empty(): acc.append(a)
		else: acc[0] = (acc[0] as AABB).merge(a)
	for c in n.get_children(): _boite3(c, t, acc)

func _lumiere(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m0 := mi.mesh.surface_get_material(i)
			if m0 is StandardMaterial3D and (m0 as StandardMaterial3D).albedo_texture != null:
				var d: StandardMaterial3D = m0.duplicate()
				var ch: String = d.albedo_texture.resource_path.get_basename() + "_emi.webp"
				if ResourceLoader.exists(ch):
					d.emission_enabled = true
					d.emission = Color.BLACK
					d.emission_texture = load(ch)
					d.emission_energy_multiplier = 2.6
				mi.set_surface_override_material(i, d)
	for c in n.get_children(): _lumiere(c)

func _modele(nom: String, taille: float, en_hauteur: bool, pos: Vector3, cap := 0.0, haut_max := 0.0) -> Node3D:
	var ch := "res://tiers/meshy/" + nom + ".glb"
	var r := Node3D.new()
	if not ResourceLoader.exists(ch): return r
	var m: Node3D = (load(ch) as PackedScene).instantiate()
	var acc: Array = []
	_boite3(m, Transform3D(), acc)
	var a: AABB = acc[0]
	var e := taille / (a.size.y if en_hauteur else maxf(a.size.x, a.size.z))
	if haut_max > 0.0: e = minf(e, haut_max / a.size.y)      # cathédrale et pagode : sinon elles sortent de l'écran
	m.scale = Vector3.ONE * e
	m.position = Vector3(-a.get_center().x * e, -a.position.y * e, -a.get_center().z * e)
	_lumiere(m)
	r.add_child(m)
	r.position = pos
	r.rotation.y = cap
	if FileAccess.file_exists("res://tiers/meshy/" + nom + ".os.tres") or ResourceLoader.exists("res://tiers/meshy/" + nom + ".os.tres"):
		var ap := Anims.equipe(m)
		if ap.has_animation("Idle") and not OS.has_environment("LZ_SANS_ANIM"):
			ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("Idle")
			var essai := OS.get_environment("LZ_ANIM")      # essai : voir une autre animation à l'accueil
			if essai != "" and ap.has_animation(essai):
				ap.get_animation(essai).loop_mode = Animation.LOOP_LINEAR
				ap.play(essai)
			ap.seek(randf() * 2.0)
	return r

func _vitrine() -> void:
	vitrine = Node3D.new()
	add_child(vitrine)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.02, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.75)
	env.ambient_light_energy = 1.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.5
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.10, 0.25)
	env.fog_density = 0.012
	we.environment = env
	vitrine.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48, -35, 0)
	sol.light_energy = 2.4
	sol.light_color = Color(0.85, 0.9, 1.0)
	sol.shadow_enabled = true
	vitrine.add_child(sol)
	var cam := Camera3D.new()
	cam.fov = 38.0
	# le sujet est décalé vers la droite de l'écran : les réglages occupent la gauche
	cam.position = Vector3(-5.6, 7.0, 19.0)
	vitrine.add_child(cam)
	cam.look_at(Vector3(-5.6, 2.3, 0.0), Vector3.UP)
	cam.current = true
	var dalle := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 9.0
	cy.bottom_radius = 9.4
	cy.height = 0.4
	cy.radial_segments = 48
	var md := StandardMaterial3D.new()
	md.albedo_color = Color(0.05, 0.055, 0.075)
	md.metallic = 0.6
	md.roughness = 0.35
	cy.material = md
	dalle.mesh = cy
	dalle.position.y = -0.2
	vitrine.add_child(dalle)
	plateau = Node3D.new()
	vitrine.add_child(plateau)

func _vitrine_maj() -> void:
	if vitrine == null or vitrine_fac == fac: return
	vitrine_fac = fac
	for c in plateau.get_children(): c.queue_free()
	var f: String = FACS[fac]
	var col: Color = Partie.COUL[f]
	plateau.add_child(_modele("noyau_" + f + "_n3", 7.5, false, Vector3(0, 0, -1.2), 0.0, 7.6))
	plateau.add_child(_modele("caserne_" + f + "_n2", 4.2, false, Vector3(-5.6, 0, 1.8), 0.5))
	plateau.add_child(_modele("explo_" + f, 2.5, true, Vector3(0.6, 0, 5.4), 0.15))
	var tr: Array = Sim.FACTIONS[f].troops
	plateau.add_child(_modele(tr[0], 2.0, true, Vector3(-2.2, 0, 5.0), 0.5))
	plateau.add_child(_modele(tr[2], 2.1, true, Vector3(3.2, 0, 4.6), -0.4))
	plateau.add_child(_modele(Sim.FACTIONS[f].moto, 3.4, false, Vector3(5.6, 0, 2.2), -0.9))
	for i in 2:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 5.0
		l.omni_range = 14.0
		l.position = Vector3(-7.0 if i == 0 else 7.0, 4.0, 5.0)
		plateau.add_child(l)
	var an := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 8.7
	tm.outer_radius = 8.9
	tm.rings = 64
	tm.ring_segments = 6
	var mn := StandardMaterial3D.new()
	mn.albedo_color = col
	mn.emission_enabled = true
	mn.emission = col
	mn.emission_energy_multiplier = 5.0
	tm.material = mn
	an.mesh = tm
	an.position.y = 0.05
	plateau.add_child(an)

func _process(dt: float) -> void:
	if plateau != null: plateau.rotation.y = sin(Time.get_ticks_msec() / 1000.0 * 0.25) * 0.5

func _style(fond: Color, bord: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	return s

func _bouton(texte: String, action: Callable, taille: Vector2, col: Color) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size = taille
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_stylebox_override("normal", _style(Color(0.04, 0.06, 0.10, 0.85), col * Color(1, 1, 1, 0.45)))
	b.add_theme_stylebox_override("hover", _style(Color(0.04, 0.06, 0.10, 0.85), col * Color(1, 1, 1, 0.45)))
	b.add_theme_stylebox_override("pressed", _style(col * Color(0.35, 0.35, 0.35, 0.95), col))
	b.pressed.connect(action)
	return b

func _ligne(parent: Control, titre: String) -> HBoxContainer:
	var l := Label.new()
	l.text = titre
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	return h

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.get_environment("LZ_SHOT") != "" and OS.get_environment("LZ_MENU") == "":
		if OS.get_environment("LZ_CHARGE") != "":
			var p := Partie.new()
			p.opts = {"charge": true}
			get_tree().root.add_child.call_deferred(p)
			queue_free()
			return
		var f := OS.get_environment("LZ_FAC")
		_lance(Array(f.split(",")) if f != "" else ["crazy", "priest"], "normal", 100)
		return
	_vitrine()
	var fond := TextureRect.new()
	var gf := Gradient.new()
	gf.set_color(0, Color(0.015, 0.02, 0.05, 0.96))
	gf.add_point(0.52, Color(0.015, 0.02, 0.05, 0.9))
	gf.set_color(2, Color(0.015, 0.02, 0.05, 0.0))
	var tf := GradientTexture2D.new()
	tf.gradient = gf
	tf.width = 256
	tf.height = 4
	fond.texture = tf
	fond.stretch_mode = TextureRect.STRETCH_SCALE
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fond.anchor_right = 0.72
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	var c := VBoxContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.anchor_right = 0.58
	c.offset_left = 24
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 7)
	add_child(c)
	var t := Label.new()
	t.text = "LÉMAN ZÉRO"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 54)
	t.add_theme_color_override("font_color", Color(0.2, 0.95, 1.0))
	c.add_child(t)
	var h := _ligne(c, "Ta faction")
	for i in 4:
		var b := _bouton(Sim.FACTIONS[FACS[i]].n, func() -> void:
			fac = i
			_maj(), Vector2(196, 62), Partie.COUL[FACS[i]])
		h.add_child(b)
		b_fac.append(b)
	bonus = Label.new()
	bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bonus.add_theme_font_size_override("font_size", 18)
	c.add_child(bonus)
	h = _ligne(c, "Difficulté")
	for i in 3:
		var b := _bouton(Sim.LEVELS[NIV[i]].n, func() -> void:
			niv = i
			_maj(), Vector2(196, 56), Color(0.2, 0.9, 1.0))
		h.add_child(b)
		b_niv.append(b)
	h = _ligne(c, "Ennemis")
	for i in 3:
		var b := _bouton(["1 (duel)", "2", "3 (grande carte)"][i], func() -> void:
			enn = i + 1
			_maj(), Vector2(196, 56), Color(0.2, 0.9, 1.0))
		h.add_child(b)
		b_enn.append(b)
	h = _ligne(c, "Carte")
	for i in 3:
		var b := _bouton(["Normale", "Grande", "Immense"][i], func() -> void:
			carte = i
			_maj(), Vector2(196, 56), Color(0.2, 0.9, 1.0))
		h.add_child(b)
		b_carte.append(b)
	if FileAccess.file_exists(Partie.SAUVEGARDE):
		var rep := _bouton("REPRENDRE LA PARTIE EN COURS", func() -> void:
			var p := Partie.new()
			p.opts = {"charge": true}
			get_tree().root.add_child.call_deferred(p)
			queue_free(), Vector2(420, 70), Color(1.0, 0.8, 0.25))
		rep.toggle_mode = false
		rep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(rep)
	var go := _bouton("JOUER", func() -> void:
		var camps: Array = [FACS[fac]]
		var autres: Array = []
		for f in FACS:
			if f != FACS[fac]: autres.append(f)
		autres.shuffle()
		for i in enn: camps.append(autres[i])
		_lance(camps, NIV[niv], randi() % 100000), Vector2(320, 76), Color(0.3, 1.0, 0.5))
	go.toggle_mode = false
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var esp := Control.new()
	esp.custom_minimum_size = Vector2(0, 10)
	c.add_child(esp)
	c.add_child(go)
	var cr := Label.new()
	cr.text = "Décors : J. Linietsky et F. Calabró (CC-BY 3.0), Quaternius et Poly Haven (CC0)."
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.add_theme_font_size_override("font_size", 14)
	cr.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
	c.add_child(cr)
	Sim.prepare()
	if OS.get_environment("LZ_MENU") != "": fac = clampi(int(OS.get_environment("LZ_MENU")) - 1, 0, 3)      # essai : LZ_MENU=1 à 4 choisit la faction montrée
	_maj()
	if OS.get_environment("LZ_MENU") != "":
		for i in 90: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("LZ_SHOT"))
		get_tree().quit()

func _maj() -> void:
	for i in 4: (b_fac[i] as Button).set_pressed_no_signal(i == fac)
	for i in 3: (b_niv[i] as Button).set_pressed_no_signal(i == niv)
	for i in 3: (b_enn[i] as Button).set_pressed_no_signal(i == enn - 1)
	for i in 3: (b_carte[i] as Button).set_pressed_no_signal(i == carte)
	_vitrine_maj()
	bonus.text = "%s. Commando : %s." % [Sim.FACTIONS[FACS[fac]].bonus, {"crazy": "leurre bruyant", "priest": "invisibilité", "tough": "blindage", "yakuza": "sprint"}[FACS[fac]]]

func _lance(camps: Array, lvl: String, graine: int) -> void:
	# la carte et les modèles mettent quelques secondes à se charger : on le dit, au lieu d'un écran figé
	if OS.get_environment("LZ_SHOT") == "":
		var att := Label.new()
		att.text = "Chargement de la carte…"
		att.add_theme_font_size_override("font_size", 40)
		att.add_theme_color_override("font_color", Color(0.2, 0.95, 1.0))
		att.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		att.add_theme_constant_override("outline_size", 10)
		att.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		att.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var voile := ColorRect.new()
		voile.color = Color(0.01, 0.015, 0.04, 0.8)
		voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(voile)
		att.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(att)
		await get_tree().process_frame
		await get_tree().process_frame
	var p := Partie.new()
	# au-delà de 176 cases de côté, le calcul des règles devient trop lent à 3 ou 4 camps
	p.opts = {"fac": camps, "lvl": lvl, "seed": graine, "ech": minf(ECH[carte], 176.0 / Sim.SIZE[camps.size()])}
	if OS.get_environment("LZ_ECH") != "": p.opts.ech = float(OS.get_environment("LZ_ECH"))
	get_tree().root.add_child.call_deferred(p)
	queue_free()
