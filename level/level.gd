class_name Level
extends Node2D
## Uma fase: lê um arquivo de texto e monta o TileMap, o começo e os checkpoints.
##
## Formato (um caractere = um bloco de 32 px; y cresce para baixo):
##   #  bloco sólido          ^  espinho (fica em cima do chão; encostou, morreu)
##   v  espinho de teto       M  mola (pisou, voa)
##   D  bloco que desmorona   G  saída da fase
##   S  começo                C  checkpoint (bandeira)
##   espaço  ar
## Por que texto: dá para ler a fase inteira de uma vez, mudar num editor qualquer, ver as
## mudanças no git, e o robô de teste consegue conferir os pulos.
##
## Colisão: vem do TileSet (level/tiles.tres). Os blocos têm um quadrado de colisão; o
## espinho não tem (não é chão), tem o dado "perigo" que touches_hazard() lê.

signal checkpoint_reached(checkpoint: Checkpoint)
signal goal_reached

const TILE: float = Player.TILE
const SOURCE: int = 0
const ATLAS_INNER := Vector2i(0, 0)
const ATLAS_TOP := Vector2i(1, 0)
const ATLAS_SPIKE := Vector2i(2, 0)
const ATLAS_SPIKE_DOWN := Vector2i(3, 0)
const ATLAS_SPRING := Vector2i(4, 0)
## A parte que machuca do espinho: os 14 px de baixo da casa, 4 px para dentro de cada lado.
## Menor que o desenho DE PROPÓSITO: raspar a pontinha não mata (parece justo).
const SPIKE_HEIGHT: float = 14.0
const SPIKE_INSET: float = 4.0
const COLOR_AIR := Color(0.07, 0.07, 0.1)
const COLOR_GRID := Color(1, 1, 1, 0.025)

## Altura do salto da mola, em blocos (o pulo normal sobe 3,5).
@export var spring_height_tiles: float = 7.0

## Centro do corpo do personagem no começo (pés no fundo da casa do S).
var spawn: Vector2
var size_tiles: Vector2i
var checkpoints: Array[Checkpoint] = []
var crumbles: Array[CrumbleBlock] = []
var goal: Goal
var tiles: TileMapLayer


func load_file(path: String) -> void:
	var rows: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	while not rows.is_empty() and rows[-1].strip_edges() == "":
		rows.remove_at(rows.size() - 1)
	size_tiles = Vector2i(0, rows.size())
	for row in rows:
		size_tiles.x = maxi(size_tiles.x, row.length())

	tiles = TileMapLayer.new()
	tiles.tile_set = load("res://level/tiles.tres")
	add_child(tiles)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var cell := Vector2i(x, y)
			match row[x]:
				"#":
					# "Autotile" feito à mão: bloco com ar em cima ganha a faixa clara de chão.
					var above_solid: bool = y > 0 and x < rows[y - 1].length() and rows[y - 1][x] == "#"
					tiles.set_cell(cell, SOURCE, ATLAS_INNER if above_solid or y == 0 else ATLAS_TOP)
				"^":
					tiles.set_cell(cell, SOURCE, ATLAS_SPIKE)
				"v":
					tiles.set_cell(cell, SOURCE, ATLAS_SPIKE_DOWN)
				"M":
					tiles.set_cell(cell, SOURCE, ATLAS_SPRING)
				"D":
					var crumble := CrumbleBlock.new()
					crumble.position = Vector2(cell) * TILE
					add_child(crumble)
					crumbles.append(crumble)
				"G":
					goal = Goal.new()
					goal.position = Vector2((cell.x + 0.5) * TILE, (cell.y + 1) * TILE)
					goal.reached.connect(goal_reached.emit)
					add_child(goal)
				"S":
					spawn = _feet_of(cell)
				"C":
					_add_checkpoint(cell)
	queue_redraw()


## A fase inteira em pixels (a câmera não mostra nada fora disto).
func bounds() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size_tiles) * TILE)


## O retângulo encosta na parte que machuca de algum espinho?
func touches_hazard(rect: Rect2) -> bool:
	var first: Vector2i = tiles.local_to_map(rect.position)
	var last: Vector2i = tiles.local_to_map(rect.end)
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var data: TileData = tiles.get_cell_tile_data(Vector2i(x, y))
			if data == null or not data.get_custom_data("perigo"):
				continue
			# Espinho de chão machuca embaixo da casa; espinho de teto, em cima.
			var top: float = y * TILE
			if tiles.get_cell_atlas_coords(Vector2i(x, y)) == ATLAS_SPIKE:
				top = (y + 1) * TILE - SPIKE_HEIGHT
			var danger := Rect2(Vector2(x * TILE + SPIKE_INSET, top),
					Vector2(TILE - 2.0 * SPIKE_INSET, SPIKE_HEIGHT))
			if danger.intersects(rect):
				return true
	return false


## Os pés (retângulo do corpo) estão em cima de uma mola?
func spring_under(body: Rect2) -> bool:
	var y: int = floori((body.end.y + 2.0) / TILE)
	for x in range(floori((body.position.x + 2.0) / TILE), floori((body.end.x - 2.0) / TILE) + 1):
		if tiles.get_cell_atlas_coords(Vector2i(x, y)) == ATLAS_SPRING:
			return true
	return false


## Tudo que desmoronou volta (o jogador renasceu: a fase volta como estava).
func restore_crumbles() -> void:
	for crumble in crumbles:
		crumble.restore()


func _add_checkpoint(cell: Vector2i) -> void:
	var checkpoint := Checkpoint.new()
	checkpoint.position = Vector2((cell.x + 0.5) * TILE, (cell.y + 1) * TILE)  # nos pés
	checkpoint.reached.connect(func() -> void: checkpoint_reached.emit(checkpoint))
	add_child(checkpoint)
	checkpoints.append(checkpoint)


## Centro do corpo (40 px de altura) de quem está de pé no fundo desta casa.
func _feet_of(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * TILE, (cell.y + 1) * TILE - 20.0)


func _draw() -> void:
	draw_rect(bounds(), COLOR_AIR)
	for x in size_tiles.x:
		draw_line(Vector2(x * TILE, 0), Vector2(x * TILE, size_tiles.y * TILE), COLOR_GRID)
	for y in size_tiles.y:
		draw_line(Vector2(0, y * TILE), Vector2(size_tiles.x * TILE, y * TILE), COLOR_GRID)
