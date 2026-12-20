class_name GravityField
extends Node2D
## O desenho das zonas roxas (gravidade invertida). Quem decide a gravidade é a Main,
## perguntando à fase se o centro do personagem está numa casa de zona (Level.in_field).
##
## Sem texto, a zona tem que DIZER "aqui se cai para cima": cor própria e setinhas
## subindo devagar, sempre, mesmo sem ninguém dentro.

const TILE: float = Player.TILE
const COLOR := Color(0.62, 0.4, 1.0)

var cells: Array[Vector2i] = []
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for cell in cells:
		draw_rect(Rect2(Vector2(cell) * TILE, Vector2(TILE, TILE)), Color(COLOR, 0.13))
	# Setinhas subindo: uma a cada 2 casas, passando de casa em casa.
	for cell in cells:
		if (cell.x + cell.y) % 2 != 0:
			continue
		var t: float = fmod(_time * 0.9 + cell.x * 0.37, 1.0)
		var center := Vector2((cell.x + 0.5) * TILE, (cell.y + 1.0 - t) * TILE)
		var alpha: float = 0.45 * sin(t * PI)
		draw_polyline(PackedVector2Array([center + Vector2(-5, 3), center + Vector2(0, -2),
				center + Vector2(5, 3)]), Color(COLOR, alpha), 2.0)
