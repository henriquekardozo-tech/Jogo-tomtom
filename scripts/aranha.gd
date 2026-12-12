extends Node3D
## ARANHA DE MEIA: o medo de aranha, em versão fofa feita de meia listrada.

static var sock_tex: ImageTexture

var legs: Array[Node3D] = []
var pos := Vector3.ZERO
var t := 0.0
var y := 0.0
var vy := 0.0
var hop_v := Vector3.ZERO
var cd := 0.0
var dir := 0.0


func setup(x: float, z: float) -> void:
	pos = Vector3(x, 0, z)
	t = randf() * 5.0
	dir = randf() * TAU
	if sock_tex == null:
		var img := Image.create(32, 64, false, Image.FORMAT_RGB8)
		for i in 8:
			img.fill_rect(Rect2i(0, i * 8, 32, 8), Color.WHITE if i % 2 == 1 else Color("#ff4d6d"))
		img.generate_mipmaps()
		sock_tex = ImageTexture.create_from_image(img)
	var m := U.fabric(Color.WHITE)
	m.uv1_triplanar = false
	m.uv1_scale = Vector3.ONE
	m.albedo_texture = sock_tex
	m.normal_texture = load("res://assets/mat/Fabric026/normal.jpg")
	m.normal_scale = 1.5
	var b := U.add(self, U.sph(0.3, 18, 12), m, Vector3(0, 0.3, 0))
	b.scale = Vector3(1, 0.75, 1.25)
	b.rotation.x = PI / 2
	for s in [-1, 1]:
		var e := U.add(self, U.cyl(0.07, 0.07, 0.03, 16), U.plastic(Color("#0d0b10")), Vector3(s * 0.12, 0.42, 0.32))
		e.rotation.x = PI / 2.4
		U.add(self, U.sph(0.02, 6, 6), U.glow(Color.WHITE, 1.0), Vector3(s * 0.12 + 0.02, 0.45, 0.35))
	var lm := U.fabric(Color("#2a2233"))
	for i in 8:
		var s := -1 if i < 4 else 1
		var k := i % 4
		var piv := Node3D.new()
		piv.position = Vector3(s * 0.2, 0.3, -0.2 + k * 0.14)
		add_child(piv)
		var l := U.add(piv, U.cyl(0.025, 0.025, 0.45, 6), lm, Vector3(s * 0.18, -0.08, 0))
		l.rotation.z = s * 1.1
		legs.append(piv)
	U.outline_tree(self, 0.015)
	Sfx.play("spider")


func update(dt: float, combat: bool) -> void:
	t += dt
	cd -= dt
	var pp: Vector3 = G.player.global_position
	var dx := pp.x - pos.x
	var dz := pp.z - pos.z
	var d := Vector2(dx, dz).length()
	var mv := 0.0
	if combat:
		if d < 7.0 and pp.y < 1.6:
			mv = 2.5
			dir = atan2(dx, dz)
			if d < 2.2 and cd <= 0.0 and y <= 0.0:
				vy = 5.0
				cd = 1.6
				hop_v = Vector3(dx / d * 3.5, 0, dz / d * 3.5)
				Sfx.play("spider")
		else:
			if randf() < dt * 0.6:
				dir = randf() * TAU
			mv = 1.2
	if y > 0.0 or vy > 0.0:
		vy -= 18.0 * dt
		y += vy * dt
		pos += hop_v * dt
		if y <= 0.0:
			y = 0.0
			vy = 0.0
			hop_v = Vector3.ZERO
	else:
		pos.x += sin(dir) * mv * dt
		pos.z += cos(dir) * mv * dt
	for c in G.boxes:
		if c.get("off", false) or c.top < 0.3 or c.bot > 0.5:
			continue
		var cx := clampf(pos.x, c.x0, c.x1)
		var cz := clampf(pos.z, c.z0, c.z1)
		var e := Vector2(pos.x - cx, pos.z - cz)
		if e.length() < 0.3 and e.length() > 1e-5:
			var n := e.normalized() * (0.3 - e.length())
			pos.x += n.x
			pos.z += n.y
	pos.x = clampf(pos.x, -G.RX + 0.4, G.RX - 0.4)
	pos.z = clampf(pos.z, -G.RZ + 0.4, G.RZ - 0.4)
	if d < 0.65 and absf(pp.y - y) < 0.9:
		G.main.hurt_player(pos)
	position = Vector3(pos.x, y, pos.z)
	rotation.y = dir
	for i in legs.size():
		legs[i].rotation.x = sin(t * 18.0 + i * 1.3) * 0.5 * (1.0 if mv > 0.0 else 0.2)
