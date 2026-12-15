extends Node
## Tira fotos do jogo em vários momentos (para conferir o visual). Salva em user://fotos/.
## Rodar: godot res://tests/captura.tscn

var main: Node3D
var shots := []
var i := 0
var t := 0.0
var dir := ""


func _ready() -> void:
	dir = OS.get_environment("FOTOS")
	if dir == "":
		dir = "user://fotos"
	DirAccess.make_dir_recursive_absolute(dir)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true      # teste: não muda os gráficos sozinho
	main.talk_auto = true     # teste: as falas passam sozinhas
	shots = [
		["menu", func(): pass],
		["nivel1", func():
			main.ui.name_edit.text = "Tomtom"
			main.start_game()
			main.player.global_position = Vector3(2.0, 0, 3.5)
			main.cam_yaw = 0.6
			main.cam_pitch = 0.3],
		["janela", func():
			main.player.global_position = Vector3(5.5, 0, 0.5)
			main.cam_yaw = -2.0
			main.cam_pitch = 0.25],
		["bracos", func():
			G.has_arm = true
			G.up = {"arm2": 1, "hook": 1, "grab": 1}
			main.player.backpack.visible = true
			main.apply_upgrades()
			main.player.global_position = Vector3(-1.0, 0, 1.0)
			main.cam_yaw = 2.6
			main.cam_pitch = 0.2],
		["furtividade", func():
			main.set_mood("apagao")
			for id in ["L1", "L2", "L3"]:
				main.room.set_lamp(id, false)
			G.phase = "stealth"
			for o in main.olhudos:
				o.show_me(true)
			for p in main.pilhas:
				p.g.visible = true
			main.spawn_spider(-1, 1)
			main.player.global_position = Vector3(-1.0, 0, 1.5)
			main.cam_yaw = 0.2
			main.cam_pitch = 0.6],
		["armario", func():
			# herói em cima do armário (escalada) com a pilha do nível 2 ao lado
			for o in main.olhudos:
				o.show_me(false)
			for sp in main.spiders.duplicate():
				main.kill_spider(sp, true)
			main.set_mood("quarto")
			G.phase = "explore"
			G.hearts = G.max_hearts
			for p in main.pilhas:
				p.g.visible = true
			main.player.reset_moves()      # tira o empurrão da aranha da foto anterior
			main.player.invuln = 2.0
			main.player.global_position = Vector3(0.6, 3.45, -6.2)
			main.player.yaw = 0.3
			main.cam_yaw = 0.35
			main.cam_pitch = 0.22
			main.snap_camera()],
		["chefe", func():
			for o in main.olhudos:
				o.show_me(false)
				o.alive = false
			G.phase = "fight"
			main.clear_talk()
			main.boss.visible = true
			main.boss.state = "chase"
			main.boss.scl = 1.0
			main.boss.pos = Vector3(-2, 0, -1)
			main.trovao.spawn_at(Vector3(0, 0, 0))
			main.player.global_position = Vector3(1.0, 0, 3.0)
			main.cam_yaw = 0.4
			main.cam_pitch = 0.3],
		["luz", func():
			main.lamp_on("L3")
			main.player.global_position = Vector3(2.0, 0, 4.0)
			main.boss.pos = Vector3(-1, 0, 0)
			main.cam_yaw = 0.5
			main.cam_pitch = 0.35],
		["sombra_perto", func():
			main.clear_talk()
			for id in ["L1", "L2", "L3"]:
				main.lamp_t[id] = 0.0
				main.room.set_lamp(id, false)
			main.set_mood("sombra")
			main.boss.stun = 0.0
			main.boss.slam = null
			main.boss.pos = Vector3(-1.6, 0, -1.2)
			main.player.reset_moves()
			main.player.invuln = 3.0
			main.player.global_position = Vector3(0.4, 0, 2.2)
			main.player.yaw = atan2(-2.0, -3.4)
			main.cam_yaw = main.player.yaw + PI + 0.7
			main.cam_pitch = 0.1
			main.snap_camera()],
		["sombra_golpe", func():
			main.boss.shatter(0.55, 0.0)     # fica espalhada para a foto
			main.boss.flash = 0.0
			main.boss.pos = Vector3(-1.2, 0, -0.6)
			main.player.global_position = Vector3(0.2, 0, 1.6)
			main.player.yaw = atan2(-1.4, -2.2)
			main.cam_yaw = main.player.yaw + PI - 0.4
			main.cam_pitch = 0.2
			main.snap_camera()],
		["oficina", func():
			G.coins = 40
			G.phase = "explore"
			main.open_shop()],
		["casa", func():
			main.ui.show_modal("shop", false)
			main.boss.visible = false
			main.trovao.visible = false
			main.casa.enter()
			main.clear_talk()
			main.player.global_position = main.casa.MOM_HOME + Vector3(2.2, 0, 1.2)
			main.cam_yaw = 1.2
			main.cam_pitch = 0.22
			main.snap_camera()],
		["conversa", func():
			main.casa.talked = true
			G.phase = "cutscene"
			main.casa._face_each_other()
			main.casa.mom.play("Idle_Talking")
			main.say("Mamãe", "Quer saber um segredo? Desde pequena eu morro de medo do corredor do porão.", 30.0)
			main.cam_yaw = 2.2
			main.cam_pitch = 0.12],
		["mae_perto", func():
			main.clear_talk()
			main.casa.mom_pos = main.casa.MOM_HOME
			main.casa.mom_yaw = 1.9
			main.casa.mom.play("Idle_Lantern")
			main.casa.torch_aim_t = main.casa.AIM_WALK
			main.cam_focus = main.casa.mom
			main.cam_dist = 2.6
			main.cam_yaw = 1.9 + PI - 0.5
			main.cam_pitch = 0.05],
		["mae_anda", func():
			main.cam_dist = 7.0
			main.casa.talked = true
			main.casa.mom_pos = Vector3(main.casa.OX - 4.8, 0, -3.0)
			main.casa.mom.rotation.y = PI
			main.casa._walk([Vector3(main.casa.OX - 4.8, 0, -12.0)], 2.0, func(): pass)
			main.cam_focus = main.casa.mom
			main.cam_box = Rect2(main.casa.OX - 6.0, -14.5, 14.0, 19.0)
			main.cam_yaw = 0.5
			main.cam_pitch = 0.3],
		["corredor", func():
			main.clear_talk()
			main.casa.path.clear()
			main.casa.talked = true
			main.casa.mom_pos = Vector3(main.casa.OX - 4.8, 0, -7.4)
			main.casa.mom_yaw = PI
			main.casa.mom.play("Spell_Simple_Idle")
			main.casa.torch_aim_t = main.casa.AIM_UP
			main.casa.gather = 1.0
			main.casa.lantern_boost = 0.6
			main.say("Mamãe", "Vocês são feitas de medo. O medo pode até falar comigo, mas quem decide sou eu.", 30.0)
			main.cam_focus = main.casa.mom
			main.cam_box = Rect2(main.casa.OX - 6.0, -14.5, 14.0, 19.0)
			main.cam_yaw = 0.15
			main.cam_pitch = 0.25],
		["luz_casa", func():
			main.casa.gather = 1.0
			main.casa.dispel = 1.0
			main.casa.lights_k = 0.01
			main.set_mood("casa_acesa")
			main.cam_focus = null
			main.casa.mom_pos = main.player.global_position + Vector3(-1.9, 0, -0.5)
			main.casa._face_each_other()
			main.casa.mom.play("Idle_Talking")
			main.clear_talk()
			main.say("Mamãe", "Coragem não é não ter medo. É sentir o medo e agir mesmo assim.", 30.0)
			main.cam_box = Rect2(main.casa.SALA.position.x + 0.4, main.casa.SALA.position.y + 0.4, 13.2, 9.2)
			main.cam_yaw = 2.0
			main.cam_pitch = 0.15],
		["quiz", func():
			main.clear_talk()
			main.mestras.open("amelia")],
		["lab", func():
			main.ui.show_modal("quiz", false)
			G.phase = "explore"
			main.clear_talk()
			main.start_bonus()
			main.clear_talk()
			G.phase = "bonus"
			var L = main.lab
			L.stage = "dash"
			L.mom_pos = Vector3(L.X(-13.0), L.FY, 1.5)
			main.player.global_position = Vector3(L.X(-15.5), L.FY, -1.0)
			main.cam_yaw = -1.0
			main.cam_pitch = 0.25
			main.snap_camera()],
		["lab_fosso", func():
			var L = main.lab
			L.mom_pos = L._mom_spot(-4.0)
			main.learn_power("dash")
			main.player.global_position = Vector3(L.X(-9.0), L.FY, 0.5)
			main.player.yaw = PI / 2
			main.cam_yaw = -PI / 2 - 0.9
			main.cam_pitch = 0.3
			main.snap_camera()],
		["lab_lanterna", func():
			var L = main.lab
			main.player.dash_t = 0.0
			L._break_wall(Vector3(1, 0, 0))
			main.clear_talk()
			G.phase = "bonus"
			L.stage = "luz"
			L._spawn_minis()
			main.learn_power("luz")
			main.player.global_position = Vector3(L.X(15.0), L.FY, -1.5)
			main.player.yaw = PI
			main.player.light_t = 30.0
			main.cam_yaw = 0.5
			main.cam_pitch = 0.25
			main.snap_camera()],
		["lab_escudo", func():
			var L = main.lab
			main.player.light_t = 0.0
			L._luz_done()
			main.clear_talk()
			G.phase = "bonus"
			L.stage = "escudo"
			main.learn_power("escudo")
			main.player.global_position = Vector3(L.X(33.0), L.FY, 0.0)
			main.player.yaw = PI / 2
			main.player.shield_t = 30.0
			for c in L.cannons:
				L._fire(c.pos, (main.player.global_position + Vector3(0, 1.3, 0) - c.pos).normalized() * 4.0, 0, false)
			main.cam_yaw = -PI / 2 - 0.7
			main.cam_pitch = 0.2
			main.snap_camera()],
		["lab_robo", func():
			var L = main.lab
			main.player.shield_t = 0.0
			L._escudo_done()
			main.clear_talk()
			G.phase = "bonus"
			L.stage = "robo"
			L.robot.state = "aim"
			L.robot.t = 0.0
			L.mom_pos = L._mom_spot(44.0)
			main.player.global_position = Vector3(L.X(46.0), L.FY, 1.0)
			main.player.yaw = PI / 2
			main.cam_yaw = -PI / 2 - 0.5
			main.cam_pitch = 0.22
			main.snap_camera()],
		["torre", func():
			# chefe 2: subindo a Torre do Vento, a Vertigem voando ao lado
			main.dq.clear()          # (a foto pula as falas do laboratório, que ainda estavam na fila)
			main.d_cur = null
			G.reading = false
			main.ui.hide_dialog()
			main.start_torre()
			main.clear_talk()
			main.timers.clear()
			var T = main.torre
			T.start_fight()
			T.gust_cd = 99.0
			var p: Vector3 = T.plats[4].pos
			main.player.reset_moves()
			main.player.global_position = p + Vector3(0, 0.03, 0)
			var a := atan2(p.x - T.TX, p.z)
			var tang := Vector3(cos(a), 0, -sin(a))      # sentido da subida
			main.player.yaw = atan2(tang.x, tang.z)
			T.V.ang = a + 0.9
			T.V.pos = Vector3(T.TX + sin(a + 0.9) * 7.6, p.y + 3.4, cos(a + 0.9) * 7.6)
			main.cam_yaw = main.player.yaw + PI + 0.35
			main.cam_pitch = 0.25
			main.player.invuln = 0.0
			main.snap_camera()],
		["torre_alto", func():
			# lá no alto: acima do mar de nuvens, numa plataforma velha que balança
			var T = main.torre
			T.gust_cd = 99.0
			var si: int = T.SHAKY_AT[1]
			var p: Vector3 = T.plats[si - 1].pos
			main.player.reset_moves()
			main.player.global_position = p + Vector3(0, 0.03, 0)
			var q: Vector3 = T.plats[si].pos
			main.player.yaw = atan2(q.x - p.x, q.z - p.z)
			T.plats[si].state = "treme"
			T.plats[si].t = 0.8
			main.clear_talk()
			main.cam_yaw = main.player.yaw + PI - 0.5
			main.cam_pitch = 0.12
			main.player.invuln = 0.0
			T.V.pos = Vector3(T.TX - 9.0, p.y + 5.0, -6.0)
			main.snap_camera()],
		["torre_farol", func():
			var T = main.torre
			var b: Dictionary = T.beacons[1]
			var p: Vector3 = T.plats[b.plat].pos
			main.player.reset_moves()
			main.player.global_position = p.lerp(Vector3(b.pos.x, p.y, b.pos.z), 0.3) + Vector3(0, 0.03, 0)
			T._light_beacon(b)
			main.clear_talk()
			T.V.pos = T.V.stun_pos
			var out: Vector3 = (Vector3(p.x, 0, p.z) - Vector3(T.TX, 0, 0)).normalized()
			main.player.yaw = atan2(out.x, out.z) + 0.5
			main.cam_yaw = atan2(out.x, out.z) + PI + 0.9
			main.cam_pitch = 0.35
			main.snap_camera()],
		["ponte", func():
			# ponte das nuvens com a Lanterna acesa: falsas rosadas, verdadeiras douradas
			var T = main.torre
			for b in T.beacons:
				b.lit = true
			T._start_ponte()
			main.clear_talk()
			var p: Vector3 = T.plats[T.plats.size() - 1].pos + Vector3(-1.6, 0, 1.2)
			main.player.reset_moves()
			main.player.global_position = p + Vector3(0, 0.03, 0)
			main.player.light_t = 0.0 if OS.get_environment("NOBEAM") != "" else 6.0
			var a := atan2(p.x - T.TX, p.z)
			main.player.yaw = a + PI / 2
			main.cam_yaw = a - 0.5
			main.cam_pitch = 0.3
			T.V.ang = a + PI - 0.6        # a Vertigem do outro lado (não tampa o herói na foto)
			T.V.pos = Vector3(T.TX + sin(T.V.ang) * 8.5, T.deck.pos.y + 3.0, cos(T.V.ang) * 8.5)
			main.snap_camera()],
		["final", func():
			# luta final no topo: a Vertigem sopra e joga nuvens tontas, o herói se protege com o escudo
			var T = main.torre
			main.player.light_t = 0.0
			main.player.reset_moves()
			main.player.global_position = T.deck.pos + Vector3(0.6, 0.03, 1.2)
			T._start_final()
			main.clear_talk()
			T.gust_cd = 99.0
			T.puff_cd = 99.0
			T._throw_puff(main.player.global_position)
			main.player.shield_t = 3.0
			main.player.yaw = PI
			main.cam_yaw = 0.4
			main.cam_pitch = 0.3
			main.snap_camera()],
	]


func _want(n: String) -> bool:
	var f := OS.get_environment("SHOTS")
	return f == "" or n in f.split(",")


func _process(dt: float) -> void:
	t += dt
	var wait := 1.6
	if i > 0 and not _want(shots[i - 1][0]):
		wait = 0.3
	if t < wait:
		return
	if i > 0 and _want(shots[i - 1][0]):
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir + "/%02d_%s.png" % [i - 1, shots[i - 1][0]])
		print("foto ", shots[i - 1][0])
		if OS.get_environment("DEBUG") != "":
			print("   heroi ", main.player.global_position, " visivel ", main.player.body.visible, " invuln ", main.player.invuln, " camera ", main.camera.global_position, " fase ", G.phase)
	if i >= shots.size():
		get_tree().quit()
		return
	shots[i][1].call()
	i += 1
	t = 0.0
