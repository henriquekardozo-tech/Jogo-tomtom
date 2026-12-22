extends CharacterBody3D
## O herói: corpo articulado feito de formas simples, braços mecânicos nas costas,
## andar, pular (e pulo duplo), agachar, escalar beiradas, pendurar e balançar nos ganchos.

const MechArm := preload("res://scripts/mech_arm.gd")

const PR := 0.4
const PH := 2.15
const HANG_L := 1.5
const HANG_DROP := 1.7
const HS := 1.19          # tamanho do herói em relação ao desenho antigo (braços acompanham)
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
var hv := Vector2.ZERO        # velocidade no chão (x, z): acelera e freia em vez de mudar de uma vez
var walk_ph := 0.0
var step_ph := 0
var invuln := 0.0
var move_in := Vector2.ZERO   # vem do teclado/joystick (x = direita, y = frente)
var jump_hold := false        # o botão de pular está sendo segurado (segurar = gancho)
var air_t := 0.0              # tempo no ar desde que saiu do chão
var dizzy_t := 0.0            # tonto (nuvem tonta da Vertigem): anda devagar e a câmera balança
var cam_yaw := 0.0

# poderes novos dos braços (aprendidos no laboratório da Mestra)
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var dash_air := false
var light_t := 0.0
var shield_t := 0.0
var pw_cd := {"dash": 0.0, "luz": 0.0, "escudo": 0.0}
var beam: SpotLight3D
var beam_mesh: MeshInstance3D
var shield_mesh: MeshInstance3D
var shield_mat: ShaderMaterial
var fit_q: PhysicsShapeQueryParameters3D
var in_q: PhysicsShapeQueryParameters3D
var embed_t := 0.0
var safe_pos := Vector3.ZERO      # último lugar firme no chão (para destravar)
var safe_t := 0.0
var stuck_t := 0.0
var last_p := Vector3.ZERO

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
	fit_q = PhysicsShapeQueryParameters3D.new()
	fit_q.shape = cap
	fit_q.collision_mask = 5      # só paredes e móveis (camadas 1 e 3)
	fit_q.margin = 0.01
	# cápsula um pouco menor: só acusa quando o herói está mesmo "dentro" de um móvel
	var inner := CapsuleShape3D.new()
	inner.radius = PR - 0.08
	inner.height = PH - 0.3
	in_q = PhysicsShapeQueryParameters3D.new()
	in_q.shape = inner
	in_q.collision_mask = 5
	in_q.margin = 0.0
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(50)
	safe_margin = 0.02
	collision_mask = 7      # paredes/móveis grandes (1), torres de blocos em pé (2), móveis pequenos (3); brinquedo solto (4) não trava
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
	_power_fx()


## Efeitos dos poderes: facho da lanterna (sai da garra do braço) e bolha do escudo.
func _power_fx() -> void:
	beam = SpotLight3D.new()
	beam.light_color = Color("#e8f6ff")
	beam.light_energy = 0.0
	beam.spot_range = 13.0
	beam.spot_angle = 20.0
	beam.spot_attenuation = 0.8
	beam.spot_angle_attenuation = 0.75   # borda do círculo de luz mais suave
	beam.light_specular = 0.3
	beam.shadow_enabled = true
	beam.light_volumetric_fog_energy = 0.7
	beam.top_level = true
	add_child(beam)
	beam_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 2.4
	cm.height = 8.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 24
	beam_mesh.mesh = cm
	# facho visível da Lanterna. Antes era um material comum "somar luz", mas no site (modo de compatibilidade)
	# ele aparecia como uma mancha escura contra o céu da torre; com shader próprio (igual ao Escudo) fica certo.
	var bsh := Shader.new()
	bsh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float k = 1.0;
void fragment() {
	float along = clamp(1.0 - UV.y, 0.0, 1.0);
	float face = pow(abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = vec3(0.55, 0.75, 0.9) * face * (0.15 + 0.85 * along * along) * 0.22 * k;
}"""
	var bm := ShaderMaterial.new()
	bm.shader = bsh
	beam_mesh.material_override = bm
	beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_mesh.visible = false
	beam_mesh.top_level = true
	add_child(beam_mesh)
	shield_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.55
	sm.height = 3.1
	shield_mesh.mesh = sm
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float k = 1.0;
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float lines = smoothstep(0.92, 1.0, abs(sin((UV.y * 40.0) - TIME * 3.0)));
	ALBEDO = vec3(0.35, 0.85, 1.0) * (f * 1.6 + lines * 0.25 + 0.05) * k;
}"""
	shield_mat = ShaderMaterial.new()
	shield_mat.shader = sh
	shield_mesh.material_override = shield_mat
	shield_mesh.position.y = 1.15
	shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_mesh.visible = false
	add_child(shield_mesh)


## Usa o poder escolhido (Impulso, Lanterna ou Escudo).
func use_power() -> void:
	var p: String = G.power
	if p == "" or not G.can_act() or hang != null or zip != null or climb != null:
		return
	if pw_cd[p] > 0.0:
		Sfx.play("block")
		return
	match p:
		"dash":
			if not on_ground and dash_air:
				return
			var m := input_dir()
			var d := Vector3(m.x, 0, m.y) if m.length() > 0.2 else Vector3(sin(yaw), 0, cos(yaw))
			dash_dir = d.normalized()
			dash_t = 0.26
			pw_cd.dash = 0.6
			dash_air = not on_ground
			yaw = atan2(dash_dir.x, dash_dir.z)
			body.rotation.y = yaw
			Sfx.play("whoosh", 0.7)
			G.main.burst(global_position + Vector3(0, 1.0, 0), Color("#7fe3ff"), 10, 3.0)
		"luz":
			light_t = 8.0 if G.bonus_on("marie") else 4.0     # Brilho da Marie: dura o dobro
			pw_cd.luz = 5.0
			Sfx.play("magic")
		"escudo":
			shield_t = 2.6
			pw_cd.escudo = 4.0
			Sfx.tone(300, 900, 0.25, "tri", 0.08)
	G.main.on_power(p)


func power_frac(p: String) -> float:
	var full: float = {"dash": 0.6, "luz": 5.0, "escudo": 4.0}.get(p, 1.0)
	return 1.0 - clampf(pw_cd.get(p, 0.0) / full, 0.0, 1.0)


func _update_powers(dt: float) -> void:
	for k in pw_cd:
		pw_cd[k] = maxf(0.0, pw_cd[k] - dt)
	# lanterna: o braço estica para a frente e a luz sai da garra
	light_t = maxf(0.0, light_t - dt)
	var lk := clampf(light_t / 0.4, 0.0, 1.0)
	beam.visible = light_t > 0.0
	beam_mesh.visible = light_t > 0.0
	if light_t > 0.0:
		var fwd := Vector3(sin(yaw), -0.1, cos(yaw)).normalized()
		arm1.reach = global_position + Vector3(0, 1.9, 0) + fwd * 1.6
		var src: Vector3 = arm1.claw_world() + fwd * 0.15
		beam.global_position = src
		beam.look_at(src + fwd, Vector3.UP)
		beam.light_energy = 5.5 * lk * (0.96 + sin(G.time * 31.0) * 0.04)
		beam_mesh.global_position = src + fwd * 4.0
		beam_mesh.look_at(src + fwd * 9.0, Vector3.UP)
		beam_mesh.rotate_object_local(Vector3.RIGHT, PI / 2)
		(beam_mesh.material_override as ShaderMaterial).set_shader_parameter("k", lk)
	elif arm1.reach != null:
		arm1.reach = null
	# escudo
	shield_t = maxf(0.0, shield_t - dt)
	shield_mesh.visible = shield_t > 0.0
	if shield_t > 0.0:
		var sk := clampf(shield_t / 0.4, 0.0, 1.0)
		shield_mat.set_shader_parameter("k", sk * (0.85 + sin(G.time * 12.0) * 0.15))
		shield_mesh.scale = Vector3.ONE * (0.9 + 0.1 * sk)


## A luz da lanterna está acertando este ponto?
func lit(p: Vector3, max_d := 12.0, cos_a := 0.93) -> bool:
	if light_t <= 0.0:
		return false
	var src := beam.global_position
	var d := p - src
	var dl := d.length()
	if dl > max_d or dl < 0.01:
		return false
	var fwd := Vector3(sin(yaw), -0.1, cos(yaw)).normalized()
	return d.normalized().dot(fwd) > cos_a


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
	a.scale = Vector3.ONE * HS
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
	_update_powers(dt)
	_animate(dt)
	_update_shadow()
	for a in [arm1, arm2, armh, armg]:
		a.update(dt)


func _update_walk(dt: float) -> void:
	catch_cd -= dt
	air_t = 0.0 if on_ground else air_t + dt
	var m := input_dir()
	var sneak_key: bool = Input.is_action_pressed("agachar") or G.main.sneak_toggle
	G.sneaking = sneak_key and on_ground
	var sp := 2.4 if G.sneaking else 4.8
	if dizzy_t > 0.0:
		dizzy_t -= dt
		sp *= 0.5
	var moving := m.length() > 0.1
	if moving:
		var target := atan2(m.x, m.y)
		yaw = G.lerp_ang(yaw, target, dt * (13.0 if on_ground else 8.0))
	body.rotation.y = yaw
	# acelera e freia rápido, mas não de uma vez: o corpo tem "peso" e as curvas ficam redondas
	var want := m * sp
	var acc := 0.0
	if on_ground:
		acc = 30.0 if moving else 40.0
		if moving and want.dot(hv) < 0.0:
			acc = 60.0          # virou para trás: freia forte
	else:
		acc = 22.0 if moving else 5.0
	hv = hv.move_toward(want, acc * dt)
	# beirada tem prioridade sobre o gancho automático (antes o gancho "roubava" o pulo perto do armário)
	if not on_ground and vy < 4.0 and climb_cd <= 0.0 and G.can_act() and moving:
		_try_ledge(m.x, m.y)
		if climb != null:
			return
	if _try_catch_ring() or _try_zip_hold():
		return
	# pulo com tolerância (coyote + buffer) e pulo duplo
	coyote -= dt
	buffer -= dt
	var floor_bouncy := _floor_bouncy()
	if buffer > 0.0 and G.can_act() and on_ground and floor_bouncy <= 0.0:
		# pulo de frente para um móvel alto (armário, estante): sobe direto pela beirada
		var fl := ledge_info(m.x, m.y, 1.3, 3.7, PR + 0.45) if moving else climb_front_info()
		if not fl.is_empty():
			buffer = 0.0
			_start_climb(fl)
			return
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
			vy = 10.4 if G.bonus_on("valentina") else 7.6     # Pulo da Valentina: bem mais alto
			jumps = 2
			buffer = 0.0
			Sfx.play("boing")
			G.main.burst(global_position + Vector3(0, 0.2, 0), Color("#3ee6e0"), 8, 2.0)
	var pre_vy := vy
	vy -= GRAV * dt
	# Asas da Amelia: segurando o pulo no ar (sem gancho por perto), cai devagar planando
	var glide: bool = G.bonus_on("amelia") and jump_hold and not on_ground and air_t > 0.3 and vy < -2.2 and G.can_act()
	if glide:
		vy = maxf(vy, -2.2)
	_show_wings(glide)
	velocity = Vector3(hv.x, vy, hv.y) + knock + Vector3(mom.x, 0, mom.z)
	if dash_t > 0.0:
		# Impulso: o braço empurra o herói para a frente, rápido e reto
		dash_t -= dt
		vy = 0.0
		velocity = dash_dir * 16.0
		G.main.dash_tick(global_position, dash_dir)
	knock *= maxf(0.0, 1.0 - dt * 6.0)
	mom *= maxf(0.0, 1.0 - dt * (12.0 if on_ground else 0.35))
	# move_and_slide usa o tempo real do quadro; num engasgo (celular lento, carregando) esse tempo
	# fica enorme e o herói "voava" longe de uma vez. O jogo anda no passo limitado (dt).
	var real_dt := get_process_delta_time()
	if real_dt > dt + 0.0001:
		velocity *= dt / real_dt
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
				squash = 0.12 if impact < 9.0 else 0.22
				RG.land = minf(1.0, impact / 12.0)
				Sfx.play("step")
				if impact > 8.5:
					G.main.dust(global_position, clampf(impact / 12.0, 0.7, 1.3))
			vy = 0.0 if vy < 0.0 else vy
			if vy <= 0.0:
				on_ground = true
				jumps = 0
				dash_air = false
				coyote = 0.12
	else:
		if on_ground:
			coyote = 0.12
		on_ground = false
	_unstick(dt, moving)
	climb_cd -= dt
	if not on_ground and vy < 4.0 and climb_cd <= 0.0 and G.can_act() and moving:
		_try_ledge(m.x, m.y)
	spd = minf(1.0, hv.length() / sp) if hv.length() > 0.05 else 0.0
	walk_ph += dt * ((7.0 if G.sneaking else 11.0) * maxf(spd, 0.35) if moving and on_ground else 0.0)
	if moving and on_ground:
		var ph := int(walk_ph / PI)
		if ph != step_ph:
			step_ph = ph
			if not G.sneaking:
				Sfx.play("step", randf_range(0.9, 1.1))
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


## O herói cabe neste lugar (pés em p) sem encostar em nada?
func fits_at(p: Vector3) -> bool:
	fit_q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, PH / 2.0, 0))
	fit_q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(fit_q, 1).is_empty()


## Está "dentro" de algum móvel (preso)?
func embedded() -> bool:
	in_q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, PH / 2.0 + 0.02, 0))
	in_q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(in_q, 1).is_empty()


## Anti-trava: guarda o último lugar firme e, se o herói ficar preso dentro de um móvel
## ou entalado no ar sem conseguir sair, solta ele no lugar livre mais perto.
func _unstick(dt: float, moving: bool) -> void:
	var p := global_position
	safe_t -= dt
	if on_ground and safe_t <= 0.0:
		safe_t = 0.3
		if fits_at(p + Vector3(0, 0.03, 0)):
			safe_pos = p
	# 1) dentro de um móvel
	if embedded():
		embed_t += dt
	else:
		embed_t = 0.0
	# 2) entalado no ar: não está no chão, mas também não cai nem anda
	var moved := p.distance_to(last_p)
	last_p = p
	if not on_ground and moved < 0.004 and climb == null and hang == null and zip == null:
		stuck_t += dt
	else:
		stuck_t = 0.0
	# caiu para fora do mundo: volta para o último lugar firme
	if p.y < -6.0 and safe_pos != Vector3.ZERO:
		global_position = safe_pos + Vector3(0, 0.03, 0)
		velocity = Vector3.ZERO
		vy = 0.0
		return
	if embed_t > 0.35 or stuck_t > 0.8:
		embed_t = 0.0
		stuck_t = 0.0
		_free_me(p)


func _free_me(p: Vector3) -> void:
	# procura um lugar livre em volta (mais perto primeiro); se não achar, volta ao último lugar firme
	for r in [0.5, 0.9, 1.4]:
		for i in 8:
			var a := i * TAU / 8.0
			for up in [0.05, 0.6]:
				var q := p + Vector3(cos(a) * r, up, sin(a) * r)
				if fits_at(q):
					global_position = q
					velocity = Vector3.ZERO
					vy = 0.0
					return
	if safe_pos != Vector3.ZERO and fits_at(safe_pos + Vector3(0, 0.03, 0)):
		global_position = safe_pos + Vector3(0, 0.03, 0)
		velocity = Vector3.ZERO
		vy = 0.0
		G.main.burst(global_position + Vector3(0, 1.0, 0), Color("#3ee6e0"), 10, 2.0)


# ---------------------------------------------------------------- escalar
func ledge_info(mx: float, mz: float, rmin: float, rmax: float, reach := PR + 0.3) -> Dictionary:
	# procura a beirada de um móvel na direção (mx, mz) onde o herói cabe de verdade em cima
	var ml := Vector2(mx, mz).length()
	if ml < 0.2:
		return {}
	var p := global_position
	for c in G.boxes:
		if c.get("off", false) or c.has("bouncy") or c.get("noclimb", false):
			continue
		if c.top - c.bot > 4.5:
			continue      # parede (não dá para subir em cima da parede e sair do quarto)
		var rel: float = c.top - p.y
		if rel < rmin or rel > rmax:
			continue
		var cx := clampf(p.x, c.x0, c.x1)
		var cz := clampf(p.z, c.z0, c.z1)
		var dx := cx - p.x
		var dz := cz - p.z
		var d := Vector2(dx, dz).length()
		if d < 0.05 or d > reach:
			continue
		if (dx * mx + dz * mz) / (d * ml) < 0.55:
			continue
		var nx := dx / d
		var nz := dz / d
		# onde o herói vai ficar em cima: tem que caber de verdade (sem bater no teto ou em outro móvel)
		for inset in [0.42, 0.62, 0.85]:
			var tx: float = clampf(cx + nx * inset, c.x0 + 0.18, c.x1 - 0.18) if c.x1 - c.x0 > 0.4 else (c.x0 + c.x1) / 2.0
			var tz: float = clampf(cz + nz * inset, c.z0 + 0.18, c.z1 - 0.18) if c.z1 - c.z0 > 0.4 else (c.z0 + c.z1) / 2.0
			if fits_at(Vector3(tx, c.top + 0.04, tz)):
				return {"box": c, "to": Vector3(tx, c.top + 0.02, tz), "nx": nx, "nz": nz, "cx": cx, "cz": cz}
	return {}


func _start_climb(L: Dictionary) -> void:
	var c: Dictionary = L.box
	var p := global_position
	var hang_p := Vector3(L.cx - L.nx * 0.48, maxf(c.top - 1.62 * HS, p.y), L.cz - L.nz * 0.48)
	# do chão até um móvel alto o herói pula e se agarra: a subida demora um pouquinho mais
	var dur := 0.6 + clampf((c.top - p.y - 1.6) * 0.12, 0.0, 0.25)
	climb = {"t": 0.0, "dur": dur, "from": p, "hang": hang_p, "to": L.to}
	vy = 0.0
	hv = Vector2.ZERO
	mom = Vector3.ZERO
	knock = Vector3.ZERO
	yaw = atan2(L.nx, L.nz)
	body.rotation.y = yaw
	Sfx.play("climb")
	G.main.once_toast("climb", "Escalando!")


func _try_ledge(mx: float, mz: float) -> void:
	var L := ledge_info(mx, mz, 0.4, 2.4)
	if not L.is_empty():
		_start_climb(L)


func climb_front_info() -> Dictionary:
	# no chão, de frente para um móvel alto: dá para escalar direto (botão Usar ou pulo)
	if not on_ground or climb != null or hang != null or zip != null:
		return {}
	return ledge_info(sin(yaw), cos(yaw), 1.3, 3.7, PR + 0.45)


func climb_front() -> bool:
	var L := climb_front_info()
	if L.is_empty():
		return false
	_start_climb(L)
	return true


func _update_climb(dt: float) -> void:
	var c: Dictionary = climb
	c.t += dt
	var p := minf(1.0, c.t / float(c.get("dur", 0.6)))
	var from: Vector3 = c.from
	var hp: Vector3 = c.hang
	var to: Vector3 = c.to
	if p < 0.3:
		global_position = from.lerp(hp, p / 0.3)
	elif p < 0.4:
		global_position = hp
	else:
		# primeiro puxa o corpo para cima da beirada, depois anda para cima do móvel
		var q := (p - 0.4) / 0.6
		var ey := minf(1.0, q / 0.6)
		ey = ey * ey * (3.0 - 2.0 * ey)
		var ex := clampf((q - 0.45) / 0.55, 0.0, 1.0)
		ex = ex * ex * (3.0 - 2.0 * ex)
		global_position = Vector3(lerpf(hp.x, to.x, ex), lerpf(hp.y, to.y, ey) + sin(q * PI) * 0.12, lerpf(hp.z, to.z, ex))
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
	hv = Vector2.ZERO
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
	hv = Vector2.ZERO
	mom = Vector3.ZERO
	on_ground = false
	jumps = 0
	armh.reach = rp
	Sfx.tone(900, 1400, 0.08, "sq", 0.04)
	G.main.burst(rp, Color("#ffd23f"), 6, 1.5)
	G.main.once_say("hangTip", "Mestra M.", "Pendurado! Use o direcional para balançar. Aperte {pular} para soltar e voar longe. Se continuar SEGURANDO {pular}, o braço pega o próximo gancho.", 5.0)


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


## Segurando o pulo, no ar, perto de um gancho: o braço agarra.
func _try_catch_ring() -> bool:
	if not jump_hold or G.owned("hook") == 0 or not G.has_arm or on_ground or catch_cd > 0.0 or vy > 3.0:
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


## Segurando o pulo no ar, com um gancho ao alcance: o braço dispara e puxa até ele.
## Acabou de soltar de um gancho e continua segurando: vai para o próximo da trilha.
func _try_zip_hold() -> bool:
	if not jump_hold or G.owned("hook") == 0 or not G.has_arm or on_ground or not G.can_act():
		return false
	if air_t < 0.2 or vy > 2.5 or catch_cd > 0.0:
		return false
	var r = ring_in_reach()
	if r == null:
		return false
	start_zip(r)
	return true


## O gancho que o braço alcança agora (ou null): o próximo da trilha se acabou de soltar de um,
## senão o mais perto que está acima do herói.
func ring_in_reach():
	var p := global_position
	if last_ring != null and catch_cd > -1.0:
		var n = next_ring_from(last_ring, 5.6)
		if n != null:
			return n
	var best = null
	var bd := 99.0
	for r in G.main.rings:
		if r == last_ring and catch_cd > -0.8:
			continue
		var rp: Vector3 = r.pos
		var d := Vector2(rp.x - p.x, rp.z - p.z).length()
		var reach := 4.8 + (2.0 if G.bonus_on("katherine") else 0.0)
		if d < reach and rp.y > p.y + 1.0 and rp.y < p.y + 6.5 and d < bd:
			bd = d
			best = r
	return best


var wings: Node3D


func _show_wings(on: bool) -> void:
	if not on and wings == null:
		return
	if wings == null:
		wings = Node3D.new()
		backpack.add_child(wings)
		wings.position = Vector3(0, 0.15, -0.12)
		var wm := U.plastic(Color("#e8f6ff"))
		var edge := U.glow(Color("#7fe3ff"), 1.6)
		for s in [-1, 1]:
			var w := U.add(wings, U.rbox(0.9, 0.05, 0.36), wm, Vector3(s * 0.55, 0, 0), false)
			w.rotation.z = s * 0.12
			var e := U.add(w, U.rbox(0.9, 0.02, 0.06), edge, Vector3(0, 0.03, -0.16), false)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wings.visible = on
	if on:
		wings.rotation.z = sin(G.time * 6.0) * 0.06


func reset_moves() -> void:
	knock = Vector3.ZERO
	hv = Vector2.ZERO
	zip = null
	hang = null
	climb = null
	mom = Vector3.ZERO
	armh.reach = null
	vy = 0.0
	buffer = 0.0     # pulo apertado antes de um teleporte não dispara depois (subia sozinho na cadeira)
	dash_t = 0.0
	light_t = 0.0
	shield_t = 0.0
	dizzy_t = 0.0
	safe_pos = Vector3.ZERO
	embed_t = 0.0
	stuck_t = 0.0
	last_p = global_position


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
		var p := minf(1.0, climb.t / float(climb.get("dur", 0.6)))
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
	elif dash_t > 0.0:
		h.play("Sprint", 0.06, 1.8)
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
	# corpo vivo: inclina para dentro das curvas, para a frente ao arrancar e "amassa" um pouco ao cair
	var free := on_ground and climb == null and hang == null and zip == null and dash_t <= 0.0
	var rate := angle_difference(float(RG.prev_yaw), yaw) / maxf(dt, 0.001)
	RG.prev_yaw = yaw
	var roll_t := clampf(-rate * 0.03 * spd, -0.15, 0.15) if free else 0.0
	RG.roll = lerpf(float(RG.roll), roll_t, minf(1.0, dt * 8.0))
	var acc_v := (spd - float(RG.get("prev_spd", 0.0))) / maxf(dt, 0.001)
	RG.prev_spd = spd
	var pitch_t := clampf(acc_v * 0.012, -0.07, 0.09) if free else 0.0
	RG.pitch = lerpf(float(RG.get("pitch", 0.0)), pitch_t, minf(1.0, dt * 6.0))
	body.rotation.x = RG.pitch
	body.rotation.z = RG.roll
	var sq := clampf(squash / 0.25, 0.0, 1.0)
	sq = sin(sq * PI * 0.5) * 0.09 if free else 0.0
	body.scale = Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)
