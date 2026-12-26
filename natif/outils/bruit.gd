extends SceneTree
# Fabrique les textures de bruit répétables utilisées par le sol : godot --headless --path . -s outils/bruit.gd
func _init() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.012
	n.fractal_octaves = 5
	n.seed = 7
	var img := n.get_seamless_image(512, 512, false, false, 0.2)
	img.save_png("res://tex/bruit.png")
	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.03
	n2.seed = 3
	var img2 := n2.get_seamless_image(512, 512, false, false, 0.2)
	img2.save_png("res://tex/cellules.png")
	quit()
