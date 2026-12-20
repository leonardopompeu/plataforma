extends SceneTree
## Gera todos os efeitos sonoros do jogo por síntese e salva em res://sfx/*.wav.
## Nenhum arquivo de fora: os sons são feitos de ondas e ruído, aqui mesmo.
## As "peças de montar" (estalo, ruído filtrado, glide, sino, subida...) vieram dos jogos 01 e 02.
##
## Rodar (na pasta do projeto):
##   godot --headless --path . --script res://tools/gerar_sons.gd
##   godot --headless --path . --import      (para o Godot importar os .wav novos)
##
## Regras (skill game-audio):
##   - todo som tem um trabalho: confirmar o que você fez, avisar de perigo ou recompensar;
##   - hierarquia: morte e chegada no topo; mola e portal no meio; pulo e aterrissagem, que
##     tocam dezenas de vezes por minuto, baixos, curtos, graves e com 3 versões;
##   - o aviso do bloco que desmorona dura o tremor inteiro e TERMINA no instante da queda;
##   - nada de bipe puro; notas de dó maior, para tudo combinar.

const RATE: int = 48000
const OUT_DIR: String = "res://sfx/"

# Notas (Hz), todas de dó maior.
const G3 := 196.0
const C4 := 261.63
const E4 := 329.63
const G4 := 392.0
const C5 := 523.25
const E5 := 659.25
const G5 := 783.99
const C6 := 1046.5

## Tem que bater com crumble_block.gd (shake_sec). Se mudar lá, mude aqui e gere de novo.
const CRUMBLE_SHAKE_SEC: float = 0.5

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_rng.seed = 2027  # mesma semente = mesmos sons toda vez que gerar
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# volume (último número) = volume percebido do trecho mais forte, em dB. Monta a hierarquia.
	for i in 3:
		_save("jump_%d" % (i + 1), _jump(i), -27.0)
		_save("land_%d" % (i + 1), _land(i), -26.0)  # o código abaixa as quedas pequenas
	_save("bonk", _bonk(), -28.0)
	_save("spring", _spring(), -21.0)
	_save("spring_high", _spring_high(), -18.0)
	_save("portal", _portal(), -21.0)
	_save("flip_up", _flip(true), -25.0)
	_save("flip_down", _flip(false), -25.0)
	_save("crumble", _crumble(), -24.0)
	_save("crumble_back", _crumble_back(), -33.0)
	_save("death", _death(), -20.0)  # era -14: alta e estourada (playtest)
	_save("respawn", _respawn(), -28.0)
	_save("checkpoint", _checkpoint(), -20.0)
	_save("goal", _goal(), -16.0)
	_save("record", _record(), -16.0)
	_save("ui_confirm", _ui_confirm(), -26.0)
	_save("ui_pause", _ui_pause(), -29.0)
	print("sons gerados em ", OUT_DIR)
	quit()


# ---------------------------------------------------------------------------------------
# O personagem (os mais frequentes: baixos, curtos, sem agudo)
# ---------------------------------------------------------------------------------------

## Pulo: um "fup" curto que sobe. Ar (ruído suave) + um tom de madeira subindo um pouco.
func _jump(take: int) -> PackedFloat32Array:
	var out := _buffer(0.14)
	var k: float = [1.0, 0.94, 1.06][take]
	_add_noise_sweep(out, 0.0, 0.08, 500.0 * k, 1500.0 * k, 0.7)
	_add_glide(out, 0.0, 280.0 * k, 470.0 * k, 0.06, 0.03, 0.4)
	return out


## Aterrissagem: "tup" grave e seco. Contato com o chão: corpo no grave-médio, sem brilho.
func _land(take: int) -> PackedFloat32Array:
	var out := _buffer(0.12)
	var k: float = [1.0, 0.9, 1.1][take]
	_add_click(out, 0.0, 1100.0 * k, 0.003, 0.7)
	_add_noise_burst(out, 0.0, 1100.0 * k, 0.02, 1.3)
	_add_glide(out, 0.0, 300.0 * k, 160.0 * k, 0.04, 0.02, 0.25)  # corpo acima de 150 Hz: notebook toca
	return out


## Cabeçada no teto: "toc" de madeira, curtinho.
func _bonk() -> PackedFloat32Array:
	var out := _buffer(0.1)
	_add_click(out, 0.0, 1500.0, 0.003, 1.0)
	_add_click(out, 0.0, 700.0, 0.005, 0.8)
	_add_noise_burst(out, 0.0, 1400.0, 0.012, 1.0)
	_add_noise_burst(out, 0.004, 600.0, 0.015, 0.8)
	return out


## Mola: "boing". Tom subindo com vibrato largo (a mola balançando) + o estalo do aço.
func _spring() -> PackedFloat32Array:
	var out := _buffer(0.4)
	_add_click(out, 0.0, 2200.0, 0.003, 0.7)
	_add_boing(out, 0.0, 0.32, 190.0, 520.0, 0.8)
	return out


## Mola com o pulo alto: o mesmo "boing", mais grave no começo, mais longo e com um "fiuuu"
## de ar subindo. Tem que soar como "mais forte" da mesma família, não como outro som.
func _spring_high() -> PackedFloat32Array:
	var out := _buffer(0.6)
	_add_click(out, 0.0, 1800.0, 0.004, 0.9)
	_add_noise_burst(out, 0.0, 900.0, 0.02, 0.8)
	_add_boing(out, 0.0, 0.48, 150.0, 700.0, 0.75)
	_add_noise_sweep(out, 0.03, 0.4, 600.0, 3200.0, 0.6)
	return out


## Portal: "vuum" de ar + um brilho metálico (sino) no meio. O tom muda por cor (no código).
func _portal() -> PackedFloat32Array:
	var out := _buffer(0.4)
	_add_noise_sweep(out, 0.0, 0.3, 2400.0, 500.0, 0.7)
	_add_glide(out, 0.0, 620.0, 260.0, 0.2, 0.1, 0.45)
	_add_bell(out, 0.02, E5, 1.41, 0.12, 0.25)
	return out


## Gravidade virando: um "fwoom" que sobe (entrou na zona roxa) ou desce (saiu dela).
func _flip(up: bool) -> PackedFloat32Array:
	var out := _buffer(0.3)
	var f0: float = 300.0 if up else 800.0
	var f1: float = 800.0 if up else 300.0
	_add_noise_sweep(out, 0.0, 0.25, f0 * 1.5, f1 * 1.5, 0.9)
	_add_noise_sweep(out, 0.0, 0.2, f0 * 3.0, f1 * 3.0, 0.4)
	_add_glide(out, 0.0, f0 * 0.5, f1 * 0.5, 0.2, 0.06, 0.2)
	return out


## Bloco desmoronando: o AVISO. Estalos de pedra cada vez mais densos durante o tremor
## (CRUMBLE_SHAKE_SEC) e um "crunch" no instante exato em que o bloco some.
func _crumble() -> PackedFloat32Array:
	var length: float = CRUMBLE_SHAKE_SEC
	var out := _buffer(length + 0.3)
	_add_click(out, 0.0, 1300.0, 0.003, 0.8)  # o primeiro estalo é imediato: "pisei e rachou"
	for i in 26:
		var k: float = sqrt(_rng.randf())  # mais estalos perto do fim
		_add_click(out, k * length, _rng.randf_range(700.0, 1600.0), 0.002, 0.25 + 0.6 * k)
	_add_noise_sweep(out, 0.0, length, 300.0, 900.0, 0.25)
	_add_click(out, length, 1100.0, 0.006, 1.2)
	_add_noise_burst(out, length, 1200.0, 0.06, 1.8)
	_add_glide(out, length, 160.0, 70.0, 0.1, 0.06, 0.6)
	return out


## Bloco voltando: "plop" baixinho (avisa que dá para usar de novo).
func _crumble_back() -> PackedFloat32Array:
	var out := _buffer(0.15)
	_add_pluck(out, 0.0, C4, 0.04, 0.6, 0.3)
	return out


## Morte: um baque abafado e um "ô-ôu" caindo (mi, depois dó escorregando para baixo).
## Triste, não irritante: sem estalo, sem crunch, sem saturar, e com os agudos cortados.
## Antes era a mais alta do jogo e soava estourada; quem morre 16 vezes numa corrida ouve
## isso 16 vezes. Termina antes de 0,6 s (o renascer toca em 0,45 s por cima da cauda).
func _death() -> PackedFloat32Array:
	var out := _buffer(0.6)
	_add_noise_burst(out, 0.0, 600.0, 0.04, 0.5)  # baque abafado (o corpo caindo)
	_add_glide(out, 0.0, 150.0, 75.0, 0.12, 0.06, 0.5)  # peso do baque
	_add_glide(out, 0.03, E4, E4 * 0.985, 0.1, 0.08, 0.32)  # "ô"
	_add_glide(out, 0.16, C4, C4 * 0.93, 0.3, 0.14, 0.38)  # "ôu", afundando
	_lowpass(out, 2200.0)
	return out


## Renascer: um "fff" de ar subindo, suave.
func _respawn() -> PackedFloat32Array:
	var out := _buffer(0.3)
	_add_click(out, 0.0, 1800.0, 0.003, 0.4)
	_add_noise_sweep(out, 0.0, 0.25, 400.0, 1800.0, 0.6)
	_add_note(out, 0.12, G4, 0.05, 0.3)
	return out


## Checkpoint: duas notas subindo (dó, sol). Recompensa pequena.
func _checkpoint() -> PackedFloat32Array:
	var out := _buffer(0.45)
	_add_note(out, 0.0, C5, 0.06, 0.6)
	_add_note(out, 0.08, G5, 0.12, 0.6)
	return out


## Chegada: arpejo de dó maior subindo + sino. A maior recompensa da fase.
func _goal() -> PackedFloat32Array:
	var out := _buffer(1.1)
	var notes: Array[float] = [C5, E5, G5, C6]
	for i in notes.size():
		_add_note(out, i * 0.09, notes[i], 0.08 if i < 3 else 0.3, 0.6)
	_add_bell(out, 0.27, C6, 2.0, 0.35, 0.2)
	return out


## Recorde novo na tela de fim: o arpejo da chegada subindo mais uma oitava. Toca raramente.
func _record() -> PackedFloat32Array:
	var out := _buffer(1.5)
	var notes: Array[float] = [C5, E5, G5, C6, E5 * 2.0, G5 * 2.0]
	for i in notes.size():
		_add_note(out, i * 0.08, notes[i], 0.08 if i < 5 else 0.35, 0.55)
	_add_bell(out, 0.4, C6, 2.0, 0.45, 0.2)
	return out


# ---------------------------------------------------------------------------------------
# Telas (baixinhas: quem está no menu não precisa de festa)

## Botão apertado: duas notas subindo (mi, sol), bem curtas.
func _ui_confirm() -> PackedFloat32Array:
	var out := _buffer(0.22)
	_add_note(out, 0.0, E5, 0.03, 0.6)
	_add_note(out, 0.04, G5, 0.06, 0.6)
	return out


## Pausa: uma nota média, curta.
func _ui_pause() -> PackedFloat32Array:
	var out := _buffer(0.18)
	_add_note(out, 0.0, G4, 0.04, 0.6)
	return out


## "Boing": tom subindo de f0 a f1 com vibrato largo que vai acalmando (a mola balançando).
func _add_boing(out: PackedFloat32Array, at: float, length: float, f0: float, f1: float, amp: float) -> void:
	var start: int = int(at * RATE)
	var n: int = int(length * RATE)
	var phase: float = 0.0
	for i in n:
		if start + i >= out.size():
			break
		var k: float = float(i) / n
		var t: float = float(i) / RATE
		var freq: float = f0 * pow(f1 / f0, minf(k * 1.6, 1.0)) * (1.0 + 0.12 * sin(TAU * 14.0 * t) * (1.0 - k))
		phase += freq / RATE
		var wave: float = 0.6 * sin(TAU * phase) + 0.4 * _tri(phase)
		out[start + i] += wave * amp * minf(t / 0.003, 1.0) * pow(1.0 - k, 1.2)


# ---------------------------------------------------------------------------------------
# Peças novas (as outras vieram do jogo 01, mais abaixo)
# ---------------------------------------------------------------------------------------

## Subida: triângulo + seno com o tom subindo (exponencial) e o volume crescendo até o fim.
## É o formato de todo aviso de ataque: "vai... vai... JÁ".
func _add_riser(out: PackedFloat32Array, at: float, length: float, f0: float, f1: float, amp: float) -> void:
	var start: int = int(at * RATE)
	var n: int = int(length * RATE)
	var phase: float = 0.0
	for i in n:
		if start + i >= out.size():
			break
		var k: float = float(i) / n
		var freq: float = f0 * pow(f1 / f0, k)
		phase += freq / RATE
		var wobble: float = 1.0 + 0.25 * sin(TAU * lerpf(8.0, 22.0, k) * i / RATE)  # tremido que acelera
		var wave: float = 0.5 * _tri(phase) + 0.5 * sin(TAU * phase)
		out[start + i] += wave * amp * pow(k, 1.5) * wobble


## Assobio caindo (bomba): ruído estreito com o filtro descendo + volume crescendo.
func _add_whistle(out: PackedFloat32Array, at: float, length: float, f0: float, f1: float, amp: float) -> void:
	var filter := _Svf.new(f0, 0.08)
	var start: int = int(at * RATE)
	var n: int = int(length * RATE)
	for i in n:
		if start + i >= out.size():
			break
		var k: float = float(i) / n
		filter.set_freq(lerpf(f0, f1, k))
		out[start + i] += filter.band(_rng.randf_range(-1.0, 1.0)) * amp * lerpf(0.15, 1.0, k * k)


## Estalos elétricos: `count` estalinhos espalhados ao acaso em `length` segundos.
func _add_crackle(out: PackedFloat32Array, at: float, length: float, center: float, count: int, amp: float) -> void:
	for i in count:
		var when: float = at + _rng.randf() * length
		var fade: float = 1.0 - (when - at) / length
		_add_click(out, when, center * _rng.randf_range(0.7, 1.4), 0.0015, amp * fade * _rng.randf_range(0.4, 1.0))


## Zumbido elétrico: onda quadrada suavizada, grave, que decai.
func _add_buzz(out: PackedFloat32Array, at: float, freq: float, tau: float, amp: float) -> void:
	var start: int = int(at * RATE)
	for i in int(tau * 6.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		var square: float = tanh(4.0 * sin(TAU * freq * t))
		out[start + i] += square * exp(-t / tau) * amp * minf(t / 0.002, 1.0)


# ---------------------------------------------------------------------------------------
# Peças de montar
# ---------------------------------------------------------------------------------------

func _buffer(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## Estalo: ruído passado num filtro (banda em volta de "center") que some em poucos ms.
func _add_click(out: PackedFloat32Array, at: float, center: float, tau: float, amp: float) -> void:
	var filter := _Svf.new(center, 1.2)
	var start: int = int(at * RATE)
	for i in int(tau * 8.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		out[start + i] += filter.band(_rng.randf_range(-1.0, 1.0)) * exp(-t / tau) * amp * 6.0


## Rajada de ruído mais grave/longa (o "corpo" de um impacto forte).
func _add_noise_burst(out: PackedFloat32Array, at: float, cutoff: float, tau: float, amp: float) -> void:
	var filter := _Svf.new(cutoff, 0.8)
	var start: int = int(at * RATE)
	for i in int(tau * 7.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		out[start + i] += filter.low(_rng.randf_range(-1.0, 1.0)) * exp(-t / tau) * amp * 3.0


## Ruído com o filtro varrendo de f0 para f1 (whoosh). Envelope sobe e desce.
func _add_noise_sweep(out: PackedFloat32Array, at: float, length: float, f0: float, f1: float, amp: float) -> void:
	var filter := _Svf.new(f0, 0.6)
	var start: int = int(at * RATE)
	var n: int = int(length * RATE)
	for i in n:
		if start + i >= out.size():
			break
		var k: float = float(i) / n
		filter.set_freq(lerpf(f0, f1, k))
		out[start + i] += filter.band(_rng.randf_range(-1.0, 1.0)) * sin(PI * k) * amp


## Corda/madeira beliscada: triângulo que decai, com o tom caindo um pouco no começo.
func _add_pluck(out: PackedFloat32Array, at: float, freq: float, tau: float, amp: float, drop: float) -> void:
	var start: int = int(at * RATE)
	var phase: float = 0.0
	for i in int(tau * 7.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		phase += freq * (1.0 + drop * exp(-t / 0.03)) / RATE
		out[start + i] += _tri(phase) * exp(-t / tau) * amp * minf(t / 0.001, 1.0)


## Tom que escorrega de f0 a f1 (mistura de seno e triângulo, para não soar "bipe").
func _add_glide(out: PackedFloat32Array, at: float, f0: float, f1: float, glide: float, tau: float, amp: float) -> void:
	var start: int = int(at * RATE)
	var phase: float = 0.0
	for i in int(tau * 7.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		phase += lerpf(f0, f1, minf(t / glide, 1.0)) / RATE
		var wave: float = 0.6 * sin(TAU * phase) + 0.4 * _tri(phase)
		out[start + i] += wave * exp(-t / tau) * amp * minf(t / 0.002, 1.0)


## Nota "de interface": triângulo com ataque suave e um toque de FM (brilho que some rápido).
func _add_note(out: PackedFloat32Array, at: float, freq: float, tau: float, amp: float) -> void:
	_add_click(out, at, freq * 3.0, 0.003, amp * 0.5)
	var start: int = int(at * RATE)
	var phase: float = 0.0
	for i in int(tau * 6.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		var mod: float = 1.2 * exp(-t / 0.02) * sin(TAU * freq * 2.0 * t)
		phase += freq / RATE
		var wave: float = 0.7 * _tri(phase) + 0.3 * sin(TAU * phase + mod)
		out[start + i] += wave * exp(-t / tau) * amp * minf(t / 0.004, 1.0)


## Sino: FM com razão fora da série harmônica (som metálico).
func _add_bell(out: PackedFloat32Array, at: float, freq: float, ratio: float, tau: float, amp: float) -> void:
	var start: int = int(at * RATE)
	for i in int(tau * 6.0 * RATE):
		if start + i >= out.size():
			break
		var t: float = float(i) / RATE
		var index: float = 3.0 * exp(-t / (tau * 0.4))
		var wave: float = sin(TAU * freq * t + index * sin(TAU * freq * ratio * t))
		out[start + i] += wave * exp(-t / tau) * amp * minf(t / 0.002, 1.0)


func _saturate(out: PackedFloat32Array, drive: float) -> void:
	for i in out.size():
		out[i] = tanh(out[i] * drive) / tanh(drive)


func _tri(phase: float) -> float:
	var p: float = fposmod(phase, 1.0)
	return 4.0 * absf(p - 0.5) - 1.0


# ---------------------------------------------------------------------------------------
# Acabamento e gravação
# ---------------------------------------------------------------------------------------

## Limpa (tira DC, corta graves inúteis, rampa no fim, tira silêncio) e grava no volume pedido.
## loud_db = volume percebido do trecho mais forte (400 ms). É ele que monta a hierarquia:
## cortada mais alta que a rebatida, que é mais alta que a parede, que é mais alta que a interface.
func _save(name: String, data: PackedFloat32Array, loud_db: float) -> void:
	_highpass(data, 60.0)
	_trim_tail(data)
	# Rampa curta no fim: sem ela o som termina num "clique".
	var fade: int = mini(int(0.008 * RATE), data.size())
	for i in fade:
		data[data.size() - 1 - i] *= float(i) / fade
	# Rampa de 1 ms no começo: o ataque continua instantâneo, mas sem "degrau" (que vira estalo).
	var rise: int = mini(int(0.001 * RATE), data.size())
	for i in rise:
		data[i] *= float(i) / rise
	var peak: float = 0.0
	for s in data:
		peak = maxf(peak, absf(s))
	var gain: float = db_to_linear(loud_db) / maxf(_loudest_rms(data), 0.000001)
	# O pico nunca passa de -3 dB. Se o volume pedido estouraria isso, um limitador suave
	# (tanh) achata só o topo dos picos: o som fica mais "cheio" sem distorcer.
	var ceiling: float = db_to_linear(-3.5)
	if peak * gain > ceiling:
		for i in data.size():
			data[i] = tanh(data[i] * gain / ceiling) * ceiling
		gain = 1.0
	# Filtro suave nos agudos extremos (o limitador cria harmônicos lá no alto).
	_lowpass(data, 12000.0)
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	wav.save_to_wav(OUT_DIR + name + ".wav")


## Volume (RMS) da janela de 400 ms mais forte (sons mais curtos: o som inteiro).
func _loudest_rms(data: PackedFloat32Array) -> float:
	var window: int = int(0.4 * RATE)
	var best: float = 0.0
	var step: int = int(0.01 * RATE)
	var start: int = 0
	while true:
		var total: float = 0.0
		var end: int = mini(start + window, data.size())
		for i in range(start, end):
			total += data[i] * data[i]
		best = maxf(best, total / mini(window, data.size()))
		if end >= data.size():
			break
		start += step
	return sqrt(best)


func _lowpass(data: PackedFloat32Array, cutoff: float) -> void:
	var alpha: float = 1.0 - exp(-TAU * cutoff / RATE)
	var state: float = 0.0
	for i in data.size():
		state += alpha * (data[i] - state)
		data[i] = state


func _highpass(data: PackedFloat32Array, cutoff: float) -> void:
	var rc: float = 1.0 / (TAU * cutoff)
	var alpha: float = rc / (rc + 1.0 / RATE)
	var prev_in: float = 0.0
	var prev_out: float = 0.0
	for i in data.size():
		var value: float = alpha * (prev_out + data[i] - prev_in)
		prev_in = data[i]
		prev_out = value
		data[i] = value


func _trim_tail(data: PackedFloat32Array) -> void:
	var peak: float = 0.0
	for s in data:
		peak = maxf(peak, absf(s))
	var last: int = data.size() - 1
	while last > 0 and absf(data[last]) < peak * 0.003:
		last -= 1
	data.resize(mini(last + int(0.01 * RATE), data.size()))


## Filtro de estado variável (Chamberlin): dá passa-baixa e passa-banda com poucas contas.
class _Svf:
	var _f: float
	var _q: float
	var _low: float = 0.0
	var _band: float = 0.0

	func _init(freq: float, q: float) -> void:
		_q = q
		set_freq(freq)

	func set_freq(freq: float) -> void:
		_f = 2.0 * sin(PI * minf(freq, RATE / 6.0) / RATE)

	func _step(x: float) -> void:
		_low += _f * _band
		var high: float = x - _low - _q * _band
		_band += _f * high

	func band(x: float) -> float:
		_step(x)
		return _band

	func low(x: float) -> float:
		_step(x)
		return _low
