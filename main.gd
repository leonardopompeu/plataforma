class_name Main
extends Node2D
## Junta tudo: a fase, o personagem, a câmera, a morte e os checkpoints.

## Qual fase abrir. "static": sobrevive a recarregar a cena (passar de fase recarrega).
static var level_path: String = "res://levels/fase_1.txt"
## As fases do jogo, em ordem. A saída de uma abre a próxima.
const CAMPAIGN: Array[String] = ["res://levels/fase_1.txt", "res://levels/fase_2.txt",
		"res://levels/fase_3.txt", "res://levels/fase_4.txt", "res://levels/fase_5.txt",
		"res://levels/fase_6.txt", "res://levels/fase_7.txt", "res://levels/fase_8.txt"]
## F2 passa por todas, incluindo as de teste.
const LEVELS: Array[String] = ["res://levels/fase_1.txt", "res://levels/fase_2.txt",
		"res://levels/fase_3.txt", "res://levels/fase_4.txt", "res://levels/fase_5.txt",
		"res://levels/fase_6.txt", "res://levels/fase_7.txt", "res://levels/fase_8.txt",
		"res://levels/fase_teste.txt", "res://levels/sala_testes.txt"]
const COLOR_DEATH := Color(0.98, 0.78, 0.35)
const COLOR_FIELD := Color(0.7, 0.5, 1.0)
## Cada cor de portal soa num tom (dó, mi, sol, dó de cima): o ouvido também liga os pares.
const PORTAL_PITCH: Array[float] = [1.0, 1.26, 1.5, 2.0]

## Tempo "morto" antes de renascer. Curto: morrer num jogo de plataforma tem que ser barato.
@export var respawn_delay_sec: float = 0.45

signal portal_used

var deaths: int = 0
var dead: bool = false
var finished: bool = false
var _respawn_point: Vector2
var _portal_cooldown: int = 0  # ticks sem portal depois de atravessar um (evita ir e voltar)
var _last_gravity: float = 1.0

@onready var level: Level = $Level
@onready var player: Player = $Player
@onready var camera: FollowCamera = $Camera


func _ready() -> void:
	level.load_file(level_path)
	_respawn_point = level.spawn
	player.reset_at(_respawn_point)
	camera.setup(player, level.bounds())
	level.checkpoint_reached.connect(_on_checkpoint_reached)
	level.goal_reached.connect(_on_goal_reached)
	player.bounced.connect(func(high: bool) -> void:
		if high:
			Dust.spawn(self, player.feet(), 18, 220.0, Color(1.0, 0.75, 0.3))
			camera.trauma = maxf(camera.trauma, 0.45)
			Sfx.play("spring_high")
		else:
			Dust.spawn(self, player.feet(), 10, 140.0)
			Sfx.play("spring"))
	player.jumped.connect(func() -> void:
		Dust.spawn(self, player.feet(), 6, 90.0)
		Sfx.play("jump"))
	player.bonked.connect(func() -> void:
		Sfx.play("bonk")
		Dust.spawn(self, player.global_position - player.up_direction * 20.0, 4, 60.0))
	player.landed.connect(_on_landed)
	var overlay := DebugOverlay.new()
	overlay.player = player
	add_child(overlay)


func _physics_process(_delta: float) -> void:
	if dead or finished:
		return
	var fell_out: bool = player.global_position.y > level.bounds().end.y + 64.0 \
			or player.global_position.y < level.bounds().position.y - 64.0
	if fell_out or level.touches_hazard(player.hurtbox()):
		_die()
		return
	# Zona roxa: gravidade para cima enquanto o centro do corpo estiver nela.
	player.gravity_sign = -1.0 if level.in_field(player.global_position) else 1.0
	if player.gravity_sign != _last_gravity:
		_last_gravity = player.gravity_sign
		Sfx.play("flip_up" if player.gravity_sign < 0.0 else "flip_down")
		Dust.spawn(self, player.global_position, 8, 110.0, COLOR_FIELD)
	_check_portals()
	# (A mola só funciona com a gravidade normal: nas fases, não há mola no teto.)
	if player.gravity_sign > 0.0 and player.is_on_floor() and player.velocity.y >= 0.0 \
			and level.spring_under(player.hurtbox().grow(3.0)):
		player.bounce(level.spring_height_tiles, level.spring_high_tiles)


func _check_portals() -> void:
	if _portal_cooldown > 0:
		_portal_cooldown -= 1
		return
	var body: Rect2 = player.hurtbox().grow(3.0)
	for portal in level.portals:
		if portal.other == null or not portal.swallows(body, player.velocity):
			continue
		var out: Dictionary = portal.send(player.velocity, Vector2(12, 20), player.up_direction)
		var color: Color = Portal.COLORS[portal.pair_id % Portal.COLORS.size()]
		Dust.spawn(self, player.global_position, 8, 120.0, color)
		player.global_position = out.position
		player.velocity = out.velocity
		player.reset_physics_interpolation()
		Dust.spawn(self, out.position, 8, 120.0, color)
		_portal_cooldown = 8
		Sfx.play("portal", 0.0, PORTAL_PITCH[portal.pair_id % PORTAL_PITCH.size()] * 0.8)
		portal_used.emit()
		return


func _die() -> void:
	dead = true
	deaths += 1
	Dust.spawn(self, player.global_position, 16, 260.0, COLOR_DEATH, 0.5)
	camera.trauma = 0.6
	Sfx.play("death")
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().create_timer(respawn_delay_sec).timeout
	player.reset_at(_respawn_point)
	_last_gravity = 1.0
	level.restore_crumbles()
	Sfx.play("respawn")
	Dust.spawn(self, _respawn_point, 8, 90.0, COLOR_DEATH, 0.35)
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	camera.snap()
	dead = false


func _on_checkpoint_reached(checkpoint: Checkpoint) -> void:
	_respawn_point = checkpoint.global_position - Vector2(0, 20)  # centro do corpo
	Sfx.play("checkpoint")
	Dust.spawn(self, checkpoint.global_position + Vector2(0, -50), 10, 120.0, Checkpoint.COLOR_ON)


func _on_goal_reached() -> void:
	finished = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Sfx.play("goal")
	Dust.spawn(self, level.goal.global_position + Vector2(0, -35), 24, 220.0, Goal.COLOR_LIGHT, 0.8)
	await get_tree().create_timer(1.0).timeout
	var index: int = CAMPAIGN.find(level_path)
	if index >= 0:
		level_path = CAMPAIGN[(index + 1) % CAMPAIGN.size()]  # depois da 3ª, volta à 1ª (marco 6: tela de fim)
	get_tree().reload_current_scene()


func _on_landed(fall_speed: float) -> void:
	# Queda mais forte = mais poeira.
	var strength: float = clampf(fall_speed / (player.max_fall_tiles * Player.TILE), 0.0, 1.0)
	# Som: queda pequena = "tup" baixinho e agudo; queda grande = mais alto e mais grave.
	Sfx.play("land", lerpf(-14.0, 0.0, strength), lerpf(1.08, 0.85, strength))
	if strength > 0.85:
		camera.trauma = maxf(camera.trauma, 0.2)
	if strength > 0.15:
		Dust.spawn(self, player.feet(), 4 + roundi(strength * 8),
				60.0 + strength * 140.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()  # recomeça a fase do zero (checkpoints apagados)
	elif event.is_action_pressed("switch_level"):
		level_path = LEVELS[(LEVELS.find(level_path) + 1) % LEVELS.size()]
		get_tree().reload_current_scene()
	elif event.is_action_pressed("quit"):
		get_tree().quit()
