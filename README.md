# 03 · Plataforma

Jogo 03 da [trilha](../TRILHA.md): primeiro o **brinquedo de movimento** numa sala vazia,
depois **3 fases que ensinam sem texto**.

## A pergunta

> **"Pular é gostoso numa sala vazia? O jogador aprende só jogando?"**

- **Sucesso:** na sala de testes, sem objetivo nenhum, dá vontade de ficar pulando de um lado para
  o outro por um ou dois minutos. Nas fases, quem nunca jogou passa sem ler nada e sem perguntar
  "o que eu faço?".
- **Fracasso:** o pulo parece "flutuante", "pesado" ou "não obedeceu"; ou, nas fases, o testador
  trava num ponto e não entende por quê.

## Como jogar

`godot --path ~/gamedev/03-plataforma` (ou importe a pasta no Godot e aperte **F5**).

| Ação | Teclado | Controle |
|---|---|---|
| Andar | **A/D** ou **setas** | analógico esquerdo ou direcional |
| Pular (segure = mais alto) | **Espaço**, **W**, **seta para cima** ou **K** | **A** (Xbox) / **X** (PlayStation) |
| Recomeçar a fase (apaga os checkpoints) | **R** | |
| Números e rastro do pulo | **F1** | |
| Trocar entre a fase de teste e a sala de testes | **F2** | |
| Sair | **Esc** | |

## Como o pulo funciona

Os números são escolhidos em **blocos** (1 bloco = 32 px) e **segundos**, não em pixels:
"sobe 3,5 blocos e chega no topo em 0,35 s" é algo que dá para sentir. A física sai dessas duas
escolhas: `gravidade = 2·altura / tempo²` e `velocidade do pulo = 2·altura / tempo`.
Os valores iniciais vieram da calculadora da skill `platformer` (a mesma faixa de jogos como Celeste).

| Ajuste (`player/player.gd`) | Valor | O que faz |
|---|---|---|
| `jump_height_tiles` | 3,5 blocos | altura do pulo completo |
| `apex_time_sec` | 0,35 s | tempo até o topo (menor = mais seco; maior = flutua) |
| `fall_gravity_mult` | 1,8 | a queda pesa 1,8× a subida: sobe leve, desce firme |
| `jump_cut` | 0,5 | soltar o botão subindo corta a velocidade pela metade (pulo curto) |
| `max_fall_tiles` | 20 blocos/s | limite da queda (menos de meio bloco por tick: não atravessa o chão) |
| `coyote_sec` | 0,1 s (6 ticks) | ainda dá para pular logo depois de sair da borda |
| `buffer_sec` | 0,12 s (7 ticks) | apertar pular um pouco antes de tocar o chão ainda vale |
| `corner_correction_px` | 8 px | bateu só a quina da cabeça num bloco? escorrega e continua subindo |
| `run_speed_tiles` | 9 blocos/s | velocidade correndo |
| `accel_time_sec` / `decel_time_sec` | 0,07 / 0,05 s | quase instantâneo para arrancar e parar |
| `air_control` | 0,65 | no ar, a aceleração vale 65% da do chão |

**As três ajudas invisíveis** (o jogador nunca percebe que existem, só percebe quando faltam):
- **Coyote time:** sem ele, quem aperta pular um instante *depois* da borda cai, e sente que
  "o jogo comeu o pulo".
- **Buffer de pulo:** sem ele, quem aperta um instante *antes* de tocar o chão não pula.
- **Correção de quina:** sem ela, raspar 2 px da cabeça numa quina mata o pulo inteiro.

**Detalhes que importam:**
- As janelas contam **ticks inteiros** (60 por segundo), não segundos que vão diminuindo: a mesma
  configuração dá a mesma sensação em qualquer computador.
- A gravidade é aplicada em **dois meios-passos** (metade antes de mover, metade depois). Do jeito
  comum o pulo fica ~5% mais baixo do que o planejado; assim ele bate exatamente com o número.
- O desenho do personagem (`player_look.gd`) é separado da colisão: o **achatar e esticar**
  mudam só o desenho, e os pés ficam no chão.

**F1** mostra os números e o **rastro** do último pulo: um ponto por tick, então pontos espaçados
são velocidade e pontos juntinhos são o topo do pulo. A linha amarela marca a altura máxima.

### A sala de testes

Degraus de 1, 2 e 3 blocos (3 é o máximo seguro: o pulo sobe 3,5), uma plataforma no ar com um
teto baixo em cima (pule perto da quina para sentir a correção), um buraco de 4 blocos e uma escada
de plataformas de 3 em 3 blocos. Regra das fases: o caminho obrigatório fica **meio bloco abaixo**
do alcance e os buracos **um bloco mais curtos** que o alcance (~5,7 blocos correndo).

**Lição da 1ª partida:** o teto baixo era um bloco solto, igual a uma plataforma, e você tentou
subir nele (impossível: 5 blocos acima). Virou uma coluna presa ao teto. **Tudo que parece chão,
o jogador vai tentar alcançar**: nas fases, o que não é para pisar tem que parecer diferente.

## Fases, câmera, espinhos e checkpoints (marco 3)

**Fases são arquivos de texto** em `levels/`. Um caractere é um bloco:

```
#  bloco          ^  espinho (em cima do chão)
S  começo         C  checkpoint (bandeira)
```

O jogo lê o texto e monta um **TileMapLayer** (`level/level.gd`). O TileSet (`level/tiles.tres`)
e a arte (`art/tiles.png`) são gerados por `tools/gerar_tiles.gd`, sem arte externa. A colisão
vem do TileSet (cada bloco tem um quadrado). O espinho **não tem colisão**: tem um dado
customizado, `perigo = true`, que o jogo lê. Bloco com ar em cima ganha a faixa clara de "chão"
(um autotile feito à mão).

Por que texto: dá para ler a fase inteira de uma vez, ver as mudanças no git, e o robô de teste
confere os pulos. O TileSet é um recurso normal do Godot: dá para abrir e pintar no editor também.

**Espinho justo:** só a parte de baixo do desenho machuca (14 px, 4 px para dentro de cada lado),
e a caixa que morre é 3 px menor que o corpo. Raspar não mata: o jogador sente "foi por pouco",
não "foi injusto".

**Morrer é barato:** 0,45 s e você está de volta na última bandeira, com a câmera já no lugar.
Num jogo de plataforma você vai morrer muito; cada morte longa é um castigo a mais.

**A câmera** (`camera/follow_camera.gd`):
- **de lado**, olha 3 blocos **à frente** de onde você corre, e vira devagar quando você muda de direção;
- **na vertical**, não segue cada pulo (a tela subindo e descendo a cada pulo enjoa): só ajusta quando
  você **pousa** num chão novo, ou quando cai mais de 3 blocos ou sobe mais de 5;
- nunca mostra o que está fora da fase (`limit_*`).

**Interpolação de física** ligada (`project.godot`): a física roda a 60 por segundo, mas num monitor
de 144 Hz o Godot desenha as posições *entre* dois ticks, e o movimento fica liso. Por isso, ao
teletransportar (renascer), chamamos `reset_physics_interpolation()`; senão ele desenharia o
personagem "voando" do lugar da morte até a bandeira.

## Experimente agora

Mude **um** valor por vez, dobrando ou dividindo, e pule pela sala:
- `apex_time_sec` 0,35 → **0,6**: o pulo vira lua. → **0,2**: vira um soco.
- `fall_gravity_mult` 1,8 → **1**: sobe e desce igual, e de repente fica "flutuante".
- `coyote_sec` → **0** e `buffer_sec` → **0**: tente subir a escada da direita. Sentiu o jogo "comer" pulos?
- `jump_cut` → **1**: sem pulo curto. Ficou mais difícil acertar os degrauzinhos?
- `air_control` → **0,2**: pulo "comprometido", como em jogos antigos.
- Câmera: `look_ahead_tiles` → **0** e corra pela fase. Deu para ver os espinhos chegando a tempo?
- Câmera: `follow_speed_y` → **20** e `fall_follow_tiles` → **0**: a tela segue cada pulo. Enjoa?

## Testes

```bash
godot --headless --path . --fixed-fps 60 res://tools/teste_pulo.tscn
```

Aperta os botões em ticks exatos e confere: altura e tempo do pulo completo, pulo curto,
buffer (até 7 ticks antes), soltar o botão antes de tocar o chão (tem que dar pulo curto),
coyote (até 6 ticks depois), sem pulo duplo, correção de quina e teto de verdade (sem escorregar),
todo pulo da sala; e na fase de teste: correr sobre as emendas dos blocos sem enganchar, espinho mata
mas raspar não, buraco mata, checkpoint guarda o lugar, e **todo pulo obrigatório é alcançável**.
Sai com código 1 se algo falhar. Com `-- /caminho/pulo.csv` grava o arco (t, y) para conferir na
calculadora da skill: `jump_tuner.py --height 3.5 --apex-time 0.35 --tile 32 --integrator half --log pulo.csv`.

## Arquivos

| Arquivo | O que faz |
|---|---|
| `main.gd` / `main.tscn` | junta fase, personagem, câmera, morte e checkpoints |
| `player/player.gd` | correr e pular: o coração do jogo |
| `player/player_look.gd` | o desenho do personagem, com achatar e esticar |
| `level/level.gd` | lê a fase em texto e monta o TileMap, o começo e as bandeiras; acha espinhos |
| `level/checkpoint.gd` | a bandeira |
| `level/tiles.tres`, `art/tiles.png` | TileSet e arte dos blocos (gerados) |
| `levels/*.txt` | as fases (`fase_teste.txt`, `sala_testes.txt`) |
| `camera/follow_camera.gd` | câmera que olha à frente e não pula junto |
| `fx/dust.gd` | poeirinha ao pular, aterrissar e morrer |
| `ui/debug_overlay.gd` | F1: números e rastro do pulo |
| `tools/gerar_tiles.gd` | gera a arte e o TileSet |
| `tools/teste_pulo.*` | teste automático do pulo e das fases |

## Marcos

- [x] **1. O brinquedo:** correr e pular numa sala de testes, com coyote, buffer, pulo curto,
  correção de quina, achatar/esticar, poeira e F1. Teste automático (do marco 1).
- [x] **2. Responder a 1ª metade da pergunta:** "gostei do pulo, a sensação está boa" (20/12/2026).
  Só uma "plataforma" inalcançável, que era o teto baixo (veja a lição acima).
- [x] **3. TileMap, câmera e checkpoints:** fases em texto viram TileMapLayer, câmera com olhar
  à frente e vertical quieta, espinhos justos, morte rápida e bandeiras. Teste automático: 30 de 30.
  **Para a build (marco 8):** os `.txt` não são recursos do Godot; incluir `levels/*.txt` no
  `include_filter` da exportação, senão as fases não vão junto.
- [ ] **4. Três fases que ensinam sem texto:** cada uma apresenta uma ideia num lugar seguro,
  depois testa e depois combina.
- [ ] **5. Som e juice** do pulo, da aterrissagem e da morte.
- [ ] **6. Menu, fim e tempo** de cada fase.
- [ ] **7. Playtest silencioso:** a 2ª metade da pergunta.
- [ ] **8. Build** Linux e Windows.
