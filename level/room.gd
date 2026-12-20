class_name Room
extends Node2D
## A sala de testes do marco 1: chão, paredes e alguns blocos para medir o pulo.
##
## Os blocos são DADOS: uma lista de retângulos em coordenadas de bloco (x, y, largura,
## altura). Cada retângulo vira UM corpo de colisão inteiro. Isso importa: blocos de
## 1×1 lado a lado criam "emendas" onde o personagem às vezes engancha ao correr.
## (No marco 3 isto vira um TileMap, que já junta as colisões.)

const TILE: float = Player.TILE
const COLOR_SOLID := Color(0.22, 0.24, 0.32)  # igual à cor de fundo da janela (project.godot)
const COLOR_AIR := Color(0.07, 0.07, 0.1)
const COLOR_EDGE := Color(0.36, 0.4, 0.52)
const COLOR_GRID := Color(1, 1, 1, 0.025)
const SIZE_TILES := Vector2i(40, 22)

## x, y, largura, altura (em blocos). y cresce para BAIXO; o chão fica em y = 20.
const SOLIDS: Array[Rect2i] = [
	Rect2i(0, 0, 40, 1),    # teto
	Rect2i(0, 0, 1, 22),    # parede esquerda
	Rect2i(39, 0, 1, 22),   # parede direita
	Rect2i(0, 20, 24, 2),   # chão, até o buraco
	Rect2i(24, 21, 4, 1),   # fundo do buraco (1 bloco de fundo: dá para sair pulando)
	Rect2i(28, 20, 12, 2),  # chão depois do buraco
	Rect2i(5, 19, 3, 1),    # degrau de 1 bloco
	Rect2i(9, 18, 3, 2),    # degrau de 2 blocos
	Rect2i(13, 17, 3, 3),   # degrau de 3 blocos (o máximo seguro: o pulo sobe 3,5)
	Rect2i(18, 14, 4, 1),   # plataforma no ar, 3 blocos acima do degrau de 3
	# Teto baixo sobre ela (pule perto da quina: correção de quina). É uma COLUNA presa ao teto,
	# não um bloco solto: um bloco solto parecia plataforma, e não dá para alcançar o topo dele
	# (5 blocos acima). Regra: tudo que parece chão, o jogador vai tentar alcançar.
	Rect2i(19, 1, 2, 9),
	Rect2i(29, 17, 3, 1),   # escada de plataformas à direita, 3 em 3 blocos
	Rect2i(34, 14, 3, 1),
	Rect2i(29, 11, 3, 1),
	Rect2i(34, 8, 3, 1),
]

## Onde o personagem começa (centro do corpo, que tem 40 px de altura: pés no chão).
const SPAWN := Vector2(3.5 * TILE, 20.0 * TILE - 20.0)


func _ready() -> void:
	for rect in SOLIDS:
		var body := StaticBody2D.new()
		body.collision_layer = 2  # camada "cenario"
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(rect.size) * TILE
		shape.shape = box
		shape.position = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE
		body.add_child(shape)
		add_child(body)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE_TILES) * TILE), COLOR_AIR)
	for x in SIZE_TILES.x:
		draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, SIZE_TILES.y * TILE), COLOR_GRID)
	for y in SIZE_TILES.y:
		draw_line(Vector2(0, y * TILE), Vector2(SIZE_TILES.x * TILE, y * TILE), COLOR_GRID)
	for rect in SOLIDS:
		var area := Rect2(Vector2(rect.position) * TILE, Vector2(rect.size) * TILE)
		draw_rect(area, COLOR_SOLID)
		draw_line(area.position, Vector2(area.end.x, area.position.y), COLOR_EDGE, 2.0)  # borda de cima
