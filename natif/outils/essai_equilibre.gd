extends SceneTree
# Tournoi de duels ordinateur contre ordinateur entre les quatre factions (aller et retour, plusieurs graines).
# godot --headless --path . -s outils/essai_equilibre.gd -- [graines] [échelle]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var graines := int(a[0]) if a.size() > 0 else 2
	var ech := float(a[1]) if a.size() > 1 else 1.0
	var F := ["crazy", "priest", "tough", "yakuza"]
	var gagne := {}
	var joue := {}
	var duree := 0.0
	var n := 0
	var subite := 0
	var bilan_p := [0, 0, 0, 0, 0, 0]      # parties décidées, gagnées par le premier preneur, avant-postes tenus par le vainqueur, avant-postes en tout, prises
	for f in F:
		gagne[f] = 0
		joue[f] = 0
	for g in graines:
		for i in 4:
			for j in 4:
				if i == j: continue
				var S := Sim.create({"n": 2, "seed": 300 + g * 17 + i * 4 + j, "fac": [F[i], F[j]], "auto": ["normal", "normal"], "ech": ech})
				var premier := -1
				var prises := 0
				while S.over == null and S.t < 70 * 60:
					S.step()
					for e in S.ev:
						if e.k == "poste":
							prises += 1
							if premier < 0: premier = e.s
					S.ev.clear()
				if S.over != null and S.over.win >= 0:
					var tenus := 0
					for P in S.postes:
						if P.s == S.over.win: tenus += 1
					bilan_p[0] += 1
					if S.over.win == 1: bilan_p[5] += 1
					if premier == S.over.win: bilan_p[1] += 1
					bilan_p[2] += tenus
					bilan_p[3] += S.postes.size()
					bilan_p[4] += prises
				joue[F[i]] += 1
				joue[F[j]] += 1
				n += 1
				duree += S.t
				if S.over != null:
					gagne[[F[i], F[j]][S.over.win]] += 1
					if S.over.get("sd", 0) == 1: subite += 1
				print("%s contre %s : %s en %.1f min, niveaux %s %s" % [F[i], F[j], "?" if S.over == null else [F[i], F[j]][S.over.win], S.t / 60.0, str(S.lv), str(S.niv.map(func(d): return d.caserne * 10 + d.usine))])
	print("BILAN victoires ", gagne, " sur ", joue, " | durée moyenne %.1f min | morts subites %d sur %d" % [duree / n / 60.0, subite, n])
	print("AVANT-POSTES : le premier preneur gagne %d fois sur %d ; le vainqueur en tient %d sur %d à la fin ; %d prises en tout ; le camp numéro 2 gagne %d fois" % [bilan_p[1], bilan_p[0], bilan_p[2], bilan_p[3], bilan_p[4], bilan_p[5]])
	quit()
