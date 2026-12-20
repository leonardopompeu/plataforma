extends Node2D
## O desenho do personagem, separado do corpo de colisão.
##
## Por que separado: o "squash and stretch" (achatar ao cair, esticar ao pular) muda a
## ESCALA deste nó. Se mudasse a escala do corpo, a colisão mudaria junto e o personagem
## entraria no chão. O desenho pode deformar; a caixa de colisão nunca.
##
## Este nó fica nos PÉS do personagem: achatar puxa a cabeça para baixo, e os pés ficam no chão.

const SIZE := Vector2(24, 40)  # igual à caixa de colisão
const COLOR_BODY := Color(0.98, 0.78, 0.35)
const COLOR_EYE := Color(0.1, 0.08, 0.12)

## Quanto estica ao pular e achata ao aterrissar.
@export var jump_stretch: Vector2 = Vector2(0.72, 1.3)
@export var land_squash: Vector2 = Vector2(1.35, 0.7)
## Velocidade de volta ao normal (maior = volta mais rápido).
@export var recover_speed: float = 14.0

@onready var _player: Player = get_parent()
var _squash: Vector2 = Vector2.ONE  # achatar/esticar, sem a virada
var _flip: float = 1.0  # 1 de pé, -1 de cabeça para baixo (vira girando, não de uma vez)


func _ready() -> void:
	_player.jumped.connect(func() -> void: _squash = jump_stretch)
	_player.bounced.connect(func(high: bool) -> void:
		_squash = jump_stretch * (Vector2(0.8, 1.3) if high else Vector2(0.9, 1.15)))
	_player.landed.connect(_on_landed)


func _on_landed(fall_speed: float) -> void:
	# Queda mais forte = achata mais (0 a 1: de uma queda à toa até a queda máxima).
	var strength: float = clampf(fall_speed / (_player.max_fall_tiles * Player.TILE), 0.2, 1.0)
	_squash = Vector2.ONE.lerp(land_squash, strength)


func _process(delta: float) -> void:
	_squash = _squash.lerp(Vector2.ONE, 1.0 - exp(-recover_speed * delta))
	# Gravidade invertida: os pés vão para cima. O desenho gira até lá em ~0,1 s.
	_flip = move_toward(_flip, _player.gravity_sign, delta * 12.0)
	position = Vector2(0.0, 20.0 * _flip)
	scale = Vector2(_squash.x, _squash.y * _flip)
	queue_redraw()


func _draw() -> void:
	var body := Rect2(Vector2(-SIZE.x / 2.0, -SIZE.y), SIZE)
	draw_rect(body, COLOR_BODY)
	# Olhos olham para onde anda; no ar, olham um pouco para cima ou para baixo.
	var look := Vector2(_player.facing * 4.0, clampf(_player.velocity.y / 200.0, -3.0, 3.0))
	for x: float in [-5.0, 5.0]:
		draw_rect(Rect2(Vector2(x - 2.0, -30.0) + look, Vector2(4, 7)), COLOR_EYE)
