extends SceneTree
# Parties ordinateur contre ordinateur, sans affichage : godot --headless --path . -s outils/essai_sim.gd -- [camps] [graines] [minutes]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var camps := int(a[0]) if a.size() > 0 else 2
	var graines := int(a[1]) if a.size() > 1 else 2
	var minutes := float(a[2]) if a.size() > 2 else 60.0
	for g in graines:
		var auto: Array = []
		for s in camps: auto.append("normal")
		var S := Sim.create({"n": camps, "seed": 100 + g, "auto": auto, "ech": float(a[3]) if a.size() > 3 else 1.0})
		var t0 := Time.get_ticks_msec()
		var pire := 0
		var maxu := 0
		var vus := {}
		while S.over == null and S.t < minutes * 60:
			var t1 := Time.get_ticks_usec()
			S.step()
			pire = maxi(pire, Time.get_ticks_usec() - t1)
			maxu = maxi(maxu, S.ents.size())
			for e in S.ev:
				if e.k in ["sab", "fixed", "respawn", "capa", "poi", "prime", "evol", "poste", "pdef"]: vus[e.k] = str(vus.get(e.k, "")) + " %d(c%d)" % [int(S.t), e.s]
			S.ev.clear()
			if S.tick % 1200 == 0: print("  t=%d s entités %d lumen %s pire %.1f ms, %.2f ms/pas" % [int(S.t), S.ents.size(), str(S.money.map(func(v): return int(v))), pire / 1000.0, float(Time.get_ticks_msec() - t0) / S.tick])
		var d := Time.get_ticks_msec() - t0
		print("graine ", 100 + g, " camps ", S.fac, " fin ", S.over, " durée %.1f min" % (S.t / 60.0), " | calcul %.2f ms/pas en moyenne, pire %.1f ms, max %d entités" % [float(d) / S.tick, pire / 1000.0, maxu], " | stats ", S.st, " niveaux ", S.lv, S.niv, " commando ", vus, " postes ", S.postes.map(func(P): return [P.s, int(P.hp), P.lv]))
	quit()
