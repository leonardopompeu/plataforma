extends Node
## Tira fotos das telas (menu, fases, jogo com o canto, pausa, fim) para conferir o layout.
## Rodar COM janela (não headless):
##   godot --path . res://tools/foto_telas.tscn -- /pasta/das/fotos
## Usa um recorde de mentira em outro arquivo: o seu fica intacto.

static var _spawned: bool = false
var _dir: String


func _ready() -> void:
	if not _spawned:
		_spawned = true
		get_tree().root.add_child.call_deferred((get_script() as GDScript).new())
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	Records.path = "user://foto_recorde.cfg"
	var fake: Array[int] = [2468, 3011, 4522, 3300, 0, 0, 0, 0]
	Records._save({"best_run_ticks": 0, "best_run_deaths": 0, "runs_finished": 0, "level_ticks": fake})
	_run.call_deferred()


func _run() -> void:
	Main.mode = Main.Mode.MENU
	get_tree().change_scene_to_file("res://main.tscn")
	await _wait(30)
	await _shot("1_menu")
	var main: Main = get_tree().current_scene
	main.menus.show_levels(Records.load_data())
	await _wait(5)
	await _shot("2_fases")
	main.menus.play_pressed.emit()
	await _wait(60)
	Run.level_ticks = 3725
	Run.level_deaths = 7
	await _wait(5)
	await _shot("3_jogo")
	main = get_tree().current_scene
	main.hud.show_level_card(0, {"ticks": 3725, "deaths": 7, "record": true})
	await _wait(5)
	await _shot("4_cartao")
	main.menus.pause_requested.emit()
	await _wait(5)
	await _shot("5_pausa")
	main.menus.resume_pressed.emit()
	var results: Array[Dictionary] = []
	for i in 8:
		results.append({"ticks": 2000 + i * 517, "deaths": i * 3 % 7, "record": i % 3 == 0})
	main.menus.show_end(results, 41234, 23, true, Records.load_data())
	await _wait(5)
	await _shot("6_fim")
	main.menus.show_practice_done(2, {"ticks": 4100, "deaths": 2, "record": false}, 3900, true)
	await _wait(5)
	await _shot("7_treino")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Records.path))
	get_tree().quit()


func _wait(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_dir.path_join(name + ".png"))
