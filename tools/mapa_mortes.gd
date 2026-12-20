extends SceneTree
## Lê o diário de uma sessão (user://sessoes/*.csv) e desenha cada fase com as mortes marcadas.
## Também resume no terminal: tentativas, mortes, tempo e os pontos onde mais morreu.
##
## Rodar (sem argumento = a sessão mais recente):
##   godot --headless --path . --script res://tools/mapa_mortes.gd
##   godot --headless --path . --script res://tools/mapa_mortes.gd -- /caminho/sessao.csv
## As imagens vão para uma pasta com o nome da sessão, ao lado do CSV.
##
## Como ler o mapa: X vermelho = morreu no espinho, X azul = caiu do mapa, quadrado verde =
## checkpoint pego, quadrado branco = onde apertou R. Muitos X juntos = o ponto que trava.

const CELL: int = 12  # pixels por bloco na imagem
const COLORS := {
	"#": Color(0.36, 0.38, 0.48), "^": Color(0.75, 0.25, 0.3), "v": Color(0.75, 0.25, 0.3),
	"M": Color(0.95, 0.6, 0.2), "D": Color(0.6, 0.45, 0.3), "G": Color(1.0, 0.85, 0.35),
	"C": Color(0.4, 0.8, 0.5), "S": Color(0.9, 0.9, 0.9), "~": Color(0.35, 0.25, 0.5),
}
const PORTAL_COLORS: Array[Color] = [Color(0.3, 0.8, 1.0), Color(1.0, 0.5, 0.2),
		Color(0.5, 1.0, 0.4), Color(1.0, 0.4, 0.8)]
const BACKGROUND := Color(0.1, 0.1, 0.14)
const LEVEL_FILE := "res://levels/fase_%d.txt"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var csv: String = args[0] if args.size() > 0 else _latest()
	if csv == "":
		print("Nenhuma sessão em user://sessoes ainda: jogue uma corrida ou um treino primeiro.")
		quit(1)
		return
	var rows: Array[Dictionary] = _read(csv)
	var out_dir: String = csv.get_basename()
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("\nSessão: %s (%d eventos)\n" % [csv.get_file(), rows.size()])
	for level in range(1, 9):
		var mine: Array[Dictionary] = rows.filter(func(r: Dictionary) -> bool: return r.fase == level)
		if mine.is_empty():
			continue
		_summary(level, mine)
		var image_path: String = out_dir.path_join("fase_%d.png" % level)
		_draw(level, mine).save_png(image_path)
		print("    mapa: %s\n" % ProjectSettings.globalize_path(image_path))
	quit()


func _latest() -> String:
	var dir := DirAccess.open(SessionLog_DIR())
	if dir == null:
		return ""
	var files: Array = Array(dir.get_files()).filter(func(f: String) -> bool: return f.ends_with(".csv"))
	if files.is_empty():
		return ""
	files.sort()
	return SessionLog_DIR().path_join(files[-1])


## (Sem depender do SessionLog: este script roda antes dos autoloads existirem.)
func SessionLog_DIR() -> String:
	return "user://sessoes"


func _read(path: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return rows
	file.get_line()  # cabeçalho
	while not file.eof_reached():
		var parts: PackedStringArray = file.get_line().split(",")
		if parts.size() < 7:
			continue
		rows.append({"tick": int(parts[0]), "modo": parts[1], "fase": int(parts[2]),
				"evento": parts[3], "pos": Vector2(float(parts[4]), float(parts[5])), "detalhe": parts[6]})
	return rows


func _summary(level: int, rows: Array[Dictionary]) -> void:
	var deaths: Array[Dictionary] = rows.filter(func(r: Dictionary) -> bool: return r.evento == "morte")
	var entries: int = rows.filter(func(r: Dictionary) -> bool: return r.evento == "entrou").size()
	var finishes: Array = rows.filter(func(r: Dictionary) -> bool: return r.evento == "chegou") \
			.map(func(r: Dictionary) -> String: return r.detalhe)
	var restarts: int = rows.filter(func(r: Dictionary) -> bool: return r.evento == "recomecou").size()
	var seconds: float = (rows[-1].tick - rows[0].tick) / 60.0
	print("FASE %d: %d mortes, %d R, entrou %d vez(es), %.0f s na fase; chegou: %s" % [level,
			deaths.size(), restarts, entries, seconds, ", ".join(finishes) if finishes else "NÃO"])
	# Mortes agrupadas a cada 4 blocos: os pontos que mais travaram.
	var spots: Dictionary = {}
	for d in deaths:
		var key: Vector2i = Vector2i(floori(d.pos.x / 4.0), floori(d.pos.y / 4.0))
		if not spots.has(key):
			spots[key] = {"count": 0, "causes": {}, "pos": Vector2.ZERO}
		spots[key].count += 1
		spots[key].pos += d.pos
		spots[key].causes[d.detalhe] = spots[key].causes.get(d.detalhe, 0) + 1
	var ranked: Array = spots.values()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.count > b.count)
	for spot in ranked.slice(0, 3):
		if spot.count < 2:
			break
		var center: Vector2 = spot.pos / spot.count
		print("    %d mortes perto de x=%.0f y=%.0f (%s)" % [spot.count, center.x, center.y,
				", ".join(spot.causes.keys())])


func _draw(level: int, rows: Array[Dictionary]) -> Image:
	var lines: PackedStringArray = FileAccess.get_file_as_string(LEVEL_FILE % level).split("\n")
	var width: int = 0
	for line in lines:
		width = maxi(width, line.length())
	var image := Image.create(width * CELL, lines.size() * CELL, false, Image.FORMAT_RGBA8)
	image.fill(BACKGROUND)
	for y in lines.size():
		for x in lines[y].length():
			var ch: String = lines[y][x]
			var color: Color = BACKGROUND
			if COLORS.has(ch):
				color = COLORS[ch]
			elif ch.is_valid_int():
				color = PORTAL_COLORS[int(ch) % PORTAL_COLORS.size()]
			else:
				continue
			if ch == "^":  # espinho de chão: metade de baixo
				image.fill_rect(Rect2i(x * CELL, y * CELL + CELL / 2, CELL, CELL / 2), color)
			elif ch == "v":
				image.fill_rect(Rect2i(x * CELL, y * CELL, CELL, CELL / 2), color)
			else:
				image.fill_rect(Rect2i(x * CELL, y * CELL, CELL, CELL), color)
	for r in rows:
		var p := Vector2i(roundi(r.pos.x * CELL), roundi(r.pos.y * CELL))
		match r.evento:
			"morte":
				_cross(image, p, Color(1.0, 0.2, 0.2) if r.detalhe == "espinho" else Color(0.3, 0.6, 1.0))
			"checkpoint":
				image.fill_rect(Rect2i(p - Vector2i(3, 3), Vector2i(6, 6)), Color(0.4, 1.0, 0.5))
			"recomecou":
				image.fill_rect(Rect2i(p - Vector2i(2, 2), Vector2i(4, 4)), Color.WHITE)
	return image


func _cross(image: Image, p: Vector2i, color: Color) -> void:
	for i in range(-6, 7):
		for offset in [Vector2i(i, i), Vector2i(i, -i), Vector2i(i + 1, i), Vector2i(i + 1, -i)]:
			var q: Vector2i = p + offset
			if q.x >= 0 and q.y >= 0 and q.x < image.get_width() and q.y < image.get_height():
				image.set_pixelv(q, color)
