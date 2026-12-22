extends Node3D
## CHEFE 2: o MEDO DE ALTURA.
## No alto do prédio fica a torre da antena. A luz lá de cima (que guia os aviões) apagou.
## A Vertigem, um redemoinho de vento com olhos de espiral, sopra rajadas para derrubar o herói.
## Subindo a torre, ele acende 3 Faróis da Coragem: a luz deixa a Vertigem tonta e aí o braço acerta.
## A Mestra M. fica lá embaixo segurando a corda de segurança e dá conselhos.
## Depois dos faróis a Vertigem foge para o alto: o herói atravessa a PONTE DAS NUVENS
## (algumas nuvens são de mentira: a Lanterna mostra quais) e, no TOPO da torre, enfrenta a
## Vertigem de novo: ela sopra mais forte e joga NUVENS TONTAS (o Escudo bloqueia). Quando
## ela cansa de soprar, desce tonta e o braço acerta.

const TX := -200.0          # a torre fica longe do resto (só ela é desenhada quando a gente está lá)
const ROOF := 11.0          # metade do tamanho do terraço
const RISE := 1.8           # altura entre uma plataforma e a próxima
const R := 3.6              # raio da espiral de plataformas
# quanto a escada gira a cada plataforma (v9: a subida ficou mais longa, 15 andares em vez de 10)
const STEPS := [0.95, 0.95, 1.15, 0.95, 1.2, 0.95, 1.25, 1.0, 1.15, 1.05, 1.2, 0.95, 1.2, 1.0]
const BEACON_AT := [3, 8, 12]
const SHAKY_AT := [6, 10, 13]  # plataformas velhas: balançam quando a gente pisa e caem (depois voltam)
const SHAKY_T := 1.4          # tempo em cima de uma plataforma velha antes de ela cair
const CLOUD_ROWS := 4         # fileiras de nuvens na Ponte das Nuvens
const ENTRY := Vector3(TX + 6.0, 0.0, 6.5)
const HP := 6
const HP2 := 3              # golpes para vencer a Vertigem lá no topo
const DECK_HALF := 2.0      # metade do tamanho do topo da torre
const CLOUD_HALF := 0.8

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
var deck := {}              # o topo da torre: {c, pos}
var clouds: Array = []      # nuvens da ponte: {c, pos, real, n, m, gone, t, seen, row}
var puffs: Array = []       # nuvens tontas que a Vertigem joga: {n, pos, vel, t}
var gusts_done := 0         # rajadas que ela já soprou no topo (3 = cansou)
var puff_cd := 2.0
var light_hint := false
var sky_n: Node3D           # céu que acompanha a câmera (degradê, lua e estrelas)
var sea: Node3D             # mar de nuvens em volta da torre

const SKY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 moon_dir = vec3(0.5, 0.4, -0.7);
varying vec3 dir;
void vertex() {
	dir = VERTEX;
}
void fragment() {
	vec3 d = normalize(dir);
	float h = d.y;
	vec3 zen = vec3(0.006, 0.009, 0.035);
	vec3 mid = vec3(0.025, 0.03, 0.10);
	vec3 hor = vec3(0.10, 0.085, 0.20);
	vec3 low = vec3(0.07, 0.05, 0.085);
	vec3 c;
	if (h > 0.0) {
		c = mix(hor, mid, smoothstep(0.0, 0.28, h));
		c = mix(c, zen, smoothstep(0.25, 1.0, h));
	} else {
		// lá embaixo, perto do horizonte, o brilho alaranjado das luzes da cidade
		vec3 city = hor + vec3(0.05, 0.025, 0.0) * smoothstep(0.0, 0.08, -h);
		c = mix(city, low, smoothstep(0.06, 0.4, -h));
	}
	float m = max(dot(d, normalize(moon_dir)), 0.0);
	c += vec3(0.20, 0.24, 0.40) * pow(m, 18.0) * 0.35 + vec3(0.05, 0.06, 0.12) * pow(m, 3.0) * 0.5;
	ALBEDO = c;
}
"""


func build(m: Node) -> void:
	main = m
	position = Vector3.ZERO
	_sky()
	_roof()
	_tower()
	_ponte()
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


## Caixa presa num nó (posição relativa a ele).
func _pbox(parent: Node3D, pos: Vector3, size: Vector3, m: Material, shadow := true) -> MeshInstance3D:
	var mi := _box(pos, size, m, shadow)
	remove_child(mi)
	parent.add_child(mi)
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
	moon.look_at_from_position(Vector3(TX + 24, 19, 20), Vector3(TX, 0, 0))
	# céu: a câmera só enxerga até 60 de distância, e a lua e as estrelas estavam a 80 (nunca apareciam).
	# Agora o céu é uma cúpula que acompanha a câmera, com degradê, a lua e as estrelas dentro dela.
	sky_n = Node3D.new()
	add_child(sky_n)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 57.0
	sm.height = 114.0
	sm.radial_segments = 32
	sm.rings = 16
	dome.mesh = sm
	var sh := Shader.new()
	sh.code = SKY_SHADER
	var dm := ShaderMaterial.new()
	dm.shader = sh
	dm.render_priority = -100
	var moon_dir := Vector3(24, 19, 20).normalized()     # a lua fica de onde vem o luar
	dm.set_shader_parameter("moon_dir", moon_dir)
	dome.material_override = dm
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.extra_cull_margin = 200.0
	sky_n.add_child(dome)
	var lua := U.glow_sprite(sky_n, Color("#cfdcff"), 14.0, moon_dir * 52.0)
	lua.modulate.a = 0.55
	U.add(sky_n, U.sph(2.0, 24, 16), U.unshaded(Color("#f3f1e6")), moon_dir * 53.0, false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	mm.mesh = q
	mm.instance_count = 320
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 320:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.08, 1.45)
		var p := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 54.0
		var t := Transform3D(Basis.looking_at(-p.normalized()), p)
		t = t.scaled_local(Vector3.ONE * rng.randf_range(0.5, 1.6))
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var star_m := U.unshaded(Color("#f4f6ff"), 0.95)
	star_m.albedo_texture = U.tex("glow")      # estrelas redondinhas (antes eram quadradinhos)
	mi.material_override = star_m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_n.add_child(mi)
	_cloud_sea()


## Mar de nuvens em volta da torre, entre a altura dos andares do meio e o topo:
## lá de baixo elas ficam no céu; subindo, o herói passa por elas e depois fica ACIMA das nuvens.
func _cloud_sea() -> void:
	sea = Node3D.new()
	sea.position = Vector3(TX, 0, 0)
	add_child(sea)
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 3
	nz.frequency = 0.045
	nz.fractal_octaves = 4
	for y in 64:
		for x in 128:
			var dx := (x - 64.0) / 64.0
			var dy := (y - 38.0) / 30.0
			var r := dx * dx + dy * dy * (1.6 if dy > 0.0 else 1.0)
			var fall := clampf(1.0 - r, 0.0, 1.0)
			var n := nz.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((fall * 1.35 - 0.25) * (0.55 + n * 0.9), 0.0, 1.0)
			var lum := 0.78 + 0.22 * clampf(1.0 - (y / 64.0) * 0.9 + n * 0.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(lum, lum, lum, a * a * (3.0 - 2.0 * a)))
	img.generate_mipmaps()
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_texture = ImageTexture.create_from_image(img)
	cm.albedo_color = Color(0.56, 0.62, 0.86, 0.62)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.disable_fog = true
	cm.disable_receive_shadows = true
	# sempre de frente para a câmera: vistas de cima, as nuvens em pé viravam riscos
	cm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cm.billboard_keep_scale = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 1.0)
	mm.mesh = q
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var list: Array = []
	for i in 46:
		var a := rng.randf() * TAU
		var d := rng.randf_range(24.0, 44.0)
		var h := rng.randf_range(13.0, 23.0)
		var w := rng.randf_range(9.0, 17.0)
		var p := Vector3(cos(a) * d, h, sin(a) * d)
		list.append(Transform3D(Basis.from_scale(Vector3(w, w * rng.randf_range(0.32, 0.45), 1.0)), p))
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.add_child(mi)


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
	var rust := U.pbr("DiamondPlate003", Color(0.62, 0.38, 0.24), 1.2)   # chapa velha, enferrujada
	rust.metallic = 0.25
	rust.roughness = 0.9
	var rust_edge := U.paint(Color("#a8682e"))
	# a torre: 4 pernas pintadas de vermelho e branco, com travessas
	# a coluna vai até o topo: último andar + a ponte de nuvens (1,15 por fileira) + um degrauzinho
	var top_y := RISE * (STEPS.size() + 1) + 0.4 + 1.15 * CLOUD_ROWS + 0.15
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
	# o topo da torre: uma plataforma em cima da coluna, em volta do mastro da antena
	var deck_top := top_y + 0.25
	var dc := _solid(-DECK_HALF, DECK_HALF, -DECK_HALF, DECK_HALF, top_y, deck_top, {"name": "topo"})
	_solid(-0.18, 0.18, -0.18, 0.18, deck_top, deck_top + 3.0, {"name": "mastro", "noclimb": true})
	_box(Vector3(TX, top_y + 0.125, 0), Vector3(DECK_HALF * 2, 0.25, DECK_HALF * 2), grate)
	for e in 4:
		var ea := e * PI / 2.0
		_box(Vector3(TX + sin(ea) * (DECK_HALF - 0.05), deck_top + 0.005, cos(ea) * (DECK_HALF - 0.05)), Vector3(DECK_HALF * 2 if e % 2 == 0 else 0.1, 0.02, 0.1 if e % 2 == 0 else DECK_HALF * 2), stripe, false)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			# postinhos com luz vermelha nos cantos (sem grade: a corda da Mestra é a proteção)
			_box(Vector3(TX + cx * (DECK_HALF - 0.12), deck_top + 0.3, cz * (DECK_HALF - 0.12)), Vector3(0.1, 0.6, 0.1), red)
			U.add(self, U.sph(0.08, 8, 6), U.glow(Color("#ff4b3a"), 2.5), Vector3(TX + cx * (DECK_HALF - 0.12), deck_top + 0.64, cz * (DECK_HALF - 0.12)), false)
	deck = {"c": dc, "pos": Vector3(TX, deck_top, 0)}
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
		var shaky: bool = i in SHAKY_AT
		# o desenho da plataforma fica num nó só (as velhas balançam e caem inteiras)
		var pn := Node3D.new()
		pn.position = Vector3(TX + cx, h, cz)
		add_child(pn)
		_pbox(pn, Vector3(0, -0.125, 0), Vector3(half * 2, 0.25, half * 2), rust if shaky else grate)
		for e in 4:
			var ea := e * PI / 2.0
			_pbox(pn, Vector3(sin(ea) * (half - 0.05), 0.005, cos(ea) * (half - 0.05)), Vector3(half * 2 if e % 2 == 0 else 0.1, 0.02, 0.1 if e % 2 == 0 else half * 2), rust_edge if shaky else stripe, false)
		if shaky:
			# parafusos soltos e uma placa "cuidado" torta: dá para ver que ela é velha
			for k in 4:
				var ka := k * PI / 2.0 + PI / 4.0
				_pbox(pn, Vector3(sin(ka) * (half - 0.22), 0.04, cos(ka) * (half - 0.22)), Vector3(0.09, 0.07, 0.09), steel, false)
			var plaque := _pbox(pn, Vector3(0, -0.42, half + 0.02), Vector3(0.7, 0.32, 0.03), stripe, false)
			plaque.rotation.z = 0.22
		if not last:
			# braço de ferro ligando a plataforma à torre
			var arm := _box(Vector3(TX + cx * 0.55, h - 0.35, cz * 0.55), Vector3(0.12, 0.12, r * 0.9), steel)
			arm.rotation.y = ang
		plats.append({"c": c, "pos": Vector3(TX + cx, h, cz), "i": i, "n": pn, "shaky": shaky, "state": "ok", "t": 0.0})
		if i in BEACON_AT:
			_beacon(i, Vector3(TX + sin(ang) * (r + 0.75), h, cos(ang) * (r + 0.75)))
		if not last:
			ang += STEPS[i]


## A PONTE DAS NUVENS: do último andar até o topo. As nuvens de verdade sobem em espiral;
## as de mentira parecem mais perto (e somem quando a gente pisa).
func _ponte() -> void:
	var top_h: float = plats[plats.size() - 1].pos.y
	var a0 := -1.5
	var rr := 3.9
	for k in CLOUD_ROWS:
		var h := top_h + 1.15 * (k + 1)
		var a := a0 + k * 0.75
		_cloud(Vector3(TX + sin(a) * rr, h, cos(a) * rr), true, k)
		# a de mentira: no meio do caminho, mais para fora (parece um atalho)
		var fa := a - 0.6 if k == 0 else a - 0.375
		var fr := 4.3 if k == 0 else 5.4
		_cloud(Vector3(TX + sin(fa) * fr, h, cos(fa) * fr), false, k)


func _cloud(p: Vector3, real: bool, row: int) -> void:
	var c := _solid(p.x - TX - CLOUD_HALF, p.x - TX + CLOUD_HALF, p.z - CLOUD_HALF, p.z + CLOUD_HALF, p.y - 0.4, p.y, {"name": "nuvem", "off": true})
	(c.body.get_child(0) as CollisionShape3D).disabled = true
	var m := U.mat(Color("#f4f7ff"), 0.95)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color("#bcd2ff")
	m.emission_energy_multiplier = 0.3
	m.rim_enabled = true
	m.rim = 0.6
	var n := Node3D.new()
	n.position = p + Vector3(0, -0.22, 0)
	add_child(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = row * 7 + (1 if real else 2)
	for i in 6:
		var a := i / 6.0 * TAU
		var pf := U.add(n, U.sph(rng.randf_range(0.38, 0.5), 14, 10), m, Vector3(cos(a) * 0.55, rng.randf_range(-0.05, 0.1), sin(a) * 0.55), false)
		pf.scale.y = 0.6
	var mid := U.add(n, U.sph(0.62, 16, 12), m, Vector3(0, 0.05, 0), false)
	mid.scale.y = 0.55
	n.visible = false
	clouds.append({"c": c, "pos": p, "real": real, "n": n, "m": m, "gone": 0.0, "t": 0.0, "seen": false, "row": row})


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
		"hp": HP, "t": 0.0, "stun": 0.0, "ang": 0.0, "hit_cd": 0.0, "need": HP, "hp2": HP2, "stun_pos": Vector3.ZERO}


func _mom() -> void:
	mom = Human.new()
	add_child(mom)
	mom.setup("mom")
	mom.set_look(G.skin_index(G.hero.skin), "ponytail01", G.hero.hair, "1")
	mom.mestra_gear()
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
		main.say(M, "Olhe sempre para o próximo passo, não para baixo. E quando o vento vier, abaixe ({agachar}) para ficar firme.", 5.0)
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
	elif stage == "ponte":
		main.ui.set_obj("Atravesse a Ponte das Nuvens (a Lanterna mostra as falsas)")
		main.marker_pts = [deck.pos + Vector3(0, 2.4, 0)]
	elif stage == "final":
		main.ui.set_obj("Bloqueie com o Escudo ({poder}) e acerte a Vertigem quando ela cansar")
		main.marker_pts = []
	elif stage == "topo":
		main.ui.set_obj("Acenda a luz da antena, no topo da torre")
		main.marker_pts = [deck.pos + Vector3(0, 2.4, 1.0)]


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
	for p in plats:
		if p.shaky and p.state != "ok":
			_shaky_back(p)
	var pl = main.player
	pl.reset_moves()
	pl.global_position = checkpoint
	pl.invuln = 2.0
	main.ui.flash(Color.BLACK, 0.45)
	Sfx.play("boing")


# ---------------------------------------------------------------- combate
func targets() -> Array:
	var t: Array = []
	if V.state == "tonta" or V.state == "cansada":
		var p: Vector3 = V.pos
		t.append({"kind": "torre", "what": "vertigem", "pos": p, "r": 1.4, "y": p.y})
	for f in puffs:
		var fp: Vector3 = f.pos
		t.append({"kind": "torre", "what": "puff", "ref": f, "pos": fp, "r": 0.5, "y": fp.y})
	return t


func hit(t: Dictionary, dmg: int, _thrown: bool) -> void:
	if t.get("what", "") == "puff":
		_pop_puff(t.ref, true)
		return
	if V.state == "cansada" and V.hit_cd <= 0.0:
		# lá no topo: cada golpe enquanto ela está cansada conta um
		V.hp2 = maxi(0, int(V.hp2) - 1)
		V.hit_cd = 0.6
		Sfx.play("hit")
		main.shake = 0.25
		main.burst(V.pos, Color("#cfe6ff"), 16, 4.0)
		main.ui.set_boss(float(V.hp2) / HP2)
		if V.hp2 <= 0:
			_vertigem_done()
		else:
			V.state = "ronda"
			(V.stars as Node3D).visible = false
			gusts_done = 0
			gust = {}
			gust_cd = 2.5
			main.say("Vertigem", ["Ai! Mas eu ainda tenho muito vento!", "Uuuh... você está ficando bom nisso!"][int(V.hp2) % 2], 2.6)
		return
	if V.state != "tonta" or V.hit_cd > 0.0:
		return
	V.hp = maxi(0, V.hp - dmg)
	V.hit_cd = 0.25
	Sfx.play("hit")
	main.shake = 0.2
	main.burst(V.pos, Color("#cfe6ff"), 12, 4.0)
	main.ui.set_boss(float(V.hp) / HP)
	if V.hp <= 0:
		_start_ponte()
	elif V.hp <= V.need:
		# levou o bastante: foge lá para cima
		V.state = "voa"
		V.stun = 0.0
		(V.stars as Node3D).visible = false
		gust_cd = 5.0
		Sfx.play("whoosh")
		main.say("Vertigem", "Uuuh! Mas eu fico mais forte lá no alto!", 2.6)


## Os 3 faróis acenderam: ela foge para o alto e a Ponte das Nuvens aparece.
func _start_ponte() -> void:
	stage = "ponte"
	V.state = "alto"
	V.stun = 0.0
	(V.stars as Node3D).visible = false
	gust = {}
	wind.emitting = false
	main.ui.set_boss(1.0)
	Sfx.play("whoosh")
	main.flash(Color("#cfe6ff"), 0.3)
	for cl in clouds:
		(cl.n as Node3D).visible = true
		cl.c.off = false
		(cl.c.body.get_child(0) as CollisionShape3D).set_deferred("disabled", false)
	main.say("Vertigem", "Uuuh! Os faróis doem! Mas lá no topo eu sou mais forte!", 3.0)
	main.say("Vertigem", "Quer subir? Então atravesse a minha Ponte das Nuvens... se souber quais são de verdade! Hihihi!", 4.0)
	main.say("Mestra", "Calma. Algumas nuvens são de mentira. A sua Lanterna (Q) mostra a verdade: o que é de mentira some na luz.", 5.0)
	main.say("Mestra", "E se cair, eu seguro a corda. Pense antes de pular.", 3.2)
	_objective()


## Chegou ao topo: a luta final, com vento mais forte e nuvens tontas.
func _start_final() -> void:
	stage = "final"
	V.state = "ronda"
	V.hp2 = HP2
	gusts_done = 0
	gust = {}
	gust_cd = 3.0
	puff_cd = 2.5
	main.ui.set_boss(1.0)
	(main.ui.boss_box.get_child(0) as Label).text = "A VERTIGEM (NO TOPO)"
	main.say("Vertigem", "Você chegou ao MEU topo?! Agora eu vou soprar com tudo e deixar você tonto!", 3.6)
	main.say("Mestra", "Use o Escudo ({poder}, troque com {trocar}) quando ela soprar ou jogar as nuvens tontas. Quando ela cansar, ela desce: aí é a sua vez!", 5.4)
	_objective()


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
		var a := i / 10.0 * TAU
		main.spawn_coin(TX + cos(a) * 1.4, deck.pos.y, sin(a) * 1.4, false)
	for f in puffs.duplicate():
		_pop_puff(f, false)
	main.say("Vertigem", "Uuuh... eu não sumo, viu? Eu só fico pequenininha... para lembrar você de ter cuidado.", 4.2)
	main.say("Mestra", "Viu? O medo de altura não some de vez. Ele vira cuidado. E cuidado é coisa de gente corajosa.", 4.6)
	main.say("Mestra", "Agora acenda a luz da antena, aí no topo!", 3.0)
	_objective()
	main.inter.append({"pos": deck.pos + Vector3(0, 0, 0.9), "r": 2.2, "label": "Acender a luz da antena", "can": func(): return stage == "topo" and G.phase == "torre", "act": _finish})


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
		var p: Vector3 = deck.pos
		mom_pos = p + Vector3(1.1, 0, -1.1)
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
		main.cam_orbit = Vector3.INF
		return
	sky_n.global_position = main.camera.global_position
	sea.rotation.y += dt * 0.008       # as nuvens andam bem devagar
	var climbing: bool = G.phase == "torre" and stage in ["subida", "ponte"] and main.player.global_position.y > 0.9
	main.cam_orbit = Vector3(TX, 0, 0) if climbing else Vector3.INF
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
				if not p.shaky:
					# a plataforma velha não guarda o lugar (ela cai): a corda puxa para a última firme
					checkpoint = p.pos + Vector3(0, 0.03, 0)
				if hint_t <= 0.0:
					var tip := ""
					match p.i:
						2: tip = "Muito bem. Não olhe para baixo: olhe para a próxima plataforma."
						7: tip = "Metade do caminho! Olha só quanto você já subiu. Estou orgulhosa."
						11: tip = "Falta pouco. Respira fundo... um passo de cada vez."
					if tip != "":
						hint_t = 6.0
						main.say_idle("Mestra", tip, 3.6)
		# nuvens de verdade e o topo também guardam o lugar
		for cl in clouds:
			var cc: Dictionary = cl.c
			if cl.real and not cc.off and _on_box(pp, cc) and (cl.pos as Vector3).y > checkpoint.y + 0.1:
				checkpoint = cl.pos + Vector3(0, 0.03, 0)
		if not deck.is_empty() and _on_box(pp, deck.c) and checkpoint.y < deck.pos.y - 0.1:
			checkpoint = deck.pos + Vector3(0.9, 0.03, 0.9)
			if stage == "ponte":
				_start_final()
	# caindo de verdade (não é descer uma plataforma de propósito): a Mestra puxa a corda de segurança
	# (o tempo de queda conta desde o começo: caindo da plataforma velha, a de baixo fica uma volta inteira abaixo
	# e antes ele chegava lá antes da corda segurar; descer um andar de propósito continua livre)
	if not pl.on_ground and pl.vy < -4.0 and pl.climb == null and pl.hang == null and pl.zip == null and best_i >= 1:
		fall_t += dt
		if fall_t > 0.5 and pp.y < checkpoint.y - 1.0:
			fall_t = 0.0
			falls += 1
			_back_to_checkpoint()
			if falls == 1:
				main.say("Mestra", "Te peguei! A corda segurou. Caiu? Tudo bem. Respira e continua.", 3.6)
			elif falls == 3:
				main.say("Mestra", "Dica: quando a Vertigem encher as bochechas, abaixe ({agachar}) até o vento passar.", 4.2)
	else:
		fall_t = 0.0
	_update_shaky(dt, pp)
	_update_gust(dt, pp)
	if stage == "ponte":
		_update_ponte(dt, pp)
	if stage == "final":
		_update_final(dt, pp)
	_update_puffs(dt, pp)


## Plataformas velhas: pisou, elas rangem e tremem; depois de SHAKY_T caem; 3 s depois voltam para o lugar.
func _update_shaky(dt: float, pp: Vector3) -> void:
	var pl = main.player
	for p in plats:
		if not p.shaky:
			continue
		var n: Node3D = p.n
		var base: Vector3 = p.pos
		var c: Dictionary = p.c
		p.t += dt
		match p.state:
			"ok":
				if pl.on_ground and _on_box(pp, c):
					p.state = "treme"
					p.t = 0.0
					Sfx.play("creak")
					main.once_say("shaky", "Mestra", "Cuidado: essa plataforma é velha e está balançando! Não fique parada nela: pule logo para a próxima.", 4.2)
			"treme":
				var k: float = p.t / SHAKY_T
				var amp := 0.015 + k * 0.05
				n.position = base + Vector3(sin(p.t * 47.0) * amp, sin(p.t * 61.0) * amp * 0.6 - k * 0.06, cos(p.t * 53.0) * amp)
				n.rotation = Vector3(sin(p.t * 31.0) * amp * 0.5, 0, cos(p.t * 37.0) * amp * 0.5)
				if fmod(p.t, 0.5) < dt:
					Sfx.play("creak", 0.9 + k * 0.4)
				if p.t >= SHAKY_T:
					p.state = "cai"
					p.t = 0.0
					c.off = true
					(c.body.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
					Sfx.play("crash", 1.2)
					main.burst(base, Color("#a8682e"), 10, 2.5)
			"cai":
				n.position = base + Vector3(0, -6.0 * p.t * p.t, 0)
				n.rotation = Vector3(p.t * 0.9, 0, p.t * 0.5)
				n.visible = p.t < 0.9
				if p.t > 3.0:
					_shaky_back(p)


func _shaky_back(p: Dictionary) -> void:
	var c: Dictionary = p.c
	p.state = "ok"
	p.t = 0.0
	c.off = false
	(c.body.get_child(0) as CollisionShape3D).set_deferred("disabled", false)
	var n: Node3D = p.n
	n.position = p.pos
	n.rotation = Vector3.ZERO
	if not n.visible:
		n.visible = true
		main.burst(p.pos, Color("#fff3c4"), 8, 1.6)


func _on_box(pp: Vector3, c: Dictionary) -> bool:
	return absf(pp.y - c.top) < 0.15 and pp.x > c.x0 - 0.1 and pp.x < c.x1 + 0.1 and pp.z > c.z0 - 0.1 and pp.z < c.z1 + 0.1


## Ponte das Nuvens: as de mentira somem quando a gente pisa; a Lanterna mostra quais são.
func _update_ponte(dt: float, pp: Vector3) -> void:
	var pl = main.player
	var lit: bool = pl.light_t > 0.0
	if not light_hint and best_i >= plats.size() - 2 and pp.y > plats[plats.size() - 1].pos.y - 0.2:
		light_hint = true
		main.once_toast("ponteLuz", "Use a Lanterna (Q) para ver quais nuvens são de verdade")
	for cl in clouds:
		var n: Node3D = cl.n
		var m: StandardMaterial3D = cl.m
		var cp: Vector3 = cl.pos
		var near := cp.distance_to(pp) < 14.0
		if lit and near and not cl.seen:
			cl.seen = true
			if not cl.real:
				Sfx.play("pop")
				main.burst(cp, Color("#ff8fb1"), 8, 2.0)
		cl.t += dt
		if cl.real:
			# de verdade: brilha dourado quando a Lanterna está acesa
			m.emission = Color("#ffd86b") if (lit and near) or cl.seen else Color("#bcd2ff")
			m.emission_energy_multiplier = 0.9 if (lit and near) else (0.5 if cl.seen else 0.3)
			n.position.y = cp.y - 0.22 + sin(G.time * 1.5 + cl.row) * 0.03
			continue
		# de mentira: tremidinha; vista na luz fica rosada e meio transparente (e não segura ninguém)
		m.albedo_color = Color(1.0, 0.75, 0.82, 0.35) if cl.seen else Color(0.96, 0.97, 1.0, 0.92 + sin(G.time * 7.0 + cl.row) * 0.06)
		n.position.y = cp.y - 0.22 + sin(G.time * 2.3 + cl.row * 2.0) * 0.06
		var cc: Dictionary = cl.c
		if cl.seen and not cc.off:
			_cloud_off(cl, false)
		if cl.gone > 0.0:
			cl.gone -= dt
			if cl.gone <= 0.0:
				n.visible = true
			continue
		if not cc.off and pl.on_ground and _on_box(pp, cc):
			cl.t = 0.0 if cl.get("step", false) == false else cl.t
			cl.step = true
		if cl.get("step", false) and cl.t > 0.3:
			cl.step = false
			_cloud_off(cl, true)


func _cloud_off(cl: Dictionary, poof: bool) -> void:
	var cc: Dictionary = cl.c
	cc.off = true
	(cc.body.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	cl.seen = true
	if poof:
		Sfx.play("whoosh", 1.4)
		main.burst(cl.pos, Color("#ffffff"), 14, 3.0)
		(cl.n as Node3D).visible = false
		cl.gone = 2.5
		main.say_idle("Vertigem", "Hihihi! Essa era de mentira!", 2.0)
		if falls <= 1:
			main.once_say("ponteFake", "Mestra", "Nuvem de mentira! Acenda a Lanterna (Q) antes de pular: o que é de mentira fica rosado.", 4.0)


## No topo: ela dá voltas, sopra forte (o Escudo segura) e joga nuvens tontas. Depois de 3 rajadas cansa.
func _update_final(dt: float, pp: Vector3) -> void:
	var pl = main.player
	if V.state == "ronda":
		puff_cd -= dt
		if puff_cd <= 0.0 and gust.is_empty():
			puff_cd = randf_range(2.0, 2.8)
			_throw_puff(pp)
		if gust.is_empty():
			gust_cd -= dt
			if gust_cd <= 0.0:
				var dir := Vector3(pp.x - (V.pos as Vector3).x, 0, pp.z - (V.pos as Vector3).z).normalized()
				gust = {"phase": "puxa", "t": 1.1, "dir": dir}
				Sfx.play("huh")
				main.once_toast("gustTop", "Rajada! Escudo ({poder}) ou abaixe ({agachar})")
			return
		gust.t -= dt
		var gd: Vector3 = gust.dir
		wind.global_position = pp + Vector3(0, 1.2, 0) - gd * 3.0
		(wind.process_material as ParticleProcessMaterial).direction = gd
		if gust.phase == "puxa":
			if gust.t <= 0.0:
				gust.phase = "sopra"
				gust.t = 0.9
				wind.emitting = true
				Sfx.play("whoosh")
		else:
			var k := 0.0 if pl.shield_t > 0.0 else (0.16 if G.sneaking else 1.0)
			pl.knock = gd * 4.6 * k
			if gust.t <= 0.0:
				gust = {}
				wind.emitting = false
				gusts_done += 1
				gust_cd = 3.2
				if gusts_done >= 3:
					# cansou de soprar: desce tonta na beirada do topo
					V.state = "cansada"
					V.stun = 5.5
					var out := Vector3((V.pos as Vector3).x - TX, 0, (V.pos as Vector3).z).normalized()
					V.stun_pos = deck.pos + out * (DECK_HALF + 0.9) + Vector3(0, 1.1, 0)
					Sfx.play("giggle")
					main.say_idle("Vertigem", "Uff... uff... cansei de soprar...", 2.0)
	elif V.state == "cansada":
		V.stun -= dt
		gust = {}
		wind.emitting = false
		if V.stun <= 0.0:
			V.state = "ronda"
			(V.stars as Node3D).visible = false
			gusts_done = 0
			gust_cd = 2.5


func _throw_puff(pp: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	var m := U.mat(Color("#d9cfff"), 0.9)
	m.emission_enabled = true
	m.emission = Color("#8f7dff")
	m.emission_energy_multiplier = 0.6
	for i in 4:
		var a := i / 4.0 * TAU
		U.add(n, U.sph(0.22, 10, 8), m, Vector3(cos(a) * 0.18, sin(a * 2.0) * 0.06, sin(a) * 0.18), false)
	var sp := U.add(n, U.rbox(0.36, 0.02, 0.02), U.glow(Color("#ffe066"), 2.0), Vector3(0, 0, 0.28), false)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var from: Vector3 = V.pos
	n.position = from
	var to := pp + Vector3(0, 1.1, 0)
	puffs.append({"n": n, "pos": from, "vel": (to - from).normalized() * 4.0, "t": 0.0})
	Sfx.play("pop", 0.7)


func _update_puffs(dt: float, pp: Vector3) -> void:
	var pl = main.player
	var chest := pp + Vector3(0, 1.1, 0)
	for f in puffs.duplicate():
		f.t += dt
		var v: Vector3 = f.vel
		var want: Vector3 = (chest - (f.pos as Vector3)).normalized() * 4.0
		v = v.lerp(want, minf(1.0, dt * 0.8))     # segue um pouquinho (dá para desviar)
		f.vel = v
		f.pos = (f.pos as Vector3) + v * dt
		var n: Node3D = f.n
		n.position = f.pos
		n.rotate_y(dt * 5.0)
		var d := (f.pos as Vector3).distance_to(chest)
		if pl.shield_t > 0.0 and d < 1.5:
			Sfx.play("block")
			main.once_xp("puffShield", 10)
			_pop_puff(f, true)
		elif d < 0.75:
			_pop_puff(f, false)
			if pl.invuln <= 0.0:
				pl.dizzy_t = 2.4
				Sfx.play("huh", 0.6)
				main.once_toast("tonto", "Tonto! Espere passar... e use o Escudo nas nuvens tontas")
		elif f.t > 6.0:
			_pop_puff(f, false)


func _pop_puff(f: Dictionary, burst: bool) -> void:
	if burst:
		main.burst(f.pos, Color("#d9cfff"), 10, 3.0)
		Sfx.play("pop", 1.3)
	(f.n as Node3D).queue_free()
	puffs.erase(f)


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
		(e as Node3D).rotation.z += dt * (6.0 if V.state in ["tonta", "cansada"] else 2.0)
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
		"alto":
			# esperando no topo, rindo, enquanto o herói atravessa a ponte
			V.ang = (V.ang as float) + dt * 0.35
			var want2 := Vector3(TX + sin(V.ang) * 8.5, deck.pos.y + 3.0 + sin(V.t * 1.3) * 0.5, cos(V.ang) * 8.5)
			V.pos = (V.pos as Vector3).lerp(want2, minf(1.0, dt * 1.2))
			n.scale = n.scale.lerp(Vector3.ONE * 1.8, minf(1.0, dt * 2.0))
		"ronda":
			# dá voltas em volta do topo da torre (maior e mais rápida)
			V.ang = (V.ang as float) + dt * 0.6
			var want3 := Vector3(TX + sin(V.ang) * 5.4, deck.pos.y + 1.9 + sin(V.t * 1.7) * 0.4, cos(V.ang) * 5.4)
			V.pos = (V.pos as Vector3).lerp(want3, minf(1.0, dt * 1.8))
			var puff2 := 1.0 + (0.2 if gust.get("phase", "") == "puxa" else 0.0)
			n.scale = n.scale.lerp(Vector3.ONE * 1.8 * puff2, minf(1.0, dt * 4.0))
		"cansada":
			(V.stars as Node3D).visible = true
			(V.stars as Node3D).rotate_y(dt * 4.0)
			V.pos = (V.pos as Vector3).lerp(V.stun_pos, minf(1.0, dt * 2.5))
			n.scale = n.scale.lerp(Vector3.ONE * 1.15, minf(1.0, dt * 3.0))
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
			main.once_toast("gust", "Rajada vindo! Abaixe ({agachar}) para ficar firme")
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
		var k := 0.0 if pl.shield_t > 0.0 else (0.18 if G.sneaking else 1.0)
		pl.knock = dir * 4.2 * k
		if gust.t <= 0.0:
			gust = {}
			wind.emitting = false
			gust_cd = randf_range(5.5, 7.5)
			if G.sneaking:
				main.once_xp("gust_ok", 10)
