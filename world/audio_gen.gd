extends RefCounted
## Sons gerados por código (sem arquivos de áudio): mar, respingo, sininho,
## canto da sereia, música da abertura e os cantos dos pássaros.

const RATE := 22050


static func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


## Ondas quebrando: ruído filtrado com o volume subindo e descendo devagar.
static func ocean(seconds := 8.0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := int(seconds * RATE)
	var fade := RATE
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var lower := 0.0
	for i in n + fade:
		var white := rng.randf() * 2.0 - 1.0
		low += (white - low) * 0.12
		lower += (white - lower) * 0.02
		raw[i] = low * 0.55 + lower * 1.6
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var s := raw[i]
		if i < fade:
			var a := float(i) / fade
			s = s * a + raw[n + i] * (1.0 - a)
		var t := float(i) / n
		var swell := 0.45 + 0.4 * pow(0.5 + 0.5 * sin(t * TAU - 1.0), 2.0) + 0.15 * sin(t * TAU * 2.0 + 0.7)
		out[i] = s * swell * 0.9
	return _wav(out, true)


static func splash() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var n := int(0.7 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / n
		var white := rng.randf() * 2.0 - 1.0
		low += (white - low) * lerpf(0.5, 0.08, t)
		out[i] = low * pow(1.0 - t, 2.0) * minf(t * 60.0, 1.0) * 0.9
	return _wav(out, false)


static func chime() -> AudioStreamWAV:
	var n := int(0.9 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes := [880.0, 1318.5, 1760.0]
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in notes.size():
			var start := k * 0.09
			if t >= start:
				var lt := t - start
				s += sin(lt * TAU * notes[k]) * exp(-lt * 6.0) * 0.28
		out[i] = s
	return _wav(out, false)


## Canto da sereia: glissando de harpa subindo, uma voz sem palavras com
## vibrato ("aaa-aa-aaah") e brilhinhos agudos, com um eco suave por cima.
static func mermaid_song() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var seconds := 4.6
	var n := int(seconds * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	# Harpa: pentatônica de dó subindo duas oitavas.
	var harp := [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66, 1318.51, 1567.98, 1760.0, 2093.0]
	for k in harp.size():
		var start := int(k * 0.065 * RATE)
		var f: float = harp[k]
		for i in range(start, mini(start + int(1.8 * RATE), n)):
			var t := float(i - start) / RATE
			var s := sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t) * exp(-t * 4.0) + 0.12 * sin(TAU * f * 3.0 * t) * exp(-t * 7.0)
			out[i] += s * exp(-t * 2.6) * minf(t * 400.0, 1.0) * 0.16
	# Voz: notas (freq, duração) com deslize entre elas.
	var melody := [[880.0, 0.45], [1046.5, 0.35], [1318.51, 0.5], [1174.66, 0.3], [1318.51, 1.4]]
	var voice_start := 0.75
	var total := 0.0
	for m in melody:
		total += m[1]
	var phase := 0.0
	var freq: float = melody[0][0]
	for i in range(int(voice_start * RATE), mini(int((voice_start + total) * RATE), n)):
		var t := float(i) / RATE - voice_start
		var acc := 0.0
		var target: float = melody[melody.size() - 1][0]
		for m in melody:
			if t < acc + m[1]:
				target = m[0]
				break
			acc += m[1]
		freq += (target - freq) * 0.0025
		var vib := 1.0 + 0.008 * sin(TAU * 5.5 * t) * smoothstep(0.1, 0.6, t)
		phase += TAU * freq * vib / RATE
		var env := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(total - 0.6, total, t))
		var s := sin(phase) + 0.28 * sin(phase * 2.0) + 0.1 * sin(phase * 3.0) + 0.04 * sin(phase * 4.0)
		out[i] += s * env * 0.2
	# Brilhinhos.
	for k in 26:
		var start := int(rng.randf_range(0.1, 3.6) * RATE)
		var f := rng.randf_range(2600.0, 4800.0)
		for i in range(start, mini(start + int(0.25 * RATE), n)):
			var t := float(i - start) / RATE
			out[i] += sin(TAU * f * t) * exp(-t * 18.0) * 0.05
	# Eco.
	for d in [[0.13, 0.32], [0.29, 0.18], [0.47, 0.1]]:
		var lag := int(d[0] * RATE)
		for i in range(n - 1, lag - 1, -1):
			out[i] += out[i - lag] * d[1]
	var peak := 0.0
	for i in n:
		peak = maxf(peak, absf(out[i]))
	var fade := int(0.3 * RATE)
	for i in n:
		var g := 0.9 / maxf(peak, 0.001)
		if i > n - fade:
			g *= float(n - i) / fade
		out[i] *= g
	return _wav(out, false)


# --- música da abertura ---

## Frequência de uma nota MIDI (69 = lá 440 Hz).
static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## Um ciclo de onda macia (harmônicos caindo rápido), lido em tabela pelos acordes.
static func _soft_table() -> PackedFloat32Array:
	var size := 2048
	var table := PackedFloat32Array()
	table.resize(size)
	for i in size:
		var p := TAU * i / size
		table[i] = sin(p) + 0.3 * sin(2.0 * p) + 0.14 * sin(3.0 * p) + 0.06 * sin(4.0 * p) + 0.025 * sin(5.0 * p)
	return table


## Nota sustentada de fundo: dois osciladores quase iguais (o batimento entre eles
## deixa o som vivo), entrada e saída lentas e uma respiração suave no volume.
static func _pad_note(out: PackedFloat32Array, table: PackedFloat32Array, start: float, dur: float, midi: float,
		amp: float, attack: float, release: float) -> void:
	var i0 := int(start * RATE)
	var n := mini(int(dur * RATE), out.size() - i0)
	var size := float(table.size())
	var mask := table.size() - 1
	var f := _hz(midi)
	for voice in [-1.0, 1.0]:
		var inc: float = f * (1.0 + voice * 0.0032) * size / RATE
		var ph: float = size * (0.5 + voice * 0.21)
		var breath_rate: float = 0.21 + voice * 0.04
		for i in n:
			var sec := float(i) / RATE
			# entrada e saída em quarto de seno: um acorde cruza com o próximo sem buraco no volume
			var env := 0.86 + 0.14 * sin(TAU * breath_rate * sec + midi)
			if sec < attack:
				env *= sin(sec / attack * PI * 0.5)
			if dur - sec < release:
				env *= sin(maxf(dur - sec, 0.0) / release * PI * 0.5)
			out[i0 + i] += table[int(ph) & mask] * env * amp
			ph += inc
			if ph >= size:
				ph -= size


## Sino de caixinha de música: um toque com parciais que somem em ritmos
## diferentes (o 4,2 dá o brilho metálico do começo).
static func _bell(out: PackedFloat32Array, start: float, midi: float, amp: float, ring := 2.6) -> void:
	var i0 := int(start * RATE)
	var n := mini(int(ring * RATE), out.size() - i0)
	var f := _hz(midi)
	var partials := [[1.0, 1.0, 1.5], [2.0, 0.32, 3.2], [3.0, 0.1, 5.5], [4.2, 0.09, 10.0]]
	for p in partials:
		var w: float = TAU * f * p[0] / RATE
		if f * p[0] > RATE * 0.45:
			continue
		var a: float = p[1] * amp
		var decay: float = exp(-p[2] / RATE)
		var g := 1.0
		for i in n:
			out[i0 + i] += sin(w * i) * a * g * minf(i / 90.0, 1.0)
			g *= decay


## Música da abertura (~23 s), misteriosa: ré menor com um pedal grave, acordes
## que respiram (ré menor com nona, si bemol com sétima, sol menor, lá suspenso
## caindo em lá maior) e uma caixinha de música subindo por cima. No fim, um
## sopro de ar cresce e cai num "bum" grave, e o acorde de ré menor fica soando.
## O eco é feito pelo barramento "Abertura" (veja ui/opening.gd).
static func opening_theme() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var seconds := 23.0
	var out := _buffer(seconds)
	var table := _soft_table()
	# Acordes: [início, duração, notas MIDI].
	var chords := [
		[0.0, 5.8, [50.0, 57.0, 64.0, 65.0]],
		[4.4, 5.4, [46.0, 53.0, 62.0, 69.0]],
		[8.4, 5.4, [43.0, 50.0, 58.0, 69.0]],
		[12.4, 3.0, [45.0, 52.0, 62.0, 69.0]],
		[14.0, 3.4, [45.0, 52.0, 61.0, 69.0]],
		[16.0, 7.0, [38.0, 50.0, 57.0, 65.0, 76.0]],
	]
	for k in chords.size():
		var c: Array = chords[k]
		for m in c[2]:
			_pad_note(out, table, c[0], c[1], m, 0.07, 2.6 if k == 0 else 1.4, 5.5 if k == chords.size() - 1 else 1.4)
	# Pedal de ré grave por baixo dos quatro primeiros acordes.
	_pad_note(out, table, 0.0, 16.8, 38.0, 0.09, 3.5, 1.4)
	# Caixinha de música: [tempo, nota, força].
	var melody := [
		[1.0, 69, 0.5], [1.4, 74, 0.55], [1.8, 76, 0.6], [2.2, 77, 0.7], [3.0, 81, 0.6], [3.6, 76, 0.45],
		[4.8, 70, 0.5], [5.2, 74, 0.55], [5.6, 77, 0.6], [6.0, 81, 0.7], [6.8, 79, 0.55], [7.4, 77, 0.45],
		[8.8, 67, 0.5], [9.2, 70, 0.55], [9.6, 74, 0.6], [10.0, 81, 0.7], [10.8, 79, 0.55], [11.4, 74, 0.45],
		[12.8, 76, 0.55], [13.2, 81, 0.65], [13.6, 79, 0.5], [14.2, 76, 0.55], [14.7, 73, 0.65], [15.3, 76, 0.5],
		[16.0, 74, 0.7], [16.13, 77, 0.6], [16.26, 81, 0.6], [16.39, 88, 0.5],
		[18.4, 93, 0.3], [19.6, 88, 0.22],
	]
	for m in melody:
		_bell(out, m[0], m[1], m[2] * 0.22, 3.4 if m[0] >= 16.0 else 2.6)
	# Sopro subindo até o acorde final (ruído filtrado que vai abrindo).
	var s0 := int(13.9 * RATE)
	var s1 := int(16.0 * RATE)
	var low := 0.0
	for i in range(s0, s1):
		var t := float(i - s0) / (s1 - s0)
		low += (rng.randf_range(-1.0, 1.0) - low) * lerpf(0.02, 0.35, t * t)
		out[i] += low * pow(t, 3.0) * 0.35
	# "Bum" grave no acorde final: senoide caindo de 70 para 40 Hz.
	var phase := 0.0
	for i in range(s1, mini(s1 + int(3.0 * RATE), out.size())):
		var t := float(i - s1) / RATE
		phase += TAU * lerpf(40.0, 70.0, exp(-t * 3.0)) / RATE
		out[i] += sin(phase) * exp(-t * 1.4) * minf(t * 200.0, 1.0) * 0.45
	# Normaliza e apaga devagar no fim.
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	var fade := int(2.5 * RATE)
	var n := out.size()
	for i in n:
		var g := 0.85 / maxf(peak, 0.001)
		if i > n - fade:
			g *= float(n - i) / fade
		out[i] *= g
	return _wav(out, false)


# --- cantos dos pássaros ---

## Soma uma nota com harmônicos em `out`: a frequência desliza de f0 para f1, o
## formante realça os harmônicos perto de `formant`, `rough` deixa a voz rouca
## (tremida e áspera) e `noise` mistura chiado.
static func _bird_note(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, dur: float, f0: float, f1: float,
		formant: float, width: float, rough: float, noise: float, amp: float, attack := 0.015) -> void:
	var i0 := int(start * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	var hiss := 0.0
	var jitter := 0.0
	for i in n:
		if i0 + i >= out.size():
			break
		var t := float(i) / n
		jitter += (rng.randf_range(-1.0, 1.0) - jitter) * 0.05
		var f := lerpf(f0, f1, t) * (1.0 + jitter * 0.06 * rough)
		phase += TAU * f / RATE
		var s := 0.0
		for k in range(1, 7):
			var fk := f * k
			if fk > RATE * 0.45:
				break
			s += sin(phase * k) * (exp(-pow((fk - formant) / width, 2.0)) + 0.2 / k)
		var sec := t * dur
		var env := minf(sec / attack, 1.0) * pow(1.0 - t, 0.7)
		var am := 1.0 - rough * 0.45 * (0.5 + 0.5 * sin(TAU * 52.0 * sec + jitter * 3.0))
		hiss += (rng.randf_range(-1.0, 1.0) - hiss) * 0.45
		out[i0 + i] += (s * am * (1.0 - noise) + hiss * noise * 2.5) * env * amp


static func _bird_wav(out: PackedFloat32Array, peak := 0.8) -> AudioStreamWAV:
	var top := 0.0
	for v in out:
		top = maxf(top, absf(v))
	for i in out.size():
		out[i] *= peak / maxf(top, 0.0001)
	return _wav(out, false)


static func _buffer(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## Gaivotão: "quiau quiá-quiá-quiá", agudo e anasalado, descendo.
static func gull_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var out := _buffer(1.25)
	_bird_note(out, rng, 0.0, 0.36, 1350.0, 880.0, 2600.0, 1300.0, 0.25, 0.04, 1.0, 0.03)
	var t := 0.45
	for k in 3:
		_bird_note(out, rng, t, 0.2, 1250.0, 950.0, 2500.0, 1200.0, 0.3, 0.04, 0.85 - k * 0.1)
		t += 0.26
	return _bird_wav(out)


## Trinta-réis: "quii-rrit" rascante.
static func tern_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 32
	var out := _buffer(0.5)
	_bird_note(out, rng, 0.0, 0.16, 2500.0, 2800.0, 3200.0, 1500.0, 0.2, 0.05, 1.0)
	_bird_note(out, rng, 0.14, 0.26, 2700.0, 2100.0, 3000.0, 1400.0, 1.0, 0.12, 0.9)
	return _bird_wav(out)


## Atobá: um "honc" rouco e curto.
static func booby_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var out := _buffer(0.6)
	_bird_note(out, rng, 0.0, 0.22, 420.0, 360.0, 1100.0, 700.0, 0.8, 0.3, 1.0)
	_bird_note(out, rng, 0.28, 0.22, 400.0, 340.0, 1100.0, 700.0, 0.8, 0.3, 0.8)
	return _bird_wav(out, 0.7)


## Garça: um "craaac" grave e áspero.
static func egret_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	var out := _buffer(0.5)
	_bird_note(out, rng, 0.0, 0.42, 210.0, 170.0, 900.0, 600.0, 1.0, 0.35, 1.0, 0.01)
	return _bird_wav(out, 0.75)


## Maçarico: "tuíc tuíc" bem curtinho.
static func sanderling_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 35
	var out := _buffer(0.32)
	for k in 3:
		_bird_note(out, rng, k * 0.1, 0.05, 3600.0, 4400.0, 4000.0, 900.0, 0.0, 0.0, 1.0 - k * 0.15, 0.004)
	return _bird_wav(out, 0.6)


## Arara: um "RRÁÁÁ" forte e rasgado.
static func macaw_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 36
	var out := _buffer(0.65)
	_bird_note(out, rng, 0.0, 0.58, 780.0, 640.0, 2200.0, 1600.0, 1.0, 0.22, 1.0, 0.02)
	return _bird_wav(out, 0.9)


## Beija-flor: "tsip-tsip-tsip" agudinho.
static func hummingbird_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var out := _buffer(0.25)
	for k in 3:
		_bird_note(out, rng, k * 0.07, 0.03, 7400.0, 6400.0, 7000.0, 1500.0, 0.0, 0.0, 1.0, 0.003)
	return _bird_wav(out, 0.5)
