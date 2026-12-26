extends SceneTree
# Vérifie la compréhension des phrases (sans micro).
func _init() -> void:
	for p in ["Scinde l'armée en deux groupes", "Groupe un, va au nord et groupe deux à l'ouest", "Construis trois tourelles autour de la base dès que possible",
			"Tout le monde attaque la base ennemie", "Forme des troupes en continu", "Arrête les troupes", "Retraite !", "Pause", "Le commando va au sud-est",
			"Groupe deux, attaque", "Construis une usine puis une caserne", "Répare les bâtiments tout seul", "Envoie le groupe un explorer à droite", "Des motos en continu", "Halte", "Bonjour"]:
		print(p, "  =>  ", Voix.comprend(p))
	quit()
