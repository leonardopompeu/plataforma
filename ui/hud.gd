class_name Hud
extends CanvasLayer
## O que fica na tela durante o jogo: fase, tempo e mortes, pequeno, no canto de cima.
## E o cartão que aparece por um instante quando uma fase termina na corrida.
##
## Pequeno e apagado de propósito: o jogo ensina sem texto, e o olho tem que ficar no
## personagem. Quem quer recorde olha para o canto; quem não quer, nem repara.

const COLOR_TEXT := Color(1, 1, 1, 0.55)
const COLOR_RECORD := Color(1.0, 0.82, 0.3)

## Congela o canto (a fase acabou: mostra o tempo final dela até a troca).
var frozen: bool = false
var _corner: Label
var _card: VBoxContainer


func _ready() -> void:
	layer = 10
	_corner = Label.new()
	_corner.add_theme_font_size_override("font_size", 18)
	_corner.add_theme_color_override("font_color", COLOR_TEXT)
	_corner.add_theme_constant_override("outline_size", 4)
	_corner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	_corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_corner.offset_left = -400
	_corner.offset_right = -40
	_corner.offset_top = 28
	add_child(_corner)
	_card = VBoxContainer.new()
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.offset_left = -300
	_card.offset_right = 300
	_card.offset_top = 150
	_card.visible = false
	add_child(_card)


func _process(_delta: float) -> void:
	if frozen:
		return
	var where: String = "fase %d" % (Run.level_index + 1)
	if Run.kind == Run.Kind.RUN:
		where += " de %d" % Records.LEVEL_COUNT
		_corner.text = "%s   %s   %s" % [where, Run.format_ticks(Run.total_ticks()),
				GameMenus._deaths_text(Run.total_deaths())]
	else:
		_corner.text = "treino · %s   %s   %s" % [where, Run.format_ticks(Run.level_ticks),
				GameMenus._deaths_text(Run.level_deaths)]


## Fase terminada na corrida: o tempo dela, por um instante, antes da próxima.
func show_level_card(index: int, result: Dictionary) -> void:
	_card.visible = true
	_card.add_child(_line("fase %d" % (index + 1), 22, Color(1, 1, 1, 0.7)))
	_card.add_child(_line("%s  ·  %s" % [Run.format_ticks(result.ticks),
			GameMenus._deaths_text(result.deaths)], 34, Color.WHITE))
	if result.record:
		_card.add_child(_line("recorde da fase!", 22, COLOR_RECORD))


func _line(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return label
