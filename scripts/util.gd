class_name U
extends RefCounted
## Ferramentas para montar o mundo com código: materiais, texturas procedurais,
## caixas arredondadas (visual de brinquedo) e contorno de desenho animado.

static var _box_cache := {}
static var _tex := {}
static var outline_mat: StandardMaterial3D


# ---------------------------------------------------------------- malhas
## Caixa com cantos arredondados (como brinquedo de plástico).
static func rbox(w: float, h: float, d: float) -> Mesh:
	var m := minf(w, minf(h, d))
	if m < 0.07:
		var b := BoxMesh.new()
		b.size = Vector3(w, h, d)
		return b
	var key := "%.3f_%.3f_%.3f" % [w, h, d]
	if _box_cache.has(key):
		return _box_cache[key]
	var r := minf(0.06, m * 0.2)
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, d)
	bm.subdivide_width = 2
	bm.subdivide_height = 2
	bm.subdivide_depth = 2
	var arr := bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var H := Vector3(w / 2.0, h / 2.0, d / 2.0)
	var I := H - Vector3(r, r, r)
	for i in verts.size():
		var v := verts[i]
		for k in 3:
			if absf(absf(v[k]) - H[k]) > 1e-4:
				v[k] = signf(v[k]) * I[k]
		var c := Vector3(clampf(v.x, -I.x, I.x), clampf(v.y, -I.y, I.y), clampf(v.z, -I.z, I.z))
		var n := v - c
		if n.length_squared() > 1e-10:
			n = n.normalized()
			v = c + n * r
			norms[i] = n
		verts[i] = v
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_box_cache[key] = am
	return am


static func sph(r: float, seg := 24, rings := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func half_sph(r: float) -> SphereMesh:
	var s := sph(r, 24, 10)
	s.is_hemisphere = true
	s.height = r
	return s


static func cyl(rt: float, rb: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func torus(r: float, tube: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - tube
	t.outer_radius = r + tube
	t.rings = 24
	t.ring_segments = 10
	return t


## Coloca uma malha na cena. Devolve o MeshInstance3D.
static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Caixa arredondada com a base em y (não no centro).
static func blk(parent: Node3D, x: float, y: float, z: float, w: float, h: float, d: float, mat: Material) -> MeshInstance3D:
	return add(parent, rbox(w, h, d), mat, Vector3(x, y + h / 2.0, z))


# ---------------------------------------------------------------- materiais
static func mat(c: Color, rough := 0.75, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func glow(c: Color, energy := 1.5) -> StandardMaterial3D:
	var m := mat(c, 0.4)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func unshaded(c: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func additive(c: Color, alpha := 0.5) -> StandardMaterial3D:
	var m := unshaded(c, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true      # aditivo + névoa somava a névoa duas vezes (borrão claro)
	m.no_depth_test = false
	return m


## Material realista feito com fotos (texturas CC0 do ambientCG em assets/mat).
## scale = tamanho (em metros do jogo) que uma repetição da textura ocupa.
static func pbr(name: String, tint := Color.WHITE, scale := 1.0, rough_k := 1.0, world := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://assets/mat/%s/" % name
	m.albedo_texture = _ld(base + "albedo.jpg")
	m.albedo_color = tint
	var n := _ld(base + "normal.jpg")
	if n:
		m.normal_enabled = true
		m.normal_texture = n
	var r := _ld(base + "rough.jpg")
	if r:
		m.roughness_texture = r
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = rough_k
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC   # chão e paredes nítidos de longe
	m.uv1_scale = Vector3.ONE / scale
	m.uv1_triplanar_sharpness = 4.0
	return m


static var _ldc := {}
static func _ld(path: String) -> Texture2D:
	if not _ldc.has(path):
		_ldc[path] = load(path) if ResourceLoader.exists(path) else null
	return _ldc[path]


## Cor de brinquedo um pouco menos "de desenho" (mais real).
static func real(c: Color) -> Color:
	var h := c.h
	return Color.from_hsv(h, c.s * 0.82, c.v * 0.92, c.a)


static func wood(c: Color) -> StandardMaterial3D:
	# madeira de verdade (clara ou escura conforme a cor pedida)
	var light := c.get_luminance() > 0.42
	var m := pbr("Wood022" if light else "Wood026", Color(1, 1, 1).lerp(real(c) * 1.4, 0.18), 1.1)
	m.roughness = 0.9
	return m


static func paint(c: Color) -> StandardMaterial3D:
	# madeira pintada (base branca tingida com a cor)
	var m := pbr("PaintedWood009C", real(c) * 1.05, 1.3)
	m.roughness = 0.85
	return m


static func fabric(c: Color) -> StandardMaterial3D:
	var m := pbr("Fabric019", real(c), 0.45)
	m.roughness = 1.0
	m.normal_scale = 1.2
	return m


static func fur(c: Color) -> StandardMaterial3D:
	var m := pbr("Carpet016", real(c) * 1.15, 0.35)
	m.roughness = 1.0
	m.normal_scale = 1.5
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.8
	return m


static func plastic(c: Color) -> StandardMaterial3D:
	var m := mat(real(c), 0.32)
	m.metallic_specular = 0.55
	m.clearcoat_enabled = true
	m.clearcoat = 0.35
	m.clearcoat_roughness = 0.25
	m.normal_enabled = true
	m.normal_texture = _ld("res://assets/mat/Fabric001/normal.jpg")
	m.normal_scale = 0.06
	m.uv1_triplanar = true
	return m


static func metal(c: Color, rough := 0.3) -> StandardMaterial3D:
	var m := mat(c, rough + 0.05, 0.9)
	m.roughness_texture = _ld("res://assets/mat/Paper001/rough.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(2, 2, 2)
	return m


## (Antes havia um contorno de desenho animado; agora o visual é realista, então não faz nada.)
static func outlined(m: StandardMaterial3D, _thickness := 0.02) -> StandardMaterial3D:
	return m


static func outline_tree(_root: Node, _thickness := 0.02) -> void:
	pass


# ---------------------------------------------------------------- texturas
static func tex(id: String) -> Texture2D:
	if _tex.is_empty():
		_build_textures()
	return _tex[id]


static func _mk(img: Image, mip := true) -> ImageTexture:
	if mip:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _normal_of(img: Image, strength: float) -> ImageTexture:
	var n := img.duplicate() as Image
	if n.has_mipmaps():
		n.clear_mipmaps()
	n.convert(Image.FORMAT_RGBA8)
	n.bump_map_to_normal_map(strength)
	return _mk(n)


static func _noise_img(w: int, h: int, freq: float, seed_v: int, octaves := 3) -> Image:
	var fn := FastNoiseLite.new()
	fn.seed = seed_v
	fn.frequency = freq
	fn.fractal_octaves = octaves
	fn.noise_type = FastNoiseLite.TYPE_PERLIN
	return fn.get_seamless_image(w, h)


static func _build_textures() -> void:
	# madeira: ruído esticado vira veios
	var g := _noise_img(256, 24, 0.05, 7, 4)
	g.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var wd := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var v := g.get_pixel(x, y).r
			var ring := 0.5 + 0.5 * sin(v * 28.0)
			var b := 0.80 + 0.14 * v + 0.07 * ring
			wd.set_pixel(x, y, Color(b, b * 0.97, b * 0.93))
	_tex["wood"] = _mk(wd)
	_tex["wood_n"] = _normal_of(wd, 2.0)
	# pintura: leve granulado
	var p := _noise_img(128, 128, 0.25, 3, 2)
	var pa := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := 0.93 + 0.07 * p.get_pixel(x, y).r
			pa.set_pixel(x, y, Color(v, v, v))
	_tex["paint"] = _mk(pa)
	_tex["paint_n"] = _normal_of(pa, 1.0)
	# tecido: trama
	var f := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var o := ((x / 4) + (y / 4)) % 2
			var sub := (y % 4) < 2
			var v := 0.86
			if o == 0:
				v = 0.97 if sub else 0.80
			else:
				v = 0.78 if sub else 0.95
			v += randf_range(-0.03, 0.03)
			f.set_pixel(x, y, Color(v, v, v))
	_tex["fabric"] = _mk(f)
	_tex["fabric_n"] = _normal_of(f, 3.0)
	# pelúcia: fiapos
	var fr := _noise_img(128, 128, 0.6, 11, 2)
	var fu := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := 0.82 + 0.18 * fr.get_pixel(x, (y * 3) % 128).r
			fu.set_pixel(x, y, Color(v, v, v))
	_tex["fur"] = _mk(fu)
	_tex["fur_n"] = _normal_of(fu, 2.5)
	# brilho redondo para luzes
	var gl := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			gl.set_pixel(x, y, Color(1, 1, 1, a))
	_tex["glow"] = _mk(gl)
	# sombra de contato (mancha borrada)
	var cs := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var dx := maxf(absf(x - 31.5) - 14.0, 0.0)
			var dy := maxf(absf(y - 31.5) - 14.0, 0.0)
			var a := clampf(1.0 - Vector2(dx, dy).length() / 17.0, 0.0, 1.0)
			cs.set_pixel(x, y, Color(0, 0, 0, a * a))
	_tex["contact"] = _mk(cs)


## Textura desenhada pixel a pixel por uma função (x, y) -> Color.
static func paint_tex(w: int, h: int, fn: Callable, mip := true) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, fn.call(x, y))
	return _mk(img, mip)


static func star_img(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0 := int(cx - r)
	var y0 := int(cy - r)
	for y in range(y0, int(cy + r) + 1):
		for x in range(x0, int(cx + r) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var a := atan2(y - cy, x - cx) + PI / 2.0
			var d := Vector2(x - cx, y - cy).length()
			var k := fmod(a + TAU * 4.0, TAU / 5.0) / (TAU / 5.0)
			var rr := lerpf(r, r * 0.45, absf(k - 0.5) * -2.0 + 1.0)
			if d <= rr:
				img.set_pixel(x, y, col)


## Sprite de brilho (bloom falso, funciona até no modo Leve).
static func glow_sprite(parent: Node3D, c: Color, size: float, pos := Vector3.ZERO) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex("glow")
	s.modulate = c
	s.pixel_size = size / 64.0
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.transparent = true
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position = pos
	parent.add_child(s)
	return s


static func label3d(parent: Node3D, txt: String, col: Color, size := 0.9) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.modulate = col
	l.outline_modulate = Color("#1d1442")
	l.outline_size = 18
	l.font_size = int(160 * size)
	l.pixel_size = 0.004
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font = load("res://assets/fonts/Baloo2.ttf")
	parent.add_child(l)
	return l


# ---------------------------------------------------------------- modelos 3D realistas (Poly Haven, CC0)
## Coloca um modelo de assets/models. A base dele fica em pos (centro, no chão).
## height: altura desejada; fit: caixa máxima (mantém a proporção). Sem os dois = tamanho real x 1.34.
static func model(parent: Node3D, name: String, pos: Vector3, height := 0.0, ry := 0.0, fit := Vector3.ZERO) -> Node3D:
	var s: Node3D = load("res://assets/models/%s/%s_1k.gltf" % [name, name]).instantiate()
	var holder := Node3D.new()
	holder.name = name
	parent.add_child(holder)
	holder.add_child(s)
	var bb := _aabb_local(s, Transform3D.IDENTITY)
	var k := Human.K
	if height > 0.0:
		k = height / maxf(bb.size.y, 0.001)
	if fit != Vector3.ZERO:
		k = minf(fit.x / bb.size.x, minf(fit.y / bb.size.y, fit.z / bb.size.z))
	s.scale = Vector3.ONE * k
	s.position = -Vector3(bb.position.x + bb.size.x / 2.0, bb.position.y, bb.position.z + bb.size.z / 2.0) * k
	holder.position = pos
	holder.rotation.y = ry
	return holder


## Caixa (no mundo) que envolve todas as malhas de um modelo já colocado na cena.
static func model_aabb(n: Node) -> AABB:
	var out := AABB()
	var has := false
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		out = a if not has else out.merge(a)
		has = true
	return out


## Tira a sombra de um modelo (ex.: cúpula de luminária com a luz dentro: senão recorta manchas duras no chão).
static func no_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		no_shadows(c)


static func _aabb_local(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var has := false
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = t * (n as MeshInstance3D).get_aabb()
		has = true
	for c in n.get_children():
		var a := _aabb_local(c, t)
		if a.size != Vector3.ZERO:
			out = a if not has else out.merge(a)
			has = true
	return out
