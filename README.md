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

Sem Godot: baixe a build na página **Releases** do repositório (`plataforma-linux.zip` ou
`plataforma-windows.zip`), descompacte e abra `plataforma.x86_64` / `plataforma.exe`.
No Windows, o SmartScreen pode avisar "editor desconhecido" (o jogo não é assinado):
**Mais informações > Executar assim mesmo**. O modo playtest também funciona na build:
`./plataforma.x86_64 -- --playtest`.

| Ação | Teclado | Controle |
|---|---|---|
| Andar | **A/D** ou **setas** | analógico esquerdo ou direcional |
| Pular (segure = mais alto) | **Espaço**, **W**, **seta para cima** ou **K** | **A** (Xbox) / **X** (PlayStation) |
| Recomeçar a fase (apaga os checkpoints) | **R** | |
| Números e rastro do pulo | **F1** | |
| Pausa (e, no menu, sair) | **Esc** | |
| Confirmar nas telas | **Espaço** ou **Enter** | **A** / **X** |
| Pular para a próxima fase (ferramenta: sai da corrida, sem relógio) | **F2** | |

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

## As três fases (marco 4)

Cada fase ensina **uma ideia**, sem nenhuma palavra, em quatro tempos: **apresentar** num lugar
onde errar não custa nada, **desenvolver** com um pouco de pressão, uma **reviravolta**, e
**testar** combinando com o que já foi aprendido. A saída (porta dourada) abre a próxima.

| Fase | Ideia | Apresentar | Desenvolver | Reviravolta | Testar |
|---|---|---|---|---|---|
| 1 | pular | blocos de 1 e 2 no caminho; buraco **raso** (dá para sair) | buraco fundo; 1º espinho logo depois de uma bandeira | **corredor com espinhos no teto**: o pulo alto mata, você descobre o pulo curto | buraco + espinho + bloco até a saída |
| 2 | mola (`M`) | uma mola sozinha no chão | mola antes de um muro de 6 (o pulo sobe 3,5) | muro de 9: só o **pulo alto da mola** passa | **teto de espinhos** (segurar mata) e logo depois uma mola que **precisa** do alto; mola na beira que joga longe demais: **frear no ar** |
| 3 | desmorona (`D`) | ponte sobre um buraco **raso** | ponte longa sobre o vazio: não pare | degraus que desmoronam, subindo | teto de espinhos sobre o platô (pulo alto mata); **ponte que desmorona sob espinhos no teto**: não pare e não pule alto |

### Fases 4 e 5: portais e gravidade invertida (pedido depois da 1ª partida)

| Fase | Ideia | Apresentar | Desenvolver | Reviravolta | Testar |
|---|---|---|---|---|---|
| 4 | portal (`1`-`4`) | muro fechado até o teto, com um portal laranja de cada lado | buraco-portal no chão que te põe no alto de um paredão de 8 | **cair num poço e sair voando** pela parede da torre, por cima de um cânion | portal no chão que te solta do teto, em cima da prateleira da saída |
| 5 | zona roxa (`~`) | zona do chão ao teto antes de um muro de 10: você cai para o teto e passa por cima | pule para dentro da zona sobre um chão de espinhos; espinhos no teto viram "chão" | **duas zonas com um vão**: cai da 1ª e a 2ª te pega antes dos espinhos | portal que te solta dentro de uma zona, sobre um buraco sem fundo |

**A regra do portal:** a velocidade **para dentro** de um portal vira velocidade **para fora** do par,
na direção para onde ele aponta. Cair de 13 blocos num portal de chão = sair voando de lado a
20 blocos/s. O movimento de lado se mantém quando faz sentido (chão para chão continua "indo para a
direita"). Saindo de um portal de chão, você sai com força para subir ao menos 1,5 bloco: senão
cairia de volta no mesmo buraco, indo e voltando. No ar, mais rápido que a corrida, só o "ar" freia
(`air_drag_tiles`), senão o controle normal mataria o embalo em 0,05 s.

**Gravidade invertida sem reescrever o controle:** o personagem pensa em "para cima em relação aos
pés" (`gravity_sign`). Toda a física do pulo é a mesma, só multiplicada pelo sinal; os 30 testes do
pulo e o robô das fases 1 a 3 continuaram passando sem mudar nada. O pulo de cabeça para baixo
desce exatamente 3,5 blocos (testado). O desenho gira em ~0,1 s, em vez de virar de uma vez.

**Problemas que o robô achou nas fases novas:** um portal apagado por engano (o jogo acusa: "portal 2
só aparece em 1 lugar"); chão curto demais entre o muro e os espinhos para pular para a zona;
e de novo a **armadilha cega**, agora de cabeça para baixo: quem pulava para dentro da zona "caía" no
teto bem em cima dos espinhos do teto.

### Mais difícil (pedido depois da 3ª partida: "dá pra passar só andando pra direita")

**O pulo alto da mola:** segurando o pulo ao pisar na mola (ou apertando até 0,1 s depois), ela
joga a **11 blocos** em vez de 7, com mais poeira e um tranco na câmera. A mola deixou de ser
automática: em cada uma você decide.

**O jogador preguiçoso** virou teste. Três robôs burros jogam todas as fases: um só segura para
a direita, um pula toda vez que encosta no chão, e um só pula quando bate numa parede. Nenhum pode
vencer nenhuma fase, nem passar da **metade** de uma fase longa. Antes, o primeiro ia até **84%**
da fase 2 sem apertar nada, e o terceiro **vencia** a fase 6.

| Fase | O que mudou |
|---|---|
| 1 | prova final: pilares de 1 bloco sobre o buraco sem fundo (pulando com a direção segurada, você passa do pilar) e um vão de 5 que só se passa correndo e pulando na beirada |
| 2 | refeita: pulo alto, teto de espinhos, frear no ar (tabela acima) |
| 3 | dois tetos de espinhos: sobre o platô e sobre a ponte que desmorona do fim |
| 4 | o último portal te solta correndo sobre uma prateleira estreita entre espinhos: tem que frear |
| 5 | espinhos no teto da última zona roxa: pulo invertido por cima |
| 6 | a 1ª mola tem espinhos no teto (o alto mata); a última só chega à saída com o alto |

Cada decisão nova tem um teste que faz o contrário e precisa dar errado. Um problema que o teste
não pegava, achado olhando o mapa: na fase 6, errar a última mola deixava você preso num buraco de
1 bloco (só saía com R). Fechado.

**Resultado da 4ª partida:** o pulo alto da mola foi descoberto **sozinho**, sem nenhum texto: o
muro de 9 ensinou. Onde mais morreu: o corredor da fase 1 com espinhos no teto e no chão ("não é
difícil, eu é que erro"). É o lugar certo para morrer: o checkpoint fica logo antes, então errar
custa poucos segundos.

### Fases 6 a 8: salas-puzzle (pedido depois da 2ª partida: "fácil, faltou puzzle com etapas")

Cada uma é **uma tela só**: a saída está à vista desde o começo, e o problema é descobrir o caminho.

| Fase | Nome | O caminho |
|---|---|---|
| 6 | Embalo | mola → poleiro alto → cair no buraco-portal → sair voando do pilar → 2ª mola → saída |
| 7 | De cabeça para baixo | o portal está **no teto**, dentro da zona roxa. Andar pelo teto até ele = sair devagar e cair nos espinhos. Pular **embaixo** dele e "cair para cima" = voar até a plataforma |
| 8 | Tudo junto | ponte que desmorona → mola para a faixa roxa no alto → andar **para trás** pelo teto, pulando um espinho → portal no teto que atravessa a coluna → cair na prateleira da saída |

A fase 7 só virou puzzle na segunda versão: na primeira, o robô mostrou que mesmo saindo devagar
do portal dava para correr no ar até a plataforma. A plataforma foi para longe o bastante (5 blocos
de espinhos) para que só o voo rápido chegue; o teste confere que o jeito "óbvio" falha.

O robô agora sabe **parar** e **virar** (inclusive "vira quando estiver no teto"), porque essas
salas pedem isso.

**Como se lê sem texto:** espinho é vermelho e pontudo; mola é amarela com uma mola desenhada;
o bloco que desmorona é de outra cor e **rachado**, e **treme** quando você pisa (0,5 s de aviso);
a saída é a única coisa que brilha. Bandeiras ficam verdes quando você passa. Portal: buraco
escuro com uma boca colorida que brilha para o lado aberto; o par tem a mesma cor. Zona roxa:
setinhas subindo devagar o tempo todo, mesmo sem ninguém dentro.

### O que o robô encontrou (e você não precisou sofrer)

`tools/teste_fases.tscn` joga cada fase do começo ao fim, correndo e pulando em pontos marcados,
3 vezes: com todos os pulos **6 px antes**, no ponto e **6 px depois**. Se só passasse no ponto
exato, a fase pediria precisão demais. Ele também confere que **a lição é necessária**: pulo alto no
corredor tem que matar; ficar parado na ponte tem que derrubar.

Problemas de desenho que ele achou no caminho (todos corrigidos):
- **Fase 2:** o salto da 1ª mola, correndo, leva ~8 blocos para frente e passava **por cima** da
  2ª mola: você caía colado no muro, sem mola. As molas ficaram mais afastadas.
- **Fase 2:** molas a 7 blocos de distância, mas o salto correndo leva 7,8: cada salto acumulava
  erro e o 3º caía fora. Molas de 3 de largura, a cada 8 blocos.
- **Fase 1:** dois espinhos juntos no corredor pediam um pulinho de altura exata (alto para passar,
  baixo para não tocar o teto). Viraram espinhos simples, em ritmo.
- **Fase 1 e 3: armadilhas cegas.** O pulo natural por cima do último bloco caía num espinho
  escondido atrás dele; e quem caía correndo do platô da fase 3 pousava direto nos espinhos.
  Regra: **o jogador tem que ver o perigo antes de se comprometer com o pulo.**
- **Mola na altura exata:** plataforma 7 blocos acima de uma mola que sobe 7 é pousar no fio da
  navalha. Ficaram 6 acima (sobra 1).

## Experimente agora

Mude **um** valor por vez, dobrando ou dividindo, e pule pela sala:
- `apex_time_sec` 0,35 → **0,6**: o pulo vira lua. → **0,2**: vira um soco.
- `fall_gravity_mult` 1,8 → **1**: sobe e desce igual, e de repente fica "flutuante".
- `coyote_sec` → **0** e `buffer_sec` → **0**: tente subir a escada da direita. Sentiu o jogo "comer" pulos?
- `jump_cut` → **1**: sem pulo curto. Ficou mais difícil acertar os degrauzinhos?
- `air_control` → **0,2**: pulo "comprometido", como em jogos antigos.
- Câmera: `look_ahead_tiles` → **0** e corra pela fase. Deu para ver os espinhos chegando a tempo?
- Câmera: `follow_speed_y` → **20** e `fall_follow_tiles` → **0**: a tela segue cada pulo. Enjoa?

## O som (marco 5)

18 sons feitos por síntese em `tools/gerar_sons.gd` (as peças vieram dos jogos 01 e 02), tocados
pelo autoload `Sfx`. Nenhum arquivo de fora.

| Som | Quando | Volume | Por quê |
|---|---|---|---|
| pulo (3 versões) | cada pulo | -27 | o mais frequente: baixo, curto, "fup" de ar subindo |
| aterrissagem (3) | cada pouso | -26, menos em quedas pequenas | queda grande = mais alto e mais grave, e um tranco na câmera |
| cabeçada | bater no teto | -28 | "toc" seco |
| mola | mola normal | -21 | "boing" |
| mola alta | segurando o pulo | -18 | o mesmo "boing", mais grave, longo, com ar subindo: mais forte da mesma família |
| portal | atravessar | -21 | o tom muda com a cor do par (dó, mi, sol, dó de cima) |
| gravidade | entrar / sair da zona roxa | -25 | "fwoom" subindo ou descendo, com poeira roxa |
| desmoronar | pisar no bloco | -24 | **aviso**: estalos cada vez mais densos durante o tremor e o "crunch" no instante da queda |
| bloco volta | bloco reaparece | -33 | "plop" baixinho |
| morte | morrer | -20 | baque abafado + "ô-ôu" caindo (mi, dó afundando). Era -14, com estalo e crunch saturados: na 1ª corrida (16 mortes) você achou "alto, estourado, irritante" e pediu triste. Agora 8 dB mais baixo, sem agudos ríspidos (presença 24% → 0%) |
| renascer | voltar ao checkpoint | -28 | ar subindo |
| checkpoint | pegar a bandeira | -20 | duas notas subindo |
| chegada | entrar na porta | -16 | arpejo de dó maior |

**Medido sem ouvir** (`audio_check.py` da skill game-audio): nenhum som com estalo, DC ou cauda
muda; a aterrissagem tinha metade da energia abaixo de 150 Hz (some em caixinha de notebook) e
subiu; morte, gravidade e cabeçada soavam como "bipe" e ganharam ruído; o primeiro estalo do bloco
demorava 148 ms e agora é imediato. Ainda acusam "tonal" a cabeçada (rara), a mola alta (o "boing"
afinado é o próprio som) e as notas de checkpoint e chegada (de propósito, são música). O robô
mede quantas vezes cada um toca: pulo 11 e aterrissagem 10 por minuto, os mais frequentes, e são
os mais baixos.

**Ninguém ouviu ainda.** Lista de escuta (2 minutos, responda com uma palavra):
1. Pulo e aterrissagem: depois de 1 minuto pulando, **cansam / ok / some**?
2. Mola alta x mola normal: dá para saber de olhos fechados qual foi? **sim / não**
3. Bloco que desmorona: o "crunch" cai junto com o bloco? **junto / antes / depois**
4. Morte: **alta demais / certa / baixa**? (1ª resposta: alta e estourada; refeita, ouvir de novo)
5. Portal: as cores soam diferentes? **sim / não / nem reparei**

## Menu, tempo e recorde (marco 6)

O jogo abre num menu, com a fase 1 parada atrás. Dali:

- **Jogar** é a **corrida**: as 8 fases seguidas, com relógio e mortes no canto de cima. Entre uma
  fase e outra aparece por 1,5 s o tempo dela. No fim vem a tela com o tempo total, as mortes e
  uma linha por fase.
- **Fases** é o **treino**: escolha uma fase já liberada e jogue só ela. Terminar uma fase (na corrida
  ou no treino) libera a seguinte e guarda o melhor tempo dela.
- **Esc** pausa: continuar, recomeçar a fase ou voltar ao menu.

Escolhas e por quê:
- **O relógio conta ticks de física** (60 por segundo), não o relógio do computador: um engasgo
  não rouba tempo de ninguém, e o robô mede igual ao jogador. Conta o tempo morto antes de
  renascer, então morrer custa tempo. A pausa para o relógio.
- **Recomeçar (R) na corrida não zera nada:** o tempo continua, senão R viraria um jeito de
  apagar o erro. No treino, R começa uma tentativa nova, com o relógio do zero.
- **O canto da tela é pequeno e apagado**, porque o jogo ensina sem texto e o olho tem que ficar no
  personagem. Quem quer bater recorde olha para lá; quem não quer, nem repara.
- **As telas ignoram teclas por 0,6 s ao aparecer:** quem chega na saída apertando pulo não
  pula a tela de fim sem querer.
- **O recorde fica em** `~/.local/share/godot/app_userdata/Plataforma/recorde.cfg` (texto, dá para
  abrir). A gravação passa por um arquivo temporário: se o jogo fechar no meio, o recorde antigo
  fica inteiro. Apagar esse arquivo zera tudo e tranca as fases de novo.
- **3 sons novos, baixinhos:** botão (duas notas subindo), pausa (uma nota) e recorde novo (o
  arpejo da chegada, uma oitava mais alto).

## Testes

```bash
godot --headless --path . --fixed-fps 60 res://tools/teste_pulo.tscn
godot --headless --path . --fixed-fps 60 res://tools/teste_fases.tscn
godot --headless --path . --fixed-fps 60 res://tools/teste_telas.tscn
godot --path . res://tools/foto_telas.tscn -- /pasta/das/fotos   # com janela: tira foto de cada tela
```

`teste_telas` abre o jogo de verdade e confere 15 coisas: menu, relógio, pausa, troca de fase,
morte e R na corrida, tela de fim com recorde salvo, treino, R no treino e "próxima fase". Usa
outro arquivo de recorde e o apaga no fim, então o seu recorde fica intacto.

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
| `main.gd` / `main.tscn` | junta fase, personagem, câmera, morte e checkpoints; decide as telas |
| `run/run.gd` | a partida em andamento: tempo e mortes da fase e do total |
| `run/records.gd` | os recordes salvos (melhor corrida, melhor tempo de cada fase) |
| `ui/game_menus.gd` | as telas: menu, fases, pausa, resultado do treino, fim |
| `run/session_log.gd` | o diário do playtest: cada morte, checkpoint, R e chegada num CSV |
| `ui/hud.gd` | o canto com fase, tempo e mortes; o cartão de fase terminada |
| `player/player.gd` | correr e pular: o coração do jogo |
| `player/player_look.gd` | o desenho do personagem, com achatar e esticar |
| `level/level.gd` | lê a fase em texto e monta o TileMap, o começo e as bandeiras; acha espinhos |
| `level/checkpoint.gd` | a bandeira |
| `level/crumble_block.gd` | o bloco que desmorona (treme, cai, volta) |
| `level/goal.gd` | a saída da fase |
| `level/portal.gd` | o portal: quem entra, para onde sai, com que velocidade |
| `audio/sfx.gd` | o tocador de sons (autoload `Sfx`): versões, variação de tom, limite de vozes |
| `tools/gerar_sons.gd` | gera os 21 sons em `sfx/` (rode e depois importe) |
| `level/gravity_field.gd` | o desenho das zonas roxas |
| `level/tiles.tres`, `art/tiles.png` | TileSet e arte dos blocos (gerados) |
| `levels/*.txt` | as fases (`fase_1` a `fase_8`, mais `fase_teste` e `sala_testes`) |
| `camera/follow_camera.gd` | câmera que olha à frente e não pula junto |
| `fx/dust.gd` | poeirinha ao pular, aterrissar e morrer |
| `ui/debug_overlay.gd` | F1: números e rastro do pulo |
| `tools/gerar_tiles.gd` | gera a arte e o TileSet |
| `tools/teste_pulo.*` | teste automático do pulo e das peças da fase |
| `tools/teste_fases.*` | robô que termina cada fase (com ±6 px de erro) e confere as lições |
| `tools/teste_telas.*` | teste das telas, do relógio e do recorde |
| `tools/foto_telas.*` | tira foto de cada tela para conferir o layout |
| `tools/mapa_mortes.gd` | lê o diário de uma sessão e desenha as fases com as mortes marcadas |
| `PLAYTEST.md` | roteiro do playtest silencioso |

## Marcos

- [x] **1. O brinquedo:** correr e pular numa sala de testes, com coyote, buffer, pulo curto,
  correção de quina, achatar/esticar, poeira e F1. Teste automático (do marco 1).
- [x] **2. Responder a 1ª metade da pergunta:** "gostei do pulo, a sensação está boa" (20/12/2026).
  Só uma "plataforma" inalcançável, que era o teto baixo (veja a lição acima).
- [x] **3. TileMap, câmera e checkpoints:** fases em texto viram TileMapLayer, câmera com olhar
  à frente e vertical quieta, espinhos justos, morte rápida e bandeiras. Teste automático: 30 de 30.
  **Para a build (marco 8):** os `.txt` não são recursos do Godot; incluir `levels/*.txt` no
  `include_filter` da exportação, senão as fases não vão junto.
- [x] **4. Fases que ensinam sem texto:** pular, mola, bloco que desmorona, e depois da sua
  partida, **portais** e **gravidade invertida** (fases 4 e 5), e três **salas-puzzle** que combinam
  tudo (fases 6 a 8). O robô termina as oito com ±6 px de erro e confirma as lições (pulo curto, não
  parar na ponte, velocidade no portal, pulo invertido, e que o jeito óbvio da fase 7 falha).
  **Falta o principal:** ver alguém que nunca jogou passar por elas (marco 7).
- [x] **5. Som e juice:** 18 sons sintetizados e medidos (veja "O som"), poeira ao virar a
  gravidade, renascer e bater a cabeça, tranco na câmera na queda grande. Falta **ouvir**: lista de escuta.
- [x] **6. Menu, fim e tempo:** menu, corrida das 8 fases com relógio e mortes, tela de fim com
  tempo por fase, treino de uma fase, pausa e recorde salvo (veja "Menu, tempo e recorde").
- [ ] **7. Playtest silencioso:** a 2ª metade da pergunta. Pronto para fazer: roteiro em
  `PLAYTEST.md`, modo `-- --playtest` (jogo como novo, seu recorde intacto) e o diário de sessão
  com mapa de mortes (`tools/mapa_mortes.gd`). **Falta:** alguém de fora jogar.
- [x] **8. Build** Linux e Windows: `export_presets.cfg` com `levels/*.txt` no `include_filter`
  (as fases são texto, não recurso do Godot: sem isso a build abriria vazia) e sem `tools/`.
  Conferido dentro do pacote das duas builds: as 8 fases e os sons estão lá, as ferramentas não.
  A build Linux abre e roda sem erro; a Windows não deu para rodar aqui (Linux), só conferir o pacote.
  Gerar de novo:
  ```bash
  godot --headless --path . --export-release "Linux" build/linux/plataforma.x86_64
  godot --headless --path . --export-release "Windows" build/windows/plataforma.exe
  ```
  As builds não vão para o git (pasta `build/` ignorada; 74 e 109 MB): vão para a página Releases.
