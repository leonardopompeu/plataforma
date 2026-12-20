class_name Records
extends RefCounted
## Os recordes, salvos entre uma sessão e outra (veio do jogo 02, com outros números).
##
## Onde fica: "user://" é a pasta de dados do jogo, FORA do projeto (no Linux:
## ~/.local/share/godot/app_userdata/Plataforma/recorde.cfg). O jogo exportado não pode
## escrever na própria pasta, por isso todo jogo salva em user://.
##
## Formato ConfigFile (texto "chave = valor", dá para abrir e ler). Tempos em ticks (60/s).
## Gravação segura: escreve num temporário e só depois troca pelo verdadeiro. Se o jogo
## fechar no meio, o recorde antigo continua inteiro.
##
## Fase terminada pelo menos uma vez = fase liberada no menu "Fases" (a próxima também).

## Com "-- --playtest" na linha de comando, usa um recorde separado e vazio: quem nunca
## jogou vê o jogo como novo (sem recorde, fases trancadas) e o SEU recorde fica intacto.
static var path: String = "user://recorde_playtest.cfg" \
		if OS.get_cmdline_user_args().has("--playtest") else "user://recorde.cfg"
const VERSION: int = 1
static var _fresh_done: bool = false
const LEVEL_COUNT: int = 8


## O que está salvo. Sem arquivo ainda: tudo zerado (0 ticks = "nunca terminou").
static func load_data() -> Dictionary:
	var empty: Array[int] = []
	empty.resize(LEVEL_COUNT)
	var data := {"best_run_ticks": 0, "best_run_deaths": 0, "runs_finished": 0,
			"level_ticks": empty}
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return data
	for key in data:
		data[key] = file.get_value("recorde", key, data[key])
	# Arquivo de uma versão com menos fases: completa com zeros.
	var levels: Array = data.level_ticks
	while levels.size() < LEVEL_COUNT:
		levels.append(0)
	return data


## Uma fase terminada (na corrida ou no treino). Devolve true se foi o melhor tempo dela.
static func submit_level(index: int, ticks: int) -> bool:
	var data: Dictionary = load_data()
	var best: int = data.level_ticks[index]
	var is_record: bool = best == 0 or ticks < best
	if is_record:
		data.level_ticks[index] = ticks
		_save(data)
	return is_record


## As 8 fases seguidas. Devolve true se foi a corrida mais rápida.
static func submit_run(ticks: int, deaths: int) -> bool:
	var data: Dictionary = load_data()
	data.runs_finished += 1
	var is_record: bool = data.best_run_ticks == 0 or ticks < data.best_run_ticks
	if is_record:
		data.best_run_ticks = ticks
		data.best_run_deaths = deaths
	_save(data)
	return is_record


## No modo playtest, cada vez que o jogo ABRE começa do zero (testador novo = jogo novo).
static func start_fresh_if_playtest() -> void:
	if _fresh_done or not OS.get_cmdline_user_args().has("--playtest"):
		return
	_fresh_done = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func unlocked(data: Dictionary, index: int) -> bool:
	return index == 0 or data.level_ticks[index - 1] > 0


static func _save(data: Dictionary) -> void:
	var file := ConfigFile.new()
	file.set_value("meta", "version", VERSION)
	for key in data:
		file.set_value("recorde", key, data[key])
	var temp_path: String = path + ".tmp"
	if file.save(temp_path) != OK:
		push_warning("Records: não consegui gravar o recorde em " + temp_path)
		return
	DirAccess.rename_absolute(temp_path, path)  # a troca é instantânea: ou fica o velho, ou o novo
