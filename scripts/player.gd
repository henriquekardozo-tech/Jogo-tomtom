extends CharacterBody3D
## O herói: corpo articulado feito de formas simples, braços mecânicos nas costas,
## andar, pular (e pulo duplo), agachar, escalar beiradas, pendurar e balançar nos ganchos.

const MechArm := preload("res://scripts/mech_arm.gd")

const PR := 0.35
const PH := 1.85
const HANG_L := 1.5
const HANG_DROP := 1.45
const GRAV := 22.0

var body: Node3D
var hips: Node3D
var spine: Node3D
var head: Node3D
var hair: Node3D
var backpack: Node3D
var LL := {}
var LR := {}
var AL := {}
var AR := {}
var eyes: Array[MeshInstance3D] = []
var lashes: Array[MeshInstance3D] = []
var shadow_blob: MeshInstance3D
var pm := {}

var arm1: Node3D
var arm2: Node3D
var armh: Node3D
var armg: Node3D

var vy := 0.0
var yaw := PI
var on_ground := true
var jumps := 0
var coyote := 0.0
var buffer := 0.0
var knock := Vector3.ZERO
var mom := Vector3.ZERO
var zip = null
var hang = null
var climb = null
var climb_cd := 0.0
var catch_cd := 0.0
var last_ring = null
var squash := 0.0
var spd := 0.0
var walk_ph := 0.0
var step_ph := 0
var invuln := 0.0
var move_in := Vector2.ZERO   # vem do teclado/joystick (x = direita, y = frente)
var cam_yaw := 0.0

# animação procedural
var RG := {"walk": 0.0, "t": 0.0, "land": 0.0, "atk": 0.0, "atk_side": 1, "hurt": 0.0, "prev_yaw": PI, "roll": 0.0, "idle": 0.0}
var cur := {}


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = PR
	cap.height = PH
	cs.shape = cap
	cs.position.y = PH / 2.0
	add_child(cs)
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(50)
	safe_margin = 0.02
	collision_mask = 3
	_build_model()


# ---------------------------------------------------------------- modelo
func _build_model() -> void:
	body = Node3D.new()
	add_child(body)
	var H: Dictionary = G.hero
	pm = {
		"skin": U.mat(H.skin, 0.55),
		"shirt": U.fabric(H.shirt),
		"pants": U.fabric(Color("#2d3561")),
		"hair": U.mat(H.hair, 0.5),
		"shoe": U.plastic(Color("#f4f4f4")),
		"sole": U.plastic(Color("#ff5d8f")),
		"eye": U.mat(Color("#111111"), 0.1),
		"white": U.mat(Color.WHITE, 0.2),
	}
	(pm.skin as StandardMaterial3D).rim_enabled = true
	(pm.skin as StandardMaterial3D).rim = 0.25
	(pm.skin as StandardMaterial3D).subsurf_scatter_enabled = true
	(pm.skin as StandardMaterial3D).subsurf_scatter_strength = 0.3
	hips = _g(body, Vector3(0, 0.64, 0))
	spine = _g(hips, Vector3(0, 0.02, 0))
	LL = _leg(-0.15)
	LR = _leg(0.15)
	U.add(spine, U.rbox(0.72, 0.66, 0.42), pm.shirt, Vector3(0, 0.34, 0))
	U.add(spine, U.rbox(0.74, 0.14, 0.44), pm.pants, Vector3(0, 0.02, 0))
	U.add(spine, U.rbox(0.3, 0.22, 0.03), U.mat(Color("#ffd23f"), 0.6), Vector3(0, 0.42, 0.215))
	AL = _arm(-0.47)
	AR = _arm(0.47)
	var neck := _g(spine, Vector3(0, 0.7, 0))
	U.add(neck, U.cyl(0.1, 0.11, 0.12, 10), pm.skin, Vector3(0, 0.04, 0))
	head = _g(neck, Vector3(0, 0.37, 0))
	U.add(head, U.sph(0.4, 32, 20), pm.skin)
	var girl: bool = H.gender == "Menina"
	for s in [-1, 1]:
		var w := U.add(head, U.sph(0.08, 14, 10), pm.white, Vector3(s * 0.14, 0.04, 0.33))
		w.scale.z = 0.6
		var e := U.add(head, U.sph(0.055, 12, 10), pm.eye, Vector3(s * 0.14, 0.04, 0.375))
		eyes.append(e)
		U.add(head, U.sph(0.018, 6, 6), U.glow(Color.WHITE, 1.0), Vector3(s * 0.14 + 0.02, 0.07, 0.42))
		U.add(head, U.sph(0.06, 8, 6), U.mat(Color("#ff9aa8"), 0.8), Vector3(s * 0.24, -0.1, 0.3))
		var ear := U.add(head, U.sph(0.07, 10, 8), pm.skin, Vector3(s * 0.4, 0, 0))
		ear.scale = Vector3(0.5, 1, 0.8)
		var brow := U.add(head, U.rbox(0.13, 0.03, 0.03), pm.hair, Vector3(s * 0.14, 0.15, 0.37))
		brow.rotation.z = -s * 0.12
		if girl:
			for k in 3:
				var l := U.add(head, U.rbox(0.012, 0.05, 0.012), pm.eye, Vector3(s * (0.17 + k * 0.025), 0.1, 0.36))
				l.rotation.z = -s * (0.3 + k * 0.25)
				lashes.append(l)
	U.add(head, U.sph(0.045, 8, 6), pm.skin, Vector3(0, -0.04, 0.4))
	U.add(head, U.rbox(0.14, 0.035, 0.03), U.mat(Color("#5a1d1d")), Vector3(0, -0.16, 0.37))
	hair = _g(head, Vector3.ZERO)
	build_hair()
	# mochila de tecnologia
	backpack = _g(spine, Vector3(0, -0.66, 0))
	backpack.visible = false
	U.add(backpack, U.rbox(0.5, 0.55, 0.2), U.metal(Color("#8a93a6"), 0.35), Vector3(0, 1.05, -0.3))
	U.add(backpack, U.rbox(0.08, 0.5, 0.06), U.fabric(Color("#1d1442")), Vector3(-0.2, 1.1, 0))
	U.add(backpack, U.rbox(0.08, 0.5, 0.06), U.fabric(Color("#1d1442")), Vector3(0.2, 1.1, 0))
	var core := U.add(backpack, U.cyl(0.11, 0.11, 0.05, 18), U.glow(Color("#3ee6e0"), 3.0), Vector3(0, 1.05, -0.41))
	core.rotation.x = PI / 2
	U.outline_tree(body, 0.015)
	# braços mecânicos
	arm1 = _mk_arm(1, 0, "fight", Color("#ff9f4a"))
	arm2 = _mk_arm(-1, 0, "fight", Color("#e6d3c9"))
	armh = _mk_arm(1, 1, "hook", Color("#ffe08a"))
	armg = _mk_arm(-1, 1, "grab", Color("#b8f5c0"))
	# sombra redonda embaixo (ajuda a saber onde vai cair)
	shadow_blob = MeshInstance3D.new()
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(0.9, 0.9)
	shadow_blob.mesh = pmesh
	var sm := U.mat(Color.BLACK)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = U.tex("glow")
	sm.albedo_color = Color(0, 0, 0, 0.45)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_blob.material_override = sm
	shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_blob.top_level = true
	add_child(shadow_blob)


func _mk_arm(s: int, t: int, role: String, tint: Color) -> Node3D:
	var a: Node3D = MechArm.new()
	body.add_child(a)
	a.setup(s, t, role, tint)
	a.visible = false
	return a


func _g(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _leg(sx: float) -> Dictionary:
	var thigh := _g(hips, Vector3(sx, 0, 0))
	U.add(thigh, U.rbox(0.24, 0.34, 0.26), pm.pants, Vector3(0, -0.15, 0))
	var knee := _g(thigh, Vector3(0, -0.31, 0))
	U.add(knee, U.sph(0.115, 12, 10), pm.pants)
	U.add(knee, U.rbox(0.21, 0.26, 0.23), pm.pants, Vector3(0, -0.13, 0))
	var foot := _g(knee, Vector3(0, -0.27, 0))
	U.add(foot, U.rbox(0.25, 0.11, 0.38), pm.shoe, Vector3(0, -0.02, 0.06))
	U.add(foot, U.rbox(0.26, 0.04, 0.4), pm.sole, Vector3(0, -0.08, 0.06))
	return {"thigh": thigh, "knee": knee, "foot": foot}


func _arm(sx: float) -> Dictionary:
	var sh := _g(spine, Vector3(sx, 0.6, 0))
	U.add(sh, U.sph(0.12, 12, 10), pm.shirt)
	U.add(sh, U.rbox(0.2, 0.27, 0.22), pm.shirt, Vector3(0, -0.13, 0))
	var el := _g(sh, Vector3(0, -0.27, 0))
	U.add(el, U.sph(0.09, 10, 8), pm.skin)
	U.add(el, U.rbox(0.15, 0.22, 0.16), pm.skin, Vector3(0, -0.11, 0))
	var hand := _g(el, Vector3(0, -0.25, 0))
	var hm := U.add(hand, U.sph(0.1, 12, 10), pm.skin)
	hm.scale = Vector3(1, 1.1, 0.8)
	U.add(hand, U.sph(0.045, 8, 6), pm.skin, Vector3(-0.07 if sx > 0 else 0.07, 0.02, 0.04))
	return {"sh": sh, "el": el, "hand": hand}


func build_hair() -> void:
	for c in hair.get_children():
		c.queue_free()
	var st: String = G.hero.style
	if st == "Careca":
		return
	var cap := U.add(hair, U.half_sph(0.43), pm.hair, Vector3(0, 0.02, -0.03))
	cap.rotation.x = -0.25
	if st == "Espetado":
		for i in 7:
			var a := i / 7.0 * TAU
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.1
			cone.height = 0.3
			var c := U.add(hair, cone, pm.hair, Vector3(cos(a) * 0.22, 0.4, sin(a) * 0.2 - 0.05))
			c.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	elif st == "Longo":
		U.add(hair, U.rbox(0.78, 0.75, 0.22), pm.hair, Vector3(0, -0.25, -0.25))
		U.add(hair, U.rbox(0.14, 0.6, 0.3), pm.hair, Vector3(-0.38, -0.2, 0))
		U.add(hair, U.rbox(0.14, 0.6, 0.3), pm.hair, Vector3(0.38, -0.2, 0))
	elif st == "Coque":
		U.add(hair, U.sph(0.19, 14, 10), pm.hair, Vector3(0, 0.42, -0.25))
	elif st == "Cacheado":
		for i in 14:
			var a := i / 14.0 * TAU
			var r := 0.38 + (i % 2) * 0.04
			U.add(hair, U.sph(0.12, 10, 8), pm.hair, Vector3(cos(a) * r * 0.9, 0.22 + (i % 3) * 0.06, sin(a) * r * 0.9 - 0.04))
	if G.hero.gender == "Menina" and st != "Careca":
		U.add(hair, U.sph(0.07, 10, 8), U.plastic(Color("#ff5d8f")), Vector3(0.28, 0.32, 0.2))
	U.outline_tree(hair, 0.015)


## Atualiza cores e cabelo depois que o jogador escolhe na tela de criação.
func apply_look() -> void:
	(pm.skin as StandardMaterial3D).albedo_color = G.hero.skin
	(pm.shirt as StandardMaterial3D).albedo_color = G.hero.shirt
	(pm.hair as StandardMaterial3D).albedo_color = G.hero.hair
	var girl: bool = G.hero.gender == "Menina"
	if girl and lashes.is_empty():
		for s in [-1, 1]:
			for k in 3:
				var l := U.add(head, U.rbox(0.012, 0.05, 0.012), pm.eye, Vector3(s * (0.17 + k * 0.025), 0.1, 0.36))
				l.rotation.z = -s * (0.3 + k * 0.25)
				lashes.append(l)
	for l in lashes:
		l.visible = girl
	build_hair()


# ---------------------------------------------------------------- entrada
func jump_press() -> void:
	buffer = 0.14


func input_dir() -> Vector2:
	var ix := move_in.x
	var iy := move_in.y
	if not G.can_move() or G.phase == "intro":
		ix = 0.0
		iy = 0.0
	var il := Vector2(ix, iy).length()
	if il > 1.0:
		ix /= il
		iy /= il
	var fx := -sin(cam_yaw)
	var fz := -cos(cam_yaw)
	var rx := cos(cam_yaw)
	var rz := -sin(cam_yaw)
	return Vector2(fx * iy + rx * ix, fz * iy + rz * ix)


# ---------------------------------------------------------------- física
func step(dt: float) -> void:
	if climb != null:
		_update_climb(dt)
	elif zip != null:
		_update_zip(dt)
	elif hang != null:
		_update_hang(dt)
	else:
		_update_walk(dt)
	_animate(dt)
	_update_shadow()
	for a in [arm1, arm2, armh, armg]:
		a.update(dt)


func _update_walk(dt: float) -> void:
	catch_cd -= dt
	var m := input_dir()
	var sneak_key: bool = Input.is_action_pressed("agachar") or G.main.sneak_toggle
	G.sneaking = sneak_key and on_ground
	var sp := 2.4 if G.sneaking else 4.8
	var moving := m.length() > 0.1
	if moving:
		var target := atan2(m.x, m.y)
		yaw = G.lerp_ang(yaw, target, dt * 12.0)
	body.rotation.y = yaw
	if _try_catch_ring():
		return
	# pulo com tolerância (coyote + buffer) e pulo duplo
	coyote -= dt
	buffer -= dt
	var floor_bouncy := _floor_bouncy()
	if buffer > 0.0 and G.can_act():
		if on_ground or coyote > 0.0:
			if floor_bouncy > 0.0:
				vy = floor_bouncy
				Sfx.play("boing")
				squash = 0.25
				G.main.once_toast("bounce", "Super pulo!")
			else:
				vy = 8.2
				Sfx.play("jump")
			on_ground = false
			coyote = 0.0
			jumps = 1
			buffer = 0.0
		elif G.owned("jump2") > 0 and jumps < 2:
			vy = 7.6
			jumps = 2
			buffer = 0.0
			Sfx.play("boing")
			G.main.burst(global_position + Vector3(0, 0.2, 0), Color("#3ee6e0"), 8, 2.0)
	var pre_vy := vy
	vy -= GRAV * dt
	velocity = Vector3(m.x * sp, vy, m.y * sp) + knock + Vector3(mom.x, 0, mom.z)
	knock *= maxf(0.0, 1.0 - dt * 6.0)
	mom *= maxf(0.0, 1.0 - dt * (12.0 if on_ground else 0.35))
	move_and_slide()
	if is_on_ceiling() and vy > 0.0:
		vy = 0.0
	if is_on_floor():
		var impact := -pre_vy
		var bouncy := _floor_bouncy()
		if bouncy > 0.0 and impact > 7.0 and not G.sneaking:
			vy = minf(bouncy, impact * 0.55)
			on_ground = false
			Sfx.play("boing")
			squash = 0.25
		else:
			if not on_ground and impact > 4.0:
				squash = 0.12
				RG.land = minf(1.0, impact / 12.0)
				Sfx.play("step")
			vy = 0.0 if vy < 0.0 else vy
			if vy <= 0.0:
				on_ground = true
				jumps = 0
				coyote = 0.12
	else:
		if on_ground:
			coyote = 0.12
		on_ground = false
	climb_cd -= dt
	if not on_ground and vy < 4.0 and climb_cd <= 0.0 and G.can_act() and moving:
		_try_ledge(m.x, m.y)
	walk_ph += dt * ((7.0 if G.sneaking else 11.0) if moving and on_ground else 0.0)
	if moving and on_ground:
		var ph := int(walk_ph / PI)
		if ph != step_ph:
			step_ph = ph
			if not G.sneaking:
				Sfx.play("step", randf_range(0.9, 1.1))
	spd = minf(1.0, m.length()) if moving else 0.0
	squash = maxf(0.0, squash - dt)
	body.scale = Vector3(1 + squash * 0.4, 1 - squash * 0.5, 1 + squash * 0.4)
	if invuln > 0.0:
		invuln -= dt
		body.visible = int(invuln * 12) % 2 == 0 or invuln <= 0.0
	else:
		body.visible = true


func _floor_bouncy() -> float:
	# procura a caixa logo embaixo dos pés (cama e pufe quicam)
	if not is_on_floor():
		return 0.0
	var p := global_position
	var best := -1.0
	var bouncy := 0.0
	for c in G.boxes:
		if p.x + 0.2 > c.x0 and p.x - 0.2 < c.x1 and p.z + 0.2 > c.z0 and p.z - 0.2 < c.z1 and absf(c.top - p.y) < 0.1 and c.top > best:
			best = c.top
			bouncy = float(c.get("bouncy", 0.0))
	return bouncy


func _update_shadow() -> void:
	var p := global_position
	var sg := G.ground_at(p.x, p.z, 0.0, p.y + 0.05)
	shadow_blob.global_position = Vector3(p.x, sg + 0.02, p.z)
	var s := clampf(1.0 - (p.y - sg) * 0.15, 0.4, 1.0)
	shadow_blob.scale = Vector3(s, 1, s)


# ---------------------------------------------------------------- escalar
func _try_ledge(mx: float, mz: float) -> void:
	var ml := Vector2(mx, mz).length()
	if ml < 0.2:
		return
	var p := global_position
	for c in G.boxes:
		if c.get("off", false) or c.has("bouncy"):
			continue
		var rel: float = c.top - p.y
		if rel < 0.4 or rel > 1.95:
			continue
		var cx := clampf(p.x, c.x0, c.x1)
		var cz := clampf(p.z, c.z0, c.z1)
		var dx := cx - p.x
		var dz := cz - p.z
		var d := Vector2(dx, dz).length()
		if d < 0.05 or d > PR + 0.3:
			continue
		if (dx * mx + dz * mz) / (d * ml) < 0.55:
			continue
		var nx := dx / d
		var nz := dz / d
		var tx: float = clampf(cx + nx * 0.38, c.x0 + 0.18, c.x1 - 0.18) if c.x1 - c.x0 > 0.4 else (c.x0 + c.x1) / 2.0
		var tz: float = clampf(cz + nz * 0.38, c.z0 + 0.18, c.z1 - 0.18) if c.z1 - c.z0 > 0.4 else (c.z0 + c.z1) / 2.0
		var room := true
		for q in G.boxes:
			if q == c or q.get("off", false):
				continue
			if tx > q.x0 - 0.2 and tx < q.x1 + 0.2 and tz > q.z0 - 0.2 and tz < q.z1 + 0.2 and q.bot < c.top + 1.7 and q.top > c.top + 0.05:
				room = false
				break
		if not room or c.top + 1.5 > G.WH:
			continue
		var hang_p := Vector3(cx - nx * 0.42, c.top - 1.62, cz - nz * 0.42)
		climb = {"t": 0.0, "from": p, "hang": hang_p, "to": Vector3(tx, c.top + 0.02, tz)}
		vy = 0.0
		mom = Vector3.ZERO
		yaw = atan2(nx, nz)
		body.rotation.y = yaw
		Sfx.play("climb")
		G.main.once_toast("climb", "Escalando!")
		return


func _update_climb(dt: float) -> void:
	var c: Dictionary = climb
	c.t += dt
	var p := minf(1.0, c.t / 0.6)
	var from: Vector3 = c.from
	var hp: Vector3 = c.hang
	var to: Vector3 = c.to
	if p < 0.3:
		global_position = from.lerp(hp, p / 0.3)
	elif p < 0.4:
		global_position = hp
	else:
		var q := (p - 0.4) / 0.6
		var e := q * q * (3.0 - 2.0 * q)
		global_position = Vector3(lerpf(hp.x, to.x, e), lerpf(hp.y, to.y, minf(1.0, e * 1.4)) + sin(q * PI) * 0.15, lerpf(hp.z, to.z, e))
	body.rotation.y = yaw
	body.scale = Vector3.ONE
	if p >= 1.0:
		global_position = to
		climb = null
		climb_cd = 0.25
		vy = 0.0
		on_ground = true
		jumps = 0


# ---------------------------------------------------------------- gancho: pendurar e balançar
func hang_point(r: Dictionary, ox: float, oz: float) -> Vector3:
	var rr := minf(HANG_L * 0.95, Vector2(ox, oz).length())
	var rp: Vector3 = r.pos
	return Vector3(rp.x + ox, rp.y - sqrt(HANG_L * HANG_L - rr * rr) - HANG_DROP, rp.z + oz)


func start_zip(r: Dictionary) -> void:
	var from := global_position
	var to := hang_point(r, 0, 0)
	var ctrl := from.lerp(to, 0.5)
	ctrl.y = maxf(from.y, to.y) + 0.8
	var dist := from.distance_to(to)
	hang = null
	var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	zip = {"t": 0.0, "dur": clampf(dist * 0.11, 0.35, 0.9), "from": from, "to": to, "ctrl": ctrl, "ring": r, "dir": dir}
	vy = 0.0
	armh.reach = r.pos
	Sfx.play("hook")
	yaw = atan2(to.x - from.x, to.z - from.z)
	G.main.once_xp("hooked", 10)


func _update_zip(dt: float) -> void:
	var z: Dictionary = zip
	z.t += dt
	var k := minf(1.0, z.t / z.dur)
	var e := 2.0 * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 2.0) / 2.0
	var u := 1.0 - e
	var a: Vector3 = z.from
	var c: Vector3 = z.ctrl
	var b: Vector3 = z.to
	global_position = a * u * u + c * 2.0 * u * e + b * e * e
	armh.reach = z.ring.pos
	body.rotation.y = yaw
	if k >= 1.0:
		zip = null
		var d: Vector3 = z.dir
		start_hang(z.ring, d.x * 3.2, d.z * 3.2)


func start_hang(r: Dictionary, vx: float, vz: float) -> void:
	var rp: Vector3 = r.pos
	var o := Vector3(global_position.x - rp.x, 0, global_position.z - rp.z)
	if o.length() > HANG_L * 0.9:
		o = o.normalized() * HANG_L * 0.9
	hang = {"ring": r, "ox": o.x, "oz": o.z, "vx": vx, "vz": vz, "t": 0.0, "along": 0.0}
	vy = 0.0
	mom = Vector3.ZERO
	on_ground = false
	jumps = 0
	armh.reach = rp
	Sfx.tone(900, 1400, 0.08, "sq", 0.04)
	G.main.burst(rp, Color("#ffd23f"), 6, 1.5)
	G.main.once_say("hangTip", "Dica", "Pendurado! Use o direcional para balançar. Pular solta e voa longe. Usar pula para outro gancho perto.", 5.0)


func release_hang(jump: bool) -> void:
	var h = hang
	if h == null:
		return
	hang = null
	armh.reach = null
	last_ring = h.ring
	catch_cd = 0.12
	if jump:
		vy = 9.2
		mom = Vector3(h.vx * 1.15, 0, h.vz * 1.15)
		var iv := input_dir()
		mom.x += iv.x * 3.2
		mom.z += iv.y * 3.2
		jumps = 1
		Sfx.play("boing")
		G.main.burst(global_position + Vector3(0, 2, 0), Color("#ffd23f"), 8, 2.0)
	else:
		vy = 0.0
		mom = Vector3(h.vx * 0.6, 0, h.vz * 0.6)
		jumps = 1
	on_ground = false


func next_ring_from(r: Dictionary, max_d: float):
	var best = null
	var best_s := 1e9
	var iv := input_dir()
	var p := global_position
	for q in G.main.rings:
		if q == r:
			continue
		var qp: Vector3 = q.pos
		var dx := qp.x - p.x
		var dz := qp.z - p.z
		var d := Vector2(dx, dz).length()
		if d > max_d:
			continue
		var score := d
		if iv.length() > 0.2:
			score -= ((dx * iv.x + dz * iv.y) / d) * 2.0
		if score < best_s:
			best_s = score
			best = q
	return best


func _update_hang(dt: float) -> void:
	var h: Dictionary = hang
	var r: Dictionary = h.ring
	h.t += dt
	var iv := input_dir()
	var Gk := 22.0 / HANG_L
	h.vx += (-Gk * h.ox + iv.x * 7.0) * dt
	h.vz += (-Gk * h.oz + iv.y * 7.0) * dt
	var damp := maxf(0.0, 1.0 - dt * 0.7)
	h.vx *= damp
	h.vz *= damp
	h.ox += h.vx * dt
	h.oz += h.vz * dt
	var rr := Vector2(h.ox, h.oz).length()
	var mx := HANG_L * 0.92
	if rr > mx:
		h.ox *= mx / rr
		h.oz *= mx / rr
		var nx: float = h.ox / mx
		var nz: float = h.oz / mx
		var rad: float = h.vx * nx + h.vz * nz
		if rad > 0.0:
			h.vx -= rad * nx
			h.vz -= rad * nz
	var hp := hang_point(r, h.ox, h.oz)
	hp.x = clampf(hp.x, -G.RX + PR, G.RX - PR)
	hp.z = clampf(hp.z, -G.RZ + PR, G.RZ - PR)
	global_position = hp
	var sp := Vector2(h.vx, h.vz).length()
	if sp > 0.4:
		yaw = G.lerp_ang(yaw, atan2(h.vx, h.vz), dt * 5.0)
	body.rotation.y = yaw
	var fx := sin(yaw)
	var fz := cos(yaw)
	h.along = (h.ox * fx + h.oz * fz) / HANG_L
	body.scale = Vector3.ONE
	armh.reach = r.pos
	buffer -= dt
	if buffer > 0.0:
		buffer = 0.0
		release_hang(true)


func _try_catch_ring() -> bool:
	if G.owned("hook") == 0 or not G.has_arm or on_ground or catch_cd > 0.0 or vy > 3.0:
		return false
	for r in G.main.rings:
		if r == last_ring and catch_cd > -0.8:
			continue
		var hp := hang_point(r, 0, 0)
		var p := global_position
		var d := Vector2(p.x - hp.x, p.z - hp.z).length()
		var dy := p.y - hp.y
		if d < 1.7 and dy > -1.3 and dy < 2.4:
			start_hang(r, mom.x * 0.6, mom.z * 0.6)
			Sfx.play("hook")
			return true
	return false


func reset_moves() -> void:
	knock = Vector3.ZERO
	zip = null
	hang = null
	climb = null
	mom = Vector3.ZERO
	armh.reach = null
	vy = 0.0


# ---------------------------------------------------------------- animação procedural do corpo
func _animate(dt: float) -> void:
	var mode := "ground"
	var o := {"speed": spd, "sneak": G.sneaking}
	if climb != null:
		mode = "climb"
		o.p = minf(1.0, climb.t / 0.6)
	elif zip != null:
		mode = "zip"
	elif hang != null:
		mode = "hang"
		o.along = hang.along
	elif not on_ground:
		mode = "air"
	o.vy = vy
	_rig_pose(dt, mode, o)


func _rig_pose(dt: float, mode: String, o: Dictionary) -> void:
	RG.t += dt
	RG.land = maxf(0.0, RG.land - dt * 3.2)
	RG.atk = maxf(0.0, RG.atk - dt * 4.0)
	RG.hurt = maxf(0.0, RG.hurt - dt * 2.5)
	var T := {"hipY": 0.64, "lean": 0.04, "twist": 0.0, "roll": 0.0, "tL": 0.0, "kL": 0.06, "tR": 0.0, "kR": 0.06, "fL": 0.0, "fR": 0.0,
		"sLx": 0.05, "sLz": -0.1, "eL": -0.2, "sRx": 0.05, "sRz": 0.1, "eR": -0.2, "hX": 0.0, "hY": 0.0, "br": 0.0}
	var rate := 14.0
	if mode == "ground":
		var sp: float = o.speed
		if sp > 0.05:
			RG.walk += dt * (6.2 if o.sneak else 10.8) * maxf(0.6, sp)
			var s := sin(RG.walk)
			var c := cos(RG.walk)
			var A: float = 0.5 if o.sneak else 0.25 + 0.6 * sp
			T.tL = s * A
			T.tR = -s * A
			T.kL = 0.12 + maxf(0.0, -c) * 1.25 * A
			T.kR = 0.12 + maxf(0.0, c) * 1.25 * A
			T.fL = -T.tL * 0.3
			T.fR = -T.tR * 0.3
			T.sLx = -s * A * 0.95
			T.sRx = s * A * 0.95
			T.eL = -(0.35 + 0.7 * A)
			T.eR = T.eL
			T.sLz = -0.15
			T.sRz = 0.15
			T.hipY = 0.62 + absf(c) * 0.05 * A
			T.lean = 0.06 + 0.2 * sp
			T.twist = s * 0.14 * A
			T.hX = -0.05
		else:
			var b := sin(RG.t * 2.0)
			T.br = b * 0.012
			T.sLx = 0.06 + b * 0.03
			T.sRx = 0.06 - b * 0.03
			T.lean = 0.03 + b * 0.01
			RG.idle += dt
			T.hY = sin(RG.idle * 0.45) * 0.45 * maxf(0.0, sin(RG.idle * 0.2))
			T.hX = sin(RG.idle * 0.3) * 0.06
		if o.sneak:
			T.hipY -= 0.15
			T.lean += 0.4
			T.tL -= 0.55
			T.tR -= 0.55
			T.kL += 0.75
			T.kR += 0.75
			T.fL -= 0.2
			T.fR -= 0.2
			T.sLx = -0.7 + T.sLx * 0.3
			T.sRx = -0.7 + T.sRx * 0.3
			T.eL = -1.35
			T.eR = -1.35
			T.sLz = -0.25
			T.sRz = 0.25
			T.hX = -0.3
	elif mode == "air":
		rate = 10.0
		if o.vy > 1.5:
			T.merge({"tL": -1.0, "kL": 1.5, "tR": 0.35, "kR": 0.55, "sLx": -2.4, "sRx": -0.4, "sLz": -0.3, "sRz": 0.6, "eL": -0.4, "eR": -0.9, "lean": 0.1, "fL": 0.3}, true)
		else:
			var f := sin(RG.t * 14.0) * 0.25
			T.merge({"tL": -0.4, "kL": 0.6, "tR": 0.15, "kR": 0.35, "sLz": -1.25 + f, "sRz": 1.25 - f, "sLx": -0.4, "sRx": -0.4, "eL": -0.5, "eR": -0.5, "lean": -0.05, "hX": 0.15}, true)
	elif mode == "hang":
		rate = 9.0
		var al: float = o.get("along", 0.0)
		var w := sin(RG.t * 3.0)
		T.merge({"sLx": -2.95, "sRx": -2.95, "sLz": -0.18, "sRz": 0.18, "eL": -0.15, "eR": -0.15}, true)
		T.tL = -al * 0.9 + w * 0.18
		T.tR = -al * 0.9 - w * 0.18
		T.kL = 0.3 + maxf(0.0, al) * 0.6
		T.kR = 0.45 + maxf(0.0, al) * 0.6
		T.lean = -al * 0.35
		T.hX = -0.25
		T.fL = 0.4
		T.fR = 0.4
	elif mode == "zip":
		T.merge({"sLx": -2.7, "sRx": -2.2, "sLz": -0.3, "sRz": 0.3, "tL": 0.5, "kL": 0.9, "tR": 0.2, "kR": 0.6, "lean": -0.2, "hX": -0.3}, true)
	elif mode == "climb":
		rate = 18.0
		var p: float = o.p
		if p < 0.4:
			T.merge({"sLx": -2.9, "sRx": -2.9, "eL": -0.2, "eR": -0.2, "tL": 0.1, "kL": 0.4, "tR": -0.1, "kR": 0.3, "lean": 0.1, "hX": -0.3}, true)
		else:
			var q := (p - 0.4) / 0.6
			T.sLx = lerpf(-2.9, -0.4, q)
			T.sRx = T.sLx
			T.eL = -1.6 * sin(q * PI) - 0.2
			T.eR = T.eL
			T.tL = lerpf(-1.5, -0.2, q)
			T.kL = lerpf(1.9, 0.3, q)
			T.tR = lerpf(0.6, 0.0, q)
			T.kR = lerpf(1.0, 0.2, q)
			T.lean = 0.6 * (1.0 - q) + 0.05
			T.hX = -0.1
	if RG.land > 0.0:
		var l: float = RG.land
		T.hipY -= 0.2 * l
		T.kL += 0.9 * l
		T.kR += 0.9 * l
		T.tL -= 0.45 * l
		T.tR -= 0.45 * l
		T.lean += 0.25 * l
		T.sLz -= 0.3 * l
		T.sRz += 0.3 * l
	if RG.atk > 0.0:
		var a := sin(RG.atk * PI)
		T.twist += -0.55 * a * RG.atk_side
		T.lean += 0.12 * a
		T.sLx += -0.8 * a if RG.atk_side > 0 else 0.3 * a
		T.sRx += -0.8 * a if RG.atk_side < 0 else 0.3 * a
	if RG.hurt > 0.0:
		T.lean -= 0.5 * RG.hurt
		T.sLz -= 0.8 * RG.hurt
		T.sRz += 0.8 * RG.hurt
		T.hX += 0.3 * RG.hurt
	var dy := wrapf(yaw - RG.prev_yaw, -PI, PI)
	RG.prev_yaw = yaw
	RG.roll = lerpf(RG.roll, clampf(-dy / maxf(dt, 1e-3) * 0.04, -0.25, 0.25) * (spd if mode == "ground" else 0.0), minf(1.0, dt * 6.0))
	T.roll = RG.roll
	if cur.is_empty():
		cur = T.duplicate()
	var k := minf(1.0, dt * rate)
	for key in T:
		cur[key] += (T[key] - cur[key]) * k
	var C := cur
	hips.position.y = C.hipY
	spine.rotation = Vector3(C.lean, C.twist, C.roll)
	spine.scale = Vector3(1, 1 + C.br, 1)
	LL.thigh.rotation.x = C.tL
	LL.knee.rotation.x = C.kL
	LL.foot.rotation.x = C.fL
	LR.thigh.rotation.x = C.tR
	LR.knee.rotation.x = C.kR
	LR.foot.rotation.x = C.fR
	AL.sh.rotation = Vector3(C.sLx, 0, C.sLz)
	AL.el.rotation.x = C.eL
	AR.sh.rotation = Vector3(C.sRx, 0, C.sRz)
	AR.el.rotation.x = C.eR
	head.rotation = Vector3(C.hX, C.hY, 0)
	var blink := fmod(RG.t, 3.7) < 0.12
	for e in eyes:
		e.scale.y = 0.15 if blink else 1.0
