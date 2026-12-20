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
| Voltar ao começo | **R** | |
| Números e rastro do pulo | **F1** | |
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
de plataformas de 3 em 3 blocos. O teste automático também confere que todo pulo do caminho é
alcançável.

**Lição da 1ª partida:** o teto baixo era um bloco solto, igual a uma plataforma, e você tentou
subir nele (impossível: 5 blocos acima). Virou uma coluna presa ao teto. **Tudo que parece chão,
o jogador vai tentar alcançar**: nas fases, o que não é para pisar tem que parecer diferente. Regra das fases: o caminho obrigatório fica **meio bloco abaixo**
do alcance e os buracos **um bloco mais curtos** que o alcance (~5,7 blocos correndo).

## Experimente agora

Mude **um** valor por vez, dobrando ou dividindo, e pule pela sala:
- `apex_time_sec` 0,35 → **0,6**: o pulo vira lua. → **0,2**: vira um soco.
- `fall_gravity_mult` 1,8 → **1**: sobe e desce igual, e de repente fica "flutuante".
- `coyote_sec` → **0** e `buffer_sec` → **0**: tente subir a escada da direita. Sentiu o jogo "comer" pulos?
- `jump_cut` → **1**: sem pulo curto. Ficou mais difícil acertar os degrauzinhos?
- `air_control` → **0,2**: pulo "comprometido", como em jogos antigos.

## Testes

```bash
godot --headless --path . --fixed-fps 60 res://tools/teste_pulo.tscn
```

Aperta os botões em ticks exatos e confere: altura e tempo do pulo completo, pulo curto,
buffer (até 7 ticks antes), soltar o botão antes de tocar o chão (tem que dar pulo curto),
coyote (até 6 ticks depois), sem pulo duplo, correção de quina e teto de verdade (sem escorregar).
Sai com código 1 se algo falhar. Com `-- /caminho/pulo.csv` grava o arco (t, y) para conferir na
calculadora da skill: `jump_tuner.py --height 3.5 --apex-time 0.35 --tile 32 --integrator half --log pulo.csv`.

## Arquivos

| Arquivo | O que faz |
|---|---|
| `main.gd` / `main.tscn` | junta sala, personagem, poeira e a tela de números |
| `player/player.gd` | correr e pular: o coração do jogo |
| `player/player_look.gd` | o desenho do personagem, com achatar e esticar |
| `level/room.gd` | a sala de testes (blocos como dados) |
| `fx/dust.gd` | poeirinha ao pular e aterrissar |
| `ui/debug_overlay.gd` | F1: números e rastro do pulo |
| `tools/teste_pulo.*` | teste automático do pulo |

## Marcos

- [x] **1. O brinquedo:** correr e pular numa sala de testes, com coyote, buffer, pulo curto,
  correção de quina, achatar/esticar, poeira e F1. Teste automático: 13 de 13.
- [x] **2. Responder a 1ª metade da pergunta:** "gostei do pulo, a sensação está boa" (20/12/2026).
  Só uma "plataforma" inalcançável, que era o teto baixo (veja a lição acima).
- [ ] **3. TileMap, câmera e checkpoints:** fases maiores que a tela, câmera que segue com
  zona morta e olhar à frente, espinhos e volta ao último checkpoint.
- [ ] **4. Três fases que ensinam sem texto:** cada uma apresenta uma ideia num lugar seguro,
  depois testa e depois combina.
- [ ] **5. Som e juice** do pulo, da aterrissagem e da morte.
- [ ] **6. Menu, fim e tempo** de cada fase.
- [ ] **7. Playtest silencioso:** a 2ª metade da pergunta.
- [ ] **8. Build** Linux e Windows.
