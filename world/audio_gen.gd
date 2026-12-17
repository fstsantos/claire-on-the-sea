extends RefCounted
## Sons gerados por código (sem arquivos de áudio): mar, respingo, sininho,
## canto da sereia, vinheta do logo, música da abertura, música de dentro do
## farol e os cantos dos pássaros.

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


# --- vinheta do logo ---

## Segundo da vinheta do logo em que cai o "tum" (o pico); o logo acende depois dele.
const LOGO_IMPACT := 2.0


## Vinheta do logo do Pereira Games (~8,5 s), grave: um ronco nasce do silêncio
## e cresce (ruído bem abafado, um tom grave inchando e o acorde baixo entrando)
## até o pico, onde cai um "tum" fundo com uma pancada abafada e um gongo grave;
## o acorde de ré em quintas e oitavas fica soando e some devagar.
## O eco é feito pelo barramento "Logo" (veja ui/splash.gd).
static func logo_sting() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var seconds := 8.5
	var out := _buffer(seconds)
	var table := _soft_table()
	var hit := int(LOGO_IMPACT * RATE)
	# ronco crescendo do silêncio até o pico
	var low := 0.0
	var lower := 0.0
	var phase := 0.0
	for i in hit:
		var t := float(i) / hit
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * lerpf(0.004, 0.05, t * t)
		lower += (low - lower) * 0.2
		phase += TAU * lerpf(36.0, 55.0, t * t) / RATE
		var swell := t * t * t
		out[i] += lower * swell * 3.0 + (sin(phase) + 0.35 * sin(2.0 * phase)) * swell * 0.35
	for m in [38.0, 45.0]:
		_pad_note(out, table, 0.3, LOGO_IMPACT - 0.25, m, 0.05, LOGO_IMPACT - 0.4, 0.15)
	# "tum": senoide caindo de 80 para 30 Hz, com um pouco da oitava para soar em caixinhas pequenas
	phase = 0.0
	for i in range(hit, out.size()):
		var t := float(i - hit) / RATE
		phase += TAU * lerpf(30.0, 80.0, exp(-t * 4.0)) / RATE
		out[i] += (sin(phase) + 0.3 * sin(2.0 * phase)) * exp(-t * 1.1) * minf(t * 300.0, 1.0) * 0.75
	# pancada abafada
	low = 0.0
	for i in range(hit, hit + int(0.4 * RATE)):
		var t := float(i - hit) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.05
		out[i] += low * exp(-t * 10.0) * 1.6
	# gongo grave: parciais inarmônicos sobre 55 Hz, dois a dois levemente desafinados
	var partials := [[1.0, 1.0, 0.45], [1.52, 0.5, 0.7], [2.0, 0.4, 0.8], [2.68, 0.25, 1.2], [3.3, 0.15, 1.8], [4.1, 0.08, 2.6]]
	for p in partials:
		for detune in [-0.002, 0.002]:
			var w: float = TAU * 55.0 * p[0] * (1.0 + detune) / RATE
			var decay: float = exp(-p[2] / RATE)
			var g: float = p[1] * 0.11
			for i in range(hit, out.size()):
				out[i] += sin(w * (i - hit)) * g * minf((i - hit) / 110.0, 1.0)
				g *= decay
	# acorde de ré em quintas e oitavas (sem terça), entrando no "tum" e sumindo aos poucos
	var rest := seconds - LOGO_IMPACT
	for m in [26.0, 38.0, 45.0, 50.0, 57.0]:
		# as duas de cima (147 e 220 Hz) um pouco mais fortes: são as que caixinhas de som pequenas tocam
		_pad_note(out, table, LOGO_IMPACT, rest, m, 0.1 if m == 26.0 else (0.095 if m >= 50.0 else 0.07), 0.06, rest - 0.5)
	# normaliza e apaga no fim
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	var fade := int(2.0 * RATE)
	var n := out.size()
	for i in n:
		var g := 0.88 / maxf(peak, 0.001)
		if i > n - fade:
			g *= float(n - i) / fade
		out[i] *= g
	return _wav(out, false)


# --- música do farol ---

## Toque percutido (steel drum, marimba): cada parcial [múltiplo, força, decaimento/s]
## some no seu ritmo. O fim do buffer emenda no começo (a música toca em loop).
static func _strike(out: PackedFloat32Array, start: float, midi: float, amp: float, partials: Array, length: float) -> void:
	var n := out.size()
	var i0 := int(start * RATE)
	var count := int(length * RATE)
	var f := _hz(midi)
	for p in partials:
		var fp: float = f * p[0]
		if fp > RATE * 0.45:
			continue
		var w := TAU * fp / RATE
		var a: float = p[1] * amp
		var decay: float = exp(-p[2] / RATE)
		var g := 1.0
		for i in count:
			out[(i0 + i) % n] += sin(w * i) * a * g * minf(i / 60.0, 1.0)
			g *= decay
			if g < 0.0015:
				break


## Flauta: quase senoide, com sopro, e um vibrato que entra depois do ataque.
static func _flute(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, dur: float, midi: float, amp: float) -> void:
	var n := out.size()
	var i0 := int(start * RATE)
	var count := int((dur + 0.12) * RATE)
	var f := _hz(midi)
	var ph := 0.0
	var breath := 0.0
	for i in count:
		var sec := float(i) / RATE
		var vib := 1.0 + 0.0045 * sin(TAU * 5.2 * sec) * smoothstep(0.12, 0.35, sec)
		ph += TAU * f * vib / RATE
		var env := minf(sec / 0.06, 1.0)
		if sec > dur:
			env *= maxf(0.0, 1.0 - (sec - dur) / 0.12)
		breath += (rng.randf_range(-1.0, 1.0) - breath) * 0.3
		out[(i0 + i) % n] += (sin(ph) + 0.18 * sin(2.0 * ph) + 0.06 * sin(3.0 * ph) + breath * 0.12) * env * amp


## Baixo dedilhado: ataque seco, harmônicos que somem antes da fundamental.
static func _bass(out: PackedFloat32Array, start: float, dur: float, midi: float, amp: float) -> void:
	var n := out.size()
	var i0 := int(start * RATE)
	var count := int((dur + 0.08) * RATE)
	var w := TAU * _hz(midi) / RATE
	for i in count:
		var sec := float(i) / RATE
		var env := minf(sec / 0.008, 1.0) * exp(-sec * 2.2)
		if sec > dur:
			env *= maxf(0.0, 1.0 - (sec - dur) / 0.08)
		var s := sin(w * i) + 0.35 * sin(2.0 * w * i) * exp(-sec * 6.0) + 0.12 * sin(3.0 * w * i) * exp(-sec * 10.0)
		out[(i0 + i) % n] += s * env * amp


## Acorde curto de órgão no contratempo (o "skank" do reggae).
static func _stab(out: PackedFloat32Array, start: float, notes: Array, amp: float) -> void:
	var n := out.size()
	var i0 := int(start * RATE)
	var count := int(0.17 * RATE)
	for m in notes:
		var w := TAU * _hz(m) / RATE
		for i in count:
			var sec := float(i) / RATE
			var env := minf(sec / 0.004, 1.0) * exp(-sec * 20.0)
			out[(i0 + i) % n] += (sin(w * i) + 0.5 * sin(2.0 * w * i) + 0.22 * sin(3.0 * w * i)) * env * amp


## Percussão: shaker (chiado agudo), bumbo, aro e bongô.
static func _hit(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, kind: String, amp: float, pitch := 0.0) -> void:
	var n := out.size()
	var i0 := int(start * RATE)
	var length := {"shaker": 0.07, "kick": 0.35, "rim": 0.05, "bongo": 0.18}[kind] as float
	var count := int(length * RATE)
	var ph := 0.0
	var prev := 0.0
	for i in count:
		var sec := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match kind:
			"shaker":
				s = (noise - prev) * minf(sec / 0.01, 1.0) * exp(-sec * 45.0)
			"kick":
				ph += TAU * lerpf(45.0, 110.0, exp(-sec * 30.0)) / RATE
				s = sin(ph) * exp(-sec * 9.0) * minf(sec / 0.002, 1.0)
			"rim":
				s = sin(TAU * 1700.0 * sec) * exp(-sec * 80.0) + noise * exp(-sec * 120.0) * 0.5
			"bongo":
				ph += TAU * pitch * (1.0 + 0.5 * exp(-sec * 60.0)) / RATE
				s = (sin(ph) + noise * exp(-sec * 90.0) * 0.3) * minf(sec / 0.002, 1.0) * exp(-sec * 22.0)
		prev = noise
		out[(i0 + i) % n] += s * amp


## Música de dentro do farol (~37 s, em loop sem emenda): composição original num
## clima de pirata do Caribe, em lá menor, 104 batidas por minuto. Baixo de reggae,
## órgão nos contratempos, shaker, bongôs e bumbo no tempo 3; o steel drum canta a
## primeira parte, a flauta a segunda (com marimba por baixo) e o steel drum volta
## na virada para o começo.
static func pirate_theme() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1720
	var beat := 60.0 / 104.0
	var bar := beat * 4.0
	var bars := 16
	var out := _buffer(bar * bars)
	var table := _soft_table()
	var at := func(b: int, pos: float) -> float: return b * bar + pos * beat + rng.randf_range(-0.004, 0.004)
	var am := [57, 60, 64]
	var dm := [57, 62, 65]
	var e7 := [56, 62, 64]
	var g := [55, 59, 62]
	var f := [57, 60, 65]
	var c := [55, 60, 64]
	var prog := [am, am, dm, e7, am, g, f, e7, f, g, c, am, dm, e7, am, e7]
	var roots := [45, 45, 38, 40, 45, 43, 41, 40, 41, 43, 36, 45, 38, 40, 45, 40]
	for b in bars:
		var chord: Array = prog[b]
		# fundo macio segurando o acorde
		for m in chord:
			_pad_note(out, table, b * bar, bar + 0.05, m, 0.016, 0.25, 0.3)
		# baixo
		var r: int = roots[b]
		var nxt: int = roots[(b + 1) % bars]
		var approach := nxt - 1 if nxt > r else (nxt + 1 if nxt < r else r - 2)
		for nt in [[0.0, r, 0.9, 1.0], [1.5, r + 7, 0.4, 0.7], [2.0, r + 12, 0.45, 0.75], [2.5, r + 7, 0.4, 0.6], [3.5, approach, 0.4, 0.75]]:
			_bass(out, at.call(b, nt[0]), nt[2] * beat, nt[1], 0.3 * nt[3])
		# órgão nos contratempos
		for k in 4:
			_stab(out, at.call(b, k + 0.5), chord, 0.045 if k % 2 == 0 else 0.038)
		# shaker em semicolcheias, bumbo e aro no tempo 3 (e no 1 na segunda parte)
		for sx in 16:
			_hit(out, rng, at.call(b, sx * 0.25), "shaker", [0.03, 0.012, 0.042, 0.014][sx % 4])
		_hit(out, rng, at.call(b, 2.0), "kick", 0.5)
		_hit(out, rng, at.call(b, 2.0), "rim", 0.1)
		if b >= 8 and b < 15:
			_hit(out, rng, at.call(b, 0.0), "kick", 0.28)
		var bongos := [[1.5, 270.0, 0.1], [3.5, 270.0, 0.1], [3.75, 380.0, 0.08]]
		if b % 2 == 1:
			bongos = [[0.75, 380.0, 0.11], [1.25, 270.0, 0.07], [1.5, 270.0, 0.1], [3.25, 380.0, 0.08], [3.5, 270.0, 0.11], [3.75, 380.0, 0.08]]
		for bg in bongos:
			_hit(out, rng, at.call(b, bg[0]), "bongo", bg[2], bg[1])
		# marimba em colcheias por baixo da flauta
		if b >= 8 and b < 15:
			for k in 8:
				var m: int = chord[[0, 1, 2, 1, 0, 1, 2, 1][k]] + 12
				_strike(out, at.call(b, k * 0.5), m, 0.05 if k % 2 == 0 else 0.035, [[1.0, 1.0, 5.0], [4.0, 0.3, 16.0], [10.0, 0.06, 40.0]], 0.5)
	# Steel drum: [compasso, tempo, nota, duração em tempos].
	var steel := [
		[0, 0.0, 69, 0.5], [0, 0.5, 72, 0.5], [0, 1.0, 76, 0.75], [0, 1.75, 74, 0.25], [0, 2.0, 72, 0.5], [0, 2.5, 69, 0.5], [0, 3.0, 76, 1.0],
		[1, 0.0, 74, 0.5], [1, 0.5, 72, 0.5], [1, 1.0, 71, 0.5], [1, 1.5, 72, 1.0], [1, 3.0, 69, 0.5], [1, 3.5, 71, 0.5],
		[2, 0.0, 72, 0.5], [2, 0.5, 74, 0.75], [2, 1.25, 77, 0.25], [2, 1.5, 81, 1.0], [2, 2.5, 79, 0.5], [2, 3.0, 77, 0.5], [2, 3.5, 76, 0.5],
		[3, 0.0, 74, 0.5], [3, 0.5, 76, 0.5], [3, 1.0, 68, 0.75], [3, 1.75, 71, 0.25], [3, 2.0, 74, 1.5],
		[4, 0.0, 76, 0.5], [4, 0.5, 81, 0.5], [4, 1.0, 79, 0.25], [4, 1.25, 81, 0.25], [4, 1.5, 76, 0.5], [4, 2.0, 72, 0.5], [4, 2.5, 76, 1.0], [4, 3.5, 74, 0.5],
		[5, 0.0, 71, 0.5], [5, 0.5, 74, 0.5], [5, 1.0, 79, 0.75], [5, 1.75, 77, 0.25], [5, 2.0, 74, 0.5], [5, 2.5, 71, 0.5], [5, 3.0, 67, 1.0],
		[6, 0.0, 69, 0.5], [6, 0.5, 72, 0.5], [6, 1.0, 77, 0.5], [6, 1.5, 76, 0.25], [6, 1.75, 77, 0.25], [6, 2.0, 81, 1.0], [6, 3.0, 79, 0.5], [6, 3.5, 77, 0.5],
		[7, 0.0, 76, 0.75], [7, 0.75, 74, 0.25], [7, 1.0, 71, 0.5], [7, 1.5, 68, 0.5], [7, 2.0, 64, 1.5],
		[15, 0.0, 76, 0.5], [15, 0.5, 74, 0.5], [15, 1.0, 71, 0.5], [15, 1.5, 68, 0.5], [15, 2.0, 64, 0.5], [15, 2.5, 68, 0.5], [15, 3.0, 71, 0.5], [15, 3.5, 74, 0.5],
	]
	var pan := [[1.0, 1.0, 3.2], [2.0, 0.55, 4.5], [3.0, 0.22, 6.5], [4.02, 0.1, 9.0]]
	for nt in steel:
		_strike(out, at.call(nt[0], nt[1]), nt[2], 0.16, pan, 1.2)
	# Flauta: [compasso, tempo, nota, duração em tempos].
	var flute := [
		[8, 0.0, 81, 1.5], [8, 1.5, 79, 0.5], [8, 2.0, 77, 1.0], [8, 3.0, 76, 0.5], [8, 3.5, 77, 0.5],
		[9, 0.0, 79, 1.5], [9, 1.5, 77, 0.5], [9, 2.0, 74, 1.0], [9, 3.0, 71, 1.0],
		[10, 0.0, 72, 0.5], [10, 0.5, 76, 0.5], [10, 1.0, 79, 1.0], [10, 2.0, 84, 1.5], [10, 3.5, 83, 0.5],
		[11, 0.0, 81, 2.0], [11, 2.0, 76, 1.0], [11, 3.0, 72, 1.0],
		[12, 0.0, 74, 0.5], [12, 0.5, 77, 0.5], [12, 1.0, 81, 1.0], [12, 2.0, 79, 0.5], [12, 2.5, 77, 0.5], [12, 3.0, 74, 1.0],
		[13, 0.0, 76, 0.5], [13, 0.5, 80, 0.5], [13, 1.0, 83, 1.0], [13, 2.0, 86, 0.5], [13, 2.5, 83, 0.5], [13, 3.0, 80, 1.0],
		[14, 0.0, 81, 1.5], [14, 1.5, 76, 0.5], [14, 2.0, 72, 0.5], [14, 2.5, 71, 0.5], [14, 3.0, 69, 1.0],
	]
	for nt in flute:
		_flute(out, rng, at.call(nt[0], nt[1]), nt[3] * beat * 0.95, nt[2], 0.1)
	var peak := 0.0
	for v in out:
		peak = maxf(peak, absf(v))
	for i in out.size():
		out[i] *= 0.85 / maxf(peak, 0.001)
	return _wav(out, true)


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


## Quantas versões de cada som do albatroz existem (albatross_call(0..n-1) e
## albatross_squawk(0..n-1)).
const ALBATROSS_CALLS := 4
const ALBATROSS_SQUAWKS := 3


## Voz de ave grande, por formantes (como se faz voz falada): pulsos da garganta
## passando por três ressonâncias (F1, F2 e F3 em `formants`), o que dá a cor de
## um "aaa" rouco, mais um sopro. Os pulsos tremem de período e de força, e um
## sim, outro não sai mais fraco (`rough`), o que faz o "rrr" gutural. A altura
## vai de f0 a f_peak (aos 35% da nota) e cai até f1; a boca abre junto (os
## formantes sobem um pouco no meio). Soma em `out`.
static func _croak(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, dur: float,
		f0: float, f_peak: float, f1: float, formants: Vector3, rough: float, breath: float, amp: float,
		attack := 0.02, release := 0.12) -> void:
	var i0 := int(start * RATE)
	var n := int(dur * RATE)
	var chest := Svf.new(320.0, 0.7)
	var r1 := Svf.new(formants.x, 5.0)
	var r2 := Svf.new(formants.y, 8.0)
	var r3 := Svf.new(formants.z, 11.0)
	var phase := 0.98
	var jit := 0.0
	var pulse := 0
	var src := 0.0
	var puff := 0.0
	for i in n:
		var j := i0 + i
		if j >= out.size():
			break
		var t := float(i) / n
		var sec := t * dur
		var arch := smoothstep(0.0, 0.35, t) if t < 0.35 else 1.0 - smoothstep(0.35, 1.0, t)
		var f := lerpf(f0, f_peak, smoothstep(0.0, 0.35, t)) if t < 0.35 else lerpf(f_peak, f1, smoothstep(0.35, 1.0, t))
		if i % 32 == 0:
			var open := 0.88 + 0.12 * arch
			r1.tune(formants.x * open, 5.0)
			r2.tune(formants.y * open, 8.0)
			r3.tune(formants.z * (0.95 + 0.05 * arch), 11.0)
		phase += f * (1.0 + jit) / RATE
		var e := 0.0
		if phase >= 1.0:
			phase -= 1.0
			pulse += 1
			jit = rng.randf_range(-1.0, 1.0) * 0.09 * rough
			e = 1.0 + rng.randf_range(-0.4, 0.4) * rough
			if pulse % 2 == 1:
				e *= 1.0 - 0.6 * rough
			puff = e
		# a garganta não solta um estalo seco: o pulso sai arredondado (inclinação
		# de voz), e o sopro vem junto com cada pulso
		src += (e * 6.0 - src) * 0.35
		puff *= 0.993
		var air := rng.randf_range(-1.0, 1.0) * breath * (0.35 + puff)
		var x := src + air
		# um passa-baixa largo traz o grave da voz (o peito da ave), sem realçar o F1
		chest.step(x)
		var v := chest.low * 0.4 + r1.step(x) + r2.step(x) * 0.55 + r3.step(x) * 0.28
		var env := smoothstep(0.0, attack, sec) * (1.0 - smoothstep(dur - release, dur, sec)) * (1.0 - 0.25 * t)
		out[j] += v * env * amp


## Bico batendo: uma matraca seca ("tá-tá-tá-tá"), cada batida um estalo curto
## de osso. `rate` batidas por segundo; a força cresce e some.
static func _bill_clap(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, dur: float,
		rate: float, amp: float) -> void:
	var crack := Svf.new(2300.0, 2.0)
	var bone := rng.randf_range(950.0, 1250.0)
	var clacks: Array[Vector2] = []
	var t := 0.0
	while t < dur:
		var x := t / dur
		clacks.append(Vector2(start + t, amp * sin(PI * minf(x * 1.3, 1.0)) * rng.randf_range(0.75, 1.0) + 0.05))
		t += (1.0 / rate) * rng.randf_range(0.88, 1.12)
	var i0 := int(start * RATE)
	var i1 := mini(int((start + dur + 0.05) * RATE), out.size())
	var c := 0
	for j in range(i0, i1):
		var sec := float(j) / RATE
		while c < clacks.size() - 1 and sec >= clacks[c + 1].x:
			c += 1
		var hit := 0.0
		var ring := 0.0
		for k in [c - 1, c]:
			if k < 0:
				continue
			var dt := sec - clacks[k].x
			if dt < 0.0 or dt > 0.03:
				continue
			hit += clacks[k].y * rng.randf_range(-1.0, 1.0) * exp(-dt / 0.0007)
			ring += clacks[k].y * sin(TAU * bone * dt) * exp(-dt / 0.003)
		out[j] += crack.step(hit) * 1.4 + ring * 0.35


## Asas batendo: "fum-fum-fum", sopros graves de pena; `beats` batidas a partir
## de `start`, cada vez mais fracas (a ave indo embora).
static func _wing_flaps(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, beats: int,
		interval: float, amp: float) -> void:
	var lp := Svf.new(rng.randf_range(450.0, 650.0), 0.7)
	var i0 := int(start * RATE)
	var i1 := mini(int((start + beats * interval + 0.1) * RATE), out.size())
	for j in range(i0, i1):
		var sec := float(j) / RATE - start
		var k := int(sec / interval)
		var x := fmod(sec, interval) / (interval * 0.75)
		var env := pow(sin(PI * minf(x, 1.0)), 2.0) * pow(0.62, k) if k < beats else 0.0
		lp.step(rng.randf_range(-1.0, 1.0))
		out[j] += (lp.low * 1.6 + lp.high * 0.08) * env * amp


## Volume pela janela de 0,3 s mais forte (não pelo pico, que num som rouco é
## um pulso solto), com os picos arredondados. Com hear_hz, mede só o que fica
## acima dessa frequência (o grave fundo quase não se ouve, e num som com tambor
## ele tomaria a medida toda, deixando o resto baixinho).
static func _level_wav(out: PackedFloat32Array, rms: float, hear_hz := 0.0) -> AudioStreamWAV:
	var heard := out
	if hear_hz > 0.0:
		heard = out.duplicate()
		var hp := Svf.new(hear_hz, 0.7)
		for i in heard.size():
			hp.step(heard[i])
			heard[i] = hp.high
	var win := int(0.3 * RATE)
	var best := 0.0
	var start := 0
	while start < out.size():
		var e := 0.0
		for i in range(start, mini(start + win, out.size())):
			e += heard[i] * heard[i]
		best = maxf(best, e / win)
		start += int(win / 6.0)
	var gain := rms / maxf(sqrt(best), 0.0001)
	for i in out.size():
		out[i] = tanh(out[i] * gain * 1.1) / 1.1
	return _wav(out, false)


## Albatroz-de-sobrancelha-negra chamando (rondando o farol, indo buscar graveto):
## voz grave, rouca e gutural, meio zurro, e às vezes o bico batendo, como eles
## fazem perto do ninho. Quatro versões.
static func albatross_call(variant := 0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + variant * 13
	var fm := Vector3(rng.randf_range(680.0, 820.0), rng.randf_range(1350.0, 1550.0), rng.randf_range(2500.0, 2800.0))
	var out: PackedFloat32Array
	match variant % ALBATROSS_CALLS:
		0:  # "rõ-rõ-rõ-ráaaarr": grunhidos e um zurro comprido
			out = _buffer(1.15)
			var t := 0.0
			for k in 3:
				_croak(out, rng, t, 0.1, 125.0, 150.0, 120.0, fm * 0.9, 0.95, 0.5, 0.6 + 0.1 * k, 0.012, 0.04)
				t += rng.randf_range(0.13, 0.16)
			_croak(out, rng, t + 0.03, 0.62, 140.0, 225.0, 135.0, fm, 0.75, 0.45, 1.0, 0.04, 0.2)
		1:  # "kráa... kráaa": duas grasnadas roucas
			out = _buffer(0.85)
			_croak(out, rng, 0.0, 0.28, 165.0, 215.0, 150.0, fm * 1.05, 0.85, 0.6, 0.9, 0.015, 0.08)
			_croak(out, rng, 0.38, 0.36, 160.0, 205.0, 135.0, fm, 0.9, 0.6, 1.0, 0.015, 0.12)
		2:  # bico batendo e um gemido baixo
			out = _buffer(1.05)
			_bill_clap(out, rng, 0.0, rng.randf_range(0.42, 0.55), rng.randf_range(15.0, 19.0), 1.0)
			_croak(out, rng, 0.58, 0.4, 115.0, 145.0, 100.0, fm * 0.85, 0.9, 0.5, 0.75, 0.05, 0.15)
		_:  # "ã-ã-ã-ã-ããh": grunhidos acelerando
			out = _buffer(1.0)
			var t := 0.0
			var gap := 0.17
			for k in 5:
				var last := k == 4
				_croak(out, rng, t, 0.3 if last else 0.08, 135.0 + k * 6.0, 160.0 + k * 10.0, 130.0,
					fm * (0.9 + 0.025 * k), 0.85, 0.5, 0.55 + 0.1 * k, 0.01, 0.12 if last else 0.03)
				t += gap
				gap *= 0.85
	return _level_wav(out, 0.19)


## Albatroz atingido pela pedra: um "KRÁÁ!" assustado, rasgado e mais agudo, e
## as asas batendo com força quando ele foge. Três versões.
static func albatross_squawk(variant := 0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4200 + variant * 19
	var out := _buffer(0.75)
	var fm := Vector3(rng.randf_range(900.0, 1050.0), rng.randf_range(1750.0, 2000.0), rng.randf_range(2800.0, 3100.0))
	var f0 := rng.randf_range(270.0, 320.0)
	_croak(out, rng, 0.0, rng.randf_range(0.26, 0.32), f0, f0 * 1.45, f0 * 1.05, fm, 1.0, 0.9, 1.0, 0.005, 0.1)
	if variant % 2 == 1:  # um segundo grito, mais curto
		_croak(out, rng, 0.36, 0.14, f0 * 1.1, f0 * 1.3, f0, fm, 1.0, 0.9, 0.55, 0.005, 0.06)
	_wing_flaps(out, rng, rng.randf_range(0.06, 0.1), 4, rng.randf_range(0.13, 0.16), 0.5)
	return _level_wav(out, 0.16)


## Quantas versões do rugido do Albatroz Mestre existem (albatross_master_roar(0..n-1)).
const MASTER_ROARS := 2


## Rugido do Albatroz Mestre, o chefe da 3ª onda: a mesma voz rouca dos outros,
## mas bem mais grave e comprida, com uma segunda voz uma oitava abaixo (o peito
## enorme) e o bico batendo pesado no fim. Usado quando ele chama rondando o
## farol e quando fica furioso.
static func albatross_master_roar(variant := 0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant * 23
	var out := _buffer(1.9)
	_master_roar(out, rng, 0.0, variant)
	return _level_wav(out, 0.16)


static func _master_roar(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, variant: int) -> void:
	var fm := Vector3(rng.randf_range(560.0, 620.0), rng.randf_range(1150.0, 1250.0), rng.randf_range(2250.0, 2450.0))
	var t := start
	if variant % 2 == 1:  # "KRÔ-KRÔ-" antes do rugido
		for k in 2:
			_croak(out, rng, t, 0.13, 95.0, 118.0, 92.0, fm * 0.92, 1.0, 0.55, 0.8, 0.01, 0.05)
			_croak(out, rng, t, 0.13, 47.5, 59.0, 46.0, fm * 0.7, 1.0, 0.3, 0.45, 0.01, 0.05)
			t += 0.2
	var dur := 1.15 if variant % 2 == 0 else 0.95
	_croak(out, rng, t, dur, 88.0, 150.0, 82.0, fm, 1.0, 0.6, 1.0, 0.06, 0.3)
	_croak(out, rng, t, dur, 44.0, 75.0, 41.0, fm * 0.72, 1.0, 0.35, 0.6, 0.08, 0.3)
	_bill_clap(out, rng, t + dur - 0.05, 0.4, 13.0, 0.75)


## Metais graves (para a chegada do chefe): dente de serra em duas vozes um
## pouco desafinadas, com o brilho (passa-baixa) abrindo no ataque e fechando.
static func _brass(out: PackedFloat32Array, start: float, dur: float, midi: float, amp: float) -> void:
	var i0 := int(start * RATE)
	var n := mini(int((dur + 0.4) * RATE), out.size() - i0)
	var f := _hz(midi)
	var tone := Svf.new(400.0, 0.9)
	var ph_a := 0.0
	var ph_b := 0.37
	var inc_a := f * 0.996 / RATE
	var inc_b := f * 1.004 / RATE
	for i in n:
		var sec := float(i) / RATE
		if i % 32 == 0:
			tone.tune(450.0 + 2200.0 * smoothstep(0.0, 0.08, sec) * exp(-sec * 1.4), 0.9)
		ph_a = fmod(ph_a + inc_a, 1.0)
		ph_b = fmod(ph_b + inc_b, 1.0)
		tone.step(ph_a + ph_b - 1.0)
		var env := smoothstep(0.0, 0.04, sec) * (1.0 - smoothstep(dur, dur + 0.4, sec))
		out[i0 + i] += tone.low * env * amp


## Tambor grave (bumbo de guerra): o "tum" caindo de 120 para 58 Hz, com o
## segundo harmônico (para soar até em caixinha de som pequena) e a pele batida
## (ruído abafado) no começo.
static func _war_drum(out: PackedFloat32Array, rng: RandomNumberGenerator, start: float, amp: float) -> void:
	var i0 := int(start * RATE)
	var n := mini(int(1.1 * RATE), out.size() - i0)
	var ph := 0.0
	var skin := Svf.new(260.0, 0.8)
	var knock := Svf.new(520.0, 1.2)
	for i in n:
		var sec := float(i) / RATE
		ph += TAU * lerpf(58.0, 120.0, exp(-sec * 14.0)) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		skin.step(noise)
		var body := (sin(ph) + 0.5 * sin(2.0 * ph) + 0.2 * sin(3.0 * ph)) * exp(-sec * 3.6) * minf(sec / 0.003, 1.0)
		out[i0 + i] += (body * 0.25 + skin.low * 1.4 * exp(-sec * 16.0) + knock.step(noise) * 2.2 * exp(-sec * 22.0)) * amp


## Chegada do Albatroz Mestre: "tum... tum... TUUUM" num tambor de guerra, metais
## graves e tensos (lá com mi bemol, o trítono, na região do violoncelo) e, por cima, o rugido dele. Bem
## mais forte que os outros sons da missão, para avisar que é o chefe.
static func albatross_master_arrival() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4500
	var out := _buffer(2.9)
	# o tambor fica bem por baixo do rugido (mais alto, ele tomava o som todo)
	_war_drum(out, rng, 0.0, 0.28)
	_war_drum(out, rng, 0.34, 0.3)
	_war_drum(out, rng, 0.68, 0.38)
	for m in [45.0, 51.0, 57.0]:
		_brass(out, 0.68, 1.6, m, 0.3 if m == 45.0 else 0.22)
	var roar := _buffer(2.0)
	_master_roar(roar, rng, 0.0, 0)
	var at := int(0.95 * RATE)
	for i in mini(roar.size(), out.size() - at):
		out[at + i] += roar[i] * 1.3
	return _level_wav(out, 0.15, 250.0)


## Cebola latindo: "au-au", dois latidos curtos de cachorro médio, o segundo
## um pouco mais grave, com um sopro rouco por baixo.
static func dog_bark() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var out := _buffer(0.5)
	_bird_note(out, rng, 0.0, 0.15, 470.0, 340.0, 1000.0, 750.0, 0.7, 0.3, 1.0, 0.006)
	_bird_note(out, rng, 0.012, 0.11, 235.0, 175.0, 520.0, 300.0, 0.5, 0.15, 0.45, 0.006)
	_bird_note(out, rng, 0.24, 0.17, 430.0, 300.0, 950.0, 700.0, 0.7, 0.3, 0.9, 0.006)
	_bird_note(out, rng, 0.252, 0.12, 215.0, 160.0, 500.0, 300.0, 0.5, 0.15, 0.4, 0.006)
	return _bird_wav(out, 0.8)


## Charlotte fazendo festa: latidinhos agudos e curtos ("ai! ai-ai!") de
## cachorro feliz, bem mais finos que o "au-au" do Cebola. Cada variante tem
## outro ritmo e algumas terminam num choramingo de alegria subindo.
static func dog_yip(variant := 0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 610 + variant * 13
	var out := _buffer(1.0)
	var t := 0.0
	for k in 2 + variant % 2:
		var up := rng.randf_range(0.94, 1.1)
		_bird_note(out, rng, t, 0.085, 820.0 * up, 600.0 * up, 1700.0, 1000.0, 0.35, 0.12, 1.0 - k * 0.12, 0.004)
		_bird_note(out, rng, t + 0.006, 0.065, 410.0 * up, 320.0 * up, 850.0, 450.0, 0.4, 0.1, 0.35, 0.004)
		t += rng.randf_range(0.13, 0.19)
	if variant % 2 == 0:
		_bird_note(out, rng, t + 0.04, 0.32, 640.0, 940.0, 1300.0, 600.0, 0.1, 0.05, 0.35, 0.05)
	return _bird_wav(out, 0.75)


## Filtro de estado variável (a forma "TPT", estável em qualquer frequência, que
## pode mudar de afinação a cada amostra). step() devolve o passa-banda com ganho
## 1 no centro; low e high ficam guardados depois de cada passo.
class Svf:
	const SR := 22050.0
	var low := 0.0
	var high := 0.0
	var _k := 1.0
	var _a1 := 0.0
	var _a2 := 0.0
	var _a3 := 0.0
	var _ic1 := 0.0
	var _ic2 := 0.0

	func _init(hz: float, q: float) -> void:
		tune(hz, q)

	func tune(hz: float, q: float) -> void:
		var g := tan(PI * minf(hz, SR * 0.45) / SR)
		_k = 1.0 / q
		_a1 = 1.0 / (1.0 + g * (g + _k))
		_a2 = g * _a1
		_a3 = g * _a2

	func step(x: float) -> float:
		var v3 := x - _ic2
		var v1 := _a1 * _ic1 + _a2 * v3
		var v2 := _ic2 + _a2 * _ic1 + _a3 * v3
		_ic1 = 2.0 * v1 - _ic1
		_ic2 = 2.0 * v2 - _ic2
		low = v2
		high = x - _k * v1 - v2
		return v1 * _k


## Quantas versões do tiro do estilingue existem (slingshot_snap(0..n-1)).
const SLINGSHOT_VARIANTS := 5


## Estilingue soltando, imitando o de verdade em vez de um tom: o elástico
## estala na forquilha (um "tlac" seco, de borracha batendo em madeira), quica
## mais umas vezes de leve enquanto treme ("fwap", o tremor grave da borracha) e
## a pedra sai com um "fft" baixinho que vai sumindo. A forquilha ressoa como
## madeira (notas desafinadas entre si, que morrem rápido) e a varanda devolve um
## eco curtinho. Cada variante (variant) tem as batidas, a madeira e o tremor um
## pouco diferentes, para os tiros não soarem todos iguais.
static func slingshot_snap(variant := 0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4300 + variant * 17
	var out := _buffer(0.5)
	var n := out.size()

	# as batidas do elástico: a primeira forte, depois quiques cada vez mais fracos
	var hits: Array[Vector2] = [Vector2(0.0, 1.0)]
	var at := rng.randf_range(0.009, 0.013)
	var amp := rng.randf_range(0.32, 0.45)
	for k in 3:
		hits.append(Vector2(at, amp))
		at += rng.randf_range(0.010, 0.017)
		amp *= rng.randf_range(0.4, 0.6)
	# a madeira da forquilha: três modos desafinados que morrem logo (a mão
	# segurando abafa; mais longos, viram um "tonc" de xilofone)
	var woods := [
		Vector3(rng.randf_range(560.0, 700.0), 0.010, 0.45),
		Vector3(rng.randf_range(1300.0, 1550.0), 0.006, 0.3),
		Vector3(rng.randf_range(2200.0, 2600.0), 0.004, 0.2),
	]
	var crack := Svf.new(rng.randf_range(2300.0, 3200.0), 1.3)  # o estalo
	var thump := Svf.new(rng.randf_range(120.0, 160.0), 4.0)    # o baque grave
	var rubber := Svf.new(380.0, 0.8)                           # o "fwap"
	var air := Svf.new(2400.0, 1.2)                             # a pedra saindo
	var flutter := rng.randf_range(38.0, 52.0)  # o elástico tremendo, por segundo
	var tumble := rng.randf_range(18.0, 30.0)   # a pedra girando
	var air_start := rng.randf_range(0.004, 0.008)
	var air_gain := rng.randf_range(0.16, 0.24)

	for i in n:
		var sec := float(i) / RATE
		var hit := 0.0
		var wood := 0.0
		for h in hits:
			var dt := sec - h.x
			if dt < 0.0 or dt > 0.06:
				continue
			hit += h.y * rng.randf_range(-1.0, 1.0) * exp(-dt / 0.0012)
			for w in woods:
				wood += h.y * w.z * sin(TAU * w.x * dt) * exp(-dt / w.y)
		var noise := rng.randf_range(-1.0, 1.0)
		var s := crack.step(hit) * 1.1 + hit * 0.2 + wood * 0.45
		s += thump.step(hit) * 1.4
		rubber.step(noise)
		s += rubber.low * pow(absf(sin(PI * flutter * sec)), 3.0) * exp(-sec / 0.045) * minf(sec / 0.002, 1.0) * 1.3
		var ad := sec - air_start
		if ad > 0.0:
			if i % 16 == 0:
				air.tune(850.0 + 1900.0 * exp(-ad / 0.12), 1.2)
			s += air.step(noise) * air_gain * (1.0 - exp(-ad / 0.012)) * exp(-ad / 0.1) \
				* (1.0 + 0.25 * sin(TAU * tumble * sec))
		out[i] = s

	# eco curtinho da varanda (abafado) e um passa-baixa leve no fim, para a
	# borda digital do ruído não chiar
	var dry := out.duplicate()
	var d1 := int(rng.randf_range(0.009, 0.013) * RATE)
	var d2 := int(rng.randf_range(0.019, 0.027) * RATE)
	var e1 := 0.0
	var e2 := 0.0
	var lp := 0.0
	for i in n:
		e1 += ((dry[i - d1] if i >= d1 else 0.0) - e1) * 0.35
		e2 += ((dry[i - d2] if i >= d2 else 0.0) - e2) * 0.25
		lp += (dry[i] + e1 * 0.22 + e2 * 0.12 - lp) * 0.75
		out[i] = lp
	# volume pela energia dos primeiros 150 ms (pelo pico, que é um grão de ruído
	# do estalo, as versões saíam até 5 dB diferentes); o estalo que passar do
	# limite é arredondado (tanh), como um microfone saturando de leve
	var energy := 0.0
	var span := int(0.15 * RATE)
	for i in span:
		energy += out[i] * out[i]
	var gain := 0.09 / maxf(sqrt(energy / span), 0.0001)
	for i in n:
		out[i] = tanh(out[i] * gain * 1.1) / 1.1
	return _wav(out, false)


## Pedra acertando: um "poc" abafado com penas chiando.
static func stone_hit() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var out := _buffer(0.4)
	var ph := 0.0
	var lp := 0.0
	for i in out.size():
		var sec := float(i) / RATE
		ph += TAU * lerpf(140.0, 320.0, exp(-sec * 50.0)) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.3
		out[i] = (sin(ph) * exp(-sec * 30.0) + lp * exp(-sec * 9.0) * 0.5) * minf(sec / 0.001, 1.0)
	return _bird_wav(out, 0.8)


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
