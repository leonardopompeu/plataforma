extends Node
## Teste automático do pulo: aperta os botões em ticks EXATOS e confere cada ajuda.
##
## Rodar:
##   godot --headless --path . --fixed-fps 60 res://tools/teste_pulo.tscn
## Para também gravar o pulo completo num CSV (t,y por tick) e conferir com a calculadora:
##   godot --headless --path . --fixed-fps 60 res://tools/teste_pulo.tscn -- /caminho/pulo.csv
##
## Truque: "await get_tree().process_frame" acorda ENTRE dois ticks de física, que é quando
## uma pessoa de verdade aperta o botão: o que apertarmos ali vale para o próximo tick.
## (Apertar DENTRO de um tick de física, em physics_frame, não serve: o Godot marca o
## "acabou de apertar" só para o tick seguinte, mas o "segurando" vale na hora. Um toque de
## 1 tick viraria "apertou e soltou no mesmo tick".)
## Sai com código 1 se algum teste falhar.

const TILE: float = Player.TILE
const FLOOR_Y: float = 20.0 * TILE  # topo do chão da sala

var _main: Main
var _player: Player
var _failures: int = 0
var _jumps: int = 0


func _ready() -> void:
	Main.mode = Main.Mode.DEV  # sem menu, sem relógio, sem mexer no seu recorde
	_load_level("res://levels/sala_testes.txt")
	_run.call_deferred()


func _load_level(path: String) -> void:
	if _main:
		_main.free()
	Main.level_path = path
	_main = load("res://main.tscn").instantiate()
	add_child(_main)
	_player = _main.player
	_player.jumped.connect(func() -> void: _jumps += 1)


func _run() -> void:
	await _frames(5)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	await _test_full_and_tap(args[0] if args.size() > 0 else "")
	await _test_buffer()
	await _test_coyote()
	await _test_no_double_jump()
	await _test_corner()
	await _test_reach()
	_load_level("res://levels/fase_teste.txt")
	await _frames(5)
	await _test_level()
	print("\n%s" % ("TUDO CERTO" if _failures == 0 else "%d FALHA(S)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


# --- Os testes ---------------------------------------------------------------------

func _test_full_and_tap(csv_path: String) -> void:
	print("\n== Pulo completo e pulo curto")
	var full: Dictionary = await _measure_jump(_main.level.spawn, 0, csv_path)
	_check("pulo completo sobe %.2f blocos em %.3f s (alvo %.2f em %.3f)" % [full.height,
			full.apex_sec, _player.jump_height_tiles, _player.apex_time_sec],
			absf(full.height - _player.jump_height_tiles) < 0.05 * _player.jump_height_tiles
			and absf(full.apex_sec - _player.apex_time_sec) < 0.05 * _player.apex_time_sec)
	var tap: Dictionary = await _measure_jump(_main.level.spawn, 1)
	var ratio: float = tap.height / full.height
	_check("toque de 1 tick sobe %.2f blocos (%d%% do completo; bom: 15 a 60%%)" % [tap.height,
			roundi(ratio * 100)], ratio > 0.15 and ratio < 0.6)


func _test_buffer() -> void:
	print("\n== Buffer (apertar ANTES de tocar o chão)")
	var drop := Vector2(_main.level.spawn.x, FLOOR_Y - 20.0 - 3.0 * TILE)  # 3 blocos acima do chão
	# Referência: cai sem apertar nada; em que tick o chão aparece?
	await _settle_in_air(drop)
	# (Espera pelo menos 1 tick: logo depois do teletransporte, is_on_floor() ainda lembra
	# do chão de onde ele saiu, até o próximo movimento.)
	var floor_frame: int = 0
	while true:
		await _frames(1)
		floor_frame += 1
		if _player.is_on_floor():
			break
	var expected: int = _player.buffer_ticks()
	var best: int = -1
	for early in range(1, expected + 3):
		await _settle_in_air(drop)
		var before: int = _jumps
		for frame in floor_frame + 2:
			if frame == floor_frame - early:
				Input.action_press("jump")
			await _frames(1)
		Input.action_release("jump")
		if _jumps > before:
			best = early
	_check("apertar até %d ticks antes do chão ainda pula (buffer = %d ticks)" % [best, expected],
			best == expected)
	# Apertou e soltou ANTES de tocar o chão: tem que ser pulo curto, igual a soltar no tick do pulo.
	var released_early: float = await _buffered_height(drop, floor_frame, 3, floor_frame - 1)
	var released_on_land: float = await _buffered_height(drop, floor_frame, 3, floor_frame)
	_check("buffer soltando antes de tocar o chão: %.2f blocos; soltando no tick do pulo: %.2f"
			% [released_early, released_on_land],
			absf(released_early - released_on_land) < 0.01 and released_early < 2.0)


func _test_coyote() -> void:
	print("\n== Coyote time (pular logo DEPOIS de sair da borda)")
	# Em cima do degrau de 3 blocos (x de 416 a 512), perto da borda direita, andando para a direita.
	var ledge := Vector2(490.0, 17.0 * TILE - 20.0)
	await _settle(ledge)
	Input.action_press("move_right")
	var left_frame: int = 0
	while _player.is_on_floor():
		await _frames(1)
		left_frame += 1
	Input.action_release("move_right")
	var expected: int = _player.coyote_ticks()
	var best: int = -1
	for late in range(1, expected + 3):
		await _settle(ledge)
		var before: int = _jumps
		Input.action_press("move_right")
		for frame in left_frame + late + 1:
			if frame == left_frame - 1 + late:
				Input.action_press("jump")
			await _frames(1)
		Input.action_release("jump")
		Input.action_release("move_right")
		if _jumps > before:
			best = late
	_check("pular até %d ticks depois de sair da borda ainda vale (coyote = %d ticks)"
			% [best, expected], best == expected)


func _test_no_double_jump() -> void:
	print("\n== Sem pulo duplo dentro da janela de coyote")
	await _settle(_main.level.spawn)
	var before: int = _jumps
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(1)
	Input.action_press("jump")  # segundo aperto, ainda dentro dos 6 ticks do coyote
	await _frames(2)
	Input.action_release("jump")
	await _frames(60)
	_check("dois apertos rápidos = %d pulo(s)" % (_jumps - before), _jumps - before == 1)


func _test_corner() -> void:
	print("\n== Correção de quina (teto baixo sobre a plataforma do meio)")
	# Teto: x de 608 a 672, embaixo em y = 320. Plataforma embaixo: topo em y = 448.
	var block_left: float = 19.0 * TILE
	var block_bottom: float = 10.0 * TILE
	var on_platform_y: float = 14.0 * TILE - 20.0
	# Cabeça 2 px dentro da quina esquerda do teto: tem que escorregar e passar.
	var start := Vector2(block_left - 12.0 + 2.0, on_platform_y)
	var corner: Dictionary = await _measure_jump(start, 0)
	# (Anda 1 px a mais que a sobreposição: é a margem de segurança da colisão, safe_margin.)
	_check("pegando 2 px da quina: passou do teto (cabeça em y %.0f < %.0f) e andou %.0f px"
			% [corner.top_y - 20.0, block_bottom, corner.shift_x],
			corner.top_y - 20.0 < block_bottom and absf(corner.shift_x) <= 3.5)
	# Embaixo do meio do teto: tem que bater a cabeça e NÃO escorregar.
	var under: Dictionary = await _measure_jump(Vector2(640.0, on_platform_y), 0)
	_check("embaixo do meio do teto: bateu (cabeça em y %.0f) e andou %.0f px"
			% [under.top_y - 20.0, under.shift_x],
			absf(under.top_y - 20.0 - block_bottom) < 1.0 and under.shift_x == 0.0)


func _test_reach() -> void:
	print("\n== Todo pulo do caminho da sala é alcançável (correndo e pulando direto)")
	# [de onde sai (x em blocos, topo do chão em blocos), direção, topo do destino, nome]
	var jumps: Array = [
		[15.5, 17, 1.0, 14, "degrau de 3 -> plataforma do meio"],
		[33.5, 20, -1.0, 17, "chão -> escada, 1º degrau"],
		[31.5, 17, 1.0, 14, "escada, 1º -> 2º"],
		[34.5, 14, -1.0, 11, "escada, 2º -> 3º"],
		[31.5, 11, 1.0, 8, "escada, 3º -> 4º"],
	]
	for jump: Array in jumps:
		await _settle(Vector2(jump[0] * TILE, jump[1] * TILE - 20.0))
		var action: String = "move_right" if jump[2] > 0.0 else "move_left"
		Input.action_press(action)
		Input.action_press("jump")
		var landed_y: float = INF
		for frame in 90:
			await _frames(1)
			if frame > 3 and _player.is_on_floor():
				landed_y = _player.global_position.y + 20.0
				break
		Input.action_release(action)
		Input.action_release("jump")
		_check("%s: caiu no topo y = %.1f blocos (alvo %d)" % [jump[4], landed_y / TILE, jump[3]],
				absf(landed_y - jump[3] * TILE) < 1.0)


func _test_level() -> void:
	print("\n== Fase de teste (TileMap, espinhos, buraco, checkpoints)")
	var ground_y: float = 26.0 * TILE - 20.0
	# Correr sobre o chão de blocos 32x32 lado a lado: não pode enganchar nas emendas.
	await _settle(Vector2(1.5 * TILE, ground_y))
	Input.action_press("move_right")
	var slowest: float = INF
	for frame in 60:
		await _frames(1)
		if frame > 10:
			slowest = minf(slowest, _player.velocity.x)
	Input.action_release("move_right")
	_check("correndo sobre 9 emendas de blocos, a velocidade nunca caiu (mínima %.0f de %.0f px/s)"
			% [slowest, _player.run_speed_tiles * TILE], slowest > _player.run_speed_tiles * TILE - 1.0)

	# Espinhos (x 14-17): de pé em cima, morre. Ao lado, encostando na casa vizinha, não.
	_main.deaths = 0
	await _settle(Vector2(15.5 * TILE, ground_y))
	await _frames(40)
	_check("parado em cima dos espinhos: morreu e voltou ao começo (mortes = %d, x = %.0f)"
			% [_main.deaths, _player.global_position.x / TILE],
			_main.deaths == 1 and absf(_player.global_position.x - _main.level.spawn.x) < 1.0)
	_main.deaths = 0
	await _settle(Vector2(13.0 * TILE - 2.0, ground_y))  # corpo invade 10 px a casa do espinho
	await _frames(20)
	_check("raspando a lateral do espinho (10 px dentro da casa): não morreu (mortes = %d)"
			% _main.deaths, _main.deaths == 0)

	# Checkpoint em x = 22, depois cair no buraco (x 27-30): volta para o checkpoint.
	_main.deaths = 0
	await _settle(Vector2(20.5 * TILE, ground_y))
	Input.action_press("move_right")
	for frame in 80:
		await _frames(1)
	Input.action_release("move_right")
	await _frames(40)
	_check("passou pelo checkpoint e caiu no buraco: morreu e voltou à bandeira (mortes = %d, x = %.1f)"
			% [_main.deaths, _player.global_position.x / TILE],
			_main.deaths == 1 and absf(_player.global_position.x - 22.5 * TILE) < 1.0)

	# Todos os pulos obrigatórios da fase, correndo e pulando direto.
	var jumps: Array = [
		[13.4, 26, 1.0, 26, "por cima dos espinhos (saindo da beirada)", 18.0],
		[26.6, 26, 1.0, 26, "por cima do buraco (saindo da beirada)", 31.0],
		[34.5, 26, 1.0, 23, "escadaria, 1º degrau", 36.0],
		[38.5, 23, 1.0, 20, "escadaria, 2º degrau", 40.0],
		[42.5, 20, 1.0, 17, "escadaria, platô", 44.0],
		[61.5, 17, 1.0, 22, "platô -> 1ª plataforma sobre os espinhos", 64.0],
		[66.5, 22, 1.0, 22, "1ª -> 2ª plataforma", 69.0],
		[71.5, 22, 1.0, 26, "2ª plataforma -> chão depois dos espinhos", 75.0],
		[83.5, 26, 1.0, 23, "zigue-zague 1", 86.0],
		[88.5, 23, 1.0, 20, "zigue-zague 2", 91.0],
		[91.5, 20, -1.0, 17, "zigue-zague 3", 0.0],
		[88.5, 17, 1.0, 14, "zigue-zague 4", 91.0],
		[93.5, 14, 1.0, 14, "zigue-zague -> topo final", 96.0],
	]
	for jump: Array in jumps:
		await _jump_to(jump)


## Pulo [x de saída, chão de saída, direção, chão de chegada, nome, x mínimo (ou máximo, à esquerda)].
func _jump_to(jump: Array) -> void:
	_main.deaths = 0
	await _settle(Vector2(jump[0] * TILE, jump[1] * TILE - 20.0))
	var action: String = "move_right" if jump[2] > 0.0 else "move_left"
	Input.action_press(action)
	Input.action_press("jump")
	var landed := Vector2(INF, INF)
	for frame in 120:
		await _frames(1)
		if frame > 3 and _player.is_on_floor():
			landed = _player.global_position + Vector2(0, 20)
			break
	Input.action_release(action)
	Input.action_release("jump")
	var past: bool = landed.x >= jump[5] * TILE if jump[2] > 0.0 else landed.x <= 89.0 * TILE
	_check("%s: caiu em y = %.1f, x = %.1f blocos (alvo y = %d)" % [jump[4], landed.y / TILE,
			landed.x / TILE, jump[3]], absf(landed.y - jump[3] * TILE) < 1.0 and past
			and _main.deaths == 0)


# --- Ajudantes ---------------------------------------------------------------------

## Pula de `start` segurando `hold_ticks` ticks (0 = segura até cair) e mede o arco.
func _measure_jump(start: Vector2, hold_ticks: int, csv_path: String = "") -> Dictionary:
	await _settle(start)
	var start_y: float = _player.global_position.y
	var rows: PackedStringArray = ["t,y"]
	var top_y: float = start_y
	var apex_frame: int = 0
	var frame: int = 0
	Input.action_press("jump")
	rows.append("0.0,%f" % start_y)
	while true:
		await _frames(1)
		frame += 1
		if hold_ticks > 0 and frame == hold_ticks:
			Input.action_release("jump")
		var y: float = _player.global_position.y
		rows.append("%f,%f" % [frame / 60.0, y])
		if y < top_y:
			top_y = y
			apex_frame = frame
		if frame > 3 and _player.is_on_floor():
			break
	Input.action_release("jump")
	if csv_path != "":
		var file := FileAccess.open(csv_path, FileAccess.WRITE)
		file.store_string("\n".join(rows) + "\n")
		print("   (arco gravado em %s)" % csv_path)
	return {"height": (start_y - top_y) / TILE, "apex_sec": apex_frame / 60.0, "top_y": top_y,
			"shift_x": _player.global_position.x - start.x}


## Pulo com buffer: aperta em floor_frame - early, solta no frame release_frame.
func _buffered_height(drop: Vector2, floor_frame: int, early: int, release_frame: int) -> float:
	await _settle_in_air(drop)
	var top_y: float = INF
	for frame in floor_frame + 60:
		if frame == floor_frame - early:
			Input.action_press("jump")
		if frame == release_frame:
			Input.action_release("jump")
		await _frames(1)
		if frame > floor_frame:
			top_y = minf(top_y, _player.global_position.y)
	return (drop.y + 3.0 * TILE - top_y) / TILE


## Coloca o personagem parado num lugar e espera ele assentar no chão.
func _settle(where: Vector2) -> void:
	for action in ["jump", "move_left", "move_right"]:
		Input.action_release(action)
	await _frames(1)
	_player.reset_at(where)
	await _frames(20)


## Coloca o personagem parado no ar (vai cair a partir do próximo tick).
func _settle_in_air(where: Vector2) -> void:
	for action in ["jump", "move_left", "move_right"]:
		Input.action_release(action)
	await _settle(_main.level.spawn)
	_player.reset_at(where)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _check(text: String, ok: bool) -> void:
	print("   %s  %s" % ["OK    " if ok else "FALHOU", text])
	if not ok:
		_failures += 1
