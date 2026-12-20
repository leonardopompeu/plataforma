class_name CrumbleBlock
extends StaticBody2D
## Bloco que desmorona: pisou, ele treme, e depois de shake_sec cai. Volta depois de gone_sec.
##
## Cada bloco é independente (uma ponte de 8 blocos não cai inteira de uma vez): quem
## continua correndo atravessa, quem para cai. É isso que a fase 3 ensina.
## A posição deste nó é o CANTO de cima à esquerda da casa.

const TILE: float = Player.TILE
const COLOR := Color(0.66, 0.52, 0.36)
const COLOR_DARK := Color(0.45, 0.34, 0.24)
const COLOR_TOP := Color(0.85, 0.7, 0.5)

enum State { SOLID, SHAKING, GONE }

## Tempo tremendo antes de cair (o aviso). Curto o bastante para não dar para ficar parado.
@export var shake_sec: float = 0.5
## Tempo sumido antes de voltar.
@export var gone_sec: float = 2.0

var state: State = State.SOLID
var _timer: float = 0.0
var _player: Player
var _shape: CollisionShape2D
var _pop: float = 1.0  # 0 a 1: "cresce" ao voltar


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(TILE, TILE)
	_shape.shape = box
	_shape.position = Vector2(TILE, TILE) / 2.0
	add_child(_shape)
	_player = get_tree().get_first_node_in_group("player")


## Volta a ficar inteiro na hora (o jogador morreu e renasceu).
func restore() -> void:
	state = State.SOLID
	_shape.set_deferred("disabled", false)
	_pop = 1.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	match state:
		State.SOLID:
			if _stood_on():
				state = State.SHAKING
				_timer = shake_sec
				Sfx.play("crumble")  # o som dura o tremor e termina no "crunch" da queda
		State.SHAKING:
			_timer -= delta
			if _timer <= 0.0:
				state = State.GONE
				_timer = gone_sec
				_shape.set_deferred("disabled", true)
				Dust.spawn(get_parent(), position + Vector2(TILE / 2.0, TILE / 2.0), 8, 70.0, COLOR, 0.4)
		State.GONE:
			_timer -= delta
			# Só volta se o jogador não estiver no lugar (senão o prenderia dentro do bloco).
			if _timer <= 0.0 and not _player_inside():
				state = State.SOLID
				_shape.set_deferred("disabled", false)
				_pop = 0.0
				Sfx.play("crumble_back", -4.0)
	_pop = minf(_pop + delta * 6.0, 1.0)
	queue_redraw()


## O jogador está DE PÉ em cima deste bloco? (Encostar de lado não conta.)
func _stood_on() -> bool:
	if _player == null or not _player.is_on_floor():
		return false
	for i in _player.get_slide_collision_count():
		var hit: KinematicCollision2D = _player.get_slide_collision(i)
		# "De pé" = a normal aponta para cima DOS PÉS (vale com a gravidade invertida também).
		if hit.get_collider() == self and hit.get_normal().dot(_player.up_direction) > 0.5:
			return true
	return false


func _player_inside() -> bool:
	if _player == null:
		return false
	return _player.hurtbox().grow(3.0).intersects(Rect2(position, Vector2(TILE, TILE)))


func _draw() -> void:
	if state == State.GONE:
		return
	var shake := Vector2.ZERO
	if state == State.SHAKING:
		var strength: float = 1.0 - _timer / shake_sec
		shake = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (1.0 + 2.0 * strength)
	var size: float = TILE * _pop
	var corner := Vector2(TILE - size, TILE - size) / 2.0 + shake
	draw_rect(Rect2(corner, Vector2(size, size)), COLOR)
	draw_rect(Rect2(corner, Vector2(size, 4.0 * _pop)), COLOR_TOP)
	# Rachaduras: é o que diz "isto não é pedra firme" sem nenhuma palavra.
	var s: float = _pop
	draw_polyline(PackedVector2Array([corner + Vector2(6, 8) * s, corner + Vector2(13, 16) * s,
			corner + Vector2(10, 25) * s]), COLOR_DARK, 2.0)
	draw_polyline(PackedVector2Array([corner + Vector2(24, 6) * s, corner + Vector2(20, 14) * s,
			corner + Vector2(26, 22) * s]), COLOR_DARK, 2.0)
