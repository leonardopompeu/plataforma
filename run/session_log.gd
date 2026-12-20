class_name SessionLog
extends RefCounted
## O "diário de bordo" do playtest: cada morte, checkpoint, recomeço e chegada, com o lugar
## e a hora, num CSV em user://sessoes/ (uma sessão por arquivo).
##
## Para quê: no playtest silencioso você assiste sem falar e não dá para anotar tudo.
## Depois, tools/mapa_mortes.gd desenha cada fase com as mortes marcadas e mostra onde a
## pessoa travou, sem depender da memória de ninguém.
##
## Só grava jogando de verdade (corrida ou treino), nunca nos testes. Cada linha é gravada
## na hora (abre, escreve no fim, fecha): se o jogo fechar no meio, nada se perde.
##
## Colunas: tick (da sessão), modo (corrida/treino), fase (1-8), evento, x, y (em blocos), detalhe

## "static var" para o teste apontar para outra pasta (e não sujar as suas sessões).
static var dir: String = "user://sessoes"

static var _path: String = ""
static var _session_ticks: int = 0


## O arquivo desta sessão ("" = ainda nada gravado).
static func path() -> String:
	return _path


## Chamado a cada tick jogando: o relógio da sessão (não zera ao trocar de fase).
static func tick() -> void:
	_session_ticks += 1


static func write(event: String, where: Vector2 = Vector2.ZERO, detail: String = "") -> void:
	if _path == "":
		DirAccess.make_dir_recursive_absolute(dir)
		var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
		if OS.get_cmdline_user_args().has("--playtest"):
			stamp += "_playtest"
		_path = dir.path_join(stamp + ".csv")
		var header := FileAccess.open(_path, FileAccess.WRITE)
		if header == null:
			return
		header.store_line("tick,modo,fase,evento,x,y,detalhe")
		header.close()
	var file := FileAccess.open(_path, FileAccess.READ_WRITE)
	if file == null:
		return
	file.seek_end()
	var cell: Vector2 = where / Player.TILE
	file.store_line("%d,%s,%d,%s,%.1f,%.1f,%s" % [_session_ticks,
			"corrida" if Run.kind == Run.Kind.RUN else "treino", Run.level_index + 1,
			event, cell.x, cell.y, detail])
	file.close()
