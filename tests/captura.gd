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
	]


func _process(dt: float) -> void:
	t += dt
	if t < 1.6:
		return
	if i > 0:
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir + "/%02d_%s.png" % [i - 1, shots[i - 1][0]])
		print("foto ", shots[i - 1][0])
	if i >= shots.size():
		get_tree().quit()
		return
	shots[i][1].call()
	i += 1
	t = 0.0
