extends RefCounted
## Sons gerados por código (sem arquivos de áudio): mar, respingo, sininho,
## canto da sereia e os cantos dos pássaros.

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


## Passo na areia: um chiado curto e abafado.
static func step() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := int(0.16 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / n
		low += (rng.randf() * 2.0 - 1.0 - low) * 0.3
		out[i] = low * pow(1.0 - t, 3.0) * minf(t * 25.0, 1.0)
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
