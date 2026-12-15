extends Node
## Teste automático: joga a fase inteira sozinho (sem ninguém no controle) e confere se nada quebra.
## (quarto, casa, laboratório e o chefe 2 na Torre do Vento)
## Rodar:  godot --headless res://tests/teste_automatico.tscn

var main: Node3D
var step := 0
var t := 0.0
var log_lines: Array[String] = []
var ok := true


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.perf_off = true      # teste: não muda os gráficos sozinho
	main.talk_auto = true     # teste: as falas passam sozinhas


func say(s: String) -> void:
	print("[teste] ", s)


func check(cond: bool, what: String) -> void:
	if cond:
		say("OK  " + what)
	else:
		say("FALHOU  " + what)
		ok = false


func wait_phase(ph: String, max_t: float) -> bool:
	return G.phase == ph or t > max_t


var total := 0.0


func _process(dt: float) -> void:
	t += dt
	total += dt
	if total > 800.0:
		say("FALHOU  o teste demorou demais (parou no passo %d, fase '%s')" % [step, G.phase])
		get_tree().quit(1)
		return
	# acelera as falas
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.05)
	if step >= 23 and step <= 29 and main.lab == null:
		say("FALHOU  sem laboratório")
		get_tree().quit(1)
		return
	match step:
		0:
			if t > 0.5:
				main.ui.name_edit.text = "Teste"
				main.start_game()
				check(G.phase == "explore", "começou no nível 1")
				_next()
		1:
			if t > 0.5:
				main.player.global_position = Vector3(7.2, 0, 0.6)
				_next()
		2:
			if t > 0.3:
				var it = main.nearest_inter()
				check(it != null and it.label == "Ler a carta", "carta aparece para ler")
				main.interact()
				check(G.phase == "letter", "carta aberta")
				main.letter_ok()
				_next()
		3:
			if main.pkg_s.landed or t > 6.0:
				check(main.pkg_s.landed, "pacote caiu no tapete")
				main.player.global_position = Vector3(0.5, 0, 2.3)
				_next()
		4:
			if t > 0.3:
				main.interact()
				check(G.phase == "opening", "pacote aberto")
				_next()
		5:
			if G.phase == "power" or t > 5.0:
				check(G.phase == "power", "janela de novo poder")
				main.power_ok()
				check(G.phase == "training" and G.has_arm, "ganhou o braço e está treinando")
				_next()
		6:
			# derruba as torres andando até elas e atacando
			for tw in main.towers:
				if tw.alive:
					main.player.global_position = tw.pos + Vector3(0, 0, 1.2)
					main.attack()
					break
			if G.phase != "training" or t > 10.0:
				check(G.phase in ["explore2", "lvlcard"], "torres derrubadas")
				_next()
		7:
			if G.phase == "lvlcard" or t > 6.0:
				check(G.phase == "lvlcard", "fim do nível 1")
				G.coins = 200
				main.lvlcard_shop()
				check(G.phase == "shop", "oficina aberta")
				for id in ["jump2", "arm2", "hook", "grab", "heart", "heart", "magnet"]:
					main.buy(id)
				check(main.arm_count() == 4, "4 braços depois da oficina")
				main.close_shop()
				_next()
		8:
			if G.phase == "stealth" or t > 12.0:
				check(G.phase == "stealth", "nível 2 começou (furtividade)")
				_next()
		9:
			# testa gancho: pula e SEGURA o pulo perto de um gancho -> o braço agarra
			main.player.reset_moves()
			main.player.global_position = Vector3(-0.5, 0, 4.5)
			main.test_jump_hold = true
			main.player.jump_press()
			_next()
		10:
			if t > 1.6:
				check(main.player.hang != null, "pulando e segurando o pulo, o braço agarrou o gancho")
				var it2 = main.nearest_inter()
				check(it2 != null and it2.get("hint", false), "dica de como soltar e pegar o próximo gancho")
				first_ring = main.player.hang.ring if main.player.hang != null else null
				main.player.jump_press()      # solta, mas continua segurando
				_next()
		11:
			if t > 1.8:
				check(main.player.hang != null and main.player.hang.ring != first_ring, "continuou segurando e pegou o próximo gancho")
				main.test_jump_hold = false
				main.player.jump_press()
				_next()
		12:
			if t > 0.15:
				check(main.player.hang == null and main.player.zip == null, "soltou do gancho com um pulo")
				main.player.reset_moves()
				# escalar: encosta na escrivaninha (topo 1,2 m) e pula andando para ela
				main.cam_yaw = 0.0
				main.player.cam_yaw = 0.0     # (a câmera só passa o giro para o herói depois do passo dele)
				main.player.global_position = Vector3(7.0, 0, -0.3)
				main.test_move = Vector2(1, 0)
				_next()
		50:
			if t > 0.4 and not pressed:
				pressed = true
				main.player.jump_press()
			if t > 2.0:
				var y: float = main.player.global_position.y
				check(absf(y - 1.2) < 0.15, "escalou a escrivaninha (altura %.2f)" % y)
				main.test_move = Vector2.ZERO
				# quicar na cama
				main.player.global_position = Vector3(-4.4, 1.05, -5.6)
				main.player.vy = 0.0
				pressed = false
				step = 51
				t = 0.0
		51:
			if t > 0.5 and not pressed:
				pressed = true
				main.player.jump_press()
			if t > 0.6 and t < 1.6:
				maxy = maxf(maxy, main.player.global_position.y)
			if t > 2.5:
				check(maxy > 3.3, "super pulo na cama (subiu até %.1f m)" % maxy)
				step = 13
				t = 0.0
		13:
			# pega as pilhas (teleportando perto)
			var left := 0
			for p in main.pilhas:
				if not p.got:
					left += 1
					main.player.global_position = p.g.position - Vector3(0, 0.6, 0)
					main.player.vy = 0.0
					break
			if left == 0 or t > 8.0:
				check(left == 0, "pegou as 3 pilhas")
				_next()
		14:
			if G.phase == "lvlcard" or t > 15.0:
				check(G.phase == "lvlcard", "fim do nível 2")
				main.lvlcard_go()
				_next()
		15:
			if G.phase == "fight" or t > 20.0:
				check(G.phase == "fight", "luta com a Sombra começou")
				_next()
		16:
			# acende luz e bate na Sombra até vencer
			G.hearts = G.max_hearts
			if main.boss.stun <= 0.0:
				for id in ["L1", "L2", "L3"]:
					if main._lamp_can(id):
						main.lamp_on(id)
						break
			if main.trovao.alive:
				main.trovao.tired = 1.0
				main.hit_trovao()
			if main.boss.stun > 0.0:
				main.player.global_position = main.boss.pos + Vector3(0, 0, 1.6)
				main.attack()
			if G.phase != "fight" or t > 40.0:
				check(G.phase == "win" or G.phase == "free", "Sombra derrotada")
				_next()
		17:
			if G.phase == "free" or t > 20.0:
				check(G.phase == "free", "pode sair do quarto")
				main.player.global_position = Vector3(-8.0, 0, 3.5)
				_next()
		18:
			if t > 0.3:
				main.interact()
				_next()
		19:
			if G.phase == "casa" or t > 5.0:
				check(G.phase == "casa", "saiu do quarto e chegou na sala")
				check(main.player.global_position.x < -30.0, "herói está na casa")
				_next()
		20:
			if t > 0.5:
				main.player.global_position = main.casa.MOM_HOME + Vector3(1.6, 0, 0.4)
				_next()
		21:
			if t > 0.3:
				var it = main.nearest_inter()
				check(it != null and it.label == "Conversar com a mamãe", "dá para conversar com a mamãe")
				main.interact()
				_next()
		22:
			# a mamãe (a Mestra) vai sozinha, enfrenta as sombras e religa a luz
			if main.casa.lights_k > 0.0 and not mom_far:
				mom_far = true
				check(main.casa.mom.global_position.z < -12.0, "mamãe foi sozinha até o fundo do corredor")
				check(main.player.global_position.z > -6.0, "o herói ficou observando na sala")
				check(main.casa.dispel >= 0.99, "a sombra grande sumiu na luz da lanterna dela")
			if main.lab != null or t > 90.0:
				check(main.casa.lights_k >= 1.0, "a luz da casa voltou")
				check(main.casa.done, "conversa com a mamãe e ida para o laboratório")
				check(main.lab != null, "chegou ao laboratório da Mestra (fase bônus)")
				_next()
		23:
			if G.phase == "power" or t > 60.0:
				check(G.phase == "power", "Mestra ensina o primeiro poder")
				main.power_ok()
				check(main.lab.stage == "dash" and "dash" in G.powers, "aprendeu o Impulso")
				_next()
		24:
			var L = main.lab
			if t > 0.5 and t < 0.6:
				# cair no fosso volta para a beirada
				main.player.global_position = Vector3(L.X(-3.0), 0.6, 3.0)
			if t > 1.2 and not fell_ok:
				fell_ok = true
				check(main.player.global_position.y > L.FY - 0.2, "caiu no fosso de espuma e voltou para a beirada")
				main.player.global_position = Vector3(L.X(8.3), L.FY, 0.0)
				main.player.yaw = PI / 2
				main.player.body.rotation.y = PI / 2
			if t > 1.6 and not dashed:
				dashed = true
				main.player.use_power()
			if L.wall_broken or t > 6.0:
				check(L.wall_broken, "o Impulso derrubou a parede de caixas")
				_next()
		25:
			if G.phase == "power" or t > 30.0:
				check(G.phase == "power", "Mestra ensina a Lanterna")
				main.power_ok()
				check(main.lab.stage == "luz" and G.power == "luz", "aprendeu a Lanterna")
				_next()
		26:
			var L = main.lab
			var si := -1
			for i in L.sensors.size():
				if not L.sensors[i].done:
					si = i
					break
			if si >= 0:
				var sp: Vector3 = L.sensors[si].pos
				var stand := sp + (Vector3(0, 0, 5.0) if sp.z < -5.0 else Vector3(-5.0, 0, 0))
				main.player.global_position = Vector3(stand.x, L.FY, stand.z)
				var yw := atan2(sp.x - stand.x, sp.z - stand.z)
				main.player.yaw = yw
				main.player.body.rotation.y = yw
				if main.player.light_t <= 0.0:
					main.player.pw_cd.luz = 0.0
					main.player.use_power()
			if L.stage != "luz" or t > 40.0:
				check(L.stage == "luz_ok", "acendeu os 3 sensores com a Lanterna")
				_next()
		27:
			if G.phase == "power" or t > 30.0:
				check(G.phase == "power", "Mestra ensina o Escudo")
				main.power_ok()
				check(main.lab.stage == "escudo" and G.power == "escudo", "aprendeu o Escudo")
				_next()
		28:
			var L = main.lab
			main.player.global_position = Vector3(L.X(33.0), L.FY, 0.0)
			if main.player.shield_t <= 0.2:
				main.player.pw_cd.escudo = 0.0
				main.player.use_power()
			if L.stage != "escudo" or t > 60.0:
				check(L.stage == "escudo_ok", "devolveu as bolinhas e desligou os 2 canhões")
				_next()
		29:
			var L = main.lab
			if L.stage == "robo":
				var r: Dictionary = L.robot
				var pp: Vector3 = main.player.global_position
				if pp.x < L.X(42.0):
					main.player.global_position = Vector3(L.X(46.0), L.FY, 0.0)
				if r.state == "dark":
					G.power = "luz"
					var rp: Vector3 = r.pos
					var yw := atan2(rp.x - pp.x, rp.z - pp.z)
					main.player.yaw = yw
					main.player.body.rotation.y = yw
					if main.player.light_t <= 0.0:
						main.player.pw_cd.luz = 0.0
						main.player.use_power()
				elif r.state == "stun":
					main.player.global_position = r.pos + Vector3(-1.9, 0, 0)
					main.attack()
				else:
					G.power = "escudo"
					if main.player.shield_t <= 0.2:
						main.player.pw_cd.escudo = 0.0
						main.player.use_power()
			if G.phase == "torre" or G.phase == "end" or t > 120.0:
				check(L.stage == "fim", "venceu o Robô R-0")
				check(L.done, "conversa final com a Mestra")
				check(main.torre != null and G.phase == "torre", "foi para a Torre do Vento e a luta com a Vertigem começou")
				if main.torre == null:
					_fim()
					return
				tb = 0
				tsub = 0
				_next()
		30:
			# chefe 2: acende cada Farol da Coragem e acerta a Vertigem enquanto ela está tonta
			var T = main.torre
			G.hearts = G.max_hearts
			main.player.invuln = 2.0
			if tb < T.beacons.size():
				var b: Dictionary = T.beacons[tb]
				var p: Vector3 = T.plats[b.plat].pos
				if tsub == 0:
					main.player.reset_moves()
					main.player.velocity = Vector3.ZERO
					main.player.global_position = p.lerp(Vector3(b.pos.x, p.y, b.pos.z), 0.6) + Vector3(0, 0.03, 0)
					T.best_i = -1
					T.checkpoint = main.player.global_position
					tsub = 1
					t = 0.0
				elif tsub == 1 and t > 0.3:
					main.interact()
					check(b.used and T.V.state == "tonta", "Farol da Coragem %d deixa a Vertigem tonta" % (tb + 1))
					tsub = 2
					t = 0.0
				elif tsub == 2:
					var vp: Vector3 = T.V.pos
					var pp: Vector3 = main.player.global_position
					main.player.yaw = atan2(vp.x - pp.x, vp.z - pp.z)
					if fmod(t, 0.45) < dt:
						main.attack()
					if T.V.state != "tonta" or t > 8.0:
						tb += 1
						tsub = 0
			elif tsub == 0 and not tdone:
				check(T.stage == "ponte", "com os 3 faróis a Vertigem foge e aparece a Ponte das Nuvens")
				# vai para o topo da torre (a ponte é testada no teste_torre): começa a luta final
				main.player.reset_moves()
				main.player.global_position = T.deck.pos + Vector3(0.9, 0.03, 0.9)
				T.best_i = T.plats.size() - 1
				tsub = 5
				t = 0.0
			elif tsub == 5:
				var pl = main.player
				pl.invuln = 9.0
				pl.shield_t = maxf(pl.shield_t, 0.5)
				T.puff_cd = 99.0
				var dp: Vector3 = T.deck.pos
				if pl.global_position.distance_to(dp) > 3.5:
					pl.reset_moves()
					pl.global_position = dp + Vector3(0.9, 0.03, 0.9)
				if T.V.state == "cansada":
					var vp: Vector3 = T.V.pos
					var tgt := Vector3(vp.x, dp.y + 0.03, vp.z) - Vector3(vp.x - dp.x, 0, vp.z - dp.z).normalized() * 1.6
					if pl.global_position.distance_to(tgt) > 0.6:
						pl.reset_moves()
						pl.global_position = tgt
					pl.yaw = atan2(vp.x - pl.global_position.x, vp.z - pl.global_position.z)
					if fmod(t, 0.45) < dt:
						main.attack()
				if T.stage == "topo" or t > 90.0:
					check(T.stage == "topo", "venceu a Vertigem no topo da torre")
					tsub = 0
					tb = 99
					tdone = true
					t = 0.0
			elif tdone and tsub == 0:
				main.player.reset_moves()
				main.player.global_position = T.deck.pos + Vector3(0.7, 0.03, 0.9)
				T.best_i = T.plats.size() - 1
				tsub = 1
				t = 0.0
			elif tsub == 1 and t > 0.6:
				main.interact()
				tsub = 2
			elif tsub == 2 and (G.phase == "end" or t > 40.0):
				check(G.phase == "end", "acendeu a luz da antena: fase 1 completa (com a fase bônus e o chefe 2)")
				_fim()


var tb := 0
var tdone := false
var first_ring = null
var tsub := 0


func _fim() -> void:
	say("moedas %d, nível %d, xp %d, poderes %s" % [G.coins, G.hero_lv, G.xp, str(G.powers)])
	say("RESULTADO: " + ("TUDO CERTO" if ok else "TEM PROBLEMA"))
	get_tree().quit(0 if ok else 1)


var maxy := 0.0
var mom_far := false
var fell_ok := false
var dashed := false
var pressed := false


func _next() -> void:
	if step == 12:
		step = 50
		t = 0.0
		return
	step += 1
	t = 0.0
