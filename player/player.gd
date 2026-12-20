class_name Player
extends CharacterBody2D
## O personagem: correr e pular. É o "brinquedo" do jogo 03.
##
## Os números são pensados em BLOCOS (1 bloco = TILE px) e SEGUNDOS, não em pixels:
## "pula 3,5 blocos e chega no topo em 0,35 s" é algo que dá para sentir e comparar.
## A gravidade e a velocidade do pulo saem dessas duas escolhas (veja _recalc).
##
## Tudo roda em _physics_process, que acontece 60 vezes por segundo, sempre.
## As janelas de ajuda (coyote e buffer) contam TICKS inteiros, não segundos que vão
## diminuindo: assim a mesma configuração dá exatamente a mesma sensação em qualquer PC.

signal jumped
signal landed(fall_speed: float)  # velocidade da queda no impacto (px/s)
signal bounced(high: bool)
signal bonked

const TILE: float = 32.0
const NEVER: int = -1_000_000  # "faz muito tempo": nenhuma janela de ajuda está aberta

@export_group("Pulo")
## Altura do pulo completo (segurando o botão), em blocos.
@export var jump_height_tiles: float = 3.5
## Tempo do chão até o topo do pulo completo. Menor = pulo mais "seco"; maior = mais flutuante.
@export var apex_time_sec: float = 0.35
## A queda é mais pesada que a subida: gravidade da queda = subida × isto.
@export var fall_gravity_mult: float = 1.8
## Soltar o botão subindo multiplica a velocidade por isto (pulo curto). 1 = sem pulo curto.
@export var jump_cut: float = 0.5
## Velocidade máxima de queda, em blocos/s (tem que ser < meio bloco por tick, ou atravessa o chão).
@export var max_fall_tiles: float = 20.0

@export_group("Ajudas")
## Coyote time: ainda dá para pular este tempo depois de sair da borda.
@export var coyote_sec: float = 0.1
## Buffer: apertar pular até este tempo ANTES de tocar o chão ainda vale.
@export var buffer_sec: float = 0.12
## Bateu a cabeça só na quina de um bloco? Escorrega até isto para o lado e continua subindo.
@export var corner_correction_px: int = 8

@export_group("Corrida")
## Velocidade máxima correndo, em blocos/s.
@export var run_speed_tiles: float = 9.0
## Tempo para sair do zero e chegar na velocidade máxima.
@export var accel_time_sec: float = 0.07
## Tempo para parar (soltou a direção).
@export var decel_time_sec: float = 0.05
## No ar, a aceleração vale isto × a do chão (1 = controle total no ar).
@export var air_control: float = 0.65
## Saindo de um portal mais rápido que a corrida: quanto o ar freia (blocos/s, por segundo).
@export var air_drag_tiles: float = 12.0

## 1 = gravidade normal (para baixo); -1 = invertida (para cima). Quem muda é a Main,
## pela zona roxa da fase.
var gravity_sign: float = 1.0

## Contador de ticks de física deste jogador (os testes leem).
var tick: int = 0
## Altura e tempo do último pulo, medidos (para a tela de números, F1).
var last_jump_height_tiles: float = 0.0
var last_jump_apex_sec: float = 0.0
## Para onde o personagem olha (1 direita, -1 esquerda). O desenho usa.
var facing: float = 1.0

var _rise_gravity: float
var _fall_gravity: float
var _jump_velocity: float
var _max_fall: float
var _run_speed: float
var _last_ground_tick: int = NEVER
var _last_press_tick: int = NEVER
var _was_on_floor: bool = true
var _jump_start_y: float = 0.0
var _jump_start_tick: int = NEVER
var _jump_top_y: float = 0.0
var _bouncing: bool = false  # subindo por causa de uma mola: soltar o botão não corta
var _bounce_tick: int = NEVER  # quando foi o último pulo NORMAL de mola (pode virar alto)
var _bounce_boost: float = 0.0  # quanto de velocidade falta para virar o pulo alto


func _ready() -> void:
	_recalc()


## Converte as escolhas de sensação (altura, tempo) em física. É o "pulo de dois números":
##   gravidade = 2·altura / tempo²      velocidade do pulo = 2·altura / tempo
## Chamada todo tick: se você mudar um @export com o jogo rodando (inspetor remoto),
## vale na hora.
func _recalc() -> void:
	var height_px: float = jump_height_tiles * TILE
	_rise_gravity = 2.0 * height_px / (apex_time_sec * apex_time_sec)
	_fall_gravity = _rise_gravity * fall_gravity_mult
	_jump_velocity = -2.0 * height_px / apex_time_sec  # negativo = para cima (y cresce para baixo)
	_max_fall = max_fall_tiles * TILE
	_run_speed = run_speed_tiles * TILE


## Volta para um lugar, parado, sem nenhuma janela de ajuda aberta.
func reset_at(where: Vector2) -> void:
	global_position = where
	velocity = Vector2.ZERO
	gravity_sign = 1.0
	_last_ground_tick = NEVER
	_last_press_tick = NEVER
	_jump_start_tick = NEVER
	reset_physics_interpolation()  # teletransporte: não desenha o caminho entre os dois lugares


## Mola: joga para cima até height_tiles de altura (mesma conta do pulo: v = raiz(2·g·h)).
## Segurando o pulo ao pisar (ou tendo apertado há pouco, a mesma janela do buffer), vai até
## high_tiles: a mola deixa de ser automática e vira uma decisão.
## Fecha as janelas de pulo, senão um pulo "guardado" no buffer trocaria a mola por um pulo menor.
func bounce(height_tiles: float, high_tiles: float = -1.0) -> void:
	var high: bool = high_tiles > 0.0 and (Input.is_action_pressed("jump")
			or tick - _last_press_tick <= buffer_ticks())
	var speed: float = sqrt(2.0 * _rise_gravity * height_tiles * TILE)
	var high_speed: float = sqrt(2.0 * _rise_gravity * high_tiles * TILE) if high_tiles > 0.0 else speed
	if high:
		speed = high_speed
		_bounce_tick = NEVER
	else:
		# Apertou logo DEPOIS de pisar (correndo para a mola, apertar antes daria um pulo comum)?
		# Ainda vale por coyote_ticks: a mola "empurra" a diferença.
		_bounce_tick = tick
		_bounce_boost = high_speed - speed
	velocity.y = -speed * gravity_sign
	_last_ground_tick = NEVER
	_last_press_tick = NEVER
	_bouncing = true
	_jump_start_y = global_position.y
	_jump_top_y = global_position.y
	_jump_start_tick = tick
	bounced.emit(high)


## A caixa que morre ao encostar num espinho: 3 px MENOR que o corpo de cada lado.
## Raspar de leve não mata; o jogador sente que "foi por pouco", não que "foi injusto".
func hurtbox() -> Rect2:
	return Rect2(global_position - Vector2(12, 20), Vector2(24, 40)).grow(-3.0)


func coyote_ticks() -> int:
	return roundi(coyote_sec * Engine.physics_ticks_per_second)


func buffer_ticks() -> int:
	return roundi(buffer_sec * Engine.physics_ticks_per_second)


func _physics_process(delta: float) -> void:
	_recalc()
	tick += 1
	# Gravidade invertida (fase 5): tudo abaixo é escrito em "para cima em relação aos pés".
	# vy é a velocidade vertical LOCAL: negativa = subindo (se afastando do chão), seja o chão
	# o de verdade ou o teto. Com a gravidade normal, vy é igual a velocity.y.
	up_direction = Vector2(0.0, -gravity_sign)
	var vy: float = velocity.y * gravity_sign

	# 1. Anota QUANDO aconteceu: o último tick no chão e o último aperto do pulo.
	#    (Só conta "no chão" se não está subindo: no tick do pulo ainda pode estar encostado.)
	if is_on_floor() and vy >= 0.0:
		_last_ground_tick = tick
	if Input.is_action_just_pressed("jump"):
		_last_press_tick = tick

	# 2. Pula se as duas janelas estão abertas: apertou há pouco (buffer) E esteve no chão
	#    há pouco (coyote). Gasta as duas, para não pular duas vezes com um aperto.
	var held: bool = Input.is_action_pressed("jump")
	if _bouncing and tick - _bounce_tick <= coyote_ticks() and tick - _last_press_tick <= 0:
		vy -= _bounce_boost  # o pulo normal da mola vira o alto
		_bounce_tick = NEVER
		_last_press_tick = NEVER
		bounced.emit(true)
	elif tick - _last_press_tick <= buffer_ticks() and tick - _last_ground_tick <= coyote_ticks():
		vy = _jump_velocity
		_last_press_tick = NEVER
		_last_ground_tick = NEVER
		if not held:
			vy *= jump_cut  # apertou e soltou antes de tocar o chão: pulo curto
		_jump_start_y = global_position.y
		_jump_top_y = global_position.y
		_jump_start_tick = tick
		jumped.emit()
	elif Input.is_action_just_released("jump") and vy < 0.0 and not _bouncing:
		vy *= jump_cut  # soltou subindo: corta o pulo

	# 3. Andar. Acelera rápido, para mais rápido ainda, e no ar tem menos controle.
	var direction: float = Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		facing = signf(direction)
	var time: float = accel_time_sec if direction != 0.0 else decel_time_sec
	var rate: float = _run_speed / maxf(time, 0.001)
	if not is_on_floor():
		rate *= air_control
	var flying: bool = not is_on_floor() and absf(velocity.x) > _run_speed \
			and signf(direction) != -signf(velocity.x)
	if flying:
		# Mais rápido que a corrida, no ar (saiu de um portal): só o "ar" freia, devagar.
		# Sem isto, o controle normal mataria o embalo do portal em 0,05 s.
		velocity.x = move_toward(velocity.x, signf(velocity.x) * _run_speed, air_drag_tiles * TILE * delta)
	else:
		velocity.x = move_toward(velocity.x, direction * _run_speed, rate * delta)

	# 4. Gravidade em dois meios-passos (metade antes de mover, metade depois). Assim a
	#    altura do pulo bate EXATAMENTE com jump_height_tiles; do jeito comum
	#    (tudo antes de mover) o pulo fica ~5% mais baixo do que o planejado.
	var gravity: float = _fall_gravity if vy > 0.0 else _rise_gravity
	vy = minf(vy + gravity * delta * 0.5, _max_fall)
	if vy >= 0.0:
		_bouncing = false
	velocity.y = vy * gravity_sign
	if vy < 0.0:
		_correct_corner(delta)
	var fall_speed: float = vy
	move_and_slide()
	vy = velocity.y * gravity_sign
	if is_on_ceiling() and vy < 0.0:
		vy = 0.0  # bateu a cabeça: acaba a subida
		bonked.emit()
	vy = minf(vy + gravity * delta * 0.5, _max_fall)
	velocity.y = vy * gravity_sign

	_track_jump()
	var on_floor: bool = is_on_floor()
	if on_floor and not _was_on_floor:
		landed.emit(fall_speed)
	_was_on_floor = on_floor


## Os pés (meio da sola), qualquer que seja a gravidade.
func feet() -> Vector2:
	return global_position + Vector2(0.0, 20.0 * gravity_sign)


## Subindo e a cabeça vai pegar só a QUINA de um bloco? Empurra uns pixels para o lado,
## para o espaço livre, e deixa continuar subindo. Testa o menor empurrão primeiro.
## Embaixo de um teto de verdade (mais largo que corner_correction_px) nada muda.
func _correct_corner(delta: float) -> void:
	var motion := Vector2(0.0, velocity.y * delta)
	if not test_move(global_transform, motion):
		return  # nada acima
	for offset in range(1, corner_correction_px + 1):
		for side: float in [-1.0, 1.0]:
			var shift := Vector2(side * offset, 0.0)
			if not test_move(global_transform, shift) \
					and not test_move(global_transform.translated(shift), motion):
				global_position += shift
				return


## Mede o pulo de verdade (para F1): até onde subiu e quanto tempo levou.
func _track_jump() -> void:
	if _jump_start_tick == NEVER:
		return
	if (global_position.y - _jump_top_y) * gravity_sign < 0.0:
		_jump_top_y = global_position.y
		# +1: o personagem já se move no próprio tick do pulo.
		last_jump_apex_sec = (tick - _jump_start_tick + 1) / float(Engine.physics_ticks_per_second)
	last_jump_height_tiles = (_jump_start_y - _jump_top_y) * gravity_sign / TILE
	if velocity.y * gravity_sign >= 0.0 and is_on_floor():
		_jump_start_tick = NEVER
