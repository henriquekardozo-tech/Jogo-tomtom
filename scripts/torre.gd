extends Node3D
## CHEFE 2: o MEDO DE ALTURA.
## No alto do prédio fica a torre da antena. A luz lá de cima (que guia os aviões) apagou.
## A Vertigem, um redemoinho de vento com olhos de espiral, sopra rajadas para derrubar o herói.
## Subindo a torre, ele acende 3 Faróis da Coragem: a luz deixa a Vertigem tonta e aí o braço acerta.
## A Mestra M. fica lá embaixo segurando a corda de segurança e dá conselhos.

const TX := -200.0          # a torre fica longe do resto (só ela é desenhada quando a gente está lá)
const ROOF := 11.0          # metade do tamanho do terraço
const RISE := 1.8           # altura entre uma plataforma e a próxima
const R := 3.6              # raio da espiral de plataformas
const STEPS := [0.95, 0.95, 1.15, 0.95, 1.2, 0.95, 1.25, 1.0, 1.15]   # quanto a escada gira a cada plataforma
const BEACON_AT := [2, 5, 8]
const ENTRY := Vector3(TX + 6.0, 0.0, 6.5)
const HP := 6

var main: Node
var plats: Array = []       # {c, pos (centro do topo), i}
var beacons: Array = []     # {pos, plat, lit, t, light, head_m, beam}
var top_pos := Vector3.ZERO # topo da torre (luz da antena)
var top_light: OmniLight3D
var top_m: StandardMaterial3D
var stage := ""             # intro, subida, topo, fim
var checkpoint := ENTRY
var best_i := -1            # plataforma mais alta que o herói já pisou
var falls := 0
var hint_t := 0.0
var fall_t := 0.0
var mom: Human
var mom_pos := Vector3.ZERO
var V := {}                 # a Vertigem
var gust := {}              # rajada de vento
var gust_cd := 7.0
var wind: GPUParticles3D
var moon: DirectionalLight3D
var done := false
var lit_count := 0


func build(m: Node) -> void:
	main = m
	position = Vector3.ZERO
	_sky()
	_roof()
	_tower()
	_city()
	_vertigem()
	_mom()
	_wind()


# ---------------------------------------------------------------- cenário
func _solid(x0: float, x1: float, z0: float, z1: float, bot: float, top: float, opts := {}) -> Dictionary:
	return G.room.solid(TX + x0, TX + x1, z0, z1, bot, top, opts)


func _box(pos: Vector3, size: Vector3, m: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _sky() -> void:
	# luar: luz fria vinda de cima, com sombra (dá noção de altura)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("#9fb4f0")
	moon.light_energy = 1.4
	moon.shadow_enabled = true
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.directional_shadow_max_distance = 45.0
	moon.light_specular = 0.25
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	moon.look_at_from_position(Vector3(TX + 20, 30, 18), Vector3(TX, 0, 0))
	# lua e estrelas
	var lua := U.glow_sprite(self, Color("#e8eeff"), 9.0, Vector3(TX + 40, 42, -55))
	lua.modulate.a = 0.9
	U.add(self, U.sph(2.2, 24, 16), U.unshaded(Color("#f3f1e6")), Vector3(TX + 40, 42, -55), false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	mm.mesh = q
	mm.instance_count = 260
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 260:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.12, 1.3)
		var p := Vector3(TX + cos(a) * cos(e) * 85.0, sin(e) * 85.0 + 5.0, sin(a) * cos(e) * 85.0)
		var t := Transform3D(Basis.looking_at((Vector3(TX, 10, 0) - p).normalized()), p)
		t = t.scaled_local(Vector3.ONE * rng.randf_range(0.5, 1.5))
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = U.unshaded(Color("#f4f6ff"), 0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _roof() -> void:
	var conc := U.pbr("Concrete034", Color(0.78, 0.78, 0.82), 2.0)
	var wall := U.pbr("Concrete020", Color(0.85, 0.84, 0.86), 1.6)
	# terraço do prédio
	_solid(-ROOF, ROOF, -ROOF, ROOF, -0.6, 0.0, {"name": "terraco"})
	_box(Vector3(TX, -0.3, 0), Vector3(ROOF * 2, 0.6, ROOF * 2), conc)
	# muretinha em volta (não deixa cair do prédio)
	for s in [-1, 1]:
		_solid(-ROOF, ROOF, s * ROOF - 0.2, s * ROOF + 0.2, 0.0, 1.1)
		_box(Vector3(TX, 0.55, s * ROOF), Vector3(ROOF * 2, 1.1, 0.4), wall)
		_solid(s * ROOF - 0.2, s * ROOF + 0.2, -ROOF, ROOF, 0.0, 1.1)
		_box(Vector3(TX + s * ROOF, 0.55, 0), Vector3(0.4, 1.1, ROOF * 2), wall)
		# parede invisível mais alta: nem pulando dá para cair do prédio
		_solid(-ROOF - 1, ROOF + 1, s * (ROOF + 0.6) - 0.4, s * (ROOF + 0.6) + 0.4, 1.1, 30.0, {"noclimb": true})
		_solid(s * (ROOF + 0.6) - 0.4, s * (ROOF + 0.6) + 0.4, -ROOF - 1, ROOF + 1, 1.1, 30.0, {"noclimb": true})
	# casinha da escada (por onde o herói chega) e caixa d'água pequena
	var door_m := U.pbr("PaintedWood006A", Color(0.55, 0.6, 0.7), 1.0)
	_solid(6.0, 9.6, 8.2, 10.8, 0.0, 3.2, {"name": "casinha"})
	_box(Vector3(TX + 7.8, 1.6, 9.5), Vector3(3.6, 3.2, 2.6), wall)
	_box(Vector3(TX + 7.0, 1.15, 8.18), Vector3(1.2, 2.3, 0.08), door_m)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(TX + 7.0, 2.8, 7.7)
	lamp.light_color = Color("#ffd9a0")
	lamp.light_energy = 1.6
	lamp.omni_range = 7.0
	lamp.light_specular = 0.3
	add_child(lamp)
	U.add(self, U.cyl(0.12, 0.16, 0.18, 12), U.glow(Color("#ffe2b0"), 2.0), Vector3(TX + 7.0, 2.85, 7.95), false)
	_solid(-9.8, -7.2, -9.8, -7.2, 0.0, 2.4, {"name": "caixa_dagua"})
	var tank := U.add(self, U.cyl(1.3, 1.3, 2.4, 24), U.pbr("Metal009", Color(0.7, 0.74, 0.8), 1.2), Vector3(TX - 8.5, 1.2, -8.5))
	(tank.material_override as StandardMaterial3D).metallic = 0.5
	# grade de segurança no chão em volta da torre (a "rede" que a Mestra segura)
	var net := U.mat(Color("#e8c64a"), 0.6)
	for i in 4:
		var a := i * PI / 2.0
		_box(Vector3(TX + sin(a) * 2.2, 0.02, cos(a) * 2.2), Vector3(4.4 if i % 2 == 0 else 0.12, 0.03, 0.12 if i % 2 == 0 else 4.4), net, false)


func _tower() -> void:
	var red := U.paint(Color("#c8392f"))
	var white := U.paint(Color("#eeeae2"))
	var steel := U.pbr("Metal009", Color(0.62, 0.65, 0.7), 1.0)
	steel.metallic = 0.55
	var grate := U.pbr("DiamondPlate003", Color(0.8, 0.82, 0.86), 1.2)
	grate.metallic = 0.6
	var stripe := U.paint(Color("#f2c230"))
	# a torre: 4 pernas pintadas de vermelho e branco, com travessas
	var top_y := RISE * (STEPS.size() + 1) + 4.0
	_solid(-0.85, 0.85, -0.85, 0.85, 0.0, top_y, {"name": "torre", "noclimb": true})
	var seg := 2.0
	var n := int(top_y / seg)
	for k in n:
		var m := red if k % 2 == 0 else white
		for c in [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(-0.7, 0.7), Vector2(0.7, 0.7)]:
			_box(Vector3(TX + c.x, k * seg + seg / 2.0, c.y), Vector3(0.16, seg, 0.16), m)
		for s in 4:
			var a := s * PI / 2.0
			var brace := _box(Vector3(TX + sin(a) * 0.7, k * seg + seg / 2.0, cos(a) * 0.7), Vector3(1.9, 0.08, 0.08), steel)
			brace.rotation = Vector3(0, a + PI / 2.0, atan2(seg, 1.4) * (1 if k % 2 == 0 else -1))
	# antena e a luz do topo (apagada)
	_box(Vector3(TX, top_y + 1.5, 0), Vector3(0.12, 3.0, 0.12), red)
	top_m = U.glow(Color("#ff4b3a"), 0.15)
	top_pos = Vector3(TX, top_y + 3.1, 0)
	U.add(self, U.sph(0.35, 16, 12), top_m, top_pos, false)
	top_light = OmniLight3D.new()
	top_light.position = top_pos
	top_light.light_color = Color("#ff6a4a")
	top_light.light_energy = 0.0
	top_light.omni_range = 16.0
	add_child(top_light)
	# plataformas em espiral (com faixa amarela de cuidado na beirada)
	var ang := 0.4
	for i in STEPS.size() + 1:
		var last := i == STEPS.size()
		var h := RISE * (i + 1)
		var r := 0.0 if last else R
		var half := 2.3 if last else 1.15
		var cx := sin(ang) * r
		var cz := cos(ang) * r
		if last:
			h += 0.4
		var c := _solid(cx - half, cx + half, cz - half, cz + half, h - 0.25, h, {"name": "plataforma%d" % i})
		if last:
			# o topo fica em volta da torre: a coluna atravessa (o herói anda em volta dela)
			c["top"] = h
		_box(Vector3(TX + cx, h - 0.125, cz), Vector3(half * 2, 0.25, half * 2), grate)
		for e in 4:
			var ea := e * PI / 2.0
			_box(Vector3(TX + cx + sin(ea) * (half - 0.05), h + 0.005, cz + cos(ea) * (half - 0.05)), Vector3(half * 2 if e % 2 == 0 else 0.1, 0.02, 0.1 if e % 2 == 0 else half * 2), stripe, false)
		if not last:
			# braço de ferro ligando a plataforma à torre
			var arm := _box(Vector3(TX + cx * 0.55, h - 0.35, cz * 0.55), Vector3(0.12, 0.12, r * 0.9), steel)
			arm.rotation.y = ang
		plats.append({"c": c, "pos": Vector3(TX + cx, h, cz), "i": i})
		if i in BEACON_AT:
			_beacon(i, Vector3(TX + sin(ang) * (r + 0.75), h, cos(ang) * (r + 0.75)))
		if not last:
			ang += STEPS[i]


func _beacon(plat_i: int, p: Vector3) -> void:
	var post := U.add(self, U.cyl(0.08, 0.1, 1.3, 10), U.paint(Color("#3a3f4c")), p + Vector3(0, 0.65, 0))
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hm := U.glow(Color("#ffd23f"), 0.12)
	var head := U.add(self, U.sph(0.28, 16, 12), hm, p + Vector3(0, 1.45, 0), false)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	U.add(self, U.cyl(0.32, 0.22, 0.12, 14), U.paint(Color("#3a3f4c")), p + Vector3(0, 1.2, 0), false)
	var l := OmniLight3D.new()
	l.position = p + Vector3(0, 1.5, 0)
	l.light_color = Color("#ffd86b")
	l.light_energy = 0.0
	l.omni_range = 7.0
	l.light_specular = 0.3
	add_child(l)
	var beam := U.add(self, U.cyl(0.18, 0.18, 1.0, 12), U.additive(Color("#fff0a0"), 0.0), p, false)
	beam.visible = false
	var b := {"pos": p, "plat": plat_i, "lit": false, "t": 0.0, "light": l, "head_m": hm, "beam": beam, "used": false}
	beacons.append(b)
	main.inter.append({"pos": p, "r": 1.9, "label": "Acender o Farol da Coragem", "can": func(): return stage == "subida" and not b.lit and not b.used and G.phase == "torre", "act": func(): _light_beacon(b)})


func _city() -> void:
	# a cidade lá embaixo: ruas com luzes e prédios com janelas acesas (dá a sensação de altura)
	var tex := U.paint_tex(256, 256, func(x: int, y: int) -> Color:
		var road := (x % 64 < 5) or (y % 64 < 5)
		if road:
			return Color(1.0, 0.78, 0.4) if (x + y) % 9 < 3 else Color(0.22, 0.18, 0.14)
		var h := hash(Vector2i(x / 3, y / 3)) % 100
		return Color(0.95, 0.85, 0.55) if h < 4 else Color(0.05, 0.06, 0.1), true)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.25, 0.3)
	gm.albedo_texture = tex
	gm.emission_enabled = true
	gm.emission_texture = tex
	gm.emission_energy_multiplier = 0.9
	gm.uv1_scale = Vector3(6, 6, 1)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(240, 240)
	ground.mesh = pm
	ground.material_override = gm
	ground.position = Vector3(TX, -34.0, 0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	# prédios vizinhos (todos num desenho só)
	var win := U.paint_tex(64, 128, func(x: int, y: int) -> Color:
		var lit := (x % 8 > 1 and x % 8 < 6) and (y % 10 > 2 and y % 10 < 8) and (hash(Vector2i(x / 8, y / 10)) % 100 < 35)
		return Color(1.0, 0.85, 0.55) if lit else Color(0.09, 0.1, 0.14), true)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.35, 0.36, 0.42)
	bm.albedo_texture = win
	bm.emission_enabled = true
	bm.emission_texture = win
	bm.emission_energy_multiplier = 1.1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	mm.mesh = bx
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var list: Array = []
	for i in 70:
		var a := rng.randf() * TAU
		var d := rng.randf_range(20.0, 75.0)
		var w := rng.randf_range(6.0, 12.0)
		var hgt := rng.randf_range(8.0, 24.0)      # todos mais baixos que o nosso prédio: dá a sensação de altura
		list.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * PI, 0)).scaled(Vector3(w, hgt, w * rng.randf_range(0.7, 1.3))), Vector3(TX + cos(a) * d, -34.0 + hgt / 2.0, sin(a) * d)))
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# o nosso prédio (paredes que descem até a rua)
	var facade := _box(Vector3(TX, -17.3, 0), Vector3(ROOF * 2 - 0.2, 33.4, ROOF * 2 - 0.2), bm, false)
	facade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spiral_tex() -> ImageTexture:
	# olho de espiral (desenhado aqui, não é imagem de ninguém)
	return U.paint_tex(128, 128, func(x: int, y: int) -> Color:
		var dx := (x - 63.5) / 63.5
		var dy := (y - 63.5) / 63.5
		var r := sqrt(dx * dx + dy * dy)
		if r > 1.0:
			return Color(0, 0, 0, 0)
		if r > 0.93:
			return Color("#2b1f4f")
		var a := atan2(dy, dx)
		var s := fmod(r * 4.0 - a / TAU + 10.0, 1.0)
		return Color("#3b2a6e") if s < 0.32 else Color("#f6f3ff"))


func _vertigem() -> void:
	var n := Node3D.new()
	add_child(n)
	# corpo: nuvem de vento (bolotas fofas lilás) girando
	var cloud := U.mat(Color("#b9b3e6"), 0.9)
	cloud.rim_enabled = true
	cloud.rim = 0.5
	cloud.rim_tint = 0.3
	cloud.emission_enabled = true
	cloud.emission = Color("#5a4f9a")
	cloud.emission_energy_multiplier = 0.25
	var body := Node3D.new()
	n.add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 9:
		# bolotas dos lados e atrás (na frente fica o rosto)
		var a := deg_to_rad(65.0 + i * 230.0 / 8.0)
		var p := Vector3(sin(a) * 1.05, rng.randf_range(-0.35, 0.35), cos(a) * 0.8)
		var puff := U.add(body, U.sph(rng.randf_range(0.55, 0.8), 16, 12), cloud, p, false)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	U.add(body, U.sph(1.05, 24, 16), cloud, Vector3.ZERO, false)
	# rosto: dois olhos de espiral e uma boquinha
	var face := Node3D.new()
	n.add_child(face)
	var em := StandardMaterial3D.new()
	em.albedo_texture = _spiral_tex()
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	em.alpha_scissor_threshold = 0.5
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var eyes: Array = []
	for s in [-1, 1]:
		var e := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.72, 0.72)
		e.mesh = q
		e.material_override = em
		e.position = Vector3(s * 0.43, 0.2, 1.07)
		face.add_child(e)
		eyes.append(e)
	var mouth := U.add(face, U.torus(0.13, 0.05), U.mat(Color("#2b1f4f"), 0.7), Vector3(0, -0.36, 1.02), false)
	mouth.rotation.x = PI / 2
	# faixas de vento girando em volta
	var bands: Array = []
	for k in 3:
		var bm := U.additive(Color("#9fe8ff"), 0.22)
		var t := U.add(n, U.torus(1.7 + k * 0.35, 0.06), bm, Vector3(0, -0.5 + k * 0.5, 0), false)
		t.rotation = Vector3(0.3 * (k - 1), 0, 0.2 * (k - 1))
		bands.append(t)
	var glow := U.glow_sprite(n, Color("#9fb6ff"), 5.0)
	glow.modulate.a = 0.35
	# estrelinhas de tontura
	var stars := Node3D.new()
	n.add_child(stars)
	for i in 5:
		var st := U.add(stars, U.sph(0.12, 8, 6), U.glow(Color("#ffe066"), 2.0), Vector3(cos(i * TAU / 5.0) * 1.2, 1.5, sin(i * TAU / 5.0) * 1.2), false)
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.visible = false
	n.scale = Vector3.ONE * 1.5
	n.visible = false
	V = {"n": n, "body": body, "face": face, "eyes": eyes, "bands": bands, "stars": stars, "pos": Vector3(TX + 8, 6, 0), "state": "off",
		"hp": HP, "t": 0.0, "stun": 0.0, "ang": 0.0, "hit_cd": 0.0, "need": HP}


func _mom() -> void:
	mom = Human.new()
	add_child(mom)
	mom.setup("mom")
	mom.set_look(G.skin_index(G.hero.skin), "ponytail01", G.hero.hair, "1")
	mom_pos = Vector3(TX + 3.0, 0.0, 3.4)
	mom.position = mom_pos
	mom.play("Idle_FoldArms")
	# a corda de segurança que ela segura (sobe até o topo da torre)
	var rope := U.add(self, U.cyl(0.03, 0.03, 1.0, 6), U.mat(Color("#ff8a2a"), 0.8), Vector3.ZERO, false)
	rope.name = "corda"
	rope.visible = false


func _wind() -> void:
	wind = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.0, 1.5, 3.0)
	pm.direction = Vector3(1, 0, 0)
	pm.spread = 6.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 13.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	wind.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.4, 0.04)
	var wm := U.additive(Color("#dff6ff"), 0.45)
	wm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = wm
	wind.draw_pass_1 = q
	wind.amount = 60
	wind.lifetime = 0.6
	wind.emitting = false
	wind.local_coords = false
	wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wind)


# ---------------------------------------------------------------- história
func enter() -> void:
	G.phase = "cutscene"
	stage = "intro"
	var pl = main.player
	pl.reset_moves()
	pl.global_position = ENTRY
	pl.velocity = Vector3.ZERO
	pl.yaw = PI + 0.6
	pl.body.rotation.y = pl.yaw
	main.cam_yaw = 0.6
	main.cam_pitch = 0.32
	main.cam_focus = null
	main.snap_camera()
	main.set_mood("torre")
	main.ui.set_obj("")
	main.marker_pts = []
	G.hearts = G.max_hearts
	main.hud()
	checkpoint = ENTRY
	best_i = -1
	Sfx.music("calm")
	main.ui.banner("CHEFE 2", "A Torre do Vento", 3.2)
	var M := "Mestra"
	main.after(1.0, func():
		mom.play("Idle_Talking", 0.3)
		main.say(M, "Chegamos ao terraço do prédio. Está vendo a luz lá no topo da torre? Ela guia os aviões... e apagou.", 4.6)
		main.say("{n}", "Lá em cima?! É muito alto, mãe... minha barriga gelou.", 3.2)
		main.say(M, "Medo de altura é o seu corpo cuidando de você. A gente não briga com ele: a gente vai com cuidado.", 4.6)
		main.say(M, "Eu sou engenheira e já subi em muita torre. Eu seguro a corda de segurança aqui embaixo. Pode confiar.", 4.6)
		main.say(M, "Olhe sempre para o próximo passo, não para baixo. E quando o vento vier, abaixe (Shift ou C) para ficar firme.", 5.0)
		main.say("???", "Uuuuuh... ninguém sobe na MINHA torre! Eu sou a Vertigem!", 3.4, func():
			V.pos = Vector3(TX + 7.0, 6.0, -3.0)
			start_fight()
			Sfx.play("whoosh")
			main.flash(Color("#cfe6ff"), 0.3)
			Sfx.music("boss")
			main.say(M, "Acenda os três Faróis da Coragem na subida. A luz deixa a Vertigem tonta: aí acerte ela com o braço!", 5.0)))


func start_fight() -> void:
	V.state = "voa"
	V.n.visible = true
	main.ui.boss_box.visible = true
	(main.ui.boss_box.get_child(0) as Label).text = "A VERTIGEM"
	main.ui.set_boss(float(V.hp) / HP)
	G.phase = "torre"
	stage = "subida"
	_objective()


func _objective() -> void:
	var left := 0
	for b in beacons:
		if not b.used:
			left += 1
	if stage == "subida":
		main.ui.set_obj("Suba a torre e acenda os Faróis da Coragem (faltam %d)" % left)
		main.marker_pts = []
		for b in beacons:
			if not b.used:
				main.marker_pts.append(b.pos + Vector3(0, 2.2, 0))
				break
	elif stage == "topo":
		main.ui.set_obj("Suba até o topo e acenda a luz da antena")
		main.marker_pts = [plats[plats.size() - 1].pos + Vector3(0, 2.4, 1.6)]


func _light_beacon(b: Dictionary) -> void:
	b.lit = true
	b.used = true
	b.t = 0.0
	lit_count += 1
	Sfx.play("light")
	Sfx.play("magic")
	(b.head_m as StandardMaterial3D).emission_energy_multiplier = 4.0
	(b.light as OmniLight3D).light_energy = 2.4
	main.burst(b.pos + Vector3(0, 1.5, 0), Color("#ffe066"), 16, 3.0)
	main.add_xp(15)
	# o farol acende e a luz acerta a Vertigem: ela fica tonta e desce até aqui
	V.state = "tonta"
	V.stun = 8.0
	V.need = HP - lit_count * 2
	var out: Vector3 = (b.pos - Vector3(TX, b.pos.y, 0)).normalized()
	V.stun_pos = b.pos + out * 1.6 + Vector3(0, 0.9, 0)
	(b.beam as MeshInstance3D).visible = true
	main.say("Mestra", "Isso! A luz deixou ela tonta. Agora, braço nela!" if lit_count == 1 else "Mais um farol! Acerte enquanto ela está tonta!", 3.2)
	_objective()


## Caiu sem corações: recomeça no lugar mais alto que já tinha chegado.
func on_down() -> void:
	G.hearts = G.max_hearts
	main.hud()
	_back_to_checkpoint()
	main.clear_talk()
	main.say("Mestra", "Pausa. Respira fundo. Eu estou segurando a corda. Vamos de novo!", 3.4)


func _back_to_checkpoint() -> void:
	var pl = main.player
	pl.reset_moves()
	pl.global_position = checkpoint
	pl.invuln = 2.0
	main.ui.flash(Color.BLACK, 0.45)
	Sfx.play("boing")


# ---------------------------------------------------------------- combate
func targets() -> Array:
	var t: Array = []
	if V.state == "tonta":
		var p: Vector3 = V.pos
		t.append({"kind": "torre", "what": "vertigem", "pos": p, "r": 1.4, "y": p.y})
	return t


func hit(_t: Dictionary, dmg: int, _thrown: bool) -> void:
	if V.state != "tonta" or V.hit_cd > 0.0:
		return
	V.hp = maxi(0, V.hp - dmg)
	V.hit_cd = 0.25
	Sfx.play("hit")
	main.shake = 0.2
	main.burst(V.pos, Color("#cfe6ff"), 12, 4.0)
	main.ui.set_boss(float(V.hp) / HP)
	if V.hp <= 0:
		_vertigem_done()
	elif V.hp <= V.need:
		# levou o bastante: foge lá para cima
		V.state = "voa"
		V.stun = 0.0
		(V.stars as Node3D).visible = false
		gust_cd = 5.0
		Sfx.play("whoosh")
		main.say("Vertigem", "Uuuh! Mas eu fico mais forte lá no alto!", 2.6)


func _vertigem_done() -> void:
	V.state = "fim"
	stage = "topo"
	(V.stars as Node3D).visible = false
	gust = {}
	wind.emitting = false
	Sfx.play("win")
	Sfx.music("happy")
	main.flash(Color.WHITE, 0.4)
	main.add_xp(50)
	main.ui.boss_box.visible = false
	(main.ui.boss_box.get_child(0) as Label).text = "A SOMBRA"
	var p: Vector3 = V.pos
	for i in 10:
		main.spawn_coin(p.x + randf_range(-1.0, 1.0), plats[8].pos.y, p.z + randf_range(-1.0, 1.0), true)
	main.say("Vertigem", "Uuuh... eu não sumo, viu? Eu só fico pequenininha... para lembrar você de ter cuidado.", 4.2)
	main.say("Mestra", "Viu? O medo de altura não some de vez. Ele vira cuidado. E cuidado é coisa de gente corajosa.", 4.6)
	main.say("Mestra", "Agora suba até o topo e acenda a luz da antena!", 3.0)
	_objective()
	main.inter.append({"pos": plats[plats.size() - 1].pos + Vector3(0, 0, 1.6), "r": 2.6, "label": "Acender a luz da antena", "can": func(): return stage == "topo" and G.phase == "torre", "act": _finish})


func _finish() -> void:
	stage = "fim"
	G.phase = "cutscene"
	main.marker_pts = []
	main.ui.set_obj("")
	Sfx.play("magic")
	top_m.emission_energy_multiplier = 6.0
	top_light.light_energy = 3.0
	main.flash(Color("#ff9a7a"), 0.3)
	main.add_xp(40)
	# a Mestra sobe pela escada interna da torre e vem ver a vista
	main.after(1.2, func():
		var p: Vector3 = plats[plats.size() - 1].pos
		mom_pos = p + Vector3(1.3, 0, -1.3)
		mom.position = mom_pos
		mom.play("Idle_Talking", 0.3)
		main.ui.flash(Color.BLACK, 0.5)
		main.say("Mestra", "Subi pela escada de dentro da torre. Olha essa vista, %s..." % G.hero.name, 3.6)
		main.say("{n}", "Mãe... eu ainda estou com um pouquinho de medo. Mas olha a cidade inteira!", 3.6)
		main.say("Mestra", "Coragem é isso: sentir medo e subir mesmo assim, com cuidado, um passo de cada vez.", 4.4)
		main.say("Mestra", "E lembre: pedir ajuda e confiar em quem segura a sua corda também é coragem.", 4.2, func():
			mom.play("Idle_FoldArms", 0.4)
			done = true
			main.finish_phase()))


# ---------------------------------------------------------------- todo quadro
func update(dt: float) -> void:
	if not visible:
		return
	hint_t -= dt
	_update_vertigem(dt)
	_update_beacons(dt)
	mom.position = mom_pos
	if stage != "fim":
		var pp: Vector3 = main.player.global_position
		mom.rotation.y = G.lerp_ang(mom.rotation.y, atan2(pp.x - mom_pos.x, pp.z - mom_pos.z), dt * 3.0)
	mom.tick(dt)
	if G.phase != "torre":
		return
	var pl = main.player
	var pp: Vector3 = pl.global_position
	# guarda a plataforma mais alta em que o herói já pisou (é para lá que a corda puxa)
	if pl.on_ground:
		for p in plats:
			var c: Dictionary = p.c
			if p.i > best_i and absf(pp.y - c.top) < 0.15 and pp.x > c.x0 - 0.1 and pp.x < c.x1 + 0.1 and pp.z > c.z0 - 0.1 and pp.z < c.z1 + 0.1:
				best_i = p.i
				checkpoint = p.pos + Vector3(0, 0.03, 0)
				if p.i == 3 and hint_t <= 0.0:
					hint_t = 6.0
					main.say("Mestra", "Muito bem. Não olhe para baixo: olhe para a próxima plataforma.", 3.4)
	# caindo de verdade (não é descer uma plataforma de propósito): a Mestra puxa a corda de segurança
	if not pl.on_ground and pl.vy < -4.0 and pl.climb == null and pl.hang == null and pl.zip == null and best_i >= 1 and pp.y < checkpoint.y - 1.0:
		fall_t += dt
		if fall_t > 0.55:
			fall_t = 0.0
			falls += 1
			_back_to_checkpoint()
			if falls == 1:
				main.say("Mestra", "Te peguei! A corda segurou. Caiu? Tudo bem. Respira e continua.", 3.6)
			elif falls == 3:
				main.say("Mestra", "Dica: quando a Vertigem encher as bochechas, abaixe (Shift ou C) até o vento passar.", 4.2)
	else:
		fall_t = 0.0
	_update_gust(dt, pp)


func _update_beacons(dt: float) -> void:
	for b in beacons:
		var beam: MeshInstance3D = b.beam
		if beam.visible:
			b.t += dt
			var from: Vector3 = b.pos + Vector3(0, 1.45, 0)
			var to: Vector3 = V.pos
			var d := to - from
			beam.global_position = from + d / 2.0
			beam.scale = Vector3(1, d.length(), 1)
			if d.length() > 0.01:
				beam.look_at(to, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
				beam.rotate_object_local(Vector3.RIGHT, PI / 2)
			var k := clampf(1.0 - b.t / 1.2, 0.0, 1.0)
			((beam.material_override) as StandardMaterial3D).albedo_color.a = 0.6 * k
			if b.t > 1.2:
				beam.visible = false


func _update_vertigem(dt: float) -> void:
	if V.state == "off":
		return
	var n: Node3D = V.n
	V.t += dt
	V.hit_cd -= dt
	var pp: Vector3 = main.player.global_position
	for i in V.bands.size():
		(V.bands[i] as Node3D).rotate_y(dt * (2.0 + i * 0.8) * (1 if i % 2 == 0 else -1))
	(V.body as Node3D).rotate_y(dt * 0.8)
	for e in V.eyes:
		(e as Node3D).rotation.z += dt * (6.0 if V.state == "tonta" else 2.0)
	match V.state:
		"voa":
			# voa em volta da torre, um pouco acima e ao lado do herói
			var ha := atan2(pp.x - TX, pp.z)
			V.ang = G.lerp_ang(V.ang, ha + 0.9, dt * 0.8)
			var want := Vector3(TX + sin(V.ang) * 7.6, maxf(4.0, pp.y + 3.4) + sin(V.t * 1.3) * 0.5, cos(V.ang) * 7.6)
			V.pos = (V.pos as Vector3).lerp(want, minf(1.0, dt * 1.4))
			var puff := 1.0 + (0.18 if gust.get("phase", "") == "puxa" else 0.0)
			n.scale = n.scale.lerp(Vector3.ONE * 1.5 * puff, minf(1.0, dt * 4.0))
			if (V.pos as Vector3).distance_to(pp + Vector3(0, 1.0, 0)) < 2.2:
				main.hurt_player(V.pos)
		"tonta":
			V.stun -= dt
			(V.stars as Node3D).visible = true
			(V.stars as Node3D).rotate_y(dt * 4.0)
			V.pos = (V.pos as Vector3).lerp(V.stun_pos, minf(1.0, dt * 2.5))
			n.scale = n.scale.lerp(Vector3.ONE * 1.1, minf(1.0, dt * 3.0))
			gust = {}
			wind.emitting = false
			if V.stun <= 0.0:
				# acordou sem levar o bastante: o farol recarrega
				V.state = "voa"
				(V.stars as Node3D).visible = false
				lit_count -= 1
				_recharge_last()
				main.say("Mestra", "Ela acordou! Volte no farol e acenda de novo.", 3.0)
		"fim":
			n.scale = n.scale.lerp(Vector3.ONE * 0.25, minf(1.0, dt * 1.5))
			V.pos = (V.pos as Vector3).lerp(Vector3(TX + 4, (V.pos as Vector3).y + 3.0, -4), minf(1.0, dt * 0.4))
			if n.scale.x < 0.3:
				n.visible = false
				V.state = "off"
	n.position = V.pos
	var look := Vector3(pp.x, (V.pos as Vector3).y, pp.z)
	if look.distance_to(V.pos) > 0.3:
		n.look_at(look, Vector3.UP, true)


func _recharge_last() -> void:
	# o último farol aceso volta a ficar pronto para acender (a vida da Vertigem não volta)
	for i in range(beacons.size() - 1, -1, -1):
		var b: Dictionary = beacons[i]
		if b.used:
			b.used = false
			b.lit = false
			(b.head_m as StandardMaterial3D).emission_energy_multiplier = 0.5
			(b.light as OmniLight3D).light_energy = 0.4
			break
	_objective()


func _update_gust(dt: float, pp: Vector3) -> void:
	var pl = main.player
	if V.state != "voa" or stage != "subida":
		wind.emitting = false
		return
	if gust.is_empty():
		if pp.y > 1.0 and pl.climb == null:
			gust_cd -= dt
		if gust_cd <= 0.0:
			# a Vertigem enche as bochechas... e sopra de lado (pode derrubar da plataforma)
			var radial := Vector3(pp.x - TX, 0, pp.z).normalized()
			var tang := Vector3(radial.z, 0, -radial.x) * (1.0 if randf() < 0.5 else -1.0)
			gust = {"phase": "puxa", "t": 1.4, "dir": (tang * 0.85 + radial * 0.35).normalized()}
			Sfx.play("huh")
			main.once_toast("gust", "Rajada vindo! Abaixe (Shift ou C) para ficar firme")
		return
	gust.t -= dt
	var dir: Vector3 = gust.dir
	wind.global_position = pp + Vector3(0, 1.2, 0) - dir * 3.0
	(wind.process_material as ParticleProcessMaterial).direction = dir
	if gust.phase == "puxa":
		if gust.t <= 0.0:
			gust.phase = "sopra"
			gust.t = 0.9
			wind.emitting = true
			Sfx.play("whoosh")
	else:
		var k := 0.18 if G.sneaking else 1.0
		pl.knock = dir * 4.2 * k
		if gust.t <= 0.0:
			gust = {}
			wind.emitting = false
			gust_cd = randf_range(5.5, 7.5)
			if G.sneaking:
				main.once_xp("gust_ok", 10)
