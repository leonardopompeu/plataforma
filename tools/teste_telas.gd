extends Node
## Teste automático das telas, do relógio e do recorde (marco 6).
##
## Rodar:
##   godot --headless --path . --fixed-fps 60 res://tools/teste_telas.tscn
##
## Aqui a Main é a cena PRINCIPAL de verdade (change_scene_to_file), porque passar de fase
## recarrega a cena. Por isso o teste se copia para fora da cena (direto na raiz) antes de
## trocar: senão a troca apagaria o próprio teste. O recorde vai para outro arquivo, apagado no fim: o seu fica intacto.
## Sai com código 1 se algum teste falhar.

const TEST_RECORDS: String = "user://teste_recorde.cfg"

var _failures: int = 0


static var _spawned: bool = false


func _ready() -> void:
	if not _spawned:
		_spawned = true
		get_tree().root.add_child.call_deferred((get_script() as GDScript).new())
		return
	Records.path = TEST_RECORDS
	SessionLog.dir = "user://teste_sessoes"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_RECORDS))
	_run.call_deferred()


func _run() -> void:
	print("\n== Menu inicial")
	Main.mode = Main.Mode.MENU
	get_tree().change_scene_to_file("res://main.tscn")
	await _frames(10)
	var main: Main = get_tree().current_scene
	_check("abre no menu, com o personagem parado", main.menus.screen == GameMenus.Screen.MENU
			and main.player.process_mode == Node.PROCESS_MODE_DISABLED and main.hud == null)

	print("\n== Corrida: o relógio, a pausa e a troca de fase")
	main.menus.play_pressed.emit()
	main = await _new_scene()
	_check("Jogar abre a fase 1 na corrida, com o canto da tela", Main.mode == Main.Mode.PLAY
			and Run.kind == Run.Kind.RUN and main.hud != null
			and Main.level_path == Main.CAMPAIGN[0])
	var before: int = Run.level_ticks
	await _frames(60)
	var counted: int = Run.level_ticks - before
	_check("60 ticks jogando = %d ticks no relógio" % counted, absi(counted - 60) <= 1)
	main.menus.pause_requested.emit()
	before = Run.level_ticks
	await _frames(60)
	_check("pausado: o jogo para e o relógio também (%d ticks a mais)" % (Run.level_ticks - before),
			get_tree().paused and main.menus.screen == GameMenus.Screen.PAUSE and Run.level_ticks == before)
	main.menus.resume_pressed.emit()
	await _frames(2)
	_check("Continuar tira a pausa", not get_tree().paused and main.menus.screen == GameMenus.Screen.NONE)
	var ticks_at_goal: int = Run.level_ticks
	_touch_goal(main)
	main = await _new_scene()
	var saved: Dictionary = Records.load_data()
	_check("chegou na saída: abre a fase 2 e guarda o tempo da fase 1 (%s)"
			% Run.format_ticks(saved.level_ticks[0]),
			Main.level_path == Main.CAMPAIGN[1] and Run.results.size() == 1
			and absi(saved.level_ticks[0] - ticks_at_goal) <= 2 and Records.unlocked(saved, 1)
			and not Records.unlocked(saved, 2))

	print("\n== Morrer e recomeçar custam tempo na corrida")
	before = Run.level_ticks
	main.player.reset_at(Vector2(main.level.bounds().get_center().x, main.level.bounds().end.y + 200.0))
	await _frames(10)
	_check("caiu do mapa: 1 morte no relógio da corrida", Run.level_deaths == 1)
	await _frames(40)
	main.restart_level()
	main = await _new_scene()
	_check("R na corrida: a fase recomeça mas o tempo continua (%d ticks)" % Run.level_ticks,
			Run.level_ticks > before + 40 and Run.level_deaths == 1)

	print("\n== Fim da corrida")
	Run.level_index = Main.CAMPAIGN.size() - 1
	main._go(Main.Mode.PLAY, Main.CAMPAIGN[Main.CAMPAIGN.size() - 1])
	main = await _new_scene()
	_touch_goal(main)
	await _frames(90)
	saved = Records.load_data()
	_check("depois da fase 8, a tela de fim, com recorde salvo (%s, %d mortes)"
			% [Run.format_ticks(saved.best_run_ticks), saved.best_run_deaths],
			main.menus.screen == GameMenus.Screen.END and saved.best_run_ticks == Run.total_ticks()
			and saved.runs_finished == 1 and saved.best_run_deaths == 1)
	main.menus.menu_pressed.emit()
	main = await _new_scene()
	_check("Menu volta ao menu inicial", Main.mode == Main.Mode.MENU
			and main.menus.screen == GameMenus.Screen.MENU)

	print("\n== Treino")
	main.menus.levels_pressed.emit()
	await _frames(2)
	_check("tela de fases aberta", main.menus.screen == GameMenus.Screen.LEVELS)
	main.menus.level_chosen.emit(1)
	main = await _new_scene()
	_check("escolheu a fase 2: treino na fase 2", Run.kind == Run.Kind.PRACTICE
			and Main.level_path == Main.CAMPAIGN[1])
	await _frames(30)
	main.restart_level()
	main = await _new_scene()
	_check("R no treino: tentativa nova, relógio zerado (%d ticks)" % Run.level_ticks,
			Run.level_ticks <= 6)
	_touch_goal(main)
	await _frames(90)
	_check("chegou na saída do treino: tela de resultado", main.menus.screen
			== GameMenus.Screen.PRACTICE_DONE)
	main.menus.next_pressed.emit()
	main = await _new_scene()
	_check("Próxima fase abre a fase 3 no treino", Main.level_path == Main.CAMPAIGN[2]
			and Run.kind == Run.Kind.PRACTICE and Run.level_index == 2)

	print("\n== Diário da sessão (para o mapa de mortes)")
	var log_text: String = FileAccess.get_file_as_string(SessionLog.path())
	_check("o diário gravou entradas, a morte (queda), o R e as chegadas",
			log_text.contains(",morte,") and log_text.contains(",queda") and log_text.contains(",recomecou,")
			and log_text.count(",chegou,") == 3 and log_text.contains(",treino,"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SessionLog.path()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SessionLog.dir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_RECORDS))
	print("\n%s" % ("TUDO CERTO" if _failures == 0 else "%d FALHA(S)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Põe o personagem dentro da porta de saída.
func _touch_goal(main: Main) -> void:
	main.player.reset_at(main.level.goal.global_position + Vector2(0, -20))


## Espera a cena recarregar e devolve a Main nova.
func _new_scene() -> Main:
	var old: Node = get_tree().current_scene
	for i in 300:
		await get_tree().process_frame
		if get_tree().current_scene != null and get_tree().current_scene != old and get_tree().current_scene.is_node_ready():
			break
	await _frames(5)
	return get_tree().current_scene


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["OK    " if ok else "FALHOU", text])
	if not ok:
		_failures += 1
