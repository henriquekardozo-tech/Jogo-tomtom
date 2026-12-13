extends Node3D
## O QUARTO, seguindo os desenhos do Tomtom:
## parede do fundo (norte, -Z): caixa de brinquedos, cama com cabeceira, quadro em cima, armário alto de 2 portas
## parede da direita (leste, +X): TV no canto, janela com cortinas, escrivaninha com cadeira e objetos
## Tudo é feito com formas simples (procedural), sem modelos externos.

const RX := 9.0
const RZ := 7.0
const WH := 6.0
const WIN_Z := 0.9
const WIN_Y0 := 1.75
const WIN_Y1 := 4.0
const WIN_W := 3.0

var moon: DirectionalLight3D
var nightlight: OmniLight3D
var lamps := {}          # "L1","L2","L3" -> {light, bulb, glow, energy}
var tv_mat: ShaderMaterial
var tv_light: OmniLight3D
var tv_glow: Sprite3D
var letter: MeshInstance3D
var letter_light: OmniLight3D
var letter_glow: Sprite3D
var chest_lid: Node3D
var arm_doors: Array = []
var drawer: Node3D
var desk_drawer: Node3D
var quadro: Node3D
var globe_ball: Node3D
var door_piv: Node3D
var door_glow: MeshInstance3D
var switch_t: MeshInstance3D
var jack := {}
var bunny_head: Node3D
var under_eyes: Array = []
var curtains: Array = []
var dust: GPUParticles3D

var wood: StandardMaterial3D
var wood_l: StandardMaterial3D
var dark: StandardMaterial3D


func _ready() -> void:
	wood = U.wood(Color("#8a5a3b"))
	wood_l = U.wood(Color("#c0875a"))
	dark = U.mat(Color("#1a1230"))
	_shell()
	_lights()
	_nightlight()
	_back_wall()
	_right_wall()
	_south_west()
	_props()
	_finish()


# ---------------------------------------------------------------- colisão
## Cria uma caixa sólida (física de verdade + caixa lógica).
func solid(x0: float, x1: float, z0: float, z1: float, bot: float, top: float, opts := {}) -> Dictionary:
	var c := {"x0": x0, "x1": x1, "z0": z0, "z1": z1, "bot": bot, "top": top}
	c.merge(opts)
	G.boxes.append(c)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(x1 - x0, top - bot, z1 - z0)
	cs.shape = sh
	sb.add_child(cs)
	sb.position = Vector3((x0 + x1) / 2.0, (bot + top) / 2.0, (z0 + z1) / 2.0)
	# camada 1: paredes, chão e móveis grandes (a câmera bate neles)
	# camada 3: móveis pequenos (o herói bate, a câmera passa sem dar pulo)
	var small := top - bot < 1.8 and x1 - x0 < 4.0 and z1 - z0 < 4.0
	sb.collision_layer = 4 if small else 1
	sb.collision_mask = 0
	if opts.has("bouncy"):
		sb.set_meta("bouncy", opts.bouncy)
		sb.set_meta("name", opts.get("name", ""))
	add_child(sb)
	c["body"] = sb
	return c


## Caixa visual + colisão do mesmo tamanho.
func sblk(x: float, y: float, z: float, w: float, h: float, d: float, m: Material, opts := {}) -> MeshInstance3D:
	solid(x - w / 2.0, x + w / 2.0, z - d / 2.0, z + d / 2.0, y, y + h, opts)
	return U.blk(self, x, y, z, w, h, d, m)


func blk(x: float, y: float, z: float, w: float, h: float, d: float, m: Material, parent: Node3D = null) -> MeshInstance3D:
	return U.blk(parent if parent else self, x, y, z, w, h, d, m)


func add(mesh: Mesh, m: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	return U.add(parent if parent else self, mesh, m, pos)


func group(pos: Vector3, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	(parent if parent else self).add_child(n)
	return n


# ---------------------------------------------------------------- casca: chão, paredes, teto
func _shell() -> void:
	# chão de tacos de madeira (foto de taco de verdade, em espinha de peixe)
	var floor_m := U.pbr("WoodFloor014", Color(0.92, 0.88, 0.85), 3.2, 1.0, true)
	floor_m.clearcoat_enabled = true
	floor_m.clearcoat = 0.25
	floor_m.clearcoat_roughness = 0.4
	var fl := U.add(self, _bm(Vector3(RX * 2 + 1, 0.4, RZ * 2 + 1)), floor_m, Vector3(0, -0.2, 0))
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	solid(-RX - 1, RX + 1, -RZ - 1, RZ + 1, -0.5, 0.0)

	# papel de parede azul-acinzentado (textura de papel de parede de verdade)
	var wall_m := U.pbr("Wallpaper001A", Color("#8fa3c4"), 2.2, 1.0, true)

	var t := 0.3
	# norte, sul, oeste: paredes inteiras
	_wall(Vector3(0, WH / 2, -RZ - t / 2), Vector3(RX * 2 + 2 * t, WH, t), wall_m)
	_wall(Vector3(0, WH / 2, RZ + t / 2), Vector3(RX * 2 + 2 * t, WH, t), wall_m)
	_wall(Vector3(-RX - t / 2, WH / 2, 0), Vector3(t, WH, RZ * 2), wall_m)
	# leste: parede com o buraco da janela
	var x := RX + t / 2
	var za := WIN_Z - WIN_W / 2
	var zb := WIN_Z + WIN_W / 2
	_wall(Vector3(x, WH / 2, (-RZ + za) / 2), Vector3(t, WH, za + RZ), wall_m)
	_wall(Vector3(x, WH / 2, (zb + RZ) / 2), Vector3(t, WH, RZ - zb), wall_m)
	_wall(Vector3(x, WIN_Y0 / 2, WIN_Z), Vector3(t, WIN_Y0, WIN_W), wall_m)
	_wall(Vector3(x, (WIN_Y1 + WH) / 2, WIN_Z), Vector3(t, WH - WIN_Y1, WIN_W), wall_m)
	solid(RX, RX + 1, -RZ, RZ, 0, WH)
	solid(-RX - 1, -RX, -RZ, RZ, 0, WH)
	solid(-RX, RX, -RZ - 1, -RZ, 0, WH)
	solid(-RX, RX, RZ, RZ + 1, 0, WH)

	# teto com estrelinhas que brilham no escuro
	var cimg := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	cimg.fill(Color.BLACK)
	for i in 14:
		U.star_img(cimg, randf_range(10, 246), randf_range(10, 246), randf_range(4, 8), [Color("#d8ff7a"), Color("#b8ffda"), Color("#fff6a0")].pick_random())
	cimg.generate_mipmaps()
	var ceil_m := U.pbr("PaintedPlaster017", Color("#9aa2bf"), 3.0, 1.0, true)
	ceil_m.emission_enabled = true
	ceil_m.emission = Color.WHITE
	ceil_m.emission_texture = ImageTexture.create_from_image(cimg)
	ceil_m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	ceil_m.emission_energy_multiplier = 1.2
	ceil_m.emission_energy_multiplier = 0.9
	U.add(self, _bm(Vector3(RX * 2 + 1, 0.3, RZ * 2 + 1)), ceil_m, Vector3(0, WH + 0.15, 0))
	solid(-RX, RX, -RZ, RZ, WH, WH + 0.3)

	# rodapé, lambri (madeira pintada) e moldura do teto
	var lam := U.pbr("PaintedWood008A", Color(0.85, 0.9, 1.0), 1.4, 1.0, true)
	var trim := U.pbr("PaintedWood009C", Color(0.95, 0.95, 0.97), 1.2, 1.0, true)
	for s in [[Vector3(0, 0, -RZ), Vector3(RX * 2, 0, 0.04)], [Vector3(0, 0, RZ), Vector3(RX * 2, 0, 0.04)], [Vector3(-RX, 0, 0), Vector3(0.04, 0, RZ * 2)]]:
		_lambri(s[0], s[1], lam, trim)
	# leste: pula a parte da janela (o lambri está abaixo dela, então pode ser inteiro)
	_lambri(Vector3(RX, 0, 0), Vector3(0.04, 0, RZ * 2), lam, trim)


func _bm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _wall(pos: Vector3, size: Vector3, m: Material) -> void:
	U.add(self, _bm(size), m, pos)


func _lambri(c: Vector3, along: Vector3, lam: Material, trim: Material) -> void:
	var size := Vector3(maxf(along.x, 0.04), 1.1, maxf(along.z, 0.04))
	var inward := -c.normalized() * 0.02
	var p := c + inward + Vector3(0, 0.55, 0)
	var m := U.add(self, _bm(size), lam, p)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ts := Vector3(maxf(along.x, 0.1), 0.08, maxf(along.z, 0.1))
	U.add(self, _bm(ts), trim, c + inward * 2.0 + Vector3(0, 1.12, 0))
	U.add(self, _bm(Vector3(maxf(along.x, 0.1), 0.22, maxf(along.z, 0.1))), trim, c + inward * 2.0 + Vector3(0, 0.11, 0))
	U.add(self, _bm(Vector3(maxf(along.x, 0.12), 0.16, maxf(along.z, 0.12))), trim, c + inward * 2.0 + Vector3(0, WH - 0.08, 0))


# ---------------------------------------------------------------- luzes
func _lights() -> void:
	moon = DirectionalLight3D.new()
	moon.light_color = Color("#8fa9ec")     # luar azulado (no chão de madeira o tom fraco virava amarelo)
	moon.light_energy = 2.4
	moon.shadow_enabled = true
	moon.shadow_bias = 0.03
	moon.shadow_normal_bias = 1.0
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 32.0
	moon.shadow_blur = 2.5
	moon.light_volumetric_fog_energy = 0.9
	moon.light_specular = 0.15     # sem o reflexo estourado no chão de madeira
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY      # não desenha "sol" no céu dos reflexos
	add_child(moon)
	moon.look_at_from_position(Vector3(22, 10, 1.5), Vector3(0, 0, 0.9))



func _nightlight() -> void:
	# luz noturna de tomada perto da cama (quarto de criança de verdade tem uma)
	var nl := U.add(self, U.rbox(0.16, 0.2, 0.06), U.glow(Color("#ffcf8a"), 2.5), Vector3(-1.2, 0.45, -6.97))
	nl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.position = Vector3(-1.2, 0.55, -6.6)
	l.light_color = Color("#ffbf73")
	l.light_energy = 1.6
	l.omni_range = 5.0
	l.omni_attenuation = 1.8
	# sem sombra: rente ao chão ela esticava sombras enormes e deixava manchas amarelas duras no piso
	l.shadow_enabled = false
	add_child(l)
	nightlight = l


func make_lamp(id: String, pos: Vector3, col: Color, energy: float, rng: float, bulb: StandardMaterial3D, glow: Sprite3D) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = 0.0
	l.omni_range = rng
	l.omni_attenuation = 1.2
	l.shadow_enabled = true
	l.shadow_bias = 0.05
	l.light_volumetric_fog_energy = 0.6
	l.light_specular = 0.3     # reflexo mais suave no chão envernizado
	add_child(l)
	lamps[id] = {"light": l, "bulb": bulb, "glow": glow, "energy": energy, "on": false}
	set_lamp(id, false)


func set_lamp(id: String, on: bool, k := 1.0) -> void:
	var L: Dictionary = lamps[id]
	L.on = on
	(L.light as OmniLight3D).light_energy = L.energy * k if on else 0.0
	(L.bulb as StandardMaterial3D).emission_energy_multiplier = 3.0 * k if on else 0.05
	if L.glow:
		(L.glow as Sprite3D).modulate.a = 0.3 * k if on else 0.0
	if id == "L3" and switch_t:
		switch_t.position.y = 1.32 if on else 1.42


# ---------------------------------------------------------------- parede do fundo
func _back_wall() -> void:
	# CAIXA de brinquedos
	var chest := group(Vector3(-7.9, 0, -6.3))
	var chest_m := U.pbr("PaintedWood006A", Color.WHITE, 1.2)
	blk(0, 0, 0, 1.8, 0.85, 1.4, chest_m, chest)
	for x in [-0.6, 0.0, 0.6]:
		blk(x, 0.02, 0.71, 0.12, 0.8, 0.04, U.pbr("PaintedWood006A", Color(0.8, 0.75, 0.7), 1.2), chest)
	blk(0, 0.38, 0.72, 0.38, 0.18, 0.06, U.plastic(Color("#ffd23f")), chest)
	chest_lid = group(Vector3(0, 0.85, -0.7), chest)
	blk(0, 0, 0.7, 1.86, 0.18, 1.46, chest_m, chest_lid)
	blk(0, 0.18, 0.7, 1.2, 0.04, 0.9, U.plastic(Color("#ffd23f")), chest_lid)
	solid(-8.8, -7.0, -7, -5.6, 0, 1.03)

	# CAMA com cabeceira
	for p in [[-6.4, -6.9], [-6.4, -4.9], [-2.4, -6.9], [-2.4, -4.9]]:
		add(U.cyl(0.09, 0.09, 0.3, 8), wood, Vector3(p[0], 0.15, p[1]))
	blk(-4.4, 0.28, -5.9, 4.2, 0.25, 2.2, wood)
	blk(-4.4, 0.53, -5.9, 4.0, 0.42, 2.1, U.fabric(Color("#f2efe6")))
	var duvet := blk(-4.75, 0.93, -5.85, 3.3, 0.12, 2.2, U.pbr("Fabric007", Color(0.95, 0.95, 1.0), 0.9))
	duvet.scale.y = 1.0
	blk(-6.25, 0.93, -5.85, 0.3, 0.1, 2.16, U.pbr("Fabric007", Color(0.8, 0.8, 0.9), 0.9))
	var pillow := add(U.sph(0.5, 24, 14), U.pbr("Fabric001", Color(1, 1, 1), 0.5), Vector3(-2.95, 1.1, -5.9))
	pillow.scale = Vector3(0.75, 0.38, 1.35)
	solid(-6.5, -2.3, -7, -4.8, 0, 1.0, {"bouncy": 11.5, "name": "cama"})
	# cabeceira
	var hb := group(Vector3(-2.2, 0, -5.9))
	blk(0, 0, 0, 0.22, 1.75, 2.2, wood_l, hb)
	for z in [-1.05, 1.05]:
		add(U.cyl(0.12, 0.12, 2.0, 12), wood, Vector3(0, 1.0, z), hb)
	var hbtop := add(U.torus(1.05, 0.12), wood, Vector3(0, 1.95, 0), hb)
	hbtop.rotation = Vector3(0, PI / 2, PI / 2)
	hbtop.scale = Vector3(1, 1, 0.35)
	var med := add(U.cyl(0.3, 0.3, 0.06, 24), U.plastic(Color("#ffd23f")), Vector3(0.12, 1.2, 0), hb)
	med.rotation.z = PI / 2
	blk(0, 1.95, 0, 0.55, 0.08, 2.3, wood_l, hb)
	solid(-2.48, -1.92, -7, -4.75, 0, 2.03, {"name": "cabeceira"})
	# pé da cama
	blk(-6.6, 0, -5.9, 0.2, 1.15, 2.2, wood_l)
	for z in [-1.05, 1.05]:
		add(U.sph(0.13), wood, Vector3(-6.6, 1.2, -5.9 + z))
	solid(-6.72, -6.48, -7, -4.8, 0, 1.2)
	# olhinhos debaixo da cama
	for dx in [-0.25, 0.25]:
		var e := add(U.rbox(0.15, 0.09, 0.03), U.glow(Color("#ffd27a"), 4.0), Vector3(-4.4 + dx, 0.16, -4.75))   # olhos quadrados, iguais aos da Sombra
		e.rotation.z = 0.2 if dx > 0 else -0.2
		e.visible = false
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		under_eyes.append(e)
	# coelho de pelúcia (vira a cabeça para te olhar...)
	var bunny := group(Vector3(-5.6, 1.0, -6.3))
	var bun_m := U.fur(Color("#d9c7ff"))
	var bun_in := U.fur(Color("#ff9ad5"))
	var bb := add(U.sph(0.36), bun_m, Vector3(0, 0.34, 0), bunny)
	bb.scale = Vector3(1, 1.1, 0.9)
	bunny_head = group(Vector3(0, 0.85, 0), bunny)
	add(U.sph(0.3), bun_m, Vector3.ZERO, bunny_head)
	for s in [-1, 1]:
		var ear := add(U.sph(0.09, 12, 10), bun_m, Vector3(s * 0.13, 0.42, -0.02), bunny_head)
		ear.scale = Vector3(0.8, 3.2, 0.6)
		ear.rotation.z = -s * 0.15
		var ein := add(U.sph(0.05, 8, 6), bun_in, Vector3(s * 0.13, 0.42, 0.04), bunny_head)
		ein.scale = Vector3(0.8, 3, 0.4)
		var be := add(U.cyl(0.06, 0.06, 0.03, 12), U.mat(Color("#111"), 0.15), Vector3(s * 0.11, 0.05, 0.27), bunny_head)
		be.rotation.x = PI / 2
		add(U.sph(0.12), bun_m, Vector3(s * 0.3, 0.35, 0.12), bunny)
	add(U.sph(0.04, 8, 6), bun_in, Vector3(0, -0.04, 0.29), bunny_head)
	add(U.rbox(0.16, 0.015, 0.02), dark, Vector3(0, -0.12, 0.28), bunny_head)
	U.outline_tree(bunny, 0.012)

	# prateleira do quadro (só dá pra subir quicando na cama!)
	sblk(-6.0, 2.52, -6.68, 2.4, 0.12, 0.64, wood_l)
	var cols := [Color("#3ee6e0"), Color("#ff5d8f"), Color("#2ecc71")]
	var xs := [-6.9, -6.6, -5.0]
	for i in 3:
		blk(xs[i], 2.64, -6.8, 0.16, 0.42 - (i % 2) * 0.08, 0.32, U.plastic(cols[i]))
	# QUADRO (desenho do herói com braços, feito pelo próprio Tomtom no jogo)
	quadro = group(Vector3(-6.0, 3.75, -6.95))
	add(U.rbox(1.9, 1.5, 0.08), U.plastic(Color("#ff5d8f")), Vector3.ZERO, quadro)
	var qm := U.mat(Color.WHITE, 0.9)
	qm.albedo_texture = _drawing_tex()
	var qp := MeshInstance3D.new()
	var qmesh := QuadMesh.new()
	qmesh.size = Vector2(1.66, 1.26)
	qp.mesh = qmesh
	qp.material_override = qm
	qp.position.z = 0.05
	quadro.add_child(qp)
	var hole := add(U.rbox(0.9, 0.7, 0.05), dark, Vector3(-6.0, 3.75, -6.985))
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# prateleira alta entre a cama e o armário
	sblk(-3.35, 3.0, -6.65, 1.5, 0.12, 0.7, wood_l)
	blk(-3.85, 3.12, -6.8, 0.4, 0.36, 0.36, U.plastic(Color("#8a4dff")))

	# ARMÁRIO alto de duas portas
	var ax := -0.1
	var az := -6.35
	var aw := 3.0
	var ad := 1.3
	var ah := 3.3      # altura real de armário: o herói cabe em cima (teto 6,0) e dá para escalar
	var arm_m := U.pbr("PaintedWood007A", Color(1.0, 1.0, 1.05), 1.6)
	var arm_m2 := U.pbr("PaintedWood007A", Color(0.75, 0.75, 0.8), 1.6)
	blk(ax, 0, az, aw, ah, ad, arm_m)
	blk(ax, ah, az, aw + 0.2, 0.12, ad + 0.15, arm_m2)
	blk(ax, 0, az, aw + 0.08, 0.18, ad + 0.06, arm_m2)
	var inside := blk(ax, 0.2, az + 0.1, aw - 0.2, ah - 0.4, ad - 0.1, U.mat(Color("#2a1650")))
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bar := add(U.cyl(0.03, 0.03, 2.6, 8), U.metal(Color("#cccccc")), Vector3(ax, ah - 0.7, az + 0.25))
	bar.rotation.z = PI / 2
	var shirt_cols := [Color("#ff5d8f"), Color("#3ee6e0"), Color("#ffd23f"), Color("#2ecc71")]
	for i in 4:
		var sh := add(U.rbox(0.55, 0.9, 0.06), U.fabric(shirt_cols[i]), Vector3(ax - 1 + i * 0.62, ah - 1.25, az + 0.25))
		sh.rotation.y = PI / 2 * 0.15 * (1 if i % 2 == 1 else -1)
	for s in [-1, 1]:
		var piv := group(Vector3(ax + s * aw / 2, 0, az + ad / 2 + 0.02))
		blk(-s * aw / 4, 0.2, 0.03, aw / 2 - 0.04, ah - 0.4, 0.06, U.pbr("PaintedWood007A", Color(1.1, 1.1, 1.15), 1.6), piv)
		blk(-s * aw / 4, 0.6, 0.07, aw / 2 - 0.4, ah - 1.4, 0.02, arm_m2, piv)
		blk(-s * (aw / 2 - 0.22), 1.55, 0.1, 0.06, 0.4, 0.06, U.metal(Color("#c9a65a"), 0.3), piv)
		arm_doors.append({"piv": piv, "s": s, "open": 0.0, "want": 0.0})
	solid(ax - aw / 2, ax + aw / 2, -7, az + ad / 2, 0, ah + 0.12, {"name": "armario"})

	# CÔMODA com abajur
	sblk(3.7, 0, -6.5, 2.2, 1.3, 1.0, U.pbr("PaintedWood008A", Color(0.9, 1.0, 0.95), 1.3))
	drawer = group(Vector3(3.7, 0, -5.98))
	for i in 3:
		var y: float = [0.25, 0.65, 1.05][i]
		var par: Node3D = drawer if i == 1 else self
		var off := Vector3.ZERO if i == 1 else Vector3(3.7, 0, -5.98)
		blk(off.x, y, off.z, 2.0, 0.32, 0.06, U.pbr("PaintedWood008A", Color(1.0, 1.08, 1.05), 1.3), par)
		add(U.sph(0.05, 10, 8), U.metal(Color("#c9a65a"), 0.3), off + Vector3(0, y + 0.16, 0.05), par)
	add(U.cyl(0.18, 0.22, 0.1, 16), U.plastic(Color.WHITE), Vector3(4.35, 1.35, -6.55))
	add(U.cyl(0.03, 0.03, 0.45, 8), U.plastic(Color.WHITE), Vector3(4.35, 1.6, -6.55))
	var shade := U.pbr("Fabric019", Color("#efe3cf"), 0.5)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	shade.emission_enabled = true
	shade.emission = Color("#ffcf8a")
	shade.emission_energy_multiplier = 0.35
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cm := U.cyl(0.2, 0.36, 0.4, 18)
	cm.cap_top = false
	cm.cap_bottom = false
	var sh2 := add(cm, shade, Vector3(4.35, 1.95, -6.55))
	sh2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb2 := U.glow(Color("#ffd9a0"), 0.05)
	add(U.sph(0.1, 12, 10), bulb2, Vector3(4.35, 1.85, -6.55)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g2 := U.glow_sprite(self, Color("#ffcf96"), 1.2, Vector3(4.35, 1.9, -6.4))
	make_lamp("L2", Vector3(4.35, 1.95, -6.0), Color("#ffd2a0"), 2.8, 10.0, bulb2, g2)
	# robozinho de brinquedo
	var robo := group(Vector3(3.0, 1.3, -6.5))
	blk(0, 0, 0, 0.36, 0.4, 0.28, U.metal(Color("#8a93a6"), 0.35), robo)
	blk(0, 0.4, 0, 0.26, 0.24, 0.24, U.metal(Color("#c9d3e6"), 0.3), robo)
	for s in [-1, 1]:
		add(U.sph(0.04, 8, 6), U.glow(Color("#ff5d5d"), 2.0), Vector3(s * 0.06, 0.53, 0.12), robo)
	add(U.cyl(0.01, 0.01, 0.15, 6), U.metal(Color("#cccccc")), Vector3(0, 0.7, 0), robo)
	add(U.sph(0.035, 8, 6), U.glow(Color("#ffd23f"), 2.0), Vector3(0, 0.78, 0), robo)


func _drawing_tex() -> ImageTexture:
	# um desenho de criança: sol, bonequinho com 4 braços mecânicos, grama
	var img := Image.create(256, 200, false, Image.FORMAT_RGBA8)
	img.fill(Color("#fff8e8"))
	_disc(img, 40, 40, 22, Color("#ffd23f"))
	for i in 8:
		var a := i * PI / 4
		_line(img, Vector2(40, 40) + Vector2(cos(a), sin(a)) * 28, Vector2(40, 40) + Vector2(cos(a), sin(a)) * 40, Color("#ff9f1c"), 3)
	_ring(img, 140, 90, 18, Color("#2f80ed"), 3)
	_line(img, Vector2(140, 108), Vector2(140, 150), Color("#2f80ed"), 3)
	_line(img, Vector2(140, 150), Vector2(125, 180), Color("#2f80ed"), 3)
	_line(img, Vector2(140, 150), Vector2(155, 180), Color("#2f80ed"), 3)
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var a := Vector2(140, 120)
		var b := Vector2(140 + s.x * 70, 120 + s.y * 40)
		var m := (a + b) / 2 + Vector2(0, -20)
		for k in 12:
			var t0 := k / 12.0
			var t1 := (k + 1) / 12.0
			_line(img, a.lerp(m, t0).lerp(m.lerp(b, t0), t0), a.lerp(m, t1).lerp(m.lerp(b, t1), t1), Color("#8a93a6"), 3)
		_disc(img, b.x, b.y, 6, Color("#3ee6e0"))
	for x in 256:
		var y := 186 + int(sin(x * 0.05) * 5)
		img.fill_rect(Rect2i(x, y, 1, 4), Color("#2ecc71"))
	_ring(img, 215, 70, 18, Color("#ff5d8f"), 3)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _disc(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in range(int(cy - r), int(cy + r) + 1):
		for x in range(int(cx - r), int(cx + r) + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and Vector2(x - cx, y - cy).length() <= r:
				img.set_pixel(x, y, c)


func _ring(img: Image, cx: float, cy: float, r: float, c: Color, w: float) -> void:
	for y in range(int(cy - r - w), int(cy + r + w) + 1):
		for x in range(int(cx - r - w), int(cx + r + w) + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and absf(Vector2(x - cx, y - cy).length() - r) <= w / 2:
				img.set_pixel(x, y, c)


func _line(img: Image, a: Vector2, b: Vector2, c: Color, w: float) -> void:
	var n := int(a.distance_to(b)) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_disc(img, p.x, p.y, w / 2, c)


# ---------------------------------------------------------------- parede da direita
func _right_wall() -> void:
	# TV no canto
	sblk(8.5, 0, -4.9, 1.0, 0.75, 2.6, U.paint(Color("#4d8dff")))
	blk(8.5, 0.1, -4.9, 0.04, 0.5, 2.3, U.paint(Color("#2f5fbf")))
	sblk(8.65, 1.78, -4.9, 0.7, 0.12, 2.6, wood_l)
	sblk(8.6, 1.9, -4.9, 0.8, 1.4, 2.5, U.plastic(Color("#222034")), {"name": "tv"})
	tv_mat = ShaderMaterial.new()
	tv_mat.shader = load("res://scripts/tv.gdshader")
	var scr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 1.2)
	scr.mesh = q
	scr.material_override = tv_mat
	scr.position = Vector3(8.19, 2.6, -4.9)
	scr.rotation.y = -PI / 2
	add_child(scr)
	add(U.sph(0.05, 8, 6), U.glow(Color("#ff3355"), 2.0), Vector3(8.19, 1.97, -3.85))
	tv_glow = U.glow_sprite(self, Color("#8fd8ff"), 3.2, Vector3(8.05, 2.6, -4.9))
	tv_glow.modulate.a = 0.0
	tv_light = OmniLight3D.new()
	tv_light.light_color = Color("#8fd8ff")
	tv_light.light_energy = 0.0
	tv_light.omni_range = 9.0
	tv_light.position = Vector3(7.4, 2.6, -4.9)
	add_child(tv_light)

	# JANELA com cortinas: a cidade lá fora
	var sky_m := U.mat(Color.WHITE)
	sky_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_m.albedo_texture = load("res://assets/mat/janela_noite.jpg")
	var sky := MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(WIN_W + 1.6, WIN_Y1 - WIN_Y0 + 1.2)
	sky.mesh = sq
	sky.material_override = sky_m
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.position = Vector3(RX + 0.9, (WIN_Y0 + WIN_Y1) / 2, WIN_Z)
	sky.rotation.y = -PI / 2
	add_child(sky)
	var frame := U.paint(Color.WHITE)
	blk(8.92, WIN_Y1, WIN_Z, 0.14, 0.14, WIN_W + 0.3, frame)
	blk(8.92, WIN_Y0 - 0.14, WIN_Z, 0.14, 0.14, WIN_W + 0.3, frame)
	for z in [WIN_Z - WIN_W / 2 - 0.07, WIN_Z, WIN_Z + WIN_W / 2 + 0.07]:
		blk(8.92, WIN_Y0, z, 0.14, WIN_Y1 - WIN_Y0, 0.1, frame)
	blk(8.92, (WIN_Y0 + WIN_Y1) / 2 - 0.03, WIN_Z, 0.1, 0.06, WIN_W, frame)
	# vidro levemente refletivo
	var glass := U.mat(Color(0.7, 0.8, 1.0, 0.08), 0.05, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gl := U.add(self, _bm(Vector3(0.02, WIN_Y1 - WIN_Y0, WIN_W)), glass, Vector3(RX + 0.05, (WIN_Y0 + WIN_Y1) / 2, WIN_Z), false)
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cortinas onduladas
	for s in [-1, 1]:
		var cg := group(Vector3(8.75, 0, WIN_Z + s * (WIN_W / 2 + 0.35)))
		for i in 6:
			var c := add(U.cyl(0.11, 0.13, 3.0, 10), U.fabric(Color("#ff7aa3") if i % 2 == 0 else Color("#ff5d8f")), Vector3(0, 2.55, (i - 2.5) * 0.17), cg)
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		curtains.append(cg)
	sblk(8.7, 4.15, WIN_Z, 0.8, 0.22, 4.4, U.fabric(Color("#ff5d8f")), {"name": "cortineiro"})
	# poeirinha brilhando no luar
	dust = GPUParticles3D.new()
	dust.amount = 45
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.5, 1.5, 1.4)
	pm.gravity = Vector3(0, -0.01, 0)
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.08
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	dust.process_material = pm
	var dm := QuadMesh.new()
	dm.size = Vector2(0.05, 0.05)
	var dmat := U.additive(Color("#dfe6ff"), 0.5)
	dmat.albedo_texture = U.tex("glow")
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.material = dmat
	dust.draw_pass_1 = dm
	dust.position = Vector3(6.0, 2.0, WIN_Z)
	add_child(dust)

	# ESCRIVANINHA com cadeira e objetos
	var dx := 8.3
	var dz := 0.9
	var dw := 1.4
	var dd := 3.0
	var dh := 1.2
	var desk_m := U.wood(Color("#c09060"))
	blk(dx, dh - 0.1, dz, dw, 0.1, dd, desk_m)
	for p in [[-0.62, -1.42], [0.62, -1.42], [-0.62, 1.42], [0.62, 1.42]]:
		blk(dx + p[0], 0, dz + p[1], 0.1, dh - 0.1, 0.1, U.wood(Color("#6b4a30")))
	blk(dx, 0.5, dz + 1.0, 1.3, 0.6, 0.9, desk_m)
	desk_drawer = group(Vector3(dx - 0.66, 0.8, dz + 1.0))
	blk(0, -0.12, 0, 0.05, 0.26, 0.8, U.wood(Color("#d0a070")), desk_drawer)
	add(U.sph(0.04, 10, 8), U.metal(Color("#c9a65a"), 0.3), Vector3(-0.05, 0, 0), desk_drawer)
	solid(dx - dw / 2, dx + dw / 2, dz - dd / 2, dz + dd / 2, 0, dh, {"name": "mesa"})
	# livros empilhados (degrau)
	var bc := [Color("#ff5d8f"), Color("#ffd23f"), Color("#2ecc71"), Color("#8a4dff"), Color("#ff9f1c")]
	for i in 5:
		var b := blk(8.55, dh + i * 0.16, 2.0, 0.7, 0.16, 0.6 - (i % 2) * 0.06, U.paint(bc[i]))
		b.rotation.y = 0.08 if i % 2 == 1 else -0.06
	solid(8.2, 8.9, 1.7, 2.3, 0, dh + 0.8, {"name": "livros"})
	# carta brilhando
	var lm := U.mat(Color("#fbf3df"), 0.8)
	lm.emission_enabled = true
	lm.emission = Color("#3ee6e0")
	lm.emission_energy_multiplier = 0.5
	letter = add(U.rbox(0.5, 0.02, 0.36), lm, Vector3(7.95, dh + 0.01, 0.5))
	letter.rotation.y = 0.3
	add(U.cyl(0.06, 0.06, 0.02, 14), U.mat(Color("#c0182f"), 0.4), Vector3(0, 0.015, 0), letter)
	letter_glow = U.glow_sprite(self, Color("#3ee6e0"), 1.1, Vector3(7.95, dh + 0.1, 0.5))
	letter_light = OmniLight3D.new()
	letter_light.light_color = Color("#3ee6e0")
	letter_light.light_energy = 1.2
	letter_light.omni_range = 3.5
	letter_light.position = Vector3(7.6, 1.8, 0.5)
	add_child(letter_light)
	# luminária articulada (modelo realista)
	U.no_shadows(U.model(self, "desk_lamp_arm_01", Vector3(8.5, dh, -0.25), 1.05, -PI / 2))
	var bulb1 := U.glow(Color("#fff0b0"), 3.0)
	add(U.sph(0.05, 12, 10), bulb1, Vector3(8.2, dh + 0.62, -0.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g1 := U.glow_sprite(self, Color("#ffd27a"), 1.4, Vector3(8.2, dh + 0.55, -0.2))
	make_lamp("L1", Vector3(7.95, dh + 0.45, -0.2), Color("#ffd27a"), 2.6, 11.0, bulb1, g1)
	# lápis e globo
	add(U.cyl(0.09, 0.08, 0.25, 12), U.plastic(Color("#2ecc71")), Vector3(8.6, dh + 0.12, 0.95))
	var pc := [Color("#ff5d5d"), Color("#ffd23f"), Color("#4d8dff")]
	for i in 3:
		add(U.cyl(0.015, 0.015, 0.35, 6), U.paint(pc[i]), Vector3(8.58 + i * 0.02, dh + 0.3, 0.93 + i * 0.02))
	var globe := group(Vector3(8.5, dh, 1.35))
	add(U.cyl(0.12, 0.15, 0.06, 14), U.metal(Color("#ffd23f"), 0.3), Vector3(0, 0.03, 0), globe)
	add(U.cyl(0.015, 0.015, 0.2, 6), U.metal(Color("#ffd23f"), 0.3), Vector3(0, 0.15, 0), globe)
	var gimg := Image.create(128, 64, false, Image.FORMAT_RGB8)
	gimg.fill(Color("#2f80ed"))
	for i in 9:
		_disc(gimg, randf_range(0, 128), randf_range(10, 54), randf_range(5, 12), Color("#2ecc71"))
	gimg.generate_mipmaps()
	var gm := U.plastic(Color.WHITE)
	gm.albedo_texture = ImageTexture.create_from_image(gimg)
	globe_ball = group(Vector3(0, 0.42, 0), globe)
	add(U.sph(0.2, 18, 14), gm, Vector3.ZERO, globe_ball)
	# cadeira de madeira pintada (modelo realista)
	U.model(self, "painted_wooden_chair_01", Vector3(6.75, 0, 0.9), 1.7, PI / 2)
	solid(6.25, 7.25, 0.4, 1.4, 0, 0.75, {"name": "cadeira"})
	solid(6.24, 6.36, 0.4, 1.4, 0.75, 1.65)
	# prateleira na parede (degrau para o cortineiro)
	sblk(8.65, 2.95, 4.0, 0.7, 0.12, 1.3, wood_l)
	var shc := [Color("#3ee6e0"), Color("#ff5d8f"), Color("#ffd23f")]
	for i in 3:
		blk(8.75, 3.07, 3.55 + i * 0.32, 0.3, 0.4, 0.2, U.plastic(shc[i]))


func _city_tex() -> ImageTexture:
	var w := 256
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		img.fill_rect(Rect2i(0, y, w, 1), Color("#0d0b33").lerp(Color("#3b2a7a"), float(y) / h))
	for i in 40:
		img.set_pixel(randi() % w, randi() % int(h * 0.6), Color(1, 1, 1) * randf_range(0.4, 1.0))
	_disc(img, 190, 40, 20, Color("#fff4c2"))
	_disc(img, 184, 36, 4, Color("#e8dca8"))
	var x := 0
	while x < w:
		var bw := randi_range(20, 40)
		var bh := randi_range(60, 160)
		img.fill_rect(Rect2i(x, h - bh, bw, bh), [Color("#1a1440"), Color("#211a52"), Color("#160f36")].pick_random())
		var yy := h - bh + 6
		while yy < h - 4:
			var xx := x + 4
			while xx < x + bw - 5:
				if randf() < 0.35:
					img.fill_rect(Rect2i(xx, yy, 3, 4), [Color("#ffd23f"), Color("#ffe9a0"), Color("#8fe9ff")].pick_random())
				xx += 7
			yy += 9
		x += bw + randi_range(1, 5)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- parede de baixo e porta
func _south_west() -> void:
	# estante com livros
	blk(-0.5, 0, 6.95, 3.0, 2.6, 0.1, U.wood(Color("#a8704a")))
	for x in [-1.95, 0.95]:
		blk(x, 0, 6.65, 0.1, 2.6, 0.7, wood_l)
	blk(-0.5, 2.5, 6.65, 3.0, 0.1, 0.7, wood_l)
	solid(-2, 1, 6.3, 7, 0, 2.6)
	var bcs := [Color("#ff5d8f"), Color("#ffd23f"), Color("#2ecc71"), Color("#4d8dff"), Color("#8a4dff"), Color("#ff9f1c")]
	for y in [0.15, 0.95, 1.75]:
		blk(-0.5, y, 6.6, 2.8, 0.06, 0.6, wood_l)
		var x := -1.85
		while x < 0.8:
			var bw := randf_range(0.12, 0.22)
			var bh := randf_range(0.45, 0.65)
			var b := blk(x + bw / 2, y + 0.06, 6.5, bw, bh, 0.4, U.paint(bcs.pick_random()))
			if randf() < 0.15:
				b.rotation.z = 0.2
			x += bw + 0.02
	# pufe (quica!)
	var pufe := add(U.sph(0.85, 32, 20), U.pbr("Fabric020", Color(0.95, 0.9, 1.0), 0.5), Vector3(-3.3, 0.42, 5.5))
	pufe.scale = Vector3(1, 0.55, 1)
	solid(-4.0, -2.6, 4.8, 6.2, 0, 0.7, {"bouncy": 11.5, "name": "pufe"})
	# tapete redondo com costura
	var rugs := [[3.2, "Carpet012", 0.01], [2.4, "Carpet016", 0.015], [1.5, "Carpet013", 0.02]]
	for r in rugs:
		var m := U.pbr(r[1], Color.WHITE, 1.0, 1.0)
		var rug := add(U.cyl(r[0], r[0], 0.02, 64), m, Vector3(0.5, r[2], 1.2))
		rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# porta (oeste)
	door_piv = group(Vector3(-8.95, 0, 2.6))
	blk(0, 0, 0.9, 0.12, 3.2, 1.8, U.wood(Color("#c0875a")), door_piv)
	add(U.sph(0.08, 10, 8), U.metal(Color("#ffd23f"), 0.25), Vector3(0.1, 1.45, 1.6), door_piv)
	blk(0.07, 0.5, 0.9, 0.02, 1.0, 1.3, U.wood(Color("#a8704a")), door_piv)
	blk(0.07, 1.8, 0.9, 0.02, 1.0, 1.3, U.wood(Color("#a8704a")), door_piv)
	door_glow = MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(1.8, 3.2)
	door_glow.mesh = dq
	door_glow.material_override = U.unshaded(Color("#ffe9a0"), 0.0)
	door_glow.position = Vector3(-8.98, 1.6, 3.5)
	door_glow.rotation.y = PI / 2
	add_child(door_glow)
	# interruptor
	add(U.rbox(0.04, 0.34, 0.22), U.paint(Color("#f4f1ff")), Vector3(-8.97, 1.35, 1.4))
	switch_t = add(U.rbox(0.06, 0.12, 0.08), U.plastic(Color("#ff5d8f")), Vector3(-8.93, 1.42, 1.4))
	# pôsteres
	_poster(Vector3(-8.97, 3, -2.6), PI / 2, Vector2(1.6, 2.1), "robo")
	_poster(Vector3(4, 3, 6.97), PI, Vector2(2.2, 1.5), "planeta")
	_poster(Vector3(-5.5, 3, 6.97), PI, Vector2(1.6, 1.6), "bola")
	# luz do teto (luminária pendente realista)
	U.model(self, "modern_ceiling_lamp_01", Vector3(0, WH - 1.3, 1.2), 1.3)
	var bulb3 := U.glow(Color("#fff6d8"), 0.05)
	add(U.sph(0.12, 12, 10), bulb3, Vector3(0, WH - 1.15, 1.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var g3 := U.glow_sprite(self, Color("#fff1c9"), 2.4, Vector3(0, WH - 1.05, 1.2))
	make_lamp("L3", Vector3(0, WH - 1.4, 1.2), Color("#fff1c9"), 3.2, 22.0, bulb3, g3)
	# caixa-surpresa (pula quando você chega perto)
	var jg := group(Vector3(3.3, 0, 4.6))
	var box_m := U.pbr("PaintedWood006A", Color("#a8473f"), 1.0)
	blk(0, 0, 0, 0.7, 0.7, 0.7, box_m, jg)
	var trim := U.pbr("Wood026", Color("#c9a46a"), 1.0)
	for e in [[-1, -1], [-1, 1], [1, -1], [1, 1]]:
		blk(e[0] * 0.34, 0, e[1] * 0.34, 0.05, 0.7, 0.05, trim, jg)
	blk(0, 0.7, 0, 0.74, 0.05, 0.74, trim, jg)
	# manivela do lado
	var crank_m := U.metal(Color("#b9b2a2"))
	var ax := add(U.cyl(0.025, 0.025, 0.12, 10), crank_m, Vector3(0.41, 0.42, 0), jg)
	ax.rotation.z = PI / 2
	blk(0.47, 0.42, 0, 0.03, 0.22, 0.04, crank_m, jg)
	var knob := add(U.cyl(0.035, 0.035, 0.1, 12), U.pbr("Wood022", Color.WHITE, 1.0), Vector3(0.52, 0.32, 0), jg)
	knob.rotation.z = PI / 2
	var spring := group(Vector3(0, 0.7, 0), jg)
	spring.visible = false
	for i in 6:
		var t := add(U.torus(0.13, 0.03), U.metal(Color("#c9d3e6")), Vector3(0, i * 0.1, 0), spring)
		t.rotation.x = 0.0
	var jh := group(Vector3(0, 0.7, 0), spring)
	# rosto de porcelana pintado à mão
	var face := U.paint_tex(256, 128, func(x: int, y: int) -> Color:
		var u := x / 256.0
		var v := y / 128.0
		var c := Color("#efe3cf")
		for sx in [-1.0, 1.0]:
			var d := Vector2((u - 0.5 - sx * 0.045) * 2.0, v - 0.44).length()
			if d < 0.035:
				c = Color("#1c1418")
			elif d < 0.05:
				c = Color("#f7f2ea")
			var ck := Vector2((u - 0.5 - sx * 0.08) * 2.0, v - 0.56).length()
			if ck < 0.06:
				c = c.lerp(Color("#d98a8a"), 0.5 * (1.0 - ck / 0.06))
		var mu := (u - 0.5) * 2.0
		var arc := 0.6 + mu * mu * -3.0
		if absf(mu) < 0.1 and absf(v - arc) < 0.014:
			c = Color("#8e2a2a")
		if absf(mu) < 0.012 and v > 0.48 and v < 0.53:
			c = c.darkened(0.15)
		return c)
	var face_m := StandardMaterial3D.new()
	face_m.albedo_texture = face
	face_m.roughness = 0.28
	face_m.clearcoat_enabled = true
	face_m.clearcoat = 0.6
	var head := add(U.sph(0.24), face_m, Vector3.ZERO, jh)
	head.rotation.y = PI
	# gola de babado
	for i in 10:
		var a := i * TAU / 10.0
		var r := add(U.sph(0.08, 10, 6), U.fabric(Color("#e9e2d6")), Vector3(cos(a) * 0.2, -0.2, sin(a) * 0.2), jh)
		r.scale = Vector3(1.0, 0.45, 1.0)
	var hat := CylinderMesh.new()
	hat.top_radius = 0.0
	hat.bottom_radius = 0.16
	hat.height = 0.3
	add(hat, U.fabric(Color("#4b3a78")), Vector3(0, 0.3, 0), jh)
	add(U.sph(0.04, 10, 8), U.fabric(Color("#e9e2d6")), Vector3(0, 0.46, 0), jh)
	jack = {"g": jg, "spring": spring, "head": jh, "popped": false, "t": 0.0}
	solid(2.95, 3.65, 4.25, 4.95, 0, 0.76)
	# chinelos e carrinho
	var sl := blk(-7.6, 0, -3.6, 0.28, 0.1, 0.6, U.plastic(Color("#3ee6e0")))
	sl.rotation.y = 0.3
	var sl2 := blk(-7.1, 0, -3.4, 0.28, 0.1, 0.6, U.plastic(Color("#3ee6e0")))
	sl2.rotation.y = -0.2
	var car := group(Vector3(5.6, 0, 3.6))
	car.rotation.y = 0.7
	blk(0, 0.08, 0, 0.5, 0.18, 0.28, U.plastic(Color("#ff5d5d")), car)
	blk(-0.04, 0.26, 0, 0.26, 0.14, 0.24, U.plastic(Color("#8fe9ff")), car)
	for p in [[-0.16, -0.15], [0.16, -0.15], [-0.16, 0.15], [0.16, 0.15]]:
		var wh := add(U.cyl(0.07, 0.07, 0.05, 10), dark, Vector3(p[0], 0.07, p[1]), car)
		wh.rotation.x = PI / 2


func _props() -> void:
	# objetos realistas (Poly Haven, CC0) para o quarto parecer de verdade
	U.model(self, "wall_clock", Vector3(2.4, 3.4, 6.98), 0.5, PI)
	U.model(self, "boombox", Vector3(2.3, 0, 6.55), 0.55, PI)
	solid(1.95, 2.65, 6.45, 7.0, 0, 0.55)
	U.model(self, "rubber_duck_toy", Vector3(-1.4, 2.6, 6.6), 0.35, PI + 0.4)
	U.model(self, "football", Vector3(-1.2, 0, 3.4), 0.36, 0.3)
	U.model(self, "cardboard_box_01", Vector3(-8.25, 0, -1.2), 0.0, 0.2, Vector3(0.7, 0.62, 0.9))
	solid(-8.6, -7.9, -1.65, -0.75, 0, 0.6)
	U.model(self, "wicker_basket_01", Vector3(-8.2, 0, -4.3), 0.0, 1.2, Vector3(0.7, 0.3, 0.6))
	U.model(self, "alarm_clock_01", Vector3(2.75, 1.3, -6.35), 0.2, 0.4)
	U.model(self, "standing_picture_frame_01", Vector3(8.75, 3.07, 4.45), 0.42, -PI / 2)


func _poster(pos: Vector3, ry: float, size: Vector2, kind: String) -> void:
	var w := 128
	var h := int(128 * size.y / size.x)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	match kind:
		"robo":
			img.fill(Color("#ff9f1c"))
			_disc(img, w / 2.0, h * 0.42, 34, Color("#1d1442"))
			img.fill_rect(Rect2i(w / 2 - 24, int(h * 0.42) - 10, 14, 10), Color("#3ee6e0"))
			img.fill_rect(Rect2i(w / 2 + 10, int(h * 0.42) - 10, 14, 10), Color("#3ee6e0"))
			for k in 4:
				_line(img, Vector2(w / 2.0, h * 0.6), Vector2(14 + k * 33, h * 0.88), Color("#1d1442"), 4)
		"planeta":
			img.fill(Color("#1d1442"))
			_disc(img, w * 0.35, h * 0.55, 24, Color("#8a4dff"))
			for k in 60:
				var a := k / 60.0 * TAU
				_disc(img, w * 0.35 + cos(a) * 42, h * 0.55 + sin(a) * 11 - cos(a) * 8, 2, Color("#ffd23f"))
			U.star_img(img, w * 0.78, h * 0.28, 9, Color("#ffd23f"))
			U.star_img(img, w * 0.86, h * 0.7, 5, Color("#ffd23f"))
		_:
			img.fill(Color("#2ecc71"))
			_disc(img, w / 2.0, h / 2.0, 40, Color.WHITE)
			_disc(img, w / 2.0, h / 2.0, 20, Color("#1d1442"))
	img.generate_mipmaps()
	var m := U.mat(Color.WHITE, 0.8)
	m.albedo_texture = ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = ry
	add_child(mi)


# ---------------------------------------------------------------- acabamento
func _finish() -> void:
	# reflexos do quarto (metal, verniz e vidro refletem o ambiente)
	var rp := ReflectionProbe.new()
	rp.size = Vector3(RX * 2, WH, RZ * 2)
	rp.position = Vector3(0, WH / 2, 0)
	rp.box_projection = true
	rp.interior = true
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	rp.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	add_child(rp)
	# sombras de contato embaixo dos móveis (deixa tudo "pousado" no chão)
	var cm := U.mat(Color.BLACK)
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.albedo_texture = U.tex("contact")
	cm.albedo_color = Color(0, 0, 0, 0.5)
	cm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for c in G.boxes:
		if c.bot > 0.01 or c.top < 0.5 or c.top >= WH:
			continue
		var w: float = c.x1 - c.x0
		var d: float = c.z1 - c.z0
		if w * d < 0.15 or w > 3.5 and d > 3.5:
			continue
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(w * 1.6 + 0.3, d * 1.6 + 0.3)
		mi.mesh = pm
		mi.material_override = cm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((c.x0 + c.x1) / 2, 0.025, (c.z0 + c.z1) / 2)
		add_child(mi)


# ---------------------------------------------------------------- animações do quarto
var chest_open := 0.0
var drawer_out := 0.0
var desk_drawer_out := 0.0
var quadro_tilt := 0.0
var globe_spin := 0.0
var door_open := 0.0
var tv_mode := 0


func animate(dt: float, player_pos: Vector3) -> void:
	chest_lid.rotation.x = lerpf(chest_lid.rotation.x, -1.2 * chest_open, dt * 5)
	drawer.position.z = lerpf(drawer.position.z, -5.98 + 0.5 * drawer_out, dt * 6)
	desk_drawer.position.x = lerpf(desk_drawer.position.x, 8.3 - 0.66 - 0.5 * desk_drawer_out, dt * 6)
	quadro.rotation.z = lerpf(quadro.rotation.z, 0.6 * quadro_tilt, dt * 4)
	globe_spin = maxf(0.0, globe_spin - dt * 3.0)
	globe_ball.rotation.y += dt * (0.3 + globe_spin)
	door_piv.rotation.y = lerpf(door_piv.rotation.y, -1.4 * door_open, dt * 3)
	for d in arm_doors:
		d.open = lerpf(d.open, d.want, dt * 4)
		(d.piv as Node3D).rotation.y = -d.s * 1.6 * d.open
	for i in curtains.size():
		var cg: Node3D = curtains[i]
		cg.rotation.x = sin(G.time * 0.8 + i) * 0.015
	# coelho olha para você (de leve...)
	var bp := bunny_head.global_position
	var want := atan2(player_pos.x - bp.x, player_pos.z - bp.z)
	bunny_head.rotation.y = G.lerp_ang(bunny_head.rotation.y, clampf(wrapf(want, -PI, PI), -1.2, 1.2), dt * 1.5)
	# caixa-surpresa
	var jp: Vector3 = (jack.g as Node3D).position
	if not jack.popped and Vector2(player_pos.x - jp.x, player_pos.z - jp.z).length() < 1.6:
		jack.popped = true
		jack.t = 0.0
		(jack.spring as Node3D).visible = true
		Sfx.play("boing")
		if G.main:
			G.main.found("Caixa-surpresa! Que susto...", 2, jp.x, 0.8, jp.z + 0.8)
	if jack.popped:
		jack.t += dt
		var s := minf(1.0, jack.t * 4.0)
		(jack.spring as Node3D).scale = Vector3(1, s * (1.0 + sin(jack.t * 12.0) * 0.15 * exp(-jack.t * 2.0)), 1)
	tv_mat.set_shader_parameter("mode", tv_mode)
	tv_mat.set_shader_parameter("t", G.time)
