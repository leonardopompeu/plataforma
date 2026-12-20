class_name Run
extends RefCounted
## A partida em andamento: tempo e mortes, da fase atual e da partida inteira.
##
## Tudo "static": passar de fase RECARREGA a cena (a Main antiga some e nasce outra), mas
## estes números sobrevivem à troca. A Main só lê e soma.
##
## O tempo conta em TICKS de física (60 por segundo), não em segundos do relógio: assim um
## travamento do computador não rouba tempo, e o robô de teste mede igual ao jogador.
## Conta também o tempo morto (o 0,45 s antes de renascer): morrer custa tempo, de propósito.
## A pausa para o relógio.

## Corrida = as 8 fases seguidas, valendo recorde. Treino = uma fase só, escolhida no menu.
enum Kind { RUN, PRACTICE }

static var kind: Kind = Kind.RUN
static var level_index: int = 0
## Ticks e mortes da fase ATUAL (zera ao passar de fase; no treino, também ao recomeçar).
static var level_ticks: int = 0
static var level_deaths: int = 0
## Resultado de cada fase já terminada nesta corrida, na ordem: {ticks, deaths, record}.
static var results: Array[Dictionary] = []


static func start_run() -> void:
	kind = Kind.RUN
	level_index = 0
	results.clear()
	_reset_level()


static func start_practice(index: int) -> void:
	kind = Kind.PRACTICE
	level_index = index
	results.clear()
	_reset_level()


## A fase acabou: guarda o resultado e prepara a próxima. Devolve o resultado.
static func finish_level(is_record: bool) -> Dictionary:
	var result := {"ticks": level_ticks, "deaths": level_deaths, "record": is_record}
	results.append(result)
	level_index += 1
	_reset_level()
	return result


static func restart_level() -> void:
	if kind == Kind.PRACTICE:
		_reset_level()  # no treino cada tentativa é limpa; na corrida, o tempo continua correndo


static func total_ticks() -> int:
	var total: int = level_ticks
	for r in results:
		total += r.ticks
	return total


static func total_deaths() -> int:
	var total: int = level_deaths
	for r in results:
		total += r.deaths
	return total


static func _reset_level() -> void:
	level_ticks = 0
	level_deaths = 0


## 1234 ticks -> "0:20.5". Décimos de segundo: num jogo de plataforma, eles importam.
static func format_ticks(ticks: int) -> String:
	var tenths: int = ticks * 10 / 60
	return "%d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]
