class_name Main
extends Node2D
## Junta tudo: a fase, o personagem, a câmera, a morte e os checkpoints.

## Qual fase abrir. "static": sobrevive a recarregar a cena (F2 troca e recarrega).
static var level_path: String = "res://levels/fase_teste.txt"
const LEVELS: Array[String] = ["res://levels/fase_teste.txt", "res://levels/sala_testes.txt"]
const COLOR_DEATH := Color(0.98, 0.78, 0.35)

## Tempo "morto" antes de renascer. Curto: morrer num jogo de plataforma tem que ser barato.
@export var respawn_delay_sec: float = 0.45

var deaths: int = 0
var dead: bool = false
var _respawn_point: Vector2

@onready var level: Level = $Level
@onready var player: Player = $Player
@onready var camera: FollowCamera = $Camera


func _ready() -> void:
	level.load_file(level_path)
	_respawn_point = level.spawn
	player.reset_at(_respawn_point)
	camera.setup(player, level.bounds())
	level.checkpoint_reached.connect(_on_checkpoint_reached)
	player.jumped.connect(func() -> void:
		Dust.spawn(self, player.global_position + Vector2(0, 20), 6, 90.0))
	player.landed.connect(_on_landed)
	var overlay := DebugOverlay.new()
	overlay.player = player
	add_child(overlay)


func _physics_process(_delta: float) -> void:
	if dead:
		return
	var fell_out: bool = player.global_position.y > level.bounds().end.y + 64.0
	if fell_out or level.touches_hazard(player.hurtbox()):
		_die()


func _die() -> void:
	dead = true
	deaths += 1
	Dust.spawn(self, player.global_position, 16, 260.0, COLOR_DEATH, 0.5)
	camera.trauma = 0.6
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().create_timer(respawn_delay_sec).timeout
	player.reset_at(_respawn_point)
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	camera.snap()
	dead = false


func _on_checkpoint_reached(checkpoint: Checkpoint) -> void:
	_respawn_point = checkpoint.global_position - Vector2(0, 20)  # centro do corpo
	Dust.spawn(self, checkpoint.global_position + Vector2(0, -50), 10, 120.0, Checkpoint.COLOR_ON)


func _on_landed(fall_speed: float) -> void:
	# Queda mais forte = mais poeira.
	var strength: float = clampf(fall_speed / (player.max_fall_tiles * Player.TILE), 0.0, 1.0)
	if strength > 0.15:
		Dust.spawn(self, player.global_position + Vector2(0, 20), 4 + roundi(strength * 8),
				60.0 + strength * 140.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()  # recomeça a fase do zero (checkpoints apagados)
	elif event.is_action_pressed("switch_level"):
		level_path = LEVELS[(LEVELS.find(level_path) + 1) % LEVELS.size()]
		get_tree().reload_current_scene()
	elif event.is_action_pressed("quit"):
		get_tree().quit()
