extends Control
# Écran d'accueil : choix de la faction, de la difficulté et du nombre d'ennemis.

const FACS := ["crazy", "priest", "tough", "yakuza"]
const NIV := ["facile", "normal", "difficile"]
var fac := 0
var niv := 1
var enn := 1
var carte := 0
var b_carte: Array = []
const ECH := [1.5, 1.75, 2.0]
var b_fac: Array = []
var b_niv: Array = []
var b_enn: Array = []
var bonus: Label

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
	var fond := ColorRect.new()
	fond.color = Color(0.02, 0.025, 0.06)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var c := VBoxContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
			_maj(), Vector2(210, 64), Partie.COUL[FACS[i]])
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
			_maj(), Vector2(210, 60), Color(0.2, 0.9, 1.0))
		h.add_child(b)
		b_niv.append(b)
	h = _ligne(c, "Ennemis")
	for i in 3:
		var b := _bouton(["1 (duel)", "2", "3 (grande carte)"][i], func() -> void:
			enn = i + 1
			_maj(), Vector2(210, 60), Color(0.2, 0.9, 1.0))
		h.add_child(b)
		b_enn.append(b)
	h = _ligne(c, "Carte")
	for i in 3:
		var b := _bouton(["Normale", "Grande", "Immense"][i], func() -> void:
			carte = i
			_maj(), Vector2(210, 60), Color(0.2, 0.9, 1.0))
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
	cr.text = "Version native, première partie jouable. Modèles : J. Linietsky et F. Calabró (CC-BY 3.0), Quaternius et Poly Haven (CC0)."
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.add_theme_font_size_override("font_size", 14)
	cr.add_theme_color_override("font_color", Color(0.5, 0.55, 0.65))
	c.add_child(cr)
	Sim.prepare()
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
	bonus.text = "%s. Commando : %s." % [Sim.FACTIONS[FACS[fac]].bonus, {"crazy": "leurre bruyant", "priest": "invisibilité", "tough": "blindage", "yakuza": "sprint"}[FACS[fac]]]

func _lance(camps: Array, lvl: String, graine: int) -> void:
	var p := Partie.new()
	# au-delà de 176 cases de côté, le calcul des règles devient trop lent à 3 ou 4 camps
	p.opts = {"fac": camps, "lvl": lvl, "seed": graine, "ech": minf(ECH[carte], 176.0 / Sim.SIZE[camps.size()])}
	if OS.get_environment("LZ_ECH") != "": p.opts.ech = float(OS.get_environment("LZ_ECH"))
	get_tree().root.add_child.call_deferred(p)
	queue_free()
