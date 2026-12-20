class_name Portal
extends Node2D
## Um portal: um buraco de 1 ou 2 blocos numa parede, chão ou teto. Entrou num, sai no par.
##
## A regra que gera os puzzles: a VELOCIDADE se conserva e gira junto com o portal.
## Caiu rápido num portal de chão? Sai rápido do par, na direção para onde ele aponta.
## (Se o par fica numa parede, você sai voando de lado.)
##
## `facing` é para onde o portal aponta: o lado aberto, de onde se entra e por onde se sai.

const TILE: float = Player.TILE
## Cores dos pares (o número na fase em texto escolhe a cor: 1 laranja, 2 azul...).
const COLORS: Array[Color] = [Color(1.0, 0.6, 0.2), Color(0.3, 0.75, 1.0),
		Color(0.45, 1.0, 0.5), Color(1.0, 0.45, 0.85)]
## Velocidade mínima de saída: garante que você sai do buraco, mesmo entrando devagar.
const MIN_EXIT_SPEED: float = 160.0
## Saindo CONTRA a gravidade (portal de chão): no mínimo o bastante para subir ~1,5 bloco.
## Senão você sobe 7 px, cai de volta no mesmo buraco e fica indo e voltando.
const MIN_EXIT_SPEED_UP: float = 420.0

var pair_id: int = 0
var facing: Vector2 = Vector2.UP
var other: Portal
## A área do buraco (em coordenadas da fase).
var rect: Rect2

var _time: float = 0.0


func _ready() -> void:
	z_index = 1


## O corpo entrou no buraco, vindo de fora (andando PARA DENTRO dele)?
func swallows(body: Rect2, velocity: Vector2) -> bool:
	return rect.grow(-1.0).intersects(body) and velocity.dot(facing) < -1.0


## Para onde vai quem entra: posição (centro do corpo) e velocidade, já no outro portal.
## half_size = metade do corpo (12, 20); up = "para cima" da gravidade atual.
func send(velocity: Vector2, half_size: Vector2, up: Vector2 = Vector2.UP) -> Dictionary:
	# A velocidade PARA DENTRO deste portal vira velocidade PARA FORA do outro.
	var into: float = -velocity.dot(facing)
	# O movimento de lado (ao longo da boca) continua igual, se o outro portal tiver a boca
	# no mesmo eixo: chão -> chão mantém o "indo para a direita". Chão -> parede, não há
	# "de lado" equivalente: ele some (toda a velocidade vira o voo para fora).
	var sideways: Vector2 = velocity + facing * into
	var other_side := Vector2(absf(other.facing.y), absf(other.facing.x))  # eixo da boca do outro
	var out: Vector2 = other.facing * into + other_side * sideways.dot(other_side)
	var minimum: float = MIN_EXIT_SPEED_UP if other.facing.dot(up) > 0.5 else MIN_EXIT_SPEED
	var along: float = out.dot(other.facing)
	if along < minimum:
		out += other.facing * (minimum - along)
	# Sai com o corpo inteiro para fora do buraco, encostado na boca.
	var mouth: Vector2 = other.rect.get_center() + other.facing * (other._depth() / 2.0)
	var extent: float = absf(other.facing.x) * half_size.x + absf(other.facing.y) * half_size.y
	return {"position": mouth + other.facing * (extent + 1.0), "velocity": out}


## Espessura do buraco na direção para onde aponta.
func _depth() -> float:
	return absf(facing.x) * rect.size.x + absf(facing.y) * rect.size.y


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var color: Color = COLORS[pair_id % COLORS.size()]
	var area := Rect2(rect.position - position, rect.size)
	draw_rect(area, Color(0.02, 0.02, 0.05))  # o fundo do buraco
	draw_rect(area, Color(color, 0.18 + 0.1 * sin(_time * 5.0)))
	# A boca: uma linha forte do lado aberto, com uma "onda" andando por ela.
	var side := Vector2(-facing.y, facing.x)  # ao longo da boca
	var length: float = absf(side.x) * rect.size.x + absf(side.y) * rect.size.y
	var mouth: Vector2 = area.get_center() + facing * (_depth() / 2.0)
	draw_line(mouth - side * length / 2.0, mouth + side * length / 2.0, color, 4.0)
	for i in 3:
		var t: float = fmod(_time * 0.8 + i / 3.0, 1.0)
		var dot: Vector2 = mouth - side * length / 2.0 + side * length * t - facing * 6.0
		draw_circle(dot, 2.5, Color(color, 0.9))
	# Brilho saindo da boca, para ser visto de longe.
	for i in 3:
		var reach: float = 6.0 + i * 6.0
		var a: Vector2 = mouth - side * length / 2.0
		var b: Vector2 = mouth + side * length / 2.0
		draw_line(a + facing * reach, b + facing * reach, Color(color, 0.12 - i * 0.03), 6.0)
