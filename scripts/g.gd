extends Node
## Estado global do jogo (fica vivo o tempo todo). Acesse de qualquer script com G.alguma_coisa.

# dimensões do quarto (metade da largura em X e em Z, e altura)
const RX := 9.0
const RZ := 7.0
const WH := 6.0

const LVXP := [0, 0, 40, 100, 180, 280, 400, 550, 720, 900, 1100]

const VERSAO := "11 · 22/dez/2026"     # mude a cada atualização publicada

var hero := {
	"name": "Tomtom",
	"gender": "Menino",
	"skin": Color("#e0ac69"),
	"hair": Color("#6b4a2e"),
	"style": "Curto",
	"outfit": "Camiseta azul",
}

# opções da tela de criação (os nomes aparecem nos botões)
const SKIN_COLORS := ["#f2d2bb", "#d9a982", "#a8724e", "#7a4b33", "#4f3123"]
const HAIR_COLORS := ["#2a221c", "#6b4a2e", "#a0703f", "#e8c27a", "#b5532c", "#7b5cff", "#3ee6e0"]
const HAIR_MAP := {"Curto": "short02", "Arrepiado": "short01", "Liso": "short04", "Ondulado": "short03",
	"Black power": "afro01", "Longo": "long01", "Rabo de cavalo": "ponytail01", "Chanel": "bob01", "Trança": "braid01", "Careca": ""}
const OUTFIT_MAP := {"Camiseta branca": "1", "Camiseta azul": "2", "Jaqueta": "3", "Camisa listrada": "4", "Short jeans": "5", "Calça rasgada": "6"}


func skin_index(c: Color) -> int:
	var best := 0
	var bd := 99.0
	for i in SKIN_COLORS.size():
		var o := Color(SKIN_COLORS[i])
		var d := absf(o.r - c.r) + absf(o.g - c.g) + absf(o.b - c.b)
		if d < bd:
			bd = d
			best = i
	return best

var level := 0
var phase := "menu"
var coins := 0
var xp := 0
var hero_lv := 1
var max_hearts := 5
var hearts := 5
var has_arm := false
var up := {}          # upgrades comprados: id -> quantidade
var powers: Array = []   # poderes aprendidos com a Mestra: "dash", "luz", "escudo"
var power := ""          # poder escolhido agora
var bonuses := {}        # poderes especiais das Cartas das Mestras (id -> true), ganhos respondendo perguntas
var cards := {}          # cartas das Mestras já lidas (id -> true)
const POWER_INFO := {
	"dash": {"name": "Impulso", "col": Color("#7fe3ff")},
	"luz": {"name": "Lanterna", "col": Color("#ffe9a8")},
	"escudo": {"name": "Escudo", "col": Color("#59d6ff")},
}
var sneaking := false
var quality := "alto"
var touch := false
var pad := false         # o último botão apertado foi de um controle de videogame (muda sozinho para teclado/mouse/toque)
var pad_xbox := false    # controle estilo Xbox (A B X Y); senão, nomes do PlayStation (X, Bola, Quadrado, Triângulo)
var phone := false       # tela pequena de celular: câmera mais perto e letras maiores (calculado no ui.gd)
var time := 0.0

# referências preenchidas pelo main.gd
var main: Node3D
var reading := false     # uma fala está esperando o toque/clique (o mundo para)
var player: CharacterBody3D
var room: Node3D
var ui: CanvasLayer

## Caixas de colisão "lógicas" (para escalar, linha de visão, chão das moedas).
## Cada uma é um Dictionary {x0,x1,z0,z1,bot,top,name,bouncy}.
var boxes: Array = []

const PAUSED := ["menu", "letter", "power", "lose", "end", "shop", "lvlcard", "quiz"]
const COMBAT := ["stealth", "fight", "bonus", "torre"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	if OS.get_environment("CELULAR") != "":
		touch = true      # teste: finge ser um celular deitado
	var cfg := ConfigFile.new()
	if cfg.load("user://config.cfg") == OK:
		quality = cfg.get_value("video", "quality", "medio" if touch else "alto")
	else:
		quality = "medio" if touch else "alto"


## Tamanho da tela em "pixels de CSS": o tamanho que o olho e o dedo veem de verdade.
## (Um celular deitado tem uns 360 a 430 de altura, não importa quantos pixels a tela tenha.)
func screen_css() -> Vector2:
	if OS.get_environment("CELULAR") != "":
		return Vector2(844, 390)
	if OS.has_feature("web"):
		var w = JavaScriptBridge.eval("window.innerWidth", true)
		var h = JavaScriptBridge.eval("window.innerHeight", true)
		if w != null and h != null and float(w) > 0.0 and float(h) > 0.0:
			return Vector2(float(w), float(h))
	var win := Vector2(get_tree().root.size)
	return win / maxf(1.0, DisplayServer.screen_get_scale())


# ---------------------------------------------------------------- controle de videogame
## Descobre o que a pessoa está usando agora, para as dicas na tela mostrarem o botão certo.
func _input(e: InputEvent) -> void:
	if (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		pad = true
		var nm := Input.get_joy_name(e.device).to_lower()
		pad_xbox = nm.contains("xbox") or nm.contains("xinput") or nm.contains("045e")
	elif (e is InputEventKey and e.pressed) or (e is InputEventMouseButton and e.pressed) or e is InputEventScreenTouch:
		pad = false
	elif e is InputEventMouseMotion and e.relative.length() > 6.0:
		pad = false


# botão de cada ação: [celular, teclado, PlayStation, Xbox]
const BTN := {
	"pular": ["Pular", "Espaço", "X", "A"],
	"usar": ["Usar", "F", "Triângulo", "Y"],
	"braco": ["Braço", "J ou clique", "Quadrado", "X"],
	"poder": ["Poder", "Q", "R2", "RT"],
	"trocar": ["Trocar", "Tab", "L2", "LT"],
	"agachar": ["Agachar", "Shift ou C", "L1 ou Bola", "LB ou B"],
	"voltar": ["Voltar", "O", "Bola", "B"],
	"oficina": ["Oficina", "O", "Create", "View"],
	"pausa": ["Pausa", "P ou Esc", "Options", "Menu"],
	"camera": ["Arrastar o dedo", "Mouse ou Z e X", "Analógico direito", "Analógico direito"],
	"andar": ["Bolinha", "WASD ou setas", "Analógico esquerdo", "Analógico esquerdo"],
	"comecar": ["Começar", "Enter", "Options", "Menu"],
}


## Nome do botão da ação no aparelho em uso. Ex.: btn("usar") = "F" no teclado e "Triângulo" no PS5.
func btn(a: String) -> String:
	var i := 1
	if pad:
		i = 3 if pad_xbox else 2
	elif touch:
		i = 0
	return BTN[a][i]


## Troca {usar}, {pular}, {poder}... pelo nome do botão em uso.
func tx(t: String) -> String:
	if t.contains("{"):
		for a in BTN:
			t = t.replace("{%s}" % a, btn(a))
	return t


func save_quality() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality", quality)
	cfg.save("user://config.cfg")


func owned(id: String) -> int:
	return int(up.get(id, 0))


func bonus_on(id: String) -> bool:
	return bonuses.has(id)


func paused() -> bool:
	return phase in PAUSED


func can_move() -> bool:
	return phase in ["explore", "explore2", "package", "training", "stealth", "fight", "win", "opening", "free", "intro", "casa", "bonus", "torre"]


func can_act() -> bool:
	return can_move() and phase != "opening" and phase != "intro"


func xp_next() -> int:
	if hero_lv + 1 < LVXP.size():
		return LVXP[hero_lv + 1]
	return LVXP[hero_lv] + 200


## Altura do chão (topo da caixa mais alta abaixo de max_y) num ponto.
func ground_at(x: float, z: float, r: float, max_y: float) -> float:
	var gy := 0.0
	for c in boxes:
		if c.get("off", false):
			continue
		if x + r > c.x0 and x - r < c.x1 and z + r > c.z0 and z - r < c.z1 and c.top <= max_y and c.top > gy:
			gy = c.top
	return gy


## Algum móvel alto bloqueia a visão entre A e B?
func blocked(ax: float, az: float, bx: float, bz: float, h: float) -> bool:
	for c in boxes:
		if c.get("off", false) or c.top < h or c.bot > 1.3:
			continue
		var t0 := 0.0
		var t1 := 1.0
		var dx := bx - ax
		var dz := bz - az
		var miss := false
		for axis in [[ax, dx, c.x0, c.x1], [az, dz, c.z0, c.z1]]:
			var p: float = axis[0]
			var dd: float = axis[1]
			var lo: float = axis[2]
			var hi: float = axis[3]
			if absf(dd) < 1e-6:
				if p < lo or p > hi:
					miss = true
					break
				continue
			var a := (lo - p) / dd
			var b := (hi - p) / dd
			if a > b:
				var s := a
				a = b
				b = s
			t0 = maxf(t0, a)
			t1 = minf(t1, b)
			if t0 > t1:
				miss = true
				break
		if not miss and t0 <= t1 and t0 < 1.0:
			return true
	return false


static func lerp_ang(a: float, b: float, t: float) -> float:
	var d := wrapf(b - a, -PI, PI)
	return a + d * minf(1.0, t)
