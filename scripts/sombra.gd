extends Node3D
## SOMBRA: o medo do escuro (chefe do nível 3) e as Sombrinhas (filhotes).
## Visual (v6): um monte de blocos escuros flutuando soltos, cada um com a borda
## acesa em roxo, formando cabeça, corpo, braços e uma "fumaça" de bloquinhos
## que cai e some. Olhos quadrados acesos e um brilho roxo por dentro.
## Golpe = os blocos se espalham e voltam. Tonta = os blocos ficam frouxos.
## Forte no escuro (escudo). Acenda uma luz para deixá-la tonta e aí ataque!

var r := 1.0
var big := false
var mat: StandardMaterial3D          # blocos (textura de pixels com borda acesa)
var core_m: StandardMaterial3D       # brilho roxo lá dentro
var eye_m: StandardMaterial3D
var body: Node3D
var head: Node3D
var mm: MultiMesh
var parts: Array[Dictionary] = []
var cores: Array[MeshInstance3D] = []
var wisps: Array[MeshInstance3D] = []     # (a Sombra antiga tinha pontas de fumaça; ficou vazio)
var brows: Array[MeshInstance3D] = []
var shield: MeshInstance3D
var shield_m: StandardMaterial3D
var stars: Node3D
var scatter := 0.0          # 1 = blocos espalhados; volta sozinho para 0
var scatter_back := 1.5     # velocidade da volta
var loose := 0.0            # 1 = blocos frouxos (tonta)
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
## (a mesma textura serve de cor e de brilho, para os pixels baterem certinho)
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
				e = 0.45       # brasinhas soltas no meio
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
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# cada face do cubo pega a textura inteira (posição local do cubo de 1x1x1)
	mat.uv1_triplanar = true
	mat.uv1_offset = Vector3(0.5, 0.5, 0.5)
	mat.roughness = 0.65     # com 1.0 o "rim" do Godot vira luz no corpo todo
	mat.emission_enabled = true
	mat.emission_texture = tx[1]
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.rim_enabled = true
	mat.rim = 0.6
	mat.rim_tint = 0.3
	# sem reflexo nem luz ambiente: senão ela espelhava o quarto e ficava clara
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.disable_ambient_light = true
	core_m = U.glow(Color("#8a3cff"), 1.5)
	eye_m = U.glow(Color("#ffd27a"), 4.0)
	eye_m.emission = Color("#ffb347")

	body = Node3D.new()
	body.scale = Vector3.ONE * r
	add_child(body)
	if big:
		# corpo: 3 x 2 x 2 blocos, ombros e cintura
		for x in [-1, 0, 1]:
			for y in 2:
				for z in 2:
					_part(Vector3(x * 0.42, 0.06 - y * 0.42, -0.2 + z * 0.4), 0.42, 0)
		for s in [-1, 1]:
			_part(Vector3(s * 0.76, 0.14, 0.0), 0.36, 0)
			_part(Vector3(s * 0.24, -0.8, 0.02), 0.34, 0)
			# braço: três blocos soltos que balançam a partir do ombro
			_part(Vector3(s * 1.0, -0.18, 0.06), 0.3, 1)
			_part(Vector3(s * 1.07, -0.52, 0.14), 0.26, 1)
			_part(Vector3(s * 1.1, -0.85, 0.26), 0.24, 1)
		for i in 11:
			_part(Vector3(rng.randf_range(-0.36, 0.36), -1.02, rng.randf_range(-0.3, 0.3)), rng.randf_range(0.12, 0.22), 2)
		for i in 7:
			var a := i / 7.0 * TAU
			_part(Vector3(cos(a), rng.randf_range(-0.7, 0.9), sin(a)), rng.randf_range(0.1, 0.17), 3)
		for p in [Vector3(-0.48, 1.08, -0.2), Vector3(0.44, 1.12, 0.1), Vector3(0.1, 1.14, -0.36)]:
			_part(p, 0.15, 4)     # lasquinhas soltas em cima da cabeça
		# brilho de dentro: aparece nas frestas e quando os blocos se espalham
		for p in [Vector3(0, -0.16, 0.18), Vector3(-0.22, 0.22, 0.22), Vector3(0.24, -0.5, 0.2), Vector3(0.0, -0.2, -0.05)]:
			var c := U.add(body, _box(), core_m, p, false)
			c.scale = Vector3.ONE * 0.22
			cores.append(c)
	else:
		_part(Vector3(-0.2, -0.5, 0.0), 0.4, 0)
		_part(Vector3(0.2, -0.54, 0.05), 0.36, 0)
		for i in 5:
			_part(Vector3(rng.randf_range(-0.25, 0.25), -0.78, rng.randf_range(-0.2, 0.2)), rng.randf_range(0.14, 0.22), 2)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box()
	mm.instance_count = parts.size()
	for i in parts.size():
		mm.set_instance_color(i, parts[i].c)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	body.add_child(mmi)

	# cabeça: um bloco grande com olhos quadrados e boca de dentes acesos
	head = Node3D.new()
	head.position = Vector3(0, 0.62, 0.02)
	body.add_child(head)
	var hb := U.add(head, _box(), mat, Vector3.ZERO)
	hb.scale = Vector3(0.88, 0.8, 0.8)
	for s in [-1, 1]:
		var e := U.add(head, U.rbox(0.22, 0.13, 0.05), eye_m, Vector3(s * 0.2, 0.06, 0.41), false)
		e.rotation.z = s * 0.18     # inclinados junto com as sobrancelhas
		var pu := U.add(head, _box(), U.glow(Color("#fff4d6"), 5.0), Vector3(s * 0.17, 0.05, 0.435), false)
		pu.scale = Vector3(0.07, 0.07, 0.02)
		if big:
			var br := U.add(head, _box(), U.mat(Color("#050308"), 0.9), Vector3(s * 0.22, 0.2, 0.43), false)
			br.scale = Vector3(0.3, 0.07, 0.07)
			br.rotation.z = s * 0.32
			brows.append(br)
	var mouth_m := U.glow(Color("#ff7a3a"), 2.0)
	for i in 6:
		var tooth := U.add(head, _box(), mouth_m, Vector3(-0.2 + i * 0.08, -0.18 + (0.03 if i % 2 == 0 else -0.01), 0.415), false)
		tooth.scale = Vector3(0.06, 0.06, 0.02)

	if big:
		shield_m = U.additive(Color("#4a2a8a"), 0.12)
		shield_m.rim_enabled = true
		shield = U.add(self, U.sph(1.65, 24, 16), shield_m, Vector3.ZERO, false)
		stars = Node3D.new()
		stars.position.y = 1.45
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


## Um bloco: k = 0 corpo, 1 braço, 2 fumaça que cai, 3 órbita, 4 lasca da cabeça.
func _part(p: Vector3, s: float, k: int) -> void:
	var jit := Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04))
	var out := (p + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.1, 0.6), rng.randf_range(-0.4, 0.4)))
	if out.length() < 0.1:
		out = Vector3.UP
	var v := rng.randf_range(0.75, 1.15)
	parts.append({
		"p": p + jit, "s": s * rng.randf_range(0.92, 1.06), "k": k, "ph": rng.randf() * TAU,
		"d": out.normalized() * rng.randf_range(0.8, 1.4),
		"rot": Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.16, 0.16)),
		"c": Color(v, v * 0.95, v * 1.05),
	})


## Desmancha: os blocos voam para fora e voltam (golpe, aparecer, ser vencida).
func shatter(k := 1.0, back := 1.5) -> void:
	scatter = maxf(scatter, k)
	scatter_back = back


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
		core_m.emission_energy_multiplier = 2.4 + sin(G.time * 8.0) * 0.8
	else:
		mat.emission = Color("#6a34d8")
		mat.emission_energy_multiplier = 0.9
		mat.albedo_color = Color.WHITE
		core_m.emission_energy_multiplier = 1.5 + sin(G.time * 3.0) * 0.4
	eye_m.emission_energy_multiplier = (1.6 + absf(sin(G.time * 9.0)) * 2.0) if stunned else 4.0


## Mexe os blocos (o nome ficou da Sombra antiga; o main chama todo quadro).
func animate_wisps(speed_k: float) -> void:
	var dt := get_process_delta_time()
	scatter = move_toward(scatter, 0.0, dt * scatter_back)
	var sc := scatter * scatter * (3.0 - 2.0 * scatter)
	var tt := G.time
	for i in parts.size():
		var p: Dictionary = parts[i]
		var ps: Vector3 = p.p
		var s: float = p.s
		var ph: float = p.ph
		var rot: Vector3 = p.rot
		match int(p.k):
			0:
				ps.y += sin(tt * 2.0 + ph) * 0.03
			1:
				var side := signf(ps.x)
				var sw := sin(tt * speed_k * 0.55 + (0.0 if side > 0.0 else PI)) * 0.4
				var sh := Vector3(side * 0.76, 0.14, 0.0)
				ps = sh + (ps - sh).rotated(Vector3.RIGHT, sw)
				ps.y += sin(tt * 2.4 + ph) * 0.03
			2:
				var f := fposmod(tt * 0.6 + ph / TAU, 1.0)
				ps += Vector3(ps.x, 0.0, ps.z) * f * 0.9 + Vector3(0.0, -f * 0.6, 0.0)
				s *= 1.0 - f * f
				rot += Vector3(f * 2.0, f * 3.0, 0.0)
			3:
				var a := ph + tt * 0.7
				ps = Vector3(cos(a) * 1.3, ps.y + sin(tt * 1.3 + ph) * 0.12, sin(a) * 1.3)
				rot += Vector3(tt, tt * 1.3, 0.0)
			4:
				ps.y += sin(tt * 2.0) * 0.04 + absf(sin(tt * 1.7 + ph)) * 0.08
				rot.y += tt * 0.8
		if loose > 0.0:
			ps += Vector3(p.d.x, -0.6, p.d.z) * loose * 0.12
			rot += Vector3(sin(tt * 3.0 + ph), 0.0, cos(tt * 2.5 + ph)) * 0.25 * loose
		if sc > 0.0:
			ps += p.d * sc * 1.5
			rot += p.d * sc * 4.0
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(rot).scaled(Vector3.ONE * maxf(s, 0.001)), ps))
	head.position = Vector3(0, 0.62 + sin(tt * 2.0) * 0.04 + sc * 0.6 - loose * 0.08, 0.02 + sc * 0.3)
	head.rotation = Vector3(sc * 0.5, 0.0, sin(tt * 1.3) * 0.06 + loose * sin(tt * 5.0) * 0.2 + sc * 0.4)
	for i in cores.size():
		cores[i].scale = Vector3.ONE * (0.2 + sin(tt * 4.0 + i) * 0.03 + sc * 0.1)
