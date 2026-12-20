extends Node
## Robô que joga cada fase do começo ao fim: corre para a direita e pula em pontos marcados.
## Se chega na saída sem morrer, a fase TEM solução (e com o pulo de verdade, não com conta).
##
## Rodar:
##   godot --headless --path . --fixed-fps 60 res://tools/teste_fases.tscn
##
## Generosidade: cada rota roda 3 vezes, com TODOS os pulos 6 px antes, no ponto, e 6 px depois.
## Se só passa no ponto exato, a fase pede precisão demais para um jogador novo.
## Sai com código 1 se alguma fase falhar.

const TILE: float = Player.TILE
const MAX_SEC: float = 90.0
const SHIFTS: Array[float] = [-6.0, 0.0, 6.0]

## Para cada fase: a rota, em passos feitos em ordem. Cada passo espera o personagem chegar
## no x (no sentido em que está andando) e então:
##   [x, ticks]                pula, segurando ticks (0 = até cair)
##   [x, ticks, "para", n]     pula e solta a direção por n ticks (pulo parado)
##   [x, "para", n]            só para (sem pular) por n ticks, ex.: em cima de uma mola
##   [x, "vira"]               passa a andar para o outro lado
##   [x, "vira", "invertido"]  vira, mas só quando estiver de pé no teto (gravidade invertida)
## (A mola não precisa de botão: pisou, voou.)
const ROUTES: Dictionary = {
	"res://levels/fase_1.txt": [
		[9.6, 0], [15.4, 0], [21.6, 0], [32.6, 0], [42.4, 0], [48.0, 0], [56.4, 0], [59.6, 0],
		[80.9, 1], [84.9, 1], [88.9, 1], [96.4, 0], [104.4, 0], [108.4, 0],
	],
	"res://levels/fase_2.txt": [
		[91.6, 0], [96.6, 0], [101.6, 0],
	],
	"res://levels/fase_3.txt": [
		[38.6, 0], [41.6, 0], [45.6, 0], [57.6, 10], [62.6, 10], [67.6, 10], [72.6, 10],
		[96.4, 0], [113.6, 0],
	],
	"res://levels/fase_4.txt": [
		[49.6, 0], [53.6, 0],
	],
	"res://levels/fase_5.txt": [
		[29.5, 0], [37.6, 0], [43.6, 0], [52.5, 0],
	],
	"res://levels/fase_6.txt": [
		[1.6, 0],
	],
	"res://levels/fase_7.txt": [
		[10.2, 0, "para", 90], [30.6, 0],
	],
	"res://levels/fase_8.txt": [
		[10.6, 0], [20.6, 0], [0.0, "vira", "invertido"], [21.6, 1],
	],
}

var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for path: String in ROUTES:
		var results: PackedStringArray = []
		var all_ok: bool = true
		for shift in SHIFTS:
			var result: Dictionary = await _play(path, ROUTES[path], shift)
			all_ok = all_ok and result.ok
			results.append("%+.0f px: %s" % [shift, result.text])
		print("%s  %s" % ["OK    " if all_ok else "FALHOU", path.get_file()])
		for line in results:
			print("        ", line)
		if not all_ok:
			_failures += 1
	await _check_lessons()
	print("\n%s" % ("TODAS AS FASES TÊM SOLUÇÃO E AS LIÇÕES SÃO NECESSÁRIAS" if _failures == 0 else "%d FASE(S) COM PROBLEMA" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Uma fase só ENSINA se a lição for necessária: sem ela, tem que dar errado.
func _check_lessons() -> void:
	print("\nLições (sem a lição, tem que dar errado):")
	# Fase 1: o corredor com espinhos no teto com pulos ALTOS (segurando) tem que matar.
	var route: Array = ROUTES["res://levels/fase_1.txt"].duplicate(true)
	for jump: Array in route:
		if jump[0] > 80.0 and jump[0] < 90.0:
			jump[1] = 0
	var result: Dictionary = await _play("res://levels/fase_1.txt", route, 0.0)
	var ok: bool = result.text.begins_with("MORREU") and result.text.contains("x = 8")
	_lesson("fase 1: pulo alto no corredor de espinhos -> %s" % result.text, ok)
	# Fase 3: parar em cima da ponte longa (x 24-31) tem que derrubar.
	Main.level_path = "res://levels/fase_3.txt"
	var main: Main = load("res://main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	main.player.reset_at(Vector2(27.5 * TILE, 26.0 * TILE - 20.0))
	await _frames(90)
	_lesson("fase 3: parado na ponte que desmorona por 1,5 s -> mortes = %d" % main.deaths,
			main.deaths == 1)
	main.queue_free()
	await _frames(2)

	# Fase 4: o voo do portal depende da velocidade. Cair do topo do poço atravessa o cânion
	# (o robô já provou); entrar DEVAGAR (encostado na boca, quase parado) não atravessa.
	# (Cair 1 bloco só já dá 459 px/s e atravessa: a gravidade da queda é forte.)
	main = await _open("res://levels/fase_4.txt")
	main.player.reset_at(Vector2(63.0 * TILE, 27.0 * TILE - 21.0))
	await _frames(120)
	_lesson("fase 4: entrando devagar no portal do poço -> mortes = %d (tem que cair no cânion)"
			% main.deaths, main.deaths == 1)
	main.queue_free()
	await _frames(2)

	# Fase 5: de cabeça para baixo, o pulo tem a mesma altura (3,5 blocos, agora para baixo).
	main = await _open("res://levels/fase_5.txt")
	var player: Player = main.player
	player.reset_at(Vector2(14.5 * TILE, 19.0 * TILE))  # dentro da 1ª zona roxa
	await _frames(60)
	var ceiling_y: float = player.global_position.y
	var on_ceiling: bool = player.is_on_floor() and player.gravity_sign < 0.0
	Input.action_press("jump")
	var lowest: float = ceiling_y
	for i in 40:
		await _frames(1)
		lowest = maxf(lowest, player.global_position.y)
	Input.action_release("jump")
	_lesson("fase 5: na zona roxa ficou de pé no teto (%s) e o pulo desceu %.2f blocos (alvo 3,50)"
			% ["sim" if on_ceiling else "não", (lowest - ceiling_y) / TILE],
			on_ceiling and absf((lowest - ceiling_y) / TILE - 3.5) < 0.1)
	main.queue_free()
	await _frames(2)

	# Fase 7 (puzzle): andar pelo teto até o portal do teto entra devagar e cai nos espinhos.
	# Só "cair para cima" de longe (pular embaixo dele) dá velocidade para atravessar.
	main = await _open("res://levels/fase_7.txt")
	main.player.reset_at(Vector2(7.5 * TILE, 2.0 * TILE + 20.0))  # de pé no teto da zona
	await _frames(20)
	Input.action_press("move_right")
	await _frames(40)
	Input.action_release("move_right")
	await _frames(120)
	_lesson("fase 7: andando pelo teto até o portal -> mortes = %d (tem que cair nos espinhos)"
			% main.deaths, main.deaths == 1)
	main.queue_free()
	await _frames(2)


func _open(path: String) -> Main:
	Main.level_path = path
	var main: Main = load("res://main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	return main


func _lesson(text: String, ok: bool) -> void:
	print("%s  %s" % ["OK    " if ok else "FALHOU", text])
	if not ok:
		_failures += 1


func _play(path: String, route: Array, shift: float) -> Dictionary:
	Main.level_path = path
	var main: Main = load("res://main.tscn").instantiate()
	add_child(main)
	var player: Player = main.player
	var done: Array[bool] = [false]
	main.level.goal_reached.connect(func() -> void: done[0] = true)
	await _frames(10)
	var step: int = 0
	var holding: int = -1  # ticks restantes segurando o pulo (-1 = solto)
	var stopped: int = 0  # ticks restantes sem andar
	var direction: float = 1.0
	var airborne: bool = false
	var result := {"ok": false, "text": ""}
	Input.action_press("move_right")
	for frame in int(MAX_SEC * 60):
		await _frames(1)
		if done[0]:
			result = {"ok": true, "text": "chegou em %.1f s, sem morrer" % (frame / 60.0)}
			break
		if main.deaths > 0:
			result.text = "MORREU perto de x = %.1f, y = %.1f (próximo pulo: nº %d)" % [
					player.global_position.x / TILE, player.global_position.y / TILE, step + 1]
			break
		# Andar (ou ficar parado) no sentido atual.
		if stopped > 0:
			stopped -= 1
			if stopped == 0:
				Input.action_press("move_right" if direction > 0.0 else "move_left")
		# Próximo passo da rota, ao chegar no x dele (no sentido em que está andando).
		# (Pulos só no chão, como uma pessoa: apertar ainda no ar, vindo do pulo anterior, se perde.)
		var reached: bool = step < route.size() and stopped == 0 and holding < 0 \
				and (player.global_position.x - (route[step][0] * TILE + shift)) * direction >= 0.0
		if reached and route[step].size() >= 2 and route[step][1] is String:
			var order: Array = route[step]
			var waits_ceiling: bool = order.size() >= 3 and order[2] == "invertido"
			if order[1] == "vira" and waits_ceiling and not (player.gravity_sign < 0.0 and player.is_on_floor()):
				pass  # ainda não chegou no teto
			elif order[1] == "vira":
				direction = -direction
				Input.action_release("move_right")
				Input.action_release("move_left")
				Input.action_press("move_right" if direction > 0.0 else "move_left")
				step += 1
			elif player.is_on_floor():  # "para"
				stopped = order[2]
				Input.action_release("move_right")
				Input.action_release("move_left")
				step += 1
		elif reached and player.is_on_floor():
			Input.action_press("jump")
			holding = route[step][1] if route[step][1] > 0 else 9999
			airborne = false
			if route[step].size() >= 4:
				stopped = route[step][3]
				Input.action_release("move_right")
				Input.action_release("move_left")
			step += 1
		elif holding >= 0:
			holding -= 1
			if not player.is_on_floor():
				airborne = true
			if holding <= 0 or (airborne and player.is_on_floor()):
				Input.action_release("jump")
				holding = -1
	if not result.ok and result.text == "":
		result.text = "não chegou em %d s (parou em x = %.1f, y = %.1f)" % [MAX_SEC,
				player.global_position.x / TILE, player.global_position.y / TILE]
	Input.action_release("move_right")
	Input.action_release("move_left")
	Input.action_release("jump")
	main.queue_free()
	await _frames(2)
	return result


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
