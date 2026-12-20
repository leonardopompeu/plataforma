class_name GameMenus
extends CanvasLayer
## As telas: menu inicial, escolher fase, pausa, resultado do treino e fim da corrida.
##
## Veio do jogo 02. As telas só MOSTRAM e AVISAM (sinais); quem decide o que acontece é a
## Main. process_mode = ALWAYS: funcionam com o jogo pausado (a pausa é uma delas).
## Cada botão tem um atalho escrito nele. O pulo (Espaço, ou A no controle) confirma.

signal play_pressed
signal levels_pressed
signal level_chosen(index: int)
signal resume_pressed
signal restart_pressed
signal next_pressed
signal menu_pressed
signal quit_pressed
## Esc apertado durante o jogo (a Main decide se pode pausar agora).
signal pause_requested

enum Screen { NONE, MENU, LEVELS, PAUSE, PRACTICE_DONE, END }

const COLOR_TITLE := Color(1.0, 0.85, 0.45)
const COLOR_RECORD := Color(1.0, 0.82, 0.3)
const COLOR_DIM := Color(1, 1, 1, 0.6)
## Depois de terminar, as telas ignoram teclas por um instante: quem chega na saída
## apertando pulo não pode pular a tela de fim sem querer.
const INPUT_LOCK_SEC: float = 0.6

var screen: Screen = Screen.NONE

var _dim := ColorRect.new()
var _center := CenterContainer.new()
var _column: VBoxContainer
var _locked_until: int = 0
var _unlocked_levels: int = 1
var _has_next: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	hide_all()


func _unhandled_input(event: InputEvent) -> void:
	if Time.get_ticks_msec() < _locked_until:
		return
	var confirm: bool = event.is_action_pressed("jump") or _pressed(event, KEY_ENTER)
	var back: bool = event.is_action_pressed("pause")
	match screen:
		Screen.NONE:
			if back:
				pause_requested.emit()
		Screen.MENU:
			if confirm:
				_click(play_pressed)
			elif _pressed(event, KEY_F):
				_click(levels_pressed)
			elif back:
				_click(quit_pressed)
		Screen.LEVELS:
			if back:
				_click(menu_pressed)
			elif event is InputEventKey and event.pressed and not event.echo:
				var digit: int = event.physical_keycode - KEY_1
				if digit >= 0 and digit < _unlocked_levels:
					_click_level(digit)
		Screen.PAUSE:
			if back:
				_click(resume_pressed)
			elif event.is_action_pressed("restart"):
				_click(restart_pressed)
			elif _pressed(event, KEY_M):
				_click(menu_pressed)
		Screen.PRACTICE_DONE:
			if event.is_action_pressed("restart"):
				_click(restart_pressed)
			elif confirm and _has_next:
				_click(next_pressed)
			elif back or _pressed(event, KEY_M):
				_click(menu_pressed)
		Screen.END:
			if event.is_action_pressed("restart") or confirm:
				_click(restart_pressed)
			elif back or _pressed(event, KEY_M):
				_click(menu_pressed)


func hide_all() -> void:
	screen = Screen.NONE
	_dim.visible = false
	_center.visible = false


# --- Menu inicial --------------------------------------------------------------------

func show_menu(record: Dictionary) -> void:
	_open(Screen.MENU, 0.45)
	_add_label("PLATAFORMA", 76, COLOR_TITLE)
	_add_label("oito fases até a última luz", 20, COLOR_DIM)
	_add_space(16)
	_add_button("Jogar   [Espaço]", play_pressed)
	_add_button("Fases   [F]", levels_pressed)
	_add_button("Sair   [Esc]", quit_pressed)
	_add_space(16)
	if record.best_run_ticks > 0:
		_add_label("RECORDE: %s  ·  %s" % [Run.format_ticks(record.best_run_ticks),
				_deaths_text(record.best_run_deaths)], 22, COLOR_RECORD)
		_add_label("terminou o jogo %d %s" % [record.runs_finished,
				"vez" if record.runs_finished == 1 else "vezes"], 15, COLOR_DIM)
	else:
		_add_label("ainda sem recorde: a primeira vez até o fim vai ser ele", 16, COLOR_DIM)
	_add_space(16)
	_add_label("A D ou setas andam  ·  Espaço pula  ·  R recomeça a fase  ·  Esc pausa",
			15, COLOR_DIM)


# --- Escolher fase (treino) ------------------------------------------------------------

## Fase liberada = a primeira, ou a seguinte de uma que você já terminou.
func show_levels(record: Dictionary) -> void:
	_open(Screen.LEVELS, 0.6)
	_add_label("FASES", 52, Color.WHITE)
	_add_label("treino: uma fase só, o tempo dela vale recorde da fase", 16, COLOR_DIM)
	_add_space(8)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_column.add_child(grid)
	_unlocked_levels = 0
	for i in Records.LEVEL_COUNT:
		var open: bool = Records.unlocked(record, i)
		if open:
			_unlocked_levels = i + 1
		var best: int = record.level_ticks[i]
		var time_text: String = Run.format_ticks(best) if best > 0 else "—"
		var button: Button = _make_button("%d\n%s" % [i + 1, time_text if open else "· · ·"],
				Vector2(150, 84))
		button.disabled = not open
		if open:
			button.pressed.connect(_click_level.bind(i))
		grid.add_child(button)
	_add_space(8)
	_add_label("termine uma fase para liberar a próxima  ·  teclas 1 a %d escolhem" % _unlocked_levels,
			15, COLOR_DIM)
	_add_button("Voltar   [Esc]", menu_pressed)


# --- Pausa -----------------------------------------------------------------------------

func show_pause() -> void:
	_open(Screen.PAUSE, 0.6)
	_add_label("PAUSA", 52, Color.WHITE)
	_add_space(12)
	_add_button("Continuar   [Esc]", resume_pressed)
	_add_button("Recomeçar a fase   [R]", restart_pressed)
	_add_button("Menu   [M]", menu_pressed)


# --- Resultado do treino -------------------------------------------------------------

func show_practice_done(index: int, result: Dictionary, best_ticks: int, has_next: bool) -> void:
	_open(Screen.PRACTICE_DONE, 0.55)
	_lock()
	_has_next = has_next
	_add_label("FASE %d" % (index + 1), 52, Color.WHITE)
	_add_label("%s  ·  %s" % [Run.format_ticks(result.ticks), _deaths_text(result.deaths)],
			30, Color.WHITE)
	if result.record:
		_add_label("RECORDE DA FASE!", 26, COLOR_RECORD)
	else:
		_add_label("recorde: %s" % Run.format_ticks(best_ticks), 18, COLOR_RECORD)
	_add_space(16)
	if has_next:
		_add_button("Próxima fase   [Espaço]", next_pressed)
	_add_button("De novo   [R]", restart_pressed)
	_add_button("Menu   [Esc]", menu_pressed)


# --- Fim da corrida --------------------------------------------------------------------

## results: as 8 fases ({ticks, deaths, record}). record: o que está salvo (já atualizado).
func show_end(results: Array[Dictionary], total_ticks: int, total_deaths: int,
		is_record: bool, record: Dictionary) -> void:
	_open(Screen.END, 0.7)
	_lock()
	_add_label("VOCÊ CHEGOU AO FIM", 48, COLOR_TITLE)
	_add_label("%s  ·  %s" % [Run.format_ticks(total_ticks), _deaths_text(total_deaths)],
			34, Color.WHITE)
	if is_record:
		_add_label("NOVO RECORDE!", 28, COLOR_RECORD)
	else:
		_add_label("recorde: %s" % Run.format_ticks(record.best_run_ticks), 18, COLOR_RECORD)
	_add_space(8)
	# Uma linha por fase: tempo, mortes e, se bateu o recorde da fase, uma estrela.
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 28)
	table.add_theme_constant_override("v_separation", 2)
	_column.add_child(table)
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for i in results.size():
		var r: Dictionary = results[i]
		var color: Color = COLOR_RECORD if r.record else Color.WHITE
		_add_cell(table, "fase %d" % (i + 1), COLOR_DIM)
		_add_cell(table, Run.format_ticks(r.ticks), color)
		_add_cell(table, _deaths_text(r.deaths), Color.WHITE)
		_add_cell(table, "recorde!" if r.record else "", COLOR_RECORD)
	_add_space(16)
	_add_button("Jogar de novo   [Espaço]", restart_pressed)
	_add_button("Menu   [Esc]", menu_pressed)


static func _deaths_text(n: int) -> String:
	return "%d %s" % [n, "morte" if n == 1 else "mortes"]


# --- Peças das telas -------------------------------------------------------------------

func _open(which: Screen, dim_alpha: float) -> void:
	screen = which
	_dim.color = Color(0, 0, 0, dim_alpha)
	_dim.visible = true
	_center.visible = true
	if _column:
		_column.queue_free()
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_center.add_child(_column)


func _lock() -> void:
	_locked_until = Time.get_ticks_msec() + roundi(INPUT_LOCK_SEC * 1000.0)


func _add_label(text: String, size: int, color: Color) -> void:
	var label := _make_label(text, size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column.add_child(label)


func _add_cell(table: GridContainer, text: String, color: Color) -> void:
	table.add_child(_make_label(text, 18, color))


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return label


func _add_space(height: int) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	_column.add_child(space)


func _add_button(text: String, pressed_signal: Signal) -> void:
	var button: Button = _make_button(text, Vector2(320, 48))
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_click.bind(pressed_signal))
	_column.add_child(button)


func _make_button(text: String, min_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1, 1, 1, {"normal": 0.08, "hover": 0.2, "pressed": 0.3, "disabled": 0.03}[state_name])
		style.border_color = Color(COLOR_TITLE, 0.25 if state_name == "disabled" else 0.7)
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state_name, style)
	return button


func _click(what: Signal) -> void:
	Sfx.play("ui_confirm")
	what.emit()


func _click_level(index: int) -> void:
	Sfx.play("ui_confirm")
	level_chosen.emit(index)


func _pressed(event: InputEvent, key: Key) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == key
