extends SceneTree
# Ordres permanents : le camp 0 (joueur, sans IA) doit poser 3 tourelles et former des troupes tout seul.
func _init() -> void:
	var S := Sim.create({"n": 2, "seed": 7, "auto": ["", "facile"]})
	S.money[0] = 6000.0
	var me = null
	for e in S.ents:
		if e.s == 0 and e.t == "noyau": me = e
	var p = S.spot(0, "caserne", me.x + 5, me.y, 6, false)
	print("caserne : ", S.place(0, "caserne", p.x, p.y))
	S.ordre_perm(0, "tour")
	S.ordre_perm(0, "troupe")
	S.ordre_perm(0, "repare")
	for i in 20 * 150: S.step()
	var c := {}
	for e in S.ents:
		if e.s == 0: c[e.t] = c.get(e.t, 0) + 1
	print("après 150 s : ", c, " ordres ", S.perm[0], " lumen ", int(S.money[0]))
	var S2 := Sim.charge(S.sauve())
	print("rechargé : ", S2.perm[0])
	quit()
