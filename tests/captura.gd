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
			main.dark_room(0.62, true)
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
		["chefe", func():
			for o in main.olhudos:
				o.show_me(false)
				o.alive = false
			G.phase = "fight"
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
		["corredor", func():
			main.clear_talk()
			main.next_line()
			main.casa.mom_pos = Vector3(main.casa.OX - 4.8, 0, -7.0)
			main.casa.mom_yaw = PI
			main.casa.mom.play("Idle_Lantern")
			main.casa.shake = 1.0
			main.cam_focus = main.casa.mom
			main.cam_box = Rect2(main.casa.OX - 6.0, -14.5, 14.0, 19.0)
			main.cam_yaw = 0.15
			main.cam_pitch = 0.25],
		["luz_casa", func():
			main.casa.shake = 0.0
			main.casa.lights_k = 0.01
			main.dark_room(1.1)
			main.cam_focus = null
			main.casa.mom_pos = main.player.global_position + Vector3(-1.6, 0, -0.4)
			main.casa._face_each_other()
			main.casa.mom.play("Idle_Talking")
			main.say("Mamãe", "Coragem não é não ter medo. É sentir o medo e ir mesmo assim.", 30.0)
			main.cam_box = Rect2(main.casa.SALA.position.x + 0.4, main.casa.SALA.position.y + 0.4, 13.2, 9.2)
			main.cam_yaw = 2.0
			main.cam_pitch = 0.15],
	]


func _process(dt: float) -> void:
	t += dt
	if t < 1.6:
		return
	if i > 0:
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir + "/%02d_%s.png" % [i - 1, shots[i - 1][0]])
		print("foto ", shots[i - 1][0], " cam=", main.camera.global_position, " hit=", main.spring.get_hit_length(), " player=", main.player.global_position)
	if i >= shots.size():
		get_tree().quit()
		return
	shots[i][1].call()
	i += 1
	t = 0.0
