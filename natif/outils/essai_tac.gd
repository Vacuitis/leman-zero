extends SceneTree
# Mesure le taux de victoire de l'attaquant quand l'ordinateur joue les deux camps, pour régler la force du gardien selon la taille du groupe.
func _init() -> void:
	Sim.prepare()
	var groupes := [["explo"], ["explo", "kobun"], ["explo", "char"], ["explo", "kobun", "kobun"], ["explo", "cogneur", "percerail"], ["explo", "kobun", "kobun", "kobun"], ["explo", "acolyte", "acolyte", "percerail", "char"], ["explo", "chaineur", "chaineur", "percerail", "percerail", "moto"], ["explo", "chaineur", "chaineur", "percerail", "percerail", "char", "moto"], ["explo", "cogneur", "cogneur", "cogneur", "colosse", "char", "char"]]
	for gr in groupes:
		var ligne := "%d %s :" % [gr.size(), str(gr)]
		for f10 in range(14, 26):
			var force: float = f10 * 0.05
			var g := 0
			for i in 30:
				var ents: Array = []
				for t in gr: ents.append({"t": t, "id": ents.size() + 1, "hp": float(Sim.T[t].hp), "mhp": float(Sim.T[t].hp)})
				var c := Tac.depuis(ents, 1000 + i, force)
				if c.auto() == 0: g += 1
			ligne += " %.2f=%d" % [force, g * 100 / 30]
		print(ligne)
	quit()
