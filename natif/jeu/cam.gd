class_name CamRTS
extends Node3D
# Caméra de jeu de stratégie : un doigt pour glisser, deux doigts pour zoomer et tourner.

var cam: Camera3D
var dist := 30.0
var lacet := 0.6
var tangage := 0.95
var cible := Vector3.ZERO
var visite := true
var t_visite := 0.0
var doigts := {}
var limite := 55.0
var bloque := false
var dist_min := 12.0
var dist_max := 70.0

func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.5
	cam.far = 400.0
	add_child(cam)
	_place()

func _place() -> void:
	var d := Vector3(sin(lacet) * cos(tangage), sin(tangage), cos(lacet) * cos(tangage))
	cam.position = cible + d * dist
	cam.look_at(cible + Vector3(0, 1.0, 0))

func _process(dt: float) -> void:
	if visite:
		t_visite += dt
		lacet = 0.6 + t_visite * 0.07
		dist = 30.0 + sin(t_visite * 0.21) * 9.0
		tangage = 0.80 + sin(t_visite * 0.13) * 0.22
		cible = Vector3(sin(t_visite * 0.09) * 7.0, 0, cos(t_visite * 0.11) * 5.0)
	_place()

func _glisse(rel: Vector2) -> void:
	var k := dist * 0.0016
	var droite := Vector3(cos(lacet), 0, -sin(lacet))
	var avant := Vector3(sin(lacet), 0, cos(lacet))
	cible -= droite * rel.x * k
	cible -= avant * rel.y * k * 1.4
	cible.x = clampf(cible.x, -limite, limite)
	cible.z = clampf(cible.z, -limite, limite)

func _unhandled_input(e: InputEvent) -> void:
	if bloque:
		doigts.clear()
		return
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed: doigts[t.index] = t.position
		else: doigts.erase(t.index)
		visite = false
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if doigts.size() == 1:
			_glisse(d.relative)
		elif doigts.size() >= 2 and doigts.has(d.index):
			var autre := Vector2.ZERO
			for k in doigts:
				if k != d.index:
					autre = doigts[k]
					break
			var avant: Vector2 = doigts[d.index]
			var a0 := (avant - autre)
			var a1 := (d.position - autre)
			if a0.length() > 1.0 and a1.length() > 1.0:
				dist = clampf(dist * a0.length() / a1.length(), dist_min, dist_max)
				lacet -= a0.angle_to(a1)
		doigts[d.index] = d.position
	elif e is InputEventMouseButton:
		var m := e as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_WHEEL_UP: dist = maxf(9.0, dist * 0.9); visite = false
		if m.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist = minf(80.0, dist * 1.1); visite = false
