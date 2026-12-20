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
##   [x, "segura", n]          aperta o pulo onde estiver (no ar também) e segura n ticks: mola alta
##   [x, "solta", n]           solta a direção por n ticks, mesmo no ar: frear um salto
## (A mola não precisa de botão: pisou, voou.)
const ROUTES: Dictionary = {
	"res://levels/fase_1.txt": [
		[9.6, 0], [15.4, 0], [21.6, 0], [32.6, 0], [42.4, 0], [48.0, 0], [56.4, 0], [59.6, 0],
		[80.9, 1], [84.9, 1], [88.9, 1], [96.4, 0], [104.4, 0], [108.4, 0],
		[115.4, 0], [118.8, "solta", 30], [119.5, 0], [123.2, "solta", 30], [123.5, 0],
		[126.9, "solta", 30], [127.5, 0], [134.7, 0],
	],
	"res://levels/fase_2.txt": [
		[33.0, "segura", 30], [68.0, "segura", 30], [82.5, "solta", 40], [84.4, 0],
	],
	"res://levels/fase_3.txt": [
		[38.6, 0], [41.6, 0], [45.6, 0], [57.6, 10], [62.6, 10], [67.6, 10], [72.6, 10],
		[130.2, 0],
	],
	"res://levels/fase_4.txt": [
		[49.6, 0], [53.6, 0], [99.0, "solta", 30], [102.2, 0],
	],
	"res://levels/fase_5.txt": [
		[29.5, 0], [37.6, 0], [43.6, 0], [52.5, 0], [91.6, 4], [96.3, 3],
	],
	"res://levels/fase_6.txt": [
		[1.6, 0], [27.0, "segura", 30],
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
	Main.mode = Main.Mode.DEV  # sem menu, sem relógio, sem mexer no seu recorde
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
	# Quantas vezes cada som tocou nas rotas (as 8 fases, 3 vezes cada), por minuto de jogo.
	var minutes: float = Engine.get_physics_frames() / 60.0 / 60.0
	var counts: Array = []
	for sound_name: String in Sfx.play_counts:
		counts.append([Sfx.play_counts[sound_name], sound_name])
	counts.sort()
	counts.reverse()
	var line: PackedStringArray = []
	for entry: Array in counts:
		line.append("%s %.0f" % [entry[1], entry[0] / minutes])
	print("\nSons por minuto nas rotas: ", ", ".join(line))
	await _check_lessons()
	await _check_lazy()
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
	# Fase 2: cada mola pede uma decisão; a decisão errada tem que dar errado.
	var r2: Array = ROUTES["res://levels/fase_2.txt"]
	await _lesson_route("fase 2: segurar (pulo alto) embaixo do teto de espinhos",
			"res://levels/fase_2.txt", [r2[0], [51.0, "segura", 30]])
	await _lesson_route("fase 2: pulo normal na 3ª mola (tinha que ser o alto)",
			"res://levels/fase_2.txt", [r2[0], r2[2], r2[3]])
	await _lesson_route("fase 2: não frear no salto para o pilar",
			"res://levels/fase_2.txt", [r2[0], r2[1], r2[3]])

	# Fase 6: a 1ª mola tem espinhos no teto (alto mata); a última só leva à saída no alto.
	await _lesson_route("fase 6: pulo alto na 1ª mola", "res://levels/fase_6.txt",
			[[1.6, 0], [3.4, "segura", 30]])
	await _lesson_route("fase 6: pulo normal na última mola", "res://levels/fase_6.txt",
			[[1.6, 0]])

	# Fase 4: saindo do portal do teto ainda correndo, passa da prateleira e cai nos espinhos.
	var r4: Array = ROUTES["res://levels/fase_4.txt"]
	await _lesson_route("fase 4: não frear ao sair do último portal", "res://levels/fase_4.txt",
			[r4[0], r4[1], r4[3]])
	# Fase 5: no teto da última zona há espinhos: tem que pular (para baixo) por cima.
	var r5: Array = ROUTES["res://levels/fase_5.txt"]
	await _lesson_route("fase 5: andar no teto sem pular os espinhos", "res://levels/fase_5.txt",
			r5.slice(0, 4))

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


func _lesson_route(text: String, path: String, route: Array) -> void:
	var result: Dictionary = await _play(path, route, 0.0)
	_lesson("%s -> %s" % [text, result.text], not result.ok)


## Teste do jogador preguiçoso: nenhuma fase pode ser vencida sem pensar,
## e ele não pode passar da metade de nenhuma fase longa (senão metade da fase é "só andar").
## Nas salas-puzzle de uma tela só, a distância não diz nada: basta ele não vencer.
##   "só direita": segura para a direita e nunca pula.
##   "pula sempre": segura para a direita e pula toda vez que encosta no chão.
func _check_lazy() -> void:
	print("\nJogador preguiçoso (tem que dar errado em todas):")
	var spam: Array = []
	for i in 400:
		spam.append([i * 0.5, 0])
	for path: String in ROUTES:
		for kind in ["só direita", "pula sempre", "pula na parede"]:
			var result: Dictionary = await _play(path, spam if kind == "pula sempre" else [], 0.0,
					kind == "pula na parede")
			_lesson("%s, %-14s -> foi até %3.0f%% da fase; %s" % [path.get_file(), kind,
					result.progress * 100.0, result.text],
					not result.ok and (result.progress <= 0.5 or result.width_tiles <= 40))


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


## bump: além da rota, pula (segurando) sempre que estiver no chão e travado numa parede.
func _play(path: String, route: Array, shift: float, bump: bool = false) -> Dictionary:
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
	var stuck: int = 0
	var press_left: int = 0  # ticks restantes segurando o pulo de um "segura"
	var furthest: float = 0.0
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
		furthest = maxf(furthest, player.global_position.x)
		if press_left > 0:
			press_left -= 1
			if press_left == 0:
				Input.action_release("jump")
		if bump and holding < 0 and player.is_on_floor() and absf(player.velocity.x) < 10.0:
			stuck += 1
			if stuck >= 3:
				stuck = 0
				Input.action_press("jump")
				holding = 9999
				airborne = false
		else:
			stuck = 0
		# Andar (ou ficar parado) no sentido atual.
		if stopped > 0:
			stopped -= 1
			if stopped == 0:
				Input.action_press("move_right" if direction > 0.0 else "move_left")
		# Próximo passo da rota, ao chegar no x dele (no sentido em que está andando).
		# (Pulos só no chão, como uma pessoa: apertar ainda no ar, vindo do pulo anterior, se perde.)
		var pressed_now: bool = false
		var reached: bool = step < route.size() and stopped == 0 \
				and (holding < 0 or route[step][1] is String) \
				and (player.global_position.x - (route[step][0] * TILE + shift)) * direction >= 0.0
		if reached and route[step].size() >= 2 and route[step][1] is String:
			var order: Array = route[step]
			var waits_ceiling: bool = order.size() >= 3 and order[2] is String and order[2] == "invertido"
			if order[1] == "vira" and waits_ceiling and not (player.gravity_sign < 0.0 and player.is_on_floor()):
				pass  # ainda não chegou no teto
			elif order[1] == "segura":
				Input.action_press("jump")
				press_left = order[2]
				step += 1
			elif order[1] == "solta":
				stopped = order[2]
				Input.action_release("move_right")
				Input.action_release("move_left")
				step += 1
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
		elif reached and player.is_on_floor() and holding < 0:
			pressed_now = true
			Input.action_press("jump")
			holding = route[step][1] if route[step][1] > 0 else 9999
			airborne = false
			if route[step].size() >= 4:
				stopped = route[step][3]
				Input.action_release("move_right")
				Input.action_release("move_left")
			step += 1
		if holding >= 0 and not pressed_now:
			holding -= 1
			if not player.is_on_floor():
				airborne = true
			if holding <= 0 or (airborne and player.is_on_floor()):
				Input.action_release("jump")
				holding = -1
	if not result.ok and result.text == "":
		result.text = "não chegou em %d s (parou em x = %.1f, y = %.1f)" % [MAX_SEC,
				player.global_position.x / TILE, player.global_position.y / TILE]
	result["progress"] = furthest / main.level.bounds().size.x
	result["width_tiles"] = main.level.bounds().size.x / TILE
	Input.action_release("move_right")
	Input.action_release("move_left")
	Input.action_release("jump")
	main.queue_free()
	await _frames(2)
	return result


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
