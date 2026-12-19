class_name Main
extends Node2D
## Junta tudo do marco 1: a sala, o personagem, a poeira e a tela de números (F1).

@onready var player: Player = $Player
@onready var room: Room = $Room


func _ready() -> void:
	player.reset_at(Room.SPAWN)
	player.jumped.connect(func() -> void:
		Dust.spawn(self, player.global_position + Vector2(0, 20), 6, 90.0))
	player.landed.connect(_on_landed)
	var overlay := DebugOverlay.new()
	overlay.player = player
	add_child(overlay)


func _on_landed(fall_speed: float) -> void:
	# Queda mais forte = mais poeira.
	var strength: float = clampf(fall_speed / (player.max_fall_tiles * Player.TILE), 0.0, 1.0)
	if strength > 0.15:
		Dust.spawn(self, player.global_position + Vector2(0, 20), 4 + roundi(strength * 8),
				60.0 + strength * 140.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		player.reset_at(Room.SPAWN)
	elif event.is_action_pressed("quit"):
		get_tree().quit()
