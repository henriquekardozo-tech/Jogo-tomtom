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
var lantern: Node3D
var lantern_light: OmniLight3D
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
var mom_pos := MOM_HOME
var mom_yaw := PI / 2
var mom_anim := "Idle_Lantern"
var shake := 0.0
var lights_k := 0.0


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
	U.model(self, "Sofa_01", Vector3(OX - 0.5, 0, z1 - 0.75), 0.0, PI)
	_solid(OX - 1.6, OX + 0.6, z1 - 1.25, z1, 0, 1.05)
	U.model(self, "CoffeeTable_01", Vector3(OX - 0.5, 0, 2.2), 0.0, 0.0)
	_solid(OX - 1.5, OX + 0.5, 1.55, 2.85, 0, 0.7)
	U.model(self, "ArmChair_01", Vector3(OX + 3.2, 0, 3.4), 0.0, -2.4)
	_solid(OX + 2.6, OX + 3.8, 2.8, 4.0, 0, 0.9)
	U.model(self, "vintage_cabinet_01", Vector3(x0 + 0.5, 0, 2.6), 0.0, PI / 2, Vector3(0.9, 3.4, 2.6))
	_solid(x0, x0 + 0.95, 1.3, 3.9, 0, 3.3)
	U.model(self, "side_table_01", Vector3(OX + 4.6, 0, -4.2), 0.0, 0.0)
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
	box.position = FUSE + Vector3(0, 1.6, -0.62)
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
	U.model(self, "cardboard_box_01", Vector3(CORR_X0 + 0.5, 0, -9.5), 0.7, 0.3)
	U.model(self, "cardboard_box_01", Vector3(CORR_X0 + 0.45, 0.7, -9.4), 0.55, -0.2)
	U.model(self, "wicker_basket_01", Vector3(CORR_X1 - 0.5, 0, -12.0), 0.35, 1.0)
	# sombrinhas que se escondem quando a mamãe passa com a lanterna
	for p in [Vector3(CORR_X1 - 0.6, 0.9, -8.0), Vector3(CORR_X0 + 0.7, 1.7, -11.0), Vector3(CORR_X1 - 0.7, 1.2, -13.4)]:
		var s: Node3D = Sombra.new()
		add_child(s)
		s.setup(0.42, false)
		s.position = p
		shadows.append({"n": s, "home": p, "gone": 0.0})


func _lights() -> void:
	for p in [Vector3(OX - 0.5, H - 1.4, 0.6), Vector3(OX + 4.0, H - 0.4, -2.0), Vector3((CORR_X0 + CORR_X1) / 2, H - 0.4, -10.0)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color("#ffd6a0")
		l.light_energy = 0.0
		l.omni_range = 11.0
		l.omni_attenuation = 1.3
		l.shadow_enabled = true
		add_child(l)
		house_lights.append(l)
		var bm := U.glow(Color("#fff1d6"), 0.0)
		var b := U.add(self, U.sph(0.12, 12, 10), bm, p + Vector3(0, 0.25, 0))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulbs.append(bm)
	# luzinha fria da lua entrando pela janela da sala
	var moon := SpotLight3D.new()
	moon.light_color = Color("#9fb4e8")
	moon.light_energy = 6.0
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
	mom.position = MOM_HOME
	mom.rotation.y = mom_yaw
	mom.play("Idle_Lantern")
	# lanterna na mão direita
	var att := BoneAttachment3D.new()
	att.bone_name = "RightHand"
	mom.skel.add_child(att)
	lantern = Node3D.new()
	att.add_child(lantern)
	lantern.scale = Vector3.ONE / Human.K
	var lm := U.model(lantern, "Lantern_01", Vector3(0, -0.36, 0.05), 0.42)
	lm.rotation.x = 0.0
	lantern_light = OmniLight3D.new()
	lantern_light.position = Vector3(0, -0.15, 0.05)
	lantern_light.light_color = Color("#ffb766")
	lantern_light.light_energy = 2.2
	lantern_light.omni_range = 7.5
	lantern_light.omni_attenuation = 1.4
	lantern_light.shadow_enabled = true
	lantern.add_child(lantern_light)
	var flame := U.add(lantern, U.sph(0.04, 8, 6), U.glow(Color("#ffcf7a"), 6.0), Vector3(0, -0.2, 0.05))
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- história
## Chamado quando o herói sai do quarto.
func enter() -> void:
	G.phase = "casa"
	main.player.global_position = ENTRY
	main.player.velocity = Vector3.ZERO
	main.player.yaw = -PI / 2
	main.player.body.rotation.y = -PI / 2
	main.cam_yaw = PI / 2 - 0.35
	main.cam_pitch = 0.32
	main.cam_box = Rect2(SALA.position.x + 0.4, SALA.position.y + 0.4, SALA.size.x - 0.8, SALA.size.y - 0.8)
	main.cam_center = Vector3(OX, 0, 0)
	main.snap_camera()
	main.dark_room(0.45)
	main.ui.set_obj("Fale com a mamãe")
	main.marker_pts = [MOM_HOME + Vector3(0, 2.9, 0)]
	Sfx.music("calm")
	main.after(0.8, func(): main.say("{n}", "A casa toda está escura... Mamãe?", 2.6))
	main.after(3.6, func(): main.say("Mamãe", "{n}? Tô aqui na sala, filho. Vem cá." if G.hero.gender == "Menino" else "{n}? Tô aqui na sala, filha. Vem cá.", 3.0))


func can_talk() -> bool:
	return G.phase == "casa" and not talked


func talk() -> void:
	talked = true
	G.phase = "cutscene"
	main.marker_pts = []
	main.ui.set_obj("")
	_face_each_other()
	mom.play("Idle_Talking")
	var filho := "filho" if G.hero.gender == "Menino" else "filha"
	var M := "Mamãe"
	main.say(M, "A luz da casa inteira caiu. Ouvi um barulhão no seu quarto... você está bem?", 3.6)
	main.say("{n}", "Mãe, eu enfrentei a Sombra! Com braços mecânicos e tudo! Ela agora mora no armário.", 3.8)
	main.say(M, "Uau. Que orgulho de você, %s." % filho, 2.6)
	main.say(M, "Quer saber um segredo? Desde pequena eu morro de medo do corredor do porão.", 3.8)
	main.say(M, "E a caixa de luz fica lá no fundo, bem no escuro.", 3.0)
	main.say("{n}", "Eu vou com você! Eu ataco o escuro com os meus braços!", 3.2)
	main.say(M, "Obrigada, meu amor. Mas dessa vez quem vai sou eu. Sozinha.", 3.4)
	main.say(M, "Você enfrentou o seu medo hoje. Agora é a minha vez de enfrentar o meu.", 3.6)
	main.say(M, "Fica aqui e me espera, tá? Eu já volto.", 2.6, func():
		mom.play("Walk")
		_walk([Vector3(OX - 4.8, 0, -3.6), Vector3(OX - 4.8, 0, -8.0)], 1.35, _scared_stop))
	main.cam_focus = mom


func _scared_stop() -> void:
	# no meio do corredor ela para... o medo aperta
	mom.play("Idle_Lantern", 0.4)
	shake = 1.0
	Sfx.play("spider", 0.7)
	main.say("Mamãe", "Ai... tá muito escuro aqui. Meu coração tá disparado.", 3.0)
	main.say("Mamãe", "Respira... um... dois... três.", 3.0, func():
		shake = 0.0
		lantern_light.light_energy = 3.2)
	main.say("Mamãe", "Ter medo tudo bem. Eu só não vou deixar o medo mandar em mim.", 3.6, func():
		mom.play("Walk")
		_walk([Vector3(OX - 4.8, 0, -13.2)], 1.5, _fix_power))


func _fix_power() -> void:
	mom.play("Interact", 0.3)
	main.after(1.0, func():
		Sfx.play("door")
		lever.rotation.x = -1.1
		fuse_led.albedo_color = Color("#34c759")
		fuse_led.emission = Color("#34c759"))
	main.after(1.6, func():
		lights_k = 0.001
		Sfx.play("win")
		main.flash(Color("#fff3d6"), 0.5)
		main.dark_room(1.1)
		mom.play("Yes", 0.3)
		main.say("Mamãe", "CONSEGUI! A luz voltou!", 2.4))
	main.after(4.4, func():
		mom.play("Walk")
		_walk([Vector3(OX - 4.8, 0, -3.6), main.player.global_position + Vector3(-1.6, 0, -0.4)], 1.6, _back))


func _back() -> void:
	main.cam_focus = null
	_face_each_other()
	mom.play("Idle_Talking", 0.4)
	main.say("Mamãe", "Viu? Eu tive medo o caminho inteiro. Mas fui mesmo assim.", 3.4)
	main.say("{n}", "Mãe, você foi muito corajosa! E sozinha!", 2.8)
	main.say("Mamãe", "Coragem não é não ter medo. É sentir o medo e ir mesmo assim.", 3.8)
	main.say("{n}", "Quando eu crescer, quero ser corajoso igual a você." if G.hero.gender == "Menino" else "Quando eu crescer, quero ser corajosa igual a você.", 3.2)
	main.say("Mamãe", "E eu quero ser corajosa igual a você. Agora, cama!", 3.0, func():
		mom.play("Idle_FoldArms", 0.4)
		done = true
		main.finish_phase())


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


# ---------------------------------------------------------------- todo quadro
func update(dt: float) -> void:
	if path.size() > 0:
		var tgt: Vector3 = path[0]
		var d := Vector3(tgt.x - mom_pos.x, 0, tgt.z - mom_pos.z)
		if d.length() < 0.08:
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
			mom.ap.speed_scale = walk_speed / 1.7
	mom.position = mom_pos
	mom.rotation.y = G.lerp_ang(mom.rotation.y, mom_yaw, minf(1.0, dt * 8.0))
	mom.head_turn = 0.0
	mom.tick(dt)
	# a lanterna treme um pouquinho (e mais quando ela está com medo)
	var fl := 0.92 + sin(G.time * 23.0) * 0.04 + sin(G.time * 7.3) * 0.04 - shake * randf() * 0.35
	lantern_light.light_energy = (2.6 if shake <= 0.0 else 1.8) * fl
	# sombrinhas fogem da luz da lanterna
	for s in shadows:
		var n: Node3D = s.n
		var dl := n.global_position.distance_to(mom.global_position + Vector3(0, 1.2, 0))
		if dl < 3.2 and talked:
			s.gone = minf(1.0, s.gone + dt * 1.2)
		var home: Vector3 = s.home
		n.position = home + Vector3(sin(G.time * 1.3 + home.z) * 0.15, sin(G.time * 2.0 + home.x) * 0.1, 0) + Vector3(0, s.gone * 2.5, -s.gone * 1.5)
		n.scale = Vector3.ONE * maxf(0.01, 1.0 - s.gone)
		n.visible = s.gone < 0.99
		n.animate_wisps(3.0)
	# luzes da casa acendendo
	if lights_k > 0.0:
		lights_k = minf(1.0, lights_k + dt * 1.5)
		for i in house_lights.size():
			house_lights[i].light_energy = 2.4 * lights_k * (1.0 if randf() > 0.06 or lights_k >= 1.0 else 0.3)
			bulbs[i].emission_energy_multiplier = 4.0 * lights_k
		for s in shadows:
			s.gone = 1.0
