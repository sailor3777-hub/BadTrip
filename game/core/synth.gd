extends RefCounted
## Звуки, собранные кодом, без внешних файлов.

const RATE := 44100


## Выстрел: резкий щелчок, шум с уходящими верхами и низкий удар.
## p меняет характер: bright яркость, low низ, body и tail длина грохота, thump толчок, drive напор.
static func shot(p := {}) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = p.get("seed", 92)
	var bright: float = p.get("bright", 0.75)
	var base: float = p.get("low", 46.0)
	var sweep_hz: float = p.get("sweep", 190.0)
	var body_k: float = p.get("body", 26.0)
	var tail: float = p.get("tail", 8.0)
	var thump_k: float = p.get("thump", 17.0)
	var drive: float = p.get("drive", 1.8)
	var out := PackedFloat32Array()
	out.resize(int(RATE * float(p.get("len", 0.55))))
	var low := 0.0
	var low2 := 0.0
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var k := 0.04 + bright * exp(-t * 38.0)
		low += (noise - low) * k
		low2 += (low - low2) * minf(k * 1.6, 1.0)
		phase += TAU * (base + sweep_hz * exp(-t * 30.0)) / RATE
		var body := low2 * (2.2 * exp(-t * body_k) + 0.55 * exp(-t * tail))
		var thump := sin(phase) * 1.1 * exp(-t * thump_k)
		var crack := noise * exp(-t * 700.0)
		out[i] = tanh((body + thump + crack) * drive) * 0.9
	return _wav(out)


## Металлический щелчок. times: моменты ударов в секундах.
static func clicks(times: Array, freq: float, ring: float, loud: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq)
	var out := PackedFloat32Array()
	out.resize(int(RATE * (float(times[-1]) + 0.12)))
	for start: float in times:
		for i in range(int(start * RATE), out.size()):
			var t := float(i) / RATE - start
			var tone := sin(TAU * freq * t) + 0.6 * sin(TAU * freq * 1.73 * t) + 0.35 * sin(TAU * freq * 2.91 * t)
			out[i] += (rng.randf_range(-1.0, 1.0) * exp(-t * 420.0) + tone * 0.3 * exp(-t * ring)) * loud
	return _wav(out)


## Глухой выстрел энергией: мягкий низкий толчок и выдох воздуха. Без писка: выше 1.5 кГц почти пусто.
static func thud() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.3))
	var phase := 0.0
	var a := 0.0
	var b := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * (62.0 + 170.0 * exp(-t * 26.0)) / RATE
		var k := 0.02 + 0.09 * exp(-t * 30.0)
		a += (rng.randf_range(-1.0, 1.0) - a) * k
		b += (a - b) * k
		var body := (sin(phase) + 0.22 * sin(phase * 2.0)) * exp(-t * 15.0)
		out[i] = tanh((body + b * 5.0 * exp(-t * 12.0)) * 1.2) * minf(t / 0.004, 1.0) * 0.8
	return _wav(out)


## Предупреждение перед очередью: тихий низкий гул, который набирает силу.
static func hum(dur: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(RATE * dur))
	var phase := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		phase += TAU * lerpf(85.0, 170.0, k * k) / RATE
		var pulse := 0.7 + 0.3 * sin(TAU * lerpf(9.0, 22.0, k) * k * dur)
		out[i] = (sin(phase) + 0.5 * sin(phase * 2.0) + 0.25 * sin(phase * 3.0)) * k * pulse * 0.5
	return _wav(out)


## Тон, скользящий от f0 к f1, с примесью шума: голоса врагов, заряды, сигналы.
static func sweep(f0: float, f1: float, dur: float, noise: float, decay: float, loud: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 + f1)
	var out := PackedFloat32Array()
	out.resize(int(RATE * dur))
	var phase := 0.0
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var k := t / dur
		phase += TAU * f0 * pow(f1 / f0, k) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.3
		var tone := sin(phase) + 0.45 * sin(phase * 2.01) + 0.25 * sin(phase * 3.02)
		out[i] = tanh((tone * (1.0 - noise) + low * 2.0 * noise) * 1.4) * exp(-t * decay) * minf(t / 0.006, 1.0) * loud * 0.8
	return _wav(out)


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var fade := 600
	for i in samples.size():
		var k := minf(float(samples.size() - i) / fade, 1.0)
		data.encode_s16(i * 2, int(clampf(samples[i] * k, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
