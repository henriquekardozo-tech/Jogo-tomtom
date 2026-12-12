extends Node
## Teste automático: joga a fase inteira sozinho (sem ninguém no controle) e confere se nada quebra.
## Rodar:  godot --headless res://tests/teste_automatico.tscn

var main: Node3D
var step := 0
var t := 0.0
var log_lines: Array[String] = []
var ok := true


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)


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
	if total > 300.0:
		say("FALHOU  o teste demorou demais (parou no passo %d, fase '%s')" % [step, G.phase])
		get_tree().quit(1)
		return
	# acelera as falas
	if main.d_cur != null:
		main.d_t = minf(main.d_t, 0.05)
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
			# testa gancho: pendura, balança e pula para outro gancho
			main.player.global_position = Vector3(-0.5, 0, 4.5)
			main.player.start_zip(main.rings[0])
			_next()
		10:
			if t > 1.2:
				check(main.player.hang != null, "pendurado no gancho")
				var it2 = main.nearest_inter()
				check(it2 != null and it2.label.begins_with("Pular para"), "pode pular para o próximo gancho")
				main.interact()
				_next()
		11:
			if t > 1.5:
				check(main.player.hang != null, "pegou o próximo gancho")
				main.player.jump_press()
				_next()
		12:
			if t > 0.15:
				check(main.player.hang == null and main.player.zip == null, "soltou do gancho com um pulo")
				main.player.reset_moves()
				# escalar: encosta na escrivaninha (topo 1,2 m) e pula andando para ela
				main.cam_yaw = 0.0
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
			# a mamãe vai sozinha até a caixa de luz
			if main.casa.lights_k > 0.0 and not mom_far:
				mom_far = true
				check(main.casa.mom.global_position.z < -12.0, "mamãe foi sozinha até o fundo do corredor")
				check(main.player.global_position.z > -6.0, "o herói ficou esperando na sala")
			if G.phase == "end" or t > 90.0:
				check(main.casa.lights_k >= 1.0, "a luz da casa voltou")
				check(main.casa.done, "conversa final com a mamãe")
				check(G.phase == "end", "fase 1 completa")
				say("moedas %d, nível %d, xp %d" % [G.coins, G.hero_lv, G.xp])
				say("RESULTADO: " + ("TUDO CERTO" if ok else "TEM PROBLEMA"))
				get_tree().quit(0 if ok else 1)


var maxy := 0.0
var mom_far := false
var pressed := false


func _next() -> void:
	if step == 12:
		step = 50
		t = 0.0
		return
	step += 1
	t = 0.0
