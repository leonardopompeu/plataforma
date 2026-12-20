class_name Dust
extends Node2D
## Poeirinha nos pés: ao pular e ao aterrissar. Bolinhas que saem para os lados,
## sobem um pouco, encolhem e somem. Apaga a si mesma quando acaba.

const COLOR := Color(0.85, 0.85, 0.95, 0.8)

var _puffs: Array[Dictionary] = []
var _age: float = 0.0
var _life: float = 0.3
var _color: Color = COLOR


## count bolinhas, spread = velocidade lateral máxima (px/s).
static func spawn(parent: Node, at: Vector2, count: int, spread: float,
		color: Color = COLOR, life: float = 0.3) -> void:
	var dust := Dust.new()
	dust.position = at
	dust._color = color
	dust._life = life
	for i in count:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		dust._puffs.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(side * randf_range(0.3, 1.0) * spread, randf_range(-60.0, -10.0)),
			"size": randf_range(2.5, 4.5),
		})
	parent.add_child(dust)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	for puff in _puffs:
		puff.pos += puff.vel * delta
		puff.vel *= 1.0 - 8.0 * delta  # freia rápido
	queue_redraw()


func _draw() -> void:
	var left: float = 1.0 - _age / _life
	for puff in _puffs:
		draw_circle(puff.pos, puff.size * left, Color(_color, _color.a * left))
