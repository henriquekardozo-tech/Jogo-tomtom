extends Node3D
## A CASA, depois de sair do quarto: a sala escura e o corredor do porão.
## A mamãe tem medo do porão escuro desde pequena. A luz da casa caiu e a caixa de luz fica lá no fundo.
## Ela decide ir SOZINHA, enfrenta o medo dela e vira um exemplo para o herói.

const Sombra := preload("res://scripts/sombra.gd")

const OX := -40.0              # a casa fica longe do quarto (a gente passa por uma transição)
const H := 4.6                 # altura do teto
const SALA := Rect2(OX - 7.0, -5.0, 14.0, 10.0)
const CORR_X0 := OX - 6.2
const CORR_X1 := OX - 3.4
const CORR_Z0 := -15.0
const ENTRY := Vector3(OX + 5.6, 0, 2.6)
const MOM_HOME := Vector3(OX - 1.2, 0, -1.4)
const FUSE := Vector3(OX - 4.8, 0, -14.2)

var main: Node
var mom: Human
var lantern: Node3D               # lanterna elétrica na mão da Mestra
var lantern_light: OmniLight3D     # luz espalhada em volta dela
var torch_spot: SpotLight3D        # o facho
var torch_beam: MeshInstance3D     # o cone de luz que dá para ver no escuro
var lens_m: StandardMaterial3D
var torch_dir := Vector3.ZERO
var torch_on := true
var torch_w := 1.0                 # quanto ela segura a lanterna na frente (0 = mão livre)
var torch_aim_t := Vector3(0.05, -0.5, 1.0)
var house_lights: Array[OmniLight3D] = []
var bulbs: Array[StandardMaterial3D] = []
var shadows: Array = []        # sombrinhas no corredor
var lever: Node3D
var fuse_led: StandardMaterial3D
var talked := false
var done := false

# andar da mamãe
var path: Array[Vector3] = []
var walk_cb := Callable()
var walk_speed := 1.5
var cur_spd := 0.0
var move_yaw := 0.0
var mom_pos := MOM_HOME
var mom_yaw := PI / 2
var mom_anim := "Idle_Lantern"
var lights_k := 0.0
var gather := 0.0          # 0..1 sombrinhas se juntando
var dispel := 0.0          # 0..1 a sombra grande sumindo na luz
var lantern_boost := 0.0
var big_shadow: Node3D


func build(m: Node) -> void:
	main = m
	_shell()
	_furniture()
	_corridor()
	_lights()
	_mom()


# ---------------------------------------------------------------- casa (paredes, chão, teto)
func _solid(x0: float, x1: float, z0: float, z1: float, bot: float, top: float) -> void:
	G.room.solid(x0, x1, z0, z1, bot, top)


## Colisão pelo tamanho real do modelo (encolhe "inset" dos lados; "top" > 0 corta a altura).
func _model_solid(n: Node3D, inset := 0.05, top := 0.0) -> void:
	var bb := U.model_aabb(n)
	_solid(bb.position.x + inset, bb.end.x - inset, bb.position.z + inset, bb.end.z - inset, maxf(0.0, bb.position.y), top if top > 0.0 else bb.end.y)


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


func _wall(x0: float, x1: float, z0: float, z1: float, m: Material, y0 := 0.0, y1 := H) -> void:
	var t := 0.3
	var w := maxf(x1 - x0, t)
	var d := maxf(z1 - z0, t)
	_box(Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, (z0 + z1) / 2.0), Vector3(w, y1 - y0, d), m)
	_solid((x0 + x1) / 2.0 - w / 2.0, (x0 + x1) / 2.0 + w / 2.0, (z0 + z1) / 2.0 - d / 2.0, (z0 + z1) / 2.0 + d / 2.0, y0, y1)


func _shell() -> void:
	var floor_m := U.pbr("WoodFloor014", Color(0.8, 0.72, 0.66), 3.2, 1.0, true)
	floor_m.clearcoat_enabled = true
	floor_m.clearcoat = 0.3
	var wall_m := U.pbr("Wallpaper001A", Color("#c8b79b"), 2.2, 1.0, true)
	var corr_m := U.pbr("PaintedPlaster017", Color("#8d8a86"), 2.5, 1.0, true)
	var ceil_m := U.pbr("PaintedPlaster017", Color("#d8d4cc"), 3.0, 1.0, true)
	var trim := U.pbr("PaintedWood009C", Color(0.95, 0.94, 0.9), 1.2, 1.0, true)
	var x0 := SALA.position.x
	var x1 := SALA.end.x
	var z0 := SALA.position.y
	var z1 := SALA.end.y
	# chão e teto (sala + corredor)
	_box(Vector3((x0 + x1) / 2, -0.2, (z0 + z1) / 2), Vector3(x1 - x0 + 0.6, 0.4, z1 - z0 + 0.6), floor_m, false)
	_solid(x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, -0.5, 0.0)
	_box(Vector3((CORR_X0 + CORR_X1) / 2, -0.2, (CORR_Z0 + z0) / 2), Vector3(CORR_X1 - CORR_X0 + 0.6, 0.4, z0 - CORR_Z0 + 0.6), floor_m, false)
	_solid(CORR_X0 - 0.3, CORR_X1 + 0.3, CORR_Z0 - 0.3, z0, -0.5, 0.0)
	_box(Vector3((x0 + x1) / 2, H + 0.15, (z0 + z1) / 2), Vector3(x1 - x0 + 0.6, 0.3, z1 - z0 + 0.6), ceil_m, false)
	_box(Vector3((CORR_X0 + CORR_X1) / 2, H + 0.15, (CORR_Z0 + z0) / 2), Vector3(CORR_X1 - CORR_X0 + 0.6, 0.3, z0 - CORR_Z0), ceil_m, false)
	# teto sólido: sem ele, pulando, a câmera subia acima das paredes e mostrava a casa por fora
	G.room.solid(x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, H, H + 0.3, {"off": true, "noclimb": true, "name": "teto"})
	G.room.solid(CORR_X0 - 0.3, CORR_X1 + 0.3, CORR_Z0 - 0.3, z0 - 0.3, H, H + 0.3, {"off": true, "noclimb": true, "name": "teto"})
	# paredes da sala (com a passagem para o corredor no norte e a porta do quarto no leste)
	_wall(x0 - 0.3, x0, z0, z1, wall_m)                       # oeste
	_wall(x0, x1, z1, z1 + 0.3, wall_m)                       # sul
	_wall(x0, CORR_X0, z0 - 0.3, z0, wall_m)                  # norte, antes do corredor
	_wall(CORR_X1, x1, z0 - 0.3, z0, wall_m)                  # norte, depois do corredor
	_wall(CORR_X0, CORR_X1, z0 - 0.3, z0, wall_m, 3.4, H)     # em cima da passagem
	_wall(x1, x1 + 0.3, z0, 1.6, wall_m)                      # leste (até a porta)
	_wall(x1, x1 + 0.3, 3.6, z1, wall_m)
	_wall(x1, x1 + 0.3, 1.6, 3.6, wall_m, 3.3, H)
	_solid(x1 + 0.05, x1 + 1.0, 1.6, 3.6, 0.0, H)            # não deixa sair pela porta (nem a câmera)
	# corredor
	_wall(CORR_X0 - 0.3, CORR_X0, CORR_Z0, z0, corr_m)
	_wall(CORR_X1, CORR_X1 + 0.3, CORR_Z0, z0, corr_m)
	_wall(CORR_X0, CORR_X1, CORR_Z0 - 0.3, CORR_Z0, corr_m)
	# rodapés
	for s in [[Vector3((x0 + x1) / 2, 0.1, z1 - 0.03), Vector3(x1 - x0, 0.2, 0.06)], [Vector3(x0 + 0.03, 0.1, 0), Vector3(0.06, 0.2, z1 - z0)]]:
		_box(s[0], s[1], trim, false)
	# porta do quarto (aberta, com a luz quentinha do quarto lá dentro)
	var glow := U.unshaded(Color("#ffcf8a"), 0.9)
	var dq := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 3.3)
	dq.mesh = q
	dq.material_override = glow
	dq.position = Vector3(x1 + 0.32, 1.65, 2.6)
	dq.rotation.y = -PI / 2
	add_child(dq)
	var door := U.add(self, U.rbox(0.1, 3.2, 1.9), U.wood(Color("#c0875a")), Vector3(x1 - 0.7, 1.6, 4.1))
	door.rotation.y = 1.2
	# janela da sala com a noite lá fora
	var sky_m := U.mat(Color.WHITE)
	sky_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_m.albedo_texture = load("res://assets/mat/janela_noite.jpg")
	sky_m.albedo_color = Color(0.75, 0.75, 0.85)
	var win := MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(3.2, 2.2)
	win.mesh = wq
	win.material_override = sky_m
	win.position = Vector3(x0 - 0.16, 2.5, -1.2)
	win.rotation.y = PI / 2
	add_child(win)
	var frame := U.paint(Color("#f0ede6"))
	for zz in [-2.85, -1.2, 0.45]:
		_box(Vector3(x0 + 0.02, 2.5, zz), Vector3(0.12, 2.3, 0.1), frame)
	for yy in [1.35, 3.65]:
		_box(Vector3(x0 + 0.02, yy, -1.2), Vector3(0.12, 0.1, 3.4), frame)


func _furniture() -> void:
	var x0 := SALA.position.x
	var z1 := SALA.end.y
	# cada móvel ganha uma caixa de colisão do tamanho do desenho (nada de parede invisível)
	_model_solid(U.model(self, "Sofa_01", Vector3(OX - 0.5, 0, z1 - 0.75), 0.0, PI), 0.08, 1.05)
	_model_solid(U.model(self, "CoffeeTable_01", Vector3(OX - 0.5, 0, 2.2), 0.0, 0.0), 0.1)
	_model_solid(U.model(self, "ArmChair_01", Vector3(OX + 3.2, 0, 3.4), 0.0, -2.4), 0.25, 0.95)
	# armário antigo de pé contra a parede (o encaixe é nos eixos do próprio modelo: largura, altura, fundo)
	_model_solid(U.model(self, "vintage_cabinet_01", Vector3(x0 + 0.5, 0, 2.6), 0.0, PI / 2, Vector3(2.6, 3.4, 0.9)), 0.04)
	_model_solid(U.model(self, "side_table_01", Vector3(OX + 4.6, 0, -4.2), 0.0, 0.0), 0.08)
	U.model(self, "planter_pot_clay", Vector3(OX + 4.6, 0.74, -4.2), 0.35)
	U.model(self, "wall_clock", Vector3(OX + 2.0, 3.3, SALA.position.y + 0.02), 0.55, 0.0)
	U.model(self, "hanging_picture_frame_01", Vector3(OX + 4.5, 2.1, SALA.end.y - 0.03), 1.2, PI)
	U.model(self, "hanging_picture_frame_02", Vector3(OX - 3.2, 2.4, SALA.end.y - 0.03), 0.8, PI)
	U.model(self, "Chandelier_01", Vector3(OX - 0.5, H - 1.3, 0.6), 1.3)
	# tapete
	var rug := U.add(self, U.rbox(5.0, 0.03, 3.4), U.pbr("Carpet005", Color(0.9, 0.9, 0.9), 1.2), Vector3(OX - 0.5, 0.015, 2.4))
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _corridor() -> void:
	# caixa de luz no fundo do corredor do porão
	var box := Node3D.new()
	box.position = FUSE + Vector3(0, 2.3, -0.62)
	add_child(box)
	U.add(box, U.rbox(0.9, 1.1, 0.22), U.metal(Color("#9aa0a6"), 0.45), Vector3.ZERO)
	U.add(box, U.rbox(0.75, 0.9, 0.04), U.mat(Color("#2a2d31"), 0.6), Vector3(0, 0, 0.12))
	for i in 4:
		U.add(box, U.rbox(0.08, 0.2, 0.06), U.plastic(Color("#e8e4da")), Vector3(-0.27 + i * 0.12, 0.18, 0.15))
	lever = Node3D.new()
	lever.position = Vector3(0.22, -0.18, 0.15)
	box.add_child(lever)
	U.add(lever, U.rbox(0.07, 0.3, 0.07), U.plastic(Color("#c43a2b")), Vector3(0, -0.12, 0.03))
	lever.rotation.x = 0.0
	fuse_led = U.glow(Color("#ff3b30"), 2.0)
	U.add(box, U.sph(0.03, 8, 6), fuse_led, Vector3(-0.3, -0.35, 0.15))
	# caixas velhas e uma vassoura no corredor (fica mais assustador no escuro)
	_model_solid(U.model(self, "cardboard_box_01", Vector3(CORR_X0 + 0.5, 0, -9.5), 0.7, 0.3), 0.08)
	_model_solid(U.model(self, "cardboard_box_01", Vector3(CORR_X0 + 0.45, 0.7, -9.4), 0.55, -0.2), 0.08)
	U.model(self, "wicker_basket_01", Vector3(CORR_X1 - 0.5, 0, -12.0), 0.35, 1.0)
	# sombrinhas que se escondem quando a mamãe passa com a lanterna
	for p in [Vector3(CORR_X1 - 0.6, 0.9, -8.0), Vector3(CORR_X0 + 0.7, 1.7, -11.0), Vector3(CORR_X1 - 0.7, 1.2, -13.4)]:
		var s: Node3D = Sombra.new()
		add_child(s)
		s.setup(0.42, false)
		s.position = p
		shadows.append({"n": s, "home": p})
	big_shadow = Sombra.new()
	add_child(big_shadow)
	big_shadow.setup(1.5, false)
	big_shadow.visible = false


func _lights() -> void:
	# luz a 0,9 do teto (bem perto do teto, a sombra desenhava uma mancha torta lá em cima)
	for p in [Vector3(OX - 0.5, H - 1.4, 0.6), Vector3(OX + 4.0, H - 0.9, -2.0), Vector3((CORR_X0 + CORR_X1) / 2, H - 0.9, -10.0)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color("#ffd6a0")
		l.light_energy = 0.0
		l.omni_range = 11.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = house_lights.size() > 0     # a do lustre sem sombra (senão pinta o teto)
		add_child(l)
		house_lights.append(l)
		var bm := U.glow(Color("#fff1d6"), 0.0)
		var b: MeshInstance3D
		if house_lights.size() == 1:
			b = U.add(self, U.sph(0.12, 12, 10), bm, p + Vector3(0, 0.25, 0), false)
		else:
			# plafon redondo colado no teto
			b = U.add(self, U.sph(0.34, 20, 10), bm, Vector3(p.x, H - 0.02, p.z), false)
			b.scale = Vector3(1, 0.28, 1)
		bulbs.append(bm)
	# luzinha fria da lua entrando pela janela da sala
	var moon := SpotLight3D.new()
	moon.light_color = Color("#9fb4e8")
	moon.light_energy = 2.5
	moon.spot_range = 14.0
	moon.spot_angle = 38.0
	moon.shadow_enabled = true
	add_child(moon)
	moon.look_at_from_position(Vector3(SALA.position.x - 2.5, 4.2, -1.2), Vector3(OX + 1.0, 0, -0.5))


func _mom() -> void:
	mom = Human.new()
	add_child(mom)
	mom.setup("mom")
	mom.set_look(G.skin_index(G.hero.skin), "ponytail01", G.hero.hair, "1")
	mom.mestra_gear()
	mom.position = MOM_HOME
	mom.rotation.y = mom_yaw
	mom.play("Idle_Lantern")
	mom.torch_hold = 1.0
	mom.torch_aim = AIM_DOWN
	# lanterna elétrica na mão direita: no osso da mão o eixo Y vai para os dedos e a palma fica no +Z
	lantern = mom.attach_local("RightHand", Transform3D(Basis(), Vector3(0.0, 0.0, 0.03)))
	var body_m := U.metal(Color("#2d3340"), 0.35)
	var grip_m := U.mat(Color("#f2b632"), 0.55)
	U.add(lantern, U.cyl(0.017, 0.017, 0.17, 14), body_m, Vector3(0, 0.07, 0), false)
	for yy in [0.03, 0.06, 0.09]:
		U.add(lantern, U.cyl(0.0185, 0.0185, 0.012, 14), grip_m, Vector3(0, yy, 0), false)
	U.add(lantern, U.cyl(0.028, 0.019, 0.05, 16), body_m, Vector3(0, 0.178, 0), false)
	lens_m = U.glow(Color("#fff3d6"), 6.0)
	U.add(lantern, U.cyl(0.024, 0.024, 0.006, 16), lens_m, Vector3(0, 0.204, 0), false)
	U.add(lantern, U.rbox(0.012, 0.02, 0.01), U.plastic(Color("#e8463a")), Vector3(0, 0.12, 0.018), false)
	# luz: um facho firme (spot) + um pouco de luz espalhada em volta dela
	lantern_light = OmniLight3D.new()
	lantern_light.light_color = Color("#ffe2b8")
	lantern_light.light_energy = 0.9
	lantern_light.omni_range = 4.5
	lantern_light.omni_attenuation = 1.6
	lantern_light.shadow_enabled = false
	add_child(lantern_light)
	torch_spot = SpotLight3D.new()
	torch_spot.light_color = Color("#fff1dc")
	torch_spot.spot_range = 13.0
	torch_spot.spot_angle = 24.0
	torch_spot.spot_angle_attenuation = 1.4
	torch_spot.spot_attenuation = 0.9
	torch_spot.shadow_enabled = false      # sombra do facho fazia recortes serrilhados nas paredes
	add_child(torch_spot)
	torch_beam = U.add(torch_spot, U.cyl(0.03, BEAM_LEN * tan(deg_to_rad(20.0)), BEAM_LEN, 20), _beam_mat(), Vector3(0, 0, -BEAM_LEN / 2), false)
	torch_beam.rotation.x = PI / 2
	torch_beam.set_meta("nofade", true)


const BEAM_LEN := 6.5
const AIM_DOWN := Vector3(0.05, -0.55, 1.0)      # conversando: luz no chão, não no rosto de ninguém
const AIM_WALK := Vector3(0.04, -0.32, 1.0)
const AIM_UP := Vector3(0.0, 0.32, 1.0)          # enfrentando a sombra grande


## Cone de luz suave: forte perto da lanterna, some na ponta e nas bordas.
func _beam_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.92, 0.75, 1.0);
uniform float power = 0.45;
uniform float len = 6.5;
varying float t;
void vertex() {
	t = clamp(0.5 - VERTEX.y / len, 0.0, 1.0);
}
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 0.9);
	ALBEDO = col.rgb;
	ALPHA = power * pow(1.0 - t, 1.7) * edge;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("len", BEAM_LEN)
	return m


# ---------------------------------------------------------------- história
## Chamado quando o herói sai do quarto.
func enter() -> void:
	G.phase = "casa"
	main.set_area("casa")
	main.player.global_position = ENTRY
	main.player.velocity = Vector3.ZERO
	main.player.reset_moves()     # sem isso o herói chegava na casa ainda com a velocidade (ou o gancho) do quarto
	main.player.yaw = -PI / 2
	main.player.body.rotation.y = -PI / 2
	main.cam_yaw = PI / 2 - 0.35
	main.cam_pitch = 0.32
	main.cam_box = Rect2(SALA.position.x + 0.4, SALA.position.y + 0.4, SALA.size.x - 0.8, SALA.size.y - 0.8)
	main.cam_center = Vector3(OX, 0, 0)
	main.snap_camera()
	main.set_mood("casa_escura")
	main.ui.set_obj("Fale com a mamãe")
	main.marker_pts = [MOM_HOME + Vector3(0, 3.4, 0)]
	Sfx.music("calm")
	main.after(0.8, func(): main.say("{n}", "A casa toda está escura... Mãe?", 2.6))
	main.after(3.6, func(): main.say("Mamãe", "Estou aqui na sala, %s. Pode vir com calma." % ("filho" if G.hero.gender == "Menino" else "filha"), 3.0))


func can_talk() -> bool:
	return G.phase == "casa" and not talked


func talk() -> void:
	talked = true
	G.phase = "cutscene"
	main.marker_pts = []
	main.ui.set_obj("")
	_face_each_other()
	mom.play("Idle_Talking", 0.4)
	torch_aim_t = AIM_DOWN
	var M := "Mamãe"
	main.say(M, "Eu ouvi tudo pelo rádio da mochila. Você enfrentou a Sombra!", 3.4)
	main.say("{n}", "Pelo rádio?! Então... a Mestra M. é VOCÊ?!", 3.0)
	main.say(M, "Sou eu. M de Mamãe. E de Mestra.", 3.0)
	main.say(M, "Eu sou engenheira. Construí os braços mecânicos no meu laboratório, lá no porão.", 4.0)
	main.say(M, "Mandei a carta porque eu sabia que você estava pronto. E você estava.", 3.6)
	main.say("{n}", "Mas a luz caiu... e umas sombras fugiram do meu quarto para o corredor do porão!", 3.8)
	main.say(M, "Quando eu tinha a sua idade, aquele corredor era o meu maior medo.", 3.6)
	main.say(M, "Eu estudei, treinei e voltei lá todos os dias. Hoje o porão é o meu lugar favorito.", 4.2)
	main.say(M, "Fique aqui e observe com atenção. Isso também é uma lição.", 3.4, func():
		main.cam_focus = mom
		_walk([Vector3(OX - 4.8, 0, -3.6), Vector3(OX - 4.8, 0, -7.4)], 2.0, _face_shadows))


## No meio do corredor as sombrinhas se juntam numa sombra grande. Ela não recua.
func _face_shadows() -> void:
	mom_yaw = PI
	mom.play("Idle_Lantern", 0.4)
	torch_aim_t = AIM_UP
	gather = 0.001
	Sfx.play("giggle")
	main.shake = 0.3
	main.say("Sombra", "Volte! Aqui é escuro! Aqui moram os medos!", 3.0)
	main.say("Mamãe", "Eu sei. Eu conheço cada canto deste corredor.", 3.0)
	main.say("Mamãe", "Vocês são feitas de medo. O medo pode até falar comigo, mas quem decide sou eu.", 4.4, func():
		mom.play("Spell_Simple_Idle", 0.3)
		torch_aim_t = AIM_UP + Vector3(0, 0.12, 0)
		lantern_boost = 1.0
		Sfx.play("magic")
		main.flash(Color("#ffe6b0"), 0.35)
		dispel = 0.001)
	main.say("Mamãe", "Podem ir. Aqui não é lugar de medo. É lugar de aprender.", 3.4, func():
		_walk([Vector3(OX - 4.8, 0, -13.0)], 2.2, _fix_power))


func _fix_power() -> void:
	mom_yaw = PI
	mom.play("Interact", 0.3)
	torch_w = 0.0                     # mão livre para mexer no disjuntor (a luz vai junto)
	main.say("Mamãe", "Disjuntor desarmado. Dois segundos.", 2.2)
	main.after(1.0, func():
		Sfx.play("door")
		lever.rotation.x = -1.1
		fuse_led.albedo_color = Color("#34c759")
		fuse_led.emission = Color("#34c759"))
	main.after(1.6, func():
		lights_k = 0.001
		Sfx.play("win")
		main.flash(Color("#fff3d6"), 0.4)
		main.set_mood("casa_acesa")
		torch_on = false                  # luz voltou: ela desliga a lanterna
		Sfx.play("click")
		mom.play("Idle_FoldArms", 0.3))
	main.after(4.0, func():
		_walk([Vector3(OX - 4.8, 0, -3.6), main.player.global_position + Vector3(-1.9, 0, -0.5)], 2.2, _back))


func _back() -> void:
	main.cam_focus = null
	_face_each_other()
	mom.play("Idle_Talking", 0.4)
	torch_aim_t = AIM_DOWN
	var M := "Mamãe"
	main.say("{n}", "Mãe, você nem tremeu! Como você faz isso?", 3.0)
	main.say(M, "Eu sinto medo também. A diferença é que eu aprendi a pensar com calma: respirar, olhar e agir.", 4.6)
	main.say(M, "Coragem não é não ter medo. É sentir o medo e agir mesmo assim.", 3.8)
	main.say("{n}", "Você é incrível! Me ensina?", 2.4)
	main.say(M, "É para isso que eu estou aqui. Vem comigo para o laboratório: tenho três poderes novos para os seus braços.", 4.6, func():
		main.cam_focus = mom
		_walk([Vector3(OX - 4.8, 0, -3.6), Vector3(OX - 4.8, 0, -13.0)], 2.4, func(): pass)
		main.after(2.2, func():
			main.ui.flash(Color.BLACK, 1.0)
			done = true
			main.start_bonus()))


func _face_each_other() -> void:
	var pp: Vector3 = main.player.global_position
	var mp := mom.global_position
	mom_yaw = atan2(pp.x - mp.x, pp.z - mp.z)
	var py := atan2(mp.x - pp.x, mp.z - pp.z)
	main.player.yaw = py
	main.player.body.rotation.y = py


func _walk(pts: Array, spd: float, cb: Callable) -> void:
	path.clear()
	for p in pts:
		path.append(p)
	walk_speed = spd
	walk_cb = cb
	move_yaw = mom.rotation.y
	if torch_on:
		torch_w = 1.0
		torch_aim_t = AIM_WALK
	mom.play("Walk", 0.35)


# ---------------------------------------------------------------- todo quadro
func update(dt: float) -> void:
	_update_walk(dt)
	mom.position = mom_pos
	mom.rotation.y = G.lerp_ang(mom.rotation.y, mom_yaw, minf(1.0, dt * 8.0))
	mom.head_turn = 0.0
	mom.torch_hold = move_toward(mom.torch_hold, torch_w, dt * 2.5)
	mom.torch_aim = mom.torch_aim.lerp(torch_aim_t, minf(1.0, dt * 4.0))
	mom.tick(dt)
	_update_torch(dt)
	# sombrinhas do corredor: se juntam numa sombra grande e somem com a luz dela
	var meet := Vector3(OX - 4.8, 2.3, -10.8)
	if gather > 0.0:
		gather = minf(1.0, gather + dt * 0.7)
	if dispel > 0.0:
		dispel = minf(1.0, dispel + dt * 0.9)
	for s in shadows:
		var n: Node3D = s.n
		var home: Vector3 = s.home
		var wob := Vector3(sin(G.time * 1.3 + home.z) * 0.15, sin(G.time * 2.0 + home.x) * 0.1, 0)
		n.position = home.lerp(meet, ease(gather, -1.6)) + wob
		n.scale = Vector3.ONE * maxf(0.01, 1.0 - gather * 0.7)
		n.visible = gather < 0.98 and lights_k <= 0.0
		n.animate_wisps(3.0)
	big_shadow.visible = gather > 0.5 and dispel < 0.99 and lights_k <= 0.0
	if big_shadow.visible:
		var bs := clampf((gather - 0.5) * 2.0, 0.0, 1.0) * (1.0 - ease(dispel, 0.6))
		big_shadow.scale = Vector3.ONE * maxf(0.01, bs) * (1.0 + sin(G.time * 3.0) * 0.04)
		big_shadow.position = meet + Vector3(0, sin(G.time * 1.7) * 0.15 + dispel * 1.5, 0)
		big_shadow.animate_wisps(4.0)
		if dispel > 0.0 and randf() < 0.4:
			main.burst(big_shadow.global_position + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0), Color("#2b0f55"), 2, 2.5)
	# luzes da casa acendendo
	if lights_k > 0.0:
		lights_k = minf(1.0, lights_k + dt * 1.5)
		for i in house_lights.size():
			house_lights[i].light_energy = 2.4 * lights_k * (1.0 if randf() > 0.06 or lights_k >= 1.0 else 0.3)
			bulbs[i].emission_energy_multiplier = (4.0 if i == 0 else 1.6) * lights_k
		gather = 1.0


## Anda pelo caminho com começo e fim suaves: acelera, faz as curvas sem quina e freia antes de parar.
func _update_walk(dt: float) -> void:
	if path.is_empty():
		return
	var tgt: Vector3 = path[0]
	var d := Vector3(tgt.x - mom_pos.x, 0, tgt.z - mom_pos.z)
	var last := path.size() == 1
	var left := d.length()
	for i in range(1, path.size()):
		left += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
	if (not last and d.length() < 0.7) or (last and d.length() < 0.05):
		path.remove_at(0)
		if path.is_empty():
			cur_spd = 0.0
			var cb := walk_cb
			walk_cb = Callable()
			if mom.cur_anim == "Walk":
				mom.play("Idle_Lantern", 0.4)
			if torch_on:
				torch_aim_t = AIM_DOWN
			if cb.is_valid():
				cb.call()
		return
	var ang := atan2(d.x, d.z)
	var diff := angle_difference(move_yaw, ang)
	var turn := clampf(absf(diff) * 5.0, 1.5, 6.0)
	move_yaw += clampf(diff, -turn * dt, turn * dt)
	var want := minf(walk_speed, sqrt(2.0 * 2.0 * left) + 0.2)    # freia chegando
	want *= clampf(cos(diff), 0.15, 1.0)                           # vira primeiro, depois anda
	cur_spd = move_toward(cur_spd, want, dt * (2.8 if want > cur_spd else 6.0))
	var dir := Vector3(sin(move_yaw), 0, cos(move_yaw))
	if last and d.length() < 0.8:
		dir = dir.lerp(d.normalized(), 0.75).normalized()
	mom_pos += dir * minf(cur_spd * dt, d.length() + 0.02)
	mom_yaw = move_yaw
	mom.ap.speed_scale = maxf(0.4, cur_spd / 1.7)


## Facho da lanterna: sai da lente e segue a mão, com um pouquinho de suavidade.
func _update_torch(dt: float) -> void:
	lantern_boost = maxf(0.0, lantern_boost - dt * 0.4)
	var on := torch_on and lantern != null and lights_k <= 0.0     # com a luz da casa acesa ela desliga a lanterna
	torch_spot.visible = on
	lantern_light.visible = on
	lens_m.emission_energy_multiplier = 6.0 if on else 0.0
	if not on:
		return
	var hx := mom.bone_world("RightHand")
	var fwd := hx.basis.y.normalized()
	var lens := hx.origin + fwd * (0.21 * Human.K) + hx.basis.z.normalized() * (0.03 * Human.K)
	torch_dir = fwd if torch_dir == Vector3.ZERO else torch_dir.slerp(fwd, minf(1.0, dt * 10.0)).normalized()
	var up := Vector3.UP if absf(torch_dir.y) < 0.95 else Vector3.FORWARD
	torch_spot.global_transform = Transform3D(Basis.looking_at(torch_dir, up), lens)
	var fl := 0.97 + sin(G.time * 31.0) * 0.015 + sin(G.time * 9.3) * 0.015
	torch_spot.light_energy = (5.5 + lantern_boost * 12.0) * fl
	torch_spot.spot_range = 13.0 + lantern_boost * 4.0
	torch_spot.spot_angle = 24.0 + lantern_boost * 12.0
	torch_beam.scale = Vector3.ONE * (1.0 + lantern_boost * 0.5)
	(torch_beam.material_override as ShaderMaterial).set_shader_parameter("power", 0.45 + lantern_boost * 0.35)
	lantern_light.global_position = lens - torch_dir * 0.25 + Vector3(0, 0.15, 0)
	lantern_light.light_energy = 0.9 + lantern_boost * 2.0
