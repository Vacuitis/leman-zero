extends SceneTree
# Mesure le taux de victoire de l'attaquant (toujours trois contre trois) selon la force du gardien,
# pour deux façons de jouer : l'ordinateur (a) et un joueur prudent qui ne bouge pas et tire (p).
func _init() -> void:
	Sim.prepare()
	var groupes := [["explo"], ["explo", "kobun"], ["explo", "char"], ["explo", "kobun", "kobun"], ["explo", "cogneur", "percerail"], ["explo", "char", "moto"], ["explo", "colosse", "moto"], ["explo", "acolyte", "frelon"], ["explo", "chaineur", "flammeuse"]]
	var renf := ["kobun", "percerail"]
	for gr in groupes:
		var ligne := "%d %s :" % [gr.size(), str(gr)]
		for f10 in range(14, 27, 2):
			var force: float = f10 * 0.05
			var g := [0, 0]
			for i in 60:
				for mode in 2:
					var ents: Array = []
					for t in gr: ents.append({"t": t, "id": ents.size() + 1, "hp": float(Sim.T[t].hp), "mhp": float(Sim.T[t].hp)})
					var c := Tac.depuis(ents, 1000 + i, force, renf)
					if c.auto(mode == 1) == 0: g[mode] += 1
			ligne += "  %.1f a%d p%d" % [force, g[0] * 100 / 60, g[1] * 100 / 60]
		print(ligne)
	quit()
