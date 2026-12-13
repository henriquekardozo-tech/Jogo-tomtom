extends Node3D
## SOMBRA: o medo do escuro (chefe do nível 3) e as Sombrinhas (filhotes).
## Visual (v7): uma figura comprida e magrela feita de blocos escuros com a borda acesa em roxo,
## corcunda, com braços que quase arrastam no chão e dedos compridos. Cabeça de bloco inclinada,
## olhos fundos com pontinhos acesos e um sorrisão de dentes acesos. Numa das mãos ela segura
## a lâmpada que roubou do quarto (é por isso que as luzes apagaram!).
## Golpe = os blocos se espalham e voltam. Tonta = fica mole e caída.
## Forte no escuro (escudo). Acenda uma luz para deixá-la tonta e aí ataque!

var r := 1.0
var big := false
var mat: StandardMaterial3D          # blocos (textura de pixels com borda acesa)
var eye_m: StandardMaterial3D
var mouth_m: StandardMaterial3D
var tooth_m: StandardMaterial3D
var bulb_m: StandardMaterial3D
var body: Node3D
var hips: Node3D
var chest: Node3D
var head: Node3D
var legs: Array[Node3D] = []         # [coxa, joelho] de cada perna
var arms: Array = []                 # {sh, el, wr, fingers, side}
var segs: Array[Dictionary] = []     # cada bloco: {m, rest, d, spin}
var teeth: Array[MeshInstance3D] = []
var mouth: MeshInstance3D
var smile: MeshInstance3D
var bulb: Node3D
var bulb_light: OmniLight3D
var wisps: Array[MeshInstance3D] = []     # (as Sombras antigas tinham fumaça; ficou vazio)
var brows: Array[MeshInstance3D] = []
var shield: MeshInstance3D
var shield_m: StandardMaterial3D
var stars: Node3D
var scatter := 0.0          # 1 = blocos espalhados; volta sozinho para 0
var scatter_back := 1.5
var loose := 0.0            # 1 = mole (tonta)
var walk_ph := 0.0
var last_pos := Vector3.ZERO
var calm_t := 0.0
var rng := RandomNumberGenerator.new()

# estado do chefe
var hp := 12
var max_hp := 12
var stun := 0.0
var flash := 0.0
var speed := 1.5
var state := "hidden"
var t := 0.0
var spawn_t := 5.0
var pos := Vector3(-4.4, 0, -4)
var scl := 0.2
var slam_cd := 6.0
var slam = null
var stage := 1

static var _texs: Array = []


## Textura 8x8 de pixels: miolo escuro com pontinhos e a borda do bloco acesa.
static func _block_textures() -> Array:
	if not _texs.is_empty():
		return _texs
	var g := RandomNumberGenerator.new()
	g.seed = 2026
	var alb := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var emi := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 8:
			var edge := x == 0 or y == 0 or x == 7 or y == 7
			var n := g.randf()
			var v := 0.09 + n * 0.09
			var e := 0.0
			if edge:
				v = 0.2
				e = 0.75 + n * 0.25
			elif n > 0.88:
				e = 0.45
			alb.set_pixel(x, y, Color(v * 0.95, v * 0.8, v * 1.25))
			emi.set_pixel(x, y, Color(e, e, e))
	_texs = [ImageTexture.create_from_image(alb), ImageTexture.create_from_image(emi)]
	return _texs


func setup(radius: float, is_big: bool) -> void:
	r = radius
	big = is_big
	rng.seed = 33 if big else randi()
	var tx := _block_textures()
	mat = StandardMaterial3D.new()
	mat.albedo_texture = tx[0]
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_triplanar = true      # cada face do bloco pega a textura inteira (borda acesa na quina)
	mat.uv1_offset = Vector3(0.5, 0.5, 0.5)
	mat.roughness = 0.65
	mat.emission_enabled = true
	mat.emission_texture = tx[1]
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.rim_enabled = true
	mat.rim = 0.6
	mat.rim_tint = 0.3
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.disable_ambient_light = true
	eye_m = U.glow(Color("#ffd27a"), 5.0)
	mouth_m = U.glow(Color("#ff8a3a"), 2.2)
	tooth_m = U.glow(Color("#fff1d6"), 2.6)
	var hole := U.unshaded(Color("#020104"))

	body = Node3D.new()
	body.scale = Vector3.ONE * r
	add_child(body)
	# pernas compridas (os pés ficam no chão quando o centro está a 1,4 de altura)
	hips = _joint(body, Vector3(0, -0.05, 0))
	for s in [-1, 1]:
		var th := _joint(hips, Vector3(s * 0.2, 0, 0))
		_seg(th, Vector3(0, -0.33, 0), Vector3(0.16, 0.66, 0.16))
		var kn := _joint(th, Vector3(0, -0.66, 0))
		_seg(kn, Vector3(0, -0.33, 0), Vector3(0.13, 0.66, 0.13))
		_seg(kn, Vector3(0, -0.67, 0.08), Vector3(0.18, 0.08, 0.34))
		legs.append(th)
		legs.append(kn)
	# tronco fino e corcunda
	chest = _joint(hips, Vector3(0, 0.02, 0))
	chest.rotation.x = 0.38
	_seg(chest, Vector3(0, 0.24, 0), Vector3(0.34, 0.46, 0.22))
	_seg(chest, Vector3(0, 0.72, 0.02), Vector3(0.56, 0.5, 0.3))
	_seg(chest, Vector3(0, 1.04, 0.06), Vector3(0.14, 0.16, 0.14))     # pescoço
	# cabeça de bloco, inclinada, com olhos fundos e sorrisão
	head = _joint(chest, Vector3(0, 1.12, 0.1))
	head.rotation = Vector3(-0.25, 0, 0.28)
	_seg(head, Vector3(0, 0.34, 0.04), Vector3(0.6, 0.66, 0.56))
	for s in [-1, 1]:
		var sock := U.add(head, U.rbox(0.15, 0.17, 0.04), hole, Vector3(s * 0.15, 0.44, 0.31), false)
		sock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pu := U.add(head, _box(), eye_m, Vector3(s * 0.14, 0.43, 0.335), false)
		pu.scale = Vector3(0.045, 0.045, 0.02)
	mouth = U.add(head, _box(), hole, Vector3(0, 0.2, 0.31), false)
	mouth.scale = Vector3(0.46, 0.15, 0.03)
	var lip := U.add(head, _box(), mouth_m, Vector3(0, 0.2, 0.305), false)
	lip.scale = Vector3(0.5, 0.19, 0.02)
	for row in 2:
		for i in 7:
			var tooth := U.add(head, _box(), tooth_m, Vector3(-0.18 + i * 0.06, 0.245 - row * 0.085, 0.328), false)
			tooth.scale = Vector3(0.045, 0.055, 0.02)
			teeth.append(tooth)
	smile = U.add(head, U.torus(0.1, 0.022), mouth_m, Vector3(0, 0.24, 0.32), false)
	smile.rotation.x = PI / 2
	smile.scale = Vector3(1, 1, 0.5)
	smile.visible = false
	# braços compridos que quase arrastam no chão, com dedos longos
	for s in [-1, 1]:
		var sh := _joint(chest, Vector3(s * 0.33, 0.9, 0.02))
		sh.rotation.z = s * 0.12
		_seg(sh, Vector3(0, -0.38, 0), Vector3(0.12, 0.76, 0.12))
		var el := _joint(sh, Vector3(0, -0.76, 0))
		el.rotation.x = -0.35
		_seg(el, Vector3(0, -0.36, 0), Vector3(0.1, 0.72, 0.1))
		var wr := _joint(el, Vector3(0, -0.72, 0))
		_seg(wr, Vector3(0, -0.06, 0), Vector3(0.16, 0.12, 0.08))
		var fingers: Array[Node3D] = []
		for f in 4:
			var fj := _joint(wr, Vector3(-0.06 + f * 0.04, -0.11, 0.0))
			fj.rotation = Vector3(0.2, 0, (f - 1.5) * 0.12)
			_seg(fj, Vector3(0, -0.15, 0), Vector3(0.03, 0.3, 0.03))
			var f2 := _joint(fj, Vector3(0, -0.3, 0))
			f2.rotation.x = 0.4
			_seg(f2, Vector3(0, -0.11, 0), Vector3(0.025, 0.22, 0.025))
			fingers.append(fj)
		arms.append({"sh": sh, "el": el, "wr": wr, "fingers": fingers, "side": s})
	# a lâmpada roubada do quarto (só a Sombra grande)
	if big:
		var wr0: Node3D = arms[1].wr
		bulb = _joint(wr0, Vector3(0, -0.34, 0.12))
		bulb_m = U.glow(Color("#ffe9a8"), 0.8)
		var gl := U.add(bulb, U.sph(0.13, 14, 10), bulb_m, Vector3(0, -0.04, 0), false)
		gl.scale = Vector3(1, 1.2, 1)
		U.add(bulb, U.cyl(0.06, 0.06, 0.1, 10), U.metal(Color("#b8b8c0")), Vector3(0, 0.1, 0), false)
		bulb_light = OmniLight3D.new()
		bulb_light.light_color = Color("#ffd98a")
		bulb_light.light_energy = 0.5
		bulb_light.omni_range = 2.6
		bulb_light.shadow_enabled = false
		bulb.add_child(bulb_light)
		shield_m = U.additive(Color("#4a2a8a"), 0.12)
		shield_m.rim_enabled = true
		shield = U.add(self, U.sph(1.0, 24, 16), shield_m, Vector3(0, 0.35, 0.1), false)
		shield.scale = Vector3(1.6, 2.1, 1.6)
		stars = Node3D.new()
		stars.position.y = 2.35
		add_child(stars)
		for i in 4:
			var a := i / 4.0 * TAU
			var st := U.add(stars, U.sph(0.12, 4, 2), U.glow(Color("#ffd23f"), 3.0), Vector3(cos(a) * 0.6, 0, sin(a) * 0.6))
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_look(false)
	animate_wisps(4.0)


func _box() -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	return b


func _joint(parent: Node3D, p: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = p
	parent.add_child(j)
	return j


## Um bloco do corpo (cubo esticado). Guarda a posição de descanso para poder se espalhar e voltar.
func _seg(parent: Node3D, p: Vector3, size: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _box()
	m.material_override = mat
	m.position = p
	m.scale = size
	parent.add_child(m)
	var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 1.0), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.5, 1.0)
	segs.append({"m": m, "rest": p, "d": d, "spin": Vector3(rng.randf_range(-3, 3), rng.randf_range(-3, 3), rng.randf_range(-3, 3))})
	return m


## Desmancha: os blocos voam para fora e voltam (golpe, aparecer, ser vencida).
func shatter(k := 1.0, back := 1.5) -> void:
	scatter = maxf(scatter, k)
	scatter_back = back


## Vencida: o sorrisão some e vira um sorriso pequeno (ela só queria companhia).
func calm() -> void:
	calm_t = 1.0
	for tt in teeth:
		tt.visible = false
	mouth.visible = false
	smile.visible = true
	if bulb != null:
		bulb.visible = false     # a lâmpada volta para o quarto


func set_look(stunned: bool) -> void:
	var dt := get_process_delta_time()
	loose = move_toward(loose, 1.0 if stunned else 0.0, dt * 2.5)
	if flash > 0.0:
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 2.5
		mat.albedo_color = Color(1.6, 1.5, 1.8)
	elif stunned:
		mat.emission = Color("#b07cff")
		mat.emission_energy_multiplier = 1.4
		mat.albedo_color = Color("#9c86d6")
	else:
		mat.emission = Color("#6a34d8")
		mat.emission_energy_multiplier = 0.9
		mat.albedo_color = Color.WHITE
	eye_m.emission_energy_multiplier = (1.6 + absf(sin(G.time * 9.0)) * 2.0) if stunned else 5.0
	if bulb_m != null:
		# a lâmpada pisca fraquinha na mão dela
		var fl := 0.6 + absf(sin(G.time * 13.0) * sin(G.time * 3.7)) * 0.9
		bulb_m.emission_energy_multiplier = fl
		bulb_light.light_energy = fl * 0.45


## Mexe o corpo (o nome ficou da Sombra antiga; o main chama todo quadro).
func animate_wisps(speed_k: float) -> void:
	var dt := get_process_delta_time()
	scatter = move_toward(scatter, 0.0, dt * scatter_back)
	var sc := scatter * scatter * (3.0 - 2.0 * scatter)
	var tt := G.time
	# anda de verdade: as pernas seguem o quanto ela se moveu
	var moved := Vector2(global_position.x - last_pos.x, global_position.z - last_pos.z).length()
	last_pos = global_position
	var spd := clampf(moved / maxf(dt, 0.001) / maxf(r, 0.2), 0.0, 4.0)
	walk_ph += dt * (2.5 + spd * 2.2)
	var sw := sin(walk_ph) * clampf(spd * 0.3, 0.08, 0.55)
	for i in 2:
		var th: Node3D = legs[i * 2]
		var kn: Node3D = legs[i * 2 + 1]
		var ph := sw * (1.0 if i == 0 else -1.0)
		th.rotation.x = -ph - loose * 0.2
		kn.rotation.x = maxf(0.0, ph) * 0.9 + 0.1 + loose * 0.5
	hips.position.y = -0.05 + absf(sin(walk_ph)) * 0.04 - loose * 0.12
	chest.rotation.x = 0.38 + sin(tt * 1.3) * 0.04 + loose * 0.3
	chest.rotation.y = sin(walk_ph) * 0.08
	head.rotation = Vector3(-0.25 + loose * 0.45 + sin(tt * 0.9) * 0.05, sin(tt * 0.7) * 0.15, 0.28 + sin(tt * 1.1) * 0.08 + loose * sin(tt * 4.0) * 0.15)
	for a in arms:
		var s: float = a.side
		var sh: Node3D = a.sh
		var el: Node3D = a.el
		# braços balançam ao andar e "procuram" na frente (dedos mexendo)
		sh.rotation.x = -sw * s * 0.8 - 0.25 - (1.0 - loose) * 0.15 * (0.5 + 0.5 * sin(tt * 1.6 + s))
		sh.rotation.z = s * (0.12 + loose * 0.1)
		el.rotation.x = -0.35 - (1.0 - loose) * 0.25 * (0.5 + 0.5 * sin(tt * 2.1 + s * 1.3))
		var fi := 0
		for fj in a.fingers:
			(fj as Node3D).rotation.x = 0.2 + sin(tt * speed_k * 0.9 + fi * 0.7 + s) * 0.25
			fi += 1
	# os dentes batem de leve (risadinha)
	if calm_t <= 0.0:
		mouth.scale.y = 0.15 + absf(sin(tt * 7.0)) * 0.03
	for sg in segs:
		var m: MeshInstance3D = sg.m
		if sc > 0.0:
			m.position = (sg.rest as Vector3) + (sg.d as Vector3) * sc * 1.2
			m.rotation = (sg.spin as Vector3) * sc
		elif m.position != sg.rest:
			m.position = sg.rest
			m.rotation = Vector3.ZERO
	head.position.y = 1.12 + sc * 0.5
