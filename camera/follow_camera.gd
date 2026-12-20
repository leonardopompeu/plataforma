class_name FollowCamera
extends Camera2D
## Câmera de plataforma: segue de lado olhando À FRENTE, e na vertical fica quieta.
##
## Horizontal: mira um pouco à frente de onde você corre (look_ahead_tiles), para você ver
## o que vem. O "olhar à frente" vira devagar quando você muda de direção, senão a tela
## chicoteia a cada virada.
## Vertical: NÃO segue cada pulo (a tela subindo e descendo a cada pulo enjoa). Ela só
## ajusta a altura quando você pousa num chão novo; ou se você cai demais, ou sobe demais
## (aí precisa ver para onde está indo).
## Os limites (limit_*) vêm da fase: a câmera nunca mostra o que está fora dela.

@export var look_ahead_tiles: float = 3.0
## Rapidez do olhar à frente virar (maior = vira mais rápido).
@export var look_ahead_speed: float = 2.5
@export var follow_speed_x: float = 9.0
@export var follow_speed_y: float = 5.0
## O personagem fica um pouco abaixo do meio da tela: mostra mais o que está em cima.
@export var vertical_bias_tiles: float = 1.5
## Caiu mais que isto abaixo do último chão: a câmera passa a seguir a queda.
@export var fall_follow_tiles: float = 3.0
## Subiu mais que isto acima do último chão: a câmera acompanha a subida.
@export var rise_follow_tiles: float = 5.0

## Tremida (morte). 0 a 1; cai sozinha.
var trauma: float = 0.0

var _player: Player
var _look: float = 0.0
var _ground_y: float = 0.0


func setup(player: Player, bounds: Rect2) -> void:
	_player = player
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)
	snap()


## Pula direto para o alvo (começo da fase, renascer), sem deslizar.
func snap() -> void:
	_look = _player.facing * look_ahead_tiles * Player.TILE
	_ground_y = _player.global_position.y
	global_position = _target()
	reset_physics_interpolation()  # não "desliza" do lugar antigo até o novo


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var tile: float = Player.TILE
	if absf(_player.velocity.x) > 1.0:
		_look = lerpf(_look, _player.facing * look_ahead_tiles * tile, 1.0 - exp(-look_ahead_speed * delta))
	# Com a gravidade invertida, "cair" é subir na tela: tudo vezes o sinal.
	var sign_y: float = _player.gravity_sign
	var y: float = _player.global_position.y
	var below: float = (y - _ground_y) * sign_y  # quanto "caiu" abaixo do último chão
	if _player.is_on_floor():
		_ground_y = y
	elif below > fall_follow_tiles * tile:
		_ground_y = y - fall_follow_tiles * tile * sign_y
	elif below < -rise_follow_tiles * tile:
		_ground_y = y + rise_follow_tiles * tile * sign_y
	var target: Vector2 = _target()
	global_position.x = lerpf(global_position.x, target.x, 1.0 - exp(-follow_speed_x * delta))
	global_position.y = lerpf(global_position.y, target.y, 1.0 - exp(-follow_speed_y * delta))


func _process(delta: float) -> void:
	trauma = maxf(trauma - 1.5 * delta, 0.0)
	var amount: float = trauma * trauma * 10.0
	offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))


func _target() -> Vector2:
	return Vector2(_player.global_position.x + _look,
			_ground_y - vertical_bias_tiles * Player.TILE * _player.gravity_sign)
