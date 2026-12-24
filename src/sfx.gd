extends RefCounted
## Procedural sound effects (no asset files -> tiny web build).
const RATE := 22050

static func _wav(dur: float, fn: Callable) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var s := clampf(fn.call(t, dur), -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

static func build() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var d := {}
	d["hit_soft"] = _wav(0.12, func(t, _d): return (sin(TAU * 1250.0 * t) * 0.5 + rng.randf_range(-0.5, 0.5)) * exp(-48.0 * t) * 0.7)
	d["hit"] = _wav(0.16, func(t, _d): return (sin(TAU * 1700.0 * t) * 0.45 + sin(TAU * 260.0 * t) * 0.5 + rng.randf_range(-0.5, 0.5)) * exp(-38.0 * t))
	d["smash"] = _wav(0.30, func(t, _d): return (sin(TAU * (2300.0 - 900.0 * t) * t) * 0.5 + sin(TAU * 150.0 * t) * 0.7 + rng.randf_range(-0.6, 0.6)) * exp(-22.0 * t))
	d["jump"] = _wav(0.14, func(t, dd): return sin(TAU * (260.0 + 900.0 * t) * t) * (1.0 - t / dd) * 0.35)
	d["land"] = _wav(0.1, func(t, _d): return (sin(TAU * 95.0 * t) * 0.8 + rng.randf_range(-0.3, 0.3)) * exp(-45.0 * t) * 0.55)
	d["toss"] = _wav(0.08, func(t, dd): return sin(TAU * (700.0 + 500.0 * t / dd) * t) * (1.0 - t / dd) * 0.28)
	d["net"] = _wav(0.2, func(t, _d): return (sin(TAU * 210.0 * t) * 0.6 + rng.randf_range(-0.4, 0.4)) * exp(-24.0 * t) * 0.7)
	d["floor"] = _wav(0.14, func(t, _d): return (sin(TAU * 480.0 * t) * 0.4 + rng.randf_range(-0.3, 0.3)) * exp(-30.0 * t) * 0.5)
	d["point"] = _wav(0.5, func(t, _d): return (sin(TAU * 660.0 * t) * (1.0 if t < 0.16 else 0.0) + sin(TAU * 880.0 * t) * (1.0 if t >= 0.16 else 0.0)) * exp(-5.0 * fmod(t, 0.16)) * 0.35)
	d["lose"] = _wav(0.5, func(t, _d): return (sin(TAU * 330.0 * t) * (1.0 if t < 0.16 else 0.0) + sin(TAU * 250.0 * t) * (1.0 if t >= 0.16 else 0.0)) * exp(-5.0 * fmod(t, 0.16)) * 0.3)
	d["tick"] = _wav(0.05, func(t, _d): return sin(TAU * 1500.0 * t) * exp(-80.0 * t) * 0.3)
	# the string bed: a ringing ping off the sweet spot, a dead knock off the frame
	d["hit_sweet"] = _wav(0.2, func(t, _d): return (sin(TAU * 2100.0 * t) * 0.45 + sin(TAU * 3400.0 * t) * 0.25) * exp(-30.0 * t) + rng.randf_range(-0.5, 0.5) * exp(-200.0 * t) + sin(TAU * 300.0 * t) * 0.35 * exp(-40.0 * t))
	# lambdas capture by value: filter and oscillator state live in arrays
	var thud := [0.0]
	d["hit_dull"] = _wav(0.1, func(t, _d):
		thud[0] = lerpf(thud[0], rng.randf_range(-1.0, 1.0), 0.15)
		return (sin(TAU * 750.0 * t) * 0.45 + sin(TAU * 180.0 * t) * 0.4 + thud[0]) * exp(-55.0 * t) * 0.8)
	var air := [0.0]
	d["whiff"] = _wav(0.14, func(t, dd):
		air[0] = lerpf(air[0], rng.randf_range(-1.0, 1.0), 0.25)
		return air[0] * sin(PI * t / dd) * 0.8)
	var phase := [0.0]
	d["squeak"] = _wav(0.09, func(t, dd):
		var hz: float = lerpf(2800.0, 3600.0, t / 0.03) if t < 0.03 else lerpf(3600.0, 2400.0, (t - 0.03) / (dd - 0.03))
		phase[0] += TAU * hz / RATE
		return sin(phase[0]) * sqrt(sin(PI * t / dd)) * (0.8 + 0.2 * sin(TAU * 180.0 * t)) * 0.35)
	var band := [0.0, 0.0]
	d["crowd_cheer"] = _wav(0.75, func(t, dd):
		var noise := rng.randf_range(-1.0, 1.0)
		band[0] = lerpf(band[0], noise, 0.35)
		band[1] = lerpf(band[1], noise, 0.06)
		var swell := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.35, dd, t))
		return (band[0] - band[1]) * swell * (0.8 + 0.2 * sin(TAU * 7.0 * t)) * 1.1)
	return d
