extends SceneTree
func _init() -> void:
	var m: Node = (load("res://tiers/tps/player/model/player.glb") as PackedScene).instantiate()
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	print(ap.get_animation_list())
	for nom in ["running_gun", "Idlecombat"]:
		var a := ap.get_animation(nom)
		print(nom, " durée ", a.length, " boucle ", a.loop_mode)
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D:
				var p0: Vector3 = a.track_get_key_value(i, 0)
				var mx := 0.0
				for k in a.track_get_key_count(i): mx = maxf(mx, (a.track_get_key_value(i, k) as Vector3).distance_to(p0))
				if mx > 0.05: print("   piste position ", a.track_get_path(i), " écart max ", mx)
	quit()
