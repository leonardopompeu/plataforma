class_name Main
extends Node2D
## Junta tudo: a fase, o personagem, a câmera, a morte e os checkpoints.

## MENU: a fase 1 aparece parada atrás do menu. PLAY: jogando (corrida ou treino, veja Run).
## DEV: o modo dos robôs de teste e do F2: sem menus, sem relógio, sem recorde.
enum Mode { MENU, PLAY, DEV }

## "static": sobrevivem a recarregar a cena (passar de fase recarrega).
static var mode: Mode = Mode.MENU
## Qual fase abrir.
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
var _finished_index: int = 0  # a fase que acabou de terminar (para "de novo" e "próxima" no treino)
var menus: GameMenus
var hud: Hud

@onready var level: Level = $Level
@onready var player: Player = $Player
@onready var camera: FollowCamera = $Camera


func _ready() -> void:
	Records.start_fresh_if_playtest()
	if mode == Mode.MENU:
		level_path = CAMPAIGN[0]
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
	if mode == Mode.DEV:
		return
	if mode == Mode.PLAY:
		hud = Hud.new()
		add_child(hud)
		SessionLog.write("entrou", player.global_position)
	menus = GameMenus.new()
	add_child(menus)
	menus.play_pressed.connect(_on_play)
	menus.levels_pressed.connect(func() -> void: menus.show_levels(Records.load_data()))
	menus.level_chosen.connect(_start_practice)
	menus.pause_requested.connect(_on_pause_requested)
	menus.resume_pressed.connect(_on_resume)
	menus.restart_pressed.connect(_on_restart_pressed)
	menus.next_pressed.connect(func() -> void: _start_practice(_finished_index + 1))
	menus.menu_pressed.connect(_on_menu_pressed)
	menus.quit_pressed.connect(get_tree().quit)
	if mode == Mode.MENU:
		player.process_mode = Node.PROCESS_MODE_DISABLED  # parado, esperando o "Jogar"
		menus.show_menu(Records.load_data())


# --- Menus ---------------------------------------------------------------------------

func _on_play() -> void:
	Run.start_run()
	_go(Mode.PLAY, CAMPAIGN[0])


func _start_practice(index: int) -> void:
	Run.start_practice(index)
	_go(Mode.PLAY, CAMPAIGN[index])


func _on_pause_requested() -> void:
	if mode != Mode.PLAY or finished:
		return
	get_tree().paused = true
	Sfx.play("ui_pause")
	menus.show_pause()


func _on_resume() -> void:
	get_tree().paused = false
	menus.hide_all()


func _on_restart_pressed() -> void:
	match menus.screen:
		GameMenus.Screen.PAUSE:
			SessionLog.write("recomecou", player.global_position)
			Run.restart_level()
			_go(Mode.PLAY, level_path)
		GameMenus.Screen.PRACTICE_DONE:
			_start_practice(_finished_index)
		GameMenus.Screen.END:
			_on_play()


func _on_menu_pressed() -> void:
	if menus.screen == GameMenus.Screen.LEVELS:
		menus.show_menu(Records.load_data())
	else:
		if menus.screen == GameMenus.Screen.PAUSE:
			SessionLog.write("saiu", player.global_position)
		_go(Mode.MENU, CAMPAIGN[0])


func _go(new_mode: Mode, path: String) -> void:
	mode = new_mode
	level_path = path
	get_tree().paused = false
	get_tree().reload_current_scene()


func _physics_process(_delta: float) -> void:
	if mode == Mode.MENU:
		return
	if mode == Mode.PLAY and not finished:
		Run.level_ticks += 1  # conta também o tempo morto: morrer custa tempo
		SessionLog.tick()
	if dead or finished:
		return
	var fell_out: bool = player.global_position.y > level.bounds().end.y + 64.0 \
			or player.global_position.y < level.bounds().position.y - 64.0
	if fell_out or level.touches_hazard(player.hurtbox()):
		_die("queda" if fell_out else "espinho")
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


func _die(cause: String = "") -> void:
	dead = true
	deaths += 1
	if mode == Mode.PLAY:
		Run.level_deaths += 1
		SessionLog.write("morte", player.global_position, cause)
	Dust.spawn(self, player.global_position, 16, 260.0, COLOR_DEATH, 0.5)
	camera.trauma = 0.6
	Sfx.play("death")
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	# false: o cronômetro para na pausa (senão o personagem renasceria com o jogo pausado).
	await get_tree().create_timer(respawn_delay_sec, false).timeout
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
	if mode == Mode.PLAY:
		SessionLog.write("checkpoint", _respawn_point)
	Sfx.play("checkpoint")
	Dust.spawn(self, checkpoint.global_position + Vector2(0, -50), 10, 120.0, Checkpoint.COLOR_ON)


func _on_goal_reached() -> void:
	finished = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Sfx.play("goal")
	Dust.spawn(self, level.goal.global_position + Vector2(0, -35), 24, 220.0, Goal.COLOR_LIGHT, 0.8)
	if mode == Mode.DEV:
		await get_tree().create_timer(1.0).timeout
		var dev_index: int = CAMPAIGN.find(level_path)
		if dev_index >= 0:
			level_path = CAMPAIGN[(dev_index + 1) % CAMPAIGN.size()]
		get_tree().reload_current_scene()
		return
	SessionLog.write("chegou", player.global_position, Run.format_ticks(Run.level_ticks))
	hud.frozen = true  # o canto mostra o tempo final desta fase, não o da próxima
	var index: int = Run.level_index
	var result: Dictionary = Run.finish_level(Records.submit_level(index, Run.level_ticks))
	var last: bool = index + 1 >= CAMPAIGN.size()
	if Run.kind == Run.Kind.PRACTICE:
		await get_tree().create_timer(1.0).timeout
		_finished_index = index
		menus.show_practice_done(index, result, Records.load_data().level_ticks[index], not last)
	elif last:
		await get_tree().create_timer(1.0).timeout
		var is_record: bool = Records.submit_run(Run.total_ticks(), Run.total_deaths())
		if is_record:
			Sfx.play("record")
		menus.show_end(Run.results, Run.total_ticks(), Run.total_deaths(), is_record,
				Records.load_data())
	else:
		hud.show_level_card(index, result)
		await get_tree().create_timer(1.5).timeout
		_go(Mode.PLAY, CAMPAIGN[index + 1])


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


## R: recomeça a fase do zero (checkpoints apagados). Na corrida o relógio continua.
func restart_level() -> void:
	if mode == Mode.PLAY:
		SessionLog.write("recomecou", player.global_position)
	Run.restart_level()
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.MENU or finished:
		return  # nessas horas as teclas são das telas
	if event.is_action_pressed("restart"):
		restart_level()
	elif event.is_action_pressed("switch_level"):
		# F2 é ferramenta de quem faz o jogo: sai da corrida (sem relógio, sem recorde).
		mode = Mode.DEV
		level_path = LEVELS[(LEVELS.find(level_path) + 1) % LEVELS.size()]
		get_tree().reload_current_scene()
	elif mode == Mode.DEV and event.is_action_pressed("pause"):
		get_tree().quit()
