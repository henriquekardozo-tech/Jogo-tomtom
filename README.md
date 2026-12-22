# Jogo Tomtom

Um jogo de **Tomtom e Henrique**, feito no [Godot 4](https://godotengine.org).

Uma criança recebe uma carta da misteriosa **Mestra M.** e um pacote com uma mochila de braços mecânicos.
Naquela noite, os medos ganham vida, e a Mestra ajuda pelo rádio da mochila. **Fase 1: O Quarto.**

## Como jogar no computador

1. Baixe o projeto: aqui no GitHub, clique no botão verde **Code** e depois em **Download ZIP**.
   Descompacte a pasta em algum lugar fácil, por exemplo na Área de Trabalho.
2. Abra o **Godot 4** (versão 4.4 ou mais nova).
3. Na tela inicial do Godot, clique em **Importar** e escolha o arquivo `project.godot` que está dentro da pasta.
4. Com o projeto aberto, aperte **F5** (ou o botão ▶ lá em cima, à direita).

Na primeira vez o Godot demora alguns segundos para preparar tudo. É normal.

## Como jogar no celular

Toda vez que o projeto muda na branch `main`, o GitHub monta sozinho uma versão para navegador:

**https://henriquekardozo-tech.github.io/Jogo-tomtom/**

Esse link abre no celular e dá para mandar no WhatsApp. O jogo é feito para o celular **deitado** (na horizontal):
com o celular em pé aparece um aviso para virar a tela, e no primeiro toque o jogo tenta ir para a tela cheia deitada.
No celular a câmera fica mais perto do herói e as letras, caixas de fala e janelas ficam maiores (o jogo mede o tamanho
de verdade da tela); os botões de toque continuam do mesmo tamanho e somem enquanto uma fala espera o toque.

> Só precisa fazer uma vez: no GitHub, vá em **Settings → Pages** e, em **Source**, escolha **GitHub Actions**.

## Controles

| Ação | Teclado e mouse | Controle do PS5 (Xbox) | Celular |
|---|---|---|---|
| Andar | WASD ou setas | Analógico esquerdo | Bolinha da esquerda |
| Pular (2x com o Braço Mola) | Espaço | X (A) | Pular |
| Gancho (pegar o próximo gancho) | Pular e **segurar** o Espaço | Segurar X (A) | Segurar Pular |
| Braço mecânico (atacar, lançar) | Clique ou J | Quadrado ou R1 (X ou RB) | Braço, ou um toque na tela |
| Usar, pegar, ler carta | F | Triângulo (Y) | Usar |
| Passar as falas | Enter, Espaço ou clique | X (A) | Tocar na caixa da fala |
| Agachar (andar escondido) | Shift (segurar) ou C | L1 (segurar) ou Bola (LB ou B) | Agachar |
| Usar o poder (Impulso, Lanterna, Escudo) | Q | R2 (RT) | Poder |
| Trocar de poder | Tab ou R | L2 ou seta para cima (LT) | Trocar |
| Girar a câmera | Arrastar o mouse, ou Z e X | Analógico direito | Arrastar o dedo |
| Oficina do Braço | O | Create (Back) | Botão Oficina |
| Escolher nas janelas e no menu | Mouse | Direcional ou analógico, X (A) confirma, Bola (B) sai da Oficina | Tocar |
| Responder as Cartas das Mestras | Mouse | Quadrado, Triângulo ou Bola (X, Y ou B), cada um na sua resposta | Tocar |
| Pausa (lista de botões, som e gráficos) | P ou Esc | Options (Menu) | |
| Começar o jogo | Enter | Options (Menu) | Começar |
| Gráficos Alto / Médio / Leve | G | Na pausa | Botão Gráficos |

Dá para jogar tudo com o controle, no Godot e no site. Conecte o controle no computador e aperte qualquer botão:
as dicas na tela passam a mostrar os botões dele. Mexeu no teclado ou no mouse, elas voltam a mostrar as teclas.
Em cada janela, uma faixa embaixo mostra qual botão escolhe, confirma e volta. Se o controle desligar, o jogo pausa.
Só o nome do herói precisa do teclado.

As falas aparecem letra por letra, com um somzinho de voz para cada personagem, e **só passam quando você clica**
(ou aperta Enter ou Espaço), para dar tempo de ler com calma. Enquanto a fala está na tela, o jogo espera.

Se o computador não der conta, o jogo baixa os gráficos sozinho para ficar suave (e avisa na tela). Você também pode trocar para **Médio** ou **Leve** quando quiser.
Se o herói ficar preso dentro de algum móvel, ele é solto sozinho no lugar livre mais perto.
A câmera vai sozinha para trás do herói quando ele anda, procura um ângulo livre quando uma parede atrapalha
e some com os móveis que ficam entre ela e o herói (eles voltam quando a câmera passa).

## O que tem na Fase 1

- **Criação do herói:** nome, gênero, cor da pele, cabelo e roupa.
- **Nível 1, A Carta Misteriosa:** ler a carta, abrir o pacote, ganhar o primeiro braço e derrubar as torres de blocos.
- **Nível 2, Olhos no Escuro:** furtividade. Os Olhudos vigiam com um cone de luz no chão, as Aranhas de Meia atacam, e é preciso pegar 3 pilhas nos lugares altos.
- **Nível 3, A Sombra Debaixo da Cama:** o chefe 1, o medo do escuro. A Sombra é uma criatura alta e magra feita de blocos escuros
  com bordas roxas acesas: braços compridos, dedos longos, cabeça quadrada torta e um sorriso cheio de dentes brilhando.
  Ela roubou a lâmpada do quarto e anda com ela na mão. Quando leva um golpe, se desmancha em blocos.
  Acenda as luzes para deixá-la tonta, fuja do pisão e enfrente o Trovãozinho.
- **Oficina do Braço:** pulo duplo, segundo braço, gancho, pegador (pegar e lançar brinquedos), coração extra e ímã de moedas.
- Moedas, XP e nível do herói; pendurar e balançar numa trilha de 10 ganchos; escalar móveis (encoste e pule, ou aperte Usar quando aparecer "Escalar"); quicar na cama e no pufe.
- **A Mestra:** depois do quarto, a gente descobre que a Mestra M. é a mamãe, engenheira e inventora dos braços.
  A luz da casa caiu e as sombras foram para o corredor do porão, o lugar que era o maior medo dela quando criança.
  Ela vai sozinha com a sua lanterna elétrica, encara as sombras com calma e religa a luz. Coragem é sentir medo e agir mesmo assim.
  A Mestra usa óculos de proteção de engenheira na testa, um fone com microfone (é por ele que ela fala pelo rádio) e um cinto de ferramentas.
  Quando ela fala, dá para ouvir o rádio: um bipe, o chiado e a voz dela enrolada (as "palavras" são inventadas, só o som).
- **Fase bônus, O Laboratório da Mestra:** no porão, a mamãe ensina três poderes novos, cada um com uma lição:
  **Impulso** (atravessar o fosso de espuma e derrubar a parede de caixas), **Lanterna** (iluminar os sensores da sala escura)
  e **Escudo** (devolver as bolinhas dos canhões de espuma). No fim, treino contra o **Robô R-0**.
  Na parede fica o **Mural das Mestras**, com mulheres incríveis da ciência, da medicina e do esporte.
- **Chefe 2, A Torre do Vento:** o medo de altura. No terraço do prédio, à noite, a Mestra segura a corda de segurança
  e o herói sobe a escada em espiral da torre: são 15 andares, acima do mar de nuvens, com a lua e as estrelas no céu.
  Algumas plataformas são **velhas e enferrujadas**: quando você pisa elas rangem e balançam, e depois de um pouquinho caem
  (e voltam para o lugar logo depois). Não fique parado nelas! A **Vertigem**, uma nuvem de olhos rodando, sopra rajadas de vento
  (agache para não escorregar). Acenda os 3 **Faróis da Coragem** no caminho para deixá-la tonta e ataque.
  Depois vem a **Ponte das Nuvens**: algumas nuvens são de mentira e somem quando você pisa. A Lanterna mostra quais são falsas
  (ficam rosadas) e quais são de verdade (ficam douradas). No topo da torre é a luta final: a Vertigem sopra rajadas
  (o Escudo bloqueia, agachar ajuda) e joga bolinhas de tontura. Depois de três rajadas ela cansa: é a hora de acertar.
  Se cair, a corda segura e o herói volta para o último lugar seguro. No fim, ele acende a luz da antena.
- **Cartas das Mestras:** 7 cartas douradas escondidas pelas fases, cada uma sobre uma mulher importante de verdade.
  Leia a carta, responda a pergunta sobre ela e ganhe um poder especial que tem a ver com a história dela
  (se errar, a carta dá uma dica e você tenta de novo):

  | Mestra | Onde | Poder especial |
  |---|---|---|
  | Marta (futebol) | Quarto | **Chute da Marta**: golpes mais fortes e brinquedos lançados mais longe |
  | Katherine Johnson (matemática da NASA) | Quarto, na escrivaninha | **Cálculo da Katherine**: o gancho alcança mais longe |
  | Amelia Earhart (aviadora) | Sala | **Asas da Amelia**: segure o Pular no ar para planar |
  | Jaqueline Goes de Jesus (cientista) | Sala | **Cuidado da Jaqueline**: um coração a mais que volta sozinho |
  | Marie Curie (cientista) | Laboratório | **Brilho da Marie**: a Lanterna dura o dobro |
  | Ada Lovelace (programadora) | Laboratório | **Ajudante da Ada**: um drone que puxa moedas de longe |
  | Valentina Tereshkova (astronauta) | Torre | **Pulo da Valentina**: o pulo duplo vai mais alto |

## Onde fica cada coisa (para mexer no jogo)

| Arquivo | O que faz |
|---|---|
| `scripts/main.gd` | A história dos 3 níveis, a câmera, a oficina, os controles |
| `scripts/room.gd` | O quarto: móveis, luzes, janela, TV (seguindo o desenho do Tomtom) |
| `scripts/player.gd` | O herói: controles, animação, pulo, escalar, gancho |
| `scripts/human.gd` | As pessoas realistas (herói e mamãe): pele, cabelo, roupa, animações |
| `scripts/casa.gd` | A sala e o corredor da casa, e a cena da mamãe |
| `scripts/lab.gd` | A fase bônus: o laboratório da Mestra, os poderes novos e o Robô R-0 |
| `scripts/torre.gd` | O chefe 2: a Torre do Vento e a Vertigem (medo de altura) |
| `scripts/mestras.gd` | As Cartas das Mestras: as mulheres, as perguntas e os poderes especiais |
| `scripts/mech_arm.gd` | Os braços mecânicos |
| `scripts/olhudo.gd`, `aranha.gd`, `sombra.gd`, `trovao.gd` | Os medos (inimigos) |
| `scripts/ui.gd` | Telas, botões, falas e os controles de toque |
| `scripts/sfx.gd` | Sons e músicas (feitos por código) |
| `scripts/util.gd` | Materiais, texturas e formas arredondadas |

## De onde vêm os gráficos (tudo livre, licença CC0)

Nada foi copiado de outros jogos. Os gráficos realistas usam materiais livres (CC0, pode usar à vontade):

- **Pessoas:** montadas a partir dos dados do [MakeHuman](http://www.makehumancommunity.org) (corpo, pele, cabelos, roupas e olhos, CC0).
  A ferramenta que monta os personagens fica em `tools/mhbuild/`.
- **Animações:** Universal Animation Library 1 e 2 de [Quaternius](https://quaternius.com) (CC0), em `assets/anim/`.
- **Móveis e objetos:** [Poly Haven](https://polyhaven.com) (CC0), em `assets/models/`.
- **Texturas de chão, parede, madeira, tecido, concreto e metal:** [ambientCG](https://ambientcg.com) (CC0), em `assets/mat/`.
- Fonte Baloo 2 (licença livre OFL, em `assets/fonts`).

## Teste automático

O arquivo `tests/teste_automatico.tscn` joga a fase inteira sozinho (com a fase bônus) e diz se algo quebrou.
O `tests/teste_lab.tscn` testa só a fase bônus, bem mais rápido.
O `tests/teste_escalar.tscn` joga com controle simulado: corre até cada móvel, pula e escala, e confere se as 3 pilhas do nível 2 dá para pegar
(`MODO=pulo2`, `MODO=pulo` só com um pulo, ou `MODO=usar` parando na frente e apertando Usar).
O `tests/teste_preso.tscn` solta o herói em milhares de pontos do quarto, da casa e do laboratório e avisa se ele ficar preso em algum lugar.
O `tests/teste_bolsao.tscn` procura cantinhos do chão (atrás de móveis, entre móvel e parede) de onde não dá para sair.
O `tests/teste_camera.tscn` anda pelo quarto, pela casa, pelo laboratório e pela torre e mede quanto tempo a câmera fica colada no herói ou tapada por parede.
O `tests/teste_torre.tscn` joga o chefe 2: sobe todos os degraus da torre, testa o vento, acende os faróis, atravessa a ponte das nuvens e vence a luta final.
O `tests/teste_mestras.tscn` confere as 7 Cartas das Mestras: se dá para chegar em cada uma, se a resposta errada é recusada e se cada poder especial funciona.
Com `CONTROLE=1` o `teste_automatico` faz tudo com os botões do controle: ações, falas, janelas e compras, do menu ao fim da fase.
O `tests/teste_controle.tscn` joga o nível 1 e passa por todas as janelas só com o controle de videogame (botões, analógicos e gatilhos).
Com `CELULAR=1` o jogo finge ser um celular deitado (bom para tirar fotos de como fica no celular).
(Rodam com `godot --headless --fixed-fps 60 res://tests/teste_escalar.tscn`; com `--fixed-fps 20` o teste fica parecido com um computador lento rodando o site.)
O GitHub roda esse teste a cada mudança. Para rodar no seu computador, abra essa cena no Godot e aperte **F6**.
