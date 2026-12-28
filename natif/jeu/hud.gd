class_name Hud
extends CanvasLayer
# L'interface d'une partie : tout ce qui se touche est en bas de l'écran, à portée des pouces (téléphone tenu à l'horizontale).

const ONGLETS := ["Bâtir", "Troupes", "Engins", "Noyau", "Ordres", "Évoluer"]
const PERMS := ["p:tour", "p:troupe", "p:engin", "p:repare"]
const CYAN := Color(0.2, 0.9, 1.0)

var partie: Partie
var racine: Control
var infos: Label
var messages: VBoxContainer
var mini: TextureRect
var mini_cam: Panel
var boite_cartes: HBoxContainer
var boite_onglets: HBoxContainer
var boite_actions: GridContainer
var info_sel: Label
var cadre_zone: Panel
var voile_pause: Control
var voile_fin: Control
var b_son: Button
var l_diag: Label
var b_qualite: Button
var b_abandon: Button
var onglet := 0
var sig_cartes := ""
var sig_actions := ""
var cartes := {}
var n_maj := 0
var arme_abandon := 0.0
var arme_vendre := 0.0
var arme_carte := ""
var arme_carte_t := 0
var p_info: PanelContainer
var l_info: Label
var tw_info: Tween

func _style(fond: Color, bord: Color, ep := 2, rayon := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(ep)
	s.set_corner_radius_all(rayon)
	if rayon >= 8 and ep >= 2:
		# coins coupés, base épaisse et léger halo de la couleur d'accent : allure de pupitre plutôt que de bouton plat
		s.corner_detail = 1
		s.set_corner_radius_all(rayon + 3)
		s.border_width_bottom = ep + 2
		s.shadow_color = Color(bord.r, bord.g, bord.b, 0.22 * bord.a)
		s.shadow_size = 5
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

func bouton(texte: String, action: Callable, taille := Vector2(104, 60), accent := CYAN) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size = taille
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _style(Color(0.04, 0.06, 0.10, 0.82), accent * Color(1, 1, 1, 0.7)))
	b.add_theme_stylebox_override("hover", _style(Color(0.04, 0.06, 0.10, 0.82), accent * Color(1, 1, 1, 0.7)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.10, 0.25, 0.32, 0.95), accent))
	b.add_theme_stylebox_override("disabled", _style(Color(0.04, 0.05, 0.07, 0.6), Color(0.3, 0.3, 0.35, 0.6)))
	b.pressed.connect(action)
	return b

func _ancre(c: Control, gauche: float, haut: float, droite: float, bas: float, og: float, oh: float, od: float, ob: float) -> void:
	c.anchor_left = gauche
	c.anchor_top = haut
	c.anchor_right = droite
	c.anchor_bottom = bas
	c.offset_left = og
	c.offset_top = oh
	c.offset_right = od
	c.offset_bottom = ob

func _ready() -> void:
	racine = Control.new()
	racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(racine)
	# bandeau du haut
	infos = Label.new()
	infos.add_theme_font_size_override("font_size", 20)
	infos.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	infos.add_theme_constant_override("outline_size", 6)
	_ancre(infos, 0, 0, 1, 0, 70, 10, -70, 40)
	infos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(infos)
	messages = VBoxContainer.new()
	_ancre(messages, 0.5, 0, 0.5, 0, -330, 50, 330, 240)
	messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(messages)
	# carte réduite, en bas à gauche
	var cadre := Panel.new()
	cadre.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.85), CYAN * Color(1, 1, 1, 0.85), 3, 10))
	_ancre(cadre, 0, 1, 0, 1, 56, -196, 244, -8)
	racine.add_child(cadre)
	mini = TextureRect.new()
	mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini.stretch_mode = TextureRect.STRETCH_SCALE
	mini.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ancre(mini, 0, 0, 1, 1, 7, 7, -7, -9)
	mini.mouse_filter = Control.MOUSE_FILTER_STOP
	mini.gui_input.connect(_mini_touche)
	cadre.add_child(mini)
	mini_cam = Panel.new()
	mini_cam.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0), Color(1, 1, 1, 0.9), 1, 2))
	mini_cam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.add_child(mini_cam)
	# cartes de construction, au centre en bas
	info_sel = Label.new()
	info_sel.add_theme_font_size_override("font_size", 17)
	info_sel.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	info_sel.add_theme_constant_override("outline_size", 5)
	_ancre(info_sel, 0, 1, 1, 1, 256, -172, -340, -146)
	info_sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_sel.clip_text = true
	racine.add_child(info_sel)
	boite_onglets = HBoxContainer.new()
	_ancre(boite_onglets, 0, 1, 1, 1, 256, -144, -340, -100)
	boite_onglets.add_theme_constant_override("separation", 6)
	racine.add_child(boite_onglets)
	for i in ONGLETS.size():
		var b := bouton(ONGLETS[i], _onglet.bind(i), Vector2(108, 42))
		b.toggle_mode = true
		boite_onglets.add_child(b)
	if OS.get_environment("LZ_ONGLET") != "": onglet = int(OS.get_environment("LZ_ONGLET"))
	# bandeau d'explication, au-dessus des cartes
	p_info = PanelContainer.new()
	p_info.add_theme_stylebox_override("panel", _style(Color(0.02, 0.04, 0.08, 0.92), Color(1.0, 0.8, 0.25, 0.9), 2, 6))
	_ancre(p_info, 0, 1, 1, 1, 256, -262, -340, -176)
	p_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_info.visible = false
	l_info = Label.new()
	l_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_info.add_theme_font_size_override("font_size", 17)
	l_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_info.add_child(l_info)
	racine.add_child(p_info)
	boite_cartes = HBoxContainer.new()
	_ancre(boite_cartes, 0, 1, 1, 1, 256, -96, -340, -8)
	boite_cartes.add_theme_constant_override("separation", 6)
	racine.add_child(boite_cartes)
	# actions, en bas à droite
	boite_actions = GridContainer.new()
	boite_actions.columns = 3
	boite_actions.add_theme_constant_override("h_separation", 6)
	boite_actions.add_theme_constant_override("v_separation", 6)
	_ancre(boite_actions, 1, 1, 1, 1, -334, -266, -56, -8)
	boite_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	racine.add_child(boite_actions)
	cadre_zone = Panel.new()
	cadre_zone.add_theme_stylebox_override("panel", _style(Color(0.2, 0.9, 1.0, 0.12), CYAN, 2, 2))
	cadre_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre_zone.visible = false
	racine.add_child(cadre_zone)
	_pause()

func _voile(titre: String, couleur: Color) -> VBoxContainer:
	var v := ColorRect.new()
	v.color = Color(0, 0, 0.03, 0.72)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	racine.add_child(v)
	var c := VBoxContainer.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.add_theme_constant_override("separation", 12)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(c)
	var t := Label.new()
	t.text = titre
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 54)
	t.add_theme_color_override("font_color", couleur)
	c.add_child(t)
	return c

func _pause() -> void:
	var c := _voile("PAUSE", CYAN)
	voile_pause = c.get_parent()
	l_diag = Label.new()
	l_diag.add_theme_font_size_override("font_size", 15)
	l_diag.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	l_diag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l_diag)
	c.add_child(bouton("Reprendre", partie.action.bind("pause"), Vector2(360, 66)))
	b_qualite = bouton("Qualité", partie.action.bind("qualite"), Vector2(360, 66))
	c.add_child(b_qualite)
	b_son = bouton("Son : oui", partie.action.bind("son"), Vector2(360, 66))
	c.add_child(b_son)
	b_abandon = bouton("Abandonner (autodestruction)", _abandon, Vector2(360, 66), Color(1, 0.3, 0.2))
	c.add_child(b_abandon)
	c.add_child(bouton("Enregistrer et quitter vers le menu", partie.action.bind("menu"), Vector2(360, 66)))
	var note := Label.new()
	note.text = "La partie est enregistrée à chaque pause. Tu peux fermer le jeu et la reprendre plus tard."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 16)
	c.add_child(note)
	voile_pause.visible = false

func _abandon() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if t - arme_abandon < 4.0: partie.action("abandon")
	else:
		arme_abandon = t
		b_abandon.text = "Confirmer : touche encore"

func montre_pause(oui: bool) -> void:
	voile_pause.visible = oui
	b_abandon.text = "Abandonner (autodestruction)"
	arme_abandon = 0.0

func fin(gagne: bool, S: Sim) -> void:
	var teinte := Color(0.3, 1.0, 0.5) if gagne else Color(1.0, 0.3, 0.25)
	var c := _voile("VICTOIRE" if gagne else "DÉFAITE", teinte)
	voile_fin = c.get_parent()
	(voile_fin as ColorRect).color = Color(0, 0, 0.03, 0.5)      # on laisse voir le champ de bataille, la caméra tourne autour
	c.add_theme_constant_override("separation", 20)
	var titre := c.get_child(0) as Label
	titre.add_theme_font_size_override("font_size", 92)
	titre.add_theme_color_override("font_outline_color", Color(teinte.r * 0.25, teinte.g * 0.25, teinte.b * 0.25, 0.9))
	titre.add_theme_constant_override("outline_size", 16)
	var st: Dictionary = S.st[partie.moi]
	var sous := Label.new()
	sous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sous.add_theme_font_size_override("font_size", 22)
	sous.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	sous.text = "Partie de %d min %02d s%s" % [int(S.t) / 60, int(S.t) % 60, ", terminée en mort subite" if S.over.sd == 1 else ""]
	c.add_child(sous)
	var rang := HBoxContainer.new()
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.add_theme_constant_override("separation", 14)
	c.add_child(rang)
	for d in [["Unités formées", st.made], ["Unités perdues", st.lost], ["Ennemis détruits", st.kill], ["Bâtiments rasés", st.razed], ["Lumen récolté", int(st.lum)]]:
		var tuile := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.05, 0.1, 0.82)
		sb.border_color = Color(teinte.r, teinte.g, teinte.b, 0.7)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(14)
		tuile.add_theme_stylebox_override("panel", sb)
		tuile.custom_minimum_size = Vector2(190, 0)
		var vb := VBoxContainer.new()
		tuile.add_child(vb)
		var n := Label.new()
		n.text = str(d[1])
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_font_size_override("font_size", 40)
		n.add_theme_color_override("font_color", teinte.lerp(Color.WHITE, 0.45))
		vb.add_child(n)
		var e := Label.new()
		e.text = d[0]
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.add_theme_font_size_override("font_size", 17)
		e.add_theme_color_override("font_color", Color(0.7, 0.78, 0.9))
		vb.add_child(e)
		rang.add_child(tuile)
	var b := bouton("Retour au menu", partie.action.bind("menu"), Vector2(360, 66))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(b)
	voile_fin.modulate.a = 0.0
	voile_fin.create_tween().tween_property(voile_fin, "modulate:a", 1.0, 1.2)

func dit(texte: String, fort := false) -> void:
	if messages.get_child_count() > 4: messages.get_child(0).queue_free()
	var l := Label.new()
	l.text = texte
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 24 if fort else 19)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if fort else Color(0.9, 0.95, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("outline_size", 7)
	messages.add_child(l)
	var t := l.create_tween()
	t.tween_interval(5.0 if fort else 3.5)
	t.tween_property(l, "modulate:a", 0.0, 0.6)
	t.tween_callback(l.queue_free)

func zone(r: Rect2) -> void:
	cadre_zone.visible = r.size.length() > 4
	cadre_zone.position = r.position
	cadre_zone.size = r.size

func _onglet(i: int) -> void:
	onglet = i
	sig_cartes = ""
	partie.hud_sale = true

func _mini_touche(e: InputEvent) -> void:
	var p := Vector2(-1, -1)
	if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed: p = (e as InputEventScreenTouch).position
	elif e is InputEventScreenDrag: p = (e as InputEventScreenDrag).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed: p = (e as InputEventMouseButton).position
	elif e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & 1) != 0: p = (e as InputEventMouseMotion).position
	if p.x < 0: return
	var N: int = partie.S.N
	partie.action("va", Vector2(clampf(p.x / mini.size.x, 0, 1) * N, clampf(p.y / mini.size.y, 0, 1) * N))

# ---------- mise à jour (appelée entre deux pas des règles) ----------
func maj() -> void:
	var S: Sim = partie.S
	var moi: int = partie.moi
	n_maj += 1
	var enn := ""
	for s in S.n:
		if s != moi and S.dead[s] == 0: enn += (" " if enn != "" else "") + str(S.res[s])
	if enn == "": enn = "vaincu"
	infos.text = "LUMEN %d      UNITÉS %d/%d      RÉSERVE %d (ennemi %s)      %02d:%02d      %d images/s" % [int(S.money[moi]), S.pop(moi), Sim.CAP, S.res[moi], enn, int(S.t) / 60, int(S.t) % 60, roundi(partie.ips)]
	if S.sd > 0: infos.text += "      MORT SUBITE %d s" % maxi(0, int(S.sd - S.t))
	_maj_cartes(S, moi)
	_maj_actions(S, moi)
	_maj_sel(S, moi)
	if n_maj % 2 == 0: _maj_mini(S, moi)
	l_diag.text = partie.diag
	b_qualite.text = "Qualité : " + ["Basse", "Moyenne", "Haute"][partie.qualite] + (" (auto)" if partie.auto_q else "")

func _liste(S: Sim, moi: int) -> Array:
	var f: Dictionary = Sim.FACTIONS[S.fac[moi]]
	if onglet == 0: return Sim.BUILD
	if onglet == 1: return f.troops
	if onglet == 2: return [f.moto, "char", "frelon", "mortier"]
	if onglet == 4: return PERMS
	if onglet == 5: return ["e:caserne", "e:usine", "e:raffinerie", "e:tourelle", "noyau2", "noyau3"]
	return ["drone", "noyau2", "noyau3", "blindage", "surtension", "soutes"]

# Ce qu'apporte une carte, en clair, pour savoir dans quoi on investit.
func _explique(t: String, S: Sim, moi: int) -> String:
	if t.begins_with("e:"):
		var b := t.substr(2)
		var nv: int = S.niv[moi][b] + 1
		if nv > 3: return "%s : niveau maximum atteint." % Sim.T[b].n
		var pv_b := int(Sim.EVOL_PV_B * 100)
		var quoi := ""
		if b == "caserne": quoi = "Toute ton infanterie passe au niveau %d : +%d %% de vie et +%d %% de dégâts, pour les soldats déjà formés et les suivants." % [nv, int(Sim.EVOL_PV_U * 100), int(Sim.EVOL_DG_U * 100)]
		elif b == "usine": quoi = "Tous tes engins passent au niveau %d : +%d %% de vie et +%d %% de dégâts, pour ceux déjà sortis et les suivants." % [nv, int(Sim.EVOL_PV_U * 100), int(Sim.EVOL_DG_U * 100)]
		elif b == "raffinerie": quoi = "Chaque livraison de lumen rapporte %d %% de plus." % int(Sim.EVOL_REV * 100)
		elif b == "tourelle": quoi = "Toutes tes tourelles frappent %d %% plus fort." % int(Sim.EVOL_DG_B * 100)
		return "%s niveau %d (%d lumen). %s Vaut pour tous tes bâtiments de ce type, qui gagnent aussi %d %% de vie." % [Sim.T[b].n, nv, Sim.evol_cout(b, nv), quoi, pv_b]
	if Sim.CORE.has(t):
		return "%s (%d lumen). %s Le commando et les drones gagnent aussi un niveau." % [Sim.CORE[t].n, Sim.CORE[t].cost, Sim.CORE[t].d]
	if Sim.RESEARCH.has(t): return "%s (%d lumen). %s" % [Sim.RESEARCH[t].n, Sim.RESEARCH[t].cost, Sim.RESEARCH[t].d]
	if Sim.T.has(t): return "%s (%d lumen). %s" % [Sim.T[t].n, Sim.T[t].cost, str(Sim.T[t].get("d", ""))]
	return ""

# Un investissement (évolution, niveau du Noyau, amélioration) demande deux appuis : le premier
# explique ce qu'il apporte, le second le lance. Une unité part au premier appui, avec son descriptif.
func _carte_touchee(t: String) -> void:
	var S: Sim = partie.S
	var maint := Time.get_ticks_msec()
	var invest: bool = t.begins_with("e:") or Sim.CORE.has(t) or Sim.RESEARCH.has(t)
	var txt := _explique(t, S, partie.moi)
	if invest and not (arme_carte == t and maint - arme_carte_t < 8000):
		arme_carte = t
		arme_carte_t = maint
		_info(txt + "\nTouche encore la carte pour lancer.", 8.0)
		return
	arme_carte = ""
	if txt != "" and not t.begins_with("p:"): _info(txt, 4.0)
	partie.action("carte", t)

# Défense d'avant-poste : premier appui, l'explication ; second appui, l'achat.
func _defense_touchee() -> void:
	var S: Sim = partie.S
	if partie.selp < 0 or partie.selp >= S.postes.size(): return
	var P: Dictionary = S.postes[partie.selp]
	if P.lv >= 3: return
	var maint := Time.get_ticks_msec()
	var cle := "pdef%d" % P.lv
	if arme_carte == cle and maint - arme_carte_t < 8000:
		arme_carte = ""
		partie.action("pdef")
		return
	arme_carte = cle
	arme_carte_t = maint
	var d: Dictionary = Sim.POSTE_DEF[P.lv]
	_info("%s (%d lumen). %s\nTouche encore le bouton pour acheter." % [d.n, d.c, d.d], 8.0)

func _info(txt: String, duree: float) -> void:
	l_info.text = txt
	p_info.visible = true
	p_info.modulate.a = 1.0
	if tw_info != null: tw_info.kill()
	tw_info = p_info.create_tween()
	tw_info.tween_interval(duree)
	tw_info.tween_property(p_info, "modulate:a", 0.0, 0.4)
	tw_info.tween_callback(func() -> void: p_info.visible = false)

# Portrait d'une carte, tiré du modèle 3D (fabriqué par outils/portraits.tscn). null si la carte n'a pas de modèle.
func _portrait(t: String, fac: String) -> Texture2D:
	var noms: Array = []
	if t.begins_with("e:"):
		var b := t.substr(2)
		noms = [b + "_" + fac + "_n2", b + "_" + fac, b]
	elif t == "noyau2" or t == "noyau3": noms = ["noyau_" + fac + "_n" + t.right(1)]
	elif t == "explo": noms = ["explo_" + fac]
	else: noms = [t + "_" + fac, t]
	for n in noms:
		var ch: String = "res://portraits/" + n + ".png"
		if ResourceLoader.exists(ch): return load(ch) as Texture2D
	return null

func _maj_cartes(S: Sim, moi: int) -> void:
	var l := _liste(S, moi)
	var sig := str(onglet) + str(l) + partie.mode
	for i in boite_onglets.get_child_count(): (boite_onglets.get_child(i) as Button).set_pressed_no_signal(i == onglet)
	if sig != sig_cartes:
		sig_cartes = sig
		for c in boite_cartes.get_children(): c.queue_free()
		cartes = {}
		if partie.mode == "pose":
			boite_cartes.add_child(bouton("POSER ICI", partie.action.bind("poser"), Vector2(230, 84), Color(0.3, 1.0, 0.5)))
			boite_cartes.add_child(bouton("Annuler", partie.action.bind("annuler_pose"), Vector2(150, 84), Color(1.0, 0.4, 0.3)))
			var e := Label.new()
			e.add_theme_font_size_override("font_size", 18)
			e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			e.custom_minimum_size = Vector2(260, 84)
			boite_cartes.add_child(e)
			cartes["_pose"] = e
		else:
			for t in l:
				var img := _portrait(t, S.fac[moi])
				var b := bouton("", _carte_touchee.bind(t), Vector2(150 if onglet == 4 else ((158 if onglet == 5 else 178) if img != null else 122), 84))
				b.add_theme_font_size_override("font_size", (13 if onglet == 5 else 14) if img != null else 15)
				if img != null:
					b.icon = img
					b.expand_icon = true
					b.add_theme_constant_override("icon_max_width", 52 if onglet == 5 else 76)
					b.add_theme_constant_override("h_separation", 2)
					b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
				boite_cartes.add_child(b)
				var x := bouton("–", partie.action.bind("annule_carte", t), Vector2(34, 30), Color(1.0, 0.4, 0.3))
				x.position = Vector2(b.custom_minimum_size.x - 36, 2)
				x.visible = false
				b.add_child(x)
				cartes[t] = [b, x]
	if partie.mode == "pose":
		var d: Dictionary = Sim.T[partie.pose_t]
		(cartes["_pose"] as Label).text = "%s (%d lumen)\n%s" % [d.n, d.cost, "Déplace la carte pour choisir l'endroit" if partie.pose_ok == "" else partie.pose_ok]
		if not p_info.visible or l_info.text != _explique(partie.pose_t, S, moi): _info(_explique(partie.pose_t, S, moi), 6.0)
		return
	# files d'attente
	var nq := {}
	var pr := {}
	for e in S.ents:
		if e.s == moi and e.isb:
			for i in e.q.size():
				var q: Dictionary = e.q[i]
				var cle: String = ("e:" + q.b) if q.t == "evol" else q.t
				nq[cle] = nq.get(cle, 0) + 1
				if i == 0: pr[cle] = maxf(pr.get(cle, 0.0), 1.0 - q.l / q.m)
	if onglet == 4:
		var o: Dictionary = S.perm[moi] if moi < S.perm.size() else {"tour": 0, "troupe": false, "engin": false, "repare": false}
		var f: Dictionary = Sim.FACTIONS[S.fac[moi]]
		var txt := {
			"p:tour": "3 tourelles\nautour de la base\n" + ("reste %d" % o.tour if o.tour > 0 else "appuie pour lancer"),
			"p:troupe": "%s\nen continu\n%s" % [Sim.T[f.troops[0]].n, "OUI" if o.troupe else "non"],
			"p:engin": "%s\nen continu\n%s" % [Sim.T[f.moto].n, "OUI" if o.engin else "non"],
			"p:repare": "Réparer\ntout seul\n%s" % ("OUI" if o.repare else "non")}
		var on := {"p:tour": o.tour > 0, "p:troupe": o.troupe, "p:engin": o.engin, "p:repare": o.repare}
		for t in cartes:
			var b: Button = cartes[t][0]
			b.text = txt[t]
			b.modulate = Color(0.6, 1.0, 0.7) if on[t] else Color(1, 1, 1, 1)
			(cartes[t][1] as Button).visible = false
		return
	for t in cartes:
		var b: Button = cartes[t][0]
		if (t as String).begins_with("e:"):
			var tt: String = t.substr(2)
			var nv: int = S.niv[moi][tt]
			var we := S.evol_pourquoi(moi, tt)
			var te := "%s\nniveau %d" % [Sim.T[tt].n, nv]
			if nq.has(t): te += "\névolue  %d %%" % int(pr.get(t, 0.0) * 100)
			elif nv >= 3: te += "\nmaximum"
			else:
				te = "%s\nvers niv. %d : %d" % [Sim.T[tt].n, nv + 1, Sim.evol_cout(tt, nv + 1)]
				if we != "" and we != "Lumen insuffisant": te += "\n" + we
			b.text = te
			b.modulate = Color(1, 1, 1, 1) if we == "" else (Color(1.0, 0.85, 0.4) if nq.has(t) or nv >= 3 else Color(0.62, 0.62, 0.68, 0.95))
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(cartes[t][1] as Button).visible = false
			continue
		var d := Sim.def(t)
		var w := S.why_not(moi, t)
		var txt: String = "%s\n%d" % [d.n, d.cost]
		if nq.has(t): txt += "\n×%d  %d %%" % [nq[t], int(pr.get(t, 0.0) * 100)]
		elif w != "" and w != "Lumen insuffisant": txt += "\n" + w
		b.text = txt
		b.modulate = Color(1, 1, 1, 1) if w == "" else Color(0.62, 0.62, 0.68, 0.95)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(cartes[t][1] as Button).visible = nq.has(t)

func _maj_actions(S: Sim, moi: int) -> void:
	var a: Array = []       # [clé, texte, couleur]
	var rouge := Color(1.0, 0.4, 0.3)
	var or_ := Color(1.0, 0.8, 0.25)
	var com = S.commando(moi)
	if partie.cible_sab != 0 and S.sab_fait[moi] == 0: a.append(["saboter", "SABOTER\n(une seule fois)", rouge])
	if not partie.sel.is_empty():
		a.append(["stop", "Halte", CYAN])
		a.append(["desel", "Lâcher", CYAN])
	if partie.selb != 0:
		var b = S.map.get(partie.selb)
		if b != null:
			if b.sab == 1 and b.fix <= 0: a.append(["remettre", "Remettre\nen état", or_])
			elif b.hp < b.mhp: a.append(["reparer", "Réparer" if not b.rep else "Arrêter\nréparation", CYAN])
			if S.niv[moi].has(b.t) and S.niv[moi][b.t] < 3 and b.prog >= 1:
				var we := S.evol_pourquoi(moi, b.t)
				a.append(["evoluer", "Évolue…" if we == "En cours" else "Évoluer\n%d" % Sim.evol_cout(b.t, S.niv[moi][b.t] + 1), or_ if we == "" else Color(0.4, 0.4, 0.45)])
			a.append(["vendre", "Vendre", rouge])
		a.append(["desel", "Lâcher", CYAN])
	if partie.selp >= 0 and partie.selp < S.postes.size() and S.postes[partie.selp].s == moi:
		var Pp: Dictionary = S.postes[partie.selp]
		if Pp.lv < 3: a.append(["pdef?", "Défense %d\n%d" % [Pp.lv + 1, Sim.POSTE_DEF[Pp.lv].c], or_ if S.poste_pourquoi(moi, partie.selp) == "" else Color(0.4, 0.4, 0.45)])
		a.append(["prallie", "Renforts\nici", CYAN])
		a.append(["desel", "Lâcher", CYAN])
	if S.ult_ready(moi): a.append(["ultime", "ULTIME", or_])
	if S.lv[moi] >= 2: a.append(["iem", "IEM" if S.emp_ready(moi) else "IEM %d s" % int(S.emp[moi] - S.t), CYAN if S.emp_ready(moi) else Color(0.4, 0.4, 0.45)])
	if com != null:
		var pret: bool = S.capa_ready(moi)
		a.append(["capa", Sim.CAPA[S.fac[moi]].n if pret else "%s %d s" % [Sim.CAPA[S.fac[moi]].n, int(S.cap_t[moi] - S.t)], or_ if pret else Color(0.4, 0.4, 0.45)])
		a.append(["commando", "Commando", CYAN])
	else: a.append(["base", "Commando\n%d s" % maxi(0, int(S.resp[moi] - S.t)), Color(0.4, 0.4, 0.45)])
	a.append(["assaut", "Ordre :\nassaut" if partie.assaut else "Ordre :\nmarche", or_ if partie.assaut else CYAN])
	a.append(["zone", "Zone" if partie.mode != "zone" else "Trace\nla zone", CYAN if partie.mode != "zone" else or_])
	a.append(["micro", "Micro", Color(0.7, 0.4, 1.0)])
	a.append(["armee", "Armée", CYAN])
	# qui est guidé en ce moment : le bouton correspondant reste allumé
	var a_com: bool = com != null and partie.sel.has(com.id)
	var a_arm: bool = partie.sel.size() > (1 if a_com else 0)
	for q in a:
		if (q[0] == "commando" and a_com) or (q[0] == "armee" and a_arm): q.append(true)
	a.append(["base", "Base", CYAN])
	a.append(["pause", "Pause", CYAN])
	var sig := ""
	for q in a: sig += q[0] + q[1] + ("*" if q.size() > 3 else "") + "|"
	if sig == sig_actions: return
	sig_actions = sig
	for c in boite_actions.get_children():
		boite_actions.remove_child(c)
		c.queue_free()
	# on remplit depuis le bas : les boutons permanents restent toujours au même endroit
	var vides := (3 - a.size() % 3) % 3
	for i in vides:
		var v := Control.new()
		v.custom_minimum_size = Vector2(88, 58)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boite_actions.add_child(v)
	for q in a:
		var b := bouton(q[1], _defense_touchee if q[0] == "pdef?" else partie.action.bind(q[0]), Vector2(88, 58), q[2])
		b.add_theme_font_size_override("font_size", 15)
		if q.size() > 3:
			var allume := _style(Color(0.95, 0.75, 0.15, 0.95), Color(1, 1, 1, 1), 3)
			for etat in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(etat, allume)
			for coul in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(coul, Color(0.05, 0.04, 0.0))
		boite_actions.add_child(b)
	var lignes := int(ceil(a.size() / 3.0))
	boite_actions.offset_top = -8 - lignes * 64

func _maj_sel(S: Sim, moi: int) -> void:
	var txt := ""
	if partie.selb != 0:
		var b = S.map.get(partie.selb)
		if b != null:
			txt = "%s niveau %d  %d %%" % [Sim.T[b.t].n, S.niveau(b), int(100 * b.hp / b.mhp)]
			if b.prog < 1: txt += "  en construction %d %%" % int(b.prog * 100)
			if b.sab == 1: txt += "  SABOTÉ" + ("  remise en état %d s" % int(b.fix) if b.fix > 0 else "  : touche « Remettre en état »")
			elif not b.q.is_empty(): txt += "  file : %d" % b.q.size()
			if b.t == "caserne" or b.t == "usine" or b.t == "noyau": txt += "  (touche le sol pour fixer le point de ralliement)"
	elif partie.selp >= 0 and partie.selp < S.postes.size():
		var Pq: Dictionary = S.postes[partie.selp]
		txt = "Avant-poste  défense %d sur 3  résistance %d %%  +%d lumen par seconde" % [Pq.lv, int(100 * Pq.hp / S.poste_pv_max(Pq)), int(Sim.POSTE_REV)]
	elif not partie.sel.is_empty():
		var c := {}
		for id in partie.sel:
			var u = S.map.get(id)
			if u != null:
				var nom: String = Sim.T[u.t].n + (" niv. %d" % S.niveau(u) if S.niveau(u) > 1 else "")
				c[nom] = c.get(nom, 0) + 1
		for k in c: txt += ("%d %s   " % [c[k], k])
		if partie.cible_sab != 0: txt = "Commando : confirme le sabotage avec le bouton rouge"
	else:
		for e in S.ents:
			if e.s == moi and e.isb and e.sab == 1 and e.fix <= 0: txt = "Un de tes bâtiments ne répond plus…"
	if partie.mode == "zone": txt = "Trace un rectangle au doigt autour de tes unités"
	info_sel.text = txt

func _maj_mini(S: Sim, moi: int) -> void:
	var N := S.N
	var d := PackedByteArray()
	d.resize(N * N * 3)
	var V: PackedByteArray = S.vis[moi]
	var X: PackedByteArray = S.expl[moi]
	for i in N * N:
		var r := 124
		var g := 104
		var b := 108
		var t := S.ter[i]
		if t == 1:
			r = 58; g = 60; b = 84
		elif t == 2:
			r = 22; g = 92; b = 190
		elif t == 3:
			r = 84; g = 78; b = 96
		if S.cr[i] > 1:
			r = 30; g = 230; b = 250
		var k := 256 if V[i] == 1 else (120 if X[i] == 1 else 0)
		d[i * 3] = (r * k) >> 8
		d[i * 3 + 1] = (g * k) >> 8
		d[i * 3 + 2] = (b * k) >> 8
	for e in S.ents:
		if e.s != moi and not S.sees(moi, e): continue
		var col: Color = Partie.COUL[S.fac[e.s]]
		var z: int = maxi(2, Sim.T[e.t].size) if e.isb else 2
		var x0 := int(e.x - z / 2.0)
		var y0 := int(e.y - z / 2.0)
		for y in range(maxi(0, y0), mini(N, y0 + z)):
			for x in range(maxi(0, x0), mini(N, x0 + z)):
				var i := (y * N + x) * 3
				d[i] = int(col.r * 255)
				d[i + 1] = int(col.g * 255)
				d[i + 2] = int(col.b * 255)
	for P in S.postes:
		if X[int(P.y) * N + int(P.x)] == 0: continue
		var cp: Color = Partie.COUL[S.fac[P.s]] if P.s >= 0 else Color.WHITE
		for y in range(int(P.y) - 2, int(P.y) + 3):
			for x in range(int(P.x) - 2, int(P.x) + 3):
				if absi(x - int(P.x)) + absi(y - int(P.y)) > 2: continue
				var i := (y * N + x) * 3
				d[i] = int(cp.r * 255)
				d[i + 1] = int(cp.g * 255)
				d[i + 2] = int(cp.b * 255)
	for P in S.pois:
		if X[int(P.y) * N + int(P.x)] == 0: continue
		for y in range(int(P.y) - 1, int(P.y) + 2):
			for x in range(int(P.x) - 1, int(P.x) + 2):
				var i := (y * N + x) * 3
				d[i] = 200 if P.etat == 0 else 255
				d[i + 1] = 90 if P.etat == 0 else 255
				d[i + 2] = 255
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RGB8, d)
	if mini.texture == null: mini.texture = ImageTexture.create_from_image(img)
	else: (mini.texture as ImageTexture).update(img)
	if OS.get_environment("LZ_SHOT") != "" and n_maj < 6: print("mini ", mini.size, " ", mini.texture, " ", mini.global_position)
	var c: Vector2 = partie.monde.case_de(partie.cam.cible)
	var k2: float = mini.size.x / N
	var l: float = partie.cam.dist * 0.55 / Monde.E
	mini_cam.position = Vector2((c.x - l * 0.8) * k2, (c.y - l * 0.5) * k2)
	mini_cam.size = Vector2(l * 1.6 * k2, l * 1.0 * k2)
