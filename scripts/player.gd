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
var human: Human
var backpack: Node3D
var shadow_blob: MeshInstance3D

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
	_make_human()
	# braços mecânicos
	arm1 = _mk_arm(1, 0, "fight", Color("#c9772e"))
	arm2 = _mk_arm(-1, 0, "fight", Color("#9aa3ad"))
	armh = _mk_arm(1, 1, "hook", Color("#b8962e"))
	armg = _mk_arm(-1, 1, "grab", Color("#5f8f68"))
	# sombra suave embaixo (ajuda a saber onde vai cair)
	shadow_blob = MeshInstance3D.new()
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(0.9, 0.9)
	shadow_blob.mesh = pmesh
	var sm := U.mat(Color.BLACK)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = U.tex("glow")
	sm.albedo_color = Color(0, 0, 0, 0.3)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_blob.material_override = sm
	shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_blob.top_level = true
	add_child(shadow_blob)


## Cria (ou recria) a pessoa de acordo com o gênero escolhido.
func _make_human() -> void:
	var k := "hero_girl" if G.hero.gender == "Menina" else "hero_boy"
	if human != null and human.kind == k:
		return
	var was_visible := backpack != null and backpack.visible
	if human != null:
		human.queue_free()
		human = null
	human = Human.new()
	body.add_child(human)
	human.setup(k)
	# mochila de tecnologia presa nas costas (acompanha o corpo)
	var att := BoneAttachment3D.new()
	att.bone_name = "UpperChest"
	human.skel.add_child(att)
	backpack = Node3D.new()
	att.add_child(backpack)
	backpack.scale = Vector3.ONE / Human.K
	backpack.visible = was_visible
	var shell := U.metal(Color("#5d636b"), 0.38)
	var strap := U.fabric(Color("#23262b"))
	U.add(backpack, U.rbox(0.42, 0.48, 0.17), shell, Vector3(0, 0.02, -0.22))
	U.add(backpack, U.rbox(0.36, 0.1, 0.12), U.metal(Color("#8a9099"), 0.3), Vector3(0, 0.28, -0.22))
	for sx in [-0.13, 0.13]:
		U.add(backpack, U.rbox(0.06, 0.42, 0.04), strap, Vector3(sx, 0.05, -0.04))
	var core := U.add(backpack, U.cyl(0.07, 0.07, 0.04, 20), U.glow(Color("#3ee6e0"), 2.2), Vector3(0, 0.04, -0.315))
	core.rotation.x = PI / 2
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apply_look()


func _mk_arm(s: int, t: int, role: String, tint: Color) -> Node3D:
	var a: Node3D = MechArm.new()
	body.add_child(a)
	a.setup(s, t, role, tint)
	a.visible = false
	return a


## Atualiza pele, cabelo e roupa depois que o jogador escolhe na tela de criação.
func apply_look() -> void:
	if human == null:
		return
	if human.kind != ("hero_girl" if G.hero.gender == "Menina" else "hero_boy"):
		_make_human()
		return
	var H: Dictionary = G.hero
	human.set_look(G.skin_index(H.skin), G.HAIR_MAP.get(H.style, "short02"), H.hair, G.OUTFIT_MAP.get(H.outfit, "2"))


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


# ---------------------------------------------------------------- animação do corpo (captura de movimento)
func _animate(dt: float) -> void:
	RG.t += dt
	RG.land = maxf(0.0, RG.land - dt * 3.2)
	RG.atk = maxf(0.0, RG.atk - dt * 4.0)
	RG.hurt = maxf(0.0, RG.hurt - dt * 2.5)
	var h := human
	var up := 0.0
	var v := spd * (2.4 if G.sneaking else 4.8)
	if G.phase == "menu":
		h.play("Idle")
	elif RG.hurt > 0.55:
		h.play("Hit_Chest", 0.08)
	elif climb != null:
		var p := minf(1.0, climb.t / 0.6)
		if p < 0.4:
			h.play("Jump", 0.1)
			up = 1.0
		else:
			h.play("NinjaJump_Land", 0.15)
			up = maxf(0.0, 1.0 - (p - 0.4) * 3.0)
	elif zip != null:
		h.play("Jump", 0.15)
		up = 1.0
	elif hang != null:
		h.play("NinjaJump_Idle", 0.2)
		up = 1.0
	elif not on_ground:
		if jumps >= 2 and vy > 0.0:
			h.play("NinjaJump_Start", 0.1, 1.3)
		elif vy > 2.0:
			h.play("Jump_Start", 0.1, 1.2)
		else:
			h.play("Jump", 0.25)
	elif RG.land > 0.55 and spd < 0.3:
		h.play("Jump_Land", 0.08, 1.4)
	elif RG.atk > 0.3 and spd < 0.4:
		h.play("Punch_Jab" if RG.atk_side > 0 else "Punch_Cross", 0.08, 1.5)
	elif G.sneaking:
		if spd > 0.05:
			h.play("Crouch_Fwd", 0.2, clampf(v / 1.6, 0.6, 1.8))
		else:
			h.play("Crouch_Idle", 0.25)
	elif spd > 0.05:
		if v < 2.6:
			h.play("Walk", 0.2, clampf(v / 1.9, 0.6, 1.6))
		else:
			h.play("Jog_Fwd", 0.2, clampf(v / 4.3, 0.7, 1.5))
	else:
		h.play("Idle", 0.25)
	h.arms_up = lerpf(h.arms_up, up, minf(1.0, dt * 12.0))
	h.tick(dt)
