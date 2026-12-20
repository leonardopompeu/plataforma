class_name DebugOverlay
extends Node2D
## F1: mostra os números do pulo e o RASTRO do último pulo, para ajustar olhando.
##
## O rastro é um pontinho por tick de física (60 por segundo): pontos espaçados = rápido,
## pontos juntinhos = devagar (o topo do pulo). A linha amarela marca a altura máxima.

const COLOR_TRAIL := Color(0.45, 0.85, 1.0, 0.8)
const COLOR_APEX := Color(1.0, 0.85, 0.3, 0.8)
const MAX_POINTS: int = 240

var player: Player
var _trail: PackedVector2Array = []
var _recording: bool = false
var _label: Label
var _layer: CanvasLayer


func _ready() -> void:
	z_index = 10
	visible = false
	# Texto numa CanvasLayer (fica parado na tela). Ela NÃO herda o "visible" deste nó:
	# por isso escondemos e mostramos as duas juntas.
	_layer = CanvasLayer.new()
	_layer.visible = false
	add_child(_layer)
	var layer := _layer
	_label = Label.new()
	_label.position = Vector2(48, 44)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	layer.add_child(_label)
	player.jumped.connect(_on_jumped)


func _on_jumped() -> void:
	_trail.clear()
	_recording = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug"):
		visible = not visible
		_layer.visible = visible


func _physics_process(_delta: float) -> void:
	if _recording:
		_trail.append(player.global_position + Vector2(0, 20))  # os pés
		if _trail.size() >= MAX_POINTS or (_trail.size() > 2 and player.is_on_floor()):
			_recording = false
	if visible:
		_label.text = "\n".join([
			"velocidade  x %5.1f   y %5.1f  blocos/s" % [player.velocity.x / Player.TILE,
					player.velocity.y / Player.TILE],
			"no chão: %s" % ("sim" if player.is_on_floor() else "não"),
			"último pulo: %.2f blocos, topo em %.2f s" % [player.last_jump_height_tiles,
					player.last_jump_apex_sec],
			"coyote %d ticks · buffer %d ticks" % [player.coyote_ticks(), player.buffer_ticks()],
			"F1 esconde · F2 troca de fase · R recomeça",
		])
		queue_redraw()


func _draw() -> void:
	if _trail.is_empty():
		return
	var top: Vector2 = _trail[0]
	for point in _trail:
		draw_circle(point, 2.0, COLOR_TRAIL)
		if point.y < top.y:
			top = point
	draw_line(Vector2(top.x - 40, top.y), Vector2(top.x + 40, top.y), COLOR_APEX, 1.0)
