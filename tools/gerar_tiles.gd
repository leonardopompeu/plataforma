extends SceneTree
## Gera a arte dos blocos (art/tiles.png) e o TileSet (level/tiles.tres), sem arte externa.
##
## Rodar duas vezes, com um import no meio (o Godot só carrega o PNG depois de importar):
##   godot --headless --path . --script res://tools/gerar_tiles.gd   (gera o PNG)
##   godot --headless --path . --import
##   godot --headless --path . --script res://tools/gerar_tiles.gd   (gera o TileSet)
##
## Peças do atlas (coluna, linha):
##   (0,0) bloco de dentro   (1,0) bloco com a superfície de cima   (2,0) espinho
##   (3,0) espinho de teto (aponta para baixo)   (4,0) mola
## O espinho NÃO tem colisão (não é chão): tem o dado "perigo" = true, que o jogo lê.
## A mola é sólida (dá para pisar) e tem o dado "mola" = true.
## Para refazer a arte: apague art/tiles.png e rode de novo (as duas vezes).

const TILE: int = 32
const PNG_PATH: String = "res://art/tiles.png"
const TILESET_PATH: String = "res://level/tiles.tres"

const COLOR_STONE := Color(0.22, 0.24, 0.32)
const COLOR_STONE_DARK := Color(0.18, 0.2, 0.27)
const COLOR_TOP := Color(0.42, 0.47, 0.62)
const COLOR_SPIKE := Color(0.95, 0.36, 0.42)
const COLOR_SPIKE_TIP := Color(1.0, 0.8, 0.8)
const COLOR_SPRING := Color(1.0, 0.72, 0.2)
const COLOR_SPRING_COIL := Color(0.75, 0.75, 0.82)


func _initialize() -> void:
	if not ResourceLoader.exists(PNG_PATH):
		_make_png()
		print("PNG gerado. Agora: godot --headless --path . --import, e rode este script de novo.")
	else:
		_make_tileset()
	quit()


func _make_png() -> void:
	var image := Image.create(TILE * 5, TILE, false, Image.FORMAT_RGBA8)
	# (0,0) e (1,0): pedra com "tijolinhos" discretos.
	for x0 in [0, TILE]:
		image.fill_rect(Rect2i(x0, 0, TILE, TILE), COLOR_STONE)
		for y in [8, 24]:
			image.fill_rect(Rect2i(x0, y, TILE, 1), COLOR_STONE_DARK)
		image.fill_rect(Rect2i(x0 + 10, 9, 1, 15), COLOR_STONE_DARK)
		image.fill_rect(Rect2i(x0 + 24, 25, 1, 7), COLOR_STONE_DARK)
		image.fill_rect(Rect2i(x0 + 4, 0, 1, 8), COLOR_STONE_DARK)
	# (1,0): faixa clara em cima = "aqui é chão, dá para pisar".
	image.fill_rect(Rect2i(TILE, 0, TILE, 4), COLOR_TOP)
	# (2,0): dois espinhos de 14 px de altura, encostados no fundo da casa.
	for spike in 2:
		var left: int = TILE * 2 + spike * 16
		for y in range(TILE - 14, TILE):
			var half: float = (y - (TILE - 14)) / 14.0 * 8.0  # largura cresce para baixo
			for x in range(left, left + 16):
				if absf(x + 0.5 - (left + 8)) <= half:
					image.set_pixel(x, y, COLOR_SPIKE_TIP if y < TILE - 10 else COLOR_SPIKE)
	# (3,0): o mesmo espinho, de cabeça para baixo (preso no teto).
	for y in TILE:
		for x in TILE:
			image.set_pixel(TILE * 3 + x, y, image.get_pixel(TILE * 2 + x, TILE - 1 - y))
	# (4,0): mola. Base escura, mola em zigue-zague e uma tampa amarela em cima.
	var base := TILE * 4
	image.fill_rect(Rect2i(base + 2, TILE - 8, TILE - 4, 8), COLOR_STONE_DARK)
	for y in range(8, TILE - 8):
		var phase: float = fmod((y - 8) / 6.0, 2.0)
		var x: int = base + 6 + int(absf(phase - 1.0) * 20.0)
		image.fill_rect(Rect2i(x, y, 3, 1), COLOR_SPRING_COIL)
	image.fill_rect(Rect2i(base, 0, TILE, 8), COLOR_SPRING)
	image.fill_rect(Rect2i(base, 6, TILE, 2), COLOR_SPRING.darkened(0.3))
	image.save_png(ProjectSettings.globalize_path(PNG_PATH))


func _make_tileset() -> void:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(0, 1 << 1)  # camada 2, "cenario"
	tile_set.set_physics_layer_collision_mask(0, 0)
	tile_set.add_custom_data_layer()
	tile_set.set_custom_data_layer_name(0, "perigo")
	tile_set.set_custom_data_layer_type(0, TYPE_BOOL)
	tile_set.add_custom_data_layer()
	tile_set.set_custom_data_layer_name(1, "mola")
	tile_set.set_custom_data_layer_type(1, TYPE_BOOL)

	var atlas := TileSetAtlasSource.new()
	atlas.texture = load(PNG_PATH)
	atlas.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(atlas, 0)  # antes de criar as peças, para elas conhecerem as camadas
	var half: float = TILE / 2.0
	var square := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half),
			Vector2(half, half), Vector2(-half, half)])  # relativo ao CENTRO da casa
	for coords in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(4, 0)]:
		atlas.create_tile(coords)
		var data := atlas.get_tile_data(coords, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, square)
		data.set_custom_data("mola", coords == Vector2i(4, 0))
	for coords in [Vector2i(2, 0), Vector2i(3, 0)]:
		atlas.create_tile(coords)
		atlas.get_tile_data(coords, 0).set_custom_data("perigo", true)

	var err := ResourceSaver.save(tile_set, TILESET_PATH)
	print("TileSet: ", error_string(err))
