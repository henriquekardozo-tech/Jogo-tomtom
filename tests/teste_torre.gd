extends Node
## Testa o CHEFE 2 (a Torre do Vento, medo de altura):
## 1) a subida: de cada plataforma o herói consegue pular e escalar até a próxima (sem pulo duplo);
## 2) a rajada de vento empurra menos quando ele está agachado;
## 3) a luta: acende cada farol e acerta a Vertigem enquanto ela está tonta;
## 4) a Ponte das Nuvens: nuvem de mentira some ao pisar, a Lanterna revela, e dá para pular de nuvem em nuvem até o topo;
## 5) a luta no topo: o Escudo bloqueia as nuvens tontas e o vento, ela cansa e o braço acerta; depois a luz da antena.
## Rodar:  godot --headless --fixed-fps 30 res://tests/teste_torre.tscn

var main: Node3D
var T: Node3D
var phase := "boot"
var wait := 0
var fails := 0
var i := 0
var t := 0.0
var start := Vector3.ZERO
var push := [0.0, 0.0]
var bi := 0
var tries := 0
var fake_ref := {}
var route: Array = []
var ri := 0
var hits := 0
# câmera de verdade durante a subida (CAMERA=1: a câmera fica livre e o teste mede quando ela atrapalha)
var cam_free := OS.get_environment("CAMERA") != ""
var cam_frames := 0
var cam_close := 0
var cam_hid := 0
var cam_where := {}


func top_box() -> Dictionary:
	return T.plats[T.plats.size() - 1].c


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true
	main.talk_auto = true     # teste: as falas passam sozinhas


func _ok(c: bool, msg: String) -> void:
	print("[torre] %s  %s" % ["OK    " if c else "FALHOU", msg])
	if not c:
		fails += 1


## Anda na direção d (no mundo). Com CAMERA=1 converte para o jeito da câmera atual (como um jogador faria).
func _steer(d: Vector2) -> void:
	var dn := d.normalized() if d.length() > 0.3 else Vector2.ZERO
	if not cam_free:
		main.cam_yaw = 0.0
		main.player.cam_yaw = 0.0
		main.test_move = Vector2(dn.x, -dn.y)
		return
	var y: float = main.cam_yaw
	var fwd := Vector2(-sin(y), -cos(y))
	var right := Vector2(cos(y), -sin(y))
	main.test_move = Vector2(dn.dot(right), dn.dot(fwd))
	cam_frames += 1
	var cam: Vector3 = main.camera.global_position
	var pp: Vector3 = main.player.global_position
	var head := pp + Vector3(0, 1.7, 0)
	if cam.distance_to(head) < 2.2:
		cam_close += 1
		var k := "colada perto de %.0f,%.0f,%.0f" % [pp.x, pp.y, pp.z]
		cam_where[k] = cam_where.get(k, 0) + 1
	var q := PhysicsRayQueryParameters3D.create(cam, head, 5)
	q.exclude = [main.player.get_rid()]
	var q2 := PhysicsRayQueryParameters3D.create(cam, pp + Vector3(0, 1.0, 0), 5)
	q2.exclude = [main.player.get_rid()]
	var ss: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	if not ss.intersect_ray(q).is_empty() and not ss.intersect_ray(q2).is_empty():
		cam_hid += 1
		var k2 := "tapada perto de %.0f,%.0f,%.0f" % [pp.x, pp.y, pp.z]
		cam_where[k2] = cam_where.get(k2, 0) + 1


func _dt() -> float:
	return minf(get_process_delta_time(), 0.05)


func _fast_talk() -> void:
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.02)


func _place(p: Vector3) -> void:
	var pl = main.player
	pl.reset_moves()
	pl.velocity = Vector3.ZERO
	pl.on_ground = false
	pl.invuln = 9.0
	pl.global_position = p + Vector3(0, 0.03, 0)
	if T != null:
		T.best_i = -1
		T.checkpoint = p + Vector3(0, 0.03, 0)


func _process(_d: float) -> void:
	_fast_talk()
	match phase:
		"boot":
			wait += 1
			if wait > 20:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				G.has_arm = true
				G.up = {"arm2": 1, "hook": 1, "grab": 1}
				main.apply_upgrades()
				main.clear_talk()
				main.start_torre()
				T = main.torre
				phase = "intro"
		"intro":
			# espera a conversa do começo acabar
			if G.phase == "torre":
				_ok(T.V.state == "voa", "a Vertigem aparece e a luta começa")
				i = -1
				phase = "climb_start"
		"climb_start":
			if i >= T.plats.size() - 1:
				phase = "shaky_go"
				return
			var from: Vector3 = T.ENTRY if i < 0 else T.plats[i].pos
			var to: Vector3 = T.plats[i + 1].pos
			if i < 0:
				from = to + (Vector3(to.x, 0, to.z) - Vector3(T.TX, 0, 0)).normalized() * 2.6
				from.y = 0.0
			_place(from)
			start = from
			t = 0.0
			tries += 1
			T.gust = {}
			T.gust_cd = 99.0
			phase = "climb"
		"climb":
			G.phase = "torre"
			G.hearts = G.max_hearts
			T.gust_cd = 99.0
			var to: Vector3 = T.plats[i + 1].pos
			var pp: Vector3 = main.player.global_position
			var d := Vector2(to.x - pp.x, to.z - pp.z)
			_steer(d)      # anda na direção da próxima plataforma
			var dt := _dt()
			if t > 0.15 and t - dt <= 0.15:
				main.player.jump_press()
			if t > 1.3 and t - dt <= 1.3 and main.player.on_ground and pp.y < to.y - 0.5:
				main.player.jump_press()      # segunda tentativa, como uma criança faria
			t += dt
			var c: Dictionary = T.plats[i + 1].c
			var on: bool = main.player.on_ground and absf(pp.y - c.top) < 0.1 and pp.x > c.x0 - 0.2 and pp.x < c.x1 + 0.2 and pp.z > c.z0 - 0.2 and pp.z < c.z1 + 0.2
			if on or t > 3.2:
				main.test_move = Vector2.ZERO
				_ok(on, "subir da plataforma %d para a %d (terminou em %s)" % [i, i + 1, str(pp)])
				i += 1
				phase = "climb_start"
		"shaky_go":
			# fica parado numa plataforma velha: ela treme, cai, e a corda puxa para a última plataforma firme
			var si: int = T.SHAKY_AT[0]
			_place(T.plats[si].pos)
			T.checkpoint = T.plats[si - 1].pos + Vector3(0, 0.03, 0)
			main.test_move = Vector2.ZERO
			t = 0.0
			bi = 0
			phase = "shaky_run"
		"shaky_run":
			G.phase = "torre"
			G.hearts = G.max_hearts
			T.gust_cd = 99.0
			t += _dt()
			var sp: Dictionary = T.plats[T.SHAKY_AT[0]]
			if sp.state == "cai":
				bi = 1
			if t > T.SHAKY_T + 3.0:
				var pp: Vector3 = main.player.global_position
				_ok(bi == 1, "plataforma velha treme e cai quando o herói fica parado nela")
				_ok(absf(pp.y - T.checkpoint.y) < 0.3 and main.player.on_ground, "a corda puxa para a última plataforma firme (y %.2f, esperado %.2f)" % [pp.y, T.checkpoint.y])
				_ok(sp.state == "ok" and not sp.c.off, "a plataforma velha volta para o lugar")
				bi = 0
				phase = "gust_start"
		"gust_start":
			# rajada em pé e agachado, no meio da plataforma 4
			bi = 0
			phase = "gust_one"
		"gust_one":
			if bi >= 2:
				_ok(push[1] < push[0] * 0.4, "agachado o vento empurra bem menos (em pé %.2f, agachado %.2f)" % [push[0], push[1]])
				bi = 0
				phase = "fight_go"
				return
			var p: Vector3 = T.plats[4].pos
			_place(p)
			start = p
			main.sneak_toggle = bi == 1
			T.V.state = "voa"
			T.gust = {}
			T.gust_cd = 0.0
			t = 0.0
			phase = "gust_run"
		"gust_run":
			G.phase = "torre"
			main.test_move = Vector2.ZERO
			t += _dt()
			if OS.get_environment("DEBUG") != "" and int(t * 30) % 10 == 0:
				print("   vento %d t=%.2f agachado=%s rajada=%s knock=%s" % [bi, t, G.sneaking, str(T.gust.get("phase", "-")), str(main.player.knock)])
			var pp: Vector3 = main.player.global_position
			if t > 2.6 or pp.y < start.y - 0.5:
				push[bi] = Vector2(pp.x - start.x, pp.z - start.z).length() + (3.0 if pp.y < start.y - 0.5 else 0.0)
				main.sneak_toggle = false
				bi += 1
				phase = "gust_one"
		"fight_go":
			if bi >= T.beacons.size():
				_ok(T.stage == "ponte" and T.V.state == "alto", "com os 3 faróis ela foge para o alto e a Ponte das Nuvens aparece")
				phase = "fake_go"
				return
			var b: Dictionary = T.beacons[bi]
			var p: Vector3 = T.plats[b.plat].pos
			_place(p.lerp(Vector3(b.pos.x, p.y, b.pos.z), 0.6))
			t = 0.0
			phase = "fight_light"
		"fight_light":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			if t > 0.3:
				if OS.get_environment("DEBUG") != "":
					var it = main.nearest_inter()
					print("   farol %d: perto=%s usado=%s etapa=%s vertigem=%s pos=%s farol=%s" % [bi, it.label if it != null else "-", T.beacons[bi].used, T.stage, T.V.state, str(main.player.global_position), str(T.beacons[bi].pos)])
				main.interact()
				_ok(T.beacons[bi].used and T.V.state == "tonta", "farol %d acende e deixa a Vertigem tonta" % (bi + 1))
				t = 0.0
				phase = "fight_hit"
		"fight_hit":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			var vp: Vector3 = T.V.pos
			var pp: Vector3 = main.player.global_position
			main.player.yaw = atan2(vp.x - pp.x, vp.z - pp.z)
			if fmod(t, 0.45) < _dt():
				main.attack()
			if T.V.state != "tonta" or t > 7.0:
				_ok(T.V.hp <= T.HP - (bi + 1) * 2, "acertou a Vertigem tonta (vida %d)" % T.V.hp)
				bi += 1
				phase = "fight_go"
		"fake_go":
			# pisa numa nuvem de mentira (sem Lanterna): ela some e a corda segura
			var top: Dictionary = T.plats[T.plats.size() - 1]
			_place(top.pos)
			T.best_i = T.plats.size() - 1
			T.checkpoint = top.pos + Vector3(0, 0.03, 0)
			var fake: Dictionary = {}
			for cl in T.clouds:
				if not cl.real and cl.row == 1:
					fake = cl
			main.player.global_position = (fake.pos as Vector3) + Vector3(0, 0.05, 0)
			main.player.velocity = Vector3.ZERO
			fake_ref = fake
			t = 0.0
			phase = "fake_run"
		"fake_run":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			if t > 2.4:
				var pp: Vector3 = main.player.global_position
				_ok(fake_ref.c.off and absf(pp.y - T.checkpoint.y) < 0.3, "nuvem de mentira some quando pisa e a corda volta para o último lugar seguro (y %.2f)" % pp.y)
				phase = "lamp_go"
		"lamp_go":
			var top: Dictionary = T.plats[T.plats.size() - 1]
			_place(top.pos)
			G.powers = ["dash", "luz", "escudo"]
			G.power = "luz"
			main.player.pw_cd.luz = 0.0
			main.player.use_power()
			t = 0.0
			phase = "lamp_run"
		"lamp_run":
			G.phase = "torre"
			t += _dt()
			if t > 0.4:
				var all_seen := true
				var reals_ok := true
				for cl in T.clouds:
					if not cl.real and not (cl.seen and cl.c.off):
						all_seen = false
					if cl.real and cl.c.off:
						reals_ok = false
				_ok(all_seen and reals_ok, "a Lanterna revela as nuvens de mentira (e as de verdade continuam firmes)")
				route.clear()
				route.append(top_box())
				for k in T.CLOUD_ROWS:
					for cl in T.clouds:
						if cl.real and cl.row == k:
							route.append(cl.c)
				route.append(T.deck.c)
				ri = 0
				phase = "bridge_start"
		"bridge_start":
			if ri >= route.size() - 1:
				_ok(T.stage == "final", "chegou ao topo e a luta final começou")
				phase = "final_go"
				return
			var a: Dictionary = route[ri]
			_place(Vector3((a.x0 + a.x1) / 2.0, a.top, (a.z0 + a.z1) / 2.0))
			T.best_i = T.plats.size() - 1
			t = 0.0
			phase = "bridge"
		"bridge":
			G.phase = "torre"
			G.hearts = G.max_hearts
			var b: Dictionary = route[ri + 1]
			var to := Vector3((b.x0 + b.x1) / 2.0, b.top, (b.z0 + b.z1) / 2.0)
			var pp: Vector3 = main.player.global_position
			var d := Vector2(to.x - pp.x, to.z - pp.z)
			_steer(d)
			var dt := _dt()
			if t > 0.15 and t - dt <= 0.15:
				main.player.jump_press()
			if t > 1.3 and t - dt <= 1.3 and main.player.on_ground and pp.y < to.y - 0.5:
				main.player.jump_press()
			t += dt
			var on: bool = main.player.on_ground and absf(pp.y - b.top) < 0.12 and pp.x > b.x0 - 0.2 and pp.x < b.x1 + 0.2 and pp.z > b.z0 - 0.2 and pp.z < b.z1 + 0.2
			if on or t > 3.2:
				main.test_move = Vector2.ZERO
				_ok(on, "ponte: pulo %d de %d (terminou em %s)" % [ri + 1, route.size() - 1, str(pp)])
				ri += 1
				phase = "bridge_start"
		"final_go":
			# nuvem tonta: sem escudo deixa tonto, com escudo estoura
			G.phase = "torre"
			var pp: Vector3 = main.player.global_position
			main.player.invuln = 0.0
			main.player.shield_t = 0.0
			T._throw_puff(pp)
			T.puffs[T.puffs.size() - 1].pos = pp + Vector3(0, 1.1, 1.6)
			T.puffs[T.puffs.size() - 1].vel = Vector3(0, 0, -4.0)
			T.puff_cd = 99.0
			T.gust_cd = 99.0
			t = 0.0
			phase = "puff1"
		"puff1":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			if t > 1.2:
				_ok(main.player.dizzy_t > 0.0, "a nuvem tonta deixa o herói tonto")
				main.player.dizzy_t = 0.0
				var pp: Vector3 = main.player.global_position
				T._throw_puff(pp)
				T.puffs[T.puffs.size() - 1].pos = pp + Vector3(0, 1.1, 2.6)
				T.puffs[T.puffs.size() - 1].vel = Vector3(0, 0, -4.0)
				main.player.shield_t = 2.6
				t = 0.0
				phase = "puff2"
		"puff2":
			G.phase = "torre"
			t += _dt()
			if t > 1.2:
				_ok(main.player.dizzy_t <= 0.0 and T.puffs.is_empty(), "com o Escudo a nuvem tonta estoura (tonto %.2f, nuvens %d, escudo %.2f)" % [main.player.dizzy_t, T.puffs.size(), main.player.shield_t])
				T.gust_cd = 0.5
				T.puff_cd = 99.0
				hits = 0
				t = 0.0
				phase = "final_fight"
		"final_fight":
			G.phase = "torre"
			G.hearts = G.max_hearts
			t += _dt()
			var pl = main.player
			pl.invuln = 9.0
			pl.shield_t = maxf(pl.shield_t, 0.5)      # segura o Escudo nas rajadas
			T.puff_cd = 99.0
			var dp: Vector3 = T.deck.pos
			if pl.global_position.distance_to(dp) > 3.5:
				_place(dp + Vector3(0.9, 0.03, 0.9))
			if T.V.state == "cansada":
				var vp: Vector3 = T.V.pos
				var tgt := Vector3(vp.x, dp.y, vp.z) - Vector3(vp.x - dp.x, 0, vp.z - dp.z).normalized() * 1.6
				if pl.global_position.distance_to(tgt) > 0.6:
					_place(tgt)
				pl.yaw = atan2(vp.x - pl.global_position.x, vp.z - pl.global_position.z)
				if fmod(t, 0.45) < _dt():
					main.attack()
			if T.stage == "topo" or t > 90.0:
				_ok(T.stage == "topo", "venceu a Vertigem no topo (vida %d)" % T.V.hp2)
				_ok(Vector2(pl.knock.x, pl.knock.z).length() < 0.5, "o Escudo segura a rajada no topo")
				phase = "top_go"
		"top_go":
			_place(T.deck.pos + Vector3(0.7, 0, 0.9))
			t = 0.0
			phase = "top_use"
		"top_use":
			if t < 0.5:
				G.phase = "torre"
			t += _dt()
			if t > 0.5 and t - _dt() <= 0.5:
				main.interact()
			if G.phase == "end" or t > 40.0:
				_ok(G.phase == "end", "acendeu a luz da antena e a fase terminou")
				if cam_free:
					print("[torre] câmera livre: colada %.1f%%, tapada %.1f%% de %d quadros" % [100.0 * cam_close / maxf(1, cam_frames), 100.0 * cam_hid / maxf(1, cam_frames), cam_frames])
					var ks := cam_where.keys()
					ks.sort_custom(func(u, w): return cam_where[u] > cam_where[w])
					for k in ks.slice(0, 12):
						print("[torre]   %4d  %s" % [cam_where[k], k])
				print("[torre] RESULTADO: %s" % ("TUDO CERTO" if fails == 0 else "%d FALHAS" % fails))
				get_tree().quit(0 if fails == 0 else 1)
