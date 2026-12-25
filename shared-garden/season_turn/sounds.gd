extends RefCounted
## The garden sounds, made by the code below from sine waves and noise: no recorded or
## third-party audio. Soil, water, bees and a chime.

const RATE := 22050


static func build(event: StringName) -> AudioStreamWAV:
	match event:
		&"tap":  # a small wooden tick
			return _wav(_mix(_noise(0.045, 0.5, 190.0, 6), _tone(0.045, 1100.0, 820.0, 90.0), 0.7), 0.2)
		&"plant":  # the pot meets the soil: a thump, the grit, and a drop of water
			var pat := _mix(_tone(0.3, 140.0, 62.0, 22.0), _flutter(_noise(0.3, 0.3, 26.0, 1), 57.0), 0.9)
			_add(pat, _tone(0.1, 480.0, 900.0, 34.0), 0.13, 0.22)
			return _wav(pat, 0.62)
		&"undo":
			return _wav(_tone(0.11, 520.0, 320.0, 22.0), 0.3)
		&"mint":  # leaves rustling as it creeps
			return _wav(_mix(_flutter(_noise(0.5, 0.45, 3.0, 2), 17.0), _tone(0.5, 240.0, 420.0, 6.0), 0.35), 0.35)
		&"shade":  # a soft low hush
			return _wav(_swell(_noise(0.45, 0.05, 0.0, 3)), 0.4)
		&"wither":
			return _wav(_mix(_tone(0.4, 310.0, 130.0, 7.0), _flutter(_noise(0.4, 0.6, 8.0, 4), 41.0), 0.4), 0.45)
		&"bloom":  # three drops of water
			var drops := _silence(0.34)
			_add(drops, _tone(0.09, 620.0, 1150.0, 30.0), 0.0)
			_add(drops, _tone(0.09, 740.0, 1350.0, 30.0), 0.09)
			_add(drops, _tone(0.12, 880.0, 1600.0, 26.0), 0.2)
			return _wav(drops, 0.45)
		&"bee":
			return _wav(_swell(_flutter(_buzz(0.55, 205.0), 27.0)), 0.18)
		&"score":
			return _wav(_tone(0.1, 880.0, 990.0, 35.0), 0.3)
		&"season":  # two struck notes, a fifth apart
			var chime := _silence(1.4)
			_add(chime, _bell(1.2, 392.0), 0.0)
			_add(chime, _bell(1.2, 587.33), 0.17, 0.7)
			return _wav(chime, 0.5)
		&"win":
			var up := _silence(1.5)
			var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
			for i in notes.size():
				_add(up, _bell(0.9, notes[i]), 0.14 * i)
			return _wav(up, 0.55)
		&"lose":
			var down := _silence(1.2)
			_add(down, _bell(0.8, 440.0), 0.0)
			_add(down, _bell(0.9, 329.63), 0.25)
			return _wav(down, 0.4)
	return null


static func _silence(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## A sine gliding from one pitch to another, dying away.
static func _tone(seconds: float, from_hz: float, to_hz: float, decay: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(from_hz, to_hz, t / seconds) / RATE
		out[i] = sin(phase) * exp(-decay * t)
	return out


## Noise, muffled more the smaller `open` is. The same seed always gives the same sound.
static func _noise(seconds: float, open: float, decay: float, random_seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var out := _silence(seconds)
	var held := 0.0
	for i in out.size():
		held += (rng.randf_range(-1.0, 1.0) - held) * open
		out[i] = held * exp(-decay * float(i) / RATE)
	return out


static func _buzz(seconds: float, hz: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	var phase := 0.0
	for i in out.size():
		phase += TAU * hz * (1.0 + 0.03 * sin(TAU * 7.0 * i / RATE)) / RATE
		out[i] = sin(phase) + 0.5 * sin(2.0 * phase) + 0.33 * sin(3.0 * phase) + 0.2 * sin(5.0 * phase)
	return out


static func _bell(seconds: float, hz: float) -> PackedFloat32Array:
	var out := _silence(seconds)
	for partial in [[1.0, 1.0, 3.5], [2.0, 0.45, 5.0], [2.76, 0.25, 7.0], [5.4, 0.1, 11.0]]:
		var ratio: float = partial[0]
		var level: float = partial[1]
		var decay: float = partial[2]
		for i in out.size():
			var t := float(i) / RATE
			out[i] += level * sin(TAU * hz * ratio * t) * exp(-decay * t)
	return out


static func _flutter(samples: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	for i in samples.size():
		samples[i] *= 0.6 + 0.4 * sin(TAU * hz * i / RATE)
	return samples


static func _swell(samples: PackedFloat32Array) -> PackedFloat32Array:
	for i in samples.size():
		samples[i] *= sin(PI * i / samples.size())
	return samples


static func _mix(a: PackedFloat32Array, b: PackedFloat32Array, b_level: float = 1.0) -> PackedFloat32Array:
	if b.size() > a.size():
		a.resize(b.size())
	for i in b.size():
		a[i] += b[i] * b_level
	return a


static func _add(into: PackedFloat32Array, part: PackedFloat32Array, at_seconds: float,
		level: float = 1.0) -> void:
	var start := int(at_seconds * RATE)
	for i in mini(part.size(), into.size() - start):
		into[start + i] += part[i] * level


## 16-bit mono, the loudest sample at `level`, with the edges eased so nothing clicks.
static func _wav(samples: PackedFloat32Array, level: float) -> AudioStreamWAV:
	var peak := 0.0001
	for v in samples:
		peak = maxf(peak, absf(v))
	var ease_in := int(0.004 * RATE)
	var ease_out := int(0.02 * RATE)
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var edge := minf(1.0, minf(float(i) / ease_in, float(samples.size() - 1 - i) / ease_out))
		data.encode_s16(i * 2, int(samples[i] / peak * level * edge * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
