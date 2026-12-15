extends Node
## Mede a CÂMERA: o herói anda por vários lugares (quarto, casa, laboratório) e o teste anota
## quantas vezes a câmera ficou colada nele (perto demais para ver o caminho) e quantas vezes
## uma parede ou um móvel ficou na frente, tapando o herói.
## Rodar:  godot --headless --fixed-fps 30 res://tests/teste_camera.tscn   (AREA=quarto|casa|lab|torre)

var main: Node3D
var phase := "boot"
var wait := 0
var areas: Array = []
var area_i := 0
var pts: Array = []
var pi_ := 0
var leg := 0
var t := 0.0
var frames := 0
var close_n := 0
var hid_n := 0
var worst := {}
var worst_close := {}
var vis: Array = []        # [nome, AABB] dos desenhos grandes da área (para achar o que tapa a visão)
var vis_hits := {}
var vis_n := 0
var fails := 0
var out_n := 0            # câmera fora da casa (atrás da parede ou acima do teto)
var out_where := {}
const LEGS := [Vector2(0, 1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1)]
const LEG_T := 1.2


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true
	main.talk_auto = true     # teste: as falas passam sozinhas


func _grid(x0: float, x1: float, z0: float, z1: float, y: float, stp: float) -> void:
	var x := x0
	while x <= x1:
		var z := z0
		while z <= z1:
			var p := Vector3(x, y + 0.03, z)
			if main.player.fits_at(p):
				pts.append(p)
			z += stp
		x += stp


func _setup(a: String) -> void:
	pts.clear()
	match a:
		"quarto":
			_grid(-8.0, 8.0, -6.0, 6.0, 0.0, 2.0)
		"casa":
			var C = main.casa
			_grid(C.OX - 11.0, C.OX + 11.0, -15.0, 7.0, 0.0, 2.0)
		"lab":
			var L = main.lab
			_grid(L.X(-19.0), L.X(56.0), L.Z0 + 0.6, L.Z1 - 0.6, L.FY, 3.0)
		"torre":
			var T = main.torre
			_grid(T.TX - 10.0, T.TX + 10.0, -10.0, 10.0, 0.0, 3.0)
			for pl in T.plats:
				var p: Vector3 = pl.pos + Vector3(0, 0.03, 0)
				if main.player.fits_at(p):
					pts.append(p)
	# só pontos dentro do lugar (a grade passava para fora da casa, onde o herói caía no vazio)
	if a != "torre":
		pts = pts.filter(func(p): return _inside(a, p + Vector3(0, 1.0, 0)))
	print("[camera] %s: %d pontos" % [a, pts.size()])
	vis.clear()
	vis_hits.clear()
	vis_n = 0
	var root: Node = main.room if a == "quarto" else (main.casa if a == "casa" else (main.lab if a == "lab" else main.torre))
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.has_meta("nofade"):
			continue      # (o facho da lanterna é só luz, não tapa nada)
		var bb: AABB = gi.global_transform * gi.get_aabb()
		if bb.size.x < 0.25 and bb.size.y < 0.25 and bb.size.z < 0.25:
			continue
		vis.append([str(root.get_path_to(gi)), bb, gi])
	frames = 0
	close_n = 0
	hid_n = 0
	out_n = 0
	out_where.clear()


## A câmera está dentro do lugar (não atrás de uma parede nem acima do teto)?
func _inside(a: String, c: Vector3) -> bool:
	match a:
		"quarto":
			return absf(c.x) < G.RX + 0.05 and absf(c.z) < G.RZ + 0.05 and c.y < G.WH
		"casa":
			var C = main.casa
			var in_sala: bool = C.SALA.grow(0.05).has_point(Vector2(c.x, c.z))
			var in_corr: bool = c.x > C.CORR_X0 - 0.05 and c.x < C.CORR_X1 + 0.05 and c.z > C.CORR_Z0 - 0.05 and c.z < C.SALA.position.y + 0.05
			return (in_sala or in_corr) and c.y < C.H
		"lab":
			var L = main.lab
			return c.x > L.X(L.XA) - 0.05 and c.x < L.X(L.XE) + 0.05 and c.z > L.Z0 - 0.05 and c.z < L.ZW + 0.05 and c.y < L.TOP
	return true


func _seen(cam: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam, p, 5)
	q.exclude = [main.player.get_rid()]
	return main.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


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
				G.up = {"arm2": 1, "jump2": 1}
				main.apply_upgrades()
				main.clear_talk()
				var want := OS.get_environment("AREA")
				areas = ["quarto", "casa", "lab", "torre"] if want == "" else want.split(",")
				phase = "area"
		"area":
			if area_i >= areas.size():
				print("[camera] RESULTADO: %s" % ("TUDO CERTO" if fails == 0 else "%d FALHAS" % fails))
				get_tree().quit(0 if fails == 0 else 1)
				return
			var a: String = areas[area_i]
			if a == "lab" and main.lab == null:
				main.start_bonus()
				return
			if a == "torre" and main.torre == null:
				main.start_torre()
				main.torre.V.n.visible = false
				return
			if a == "casa":
				main.casa.enter()
			main.set_area(a)
			_setup(a)
			pi_ = 0
			phase = "start"
		"start":
			if pi_ >= pts.size():
				var a: String = areas[area_i]
				var pc := 100.0 * close_n / maxf(1, frames)
				var ph := 100.0 * hid_n / maxf(1, frames)
				var po := 100.0 * out_n / maxf(1, frames)
				print("[camera] %s: câmera colada %.1f%% do tempo, herói tapado %.1f%%, câmera fora da casa %.2f%%" % [a, pc, ph, po])
				var ko := out_where.keys()
				ko.sort_custom(func(u, w): return out_where[u] > out_where[w])
				for k in ko.slice(0, 8):
					print("[camera]   fora %3d  %s" % [out_where[k], k])
				if OS.get_environment("DESENHOS") != "":
					print("[camera]   algum desenho na frente: %.1f%% (amostras)" % (300.0 * vis_n / maxf(1, frames)))
					var ks := vis_hits.keys()
					ks.sort_custom(func(u, w): return vis_hits[u] > vis_hits[w])
					for k in ks.slice(0, 14):
						print("[camera]   %5d  %s" % [vis_hits[k], k])
				if OS.get_environment("ONDE") != "":
					var kk := worst_close.keys()
					kk.sort_custom(func(u, w): return worst_close[u] > worst_close[w])
					for k in kk.slice(0, 16):
						print("[camera]   colada %3d  em %s" % [worst_close[k], k])
				worst_close.clear()
				if pc > 6.0 or ph > 4.0 or po > 0.3:
					fails += 1
					print("[camera] FALHOU em %s" % a)
				area_i += 1
				phase = "area"
				return
			var pl = main.player
			pl.reset_moves()
			pl.global_position = pts[pi_]
			pl.invuln = 9.0
			main.cam_yaw = float(pi_ % 8) * PI / 4.0
			main.cam_pitch = 0.36
			main.snap_camera()
			leg = 0
			t = 0.0
			phase = "walk"
		"walk":
			main.clear_talk()
			G.phase = {"lab": "bonus", "torre": "free"}.get(areas[area_i], "explore")
			G.hearts = G.max_hearts
			main.test_move = LEGS[leg]
			var dt := minf(get_process_delta_time(), 0.05)
			# pula (e pula de novo no ar) em algumas pernas: pulando, a câmera subia acima do teto da casa
			if leg % 2 == 1 and ((t < 0.25 and t + dt >= 0.25) or (t < 0.55 and t + dt >= 0.55)):
				main.player.jump_press()
			t += dt
			if t > 0.4:
				# mede depois da câmera ter tempo de se ajeitar
				frames += 1
				var cam: Vector3 = main.camera.global_position
				var pp: Vector3 = main.player.global_position
				var head := pp + Vector3(0, 1.7, 0)
				var chest := pp + Vector3(0, 1.1, 0)
				if not _inside(areas[area_i], cam):
					out_n += 1
					var ko2 := "%.0f,%.1f,%.0f cam %.1f,%.1f,%.1f" % [pp.x, pp.y, pp.z, cam.x, cam.y, cam.z]
					out_where[ko2] = out_where.get(ko2, 0) + 1
				if cam.distance_to(head) < 2.2:
					close_n += 1
					var kc := "%.0f,%.1f,%.0f perna %d" % [pp.x, pp.y, pp.z, leg]
					worst_close[kc] = worst_close.get(kc, 0) + 1
				if frames % 3 == 0:
					var any := false
					for v in vis:
						var bb: AABB = v[1]
						if (v[2] as GeometryInstance3D).transparency > 0.4:
							continue      # já está transparente (a câmera apaga o que fica na frente)
						if bb.has_point(cam) and bb.size.y < 5.0:
							vis_hits["DENTRO " + v[0]] = vis_hits.get("DENTRO " + v[0], 0) + 1
							any = true
						elif bb.intersects_segment(cam, head) and bb.intersects_segment(cam, chest):
							vis_hits[v[0]] = vis_hits.get(v[0], 0) + 1
							any = true
					if any:
						vis_n += 1
				if not _seen(cam, head) and not _seen(cam, chest):
					hid_n += 1
					var k := "%.0f,%.0f" % [pp.x, pp.z]
					worst[k] = worst.get(k, 0) + 1
			if t >= LEG_T:
				t = 0.0
				leg += 1
				if leg >= LEGS.size():
					main.test_move = Vector2.ZERO
					pi_ += 1
					phase = "start"
