extends Node
## Procura BOLSÕES: cantinhos do chão (atrás de móveis, entre móvel e parede) onde o herói
## consegue cair ou entrar, mas de onde não dá para voltar andando. Para cada bolsão o herói
## tenta sair andando e pulando em 8 direções. Se não sai, é um lugar onde ele fica PRESO.
## Rodar:  godot --headless --fixed-fps 30 res://tests/teste_bolsao.tscn
##         (AREA=quarto|casa|lab, SEMPULO2=1 para testar sem o pulo duplo)

var main: Node3D
var phase := "boot"
var wait := 0
var areas: Array = []
var area_i := 0
var floor_y := 0.0
var cells := {}           # Vector2i -> true (chão livre onde o herói cabe)
var comp := {}            # Vector2i -> número do pedaço de chão
var pockets: Array = []   # [{id, cells, center}]
var pk_i := 0
var dir_i := 0
var t := 0.0
var fails := 0
var total_pk := 0
const STEP := 0.25
const DIRS := [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true
	main.talk_auto = true     # teste: as falas passam sozinhas


func _has_floor(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 0.2, 0), 5)
	q.exclude = [main.player.get_rid()]
	return not main.player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _setup(a: String) -> void:
	cells.clear()
	comp.clear()
	pockets.clear()
	var x0 := 0.0
	var x1 := 0.0
	var z0 := 0.0
	var z1 := 0.0
	var start := Vector3.ZERO
	match a:
		"quarto":
			x0 = -8.8; x1 = 8.8; z0 = -6.8; z1 = 6.8
			floor_y = 0.0
			start = Vector3(0, 0, 2.0)
		"casa":
			var C = main.casa
			x0 = C.OX - 12.0; x1 = C.OX + 12.0; z0 = -16.0; z1 = 8.0
			floor_y = 0.0
			start = C.ENTRY
		"lab":
			var L = main.lab
			x0 = L.X(-20.0); x1 = L.X(58.0); z0 = L.Z0; z1 = L.ZW
			floor_y = L.FY
			start = L.ENTRY
	var nx := int((x1 - x0) / STEP)
	var nz := int((z1 - z0) / STEP)
	for i in nx + 1:
		for k in nz + 1:
			var p := Vector3(x0 + i * STEP, floor_y + 0.03, z0 + k * STEP)
			if main.player.fits_at(p) and _has_floor(p):
				cells[Vector2i(i, k)] = p
	# pedaços de chão ligados (andando)
	var n := 0
	var start_c := Vector2i(roundi((start.x - x0) / STEP), roundi((start.z - z0) / STEP))
	var order: Array = cells.keys()
	order.sort_custom(func(u, v): return (u - start_c).length_squared() < (v - start_c).length_squared())
	for c0 in order:
		if comp.has(c0):
			continue
		var list := [c0]
		comp[c0] = n
		var qi := 0
		while qi < list.size():
			var c: Vector2i = list[qi]
			qi += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = c + d
				if cells.has(nb) and not comp.has(nb):
					comp[nb] = n
					list.append(nb)
		if n > 0 and list.size() > 150:
			# pedaço grande (outra plataforma do laboratório, separada por fosso): é uma área, não um cantinho
			print("[bolsao] %s: outra área com %d pontos" % [a, list.size()])
		elif n > 0:
			# o bolsão: testa a partir do ponto do meio
			var sum := Vector3.ZERO
			for c in list:
				sum += cells[c]
			var mid: Vector3 = sum / list.size()
			var best: Vector2i = list[0]
			for c in list:
				if (cells[c] as Vector3).distance_to(mid) < (cells[best] as Vector3).distance_to(mid):
					best = c
			pockets.append({"id": n, "size": list.size(), "p": cells[best]})
		else:
			print("[bolsao] %s: chão principal com %d pontos" % [a, list.size()])
		n += 1
	print("[bolsao] %s: %d bolsões para testar" % [a, pockets.size()])
	total_pk += pockets.size()


func _cell_of(p: Vector3) -> Vector2i:
	var a: String = areas[area_i]
	var x0: float = -8.8 if a == "quarto" else (main.casa.OX - 12.0 if a == "casa" else main.lab.X(-20.0))
	var z0: float = -6.8 if a == "quarto" else (-16.0 if a == "casa" else main.lab.Z0)
	return Vector2i(roundi((p.x - x0) / STEP), roundi((p.z - z0) / STEP))


func _process(_dt: float) -> void:
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.02)
	match phase:
		"boot":
			wait += 1
			if wait > 20:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				G.up = {"arm2": 1, "hook": 1, "grab": 1, "jump2": 1} if OS.get_environment("SEMPULO2") == "" else {"arm2": 1, "hook": 1, "grab": 1}
				main.apply_upgrades()
				main.clear_talk()
				var want := OS.get_environment("AREA")
				areas = ["quarto", "casa", "lab"] if want == "" else want.split(",")
				phase = "area"
		"area":
			if area_i >= areas.size():
				print("[bolsao] %d bolsões testados, %d sem saída" % [total_pk, fails])
				print("[bolsao] RESULTADO: %s" % ("TUDO CERTO" if fails == 0 else "%d FALHAS" % fails))
				get_tree().quit(0 if fails == 0 else 1)
				return
			var a: String = areas[area_i]
			if a == "lab" and main.lab == null:
				main.start_bonus()
				return
			main.set_area(a)
			_setup(a)
			pk_i = 0
			phase = "pocket"
		"pocket":
			if pk_i >= pockets.size():
				area_i += 1
				phase = "area"
				return
			dir_i = 0
			_begin()
			phase = "try"
		"try":
			main.clear_talk()
			G.phase = "bonus" if areas[area_i] == "lab" else "explore"
			G.hearts = G.max_hearts
			main.cam_yaw = 0.0
			main.player.cam_yaw = 0.0
			main.test_move = DIRS[dir_i]
			var dt := minf(get_process_delta_time(), 0.05)
			if (t > 0.05 and t - dt <= 0.05) or (t > 0.35 and t - dt <= 0.35):
				main.player.jump_press()
			t += dt
			if t >= 1.6:
				var pk: Dictionary = pockets[pk_i]
				var pp: Vector3 = main.player.global_position
				var c := _cell_of(pp)
				var out: bool = pp.y > floor_y + 0.3 or (comp.has(c) and comp[c] != pk.id)
				if out:
					pk_i += 1
					phase = "pocket"
				else:
					dir_i += 1
					if dir_i >= DIRS.size():
						fails += 1
						var p0: Vector3 = pk.p
						print("[bolsao] SEM SAÍDA [%s] em (%.2f, %.2f) com %d pontos" % [areas[area_i], p0.x, p0.z, pk.size])
						pk_i += 1
						phase = "pocket"
					else:
						_begin()


func _begin() -> void:
	var pl = main.player
	pl.reset_moves()
	pl.velocity = Vector3.ZERO
	pl.on_ground = true
	pl.invuln = 9.0
	pl.global_position = pockets[pk_i].p
	t = 0.0
