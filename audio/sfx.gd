extends Node
## Tocador de efeitos sonoros. É um "autoload" (veja [autoload] no project.godot):
## o Godot cria UM deste nó quando o jogo abre, e qualquer script o chama pelo nome:
##     Sfx.play("hit")
##
## Veio do jogo 02 (que trouxe do 01). Só a lista de sons é deste jogo. O que ele faz:
##   - versões ("takes"): o pulo tem 3 gravações diferentes, sorteadas sem repetir a última.
##     Ouvir o mesmo som dezenas de vezes por minuto cansa; 3 versões + variação de tom, não.
##   - limite de vozes por som ("voices"): numa ponte de 20 blocos que desmoronam, tocam no
##     máximo 3 avisos juntos. Sem isso, 20 cópias somadas viram uma parede de ruído.
## E as coisas que já existiam: variação de tom e intervalo mínimo entre dois toques ("gap").

const VOICES: int = 32

## Nome -> configuração. Campos que faltam usam o padrão de DEFAULTS.
##   takes:  quantas versões (arquivos nome_1.wav, nome_2.wav...). 1 = só nome.wav
##   pitch:  variação de tom (0.05 = até 5% para cima ou para baixo)
##   gap:    tempo mínimo entre dois toques do mesmo som (s)
##   voices: quantas cópias deste som tocam ao mesmo tempo, no máximo
const DEFAULTS: Dictionary = {"takes": 1, "pitch": 0.04, "gap": 0.04, "voices": 3}
const SOUNDS: Dictionary = {
	# Personagem (os mais frequentes: 3 versões e tom variando)
	"jump": {"takes": 3, "pitch": 0.05, "gap": 0.05, "voices": 2},
	"land": {"takes": 3, "pitch": 0.06, "gap": 0.06, "voices": 2},
	"bonk": {"pitch": 0.05, "gap": 0.1, "voices": 1},
	"spring": {"pitch": 0.03, "gap": 0.1, "voices": 2},
	"spring_high": {"pitch": 0.0, "gap": 0.1, "voices": 1},
	"portal": {"pitch": 0.0, "gap": 0.08, "voices": 2},  # o tom vem da cor do portal
	"flip_up": {"pitch": 0.03, "gap": 0.15, "voices": 1},
	"flip_down": {"pitch": 0.03, "gap": 0.15, "voices": 1},
	# Mundo (o aviso do bloco nunca varia: o mesmo tremor soa sempre igual)
	"crumble": {"pitch": 0.0, "gap": 0.12, "voices": 3},
	"crumble_back": {"pitch": 0.08, "gap": 0.1, "voices": 2},
	# Momentos
	"death": {"pitch": 0.03, "voices": 1},
	"respawn": {"pitch": 0.0, "voices": 1},
	"checkpoint": {"pitch": 0.0, "voices": 1},
	"goal": {"pitch": 0.0, "voices": 1},
	"record": {"pitch": 0.0, "voices": 1},
	# Telas
	"ui_confirm": {"pitch": 0.0, "gap": 0.06, "voices": 1},
	"ui_pause": {"pitch": 0.0, "voices": 1},
}

## Quantas vezes cada som tocou de verdade (os robôs de teste imprimem isso no fim).
var play_counts: Dictionary = {}
var _streams: Dictionary = {}  # nome -> Array[AudioStream]
var _last_take: Dictionary = {}  # nome -> índice da última versão tocada
var _last_played_msec: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _player_sound: Dictionary = {}  # player -> nome do som que está tocando
var _player_started: Dictionary = {}  # player -> quando começou (msec)


func _ready() -> void:
	# ALWAYS: os sons da tela de cartas e da pausa tocam mesmo com o jogo pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sound_name in SOUNDS:
		var takes: int = _setting(sound_name, "takes")
		var list: Array[AudioStream] = []
		for i in takes:
			var path: String = "res://sfx/%s.wav" % sound_name if takes == 1 else "res://sfx/%s_%d.wav" % [sound_name, i + 1]
			# Ainda não importado (ex.: rodando o próprio gerador de sons pela 1ª vez): pula.
			if ResourceLoader.exists(path):
				list.append(load(path))
		if list.is_empty():
			push_warning("Sfx: som '%s' não encontrado. Rode tools/gerar_sons.gd e importe." % sound_name)
		_streams[sound_name] = list
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


## Toca um som. volume_db: 0 = normal, -6 = metade, +3 = um pouco mais alto.
## pitch: multiplica o tom (0.8 = mais grave, para inimigos grandes, por exemplo).
func play(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(sound_name) or _streams[sound_name].is_empty():
		return
	var now: int = Time.get_ticks_msec()
	if now - int(_last_played_msec.get(sound_name, -100_000)) < _setting(sound_name, "gap") * 1000.0:
		return
	_last_played_msec[sound_name] = now
	var player: AudioStreamPlayer = _pick_player(sound_name)
	var spread: float = _setting(sound_name, "pitch")
	player.stream = _next_take(sound_name)
	player.volume_db = volume_db
	player.pitch_scale = pitch * (1.0 + randf_range(-spread, spread))
	player.play()
	_player_sound[player] = sound_name
	play_counts[sound_name] = play_counts.get(sound_name, 0) + 1
	_player_started[player] = now


# Sorteia uma versão diferente da última (com 1 versão, sempre a mesma).
func _next_take(sound_name: String) -> AudioStream:
	var list: Array = _streams[sound_name]
	var index: int = randi() % list.size()
	if list.size() > 1 and index == _last_take.get(sound_name, -1):
		index = (index + 1) % list.size()
	_last_take[sound_name] = index
	return list[index]


# Se este som já está no limite de vozes, reaproveita a cópia mais antiga dele.
# Senão, pega um player livre; sem nenhum livre, o que começou há mais tempo.
func _pick_player(sound_name: String) -> AudioStreamPlayer:
	var same: Array[AudioStreamPlayer] = []
	var free_player: AudioStreamPlayer = null
	var oldest: AudioStreamPlayer = _players[0]
	for player in _players:
		if not player.playing:
			free_player = player if free_player == null else free_player
			continue
		if _player_sound.get(player) == sound_name:
			same.append(player)
		if _player_started.get(player, 0) < _player_started.get(oldest, 0):
			oldest = player
	if same.size() >= _setting(sound_name, "voices"):
		var oldest_same: AudioStreamPlayer = same[0]
		for player in same:
			if _player_started[player] < _player_started[oldest_same]:
				oldest_same = player
		return oldest_same
	return free_player if free_player else oldest


func _setting(sound_name: String, key: String) -> Variant:
	return SOUNDS[sound_name].get(key, DEFAULTS[key])
