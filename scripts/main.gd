extends Node3D
## O CÉREBRO DO JOGO: monta tudo, cuida da câmera, dos controles e da história dos 3 níveis.
##   Nível 1: A Carta Misteriosa (carta, pacote, primeiro braço, torres)
##   Nível 2: Olhos no Escuro (furtividade: Olhudos, Aranhas de Meia, 3 pilhas nos lugares altos)
##   Nível 3: A Sombra Debaixo da Cama (chefe: acender luzes, pisão, Trovãozinho)

const Room := preload("res://scripts/room.gd")
const Player := preload("res://scripts/player.gd")
const UI := preload("res://scripts/ui.gd")
const Olhudo := preload("res://scripts/olhudo.gd")
const Aranha := preload("res://scripts/aranha.gd")
const Sombra := preload("res://scripts/sombra.gd")
const Trovao := preload("res://scripts/trovao.gd")

const SHOP := [
	{"id": "jump2", "icon": "2x", "col": Color("#3ee6e0"), "name": "Braço Mola", "price": 15, "desc": "Pulo duplo! Aperte pular de novo no ar."},
	{"id": "arm2", "icon": "+1", "col": Color("#ff9f4a"), "name": "Segundo Braço", "price": 25, "desc": "Mais um braço nas costas: golpes com o dobro de força."},
	{"id": "hook", "icon": "G", "col": Color("#ffd23f"), "name": "Braço Gancho", "price": 20, "desc": "Pule perto de um gancho dourado e SEGURE {pular}: o braço agarra e você balança até lugares altos."},
	{"id": "grab", "icon": "P", "col": Color("#b8f5c0"), "name": "Braço Pegador", "price": 20, "desc": "Pegue brinquedos ({usar}) e lance nos inimigos ({braco})."},
	{"id": "heart", "icon": "<3", "col": Color("#ff4d6d"), "name": "Coração Extra", "price": 12, "desc": "+1 coração de vida. Dá pra comprar 2 vezes.", "max": 2},
	{"id": "magnet", "icon": "M", "col": Color("#c9d3e6"), "name": "Ímã de Moedas", "price": 10, "desc": "As moedas perto de você vêm sozinhas."},
]

var env: Environment
var room: Node3D
var player: CharacterBody3D
var ui: CanvasLayer
var cam_pivot: Node3D
var cam_q: PhysicsShapeQueryParameters3D
var cam_dist := 7.0     # distância desejada da câmera
var cam_len := 7.0      # distância de verdade (encurta se tiver parede atrás)
var camera: Camera3D
var cam_yaw := 0.0
var cam_pitch := 0.36
var last_drag := -99.0
var drag := {}
var shake := 0.0

var coins: Array = []
var coin_mesh: CylinderMesh
var coin_mat: StandardMaterial3D
var coin_mm: MultiMesh          # todas as moedas num desenho só
var parts: Array = []
var dusts: Array = []          # poeira do pouso
var dust_m: StandardMaterial3D
var dust_mesh: QuadMesh
var towers: Array = []
var debris: Array = []
var grabs: Array = []
var hold_obj = null
var rings: Array = []
var pilhas: Array = []
var hearts_up: Array = []
var olhudos: Array = []
var spiders: Array = []
var minions: Array = []
var boss: Node3D
var trovao: Node3D
var markers: Array[MeshInstance3D] = []
var marker_pts: Array = []
var pkg: Node3D
var pkg_lid: Node3D
var pkg_s := {"y": 6.0, "vy": 0.0, "landed": false, "lid_v": null, "pos": Vector3(0.5, 0, 1.2)}
var beam: MeshInstance3D
var beam_m: StandardMaterial3D
var slam_ring: MeshInstance3D
var slam_m: StandardMaterial3D
var inter: Array = []
var casa: Node3D
var lab: Node3D = null        # laboratório da Mestra (fase bônus), criado quando a gente chega lá
var torre: Node3D = null      # chefe 2: a Torre do Vento (medo de altura)
var mestras: Node3D              # Cartas das Mestras (perguntas que liberam poderes especiais)
var cam_box := Rect2(-G.RX + 0.35, -G.RZ + 0.35, G.RX * 2 - 0.7, G.RZ * 2 - 0.7)
var cam_center := Vector3(0, 0, 1.667)
var cam_focus: Node3D = null
var cam_ref_y := 0.0           # altura do "chão" que a câmera segue (num pulo ela não sobe junto: mais suave e não bate no teto)
var cam_orbit := Vector3.INF   # centro de uma torre: subindo em volta dela, a câmera fica do lado de fora olhando para ela
var cam_auto_p := 0.0        # inclinação que a câmera ajusta sozinha (teto baixo, canto apertado)
var cam_auto_target := 0.0
var cam_turn := 0.0          # quanto ela ainda quer girar sozinha para achar um lado livre
var cam_probe_t := 0.0
var cam_yaw_mine := 0.0     # o último giro que a própria câmera deixou (para saber se alguém mudou de fora)
var cam_area: Node = null    # parte do mundo que está sendo desenhada (para apagar o que tapa o herói)
var fade_list: Array = []    # desenhos que podem ficar transparentes na frente da câmera
var faded := {}              # desenho -> quanto está apagado agora
var fade_t := 0.0
var fade_hides := false      # no site: esconde em vez de deixar transparente
var once := {}
var timers: Array = []
var dq: Array = []
var d_cur = null
var d_t := 0.0
var d_shown := 0.0          # quantas letras da fala já apareceram (máquina de escrever)
var d_len := 0
var d_age := 0.0
var d_blip := 0
var d_radio := false
var talk_auto := false      # testes: as falas passam sozinhas, como antigamente
const TYPE_CPS := 42.0      # letras por segundo
var sneak_toggle := false
var shop_prev := "explore"
var shop_return: Callable
var pow_cb: Callable
var tv_t := 0.0
var tv_cd := 0.0
var tv_shown := false
var door_talk_cd := 0.0
var hint_cd := 0.0
var alarm_lvl := 0
var stats := {"found": 0, "foes": 0, "takedowns": 0}
var arm_alt := 0
var lamp_t := {"L1": 0.0, "L2": 0.0, "L3": 0.0}
var lamp_cd := {"L1": 0.0, "L2": 0.0, "L3": 0.0}
var ambient_k := 1.0
var fill: DirectionalLight3D      # luz de preenchimento que acompanha a câmera
var refl_sky: ProceduralSkyMaterial   # o que o metal e o verniz refletem
var test_move := Vector2.ZERO   # usado só pelo teste automático
var test_jump_hold := false     # teste: "segurando" o pulo


func _ready() -> void:
	G.main = self
	G.boxes.clear()
	G.level = 0
	G.phase = "menu"
	G.coins = 0
	G.xp = 0
	G.hero_lv = 1
	G.max_hearts = 5
	G.hearts = 5
	G.has_arm = false
	G.up = {}
	G.bonuses = {}
	G.cards = {}
	G.powers = []
	G.power = ""
	G.time = 0.0
	_input_map()
	_environment()
	room = Room.new()
	add_child(room)
	G.room = room
	player = Player.new()
	add_child(player)
	G.player = player
	player.global_position = Vector3(-1.5, 0, 2.6)
	_camera()
	ui = UI.new()
	add_child(ui)
	G.ui = ui
	ui.start_pressed.connect(start_game)
	ui.look_changed.connect(func(): player.apply_look())
	_objects()
	_enemies()
	casa = load("res://scripts/casa.gd").new()
	add_child(casa)
	casa.build(self)
	mestras = load("res://scripts/mestras.gd").new()
	add_child(mestras)
	mestras.build(self)
	_interactions()
	inter.append_array(mestras.inters())
	apply_quality()
	set_mood("quarto")
	set_area("quarto")
	tune_shadows(self)
	Sfx.music("")


# ---------------------------------------------------------------- controles
func _key(action: String, keys: Array, pads := [], axes := [], dead := 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, dead)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in pads:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)
	for a in axes:
		var m := InputEventJoypadMotion.new()
		m.axis = a[0]
		m.axis_value = a[1]
		InputMap.action_add_event(action, m)


func _input_map() -> void:
	_key("frente", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_key("tras", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_key("esquerda", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_key("direita", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_key("cam_esq", [KEY_Z], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_key("cam_dir", [KEY_X], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_key("cam_cima", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_key("cam_baixo", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_key("pular", [KEY_SPACE], [JOY_BUTTON_A])
	# Usar no F (o E fica colado no W e ativava sem querer); o gancho agora é segurar o Pular
	_key("usar", [KEY_F], [JOY_BUTTON_Y])
	_key("braco", [KEY_J, KEY_K], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER])
	_key("agachar", [KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER])
	_key("agachar_fixo", [KEY_C], [JOY_BUTTON_B])
	_key("oficina", [KEY_O], [JOY_BUTTON_BACK])
	_key("poder", [KEY_Q, KEY_L], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], 0.4)
	_key("trocar_poder", [KEY_TAB, KEY_R], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_TRIGGER_LEFT, 1.0]], 0.4)
	_key("graficos", [KEY_G], [])
	_key("som", [KEY_M], [])
	_key("ok", [KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_START])
	# janelas: o Godot não vem com botão do controle para confirmar
	_key("ui_accept", [], [JOY_BUTTON_A])


## Os gatilhos (L2/R2) chegam como eixo, com vários avisos enquanto o dedo aperta: só o primeiro vale.
var trig_on := {"poder": false, "trocar_poder": false}


func _trigger(e: InputEventJoypadMotion) -> void:
	for a in trig_on:
		if not e.is_action(a):
			continue
		var on := e.is_action_pressed(a)
		if on and not trig_on[a] and not reading():
			if a == "poder":
				player.use_power()
			elif not G.paused():
				cycle_power()
		trig_on[a] = on


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion:
		_trigger(e)
		return
	# pausa: Options no controle, P ou Esc no teclado
	if ((e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START) \
			or (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_P, KEY_ESCAPE])) and ui.can_pause():
		ui.open_pause()
		get_viewport().set_input_as_handled()
		return
	# lendo uma fala: qualquer botão principal (pular, usar, braço, Enter, clique, toque) passa a fala
	if reading() and not G.paused():
		var go := false
		if e is InputEventKey or e is InputEventJoypadButton:
			go = e.is_action_pressed("pular") or e.is_action_pressed("usar") or e.is_action_pressed("braco") or e.is_action_pressed("ok")
		elif e is InputEventMouseButton:
			go = e.pressed and e.button_index == MOUSE_BUTTON_LEFT
		elif e is InputEventScreenTouch:
			go = e.pressed
		if go:
			advance_talk()
			get_viewport().set_input_as_handled()
			return
	if e is InputEventKey or e is InputEventJoypadButton:
		if e.is_action_pressed("pular"):
			if G.phase == "menu":
				return
			player.jump_press()
		if e.is_action_pressed("usar"):
			interact()
		if e.is_action_pressed("braco"):
			attack()
		if e.is_action_pressed("poder"):
			player.use_power()
		if e.is_action_pressed("trocar_poder"):
			cycle_power()
		if e.is_action_pressed("agachar_fixo"):
			if G.phase == "shop" and e is InputEventJoypadButton:
				close_shop()      # Bola = voltar
			elif not G.paused():
				toggle_sneak()
		if e.is_action_pressed("oficina"):
			if G.phase == "shop":
				close_shop()
			else:
				open_shop()
		if e.is_action_pressed("graficos"):
			cycle_quality()
		if e.is_action_pressed("som"):
			ui._toggle_sound()
		if e.is_action_pressed("ok"):
			if G.phase == "menu":
				start_game()
			elif G.phase == "letter":
				letter_ok()
			elif G.phase == "power":
				power_ok()
			elif d_cur != null:
				advance_talk()
	# câmera: arrastar com o mouse ou com o dedo; toque rápido = braço
	if e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag = {"id": -10, "p": e.position, "s": e.position, "t": G.time}
		elif drag.get("id", 0) == -10:
			if e.position.distance_to(drag.s) < 8 and G.time - drag.t < 0.35:
				attack()
			drag = {}
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and drag.get("id", 0) == -10:
		_rotate_cam(e.relative)
	elif e is InputEventScreenTouch:
		if e.pressed and drag.is_empty():
			drag = {"id": e.index, "p": e.position, "s": e.position, "t": G.time}
		elif not e.pressed and drag.get("id", -99) == e.index:
			if e.position.distance_to(drag.s) < 12 and G.time - drag.t < 0.35:
				attack()
			drag = {}
	elif e is InputEventScreenDrag and drag.get("id", -99) == e.index:
		_rotate_cam(e.relative * 1.3)


func _rotate_cam(rel: Vector2) -> void:
	if G.phase == "menu":
		return
	if rel.length() > 1.0:
		last_drag = G.time
	cam_yaw -= rel.x * 0.007
	cam_pitch = clampf(cam_pitch + rel.y * 0.005, -0.1, 1.2)


## Troca o poder escolhido (Impulso → Lanterna → Escudo).
func cycle_power() -> void:
	if G.powers.size() < 2:
		return
	var i := G.powers.find(G.power)
	G.power = G.powers[(i + 1) % G.powers.size()]
	Sfx.play("coin")
	toast("Poder: " + G.POWER_INFO[G.power].name, 1.0)


## Aprende um poder novo (no laboratório da Mestra).
func learn_power(p: String) -> void:
	if not p in G.powers:
		G.powers.append(p)
	G.power = p
	ui.show_powers(true)


func on_power(p: String) -> void:
	if lab != null:
		lab.on_power(p)


func dash_tick(pos: Vector3, dir: Vector3) -> void:
	if lab != null:
		lab.dash_tick(pos, dir)


func toggle_sneak() -> void:
	sneak_toggle = not sneak_toggle
	ui.set_sneak_btn(sneak_toggle)
	toast("Agachado: andando escondido" if sneak_toggle else "Em pé", 1.0)


# ---------------------------------------------------------------- ambiente e qualidade gráfica
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#120c2c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#56608a")
	env.ambient_light_energy = 0.55
	# "céu" só para os reflexos: sem ele, metal (braços, bancada, maçanetas) refletia o fundo escuro e ficava preto
	refl_sky = ProceduralSkyMaterial.new()
	refl_sky.sky_top_color = Color("#6d7590")
	refl_sky.sky_horizon_color = Color("#a49c98")
	refl_sky.ground_horizon_color = Color("#7a6a5c")
	refl_sky.ground_bottom_color = Color("#3a2e28")
	refl_sky.sun_angle_max = 1.0
	var sky := Sky.new()
	sky.sky_material = refl_sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.55
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 0.8)
	env.set_glow_level(3, 0.5)
	env.set_glow_level(4, 0.3)
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color("#c8ccd8")
	env.volumetric_fog_emission = Color("#1a1040")
	env.volumetric_fog_emission_energy = 0.3
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_length = 30.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.04
	env.sdfgi_use_occlusion = true
	env.sdfgi_min_cell_size = 0.15
	env.sdfgi_cascades = 2
	env.sdfgi_energy = 0.9
	env.sdfgi_bounce_feedback = 0.5
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func apply_quality() -> void:
	var q := G.quality
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus"
	var vp := get_viewport()
	env.glow_enabled = q != "leve"
	env.ssao_enabled = fp and q == "alto"
	env.ssil_enabled = fp and q == "alto"
	env.sdfgi_enabled = fp and q == "alto"
	env.ssr_enabled = fp and q == "alto"
	env.volumetric_fog_enabled = fp and q != "leve"
	env.ambient_light_energy = (0.8 if fp else 0.95) * ambient_k
	_update_fill()
	vp.msaa_3d = Viewport.MSAA_4X if q == "alto" else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if q == "alto" else Viewport.SCREEN_SPACE_AA_FXAA
	# resolução cheia no Alto e no Médio (imagem nítida); só o Leve desenha um pouco menor
	vp.scaling_3d_scale = 1.0 if q != "leve" else 0.85
	vp.positional_shadow_atlas_size = 4096 if q == "alto" else (2048 if q == "medio" else 1024)
	# a lâmpada mais importante ganha um pedaço grande do atlas (no site a sombra na parede ficava "quadriculada")
	vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	RenderingServer.directional_shadow_atlas_set_size(4096 if q == "alto" else (2048 if q == "medio" else 1024), true)
	# sombras das lâmpadas: no Alto todas; no Médio só a luz do teto do quarto; no Leve nenhuma
	for id in room.lamps:
		(room.lamps[id].light as OmniLight3D).shadow_enabled = q == "alto" or (q == "medio" and id == "L3")
	for area in [casa, lab, torre]:
		if area == null:
			continue
		for l in area.find_children("*", "Light3D", true, false):
			if not (l is DirectionalLight3D):
				if not l.has_meta("sombra"):
					l.set_meta("sombra", l.shadow_enabled)
				l.shadow_enabled = bool(l.get_meta("sombra")) and q != "leve"
	var sq := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if q == "alto" else (RenderingServer.SHADOW_QUALITY_SOFT_LOW if q == "medio" else RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.positional_soft_shadow_filter_set_quality(sq)
	RenderingServer.directional_soft_shadow_filter_set_quality(sq)
	room.dust.emitting = q != "leve"
	room.dust.visible = q != "leve"
	ui.set_quality_label(q)


## Ajuste automático: se o computador não der conta (menos de ~40 quadros por segundo),
## baixa os gráficos um degrau (no máximo duas vezes) para o jogo ficar suave.
var perf_t := 0.0
var perf_n := 0
var perf_auto := 0
var perf_off := false      # a pessoa escolheu os gráficos na mão (ou é teste): não mexe
var perf_wait := 4.0
func _watch_fps(raw_dt: float) -> void:
	if perf_off or perf_auto >= 2 or G.quality == "leve" or G.paused() or G.phase == "menu":
		perf_t = 0.0
		perf_n = 0
		return
	if perf_wait > 0.0:
		perf_wait -= raw_dt       # os primeiros segundos sempre engasgam um pouco (carregando)
		return
	perf_t += raw_dt
	perf_n += 1
	if perf_t < 5.0:
		return
	var fps := perf_n / perf_t
	perf_t = 0.0
	perf_n = 0
	if fps < (28.0 if OS.has_feature("web") else 40.0):
		G.quality = "medio" if G.quality == "alto" else "leve"
		perf_auto += 1
		perf_wait = 3.0
		apply_quality()
		G.save_quality()
		toast("Gráficos ajustados para o jogo ficar mais suave", 2.4)


func cycle_quality() -> void:
	perf_off = true
	G.quality = {"alto": "medio", "medio": "leve", "leve": "alto"}[G.quality]
	G.save_quality()
	apply_quality()
	toast({"alto": "Gráficos: ALTO", "medio": "Gráficos: MÉDIO", "leve": "Gráficos: LEVE (mais rápido)"}[G.quality], 1.6)


## Coloca a câmera direto atrás do herói (sem deslizar), usado ao trocar de lugar.
func snap_camera() -> void:
	cam_pivot.global_position = player.global_position + Vector3(0, 1.75, 0)
	cam_pivot.rotation = Vector3(-cam_pitch, cam_yaw, 0)
	cam_ref_y = player.global_position.y
	# já mede a parede atrás: depois de mudar de lugar, a câmera não aparece nem um quadro fora da casa
	cam_turn = 0.0
	cam_auto_p = 0.0
	cam_auto_target = 0.0
	cam_yaw_mine = cam_yaw
	if cam_q != null and is_inside_tree():
		cam_q.transform = Transform3D(Basis.IDENTITY, cam_pivot.global_position)
		cam_q.motion = cam_pivot.global_transform.basis.z * cam_dist
		var hit_r := get_world_3d().direct_space_state.cast_motion(cam_q)
		cam_len = cam_dist * (hit_r[0] if hit_r.size() > 0 else 1.0)
		camera.position = Vector3(0, 0, cam_len)


## Clima de luz de cada momento. Luz natural: a lua fria pela janela, abajures quentes,
## e o escuro nunca a ponto de não enxergar o caminho.
var mood := ""
func set_mood(m: String) -> void:
	mood = m
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus"
	var amb_k := 1.0
	var amb := Color("#6a6f86")
	var moon := 2.2
	var night := 1.4
	var expo := 1.45
	var fog := Color("#0d0c14")
	match m:
		"quarto":          # noite tranquila: luz do teto fraquinha, luminária e abajur acesos
			amb = Color("#8f8794")
			amb_k = 1.4
			moon = 1.2
			expo = 1.4
		"apagao":          # sem pilhas: só a lua e a luz de tomada
			amb = Color("#55618c")
			amb_k = 1.3
			moon = 2.0
			night = 1.2
			expo = 1.6
		"sombra":          # a Sombra apagou tudo
			amb = Color("#5a5384")
			amb_k = 1.0
			moon = 1.9
			night = 0.0
			expo = 1.6
			fog = Color("#140c24")
		"vitoria":
			amb = Color("#8f8696")
			amb_k = 1.25
			moon = 1.6
			expo = 1.3
		"casa_escura":
			amb = Color("#4f5a80")
			amb_k = 0.9
			moon = 0.0
			night = 0.0
			expo = 1.55
		"casa_acesa":
			amb = Color("#9a8e86")
			amb_k = 1.2
			moon = 0.0
			night = 0.0
			expo = 1.3
		"torre":           # terraço à noite: luar frio e as luzes da cidade lá embaixo
			amb = Color("#5d6996")
			amb_k = 1.2
			moon = 0.0
			night = 0.0
			expo = 1.45
		"lab":
			amb = Color("#8c95a6")
			amb_k = 1.3
			moon = 0.0
			night = 0.0
			expo = 1.25
	ambient_k = amb_k
	env.ambient_light_color = amb
	env.ambient_light_energy = (0.8 if fp else 0.95) * amb_k
	_update_fill()
	env.tonemap_exposure = expo
	env.volumetric_fog_emission = fog
	room.moon.light_energy = moon
	room.nightlight.light_energy = night
	if m == "quarto":
		room.set_lamp("L1", true)
		room.set_lamp("L2", true)
		room.set_lamp("L3", true, 0.55)


func _update_fill() -> void:
	if fill == null:
		return
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus"
	var gi := fp and G.quality == "alto"      # com GI (Forward+ Alto) a luz rebatida já faz esse papel
	fill.light_energy = (0.12 if gi else 0.34) * ambient_k
	if refl_sky != null:
		refl_sky.energy_multiplier = 0.45 * ambient_k
	if coin_mat != null:
		# no site o ouro não tem o que refletir e ficava marrom: brilha um pouco mais
		coin_mat.emission_energy_multiplier = 0.4 if fp else 1.1


# ---------------------------------------------------------------- câmera
func _camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	# a câmera só bate em paredes e móveis grandes (camada 1); móveis pequenos não fazem ela pular
	var sh := SphereShape3D.new()
	sh.radius = 0.3
	cam_q = PhysicsShapeQueryParameters3D.new()
	cam_q.shape = sh
	cam_q.collision_mask = 1
	cam_q.exclude = [player.get_rid()]
	camera = Camera3D.new()
	camera.fov = 58
	camera.near = 0.08
	camera.far = 60
	cam_pivot.add_child(camera)
	camera.current = true
	# luz de preenchimento: sem luz rebatida (no site e no Médio/Leve não tem GI), o lado das coisas
	# que fica de costas para as lâmpadas virava uma mancha preta (o herói visto de trás, os móveis da casa).
	# Uma luz fraquinha, sem sombra e sem brilho, vinda da câmera, mostra esse lado.
	fill = DirectionalLight3D.new()
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	fill.light_color = Color("#c4cbec")
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.rotation = Vector3(-0.12, 0, 0)
	camera.add_child(fill)


func _update_camera(dt: float) -> void:
	var pp := player.global_position
	if G.phase == "menu":
		# na criação do herói: câmera de frente, mostrando o personagem à direita
		var a := -0.45 + sin(G.time * 0.4) * 0.12
		player.yaw = a
		player.body.rotation.y = a
		var narrow := get_viewport().get_visible_rect().size.aspect() < 1.0
		var d := 4.6 if narrow else 3.8
		var cp := Vector3(pp.x + sin(a) * d, 2.6 if narrow else 1.9, pp.z + cos(a) * d)
		var tgt := Vector3(pp.x, 0.4 if narrow else 1.2, pp.z)
		if not narrow:
			var rx := cos(a)
			var rz := -sin(a)
			tgt.x -= rx * 1.3
			tgt.z -= rz * 1.3
		cam_len = 0.0
		camera.position = Vector3.ZERO
		cam_pivot.global_position = cp
		cam_pivot.look_at(tgt)
		cam_pivot.rotation.z = 0.0
		return
	# alguém mudou a câmera de fora (cena, foto, mudança de lugar): esquece o giro automático pendente
	if absf(cam_yaw - cam_yaw_mine) > 0.001:
		cam_turn = 0.0
		cam_auto_p = 0.0
		cam_auto_target = 0.0
	var aspect := get_viewport().get_visible_rect().size.aspect()
	# celular deitado: tela pequena, a câmera chega mais perto para o herói não ficar minúsculo
	var dist := 8.6 if aspect < 1.0 else (5.0 if G.phone else 7.0)
	# a altura que a câmera segue só muda quando o herói pisa em outro lugar (ou cai / sobe muito):
	# pular não sacode a câmera para cima e para baixo, e ela não bate no teto baixo da casa
	if player.on_ground or player.climb != null or player.hang != null or player.zip != null:
		cam_ref_y = lerpf(cam_ref_y, pp.y, minf(1.0, dt * 7.0))
	elif pp.y < cam_ref_y - 0.3:
		cam_ref_y = lerpf(cam_ref_y, pp.y + 0.3, minf(1.0, dt * 9.0))
	elif pp.y > cam_ref_y + 1.6:
		cam_ref_y = lerpf(cam_ref_y, pp.y - 1.6, minf(1.0, dt * 6.0))
	var tgt2 := Vector3(pp.x, cam_ref_y + 1.75, pp.z)
	if cam_focus != null:
		var fp := cam_focus.global_position
		tgt2 = Vector3(fp.x, fp.y + 1.9, fp.z)
	var rs := Vector2(Input.get_axis("cam_esq", "cam_dir"), Input.get_axis("cam_cima", "cam_baixo"))
	if rs.length() > 0.15:
		cam_yaw -= rs.x * dt * 2.6
		cam_pitch = clampf(cam_pitch + rs.y * dt * 1.6, -0.1, 1.2)
		last_drag = G.time
	var manual := G.time - last_drag < 1.6
	var busy := G.paused() or cam_focus != null
	# 0) subindo a torre: a câmera fica do lado de fora da espiral, um pouco atrás, mostrando o próximo degrau
	#    (seguindo as costas do herói ela entrava na coluna e batia nas plataformas de cima)
	var orbit := cam_orbit != Vector3.INF and not manual and not busy
	if orbit:
		var off := Vector2(pp.x - cam_orbit.x, pp.z - cam_orbit.z)
		if off.length() > 1.2:
			cam_yaw = lerp_angle(cam_yaw, atan2(off.x, off.y) - 0.5, minf(1.0, dt * 2.2))
			cam_turn = 0.0
		else:
			orbit = false
	# 1) anda atrás do herói: quando ele anda (e ninguém está mexendo na câmera) ela vai para as costas dele
	if not orbit and not manual and not busy and player.spd > 0.3 and player.climb == null and player.hang == null and player.zip == null:
		# só quando ele anda mais ou menos para a frente: andando de lado (ou vindo para a câmera)
		# ela fica parada, senão segurar "direita" fazia o herói andar em círculo
		# (mas se a câmera já está apertada contra uma parede, ela gira para sair do aperto)
		var behind: float = player.yaw + PI
		var diff := wrapf(behind - cam_yaw, -PI, PI)
		var k := cos(diff)
		var squeezed := cam_len < 3.6
		if squeezed and absf(diff) < 2.3:
			k = maxf(k, 0.7)
		if k > 0.25:
			cam_yaw += diff * minf(1.0, dt * 0.8 * player.spd * k)
		elif squeezed and cam_len < 2.9:
			# vindo na direção da câmera encostada na parede: ela dá a volta pelo lado
			cam_yaw += signf(diff) * dt * 1.3
	# 2) parede ou teto atrás: procura um lado livre (gira e/ou inclina um pouco) em vez de grudar no herói
	cam_probe_t -= dt
	if cam_probe_t <= 0.0:
		cam_probe_t = 0.12
		_probe_camera(tgt2, dist, manual)
	if not manual and not G.paused() and not orbit:
		# (também nas cenas: se a mamãe entra no corredor, a câmera gira para não ficar atrás da parede)
		var step := cam_turn * minf(1.0, dt * 2.2)
		cam_yaw += step
		cam_turn -= step
	cam_auto_p = lerpf(cam_auto_p, cam_auto_target, minf(1.0, dt * 2.5))
	# 3) bem perto do herói (canto apertado): olha um pouco mais de cima, para ver o caminho
	var close_k: float = clampf((2.8 - cam_len) / 2.0, 0.0, 1.0)
	var pitch := clampf(cam_pitch + cam_auto_p + close_k * 0.3, -0.08, 1.25)
	cam_dist = lerpf(cam_dist, dist, minf(1.0, dt * 4.0))
	cam_pivot.global_position = cam_pivot.global_position.lerp(tgt2, minf(1.0, dt * 10.0))
	cam_pivot.rotation = Vector3(-pitch, cam_yaw, sin(G.time * 3.1) * 0.1 * minf(1.0, player.dizzy_t))    # tonto: a câmera balança
	if shake > 0.0:
		shake -= dt
		cam_pivot.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.4
	# parede atrás: a câmera chega perto rápido (sem atravessar) e volta devagar (sem dar pulo)
	cam_q.transform = Transform3D(Basis.IDENTITY, cam_pivot.global_position)
	cam_q.motion = cam_pivot.global_transform.basis.z * cam_dist
	var hit_r := get_world_3d().direct_space_state.cast_motion(cam_q)
	var hit := cam_dist * (hit_r[0] if hit_r.size() > 0 else 1.0)
	if hit < cam_len:
		cam_len = minf(lerpf(cam_len, hit, minf(1.0, dt * 18.0)), hit + 0.2)
	else:
		cam_len = lerpf(cam_len, hit, minf(1.0, dt * 2.5))
	_update_fade(dt)
	camera.position = Vector3(0, 0, cam_len)
	player.cam_yaw = cam_yaw
	cam_yaw_mine = cam_yaw


func _cam_free(yaw: float, pitch: float, from: Vector3, dist: float) -> float:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist, 1)
	q.exclude = [player.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return dist if r.is_empty() else maxf(0.0, from.distance_to(r.position) - 0.3)


func _probe_camera(from: Vector3, dist: float, manual: bool) -> void:
	var p0 := clampf(cam_pitch + cam_auto_p, -0.08, 1.25)
	var base := _cam_free(cam_yaw, p0, from, dist)
	if base >= dist * 0.8:
		# espaço de sobra: volta devagar para a inclinação escolhida
		cam_auto_target = 0.0 if _cam_free(cam_yaw, cam_pitch, from, dist) >= dist * 0.8 else cam_auto_p
		cam_turn = 0.0
		return
	var best_s := base
	var best_y := 0.0
	var best_p := cam_auto_p
	var yaws := [0.0] if manual else [0.0, -0.45, 0.45, -0.9, 0.9, -1.4, 1.4]
	for oy in yaws:
		for op in [-0.45, -0.25, 0.0, 0.3]:
			var pt := clampf(cam_pitch + op, -0.08, 1.25)
			var f := _cam_free(cam_yaw + oy, pt, from, dist)
			var sc: float = f - absf(oy) * 0.9 - (op * 0.9 if op > 0.0 else -op * 2.2)
			if sc > best_s + 0.35:
				best_s = sc
				best_y = oy
				best_p = op
	cam_turn = best_y
	cam_auto_target = best_p


## O que fica entre a câmera e o herói (lustre, móvel, a mamãe) fica quase transparente.
func _fade_candidates(root: Node, reset := true) -> void:
	fade_hides = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if reset:
		for g in faded.keys():
			if is_instance_valid(g):
				(g as GeometryInstance3D).transparency = 0.0
				(g as GeometryInstance3D).visible = true
		faded.clear()
	fade_list.clear()
	if root == null:
		return
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.has_meta("nofade") or _in_person(gi, root):
			continue      # gente (a mamãe) nunca some: antes a roupa dela sumia e ficava só cabeça e braços
		var bb: AABB = gi.global_transform * gi.get_aabb()
		var big := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		# paredes, chão e teto não entram (são enormes e a câmera nunca fica atrás deles)
		if big < 0.35 or (bb.size.x > 6.0 and bb.size.z > 6.0) or (bb.size.y > 3.5 and maxf(bb.size.x, bb.size.z) > 5.0):
			continue
		fade_list.append(gi)


func _in_person(n: Node, root: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != root:
		if p is Human:
			return true
		p = p.get_parent()
	return false


var fade_refresh := 0.0
func _update_fade(dt: float) -> void:
	fade_refresh -= dt
	if fade_refresh <= 0.0:
		fade_refresh = 3.0      # coisas novas aparecem no caminho (aranhas, brilhos): atualiza a lista
		_fade_candidates(cam_area, false)
	fade_t -= dt
	if fade_t <= 0.0:
		fade_t = 0.1
		var cam := camera.global_position
		# nas cenas a câmera olha para quem está agindo (a mamãe): é ela que não pode ficar tapada
		var pp := player.global_position if cam_focus == null else cam_focus.global_position
		var head := pp + Vector3(0, 1.7, 0)
		var chest := pp + Vector3(0, 1.0, 0)
		var want := {}
		if G.phase != "menu":
			for gi in fade_list:
				if not is_instance_valid(gi):
					continue
				if not gi.is_visible_in_tree() and not faded.has(gi):
					continue
				var bb: AABB = (gi as GeometryInstance3D).global_transform * (gi as GeometryInstance3D).get_aabb()
				if bb.has_point(cam) or (bb.intersects_segment(cam, head) and bb.intersects_segment(cam, chest)):
					want[gi] = true
		for gi in want:
			if not faded.has(gi):
				faded[gi] = 0.0
		for gi in faded.keys():
			if not want.has(gi):
				faded[gi] = -absf(faded[gi])      # negativo = voltando a aparecer
	for gi in faded.keys():
		if not is_instance_valid(gi):
			faded.erase(gi)
			continue
		var v: float = faded[gi]
		if v >= 0.0:
			v = minf(0.75, v + dt * 4.0)
		else:
			v = minf(0.0, v + dt * 3.0)
		var g3 := gi as GeometryInstance3D
		if fade_hides:
			# no site (renderizador de compatibilidade) não existe transparência por objeto: esconde
			g3.visible = absf(v) < 0.35
		else:
			g3.transparency = absf(v)
		if v == 0.0 and faded[gi] < 0.0:
			faded.erase(gi)
			g3.visible = true
		else:
			faded[gi] = v


# ---------------------------------------------------------------- objetos do jogo
func _objects() -> void:
	coin_mesh = U.cyl(0.14, 0.14, 0.028, 32)
	coin_mat = U.mat(Color("#e9b949"), 0.3, 0.7)
	coin_mat.normal_enabled = true
	coin_mat.normal_texture = load("res://assets/mat/Paper001/normal.jpg")
	coin_mat.normal_scale = 0.25
	coin_mat.emission_enabled = true
	coin_mat.emission = Color("#8a5a00")
	coin_mat.emission_energy_multiplier = 0.4
	coin_mm = MultiMesh.new()
	coin_mm.transform_format = MultiMesh.TRANSFORM_3D
	coin_mm.mesh = coin_mesh
	coin_mm.instance_count = 512
	coin_mm.visible_instance_count = 0
	var cmi := MultiMeshInstance3D.new()
	cmi.multimesh = coin_mm
	cmi.material_override = coin_mat
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # sem sombra: virava mancha preta na parede
	add_child(cmi)
	# moedas iniciais: chão e uma trilha pelos lugares altos ensinando o caminho
	for p in [[0,0,3.6],[-1.5,0,-0.6],[2.2,0,-1.8],[-6.8,0,3.6],[5.2,0,-2],[1.6,0,5.2],[-4.5,0,1.5],[4.8,0,2.6],
			[-5.6,1,-5.4],[-4.4,1,-5.4],[-3.3,1,-5.4],[-7.9,1.03,-6.2],[-2.2,2.03,-5.5],[-3.0,3.12,-6.5],[-0.9,3.42,-6.3],[0.7,3.42,-6.3],
			[-6.6,2.64,-6.6],[-5.4,2.64,-6.6],[7.6,1.2,1.4],[8.5,2.0,2.0],[8.6,3.07,4.3],[8.6,4.37,1.6],[8.6,4.37,-0.2],[8.5,3.3,-5.5],[8.5,3.3,-4.3],
			[-0.5,2.6,6.6],[0.4,2.6,6.6],[-1.4,2.6,6.6],[6.75,0.75,0.9],[3.7,1.3,-6.2],[8.5,0.75,-5.6],[-3.3,0.7,5.5]]:
		spawn_coin(p[0], p[1], p[2])
	# torres de blocos (treino do nível 1): blocos com física de verdade
	for p in [[1.8, 3.0], [3.4, 0.2], [-2.2, 2.4]]:
		var cubes: Array = []
		var cols := [Color("#ff5d5d"), Color("#ffd23f"), Color("#4d8dff")]
		for i in 3:
			var rb := _toy_block(cols[i], 0.5)
			rb.global_position = Vector3(p[0] + randf_range(-0.05, 0.05), 0.25 + i * 0.5, p[1])
			rb.rotation.y = randf_range(-0.4, 0.4)
			rb.freeze = true
			cubes.append(rb)
		towers.append({"pos": Vector3(p[0], 0, p[1]), "cubes": cubes, "alive": true, "r": 0.4})
	# pacote
	pkg = Node3D.new()
	add_child(pkg)
	pkg.visible = false
	var card := U.pbr("Paper001", Color("#c99a62"), 0.5)
	card.roughness = 0.9
	var rib := U.glow(Color("#3ee6e0"), 0.6)
	U.add(pkg, U.rbox(0.9, 0.75, 0.9), card, Vector3(0, 0.375, 0))
	U.add(pkg, U.rbox(0.92, 0.77, 0.14), rib, Vector3(0, 0.375, 0))
	U.add(pkg, U.rbox(0.14, 0.77, 0.92), rib, Vector3(0, 0.375, 0))
	pkg_lid = Node3D.new()
	pkg_lid.position.y = 0.75
	pkg.add_child(pkg_lid)
	U.add(pkg_lid, U.rbox(0.98, 0.16, 0.98), card, Vector3(0, 0.08, 0))
	U.add(pkg_lid, U.rbox(1, 0.17, 0.14), rib, Vector3(0, 0.08, 0))
	U.add(pkg_lid, U.rbox(0.14, 0.17, 1), rib, Vector3(0, 0.08, 0))
	for s in [-1, 1]:
		var bow := U.add(pkg_lid, U.torus(0.13, 0.05), rib, Vector3(s * 0.1, 0.25, 0))
		bow.rotation = Vector3(PI / 2, s * 0.6, 0)
	pkg.position = pkg_s.pos
	beam_m = U.additive(Color("#3ee6e0"), 0.0)
	beam = U.add(self, U.cyl(0.5, 0.5, 5, 24), beam_m, Vector3(0.5, 2.5, 1.2), false)
	# brinquedos para pegar e lançar (Braço Pegador)
	_make_grab("bloco", -1.8, 4.6, Color("#ff5d5d"))
	_make_grab("bloco", -1.1, 5.0, Color("#4d8dff"))
	_make_grab("bloco", 5.6, -3.2, Color("#2ecc71"))
	_make_grab("bola", 1.6, -2.8, Color.WHITE)
	_make_grab("bloco", -6.2, -1.8, Color("#ffd23f"))
	_make_grab("travesseiro", -5, 2.6, Color("#ff9ad5"))
	_make_grab("bloco", 6.2, 4.8, Color("#8a4dff"))
	# trilha de 10 ganchos dourados no teto
	var ring_m := U.glow(Color("#c9a34a"), 0.35)
	ring_m.metallic = 0.9
	ring_m.roughness = 0.3
	var rod_m := U.metal(Color("#8a7a5a"), 0.35)
	for p in [[-0.5, 4.5], [-3.0, 2.0], [-4.8, -1.2], [-5.6, -4.2], [-1.0, -3.6], [1.8, -1.8], [4.2, -0.6], [6.4, -3.0], [6.6, 1.4], [3.6, 3.2]]:
		var g := Node3D.new()
		g.position = Vector3(p[0], 5.55, p[1])
		add_child(g)
		var tor := U.add(g, U.torus(0.32, 0.07), ring_m)
		tor.rotation.x = PI / 2
		U.add(g, U.cyl(0.025, 0.025, G.WH - 5.55, 6), rod_m, Vector3(0, (G.WH - 5.55) / 2, 0))
		var gl := U.glow_sprite(g, Color("#ffd23f"), 1.0)
		gl.modulate.a = 0.12
		rings.append({"g": g, "pos": g.position, "glow": gl})
	# moedas no caminho entre ganchos (só alcança balançando)
	for ab in [[0, 1], [1, 2], [2, 3], [5, 6], [6, 7], [8, 9], [9, 0]]:
		var A: Vector3 = rings[ab[0]].pos
		var Bp: Vector3 = rings[ab[1]].pos
		spawn_coin((A.x + Bp.x) / 2, 2.75, (A.z + Bp.z) / 2)
	# pilhas (nível 2)
	for p in [[-0.1, 3.42, -6.4], [-6.3, 2.64, -6.7], [8.55, 3.3, -4.9]]:
		var g := Node3D.new()
		g.position = Vector3(p[0], p[1] + 0.45, p[2])
		add_child(g)
		g.visible = false
		U.add(g, U.cyl(0.16, 0.16, 0.5, 16), U.glow(Color("#5dff7a"), 1.2))
		U.add(g, U.cyl(0.165, 0.165, 0.12, 16), U.mat(Color("#1d1442")), Vector3(0, -0.2, 0))
		U.add(g, U.cyl(0.06, 0.06, 0.08, 10), U.metal(Color("#dddddd")), Vector3(0, 0.29, 0))
		var l := OmniLight3D.new()
		l.light_color = Color("#5dff7a")
		l.light_energy = 1.0
		l.omni_range = 3.0
		g.add_child(l)
		U.glow_sprite(g, Color("#5dff7a"), 1.4)
		pilhas.append({"g": g, "pos": Vector3(p[0], p[1], p[2]), "got": false, "base": p[1] + 0.45})
	# marcadores de objetivo
	for i in 4:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.2
		cone.bottom_radius = 0.0
		cone.height = 0.42
		cone.radial_segments = 4
		var m := U.add(self, cone, U.unshaded(Color("#ffd23f")), Vector3.ZERO, false)
		m.visible = false
		markers.append(m)
	# círculo do pisão da Sombra
	slam_m = U.unshaded(Color("#ff3d7f"), 0.0)
	slam_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.7
	tm.outer_radius = 3.0
	slam_ring.mesh = tm
	slam_ring.material_override = slam_m
	slam_ring.scale = Vector3(1, 0.03, 1)
	slam_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slam_ring)


var _block_n := 0
func _toy_block(col: Color, size: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	# torre em pé: camada 2 (o herói bate). Depois de derrubada vira brinquedo solto (camada 4):
	# o herói passa empurrando e não fica mais preso nos blocos espalhados pelo chão.
	rb.collision_layer = 2
	rb.collision_mask = 15
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3.ONE * size
	cs.shape = bs
	rb.add_child(cs)
	rb.mass = 0.4
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.25
	pmat.friction = 0.8
	rb.physics_material_override = pmat
	# bloco de madeira pintado, com letra (brinquedo de verdade)
	var m := U.pbr("Wood022", Color(1, 1, 1).lerp(U.real(col), 0.55), 0.8)
	m.roughness = 0.75
	U.add(rb, U.rbox(size, size, size), m)
	_block_n += 1
	var letter := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"[_block_n % 26]
	for f in 4:
		var l := Label3D.new()
		l.text = letter
		l.font = ui.font_b
		l.font_size = 64
		l.pixel_size = size / 110.0
		l.modulate = Color(0.12, 0.1, 0.09, 0.85)
		l.outline_size = 0
		l.shaded = true
		l.rotation.y = f * PI / 2
		l.position = Vector3(sin(f * PI / 2), 0, cos(f * PI / 2)) * (size / 2.0 + 0.004)
		rb.add_child(l)
	add_child(rb)
	return rb


func _make_grab(kind: String, x: float, z: float, col: Color) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 8      # brinquedo solto: o herói passa empurrando (não trava nele)
	rb.collision_mask = 15
	var cs := CollisionShape3D.new()
	var r := 0.25
	if kind == "bloco":
		var bs := BoxShape3D.new()
		bs.size = Vector3.ONE * 0.42
		cs.shape = bs
		U.add(rb, U.rbox(0.42, 0.42, 0.42), U.paint(col))
	elif kind == "bola":
		var ss := SphereShape3D.new()
		ss.radius = 0.27
		cs.shape = ss
		r = 0.27
		U.model(rb, "football", Vector3(0, -0.27, 0), 0.54)
	else:
		var bs2 := BoxShape3D.new()
		bs2.size = Vector3(0.6, 0.22, 0.45)
		cs.shape = bs2
		r = 0.2
		var pil := U.add(rb, U.sph(0.3, 16, 10), U.fabric(col))
		pil.scale = Vector3(1, 0.38, 0.75)
	rb.add_child(cs)
	rb.mass = 0.5
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.5 if kind == "bola" else 0.2
	rb.physics_material_override = pmat
	add_child(rb)
	rb.global_position = Vector3(x, r + 0.02, z)
	grabs.append({"rb": rb, "kind": kind, "r": r, "state": "idle", "pos": rb.global_position, "fly_t": 0.0})


func spawn_coin(x: float, y: float, z: float, pop := false) -> void:
	var g := Node3D.new()
	add_child(g)
	g.position = Vector3(x, y + 0.38, z)
	var vel = null
	if pop:
		vel = Vector3(randf_range(-2.5, 2.5), randf_range(4, 6), randf_range(-2.5, 2.5))
	coins.append({"g": g, "base": y + 0.38, "ph": randf() * 6.0, "vel": vel, "age": 0.0})


func burst(p: Vector3, col: Color, n: int, spd: float) -> void:
	var m := U.glow(col, 2.0)
	var mesh := U.sph(0.08, 6, 4)
	for i in n:
		var s := U.add(self, mesh, m, p, false)
		parts.append({"m": s, "v": Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * spd, "life": randf_range(0.4, 0.8)})


## Poeirinha nos pés quando o herói cai de um pulo alto (some sozinha).
func dust(p: Vector3, k := 1.0) -> void:
	if dust_m == null:
		dust_m = U.unshaded(Color("#d8d2c8"), 0.32)
		dust_m.albedo_texture = U.tex("glow")
		dust_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dust_mesh = QuadMesh.new()
		dust_mesh.size = Vector2(0.55, 0.55)
	for i in 7:
		var a := i / 7.0 * TAU + randf() * 0.4
		var s := MeshInstance3D.new()
		s.mesh = dust_mesh
		s.material_override = dust_m
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		s.global_position = p + Vector3(cos(a) * 0.25, 0.12, sin(a) * 0.25)
		dusts.append({"m": s, "v": Vector3(cos(a), 0.25, sin(a)) * randf_range(1.2, 2.0) * k, "life": 0.45})


func spawn_heart(x: float, z: float) -> void:
	var g := Node3D.new()
	add_child(g)
	g.position = Vector3(x, 0.7, z)
	var hm := U.glow(Color("#ff4d6d"), 1.2)
	for s in [-1, 1]:
		U.add(g, U.sph(0.16, 12, 10), hm, Vector3(s * 0.11, 0.06, 0))
	var tip := U.add(g, U.rbox(0.22, 0.22, 0.18), hm, Vector3(0, -0.08, 0))
	tip.rotation.z = PI / 4
	hearts_up.append({"g": g, "t": 0.0})


# ---------------------------------------------------------------- inimigos
func _enemies() -> void:
	var routes := [
		[[[-2.2, -1.8], [3.6, -1.8], [3.6, 3.8], [-2.2, 3.8]], Color("#ff9ad5")],
		[[[-7.6, -3.6], [-7.6, 4.8], [-4.6, 4.8], [-4.6, -3.6]], Color("#9ef0c8")],
		[[[5.6, -4.4], [5.6, 4.6], [3.4, 4.6], [5.6, 4.6]], Color("#ffb36b")],
	]
	for r in routes:
		var o: Node3D = Olhudo.new()
		add_child(o)
		o.setup(r[0], r[1])
		olhudos.append(o)
	boss = Sombra.new()
	add_child(boss)
	boss.setup(1.0, true)
	boss.visible = false
	trovao = Trovao.new()
	add_child(trovao)
	trovao.setup()


func spawn_spider(x: float, z: float) -> void:
	if spiders.size() >= 5:
		return
	var s: Node3D = Aranha.new()
	add_child(s)
	s.setup(x, z)
	spiders.append(s)


func kill_spider(s: Node3D, silent := false) -> void:
	if not silent:
		burst(Vector3(s.pos.x, 0.4, s.pos.z), Color("#ff4d6d"), 12, 3.0)
		spawn_coin(s.pos.x, 0, s.pos.z, true)
		add_xp(8)
		Sfx.play("chomp")
		stats.foes += 1
		if randf() < 0.25 and G.hearts < G.max_hearts:
			spawn_heart(s.pos.x, s.pos.z)
		once_toast("spiderTxt", "Aranha de Meia derrotada!")
	spiders.erase(s)
	s.queue_free()


func spawn_minion() -> void:
	if minions.size() >= 3:
		return
	var m: Node3D = Sombra.new()
	add_child(m)
	m.setup(0.38, false)
	m.pos = boss.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	m.t = 0.0
	minions.append(m)
	Sfx.play("pop")


func kill_minion(m: Node3D, silent := false) -> void:
	if not silent:
		burst(Vector3(m.pos.x, 0.6, m.pos.z), Color("#8a4dff"), 10, 3.0)
		spawn_coin(m.pos.x, 0, m.pos.z, true)
		add_xp(5)
		if randf() < 0.3 and G.hearts < G.max_hearts:
			spawn_heart(m.pos.x, m.pos.z)
	minions.erase(m)
	m.queue_free()


func on_alert() -> void:
	if not once.has("alertTxt"):
		once["alertTxt"] = 1
		clear_talk()
		say("Olhudo", "ACHEI VOCÊ! Aranhas, venham!", 2.2)
	spawn_spider(-7.9, -5.2)
	after(0.6, func(): spawn_spider(-7.6, -5.0))


# ---------------------------------------------------------------- mensagens e falas
func toast(t: String, dur := 1.8) -> void:
	ui.toast(G.tx(t), dur)


func flash(c: Color, a := 0.6) -> void:
	ui.flash(c, a)


func once_toast(key: String, t: String) -> void:
	if once.has(key):
		return
	once[key] = 1
	toast(t)


func once_xp(key: String, n: int) -> void:
	if once.has(key):
		return
	once[key] = 1
	add_xp(n)


func once_say(key: String, who: String, text: String, dur := 0.0) -> void:
	if once.has(key):
		return
	once[key] = 1
	say(who, text, dur)


## Fala na caixa de baixo. Ela fica na tela até a pessoa tocar/clicar (para dar tempo de ler);
## enquanto isso o jogo espera (inimigos e herói param). "dur" só vale para falas rápidas (say_idle).
func say(who: String, text: String, dur := 0.0, fn := Callable(), auto := false) -> void:
	dq.append({"who": who, "text": text, "dur": dur if dur > 0.0 else maxf(2.4, text.length() * 0.065), "fn": fn, "auto": auto})


## Comentário rápido (no meio da ação): passa sozinho e não para o jogo.
func say_idle(who: String, text: String, dur := 0.0) -> void:
	if d_cur == null and dq.is_empty():
		say(who, text, dur, Callable(), true)


func clear_talk() -> void:
	for i in range(dq.size() - 1, -1, -1):
		if not (dq[i].fn as Callable).is_valid():
			dq.remove_at(i)
	if d_cur != null and not (d_cur.fn as Callable).is_valid():
		next_line()


func _line_auto() -> bool:
	return d_cur != null and (talk_auto or bool(d_cur.get("auto", false)))


## A pessoa tocou/clicou para seguir: primeiro completa a frase, depois passa para a próxima.
func advance_talk() -> void:
	if d_cur == null or d_age < 0.18:
		return
	if d_shown < d_len:
		d_shown = d_len
		ui.dlg_text.visible_characters = -1
		ui.show_more(not _line_auto())
		return
	Sfx.play("next")
	next_line()


## Está lendo uma fala que espera o toque? (o jogo fica parado)
func reading() -> bool:
	return d_cur != null and not _line_auto()


func next_line() -> void:
	var c = d_cur
	d_cur = null
	if d_radio:
		d_radio = false
		Sfx.radio_static(false)
		Sfx.play("radio_off")
	G.reading = false
	ui.hide_dialog()
	if c != null and (c.fn as Callable).is_valid():
		c.fn.call()


func _is_mom(who: String) -> bool:
	return who.begins_with("Mestra") or who == "Mamãe"


func _voice(who: String) -> float:
	if who.begins_with("Mestra") or who == "Mamãe":
		return 0.82
	if who == "{n}":
		return 1.3 if String(G.hero.get("gender", "")) == "Menina" else 1.18
	if who == "Sombra" or who == "???":
		return 0.6
	if who == "Vertigem" or who == "A Vertigem":
		return 0.95
	return 1.0


func _update_dialog(dt: float) -> void:
	if d_cur == null and not dq.is_empty():
		d_cur = dq.pop_front()
		var nm: String = G.hero.name
		var txt := G.tx(String(d_cur.text).replace("{n}", nm))
		var auto := _line_auto()
		ui.show_dialog(String(d_cur.who).replace("{n}", nm), txt, not talk_auto)
		d_t = d_cur.dur
		d_len = txt.length()
		d_shown = float(d_len) if talk_auto else 0.0
		d_age = 0.0
		d_blip = 0
		d_radio = _is_mom(String(d_cur.who)) and not talk_auto
		if d_radio:
			Sfx.play("radio_on")       # a Mestra fala pelo rádio: bip, chiado e "palavras" enroladas
		elif not talk_auto:
			Sfx.play("fala", _voice(String(d_cur.who)))
		if auto:
			ui.show_more(false)
	if d_cur == null:
		G.reading = false
		Sfx.radio_static(false)
		return
	d_age += dt
	var auto2 := _line_auto()
	G.reading = not auto2
	if d_shown < d_len:
		d_shown = minf(float(d_len), d_shown + dt * TYPE_CPS * (1.6 if auto2 else 1.0))
		ui.dlg_text.visible_characters = int(d_shown)
		# um bipe a cada 3 letras, com a "voz" de quem fala (a Mestra: uma sílaba de rádio a cada 4)
		var n := int(d_shown) / (4 if d_radio else 3)
		if n > d_blip:
			d_blip = n
			if d_radio:
				Sfx.radio_word(1.0)
			else:
				Sfx.play("blip", _voice(String(d_cur.who)) * randf_range(0.94, 1.06))
		if d_shown >= d_len:
			ui.dlg_text.visible_characters = -1
			ui.show_more(not auto2)
	if d_radio:
		Sfx.radio_static(d_shown < d_len)
		if d_shown >= d_len:
			d_radio = false
			Sfx.play("radio_off")
	elif auto2:
		d_t -= dt
		if d_t <= 0.0:
			next_line()


func after(s: float, fn: Callable) -> void:
	timers.append({"t": s, "fn": fn})


# ---------------------------------------------------------------- moedas, XP e nível do herói
func hud() -> void:
	ui.hud()


func gain_coins(n: int) -> void:
	G.coins += n
	hud()


func add_xp(n: int) -> void:
	G.xp += n
	while G.hero_lv + 1 < G.LVXP.size() and G.xp >= G.LVXP[G.hero_lv + 1]:
		G.hero_lv += 1
		_level_up()
	hud()


func _level_up() -> void:
	var perk := "Vida cheia!"
	if G.hero_lv in [3, 5, 7]:
		G.max_hearts += 1
		perk = "+1 coração e vida cheia!"
	G.hearts = G.max_hearts
	Sfx.play("levelup")
	burst(player.global_position + Vector3(0, 1.5, 0), Color("#3ee6e0"), 24, 4.0)
	ui.banner("SUBIU DE NÍVEL!", "Nível %d" % G.hero_lv, 2.4)
	after(1.2, func(): toast(perk, 2.2))
	hud()


func found(label: String, n: int, x: float, y: float, z: float) -> void:
	stats.found += 1
	for i in n:
		spawn_coin(x + randf_range(-0.3, 0.3), y, z + randf_range(-0.3, 0.3), true)
	add_xp(6)
	if label != "":
		toast(label)


# ---------------------------------------------------------------- Oficina do Braço (loja)
func shop_owned(it: Dictionary) -> bool:
	if it.has("max"):
		return G.owned(it.id) >= it.max
	return G.owned(it.id) > 0


func open_shop(ret := Callable()) -> void:
	if G.paused() and G.phase != "lvlcard":
		return
	if not ret.is_valid() and (G.phase == "fight" or alarm_lvl > 0):
		toast("Agora não! Fuja ou lute primeiro.")
		return
	if not ret.is_valid() and not G.phase in ["explore", "training", "stealth", "free", "package", "explore2"]:
		return
	shop_prev = G.phase
	shop_return = ret
	G.phase = "shop"
	ui.render_shop(SHOP)
	ui.show_modal("shop")


func close_shop() -> void:
	ui.show_modal("shop", false)
	if shop_return.is_valid():
		var f := shop_return
		shop_return = Callable()
		f.call()
	else:
		G.phase = shop_prev


func buy(id: String) -> void:
	var it: Dictionary = {}
	for s in SHOP:
		if s.id == id:
			it = s
	if it.is_empty() or shop_owned(it) or G.coins < it.price:
		return
	G.coins -= it.price
	G.up[id] = G.owned(id) + 1
	Sfx.play("buy")
	if id == "heart":
		G.max_hearts += 1
		G.hearts = G.max_hearts
	apply_upgrades(id)
	ui.render_shop(SHOP)
	hud()


func apply_upgrades(new_id := "") -> void:
	player.arm1.visible = G.has_arm
	player.arm2.visible = G.has_arm and G.owned("arm2") > 0
	player.armh.visible = G.has_arm and G.owned("hook") > 0
	player.armg.visible = G.has_arm and G.owned("grab") > 0
	var map := {"arm2": player.arm2, "hook": player.armh, "grab": player.armg}
	if map.has(new_id):
		map[new_id].spawn = 0.0
	if new_id != "":
		burst(player.global_position + Vector3(0, 1.5, 0), Color("#ffd23f"), 16, 3.0)


func arm_count() -> int:
	var n := 0
	for a in [player.arm1, player.arm2, player.armh, player.armg]:
		if a.visible:
			n += 1
	return n


# ---------------------------------------------------------------- interação (botão Usar / tecla E)
func _interactions() -> void:
	var R = room
	inter = [
		{"pos": Vector3(7.2, 0, 0.5), "label": "Ler a carta", "can": func(): return G.phase == "explore", "act": read_letter},
		{"pos": pkg_s.pos, "label": "Abrir o pacote", "can": func(): return G.phase == "package" and pkg_s.landed, "act": open_package},
		{"pos": Vector3(7.2, 0, -0.2), "label": "Acender a luminária", "can": func(): return _lamp_can("L1"), "act": func(): lamp_on("L1")},
		{"pos": Vector3(4.35, 0, -5.5), "label": "Acender o abajur", "can": func(): return _lamp_can("L2"), "act": func(): lamp_on("L2")},
		{"pos": Vector3(-8.3, 0, 1.4), "label": "Ligar a luz do teto", "can": func(): return _lamp_can("L3"), "act": func(): lamp_on("L3")},
		{"pos": Vector3(7.4, 0, -4.9), "label": "Ligar a TV", "can": func(): return R.tv_mode == 0 and tv_cd <= 0.0 and G.phase != "fight", "act": tv_on},
		{"pos": Vector3(-7.9, 0, -5.1), "label": "Abrir a caixa de brinquedos", "can": func(): return not once.has("chest") and G.level >= 1 and not G.phase in G.COMBAT, "act": func():
			once["chest"] = 1
			Sfx.play("door")
			R.chest_open = 1.0
			found("Caixa de brinquedos: moedas!", 3, -7.9, 1.0, -5.6)
			say("{n}", "Meus brinquedos antigos... e umas moedas!", 2.5)},
		{"pos": Vector3(-0.1, 0, -5.2), "label": "Abrir o armário", "can": func(): return not once.has("arm") and G.level >= 1 and G.phase != "fight", "act": func():
			once["arm"] = 1
			Sfx.play("door")
			for d in R.arm_doors:
				d.want = 1.0
			found("Armário: moedas escondidas!", 3, -0.1, 0, -5.3)
			after(3.0, func():
				for d in R.arm_doors:
					d.want = 0.0)},
		{"pos": Vector3(3.7, 0, -5.3), "label": "Abrir a gaveta", "can": func(): return not once.has("drw") and G.level >= 1 and G.phase != "fight", "act": func():
			once["drw"] = 1
			Sfx.play("door")
			R.drawer_out = 1.0
			found("Gaveta: 2 moedas", 2, 3.7, 0, -5.2)},
		{"pos": Vector3(7.1, 0, 1.9), "label": "Abrir a gaveta da escrivaninha", "can": func(): return not once.has("ddr") and G.level >= 1 and G.phase != "fight", "act": func():
			once["ddr"] = 1
			Sfx.play("door")
			R.desk_drawer_out = 1.0
			found("Gaveta da escrivaninha: moedas!", 2, 7.1, 0, 1.9)
			say("{n}", "Meus desenhos de robô! Eu sempre quis ter braços assim.", 3.0)},
		{"pos": Vector3(-6.0, 2.64, -6.5), "r": 1.6, "label": "Espiar atrás do quadro", "can": func(): return not once.has("quadro") and G.phase != "fight", "act": func():
			once["quadro"] = 1
			Sfx.play("door")
			R.quadro_tilt = 1.0
			found("Esconderijo secreto atrás do quadro!", 6, -6.0, 2.64, -6.3)
			add_xp(15)},
		{"pos": Vector3(7.3, 0, 1.35), "label": "Girar o globo", "can": func(): return G.phase != "fight" and R.globe_spin < 2.0, "act": func():
			R.globe_spin = 14.0
			Sfx.play("whoosh")
			if not once.has("globe"):
				once["globe"] = 1
				found("", 1, 7.4, 0, 1.35)},
		{"pos": Vector3(7.3, 0, -1.2), "label": "Olhar pela janela", "can": func(): return not G.phase in G.COMBAT and door_talk_cd <= 0.0, "act": func():
			door_talk_cd = 6.0
			once_xp("win", 5)
			say("{n}", "A cidade lá fora... parece que tem mais medos me esperando." if G.level >= 3 else "A cidade toda está dormindo. Só eu acordado...", 3.0)},
		{"pos": Vector3(-5.4, 1, -5.6), "r": 1.5, "label": "Abraçar o coelho de pelúcia", "can": func(): return not once.has("bun%d" % G.level) and G.hearts < G.max_hearts and G.phase != "fight", "act": func():
			once["bun%d" % G.level] = 1
			G.hearts = mini(G.max_hearts, G.hearts + 2)
			hud()
			Sfx.play("magic")
			burst(Vector3(-5.6, 2, -6.3), Color("#ff9ad5"), 14, 2.0)
			toast("Abraço de coelho: +2 corações")},
		{"pos": Vector3(-8.2, 0, 3.5), "label": "Sair do quarto", "can": func(): return door_talk_cd <= 0.0 or G.phase == "free", "act": func():
			if G.phase == "free":
				exit_room()
				return
			door_talk_cd = 5.0
			say("{n}", "Ainda não... tem alguma coisa estranha acontecendo aqui no quarto." if G.level < 3 else "Primeiro eu preciso enfrentar a Sombra!", 3.0)},
		{"pos": casa.MOM_HOME, "label": "Conversar com a mamãe", "r": 2.6, "can": func(): return casa.can_talk(), "act": func(): casa.talk()},
	]


func _lamp_can(id: String) -> bool:
	return G.phase == "fight" and boss.state == "chase" and not room.lamps[id].on and lamp_cd[id] <= 0.0


func nearest_inter():
	var pp := player.global_position
	if player.hang != null:
		var n = player.next_ring_from(player.hang.ring, 5.2)
		if n != null:
			return {"label": "{pular}: soltar  ·  Segure {pular}: próximo gancho", "hint": true, "act": func(): pass}
		return {"label": "Soltar do gancho", "act": func(): player.release_hang(false)}
	var best = null
	var bd := 99.0
	for it in inter:
		if not it.can.call():
			continue
		var ip: Vector3 = it.pos_fn.call() if it.has("pos_fn") else it.pos
		var d := Vector2(ip.x - pp.x, ip.z - pp.z).length()
		if it.get("prio", false) and d < it.get("r", 1.9) and absf(pp.y - ip.y) < it.get("dy", 1.3):
			return it      # Carta das Mestras perto: ela vem primeiro
		if d < it.get("r", 1.9) and absf(pp.y - ip.y) < 1.3 and d < bd:
			bd = d
			best = it
	if G.owned("grab") > 0 and hold_obj == null and G.has_arm:
		for g in grabs:
			if g.state != "idle":
				continue
			var gp: Vector3 = (g.rb as RigidBody3D).global_position
			var d2 := Vector2(gp.x - pp.x, gp.z - pp.z).length()
			if d2 < 1.5 and absf(gp.y - pp.y) < 1.2 and d2 < bd:
				bd = d2
				var gg = g
				var nm: String = "a bola" if g.kind == "bola" else ("o travesseiro" if g.kind == "travesseiro" else "o bloco")
				best = {"label": "Pegar " + nm, "act": func(): grab_item(gg)}
	if best != null:
		return best
	if G.can_act() and not player.climb_front_info().is_empty():
		return {"label": "Escalar", "act": func(): player.climb_front()}
	# gancho: não é mais no Usar (ativava sem querer); só uma dica de "segure o pulo"
	if G.owned("hook") > 0 and G.has_arm and player.zip == null and player.hang == null:
		var br = null
		var rd := 99.0
		for r in rings:
			var rp: Vector3 = r.pos
			var d3 := Vector2(rp.x - pp.x, rp.z - pp.z).length()
			if d3 < 4.8 and rp.y > pp.y + 2.4 and d3 < rd:
				rd = d3
				br = r
		if br != null:
			return {"label": "Gancho: pule e SEGURE {pular}", "hint": true, "act": func(): pass}
	return null


func interact() -> void:
	if reading():
		advance_talk()
		return
	if not G.can_act() and G.phase != "explore":
		if d_cur != null:
			advance_talk()
		return
	var it = nearest_inter()
	if it != null and not it.get("hint", false):
		it.act.call()
	elif d_cur != null:
		advance_talk()


## Botão Pular do celular: passa a fala se estiver lendo, senão pula.
func jump_input() -> void:
	if reading():
		advance_talk()
		return
	player.jump_press()


# ---------------------------------------------------------------- TV
func tv_on() -> void:
	room.tv_mode = 2 if G.level == 1 else 1
	tv_t = 8.0 if G.level == 1 else 7.0
	room.tv_light.light_energy = 1.6
	room.tv_glow.modulate.a = 0.5
	Sfx.play("pop")
	if G.level == 1 and not tv_shown:
		tv_shown = true
		found("A TV deu moedas?!", 3, 7.4, 0, -4.9)
	if G.level == 2:
		Sfx.play("noise")
		var n := 0
		for o in olhudos:
			if o.alive and o.state != "alert" and o.pos.distance_to(player.global_position) < 16:
				o.investigate(Vector3(6.8, 0, -4.9 + randf_range(-1, 1)), 7.0, true)
				n += 1
		if n > 0:
			toast("Os Olhudos foram ver a TV!")
			once_say("tvhint", "{n}", "Isso! A TV distrai os Olhudos. Agora é minha chance.", 3.0)


func tv_off() -> void:
	room.tv_mode = 0
	room.tv_light.light_energy = 0.0
	room.tv_glow.modulate.a = 0.0
	tv_cd = 4.0


# ---------------------------------------------------------------- pegar e lançar
func grab_item(g: Dictionary) -> void:
	hold_obj = g
	g.state = "held"
	(g.rb as RigidBody3D).freeze = true
	player.armg.hold = true
	Sfx.play("grab")
	once_toast("grabhint", "Aperte {braco} para lançar!")


func throw_obj() -> void:
	var g: Dictionary = hold_obj
	hold_obj = null
	player.armg.hold = false
	g.state = "fly"
	g.fly_t = 0.0
	var pp := player.global_position
	var fx := sin(player.yaw)
	var fz := cos(player.yaw)
	var best = null
	var bd := 14.0
	for t in targets():
		if t.kind == "tower":
			continue
		var tp: Vector3 = t.pos
		var dx := tp.x - pp.x
		var dz := tp.z - pp.z
		var d := Vector2(dx, dz).length()
		if d < bd and d > 0.3 and (dx * fx + dz * fz) / d > 0.35:
			bd = d
			best = t
	var rb: RigidBody3D = g.rb
	var from := rb.global_position
	var dir: Vector3
	if best != null:
		var tp2: Vector3 = best.pos
		dir = Vector3(tp2.x - from.x, best.y - from.y, tp2.z - from.z)
		var d2 := dir.length()
		dir = dir.normalized() * (21.0 if G.bonus_on("marta") else 16.0)
		dir.y += d2 * (0.14 if G.bonus_on("marta") else 0.18)
		player.yaw = atan2(tp2.x - pp.x, tp2.z - pp.z)
	else:
		dir = Vector3(fx * 13, 3, fz * 13)
	rb.freeze = false
	rb.linear_velocity = dir
	rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	player.armg.atk_t = 0.0
	player.armg.hit_done = true
	Sfx.play("whoosh")


func _update_grabs(dt: float) -> void:
	for g in grabs:
		var rb: RigidBody3D = g.rb
		if g.state == "held":
			rb.global_position = player.armg.claw_world() + Vector3(0, 0.15, 0)
			rb.rotation.y += dt * 2.0
		elif g.state == "fly":
			g.fly_t += dt
			var p := rb.global_position
			for t in targets():
				if t.kind == "tower":
					continue
				var tp: Vector3 = t.pos
				var d: float = Vector3(tp.x, t.y, tp.z).distance_to(p)
				if d < t.r + g.r + 0.25:
					hit_target(t, 2, true)
					rb.linear_velocity = Vector3(-rb.linear_velocity.x * 0.2, 3, -rb.linear_velocity.z * 0.2)
					g.fly_t = 9.0
					break
			if g.fly_t > 0.3 and rb.linear_velocity.length() < 1.0:
				g.state = "idle"
				noise_at(p)
				Sfx.play("block")
		if rb.global_position.y < -2.0:
			rb.global_position = Vector3(0, 1, 0)
			rb.linear_velocity = Vector3.ZERO


func noise_at(p: Vector3) -> void:
	if G.level != 2 or G.phase != "stealth":
		return
	for o in olhudos:
		if o.alive and o.state != "alert" and o.pos.distance_to(p) < 6.0:
			o.investigate(p, 2.5)
			Sfx.play("huh")


# ---------------------------------------------------------------- história
func start_game() -> void:
	if G.phase != "menu":
		return
	var nm: String = ui.name_edit.text.strip_edges()
	G.hero.name = nm if nm != "" else "Tomtom"
	ui.letter_name.text = "Para %s," % G.hero.name
	ui.show_game_ui()
	player.global_position = Vector3(-1.5, 0, 2.6)
	player.yaw = PI
	cam_yaw = 0.0
	cam_pivot.global_position = player.global_position + Vector3(0, 1.5, 0)
	G.level = 1
	G.phase = "explore"
	hud()
	Sfx.music("calm")
	ui.banner("NÍVEL 1", "A Carta Misteriosa", 3.0)
	set_mood("quarto")
	say("{n}", "Que noite estranha... não consigo dormir.")
	say("{n}", "Ué? O que é aquilo brilhando na escrivaninha?")
	ui.set_obj("Descubra o que brilha na escrivaninha. Explore o quarto e pegue moedas!")
	marker_pts = [room.letter.global_position]
	if G.pad:
		toast("{pausa}: pausa e lista de botões", 4.0)


func read_letter() -> void:
	G.phase = "letter"
	Sfx.play("paper")
	ui.show_modal("letter")
	room.letter_light.light_energy = 0.0
	room.letter_glow.visible = false
	(room.letter.material_override as StandardMaterial3D).emission_energy_multiplier = 0.0
	marker_pts = []
	add_xp(10)


func letter_ok() -> void:
	if G.phase != "letter":
		return
	ui.show_modal("letter", false)
	G.phase = "package"
	Sfx.play("paper")
	say("{n}", "Mestra M.? Quem será? E que medos são esses...")
	ui.set_obj("Ouviu isso? Alguma coisa caiu no tapete!")
	after(1.2, func():
		pkg.visible = true
		pkg_s.y = 6.0
		pkg_s.vy = 0.0)


func open_package() -> void:
	G.phase = "opening"
	marker_pts = []
	Sfx.play("magic")
	pkg_s.lid_v = Vector3(1.5, 7, -0.5)
	beam_m.albedo_color.a = 0.7
	flash(Color("#bffcff"), 0.5)
	say("{n}", "UAU! O que é isso?!", 2.0)
	after(1.4, func():
		G.has_arm = true
		player.backpack.visible = true
		apply_upgrades()
		player.arm1.spawn = 0.0
		burst(Vector3(player.global_position.x, 1.5, player.global_position.z), Color("#3ee6e0"), 22, 4.0)
		Sfx.play("magic")
		after(0.8, func():
			var how := "aperte {braco}" if G.pad else ("toque na tela (ou no botão Braço)" if G.touch else "clique ou aperte J")
			power_modal("Novo poder!", "Braço Mecânico nº 1", "Um braço robótico saiu da mochila e se prendeu nas suas costas. Ele obedece você! Para esticar o braço e acertar as coisas, %s." % how, "Vamos testar!", func():
				G.phase = "training"
				ui.set_obj("Teste o braço: derrube as 3 torres de blocos")
				Sfx.tone(1400, 1400, 0.08, "sq", 0.03)
				say("Mestra M.", "Olá, {n}. Aqui é a Mestra M., falando pelo rádio da mochila.", 3.6)
				say("Mestra M.", "Fui eu que construí esse braço para você. Primeira lição: respire, mire e só então ataque.", 4.4)
				say("{n}", "Isso é demais! Vou testar nessas torres de blocos.")
				marker_pts = []
				for t in towers:
					marker_pts.append(t.pos + Vector3(0, 1.9, 0)))))


func power_modal(t: String, n: String, txt: String, btn: String, cb: Callable) -> void:
	G.phase = "power"
	ui.pow_title.text = t
	ui.pow_name.text = n
	ui.pow_text.text = G.tx(txt)
	ui.pow_btn.text = btn
	pow_cb = cb
	ui.show_modal("power")


func quiz_answer(idx: int) -> void:
	mestras.answer(idx)


func power_ok() -> void:
	ui.show_modal("power", false)
	var f := pow_cb
	pow_cb = Callable()
	if f.is_valid():
		f.call()


func towers_done() -> void:
	clear_talk()
	G.phase = "explore2"
	marker_pts = []
	ui.set_obj("")
	add_xp(10)
	say("{n}", "Esse braço é incrível! Agora eu posso...")
	after(2.6, func(): level_card(1))


var _lc_n := 1


func level_card(n: int) -> void:
	_lc_n = n
	G.phase = "lvlcard"
	Sfx.play("win")
	Sfx.music("happy")
	var T := {
		1: ["Nível 1 completo!", "Você achou a carta, ganhou o primeiro braço mecânico e derrubou as torres.", "Próximo: Nível 2, Olhos no Escuro. Algo apagou as luzes..."],
		2: ["Nível 2 completo!", "Você recuperou as 3 pilhas sem medo dos Olhudos. Pegou %d de surpresa!" % stats.takedowns, "Próximo: Nível 3, a Sombra Debaixo da Cama."],
	}
	ui.lc_title.text = T[n][0]
	ui.lc_text.text = T[n][1]
	ui.lc_coins.text = "%d moedas" % G.coins
	ui.lc_next.text = T[n][2]
	ui.show_modal("lvlcard")


func lvlcard_shop() -> void:
	ui.show_modal("lvlcard", false)
	open_shop(func(): _next_level())


func lvlcard_go() -> void:
	ui.show_modal("lvlcard", false)
	_next_level()


func _next_level() -> void:
	if _lc_n == 1:
		start_level2()
	else:
		start_level3()


func _flicker(n_max: int, end_fn: Callable, k := 1.0) -> void:
	var n := [0]
	var fl := func(self_ref: Callable):
		var on: bool = n[0] % 2 == 1
		for id in ["L1", "L2", "L3"]:
			if k < 1.0 or id == "L1":
				room.set_lamp(id, on, 0.6 if k < 1.0 else 0.5)
		for e in room.under_eyes:
			e.visible = not on
		n[0] += 1
		if n[0] < n_max:
			after(0.16 + randf() * 0.2, func(): self_ref.call(self_ref))
		else:
			end_fn.call()
	fl.call(fl)


func start_level2() -> void:
	G.level = 2
	G.phase = "intro"
	Sfx.music("")
	if hold_obj != null:
		hold_obj.state = "idle"
		(hold_obj.rb as RigidBody3D).freeze = false
		hold_obj = null
		player.armg.hold = false
	ui.banner("NÍVEL 2", "Olhos no Escuro", 3.0)
	after(1.0, func():
		Sfx.play("giggle")
		_flicker(9, blackout2))


func blackout2() -> void:
	clear_talk()
	for id in ["L1", "L2", "L3"]:
		room.set_lamp(id, false)
	set_mood("apagao")
	for e in room.under_eyes:
		e.visible = true
	shake = 0.3
	say("???", "Hehehe... Eu peguei as pilhas de todas as luzes do quarto!", 3.2)
	say("{n}", "Q-quem está aí?!", 2.0)
	say("???", "Meus Olhudos estão vigiando. Se eles te virem... hihihi!", 3.4, func():
		for e in room.under_eyes:
			e.visible = false
		Sfx.music("sneak")
		for p in pilhas:
			p.g.visible = true
			burst(p.g.position, Color("#5dff7a"), 12, 2.0)
		for o in olhudos:
			o.show_me(true)
			burst(Vector3(o.pos.x, 1.2, o.pos.z), o.col, 14, 3.0)
		Sfx.play("pop")
		spawn_spider(-1, 0)
		spawn_spider(5, 3)
		ui.pilhas_box.visible = true
		_pilhas_hud()
		G.phase = "stealth"
		ui.set_obj("Pegue as 3 pilhas nos lugares altos sem ser visto")
		say("Mestra M.", "Calma. Paciência também é coragem. Os Olhudos não enxergam lá em cima.", 4.5)
		say("Mestra M.", "Agache ({agachar}) para andar escondido e pegue eles por trás.", 4.5)
		say("Mestra M.", "Uma pilha está em cima do armário. Encoste nele e pule, ou aperte {usar}: você escala sozinho.", 4.5)
		say("Mestra M.", "Pule na cama para ir bem alto. E a TV distrai os Olhudos.", 4.0))


func _pilhas_hud() -> void:
	var got := []
	for p in pilhas:
		got.append(p.got)
	ui.set_pilhas(got)


## O corpo inteiro do herói (dos pés à cabeça) encosta no item? Pulando perto já pega.
func _touches(item: Vector3, pp: Vector3, r: float, pad: float) -> bool:
	return Vector2(item.x - pp.x, item.z - pp.z).length() < r and item.y > pp.y - pad and item.y < pp.y + player.PH + pad


func pilha_got(p: Dictionary) -> void:
	p.got = true
	p.g.visible = false
	Sfx.play("magic")
	burst(p.g.position, Color("#5dff7a"), 18, 3.0)
	add_xp(20)
	gain_coins(3)
	_pilhas_hud()
	var left := 0
	for q in pilhas:
		if not q.got:
			left += 1
	toast("Pilha! Faltam %d" % left if left > 0 else "Todas as pilhas!")
	if left == 0:
		G.phase = "intro"
		alarm_lvl = 0
		clear_talk()
		ui.set_obj("")
		marker_pts = []
		ui.set_alarm(0.0)
		for o in olhudos:
			if o.alive:
				burst(Vector3(o.pos.x, 1.2, o.pos.z), Color.WHITE, 14, 3.0)
				o.alive = false
				o.show_me(false)
		for s in spiders.duplicate():
			kill_spider(s, true)
		say("{n}", "Peguei todas! Vou colocar de volta nas luzes.", 2.6, func():
			for id in ["L1", "L2", "L3"]:
				room.set_lamp(id, true)
			set_mood("quarto")
			Sfx.play("light")
			flash(Color("#fff6c8"), 0.6)
			say("Olhudos", "Ahh, que claridade! A gente vai dormir...", 2.6, func(): after(1.0, func(): level_card(2))))


func start_level3() -> void:
	G.level = 3
	G.phase = "intro"
	ui.pilhas_box.visible = false
	Sfx.music("")
	ui.banner("NÍVEL 3", "A Sombra Debaixo da Cama", 3.0)
	player.global_position = Vector3(0.5, 0, 3.5)
	player.reset_moves()
	player.yaw = PI
	cam_yaw = 0.0
	after(2.0, func():
		Sfx.play("giggle")
		_flicker(9, blackout3, 0.6))


func blackout3() -> void:
	clear_talk()
	for id in ["L1", "L2", "L3"]:
		room.set_lamp(id, false)
	set_mood("sombra")
	for e in room.under_eyes:
		e.visible = true
	say("???", "Hehehe... você acendeu as luzes, mas eu apaguei de novo!", 3.0)
	say("{n}", "Agora eu sei quem você é. Pode sair daí!", 2.4, func():
		for e in room.under_eyes:
			e.visible = false
		boss.state = "emerge"
		boss.t = 0.0
		boss.visible = true
		boss.shatter(1.0, 0.45)     # os blocos saem do escuro e se juntam
		Sfx.play("giggle")
		shake = 0.4)
	say("Sombra", "Eu sou a Sombra Debaixo da Cama! Eu sou o seu medo do escuro!", 3.4)
	var ac := arm_count()
	say("{n}", ("Eu tenho %d braços mecânicos" % ac if ac > 1 else "Eu tenho um braço mecânico") + ". Eu não vou fugir!", 3.0, func():
		G.phase = "fight"
		boss.state = "chase"
		ui.boss_box.visible = true
		ui.set_boss(1.0)
		hud()
		Sfx.music("boss")
		say("Mestra M.", "Pense antes de agir. A Sombra é forte no escuro: acenda uma luz ({usar}) e depois ataque!", 4.5))


func lamp_on(id: String) -> void:
	lamp_t[id] = 6.0
	room.set_lamp(id, true)
	Sfx.play("light")
	flash(Color("#fff6c8"), 0.75)
	boss.stun = 6.0
	boss.slam = null
	for m in minions.duplicate():
		kill_minion(m)
	say_idle("{n}", ["Toma essa luz!", "Luz neles!", "Acendi!"].pick_random(), 1.4)


func boss_hit(dmg: int) -> void:
	boss.hp = maxi(0, boss.hp - dmg)
	boss.flash = 0.25
	boss.shatter(0.7, 1.6)     # os blocos se espalham e voltam
	Sfx.play("hit")
	shake = 0.25
	burst(boss.global_position, Color("#b88cff"), 16, 5.0)
	ui.set_boss(float(boss.hp) / boss.max_hp)
	add_xp(3)
	if boss.hp <= 0:
		boss_defeated()
		return
	var st := 3 if boss.hp <= 4 else (2 if boss.hp <= 8 else 1)
	if st > boss.stage:
		boss.stage = st
		boss.stun = 0.0
		for id in ["L1", "L2", "L3"]:
			room.set_lamp(id, false)
			lamp_cd[id] = 2.5
		boss.speed += 0.35
		Sfx.play("giggle")
		shake = 0.4
		if st == 2:
			say("Sombra", "Grrr! Isso faz cócegas! Apaguei tudo de novo!", 3.0)
			say("Mestra M.", "Olhe o chão! Quando aparecer o círculo do PISÃO, pule ou saia de perto.", 4.0)
			boss.slam_cd = 3.0
		else:
			say("Sombra", "Você não tem medo de mim?! Trovãozinho, me ajuda!", 3.0)
			say("{n}", "Tenho um pouquinho. Mas eu vou te enfrentar!", 3.0)
			trovao.spawn_at(boss.pos)
			burst(Vector3(boss.pos.x, 3.6, boss.pos.z), Color("#9a93c9"), 20, 3.0)


func boss_defeated() -> void:
	clear_talk()
	G.phase = "win"
	boss.state = "defeated"
	boss.t = 0.0
	boss.slam = null
	boss.shatter(1.0, 0.7)
	ui.boss_box.visible = false
	for m in minions.duplicate():
		kill_minion(m)
	if trovao.alive:
		trovao.kill()
	for id in ["L1", "L2", "L3"]:
		lamp_cd[id] = 0.0
		room.set_lamp(id, true)
	set_mood("vitoria")
	Sfx.play("win")
	flash(Color.WHITE, 0.8)
	ui.set_obj("")
	marker_pts = []
	add_xp(100)
	Sfx.music("happy")
	for b in boss.brows:
		b.visible = false
	boss.calm()
	say("Sombra", "Tá bom, tá bom! Você venceu...", 2.6)
	say("Sombra", "Eu só queria um pouco de companhia. Posso morar no armário? Eu fico quietinha.", 4.4)
	say("{n}", "Pode. Mas sem susto, combinado?", 2.6, func():
		boss.state = "leaving"
		boss.t = 0.0
		for d in room.arm_doors:
			d.want = 1.0
		for i in 12:
			spawn_coin(player.global_position.x + randf_range(-1, 1), player.global_position.y, player.global_position.z + randf_range(-1, 1), true))
	say("Mestra M.", "Eu sabia que você conseguia. Estou muito orgulhosa de você.", 3.4)
	say("Mestra M.", "Agora saia do quarto. Tem alguém esperando por você na sala.", 3.4)
	say("{n}", "Mestra M.? Quem é você, afinal?", 2.6, func():
		G.phase = "free"
		ui.set_obj("Pegue as moedas e saia pela porta do quarto")
		marker_pts = [Vector3(-8.6, 3.6, 3.5)]
		(room.door_glow.material_override as StandardMaterial3D).albedo_color.a = 0.35)


func exit_room() -> void:
	G.phase = "exiting"
	Sfx.play("door")
	room.door_open = 1.0
	marker_pts = []
	after(1.4, func():
		ui.flash(Color.BLACK, 1.0)
		casa.enter())


## Sombras mais leves: objetos pequenos (brinquedos, peças dos braços, enfeites) vão para a camada 2.
## As lâmpadas (que fazem sombra em 6 direções, muito caro) ignoram a camada 2;
## a lua continua fazendo a sombra de tudo. Visualmente quase igual, bem mais rápido.
func tune_shadows(root: Node) -> void:
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var small := false
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var sz: Vector3 = (gi.global_transform * (gi as MeshInstance3D).get_aabb()).size
			small = maxf(sz.x, maxf(sz.y, sz.z)) < 0.9
		if small or _in_arm(gi):
			gi.layers = 2
	for l in root.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).shadow_caster_mask = 1


func _in_arm(n: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != player:
		if p == player.arm1 or p == player.arm2 or p == player.armh or p == player.armg:
			return true
		p = p.get_parent()
	return false


## Só desenha o lugar onde o herói está (quarto, casa ou laboratório).
## Os outros ficam escondidos: a placa de vídeo não gasta tempo com luzes e sombras que ninguém vê.
func set_area(a: String) -> void:
	if mestras != null:
		mestras.set_area(a)
	room.visible = a == "quarto"
	casa.visible = a == "casa"
	if lab != null:
		lab.visible = a == "lab"
	if torre != null:
		torre.visible = a == "torre"
	cam_area = {"quarto": room, "casa": casa, "lab": lab, "torre": torre}.get(a, room)
	_fade_candidates(cam_area)


## Fase bônus: o laboratório da Mestra (a mamãe), no porão.
func start_bonus() -> void:
	if lab == null:
		lab = load("res://scripts/lab.gd").new()
		add_child(lab)
		lab.build(self)
		tune_shadows(lab)
		apply_quality()
		var lb = lab
		inter.append({"pos": Vector3(lb.X(lb.XA + 1.2), lb.FY, 3.2), "label": "Ler o Mural das Mestras", "r": 2.6, "can": func(): return lb.can_mural(), "act": func(): lb.read_mural()})
	lab.enter()
	set_area("lab")


## Chefe 2: a Torre do Vento, no terraço do prédio (medo de altura).
func start_torre() -> void:
	if torre == null:
		torre = load("res://scripts/torre.gd").new()
		add_child(torre)
		torre.build(self)
		tune_shadows(torre)
		apply_quality()
	set_area("torre")
	torre.enter()


## Fim da fase (depois do treino com a Mestra e da Torre do Vento).
func finish_phase() -> void:
	after(1.5, func():
		var ac := arm_count()
		ui.end_text.text = "%s enfrentou o medo do escuro, treinou com a Mestra (a mamãe, engenheira e inventora dos braços mecânicos) e subiu a Torre do Vento mesmo com medo de altura. Coragem é sentir medo e agir mesmo assim.\n\nCartas das Mestras: %d de %d." % [G.hero.name, G.cards.size(), mestras.CARDS.size()]
		ui.end_stats.text = "%d moedas · Nível %d · %d %s · %d poderes novos" % [G.coins, G.hero_lv, ac, "braços mecânicos" if ac > 1 else "braço mecânico", G.powers.size()]
		ui.show_modal("end")
		G.phase = "end"
		Sfx.play("win"))


func hurt_player(src: Vector3) -> void:
	if player.invuln > 0.0 or not G.phase in G.COMBAT or player.zip != null or player.hang != null or player.climb != null:
		return
	if player.shield_t > 0.0:
		Sfx.play("block")
		burst(player.global_position + Vector3(0, 1.2, 0), Color("#59d6ff"), 10, 3.0)
		return
	G.hearts -= 1
	hud()
	Sfx.play("hurt")
	player.invuln = 1.5
	player.RG.hurt = 1.0
	shake = 0.3
	flash(Color("#ff2a55"), 0.4)
	var pp := player.global_position
	player.knock = Vector3(pp.x - src.x, 0, pp.z - src.z).normalized() * 8.0
	player.vy = 4.0
	player.on_ground = false
	if G.hearts <= 0 and G.phase == "bonus":
		lab.on_down()
		return
	if G.hearts <= 0 and G.phase == "torre":
		torre.on_down()
		return
	if G.hearts <= 0:
		G.phase = "lose"
		ui.lose_title.text = "Ops! Os medos te pegaram." if G.level == 2 else "Ops! A Sombra te pegou."
		ui.lose_text.text = G.tx("Mestra M.: \"Cair faz parte. Fique nos lugares altos, ande agachado e pegue os Olhudos POR TRÁS.\"" if G.level == 2 else "Mestra M.: \"Cair faz parte. Acenda uma luz ({usar}), ataque quando a Sombra estiver tonta e PULE o pisão.\"")
		ui.show_modal("lose")


func retry() -> void:
	ui.show_modal("lose", false)
	G.hearts = G.max_hearts
	player.invuln = 2.0
	player.reset_moves()
	if hold_obj != null:
		hold_obj.state = "idle"
		(hold_obj.rb as RigidBody3D).freeze = false
		hold_obj = null
		player.armg.hold = false
	if G.level == 2:
		alarm_lvl = 0
		for s in spiders.duplicate():
			kill_spider(s, true)
		for o in olhudos:
			if not o.alive:
				continue
			o.pos = o.pos0
			o.wi = 1
			o.state = "patrol"
			o.sus = 0.0
			o.hp = 3
		player.global_position = Vector3(0.5, 0, 5.5)
		player.reset_moves()
		G.phase = "stealth"
	else:
		boss.hp = boss.max_hp
		boss.stage = 1
		boss.stun = 0.0
		boss.speed = 1.5
		boss.spawn_t = 5.0
		boss.slam = null
		boss.slam_cd = 6.0
		boss.pos = Vector3(-3.5, 0, -2)
		ui.set_boss(1.0)
		for m in minions.duplicate():
			kill_minion(m, true)
		if trovao.alive:
			trovao.kill()
		for id in ["L1", "L2", "L3"]:
			lamp_cd[id] = 0.0
			room.set_lamp(id, false)
		player.global_position = Vector3(3, 0, 3)
		player.reset_moves()
		G.phase = "fight"
		say("Mestra M.", "Errar faz parte de aprender. Acenda uma luz ({usar}) e ataque quando a Sombra estiver tonta!", 4.0)
	hud()


# ---------------------------------------------------------------- combate
func targets() -> Array:
	var t: Array = []
	if boss.state == "chase":
		t.append({"kind": "boss", "pos": boss.pos, "r": 1.0, "y": 1.4})
	for m in minions:
		t.append({"kind": "min", "pos": m.pos, "r": 0.4, "y": 0.6, "m": m})
	for tw in towers:
		if tw.alive:
			t.append({"kind": "tower", "pos": tw.pos, "r": 0.4, "y": 0.75, "tw": tw})
	for o in olhudos:
		if o.alive and o.visible:
			t.append({"kind": "olhudo", "pos": o.pos, "r": 0.5, "y": 1.25, "o": o})
	for s in spiders:
		t.append({"kind": "spider", "pos": s.pos, "r": 0.35, "y": 0.35, "s": s})
	if trovao.alive:
		t.append({"kind": "trovao", "pos": trovao.pos, "r": 0.7, "y": trovao.y})
	if lab != null:
		t.append_array(lab.targets())
	if torre != null and torre.visible:
		t.append_array(torre.targets())
	return t


func attack() -> void:
	if not G.has_arm or not G.can_act():
		return
	if hold_obj != null:
		throw_obj()
		return
	var fighters: Array = []
	for a in [player.arm1, player.arm2]:
		if a.visible:
			fighters.append(a)
	arm_alt = (arm_alt + 1) % fighters.size()
	var a: Node3D = fighters[arm_alt]
	if a.atk_t >= 0.0 and a.atk_t < 0.32:
		return
	var pp := player.global_position
	var best = null
	var bd := 5.5
	for t in targets():
		if t.kind == "trovao" and t.y > 2.6:
			continue
		var tp: Vector3 = t.pos
		var d: float = Vector2(tp.x - pp.x, tp.z - pp.z).length() - t.r
		if d < bd:
			bd = d
			best = t
	if best != null:
		var bp: Vector3 = best.pos
		player.yaw = atan2(bp.x - pp.x, bp.z - pp.z)
		player.body.rotation.y = player.yaw
	a.atk_t = 0.0
	a.hit_done = false
	a.on_hit = do_hit
	Sfx.play("whoosh")
	player.RG.atk = 1.0
	player.RG.atk_side = a.side


func do_hit() -> void:
	var pp := player.global_position
	var fx := sin(player.body.rotation.y)
	var fz := cos(player.body.rotation.y)
	var dmg := (2 if G.owned("arm2") > 0 else 1) + (1 if G.bonus_on("marta") else 0)
	for t in targets():
		var tp: Vector3 = t.pos
		var dx := tp.x - pp.x
		var dz := tp.z - pp.z
		var d := Vector2(dx, dz).length()
		if d - t.r > 3.6:
			continue
		if d > 1.2 and (dx * fx + dz * fz) / d < 0.55:
			continue
		if absf(t.y - (pp.y + 1.2)) > 2.2:
			continue
		hit_target(t, dmg, false)


func hit_target(t: Dictionary, dmg: int, thrown: bool) -> void:
	match t.kind:
		"lab":
			lab.hit(t, dmg, thrown)
		"torre":
			torre.hit(t, dmg, thrown)
		"tower":
			smash_tower(t.tw)
		"min":
			kill_minion(t.m)
		"spider":
			kill_spider(t.s)
		"olhudo":
			hit_olhudo(t.o, dmg, thrown)
		"trovao":
			if thrown or trovao.tired > 0.0:
				hit_trovao()
		"boss":
			if boss.stun > 0.0:
				boss_hit(dmg)
			else:
				Sfx.play("block")
				burst(Vector3(boss.pos.x, 1.4, boss.pos.z), Color("#cbb2ff"), 8, 3.0)
				if hint_cd <= 0.0:
					say("Mestra M.", "Bloqueado! No escuro ela é forte. Primeiro a luz ({usar}), depois o golpe.", 3.0)
					hint_cd = 6.0


func smash_tower(tw: Dictionary) -> void:
	tw.alive = false
	Sfx.play("smash")
	add_xp(8)
	var pp := player.global_position
	for c in tw.cubes:
		var rb: RigidBody3D = c
		rb.freeze = false
		rb.collision_layer = 8
		var away := (rb.global_position - pp)
		away.y = 0
		away = away.normalized()
		rb.apply_central_impulse((away * randf_range(1.5, 2.5) + Vector3(randf_range(-0.5, 0.5), randf_range(1.0, 2.0), randf_range(-0.5, 0.5))) * rb.mass * 3.0)
		rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.3)
	spawn_coin(tw.pos.x, 0, tw.pos.z, true)
	spawn_coin(tw.pos.x, 0, tw.pos.z, true)
	if G.phase == "training":
		marker_pts = []
		var all_down := true
		for t2 in towers:
			if t2.alive:
				all_down = false
				marker_pts.append(t2.pos + Vector3(0, 1.9, 0))
		if all_down:
			towers_done()


func hit_olhudo(o: Node3D, dmg: int, thrown: bool) -> void:
	var pp := player.global_position
	var fx: float = sin(o.yaw)
	var fz: float = cos(o.yaw)
	var dx: float = pp.x - o.pos.x
	var dz: float = pp.z - o.pos.z
	var d := maxf(0.001, Vector2(dx, dz).length())
	var behind: bool = (dx * fx + dz * fz) / d < 0.25
	if o.state != "alert" and (behind or thrown):
		kill_olhudo(o, true)
		return
	o.hp -= dmg
	Sfx.play("hit")
	burst(Vector3(o.pos.x, 1.25, o.pos.z), Color.WHITE, 8, 3.0)
	o.flash = 0.2
	if o.hp <= 0:
		kill_olhudo(o, false)
		return
	if o.state != "alert":
		o.alert()


func kill_olhudo(o: Node3D, surprise: bool) -> void:
	o.alive = false
	o.show_me(false)
	stats.foes += 1
	burst(Vector3(o.pos.x, 1.25, o.pos.z), o.col, 22, 4.0)
	Sfx.play("smash")
	for i in (5 if surprise else 3):
		spawn_coin(o.pos.x, 0, o.pos.z, true)
	add_xp(25 if surprise else 15)
	if surprise:
		stats.takedowns += 1
		toast("Pego de surpresa! +bônus")
		Sfx.play("levelup")
	else:
		toast("Olhudo derrotado!")


func hit_trovao() -> void:
	trovao.hp -= 1
	trovao.flash = 0.25
	Sfx.play("hit")
	burst(Vector3(trovao.pos.x, trovao.y, trovao.pos.z), Color("#ffd23f"), 12, 3.0)
	if trovao.hp <= 0:
		burst(Vector3(trovao.pos.x, trovao.y, trovao.pos.z), Color("#c9c3ff"), 26, 4.0)
		for i in 5:
			spawn_coin(trovao.pos.x, 0, trovao.pos.z, true)
		add_xp(30)
		stats.foes += 1
		trovao.kill()
		say("Trovãozinho", "Buáá! Eu só faço barulho, juro!", 2.4)
	else:
		toast("Trovãozinho: %d de vida" % trovao.hp)


# ---------------------------------------------------------------- laço principal
func _process(dt: float) -> void:
	_watch_fps(dt)
	dt = minf(dt, 0.05)
	G.time += dt
	# timers
	for i in range(timers.size() - 1, -1, -1):
		timers[i].t -= dt
		if timers[i].t <= 0.0:
			var f: Callable = timers[i].fn
			timers.remove_at(i)
			f.call()
	_update_dialog(dt)
	# entrada de movimento: teclado + controle + joystick de toque
	var mv := Vector2(Input.get_axis("esquerda", "direita"), Input.get_axis("tras", "frente"))
	mv += ui.joy_vec() * Vector2(1, -1) + test_move
	player.move_in = mv
	player.jump_hold = Input.is_action_pressed("pular") or test_jump_hold or (ui.jump_btn != null and ui.jump_btn.down)
	# lendo uma fala: o mundo espera (dt 0 para o herói, inimigos e chefes); a cena da mamãe continua
	var wdt := 0.0 if G.reading else dt
	if not G.paused() and not G.reading:
		player.step(dt)
	else:
		player._animate(dt)
	_update_camera(dt)
	room.animate(dt, player.global_position)
	casa.update(dt)
	if lab != null:
		lab.update(wdt)
	if torre != null:
		torre.update(wdt)
	mestras.update(wdt)
	ui.update_power(player)
	_update_world(wdt)
	# dica de interação
	var it = null
	if (G.can_act() or G.phase == "explore") and not G.reading:
		it = nearest_inter()
	ui.set_prompt(it.label if it != null else "", it != null and it.get("hint", false))


func _update_world(dt: float) -> void:
	var pp := player.global_position
	var paused := G.paused()
	door_talk_cd -= dt
	hint_cd -= dt
	tv_cd -= dt
	if room.tv_mode != 0:
		tv_t -= dt
		if tv_t <= 0.0:
			tv_off()
	# pacote caindo do teto
	if pkg.visible:
		if not pkg_s.landed:
			pkg_s.vy -= 20.0 * dt
			pkg_s.y += pkg_s.vy * dt
			if pkg_s.y <= 0.0:
				pkg_s.y = 0.0
				if absf(pkg_s.vy) > 3.0:
					pkg_s.vy *= -0.3
					Sfx.play("thump")
					shake = 0.2
				else:
					pkg_s.landed = true
					pkg_s.vy = 0.0
					marker_pts = [pkg_s.pos + Vector3(0, 1.4, 0)]
					ui.set_obj("Abra o pacote misterioso!")
					beam_m.albedo_color.a = 0.25
			pkg.position = pkg_s.pos + Vector3(0, pkg_s.y, 0)
		if pkg_s.lid_v != null:
			var lv: Vector3 = pkg_s.lid_v
			lv.y -= 14.0 * dt
			pkg_s.lid_v = lv
			pkg_lid.position += lv * dt
			pkg_lid.rotation.x += dt * 5.0
			if pkg_lid.position.y < -5.0:
				pkg_s.lid_v = null
				pkg.visible = false
		beam_m.albedo_color.a = maxf(0.0, beam_m.albedo_color.a - dt * (0.0 if G.phase == "package" else 0.3))
	# moedas
	var magnet := G.owned("magnet") > 0
	for i in range(coins.size() - 1, -1, -1):
		var c: Dictionary = coins[i]
		var g: Node3D = c.g
		c.age += dt
		if c.vel != null:
			var v: Vector3 = c.vel
			v.y -= 14.0 * dt
			g.position += v * dt
			g.position.x = clampf(g.position.x, -G.RX + 0.3, G.RX - 0.3)
			g.position.z = clampf(g.position.z, -G.RZ + 0.3, G.RZ - 0.3)
			var gy := G.ground_at(g.position.x, g.position.z, 0, g.position.y) + 0.4
			if g.position.y <= gy and v.y < 0.0:
				g.position.y = gy
				if absf(v.y) > 2.0:
					v.y *= -0.4
				else:
					c.vel = null
					c.base = gy
			if c.vel != null:
				c.vel = v
		else:
			g.position.y = c.base + sin(G.time * 3.0 + c.ph) * 0.08
		g.rotation.y += dt * 3.0
		# moeda colada na câmera atrapalha a visão: esconde
		g.visible = g.position.distance_to(camera.global_position) > 1.1
		var d := g.position.distance_to(pp + Vector3(0, 0.9, 0))
		var mr := 6.0 if G.bonus_on("ada") else (4.0 if magnet else 0.0)     # o robô da Ada busca as moedas
		if mr > 0.0 and d < mr and c.age > 0.6 and not paused:
			g.position = g.position.lerp(pp + Vector3(0, 0.9, 0), minf(1.0, dt * 6.0))
		if _touches(g.position, pp, 0.85, 0.3) and c.age > 0.35 and not paused:
			g.queue_free()
			coins.remove_at(i)
			G.coins += 1
			Sfx.play("coin", randf_range(0.97, 1.05))
			once_xp("firstcoin", 2)
			hud()
	var flat_c := Basis.from_euler(Vector3(PI / 2, 0, 0))
	var vis := 0
	for c in coins:
		var cg: Node3D = c.g
		if cg.visible and vis < coin_mm.instance_count:
			coin_mm.set_instance_transform(vis, Transform3D(Basis.from_euler(Vector3(0, cg.rotation.y, 0)) * flat_c, cg.position))
			vis += 1
	coin_mm.visible_instance_count = vis
	# corações
	for i in range(hearts_up.size() - 1, -1, -1):
		var h: Dictionary = hearts_up[i]
		var hg: Node3D = h.g
		h.t += dt
		hg.rotation.y += dt * 2.5
		hg.position.y = 0.7 + sin(h.t * 3.0) * 0.1
		if hg.position.distance_to(pp + Vector3(0, 0.7, 0)) < 1.0:
			G.hearts = mini(G.max_hearts, G.hearts + 1)
			hud()
			Sfx.play("magic")
			hg.queue_free()
			hearts_up.remove_at(i)
		elif h.t > 12.0:
			hg.queue_free()
			hearts_up.remove_at(i)
	# partículas
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		var m: MeshInstance3D = p.m
		p.life -= dt
		var v2: Vector3 = p.v
		v2.y -= 9.0 * dt
		p.v = v2
		m.position += v2 * dt
		m.scale = Vector3.ONE * maxf(0.05, p.life / 0.8)
		if p.life <= 0.0:
			m.queue_free()
			parts.remove_at(i)
	for i in range(dusts.size() - 1, -1, -1):
		var d: Dictionary = dusts[i]
		var dm: MeshInstance3D = d.m
		d.life -= dt
		dm.position += (d.v as Vector3) * dt
		d.v = (d.v as Vector3) * maxf(0.0, 1.0 - dt * 5.0)
		# cresce e depois some encolhendo (no site a transparência por objeto não funciona)
		var pr := clampf(1.0 - d.life / 0.45, 0.0, 1.0)
		dm.scale = Vector3.ONE * maxf(0.02, (0.6 + pr * 1.4) * (1.0 - pr * pr))
		if d.life <= 0.0:
			dm.queue_free()
			dusts.remove_at(i)
	# marcadores
	for i in markers.size():
		var mk := markers[i]
		mk.visible = i < marker_pts.size() and not paused
		if mk.visible:
			mk.position = marker_pts[i] + Vector3(0, 0.6 + sin(G.time * 4.0) * 0.15, 0)
			mk.rotation.y += dt * 3.0
	# ganchos brilham quando você tem o Braço Gancho
	for r in rings:
		(r.glow as Sprite3D).modulate.a = (0.35 + sin(G.time * 3.0) * 0.15) if G.owned("hook") > 0 else 0.0
	# pilhas
	for p in pilhas:
		if p.got or not p.g.visible:
			continue
		p.g.position.y = p.base + sin(G.time * 2.5) * 0.1
		p.g.rotation.y += dt * 1.5
		if G.phase == "stealth" and _touches(p.g.position, pp, 1.1, 0.45):
			pilha_got(p)
	if G.phase == "stealth":
		var pts: Array = []
		for p in pilhas:
			if not p.got:
				pts.append(p.g.position + Vector3(0, 0.9, 0))
		marker_pts = pts
	_update_grabs(dt)
	if paused:
		return
	# inimigos
	alarm_lvl = 0
	var stealth := G.phase == "stealth"
	for o in olhudos:
		alarm_lvl = maxi(alarm_lvl, o.update(dt, stealth))
	ui.set_alarm((0.55 + sin(G.time * 8.0) * 0.25) if alarm_lvl > 0 else 0.0)
	var combat := G.phase in G.COMBAT
	for s in spiders.duplicate():
		s.update(dt, combat)
	_update_boss(dt)
	_update_minions(dt)
	trovao.update(dt, G.phase == "fight")
	if trovao.alive and trovao.tired > 0.0 and G.phase == "fight":
		pass
	# luzes acesas na luta apagam sozinhas depois de um tempo
	for id in lamp_t:
		lamp_cd[id] -= dt
		if lamp_t[id] > 0.0:
			lamp_t[id] -= dt
			if lamp_t[id] <= 0.0 and G.phase == "fight":
				room.set_lamp(id, false)
				lamp_cd[id] = 2.0
	if G.phase == "fight":
		var pts2: Array = []
		if boss.stun <= 0.0:
			for id in ["L1", "L2", "L3"]:
				if _lamp_can(id):
					pts2.append({"L1": Vector3(8.3, 2.4, -0.2), "L2": Vector3(4.35, 2.6, -6.55), "L3": Vector3(-8.7, 2.1, 1.4)}[id])
		if trovao.alive and trovao.tired > 0.0:
			pts2.push_front(Vector3(trovao.pos.x, trovao.y + 0.6, trovao.pos.z))
		marker_pts = pts2.slice(0, 4)


func _update_boss(dt: float) -> void:
	if boss.state == "hidden":
		return
	boss.t += dt
	var pp := player.global_position
	if boss.state == "emerge":
		var k := minf(1.0, boss.t / 2.5)
		boss.scl = lerpf(0.2, 1.0, k)
		boss.pos = Vector3(-4.4, 0, lerpf(-4.4, -2.6, k))
	if boss.state == "chase":
		if boss.stun > 0.0:
			boss.stun -= dt
		elif G.phase == "fight":
			var dx: float = pp.x - boss.pos.x
			var dz: float = pp.z - boss.pos.z
			var d := Vector2(dx, dz).length()
			if boss.slam != null:
				var s: Dictionary = boss.slam
				s.t += dt
				slam_ring.position = Vector3(boss.pos.x, 0.05, boss.pos.z)
				if s.t < 1.1:
					slam_m.albedo_color.a = 0.5 + sin(s.t * 25.0) * 0.4
				if s.t >= 1.1 and not s.hit:
					s.hit = true
					Sfx.play("slam")
					shake = 0.5
					burst(Vector3(boss.pos.x, 0.3, boss.pos.z), Color("#8a4dff"), 30, 6.0)
					slam_m.albedo_color.a = 0.0
					if d < 3.0 and pp.y < 0.6:
						hurt_player(boss.pos)
				if s.t > 1.8:
					boss.slam = null
			else:
				if d > 1.1:
					boss.pos.x += dx / d * boss.speed * dt
					boss.pos.z += dz / d * boss.speed * dt
				if d < 1.55 and pp.y < 2.6:
					hurt_player(boss.pos)
				boss.spawn_t -= dt
				if boss.spawn_t <= 0.0:
					spawn_minion()
					boss.spawn_t = 6.0 if boss.stage > 1 else 7.5
				if boss.stage >= 2:
					boss.slam_cd -= dt
					if boss.slam_cd <= 0.0 and d < 5.0:
						boss.slam = {"t": 0.0, "hit": false}
						boss.slam_cd = randf_range(4.5, 6.5)
						Sfx.play("giggle")
		boss.pos.x = clampf(boss.pos.x, -G.RX + 1, G.RX - 1)
		boss.pos.z = clampf(boss.pos.z, -G.RZ + 1, G.RZ - 1)
	if boss.state == "defeated":
		boss.scl = lerpf(boss.scl, 0.4, dt * 2.0)
	if boss.state == "leaving":
		var k2 := minf(1.0, boss.t / 2.5)
		boss.pos.x = lerpf(boss.pos.x, -0.1, dt * 1.5)
		boss.pos.z = lerpf(boss.pos.z, -5.2, dt * 1.5)
		boss.scl = lerpf(0.4, 0.05, k2)
		if k2 >= 1.0:
			boss.visible = false
			boss.state = "hidden"
			after(1.0, func():
				for dd in room.arm_doors:
					dd.want = 0.0)
	var stunned: bool = boss.stun > 0.0 and boss.state == "chase"
	var slam_y := 0.0
	if boss.slam != null:
		var st: float = boss.slam.t
		slam_y = st * 1.6 if st < 1.0 else maxf(0.0, 1.6 - (st - 1.0) * 12.0)
	var hy: float = (1.4 if boss.state in ["chase", "emerge"] else 1.0) * minf(1.0, boss.scl * 1.5)
	boss.position = Vector3(boss.pos.x, hy + slam_y + sin(G.time * 2.2) * 0.04 - (0.15 if stunned else 0.0), boss.pos.z)
	boss.scale = Vector3.ONE * boss.scl * (1.0 + sin(G.time * 5.0) * 0.03)
	var look := Vector3(pp.x, boss.position.y, pp.z)
	if look.distance_to(boss.position) > 0.2:
		boss.look_at(look, Vector3.UP, true)
	if stunned:
		boss.rotation.z = sin(G.time * 6.0) * 0.2
	boss.animate_wisps(4.0)
	boss.shield.visible = boss.state == "chase" and not stunned
	boss.shield_m.albedo_color.a = 0.08 + sin(G.time * 4.0) * 0.03
	boss.stars.visible = stunned
	boss.stars.rotation.y += dt * 4.0
	if boss.slam == null:
		slam_m.albedo_color.a = 0.0
	if boss.flash > 0.0:
		boss.flash -= dt
	boss.set_look(stunned)


func _update_minions(dt: float) -> void:
	var pp := player.global_position
	for m in minions.duplicate():
		m.t += dt
		var dx: float = pp.x - m.pos.x
		var dz: float = pp.z - m.pos.z
		var d := Vector2(dx, dz).length()
		if G.phase == "fight" and d > 0.5:
			m.pos.x += dx / d * 2.3 * dt
			m.pos.z += dz / d * 2.3 * dt
		if d < 0.75 and pp.y < 1.5:
			hurt_player(m.pos)
		m.position = Vector3(m.pos.x, 0.55 + absf(sin(m.t * 6.0)) * 0.35, m.pos.z)
		var look := Vector3(pp.x, m.position.y, pp.z)
		if look.distance_to(m.position) > 0.2:
			m.look_at(look, Vector3.UP, true)
		m.animate_wisps(6.0)
