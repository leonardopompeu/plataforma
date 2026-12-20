# Playtest silencioso: roteiro (marco 7)

A pergunta do projeto tem duas metades. A primeira, **"pular é gostoso numa sala vazia?"**, você
mesmo já respondeu (sim). Falta a segunda, que só alguém de fora responde:
**"o jogador aprende só jogando?"**. O jogo não tem nenhum texto ensinando. Se a pessoa travar,
é o jogo que não ensinou, não ela que é ruim.

## Antes
- Pegue alguém que **nunca viu** o jogo, nem você jogando.
- Abra assim (com som):
  ```bash
  godot --path ~/gamedev/03-plataforma -- --playtest
  ```
  O `--playtest` faz o jogo abrir **como novo**: sem recorde e com as fases trancadas. O seu
  recorde fica guardado à parte, e cada vez que abrir assim começa do zero (um testador novo
  por abertura).
- Se for jogar em outro computador sem Godot, faça antes o marco 8 (a build).
- Diga só: *"É um jogo. Joga como quiser, eu vou só olhar."* Não diga que dá para segurar o
  pulo, nem o que é a zona roxa, nem nada.
- Papel do lado. Sente **ao lado**, não atrás do ombro.

## Durante (a corrida inteira, ou 20 minutos)
**Não fale.** Se a pessoa perguntar algo, responda *"o que você acha?"* e anote a pergunta: ela
mostra exatamente o que o jogo não explicou.

Você não precisa anotar onde ela morre: o jogo grava isso sozinho (veja "Depois"). Olhe para a
**cara** e para as **mãos**.

| Observar | Anotação |
|---|---|
| **Fase 1:** descobriu que segurar o pulo vai mais alto? Em quanto tempo? | |
| **Fase 1:** no corredor com espinho em cima e embaixo, entendeu que precisa de um pulo **curto**? | |
| **Fase 2:** a mola. Descobriu o **pulo alto na mola** (segurar o pulo ao bater)? Ou ficou presa no paredão? | |
| **Fase 3:** na ponte que desmorona, ela **parou em cima**? Entendeu o aviso (o tremor e o som)? | |
| **Fase 4:** o portal. Entendeu que **entra rápido, sai rápido**? Freou depois do último? | |
| **Fase 5:** a zona roxa. Entendeu que a gravidade virou? Conseguiu pular **de cabeça para baixo**? | |
| **Fases 6 a 8 (puzzles):** parou para **pensar** antes de tentar, ou só tentou de novo e de novo? | |
| **Fase 7:** tentou o jeito óbvio primeiro? Quanto tempo até achar o caminho pelo teto? | |
| Usou o **R** (recomeçar)? Quando? | |
| Olhou para o **canto** (tempo e mortes)? Comentou? | |
| Onde ela **riu**, **xingou** ou **se inclinou para frente**? | |
| Alguma morte em que ela disse **"nem vi"** ou **"isso foi injusto"**? Onde? | |
| Pareceu **entediada** em algum momento? Onde? | |
| Algum **som** incomodou (fez careta, abaixou o volume)? | |
| Chegou ao fim? Quis **jogar de novo** para melhorar o tempo? | |

## Depois (só agora pode conversar)
1. *"O que você fazia nesse jogo?"*
2. *"Teve alguma hora que você não sabia o que fazer? Onde?"*
3. *"Como você descobriu o pulo alto na mola?"* (se descobriu)
4. *"O que era a parte roxa?"*
5. *"Qual foi o melhor momento? E o pior?"*

Então rode o mapa de mortes:
```bash
cd ~/gamedev/03-plataforma
godot --headless --path . --script res://tools/mapa_mortes.gd
```
Ele lê a sessão mais recente e imprime, por fase: mortes, quantas vezes apertou R, tempo e os
pontos onde mais morreu. Também salva um mapa de cada fase com as mortes marcadas (X vermelho
= espinho, X azul = queda, verde = checkpoint, branco = R). As sessões ficam em
`~/.local/share/godot/app_userdata/Plataforma/sessoes/`.

## Como ler
- **Anote os problemas, não as soluções** que a pessoa sugerir.
- **Muitos X juntos no mapa** = um ponto que trava. Pergunte: ela sabia **o que** fazer e errou a
  execução (ok, é desafio), ou **não sabia** o que fazer (o jogo não ensinou: conserte)?
- **"Tá difícil"** quase sempre quer dizer outra coisa: um aviso que não deu para ver, uma regra que
  ninguém entendeu, um pulo que não respondeu.
- **A resposta da pergunta** está em duas colunas: as perguntas que ela fez durante o jogo e as
  mecânicas que **descobriu sozinha** (pulo alto, mola alta, ponte, portal, pulo invertido).
  Se descobriu todas sem ajuda, o jogo ensina só jogando.
- Um testador é uma opinião. **Dois com o mesmo problema** é um padrão: conserte.
- Compare com você: na sua corrida foram **2:19.8 e 16 mortes**, com 5 na fase 1 e 5 na fase 7.

## Resultado (preencha)
- Testador 1: tempo ___ · mortes ___ · chegou ao fim? ___
- Testador 2: tempo ___ · mortes ___ · chegou ao fim? ___
- Mecânicas descobertas sozinho (pulo alto / mola alta / ponte / portal / pulo invertido):
- Perguntas que fizeram:
- Pontos que travaram (do mapa):
- Problemas que se repetiram:
- O que vou mudar:
