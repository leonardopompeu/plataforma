class_name Level
extends Node2D
## Uma fase: lê um arquivo de texto e monta o TileMap, o começo e os checkpoints.
##
## Formato (um caractere = um bloco de 32 px; y cresce para baixo):
##   #  bloco sólido          ^  espinho (fica em cima do chão; encostou, morreu)
##   v  espinho de teto       M  mola (pisou, voa)
##   D  bloco que desmorona   G  saída da fase
##   1-4  portal (buraco numa parede/chão/teto; o mesmo número aparece em 2 lugares = um par)
##   ~  zona roxa: gravidade invertida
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
## Segurando o pulo ao pisar na mola.
@export var spring_high_tiles: float = 11.0

## Centro do corpo do personagem no começo (pés no fundo da casa do S).
var spawn: Vector2
var size_tiles: Vector2i
var checkpoints: Array[Checkpoint] = []
var crumbles: Array[CrumbleBlock] = []
var goal: Goal
var portals: Array[Portal] = []
var tiles: TileMapLayer
var _field: Dictionary = {}  # Vector2i -> true: casas de gravidade invertida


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
				"~":
					_field[cell] = true
	_build_portals(rows)
	if not _field.is_empty():
		var field := GravityField.new()
		for cell: Vector2i in _field:
			field.cells.append(cell)
		# Espinho no meio de uma zona: pinta a casa dele de roxo também (só o desenho),
		# senão fica um quadrado escuro atrás do espinho.
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] in ["^", "v"] and (_field.has(Vector2i(x - 1, y)) or _field.has(Vector2i(x + 1, y))):
					field.cells.append(Vector2i(x, y))
		add_child(field)
	queue_redraw()


## A gravidade está invertida neste ponto?
func in_field(point: Vector2) -> bool:
	return _field.has(Vector2i(floori(point.x / TILE), floori(point.y / TILE)))


## Junta as casas de cada número em portais (casas vizinhas = um portal de 2 blocos) e
## liga os dois portais de mesmo número. Para onde aponta: o lado aberto (sem bloco).
func _build_portals(rows: PackedStringArray) -> void:
	var by_digit: Dictionary = {}  # "1" -> [portais]
	var seen: Dictionary = {}
	for y in rows.size():
		for x in rows[y].length():
			var ch: String = rows[y][x]
			if not ch.is_valid_int() or seen.has(Vector2i(x, y)):
				continue
			# A casa e a vizinha (à direita ou embaixo) com o mesmo número formam um portal.
			var cells: Array[Vector2i] = [Vector2i(x, y)]
			for next in [Vector2i(x + 1, y), Vector2i(x, y + 1)]:
				if _char_at(rows, next) == ch:
					cells.append(next)
					break
			for c in cells:
				seen[c] = true
			var portal := Portal.new()
			portal.pair_id = int(ch) - 1
			portal.rect = Rect2(Vector2(cells[0]) * TILE, (Vector2(cells[-1] - cells[0]) + Vector2.ONE) * TILE)
			for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if _is_open(_char_at(rows, cells[0] + dir)):
					portal.facing = Vector2(dir)
					break
			add_child(portal)
			portals.append(portal)
			if not by_digit.has(ch):
				by_digit[ch] = []
			by_digit[ch].append(portal)
	for ch: String in by_digit:
		var pair: Array = by_digit[ch]
		if pair.size() != 2:
			push_error("Portal %s: tem que aparecer em exatamente 2 lugares (achei %d)" % [ch, pair.size()])
			continue
		pair[0].other = pair[1]
		pair[1].other = pair[0]


func _char_at(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return " "
	return rows[cell.y][cell.x]


## Dá para estar nesta casa? (ar, zona roxa, bandeira, começo, saída)
func _is_open(ch: String) -> bool:
	return ch in [" ", "~", "S", "C", "G"]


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
