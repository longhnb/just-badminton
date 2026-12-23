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
	d["bam"] = _wav(0.35, func(t, dd): return (sin(TAU * (180.0 + 1400.0 * t) * t) * 0.5 + rng.randf_range(-0.3, 0.3)) * exp(-9.0 * t) * 0.8)
	d["land"] = _wav(0.1, func(t, _d): return (sin(TAU * 95.0 * t) * 0.8 + rng.randf_range(-0.3, 0.3)) * exp(-45.0 * t) * 0.55)
	d["toss"] = _wav(0.08, func(t, dd): return sin(TAU * (700.0 + 500.0 * t / dd) * t) * (1.0 - t / dd) * 0.28)
	d["dive"] = _wav(0.22, func(t, _d): return rng.randf_range(-0.5, 0.5) * exp(-9.0 * t) * 0.45)
	d["net"] = _wav(0.2, func(t, _d): return (sin(TAU * 210.0 * t) * 0.6 + rng.randf_range(-0.4, 0.4)) * exp(-24.0 * t) * 0.7)
	d["floor"] = _wav(0.14, func(t, _d): return (sin(TAU * 480.0 * t) * 0.4 + rng.randf_range(-0.3, 0.3)) * exp(-30.0 * t) * 0.5)
	d["point"] = _wav(0.5, func(t, _d): return (sin(TAU * 660.0 * t) * (1.0 if t < 0.16 else 0.0) + sin(TAU * 880.0 * t) * (1.0 if t >= 0.16 else 0.0)) * exp(-5.0 * fmod(t, 0.16)) * 0.35)
	d["lose"] = _wav(0.5, func(t, _d): return (sin(TAU * 330.0 * t) * (1.0 if t < 0.16 else 0.0) + sin(TAU * 250.0 * t) * (1.0 if t >= 0.16 else 0.0)) * exp(-5.0 * fmod(t, 0.16)) * 0.3)
	d["tick"] = _wav(0.05, func(t, _d): return sin(TAU * 1500.0 * t) * exp(-80.0 * t) * 0.3)
	return d
