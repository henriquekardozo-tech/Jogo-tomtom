# Jogo Tomtom

Um jogo de **Tomtom e Henrique**, feito no [Godot 4](https://godotengine.org).

Um adolescente recebe uma carta misteriosa e um pacote com uma mochila de braços mecânicos.
Naquela noite, os medos dele ganham vida. **Fase 1: O Quarto.**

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

Esse link abre no celular e dá para mandar no WhatsApp. Funciona melhor com o celular deitado.

> Só precisa fazer uma vez: no GitHub, vá em **Settings → Pages** e, em **Source**, escolha **GitHub Actions**.

## Controles

| Ação | Teclado e mouse | Controle de videogame | Celular |
|---|---|---|---|
| Andar | WASD ou setas | Analógico esquerdo | Bolinha da esquerda |
| Pular (2x com o Braço Mola) | Espaço | A | Pular |
| Braço mecânico (atacar, lançar) | Clique ou J | X ou RB | Braço, ou um toque na tela |
| Usar, pegar, gancho | E | Y | Usar |
| Agachar (andar escondido) | Shift (segurar) ou C | LB ou B | Agachar |
| Girar a câmera | Arrastar o mouse | Analógico direito | Arrastar o dedo |
| Oficina do Braço | O | Back | Botão Oficina |
| Gráficos Alto / Médio / Leve | G | | Botão Gráficos |

Se o jogo ficar lento, troque os gráficos para **Médio** ou **Leve**.

## O que tem na Fase 1

- **Criação do herói:** nome, gênero, cor da pele, cabelo e roupa.
- **Nível 1, A Carta Misteriosa:** ler a carta, abrir o pacote, ganhar o primeiro braço e derrubar as torres de blocos.
- **Nível 2, Olhos no Escuro:** furtividade. Os Olhudos vigiam com um cone de luz no chão, as Aranhas de Meia atacam, e é preciso pegar 3 pilhas nos lugares altos.
- **Nível 3, A Sombra Debaixo da Cama:** o chefe. Acenda as luzes para deixar a Sombra tonta, fuja do pisão e enfrente o Trovãozinho.
- **Oficina do Braço:** pulo duplo, segundo braço, gancho, pegador (pegar e lançar brinquedos), coração extra e ímã de moedas.
- Moedas, XP e nível do herói; pendurar e balançar numa trilha de 10 ganchos; escalar beiradas; quicar na cama e no pufe.
- **Depois do quarto, A Mamãe e o Corredor:** a luz da casa caiu. A mamãe conta que tem medo do corredor do porão desde pequena,
  e vai sozinha até a caixa de luz, enfrentando o próprio medo. Coragem é sentir medo e ir mesmo assim.

## Onde fica cada coisa (para mexer no jogo)

| Arquivo | O que faz |
|---|---|
| `scripts/main.gd` | A história dos 3 níveis, a câmera, a oficina, os controles |
| `scripts/room.gd` | O quarto: móveis, luzes, janela, TV (seguindo o desenho do Tomtom) |
| `scripts/player.gd` | O herói: controles, animação, pulo, escalar, gancho |
| `scripts/human.gd` | As pessoas realistas (herói e mamãe): pele, cabelo, roupa, animações |
| `scripts/casa.gd` | A sala e o corredor da casa, e a cena da mamãe |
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
- **Texturas de chão, parede, madeira e tecido:** [ambientCG](https://ambientcg.com) (CC0), em `assets/mat/`.
- Fonte Baloo 2 (licença livre OFL, em `assets/fonts`).

## Teste automático

O arquivo `tests/teste_automatico.tscn` joga a fase inteira sozinho e diz se algo quebrou.
O GitHub roda esse teste a cada mudança. Para rodar no seu computador, abra essa cena no Godot e aperte **F6**.
