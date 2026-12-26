extends SceneTree
# Vérifie qu'une partie sauvegardée puis rechargée continue exactement comme l'originale.
func _init() -> void:
	var A := Sim.create({"n": 2, "seed": 321, "auto": ["normal", "normal"]})
	for i in 3000:
		A.step()
		A.ev.clear()
	var o := A.sauve()
	var B := Sim.charge(o)
	print("octets ", o.size(), " entités ", A.ents.size(), " / ", B.ents.size())
	for i in 1500:
		A.step(); A.ev.clear()
		B.step(); B.ev.clear()
	var ok := A.ents.size() == B.ents.size() and A.money == B.money and A.tick == B.tick
	if ok:
		for i in A.ents.size():
			if A.ents[i].x != B.ents[i].x or A.ents[i].hp != B.ents[i].hp: ok = false
	print("identique après 1500 pas : ", ok, " lumen ", A.money, " ", B.money, " entités ", A.ents.size(), " ", B.ents.size())
	quit()
