class_name Goal
extends Area2D
## A saída da fase: uma porta de luz. Entrou, a fase acabou.
## Diferente de tudo na fase (dourada, pulsando) para ser lida como "o objetivo" sem texto.
## A posição deste nó é nos PÉS (o chão embaixo da porta).

signal reached

const COLOR_FRAME := Color(1.0, 0.82, 0.35)
const COLOR_LIGHT := Color(1.0, 0.93, 0.7)

var _time: float = 0.0
var _done: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(24, 60)
	shape.shape = box
	shape.position = Vector2(0, -30)
	add_child(shape)
	body_entered.connect(func(body: Node2D) -> void:
		if body is Player and not _done:
			_done = true
			reached.emit())


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var glow: float = 0.5 + 0.5 * sin(_time * 4.0)
	for i in 3:  # halo
		var grow: float = 6.0 + i * 6.0 + glow * 4.0
		draw_rect(Rect2(-20 - grow, -70 - grow, 40 + 2 * grow, 70 + grow),
				Color(COLOR_LIGHT, 0.06))
	draw_rect(Rect2(-20, -70, 40, 70), Color(COLOR_LIGHT, 0.55 + 0.35 * glow))
	draw_rect(Rect2(-20, -70, 40, 70), COLOR_FRAME, false, 4.0)
