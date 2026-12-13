extends Node
## Procura lugares onde o herói fica PRESO nos objetos.
## Coloca o herói em uma grade de pontos (chão e em cima dos móveis) e tenta sair
## andando e pulando em 8 direções. Se não sai de jeito nenhum, anota o lugar.
## Rodar:  godot --headless --fixed-fps 60 res://tests/teste_preso.tscn
##         (AREA=quarto|casa|lab para testar só uma parte; PASSO=0.5 muda a grade)

var main: Node3D
var pts: Array = []        # pontos a testar
var stuck: Array = []
var idx := 0
var dir_i := 0
var f := 0
var start := Vector3.ZERO
var best := 0.0
var phase := "boot"
var wait := 0
var areas: Array = []
var area_i := 0
var t_all := 0.0
const DIRS := [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]
const FR := 40


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true      # teste: não muda os gráficos sozinho
	main.talk_auto = true     # teste: as falas passam sozinhas


func _free_at(p: Vector3) -> bool:
	var pl: CharacterBody3D = main.player
	var q := PhysicsShapeQueryParameters3D.new()
	var cs: CollisionShape3D = null
	for ch in pl.get_children():
		if ch is CollisionShape3D:
			cs = ch
	q.shape = cs.shape
	q.transform = Transform3D(Basis.IDENTITY, p + cs.position)
	q.exclude = [pl.get_rid()]
	q.collision_mask = pl.collision_mask
	q.margin = 0.0
	return pl.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _grid(x0: float, x1: float, z0: float, z1: float, top_max: float) -> void:
	var stp := float(OS.get_environment("PASSO")) if OS.get_environment("PASSO") != "" else 0.5
	var x := x0
	while x <= x1:
		var z := z0
		while z <= z1:
			var hs := [0.0]
			for c in G.boxes:
				if c.get("off", false):
					continue
				if x > c.x0 and x < c.x1 and z > c.z0 and z < c.z1 and c.top > 0.05 and c.top < top_max:
					hs.append(c.top)
			for h in hs:
				var p := Vector3(x, h + 0.03, z)
				if _free_at(p):
					pts.append(p)
			z += stp
		x += stp


func _setup_area(a: String) -> void:
	pts.clear()
	match a:
		"quarto":
			_grid(-8.7, 8.7, -6.7, 6.7, 4.0)
		"casa":
			var C = main.casa
			_grid(C.OX - 12.0, C.OX + 12.0, -16.0, 8.0, 3.0)
		"lab":
			var L = main.lab
			_grid(L.X(0.0), L.X(50.0), L.Z0, L.ZW + 1.0, 6.0)
	print("[preso] área %s: %d pontos" % [a, pts.size()])


func _process(dt: float) -> void:
	t_all += dt
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.02)
	match phase:
		"boot":
			wait += 1
			if wait > 20:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				G.up = {"arm2": 1, "hook": 1, "grab": 1, "jump2": 1} if OS.get_environment("SEMPULO2") == "" else {"arm2": 1}
				main.player.backpack.visible = true
				main.apply_upgrades()
				main.clear_talk()
				var want := OS.get_environment("AREA")
				areas = ["quarto", "casa", "lab"] if want == "" else want.split(",")
				phase = "area"
		"area":
			if area_i >= areas.size():
				_report()
				return
			var a: String = areas[area_i]
			if a == "lab" and main.lab == null:
				main.start_bonus()
			main.clear_talk()
			_setup_area(a)
			idx = 0
			phase = "point"
		"point":
			if idx >= pts.size():
				area_i += 1
				phase = "area"
				return
			start = pts[idx]
			dir_i = 0
			best = 0.0
			_begin_try()
			phase = "try"
		"try":
			main.clear_talk()
			G.phase = "bonus" if areas[area_i] == "lab" else "explore"
			main.cam_yaw = 0.0
			main.player.cam_yaw = 0.0
			main.test_move = DIRS[dir_i]
			if f == 0 or f == 12:
				main.player.jump_press()
			f += 1
			var pp: Vector3 = main.player.global_position
			if f >= FR:
				# saiu do lugar? (andou para o lado ou mudou de andar; só pular no mesmo lugar não conta)
				best = maxf(Vector2(pp.x - start.x, pp.z - start.z).length(), absf(pp.y - start.y) * 1.6)
			if f >= FR:
				if best > 0.8:
					idx += 1
					phase = "point"
				else:
					dir_i += 1
					if dir_i >= DIRS.size():
						stuck.append({"p": start, "area": areas[area_i], "end": main.player.global_position})
						print("[preso] PRESO em (%.2f, %.2f, %.2f) [%s] -> terminou em %s" % [start.x, start.y, start.z, areas[area_i], str(main.player.global_position)])
						idx += 1
						phase = "point"
					else:
						_begin_try()


func _begin_try() -> void:
	var pl = main.player
	pl.climb = null
	pl.hang = null
	pl.zip = null
	pl.dash_t = 0.0
	pl.knock = Vector3.ZERO
	pl.mom = Vector3.ZERO
	pl.vy = 0.0
	pl.velocity = Vector3.ZERO
	pl.on_ground = false
	pl.invuln = 5.0
	G.hearts = G.max_hearts
	pl.global_position = start
	f = 0


func _report() -> void:
	main.test_move = Vector2.ZERO
	print("[preso] lugares presos: %d (%.0f s)" % [stuck.size(), t_all])
	get_tree().quit(0 if stuck.is_empty() else 1)
