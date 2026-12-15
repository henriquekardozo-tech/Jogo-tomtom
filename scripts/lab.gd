extends Node3D
## FASE BÔNUS: o Laboratório da Mestra, no porão da casa.
## A mamãe é engenheira e foi ela quem construiu os braços mecânicos. Aqui ela ensina
## três poderes novos (Impulso, Lanterna e Escudo), cada um com uma lição, e no fim
## o herói treina contra o Robô R-0.
##
## O laboratório é uma faixa comprida (eixo X), dividida em salas:
##   A entrada (bancada e Mural das Mestras) → B fosso de espuma (Impulso)
##   → C sala escura (Lanterna) → D canhões de espuma (Escudo) → E arena do Robô R-0.
## Atrás de uma parede de vidro (Z > Z1) corre a passarela por onde a Mestra acompanha tudo.

const LX := -100.0
const FY := 2.5           # altura do piso (o fosso de espuma fica embaixo, em y = 0)
const TOP := 8.7          # teto
const Z0 := -7.0
const Z1 := 7.0           # parede de vidro
const ZW := 9.8           # fundo da passarela
const XA := -20.0         # parede da entrada
const XE := 58.0          # parede do fim
const ENTRY := Vector3(LX - 17.0, FY, 0.0)

const MURAL := [
	["Marie Curie", "Cientista que estudou a radioatividade. Foi a primeira pessoa a ganhar dois prêmios Nobel: um de Física e um de Química."],
	["Katherine Johnson", "Matemática da NASA. Os cálculos dela ajudaram a levar astronautas ao espaço e até a Lua."],
	["Ada Lovelace", "Escreveu o que é considerado o primeiro programa de computador, em 1843, antes de existir qualquer computador."],
	["Bertha Lutz", "Cientista brasileira que estudava sapos e pererecas, e lutou para que as mulheres pudessem votar no Brasil."],
	["Nise da Silveira", "Médica brasileira que trocou tratamentos cruéis por arte, carinho e respeito pelos pacientes."],
	["Marta", "Jogadora brasileira de futebol, eleita seis vezes a melhor do mundo."],
	["E você?", "Todas elas sentiram medo em algum momento e foram em frente. Coragem se aprende, todo dia, um pouquinho."],
]

var main: Node
var mom: Human
var mom_pos := Vector3.ZERO
var mom_yaw := 0.0
var path: Array[Vector3] = []
var walk_cb := Callable()
var walk_speed := 3.0
var mom_watch := true          # olha para o herói quando está parada

var stage := ""                # intro, dash, luz, escudo, robo, fim
var checkpoint := ENTRY
var falls := 0
var hint_t := 0.0
var near_wall_t := 0.0

var box_wall := {}             # parede de caixas de papelão (Impulso quebra)
var wall_boxes: Array = []     # {n, v, w}
var wall_broken := false
var door_c := {}               # porta entre a sala escura e os canhões
var door_d := {}               # porta para a arena
var gate_mesh: MeshInstance3D  # porta de vidro da passarela (só a Mestra passa)
var sensors: Array = []        # {pos, k, done, lens, ring}
var minis: Array = []          # sombrinhas de treino da sala escura
var cannons: Array = []        # {pos, hp, t, head, led}
var balls: Array = []          # {n, v, refl, src, life, from_robot}
var cannon_turn := 0
var zone_lights := {}          # "A".."E" -> Array[OmniLight3D]
var zone_panels := {}          # "A".."E" -> Array[StandardMaterial3D]
var robot := {}
var mural_i := 0
var mural_ret := ""
var done := false

var foam_mats: Array[StandardMaterial3D] = []
var metal_m: StandardMaterial3D
var dark_metal: StandardMaterial3D
var plate_m: StandardMaterial3D


func build(m: Node) -> void:
	main = m
	position = Vector3.ZERO
	_materials()
	_shell()
	_pit()
	_rooms()
	_decor()
	_robot()
	_mom()


func X(x: float) -> float:
	return LX + x


# ---------------------------------------------------------------- materiais e ajudantes
func _materials() -> void:
	metal_m = U.pbr("Metal009", Color(0.92, 0.94, 0.97), 1.2)
	metal_m.metallic = 0.9
	metal_m.roughness = 0.42
	dark_metal = U.pbr("Metal009", Color(0.36, 0.38, 0.42), 1.2)
	dark_metal.metallic = 0.6      # metal pintado: com 0.85 ficava preto no site (sem reflexo de verdade)
	dark_metal.roughness = 0.5
	plate_m = U.pbr("DiamondPlate003", Color(0.85, 0.87, 0.9), 1.4, 1.0, true)
	plate_m.metallic = 0.8
	for c in [Color("#3f6fb8"), Color("#d9b03a"), Color("#c4503f"), Color("#dcd8cc")]:
		var f := U.mat(c, 1.0)
		f.normal_enabled = true
		f.normal_texture = load("res://assets/mat/Foam002/normal.jpg")
		f.normal_scale = 0.6
		f.uv1_triplanar = true
		f.uv1_scale = Vector3.ONE * 1.5
		foam_mats.append(f)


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


func _solid(x0: float, x1: float, z0: float, z1: float, bot: float, top: float, opts := {}) -> Dictionary:
	return G.room.solid(X(x0), X(x1), z0, z1, bot, top, opts)


## Caixa visual e sólida (coordenadas do laboratório).
func _block(x0: float, x1: float, z0: float, z1: float, bot: float, top: float, m: Material, opts := {}) -> Dictionary:
	var c := _solid(x0, x1, z0, z1, bot, top, opts)
	c["mesh"] = _box(Vector3(X((x0 + x1) / 2.0), (bot + top) / 2.0, (z0 + z1) / 2.0), Vector3(x1 - x0, top - bot, z1 - z0), m)
	return c


func _open(c: Dictionary) -> void:
	c["off"] = true
	((c.body as StaticBody3D).get_child(0) as CollisionShape3D).disabled = true


func _label(txt: String, pos: Vector3, size: int, col: Color, ry := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = load("res://assets/fonts/Baloo2.ttf")
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.y = ry
	l.shaded = false
	add_child(l)
	return l


# ---------------------------------------------------------------- paredes, chão e teto
func _shell() -> void:
	var floor_m := U.pbr("Concrete020", Color(0.86, 0.86, 0.88), 3.0, 1.0, true)
	floor_m.clearcoat_enabled = true
	floor_m.clearcoat = 0.25
	floor_m.clearcoat_roughness = 0.4
	var wall_m := U.pbr("Concrete034", Color(0.93, 0.93, 0.92), 4.0, 1.0, true)
	var ceil_m := U.pbr("Concrete034", Color(0.75, 0.76, 0.78), 4.0, 1.0, true)
	# piso: entrada, plataformas do fosso e o resto das salas (o fosso fica entre -8 e 6.5)
	_block(XA, -8.0, Z0, ZW, 0.0, FY, floor_m)
	_block(6.5, XE, Z0, Z1, 0.0, FY, floor_m)
	_block(-8.0, 6.5, Z1, ZW, 0.0, FY, floor_m)             # passarela sobre o fosso
	_block(6.5, XE, Z1, ZW, 0.0, FY, floor_m)
	# teto
	_box(Vector3(X((XA + XE) / 2.0), TOP + 0.2, (Z0 + ZW) / 2.0), Vector3(XE - XA + 0.8, 0.4, ZW - Z0 + 0.8), ceil_m, false)
	_solid(XA - 0.4, XE + 0.4, Z0 - 0.4, ZW + 0.4, TOP, TOP + 0.4, {"off": true, "noclimb": true, "name": "teto"})     # a câmera não passa do teto
	# paredes de fora
	_block(XA - 0.4, XA, Z0, ZW, FY, TOP, wall_m)
	_block(XE, XE + 0.4, Z0, ZW, FY, TOP, wall_m)
	_block(XA, XE, Z0 - 0.4, Z0, 0.0, TOP, wall_m)
	_block(XA, XE, ZW, ZW + 0.4, FY, TOP, wall_m)
	# rodapé de metal escuro
	_box(Vector3(X((XA + XE) / 2.0), FY + 0.12, Z0 + 0.03), Vector3(XE - XA, 0.24, 0.06), dark_metal, false)
	# parede de vidro da passarela (a partir do fosso) e a porta de vidro no começo
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.88, 0.95, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_solid(-8.0, XE, Z1, Z1 + 0.12, FY, TOP)
	_box(Vector3(X((-8.0 + XE) / 2.0), (FY + TOP) / 2.0, Z1 + 0.06), Vector3(XE + 8.0, TOP - FY, 0.04), glass, false)
	for x in range(-8, int(XE) + 1, 6):
		_box(Vector3(X(float(x)), (FY + TOP) / 2.0, Z1 + 0.06), Vector3(0.12, TOP - FY, 0.16), dark_metal)
	_solid(-8.2, -7.8, Z1, ZW, FY, TOP)
	gate_mesh = _box(Vector3(X(-8.0), (FY + TOP) / 2.0, (Z1 + ZW) / 2.0), Vector3(0.05, TOP - FY, ZW - Z1), glass, false)
	_box(Vector3(X(-8.0), TOP - 0.3, (Z1 + ZW) / 2.0), Vector3(0.2, 0.6, ZW - Z1), dark_metal)


## Fosso de espuma (cubos coloridos, como nos centros de treino de ginástica).
func _pit() -> void:
	var pit_m := U.pbr("Concrete034", Color(0.5, 0.52, 0.56), 3.0, 1.0, true)
	_solid(-8.0, 6.5, Z0, Z1, -0.5, 0.0, {"noclimb": true})
	_box(Vector3(X(-0.75), -0.25, 0.0), Vector3(14.5, 0.5, Z1 - Z0), pit_m, false)
	var cube := BoxMesh.new()
	cube.size = Vector3(0.75, 0.75, 0.75)
	var mms: Array[MultiMesh] = []
	for f in foam_mats:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cube
		mms.append(mm)
	var lists: Array = [[], [], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var x := -7.6
	while x < 6.2:
		var z := Z0 + 0.4
		while z < Z1 - 0.3:
			for layer in 2:
				var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0, TAU), rng.randf_range(-0.25, 0.25))), Vector3(X(x + rng.randf_range(-0.15, 0.15)), 0.35 + layer * 0.55 + rng.randf_range(-0.1, 0.1), z + rng.randf_range(-0.15, 0.15)))
				lists[rng.randi() % 4].append(t)
			z += 0.72
		x += 0.72
	for i in 4:
		mms[i].instance_count = lists[i].size()
		for j in lists[i].size():
			mms[i].set_instance_transform(j, lists[i][j])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mms[i]
		mi.material_override = foam_mats[i]
		add_child(mi)
	# paredes do fosso não deixam escalar (tem que usar o Impulso)
	for c in G.boxes:
		if c.has("mesh") and absf(c.top - FY) < 0.01 and c.bot == 0.0:
			c["noclimb"] = true
	# plataforma do meio (metal com chapa xadrez) e a pilastra que segura
	var p1 := _block(-2.5, 0.5, -2.4, 2.4, FY - 0.3, FY, plate_m, {"noclimb": true})
	p1.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_box(Vector3(X(-1.0), (FY - 0.3) / 2.0, 0.0), Vector3(0.6, FY - 0.3, 0.6), dark_metal)
	# faixas amarelas de cuidado na beirada
	var warn := U.mat(Color("#e8b62c"), 0.6)
	_box(Vector3(X(-8.15), FY + 0.005, 0.0), Vector3(0.3, 0.02, Z1 - Z0), warn, false)
	_box(Vector3(X(6.65), FY + 0.005, 0.0), Vector3(0.3, 0.02, Z1 - Z0), warn, false)


func _rooms() -> void:
	var wall_m := U.pbr("Concrete034", Color(0.88, 0.88, 0.87), 4.0, 1.0, true)
	# parede de caixas de papelão (B → C)
	var bx := 10.8
	box_wall = _solid(bx - 0.5, bx + 0.5, Z0, Z1, FY, TOP)
	var nz := 4
	var ny := 3
	var bw := (Z1 - Z0) / nz
	var bh := (TOP - FY) / ny
	for iy in ny:
		for iz in nz:
			var h := Node3D.new()
			add_child(h)
			h.position = Vector3(X(bx), FY + iy * bh, Z0 + bw * (iz + 0.5))
			U.model(h, "cardboard_box_01", Vector3.ZERO, 0.0, ((iz + iy) % 2) * 0.06, Vector3(1.0, bh * 0.98, bw * 0.98))
			wall_boxes.append({"n": h, "v": Vector3.ZERO, "w": Vector3.ZERO})
	# parede C → D com porta
	_block(26.0, 26.6, Z0, -2.2, FY, TOP, wall_m)
	_block(26.0, 26.6, 2.2, Z1, FY, TOP, wall_m)
	_block(26.0, 26.6, -2.2, 2.2, FY + 4.4, TOP, wall_m)
	door_c = _block(26.1, 26.5, -2.2, 2.2, FY, FY + 4.4, dark_metal)
	# parede D → E com porta
	_block(40.0, 40.6, Z0, -2.2, FY, TOP, wall_m)
	_block(40.0, 40.6, 2.2, Z1, FY, TOP, wall_m)
	_block(40.0, 40.6, -2.2, 2.2, FY + 4.4, TOP, wall_m)
	door_d = _block(40.1, 40.5, -2.2, 2.2, FY, FY + 4.4, dark_metal)
	for d in [door_c, door_d]:
		var stripe := U.mat(Color("#e8b62c"), 0.6)
		var dm: MeshInstance3D = d.mesh
		var s := U.add(dm, BoxMesh.new(), stripe, Vector3(-0.22, -1.0, 0))
		(s.mesh as BoxMesh).size = Vector3(0.02, 0.3, 4.3)
	# sensores de luz da sala escura
	for sp in [[Vector3(X(15.0), FY + 2.3, Z0 + 0.12), 0.0], [Vector3(X(18.9), FY + 2.1, -0.4), -PI / 2], [Vector3(X(24.0), FY + 2.0, Z0 + 0.12), 0.0]]:
		var n := Node3D.new()
		add_child(n)
		n.position = sp[0]
		n.rotation.y = sp[1]
		U.add(n, U.cyl(0.55, 0.55, 0.12, 32), dark_metal).rotation.x = PI / 2
		var lens_m := U.glow(Color("#2a3140"), 0.2)
		lens_m.roughness = 0.08
		var lens := U.add(n, U.sph(0.36, 24, 12), lens_m, Vector3(0, 0, 0.06))
		lens.scale.z = 0.4
		var ring_m := U.glow(Color("#ff4b3a"), 1.5)
		var ring := U.add(n, U.torus(0.48, 0.035), ring_m, Vector3(0, 0, 0.08))
		ring.rotation.x = PI / 2
		sensors.append({"pos": sp[0], "k": 0.0, "done": false, "lens": lens_m, "ring": ring_m})
	# coluna no meio da sala escura (segura o sensor do meio)
	_block(19.0, 20.0, -0.9, 0.1, FY, TOP, wall_m)
	# canhões de espuma na parede do fundo da sala D
	for z in [-3.6, 3.6]:
		var c := Node3D.new()
		add_child(c)
		c.position = Vector3(X(39.2), FY + 2.4, z)
		U.add(c, U.rbox(0.8, 1.2, 1.2), dark_metal, Vector3(0.3, 0, 0))
		var head := Node3D.new()
		c.add_child(head)
		var barrel := U.add(head, U.cyl(0.26, 0.3, 1.3, 20), metal_m, Vector3(-0.55, 0, 0))
		barrel.rotation.z = PI / 2
		U.add(head, U.torus(0.27, 0.05), U.mat(Color("#d4463b"), 0.5), Vector3(-1.2, 0, 0)).rotation.z = PI / 2
		var led := U.glow(Color("#ff4b3a"), 2.0)
		U.add(c, U.sph(0.08, 10, 8), led, Vector3(-0.15, 0.5, 0.4))
		cannons.append({"pos": c.position + Vector3(-1.3, 0, 0), "hp": 2, "t": 0.0, "head": head, "led": led, "node": c})


# ---------------------------------------------------------------- luzes e decoração
func _zone_light(zone: String, x: float, z: float, energy := 2.4, shadow := false) -> void:
	var l := OmniLight3D.new()
	l.position = Vector3(X(x), TOP - 0.9, z)
	l.light_color = Color("#f4f1ea")
	l.light_energy = energy
	l.omni_range = 15.0
	l.omni_attenuation = 1.1
	l.shadow_enabled = shadow
	add_child(l)
	if not zone_lights.has(zone):
		zone_lights[zone] = []
		zone_panels[zone] = []
	zone_lights[zone].append(l)
	var pm := U.glow(Color("#fffaf0"), 3.0)
	zone_panels[zone].append(pm)
	U.add(self, U.rbox(3.6, 0.1, 0.7), pm, Vector3(X(x), TOP - 0.06, z), false)
	_box(Vector3(X(x), TOP - 0.02, z), Vector3(3.8, 0.06, 0.9), dark_metal, false)


func set_zone(zone: String, on: bool) -> void:
	for l in zone_lights.get(zone, []):
		(l as OmniLight3D).visible = on
	for pm in zone_panels.get(zone, []):
		(pm as StandardMaterial3D).emission_energy_multiplier = 3.0 if on else 0.0
		(pm as StandardMaterial3D).albedo_color = Color("#fffaf0") if on else Color("#30333a")


func _decor() -> void:
	_zone_light("A", -14.0, 0.0, 2.6, true)
	_zone_light("A", -14.0, 8.4, 1.4)
	_zone_light("B", -5.0, -1.0, 2.6, true)
	_zone_light("B", 3.0, -1.0, 2.4)
	_zone_light("C", 15.0, -2.0, 2.4, true)
	_zone_light("C", 22.0, 2.0, 2.2)
	_zone_light("D", 30.0, 0.0, 2.4, true)
	_zone_light("D", 36.0, 0.0, 2.2)
	_zone_light("E", 45.0, 0.0, 2.8, true)
	_zone_light("E", 53.0, 0.0, 2.6)
	_zone_light("W", 16.0, 8.4, 1.2)
	_zone_light("W", 40.0, 8.4, 1.2)
	set_zone("C", false)
	# luz de emergência vermelha na sala escura (só um fiapo de luz)
	var em := OmniLight3D.new()
	em.position = Vector3(X(25.4), FY + 4.0, Z1 - 0.6)
	em.light_color = Color("#ff4b3a")
	em.light_energy = 0.6
	em.omni_range = 7.0
	add_child(em)
	# bancada da Mestra com monitores e ferramentas
	var wood := U.pbr("Wood026", Color(0.95, 0.92, 0.88), 1.2)
	var bench := Vector3(X(-15.0), FY, Z0 + 1.0)
	_block(-17.6, -12.4, Z0 + 0.1, Z0 + 1.9, FY, FY + 1.5, dark_metal)
	U.add(self, U.rbox(5.4, 0.12, 2.0), wood, bench + Vector3(0, 1.56, 0))
	for i in 3:
		var scr := Node3D.new()
		add_child(scr)
		scr.position = bench + Vector3(-1.6 + i * 1.6, 2.5, -0.55)
		scr.rotation.y = (1 - i) * 0.25
		U.add(scr, U.rbox(1.3, 0.85, 0.08), dark_metal)
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = _blueprint_tex(i)
		sm.emission_enabled = true
		sm.emission_texture = sm.albedo_texture
		sm.emission_energy_multiplier = 1.4
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.18, 0.74)
		q.mesh = qm
		q.material_override = sm
		q.position.z = 0.045
		scr.add_child(q)
		U.add(scr, U.cyl(0.04, 0.04, 0.5, 8), dark_metal, Vector3(0, -0.6, -0.05))
	# um braço mecânico de reserva num suporte (o protótipo!)
	var proto: Node3D = load("res://scripts/mech_arm.gd").new()
	add_child(proto)
	proto.position = Vector3(X(-12.0), FY + 1.6, Z0 + 1.2)
	proto.rotation.y = -0.6
	proto.scale = Vector3.ONE * 1.19
	proto.setup(1, 0, "fight", Color("#b8962e"))
	proto.set_meta("proto", true)
	robot["proto"] = proto
	# prateleira com peças
	_block(-19.9, -19.0, -6.6, -2.6, FY, FY + 4.6, dark_metal)
	for i in 4:
		U.add(self, U.rbox(0.9, 0.06, 4.0), metal_m, Vector3(X(-19.45), FY + 0.9 + i * 1.1, -4.6))
		for j in 3:
			var part := U.add(self, U.cyl(0.18, 0.18, 0.3, 14), metal_m if (i + j) % 2 == 0 else dark_metal, Vector3(X(-19.45), FY + 1.1 + i * 1.1, -5.9 + j * 1.2))
			part.rotation.x = PI / 2 * ((i + j) % 2)
	# Mural das Mestras (parede da entrada)
	_label("MURAL DAS MESTRAS", Vector3(X(XA + 0.08), FY + 4.9, 3.2), 96, Color("#3a3f4a"), PI / 2)
	var paper := U.pbr("Paper001", Color(0.98, 0.96, 0.9), 0.6)
	for i in 6:
		var zz := 0.6 + (i % 3) * 1.9
		var yy := FY + 3.6 - (i / 3) * 1.6
		var fr := U.add(self, U.rbox(0.08, 1.3, 1.6), U.pbr("Wood026", Color(0.6, 0.45, 0.32), 0.8), Vector3(X(XA + 0.06), yy, zz))
		fr.rotation.y = 0.0
		U.add(self, BoxMesh.new(), paper, Vector3(X(XA + 0.11), yy, zz)).scale = Vector3(0.02, 1.1, 1.4)
		_label(MURAL[i][0], Vector3(X(XA + 0.13), yy - 0.3, zz), 40, Color("#22252b"), PI / 2)
		var star := U.add(self, U.cyl(0.14, 0.14, 0.02, 5), U.glow(Color("#e8b62c"), 0.6), Vector3(X(XA + 0.13), yy + 0.25, zz))
		star.rotation.z = PI / 2
	# placas
	_label("IMPULSO", Vector3(X(-7.9), FY + 4.6, Z0 + 0.1), 120, Color("#2f6fd0"))
	_label("LANTERNA", Vector3(X(11.6), FY + 5.2, Z0 + 0.1), 120, Color("#c79a1c"))
	_label("ESCUDO", Vector3(X(26.8), FY + 5.4, Z0 + 0.1), 120, Color("#2a9fc9"))
	_label("ROBÔ R-0", Vector3(X(40.8), FY + 5.4, Z0 + 0.1), 120, Color("#d4463b"))
	# escada por onde a gente desceu
	for i in 6:
		_box(Vector3(X(XA + 1.6 + i * 0.0), FY + 0.3 + i * 0.6, ZW - 0.9 - i * 0.0), Vector3(2.6, 0.12, 1.4), dark_metal)
	# canos no teto
	for z in [Z0 + 0.6, Z0 + 1.0]:
		var pipe := U.add(self, U.cyl(0.12, 0.12, XE - XA, 12), metal_m, Vector3(X((XA + XE) / 2.0), TOP - 0.4, z))
		pipe.rotation.z = PI / 2


func _blueprint_tex(seed_i: int) -> ImageTexture:
	var w := 256
	var h := 160
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#0d2a4a"))
	for x in range(0, w, 16):
		for y in h:
			img.set_pixel(x, y, Color("#1d4670"))
	for y in range(0, h, 16):
		for x in w:
			img.set_pixel(x, y, Color("#1d4670"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i * 31 + 5
	# um "braço" desenhado: uma curva de círculos
	var cx := 40.0
	var cy := 120.0
	for i in 14:
		var t := i / 13.0
		var px := cx + t * 170.0
		var py := cy - sin(t * 2.6 + seed_i) * 70.0
		var r := 11.0 - t * 5.0
		for a in 48:
			var ang := a / 48.0 * TAU
			var qx := int(px + cos(ang) * r)
			var qy := int(py + sin(ang) * r)
			if qx >= 0 and qy >= 0 and qx < w and qy < h:
				img.set_pixel(qx, qy, Color("#9fe3ff"))
	for i in 5:
		var y0 := rng.randi_range(10, 40)
		var x0 := rng.randi_range(150, 230)
		for x in range(x0, mini(x0 + 22, w)):
			img.set_pixel(x, y0, Color("#d8f3ff"))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- Robô R-0 (de treino)
func _robot() -> void:
	var n := Node3D.new()
	add_child(n)
	var body := Node3D.new()
	n.add_child(body)
	var shell := U.pbr("Metal009", Color(0.9, 0.9, 0.88), 1.0)
	shell.metallic = 0.75
	shell.roughness = 0.38
	var pad := U.pbr("Foam002", Color("#d4463b"), 0.4)
	pad.roughness = 1.0
	# base com rodas
	U.add(body, U.cyl(0.95, 1.1, 0.5, 28), dark_metal, Vector3(0, 0.35, 0))
	for s in [-1, 1]:
		var wheel := U.add(body, U.cyl(0.38, 0.38, 0.25, 20), U.mat(Color("#1d1f23"), 0.8), Vector3(s * 0.95, 0.38, 0))
		wheel.rotation.z = PI / 2
	# tronco e "barriga" de espuma
	U.add(body, U.rbox(1.7, 1.6, 1.2), shell, Vector3(0, 1.45, 0))
	U.add(body, U.rbox(1.2, 0.9, 0.2), pad, Vector3(0, 1.35, 0.6))
	# cabeça com o olho-sensor
	var head := Node3D.new()
	head.position = Vector3(0, 2.6, 0)
	body.add_child(head)
	U.add(head, U.rbox(1.15, 0.75, 0.95), shell)
	var eye_m := U.glow(Color("#3ee6e0"), 3.0)
	var eye := U.add(head, U.sph(0.26, 24, 14), eye_m, Vector3(0, 0, 0.42))
	eye.scale.z = 0.5
	U.add(head, U.torus(0.3, 0.05), dark_metal, Vector3(0, 0, 0.46)).rotation.x = PI / 2
	var ant := U.add(head, U.cyl(0.02, 0.02, 0.5, 6), dark_metal, Vector3(0.35, 0.6, 0))
	ant.rotation.z = -0.2
	var tip_m := U.glow(Color("#ff4b3a"), 2.0)
	U.add(head, U.sph(0.06, 10, 8), tip_m, Vector3(0.4, 0.85, 0))
	# braços com luvas de espuma
	var arms: Array[Node3D] = []
	for s in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(s * 1.05, 1.95, 0)
		body.add_child(sh)
		U.add(sh, U.sph(0.24, 16, 12), dark_metal)
		var up := U.add(sh, U.cyl(0.13, 0.13, 0.8, 12), shell, Vector3(0, -0.4, 0.15))
		up.rotation.x = 0.4
		var glove := U.add(sh, U.sph(0.32, 18, 12), pad, Vector3(0, -0.75, 0.45))
		glove.scale = Vector3(1.0, 0.9, 1.15)
		arms.append(sh)
	# bolha escura do "modo sombra"
	var bub := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 2.0
	bm.height = 4.0
	bub.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.12, 0.05, 0.25, 0.45)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.emission_enabled = true
	bmat.emission = Color("#3a1670")
	bmat.emission_energy_multiplier = 0.6
	bmat.rim_enabled = true
	bmat.rim = 1.0
	bmat.roughness = 0.45     # rim só na borda
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bub.material_override = bmat
	bub.position.y = 1.6
	bub.visible = false
	bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(bub)
	var stars := Node3D.new()
	stars.position.y = 3.4
	n.add_child(stars)
	for i in 4:
		var st := U.add(stars, U.sph(0.09, 8, 6), U.glow(Color("#ffe35a"), 3.0), Vector3(cos(i * TAU / 4) * 0.6, 0, sin(i * TAU / 4) * 0.6), false)
		st.name = "s%d" % i
	stars.visible = false
	n.position = Vector3(X(52.0), FY, 0.0)
	n.rotation.y = -PI / 2
	robot = {"n": n, "body": body, "head": head, "eye": eye_m, "arms": arms, "bub": bub, "stars": stars,
		"pos": n.position, "yaw": -PI / 2, "hp": 8, "max": 8, "state": "off", "t": 0.0, "stun": 0.0,
		"dir": Vector3.ZERO, "shots": 0, "lit": 0.0, "cycle": 0, "hit_cd": 0.0, "proto": robot.get("proto")}


# ---------------------------------------------------------------- a Mestra
func _mom() -> void:
	mom = Human.new()
	add_child(mom)
	mom.setup("mom")
	mom.set_look(G.skin_index(G.hero.skin), "ponytail01", G.hero.hair, "1")
	mom.mestra_gear()
	mom_pos = Vector3(X(-14.5), FY, 2.6)
	mom.position = mom_pos
	mom.play("Idle_FoldArms")


func _walk(pts: Array, spd: float, cb := Callable()) -> void:
	path.clear()
	for p in pts:
		path.append(p)
	walk_speed = spd
	walk_cb = cb
	mom.play("Walk", 0.3)


func _mom_spot(x: float) -> Vector3:
	return Vector3(X(x), FY, 8.4)


func _go_mom(x: float) -> void:
	var to := _mom_spot(x)
	var pts: Array = []
	if mom_pos.z < Z1:
		pts.append(Vector3(X(-9.5), FY, mom_pos.z))
		pts.append(Vector3(X(-9.5), FY, 8.4))
	pts.append(to)
	_walk(pts, 3.4, func(): mom.play("Idle_FoldArms", 0.4))


# ---------------------------------------------------------------- história
func enter() -> void:
	G.phase = "cutscene"
	main.player.global_position = ENTRY
	main.player.velocity = Vector3.ZERO
	main.player.reset_moves()
	main.player.yaw = PI / 2
	main.player.body.rotation.y = PI / 2
	main.cam_yaw = -PI / 2 + 0.5
	main.cam_pitch = 0.3
	main.cam_focus = null
	main.cam_box = Rect2(X(XA + 0.5), Z0 + 0.5, XE - XA - 1.0, Z1 - Z0 - 1.0)
	main.cam_center = Vector3(X(-12.0), 0, 0)
	main.snap_camera()
	main.set_mood("lab")
	main.ui.set_obj("")
	main.marker_pts = []
	G.hearts = G.max_hearts
	main.hud()
	Sfx.music("calm")
	main.ui.banner("FASE BÔNUS", "O Laboratório da Mestra", 3.2)
	stage = "intro"
	var bem := "Bem-vindo" if G.hero.gender == "Menino" else "Bem-vinda"
	var M := "Mestra"
	main.after(1.2, func():
		mom.play("Idle_Talking", 0.3)
		main.say(M, "%s ao meu laboratório, %s." % [bem, G.hero.name], 3.0)
		main.say(M, "Aqui eu invento, testo, erro e tento de novo. Errar faz parte de inventar.", 4.0)
		main.say("{n}", "Uau... foi aqui que você fez os meus braços?", 2.8)
		main.say(M, "Foi. E hoje você vai aprender três poderes novos. Cada um vem com uma lição.", 4.0)
		main.say(M, "Ali na parede está o Mural das Mestras: mulheres que me inspiram. Dá uma olhada quando quiser.", 4.4)
		main.say(M, "Primeiro poder: o IMPULSO. Os braços empurram você para a frente, bem rápido.", 4.0, func():
			main.learn_power("dash")
			main.power_modal("Novo poder!", "Impulso", "Aperte Poder (Q, gatilho direito ou o botão Poder) para dar um impulso para a frente. Funciona no chão e no ar! Use para atravessar o fosso de espuma e para derrubar a parede de caixas.", "Entendi!", func():
				G.phase = "bonus"
				stage = "dash"
				checkpoint = Vector3(X(-9.6), FY, 0.0)
				main.ui.set_obj("Atravesse o fosso com o Impulso e derrube a parede de caixas")
				main.marker_pts = [Vector3(X(10.8), FY + 6.4, 0)]
				_go_mom(-4.0))))


func can_mural() -> bool:
	return stage != "" and G.phase in ["bonus"]


func read_mural() -> void:
	mural_i = 0
	mural_ret = G.phase
	_mural_card()


func _mural_card() -> void:
	var it: Array = MURAL[mural_i]
	var last := mural_i == MURAL.size() - 1
	main.power_modal("Mural das Mestras", it[0], it[1], "Fechar" if last else "Próxima", func():
		if last:
			G.phase = mural_ret
			main.once_xp("mural", 15)
		else:
			mural_i += 1
			_mural_card())


func on_power(p: String) -> void:
	pass


## O Impulso empurra o herói: derruba a parede de caixas.
func dash_tick(pos: Vector3, dir: Vector3) -> void:
	if wall_broken or stage != "dash":
		return
	if pos.x > X(8.6) and pos.x < X(10.6) and dir.x > 0.5:
		_break_wall(dir)


func _break_wall(dir: Vector3) -> void:
	wall_broken = true
	_open(box_wall)
	Sfx.play("smash")
	main.shake = 0.35
	for b in wall_boxes:
		# voam para os lados, deixando o caminho do meio livre
		var side := signf((b.n as Node3D).position.z)
		b.v = Vector3(randf_range(2.5, 6.0), randf_range(2.0, 6.0), side * randf_range(3.0, 6.0))
		b.w = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	main.add_xp(20)
	main.clear_talk()
	main.say("Mestra", "Isso! Força com direção: é isso que faz a diferença.", 3.0)
	main.say("Mestra", "Segundo poder: a LANTERNA. A luz não serve só para enxergar: ela mostra que o escuro não esconde nada de mais.", 5.0, func():
		main.learn_power("luz")
		var how := "o botão Trocar" if G.touch else "Tab (ou R)"
		main.power_modal("Novo poder!", "Lanterna", "Escolha a Lanterna com %s e aperte Poder: um dos braços acende uma luz forte para a frente. Aponte para os 3 sensores da sala escura. As sombrinhas de treino congelam e somem na luz." % how, "Vamos lá!", func():
			G.phase = "bonus"
			stage = "luz"
			checkpoint = Vector3(X(12.5), FY, 0.0)
			_sensor_obj()
			main.marker_pts = []
			for s in sensors:
				main.marker_pts.append(s.pos + Vector3(0, 1.1, 0))
			_spawn_minis()
			_go_mom(14.0)))


func _sensor_obj() -> void:
	var n := 0
	for s in sensors:
		if s.done:
			n += 1
	main.ui.set_obj("Ilumine os sensores de luz com a Lanterna (%d de 3)" % n)


func _spawn_minis() -> void:
	var Sombra := load("res://scripts/sombra.gd")
	for p in [Vector3(X(17.0), FY + 1.4, 3.5), Vector3(X(22.5), FY + 1.6, -4.0), Vector3(X(24.0), FY + 1.3, 4.0)]:
		var s: Node3D = Sombra.new()
		add_child(s)
		s.setup(0.45, false)
		s.position = p
		minis.append({"n": s, "home": p, "lit": 0.0, "alive": true, "t": randf() * 5.0})


func _luz_done() -> void:
	stage = "luz_ok"
	set_zone("C", true)
	_open(door_c)
	Sfx.play("win")
	main.marker_pts = []
	for m in minis:
		if m.alive:
			m.alive = false
			m.n.visible = false
	main.add_xp(25)
	main.clear_talk()
	main.say("Mestra", "Olhar de frente para o que dá medo: essa é a primeira coragem.", 3.6)
	main.say("Mestra", "Terceiro poder: o ESCUDO. Às vezes ser forte é se proteger, e proteger quem a gente ama.", 4.6, func():
		main.learn_power("escudo")
		main.power_modal("Novo poder!", "Escudo", "Escolha o Escudo e aperte Poder: uma bolha protege você por alguns segundos. Se uma bolinha de espuma bater no escudo, ela VOLTA! Devolva as bolinhas para desligar os 2 canhões.", "Pode mandar!", func():
			G.phase = "bonus"
			stage = "escudo"
			checkpoint = Vector3(X(28.0), FY, 0.0)
			main.ui.set_obj("Devolva as bolinhas com o Escudo e desligue os 2 canhões")
			main.marker_pts = []
			for c in cannons:
				main.marker_pts.append(c.pos + Vector3(0, 1.2, 0))
			_go_mom(30.0)))


func _escudo_done() -> void:
	stage = "escudo_ok"
	_open(door_d)
	Sfx.play("win")
	main.marker_pts = []
	for b in balls:
		b.n.queue_free()
	balls.clear()
	main.add_xp(25)
	main.clear_talk()
	main.say("Mestra", "Perfeito. Defender também é agir.", 2.8)
	main.say("Mestra", "Último teste: o Robô R-0. Fui eu que construí. Ele não machuca, mas é bem teimoso.", 4.2)
	main.say("Mestra", "Lembre das três lições: desvie com o Impulso, devolva com o Escudo e ilumine o olho escuro com a Lanterna.", 5.0)
	main.say("Mestra", "Quando ele ficar tonto, ataque com os braços!", 3.0, func():
		G.phase = "bonus"
		stage = "robo"
		checkpoint = Vector3(X(43.0), FY, 0.0)
		main.ui.set_obj("Treino final: vença o Robô R-0")
		main.ui.banner("TREINO FINAL", "Robô R-0", 2.6)
		main.ui.boss_box.visible = true
		main.ui.set_boss(1.0)
		(main.ui.boss_box.get_child(0) as Label).text = "ROBÔ R-0"
		robot.state = "idle"
		robot.t = 0.0
		Sfx.music("boss")
		main.cam_center = Vector3(X(49.0), 0, 0)
		_go_mom(44.0))


func _robot_done() -> void:
	stage = "fim"
	robot.state = "off"
	robot.stun = 0.0
	main.ui.boss_box.visible = false
	(main.ui.boss_box.get_child(0) as Label).text = "A SOMBRA"
	G.phase = "cutscene"
	Sfx.play("win")
	Sfx.music("happy")
	main.flash(Color.WHITE, 0.5)
	main.add_xp(60)
	var rp: Vector3 = robot.pos
	for i in 14:
		main.spawn_coin(rp.x + randf_range(-1.5, 1.5), FY, rp.z + randf_range(-1.5, 1.5), true)
	main.ui.set_obj("")
	main.marker_pts = []
	for b in balls:
		b.n.queue_free()
	balls.clear()
	# a Mestra desce da passarela e vem conversar
	path.clear()
	mom_pos = Vector3(main.player.global_position.x - 2.2, FY, clampf(main.player.global_position.z + 0.6, Z0 + 1.0, Z1 - 1.0))
	main.ui.flash(Color.BLACK, 0.6)
	mom_watch = true
	mom.play("Idle_Talking", 0.3)
	var M := "Mestra"
	main.say("Robô R-0", "Treino... concluído. Bzzz.", 2.4)
	main.say(M, "Treino concluído. Estou muito orgulhosa de você.", 3.0)
	main.say("{n}", "Mãe, quando eu crescer, quero ser igual a você!", 3.0)
	main.say(M, "Você não precisa ser igual a ninguém. Seja você: com coragem, com cabeça e com bondade.", 4.6)
	main.say(M, "E quando sentir medo, lembre: respira, pensa e age. Eu sempre vou estar no rádio.", 4.4)
	main.say(M, "Ah... e tem mais uma missão. A luz lá do alto da torre do prédio apagou. Vem comigo para o terraço?", 4.6)
	main.say("{n}", "Lá no alto?! ...Vou. Se você for junto, eu vou.", 3.2, func():
		mom.play("Idle_FoldArms", 0.4)
		done = true
		main.ui.flash(Color.BLACK, 0.8)
		main.after(0.5, main.start_torre))


## Caiu sem corações: a Mestra dá uma pausa e recomeça daquele ponto.
func on_down() -> void:
	G.hearts = G.max_hearts
	main.hud()
	main.player.reset_moves()
	main.player.global_position = checkpoint
	main.player.invuln = 2.0
	main.ui.flash(Color.BLACK, 0.5)
	main.clear_talk()
	main.say("Mestra", "Pausa. Respira fundo. Errar faz parte de aprender. Vamos de novo!", 3.4)
	for b in balls:
		b.n.queue_free()
	balls.clear()
	if stage == "robo":
		robot.state = "idle"
		robot.t = 0.0
		robot.stun = 0.0


# ---------------------------------------------------------------- combate
func targets() -> Array:
	var t: Array = []
	if stage == "robo" and robot.state != "off":
		t.append({"kind": "lab", "what": "robo", "pos": robot.pos, "r": 1.1, "y": FY + 1.6})
	for m in minis:
		if m.alive:
			t.append({"kind": "lab", "what": "mini", "pos": m.n.global_position, "r": 0.5, "y": m.n.global_position.y, "m": m})
	return t


func hit(t: Dictionary, dmg: int, _thrown: bool) -> void:
	match t.what:
		"mini":
			_kill_mini(t.m)
		"robo":
			if robot.stun > 0.0:
				robot.hp -= dmg
				robot.hit_cd = 0.25
				Sfx.play("hit")
				main.shake = 0.2
				main.burst(robot.pos + Vector3(0, 2.0, 0), Color("#ffd23f"), 10, 4.0)
				main.ui.set_boss(float(robot.hp) / robot.max)
				if robot.hp <= 0:
					_robot_done()
			else:
				Sfx.play("block")
				main.burst(robot.pos + Vector3(0, 2.0, 0), Color("#c9d3e6"), 6, 3.0)
				if hint_t <= 0.0:
					hint_t = 6.0
					var tip := "Ele está protegido. Espere ele ficar tonto: desvie da carga, devolva as bolinhas ou ilumine o olho escuro."
					main.say("Mestra", tip, 4.4)


func _kill_mini(m: Dictionary) -> void:
	if not m.alive:
		return
	m.alive = false
	Sfx.play("pop")
	main.burst(m.n.global_position, Color("#cbb2ff"), 10, 3.0)
	m.n.visible = false


# ---------------------------------------------------------------- todo quadro
func update(dt: float) -> void:
	hint_t -= dt
	_update_mom(dt)
	var pp: Vector3 = main.player.global_position
	# porta de vidro abre para a Mestra passar
	var gd: float = Vector2(mom_pos.x - X(-8.0), mom_pos.z - (Z1 + ZW) / 2.0).length()
	gate_mesh.position.y = lerpf(gate_mesh.position.y, (FY + TOP) / 2.0 + (6.0 if gd < 3.0 else 0.0), minf(1.0, dt * 6.0))
	# caixas voando
	for b in wall_boxes:
		if b.v != Vector3.ZERO:
			var n: Node3D = b.n
			b.v.y -= 20.0 * dt
			n.position += b.v * dt
			n.position.z = clampf(n.position.z, Z0 + 1.2, Z1 - 1.2)
			n.rotation += b.w * dt
			var floor_y := FY if n.position.x > X(6.5) else 0.6
			if n.position.y < floor_y:
				n.position.y = floor_y
				b.v = Vector3.ZERO
				n.rotation = Vector3(0, n.rotation.y, 0)
	if G.phase != "bonus":
		return
	match stage:
		"dash":
			_update_dash(dt, pp)
		"luz":
			_update_luz(dt, pp)
		"escudo":
			_update_escudo(dt, pp)
		"robo":
			_update_robot(dt, pp)
	_update_balls(dt, pp)


func _update_mom(dt: float) -> void:
	if path.size() > 0:
		var tgt: Vector3 = path[0]
		var d := Vector3(tgt.x - mom_pos.x, 0, tgt.z - mom_pos.z)
		if d.length() < 0.1:
			path.remove_at(0)
			if path.is_empty():
				var cb := walk_cb
				walk_cb = Callable()
				if cb.is_valid():
					cb.call()
		else:
			var step := minf(d.length(), walk_speed * dt)
			mom_pos += d.normalized() * step
			mom_yaw = G.lerp_ang(mom_yaw, atan2(d.x, d.z), dt * 6.0)
			mom.ap.speed_scale = walk_speed / 1.9
	elif mom_watch:
		var pp: Vector3 = main.player.global_position
		mom_yaw = G.lerp_ang(mom_yaw, atan2(pp.x - mom_pos.x, pp.z - mom_pos.z), dt * 3.0)
		mom.ap.speed_scale = 1.0
	mom.position = mom_pos
	mom.rotation.y = mom_yaw
	mom.tick(dt)


func _update_dash(dt: float, pp: Vector3) -> void:
	# caiu no fosso de espuma: volta para a beirada
	if pp.y < FY - 1.0 and pp.x > X(-8.0) and pp.x < X(6.5):
		falls += 1
		main.player.reset_moves()
		main.player.global_position = checkpoint
		main.ui.flash(Color.BLACK, 0.35)
		Sfx.play("boing")
		if falls == 1:
			main.say("Mestra", "Caiu? Tudo bem. Levanta, respira e tenta de novo. É assim que se aprende.", 4.0)
		elif falls == 3:
			main.say("Mestra", "Dica: pule e, lá no alto, aperte Poder. O Impulso no ar vai longe!", 4.0)
	if pp.x > X(-2.5) and pp.y > FY - 0.2:
		checkpoint = Vector3(X(-1.0), FY, 0.0) if pp.x < X(0.5) else Vector3(X(8.0), FY, 0.0)
	# encostado na parede de caixas sem usar o Impulso
	if not wall_broken and pp.x > X(9.0):
		near_wall_t += dt
		if near_wall_t > 2.5 and hint_t <= 0.0:
			hint_t = 8.0
			main.say("Mestra", "Empurrar devagar não adianta. Dê um Impulso contra as caixas!", 3.4)
	else:
		near_wall_t = 0.0


func _update_luz(dt: float, pp: Vector3) -> void:
	var pl: Node = main.player
	for s in sensors:
		if s.done:
			continue
		if pl.lit(s.pos, 15.0, 0.9):
			s.k += dt
			(s.lens as StandardMaterial3D).emission = Color("#fff3c2")
			(s.lens as StandardMaterial3D).emission_energy_multiplier = 1.0 + s.k * 3.0
			if s.k >= 0.7:
				s.done = true
				(s.ring as StandardMaterial3D).albedo_color = Color("#34c759")
				(s.ring as StandardMaterial3D).emission = Color("#34c759")
				(s.lens as StandardMaterial3D).emission = Color("#7dffb0")
				Sfx.play("coin")
				main.burst(s.pos, Color("#7dffb0"), 12, 3.0)
				main.marker_pts.erase(s.pos + Vector3(0, 1.1, 0))
				_sensor_obj()
		else:
			s.k = maxf(0.0, s.k - dt * 0.5)
			(s.lens as StandardMaterial3D).emission_energy_multiplier = 0.2 + s.k
	var all := true
	for s in sensors:
		all = all and s.done
	if all:
		_luz_done()
		return
	# sombrinhas de treino: vêm devagar na direção do herói e congelam na luz
	for m in minis:
		if not m.alive:
			continue
		var n: Node3D = m.n
		m.t += dt
		if pl.lit(n.global_position, 13.0, 0.88):
			m.lit += dt
			n.scale = Vector3.ONE * maxf(0.05, 1.0 - m.lit / 1.2)
			if randf() < 0.3:
				main.burst(n.global_position, Color("#cbb2ff"), 1, 1.5)
			if m.lit >= 1.2:
				_kill_mini(m)
			continue
		m.lit = maxf(0.0, m.lit - dt * 0.3)
		n.scale = Vector3.ONE * maxf(0.05, 1.0 - m.lit / 1.2)
		var to := Vector3(pp.x, FY + 1.3, pp.z)
		var d := to - n.global_position
		if d.length() < 9.0 and pp.x > X(11.0):
			n.global_position += d.normalized() * 1.4 * dt
		else:
			var home: Vector3 = m.home
			n.global_position = n.global_position.lerp(home + Vector3(sin(m.t) * 0.8, sin(m.t * 1.7) * 0.3, cos(m.t * 0.8) * 0.8), dt * 0.8)
		n.animate_wisps(3.0)
		if d.length() < 1.0:
			main.hurt_player(n.global_position)


func _update_escudo(dt: float, pp: Vector3) -> void:
	var on := 0
	for c in cannons:
		if c.hp <= 0:
			continue
		on += 1
		var head: Node3D = c.head
		var aim := Vector3(pp.x, FY + 1.3, pp.z)
		var lp: Vector3 = (c.node as Node3D).to_local(aim)
		head.rotation.y = G.lerp_ang(head.rotation.y, atan2(-lp.z, -lp.x), dt * 4.0)
	if on == 0:
		_escudo_done()
		return
	if pp.x < X(27.0):
		return
	for i in cannons.size():
		var c: Dictionary = cannons[i]
		if c.hp <= 0:
			continue
		c.t -= dt
	var ci := cannon_turn % cannons.size()
	var cn: Dictionary = cannons[ci]
	if cn.hp <= 0:
		cannon_turn += 1
		return
	if cn.t <= 0.0:
		cn.t = 2.4
		cannon_turn += 1
		var src: Vector3 = cn.pos
		var aim2 := Vector3(pp.x, FY + 1.3, pp.z)
		_fire(src, (aim2 - src).normalized() * 8.5, ci, false)


func _fire(src: Vector3, v: Vector3, owner_i: int, from_robot: bool) -> void:
	var n := U.add(self, U.sph(0.24, 14, 10), foam_mats[1 if from_robot else 2], src)
	balls.append({"n": n, "v": v, "refl": false, "src": owner_i, "life": 5.0, "robot": from_robot})
	Sfx.tone(500, 260, 0.12, "sq", 0.05)


func _update_balls(dt: float, pp: Vector3) -> void:
	var pl: Node = main.player
	var chest := pp + Vector3(0, 1.3, 0)
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var n: MeshInstance3D = b.n
		n.position += b.v * dt
		n.rotation += Vector3(3, 2, 1) * dt
		b.life -= dt
		var gone: bool = b.life <= 0.0 or n.position.y < FY
		if not b.refl and n.position.distance_to(chest) < (1.65 if pl.shield_t > 0.0 else 0.9):
			if pl.shield_t > 0.0:
				# o escudo devolve a bolinha para quem jogou
				var tgt: Vector3 = robot.pos + Vector3(0, 2.0, 0) if b.robot else cannons[b.src].pos
				b.v = (tgt - n.position).normalized() * 15.0
				b.refl = true
				Sfx.play("block")
				main.burst(n.position, Color("#59d6ff"), 8, 3.0)
			else:
				main.hurt_player(n.position)
				gone = true
		elif b.refl:
			if b.robot:
				if n.position.distance_to(robot.pos + Vector3(0, 2.0, 0)) < 1.4:
					gone = true
					_robot_stun(3.0, "Devolveu! Agora ataque!")
			else:
				var c: Dictionary = cannons[b.src]
				if n.position.distance_to(c.pos) < 1.2 and c.hp > 0:
					gone = true
					c.hp -= 1
					Sfx.play("smash")
					main.burst(c.pos, Color("#ffd23f"), 14, 4.0)
					if c.hp <= 0:
						(c.led as StandardMaterial3D).albedo_color = Color("#34c759")
						(c.led as StandardMaterial3D).emission = Color("#34c759")
						(c.head as Node3D).rotation.z = -0.5
						main.marker_pts.erase(c.pos + Vector3(0, 1.2, 0))
						main.toast("Canhão desligado!")
		if gone:
			n.queue_free()
			balls.remove_at(i)


# ---------------------------------------------------------------- Robô R-0
func _robot_stun(sec: float, msg: String) -> void:
	robot.state = "stun"
	robot.stun = sec
	robot.t = 0.0
	(robot.bub as MeshInstance3D).visible = false
	(robot.eye as StandardMaterial3D).emission = Color("#ffe35a")
	Sfx.play("hit")
	main.toast(msg, 1.6)


func _update_robot(dt: float, pp: Vector3) -> void:
	var r := robot
	var n: Node3D = r.n
	r.t += dt
	r.hit_cd = maxf(0.0, r.hit_cd - dt)
	var pos: Vector3 = r.pos
	var to_p := Vector3(pp.x - pos.x, 0, pp.z - pos.z)
	var eye: StandardMaterial3D = r.eye
	var stars: Node3D = r.stars
	stars.visible = r.state == "stun"
	if stars.visible:
		stars.rotation.y += dt * 4.0
	match r.state:
		"idle":
			eye.emission = Color("#3ee6e0")
			r.yaw = G.lerp_ang(r.yaw, atan2(to_p.x, to_p.z), dt * 3.0)
			if to_p.length() > 5.0:
				pos += to_p.normalized() * 1.6 * dt
			if r.t > 1.4:
				r.t = 0.0
				r.cycle = (r.cycle + 1) % 3
				r.state = ["aim", "shoot", "dark"][r.cycle]
				r.shots = 0
				if r.state == "dark":
					(r.bub as MeshInstance3D).visible = true
					r.lit = 0.0
					main.toast("Modo sombra! Use a Lanterna no olho dele.", 2.0)
		"aim":
			# mira e avisa (olho vermelho) antes de avançar
			eye.emission = Color("#ff4b3a") if int(r.t * 10.0) % 2 == 0 else Color("#ffb3a8")
			r.yaw = G.lerp_ang(r.yaw, atan2(to_p.x, to_p.z), dt * 5.0)
			if r.t > 1.0:
				r.state = "charge"
				r.t = 0.0
				r.dir = Vector3(sin(r.yaw), 0, cos(r.yaw))
				Sfx.play("whoosh", 0.6)
		"charge":
			pos += (r.dir as Vector3) * 12.0 * dt
			var hit_wall := pos.x < X(41.6) or pos.x > X(XE - 1.6) or pos.z < Z0 + 1.6 or pos.z > Z1 - 1.6
			if Vector2(pp.x - pos.x, pp.z - pos.z).length() < 1.6 and absf(pp.y - FY) < 1.5:
				main.hurt_player(pos)
			if hit_wall:
				pos.x = clampf(pos.x, X(41.6), X(XE - 1.6))
				pos.z = clampf(pos.z, Z0 + 1.6, Z1 - 1.6)
				main.shake = 0.4
				Sfx.play("smash")
				_robot_stun(2.8, "Bateu na parede! Ataque agora!")
			elif r.t > 1.6:
				r.state = "idle"
				r.t = 0.0
		"shoot":
			eye.emission = Color("#e8b62c")
			r.yaw = G.lerp_ang(r.yaw, atan2(to_p.x, to_p.z), dt * 5.0)
			if r.t > 0.7 and r.shots < 3:
				r.t = 0.0
				r.shots += 1
				var src: Vector3 = pos + Vector3(0, 2.0, 0) + Vector3(sin(r.yaw), 0, cos(r.yaw)) * 1.2
				var aim := Vector3(pp.x, FY + 1.3, pp.z)
				_fire(src, (aim - src).normalized() * 9.0, -1, true)
			elif r.shots >= 3 and r.t > 1.4:
				r.state = "idle"
				r.t = 0.0
		"dark":
			eye.emission = Color("#8a4dff")
			r.yaw = G.lerp_ang(r.yaw, atan2(to_p.x, to_p.z), dt * 3.0)
			pos += to_p.normalized() * 2.2 * dt
			if to_p.length() < 1.8:
				main.hurt_player(pos)
			if main.player.lit(pos + Vector3(0, 2.6, 0), 14.0, 0.88):
				r.lit += dt
				if r.lit > 0.8:
					_robot_stun(3.2, "A luz desligou o modo sombra! Ataque!")
			if r.t > 9.0:
				(r.bub as MeshInstance3D).visible = false
				r.state = "idle"
				r.t = 0.0
		"stun":
			eye.emission = Color("#ffe35a")
			r.stun -= dt
			if r.stun <= 0.0:
				r.state = "idle"
				r.t = 0.0
	pos.x = clampf(pos.x, X(41.4), X(XE - 1.4))
	pos.z = clampf(pos.z, Z0 + 1.4, Z1 - 1.4)
	r.pos = pos
	n.position = pos
	n.rotation.y = r.yaw
	var body: Node3D = r.body
	body.rotation.z = sin(G.time * 18.0) * 0.06 if r.state == "stun" else 0.0
	body.position.y = (sin(G.time * 20.0) * 0.03) if r.state == "charge" else 0.0
	var arms: Array = r.arms
	for i in arms.size():
		var a: Node3D = arms[i]
		var punch := 0.0
		if r.state == "charge":
			punch = 1.2
		elif r.state == "aim":
			punch = -0.6
		a.rotation.x = lerpf(a.rotation.x, -punch + sin(G.time * 2.0 + i) * 0.1, minf(1.0, dt * 8.0))
	# empurra o herói para fora do corpo do robô
	if r.state != "off":
		var dd := Vector2(pp.x - pos.x, pp.z - pos.z)
		if dd.length() < 1.3 and absf(pp.y - FY) < 2.0:
			var push := dd.normalized() * (1.3 - dd.length())
			main.player.global_position += Vector3(push.x, 0, push.y)
