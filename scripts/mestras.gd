extends Node3D
## CARTAS DAS MESTRAS: cartas brilhantes escondidas nas fases. Cada uma conta um pouco da
## história de uma mulher incrível e faz uma pergunta (a resposta está no texto).
## Acertou? Ganha um poder especial inspirado nela. Errou? Lê de novo com calma e tenta outra vez.

var main: Node

## "ok" é sempre a opção 0 (os botões aparecem embaralhados).
const CARDS := {
	"marta": {
		"area": "quarto", "pos": Vector3(-3.2, 0.0, 4.4),
		"name": "Marta", "icon": "FUTEBOL · BRASIL",
		"bio": "Marta Vieira da Silva é uma jogadora de futebol brasileira. Foi eleita a melhor jogadora do mundo seis vezes e é quem mais fez gols em Copas do Mundo: 17 gols!",
		"q": "Em que esporte a Marta é recordista?",
		"opts": ["Futebol", "Natação", "Xadrez"],
		"power": "Chute da Marta",
		"desc": "Seus golpes ficam mais fortes (+1 de dano) e os brinquedos que você lança voam mais rápido. Treino e talento juntos!",
	},
	"katherine": {
		"area": "quarto", "pos": Vector3(8.35, 1.22, -0.55),
		"name": "Katherine Johnson", "icon": "MATEMÁTICA · NASA",
		"bio": "Katherine Johnson foi uma matemática da NASA. Os cálculos dela mostraram o caminho certo para levar astronautas ao espaço e trazê-los de volta em segurança, e ajudaram a chegar até a Lua.",
		"q": "O que a Katherine usava para ajudar os astronautas?",
		"opts": ["Matemática", "Pincéis de pintura", "Um violão"],
		"power": "Cálculo da Katherine",
		"desc": "O braço gancho alcança ganchos bem mais longe. Quem calcula direitinho chega mais longe!",
	},
	"amelia": {
		"area": "casa", "pos": Vector3(-34.4, 0.0, -1.6),
		"name": "Amelia Earhart", "icon": "AVIADORA",
		"bio": "Amelia Earhart foi uma aviadora americana. Em 1932 ela foi a primeira mulher a atravessar o Oceano Atlântico pilotando um avião sozinha.",
		"q": "O que a Amelia pilotava?",
		"opts": ["Um avião", "Um navio", "Um trem"],
		"power": "Asas da Amelia",
		"desc": "No ar, SEGURE o Pular (longe dos ganchos) e você plana devagarinho, com asas na mochila.",
	},
	"jaqueline": {
		"area": "casa", "pos": Vector3(-45.9, 0.0, 0.2),
		"name": "Jaqueline Goes de Jesus", "icon": "CIENTISTA · BRASIL",
		"bio": "Jaqueline Goes de Jesus é uma cientista brasileira. Em 2020, a equipe dela desvendou o vírus da covid que chegou ao Brasil em só 2 dias, para os médicos poderem entender e cuidar das pessoas.",
		"q": "Em quanto tempo a equipe da Jaqueline desvendou o vírus?",
		"opts": ["Em 2 dias", "Em 10 anos", "Em 1 minuto"],
		"power": "Cuidado da Jaqueline",
		"desc": "Você ganha +1 coração e se cura sozinho devagar (um coração a cada 25 segundos). Ciência é cuidar das pessoas!",
	},
	"marie": {
		"area": "lab", "lx": -14.5, "z": -2.6,
		"name": "Marie Curie", "icon": "FÍSICA E QUÍMICA",
		"bio": "Marie Curie foi uma cientista que nasceu na Polônia e trabalhou na França. Ela descobriu dois elementos novos, o polônio e o rádio, e foi a primeira pessoa a ganhar dois Prêmios Nobel.",
		"q": "Quantos Prêmios Nobel a Marie Curie ganhou?",
		"opts": ["Dois", "Nenhum", "Cem"],
		"power": "Brilho da Marie",
		"desc": "A Lanterna fica acesa o dobro do tempo. A curiosidade ilumina tudo!",
	},
	"ada": {
		"area": "lab", "lx": 34.0, "z": 3.0,
		"name": "Ada Lovelace", "icon": "MATEMÁTICA · PROGRAMAÇÃO",
		"bio": "Ada Lovelace foi uma matemática inglesa. Em 1843 ela escreveu o primeiro programa de computador da história, para uma máquina que ainda nem tinha sido construída.",
		"q": "O que a Ada escreveu?",
		"opts": ["O primeiro programa de computador", "Um livro de receitas", "Uma música de rock"],
		"power": "Ajudante da Ada",
		"desc": "Um mini-robô voador programado por você acompanha o herói e busca as moedas perto dele.",
	},
	"valentina": {
		"area": "torre", "pos": Vector3(-196.4, 0.0, 7.8),
		"name": "Valentina Tereshkova", "icon": "ASTRONAUTA",
		"bio": "Valentina Tereshkova foi a primeira mulher a ir ao espaço, em 1963. Sozinha na nave Vostok 6, ela deu 48 voltas ao redor da Terra.",
		"q": "Para onde a Valentina viajou?",
		"opts": ["Para o espaço", "Para o fundo do mar", "Para o Polo Sul"],
		"power": "Pulo da Valentina",
		"desc": "O pulo duplo fica bem mais alto, como pular na Lua. Ótimo para subir a torre!",
	},
}

var nodes := {}       # id -> Node3D da carta
var cur := ""
var prev_phase := ""
var regen_t := 0.0
var drone: Node3D


func build(m: Node) -> void:
	main = m
	for id in CARDS:
		_make(id)


func pos_of(id: String) -> Vector3:
	var c: Dictionary = CARDS[id]
	if c.has("pos"):
		return c.pos
	# no laboratório a posição depende de onde ele foi montado
	var L = main.lab
	if L == null:
		return Vector3(0, -100, 0)
	return Vector3(L.X(c.lx), L.FY, c.z)


func _make(id: String) -> void:
	var n := Node3D.new()
	n.name = "carta_" + id
	add_child(n)
	nodes[id] = n
	var gold := U.glow(Color("#ffd23f"), 2.2)
	var face := U.mat(Color("#f6efe0"), 0.6)
	face.emission_enabled = true
	face.emission = Color("#fff4d6")
	face.emission_energy_multiplier = 0.35
	var card := U.add(n, U.rbox(0.62, 0.86, 0.04), gold, Vector3.ZERO, false)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var f := U.add(n, U.rbox(0.52, 0.76, 0.05), face, Vector3.ZERO, false)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var nm: String = CARDS[id].name
	var ini := ""
	for w in nm.split(" "):
		if w.length() > 2 and ini.length() < 2:
			ini += w[0]
	for side in [1.0, -1.0]:
		var l := _card_label(n, ini, Color("#5b2bd6"), 0.9)
		l.position = Vector3(0, 0.06, 0.03 * side)
		l.rotation.y = 0.0 if side > 0.0 else PI
		var st := _card_label(n, "MESTRA", Color("#a07a10"), 0.32)
		st.position = Vector3(0, -0.26, 0.03 * side)
		st.rotation.y = 0.0 if side > 0.0 else PI
	U.glow_sprite(n, Color("#ffe27a"), 1.6)
	n.visible = false


## Letra impressa na carta: de um lado só e escondida atrás das coisas
## (sem isso as letras das duas faces se sobrepunham e apareciam através das paredes).
func _card_label(n: Node3D, txt: String, col: Color, size: float) -> Label3D:
	var l := U.label3d(n, txt, col, size)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false
	l.double_sided = false
	l.outline_size = 10
	return l


## Mostra só as cartas do lugar onde o herói está (e ainda não lidas).
func set_area(a: String) -> void:
	for id in nodes:
		var n: Node3D = nodes[id]
		var show: bool = CARDS[id].area == a and not G.cards.has(id)
		n.visible = show
		if show:
			n.position = pos_of(id) + Vector3(0, 1.25, 0)


func can_read(id: String) -> bool:
	var n: Node3D = nodes[id]
	return n.visible and not G.cards.has(id) and G.can_act() and G.phase != "fight"


## Entradas de "Usar" para cada carta (o main junta com as outras).
func inters() -> Array:
	var out := []
	for id in CARDS:
		var k: String = id
		out.append({"pos_fn": func(): return pos_of(k), "pos": pos_of(k), "label": "Ler a Carta da Mestra", "r": 1.5, "prio": true, "dy": 0.6,
			"can": func(): return can_read(k), "act": func(): open(k)})
	return out


func open(id: String) -> void:
	cur = id
	prev_phase = G.phase
	G.phase = "quiz"
	Sfx.play("paper")
	main.ui.show_quiz(CARDS[id])


func answer(idx: int) -> void:
	if cur == "":
		return
	if idx != 0:
		Sfx.play("quiz_no")
		main.ui.quiz_msg.text = "Quase! Leia a história de novo, com calma: a resposta está lá."
		return
	var id := cur
	cur = ""
	var c: Dictionary = CARDS[id]
	G.cards[id] = true
	G.bonuses[id] = true
	Sfx.play("quiz_ok")
	main.ui.show_modal("quiz", false)
	var n: Node3D = nodes[id]
	main.burst(n.global_position, Color("#ffd23f"), 24, 4.0)
	n.visible = false
	_apply(id)
	main.add_xp(20)
	main.power_modal("Poder especial!", String(c.power), String(c.desc), "Legal!", func():
		G.phase = prev_phase
		main.hud()
		main.toast("%s: %d de %d Cartas das Mestras" % [c.power, G.cards.size(), CARDS.size()], 2.6))


func _apply(id: String) -> void:
	match id:
		"jaqueline":
			G.max_hearts += 1
			G.hearts = G.max_hearts
		"ada":
			_make_drone()


func _make_drone() -> void:
	if drone != null:
		return
	drone = Node3D.new()
	add_child(drone)
	var body_m := U.plastic(Color("#f2f4ff"))
	var b := U.add(drone, U.sph(0.16, 16, 12), body_m, Vector3.ZERO, false)
	b.scale = Vector3(1.2, 0.8, 1.0)
	U.add(drone, U.sph(0.06, 10, 8), U.glow(Color("#3ee6e0"), 3.0), Vector3(0, 0.0, 0.17), false)
	for s in [-1, 1]:
		var arm := U.add(drone, U.rbox(0.28, 0.03, 0.05), U.metal(Color("#8a8fa8")), Vector3(s * 0.2, 0.06, 0), false)
		arm.set_meta("prop", true)
		var pr := U.add(drone, U.cyl(0.14, 0.14, 0.01, 12), U.additive(Color("#cfe9ff"), 0.35), Vector3(s * 0.32, 0.1, 0), false)
		pr.set_meta("prop", true)


func update(dt: float) -> void:
	for id in nodes:
		var n: Node3D = nodes[id]
		if n.visible:
			n.rotation.y += dt * 1.6
			n.position.y = pos_of(id).y + 1.25 + sin(G.time * 2.2) * 0.1
			if G.can_act() and n.global_position.distance_to(G.player.global_position) < 6.0:
				main.once_say("cartaTip", "Mestra M.", "Está vendo aquela carta brilhando? É uma Carta das Mestras: a história de uma mulher incrível. Leia com calma e responda a pergunta. Cada uma te dá um poder especial!")
	if G.bonus_on("jaqueline") and dt > 0.0 and G.hearts > 0 and G.hearts < G.max_hearts:
		regen_t += dt
		if regen_t >= 25.0:
			regen_t = 0.0
			G.hearts += 1
			main.hud()
			Sfx.play("pop")
			main.toast("Cuidado da Jaqueline: +1 coração", 1.6)
	if drone != null:
		var pp: Vector3 = G.player.global_position
		var a := G.time * 1.4
		var want := pp + Vector3(cos(a) * 1.1, 2.5 + sin(G.time * 3.0) * 0.12, sin(a) * 1.1)
		drone.global_position = drone.global_position.lerp(want, minf(1.0, dt * 4.0)) if dt > 0.0 else drone.global_position
		drone.rotation.y = -a
		for ch in drone.get_children():
			if ch.has_meta("prop"):
				(ch as Node3D).rotation.y += dt * 30.0
