class_name Checkpoint
extends Area2D
## Bandeira: passou por ela, ela sobe e acende, e a partir daí você renasce aqui.
## A posição deste nó é nos PÉS (o chão embaixo da bandeira).
##
## É uma Area2D: não bloqueia nada, só avisa quando um corpo entra (sinal body_entered).

signal reached

const COLOR_POLE := Color(0.55, 0.58, 0.7)
const COLOR_OFF := Color(0.4, 0.42, 0.5)
const COLOR_ON := Color(0.45, 0.95, 0.6)
const POLE_HEIGHT: float = 56.0

var active: bool = false
var _flag_height: float = 0.25  # 0 = embaixo, 1 = no topo do mastro


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1  # só o jogador (camada 1)
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(28, 64)
	shape.shape = box
	shape.position = Vector2(0, -32)
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if active or not body is Player:
		return
	active = true
	create_tween().tween_property(self, "_flag_height", 1.0, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reached.emit()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-14, -POLE_HEIGHT, 3, POLE_HEIGHT), COLOR_POLE)
	var top: float = -POLE_HEIGHT + (1.0 - _flag_height) * (POLE_HEIGHT - 16.0)
	var color: Color = COLOR_ON if active else COLOR_OFF
	draw_colored_polygon(PackedVector2Array([Vector2(-11, top), Vector2(10, top + 7),
			Vector2(-11, top + 14)]), color)
