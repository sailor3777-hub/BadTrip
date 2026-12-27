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


## Гермоворота: шипение воздуха, гул привода и лязг в конце хода.
static func door() -> AudioStreamWAV:
	const HZ := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	var out := PackedFloat32Array()
	out.resize(int(HZ * 0.6))
	var low := 0.0
	var slow := 0.0
	var phase := 0.0
	for i in out.size():
		var t := float(i) / HZ
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.5
		slow += (low - slow) * 0.12
		phase += TAU * (70.0 + 60.0 * minf(t / 0.3, 1.0)) / HZ
		var run := minf(t / 0.02, 1.0) * clampf((0.34 - t) / 0.06, 0.0, 1.0)
		out[i] = (low - slow) * 1.1 * minf(t / 0.008, 1.0) * exp(-t * 8.0) + (sin(phase) + 0.4 * sin(phase * 3.0)) * 0.16 * run
	var start := int(HZ * 0.31)
	_ring(out, start, HZ, [[180.0, 0.34, 28.0], [430.0, 0.24, 34.0], [1180.0, 0.14, 45.0], [2300.0, 0.07, 60.0]], 1.0, 1.0, rng)
	for i in range(start, out.size()):
		var t := float(i - start) / HZ
		out[i] += rng.randf_range(-1.0, 1.0) * 0.5 * exp(-t * 300.0)
	for i in out.size():
		out[i] = tanh(out[i]) * 0.8
	return _wav(out, HZ)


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


## Выстрел энергией: низкий толчок, выдох воздуха и короткий сухой хлопок, по которому слышно, откуда стреляли. Без писка: тона выше 1.5 кГц нет, только шум.
static func thud() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.3))
	var phase := 0.0
	var a := 0.0
	var b := 0.0
	var air := 0.0
	for i in out.size():
		var t := float(i) / RATE
		phase += TAU * (62.0 + 170.0 * exp(-t * 26.0)) / RATE
		var k := 0.02 + 0.09 * exp(-t * 30.0)
		a += (rng.randf_range(-1.0, 1.0) - a) * k
		b += (a - b) * k
		var body := (sin(phase) + 0.22 * sin(phase * 2.0)) * exp(-t * 15.0)
		var snap := rng.randf_range(-1.0, 1.0)
		air += (snap - air) * 0.45
		out[i] = tanh((body + b * 5.0 * exp(-t * 12.0) + air * (1.5 * exp(-t * 60.0) + 0.35 * exp(-t * 15.0))) * 1.2) * minf(t / 0.004, 1.0) * 0.8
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


## Шаги и приземления: поверхность -> варианты. Ботинок о металл: глухой каблук, шорох и звон самой плиты.
static func steps() -> Dictionary:
	# Звон: [частота, громкость, скорость затухания].
	var plates := {
		"deck": {ring = [[290.0, 0.30, 42.0], [512.0, 0.24, 48.0], [1130.0, 0.15, 60.0], [1870.0, 0.08, 75.0]], thump = 0.6, scuff = 0.95},
		"grate": {ring = [[760.0, 0.20, 24.0], [1240.0, 0.18, 28.0], [2130.0, 0.13, 34.0], [3350.0, 0.08, 42.0]], thump = 0.4, scuff = 0.8},
		"container": {ring = [[92.0, 0.65, 13.0], [151.0, 0.40, 16.0], [238.0, 0.26, 21.0], [610.0, 0.14, 38.0], [1320.0, 0.07, 60.0]], thump = 0.5, scuff = 0.8},
		"crate": {ring = [[205.0, 0.34, 60.0], [390.0, 0.24, 70.0], [870.0, 0.10, 90.0]], thump = 0.6, scuff = 1.05},
	}
	var out := {}
	for id: String in plates:
		out["step_" + id] = [_step(plates[id], 1, false), _step(plates[id], 2, false), _step(plates[id], 3, false)]
		out["land_" + id] = [_step(plates[id], 4, true), _step(plates[id], 5, true)]
	return out


static func _step(plate: Dictionary, number: int, heavy: bool) -> AudioStreamWAV:
	const HZ := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + number
	var out := PackedFloat32Array()
	out.resize(int(HZ * (0.5 if heavy else 0.26)))
	# Каблук, потом носок. Приземление: обе ноги почти разом.
	var toe := rng.randf_range(0.012, 0.02) if heavy else rng.randf_range(0.045, 0.065)
	for blow: Array in [[0.0, 1.0], [toe, 0.8 if heavy else 0.45]]:
		var start := int(float(blow[0]) * HZ)
		var force: float = blow[1]
		var slow := 0.7 if heavy else 1.0 # тяжёлый удар гудит дольше и ниже
		_ring(out, start, HZ, plate.ring, force, slow, rng)
		var phase := 0.0
		var low := 0.0
		for i in range(start, out.size()):
			var t := float(i - start) / HZ
			phase += TAU * (58.0 + 70.0 * exp(-t * 60.0)) / HZ
			low += (rng.randf_range(-1.0, 1.0) - low) * 0.28
			var rise := minf(t / 0.0015, 1.0)
			out[i] += force * rise * (sin(phase) * plate.thump * exp(-t * 30.0 * slow) + low * plate.scuff * exp(-t * 55.0 * slow))
	for i in out.size():
		out[i] = tanh(out[i] * (1.3 if heavy else 0.9)) * 0.85
	return _wav(out, HZ)


## Звон плиты от удара. ring: [частота, громкость, скорость затухания].
static func _ring(out: PackedFloat32Array, start: int, hz: int, ring: Array, force: float, slow: float, rng: RandomNumberGenerator) -> void:
	for row: Array in ring:
		var w := TAU * float(row[0]) * rng.randf_range(0.95, 1.05) * (0.85 if slow < 1.0 else 1.0) / hz
		var r := exp(-float(row[2]) * slow / hz)
		var k1 := 2.0 * r * cos(w)
		var k2 := r * r
		var y1 := 0.0
		var y2 := 0.0
		var kick := float(row[1]) * force * sin(w)
		for i in range(start, out.size()):
			var y := k1 * y1 - k2 * y2 + kick
			kick = 0.0
			y2 = y1
			y1 = y
			out[i] += y


## Удары пуль: поверхность -> варианты. body: броня бойца, plasma: заряд бота, ricochet: визг отскока,
## whizz: пуля мимо уха, flight: заряд бота в полёте (по кругу).
static func impacts() -> Dictionary:
	var kinds := {
		"deck": {ring = [[1450.0, 0.26, 45.0], [2380.0, 0.20, 55.0], [3900.0, 0.12, 80.0]], thump = 0.35, dust = 0.5, len = 0.16},
		"grate": {ring = [[1900.0, 0.26, 17.0], [3100.0, 0.22, 21.0], [4700.0, 0.13, 27.0]], thump = 0.15, dust = 0.4, len = 0.3},
		"container": {ring = [[240.0, 0.42, 22.0], [520.0, 0.30, 30.0], [1270.0, 0.22, 42.0], [2600.0, 0.12, 60.0]], thump = 0.4, dust = 0.4, len = 0.24},
		"crate": {ring = [[420.0, 0.32, 70.0], [980.0, 0.24, 90.0]], thump = 0.5, dust = 0.9, len = 0.13},
		"body": {ring = [[640.0, 0.34, 75.0], [1150.0, 0.24, 95.0]], thump = 0.7, dust = 0.5, len = 0.13},
	}
	var out := {}
	for id: String in kinds:
		out[id] = [_impact(kinds[id], 1), _impact(kinds[id], 2), _impact(kinds[id], 3)]
	out.plasma = [_fizz(1), _fizz(2)]
	out.ricochet = [_whine(2500.0, 1500.0, 0.34, 1), _whine(1900.0, 1250.0, 0.42, 2)]
	out.whizz = [_whizz(1), _whizz(2)]
	out.flight = [_flight()]
	return out


static func _impact(kind: Dictionary, number: int) -> AudioStreamWAV:
	const HZ := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + number
	var out := PackedFloat32Array()
	out.resize(int(HZ * float(kind.len)))
	_ring(out, 0, HZ, kind.ring, 1.0, 1.0, rng)
	var phase := 0.0
	var low := 0.0
	for i in out.size():
		var t := float(i) / HZ
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.35
		phase += TAU * (90.0 + 160.0 * exp(-t * 70.0)) / HZ
		out[i] = tanh(out[i] + noise * 0.8 * exp(-t * 420.0) + low * kind.dust * exp(-t * 50.0) + sin(phase) * kind.thump * exp(-t * 55.0)) * 0.85
	return _wav(out, HZ)


## Заряд бота разбился о стену: шипящий хлопок.
static func _fizz(number: int) -> AudioStreamWAV:
	const HZ := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 950 + number
	var out := PackedFloat32Array()
	out.resize(int(HZ * 0.3))
	var phase := 0.0
	var low := 0.0
	for i in out.size():
		var t := float(i) / HZ
		low += (rng.randf_range(-1.0, 1.0) - low) * (0.15 + 0.6 * exp(-t * 20.0))
		phase += TAU * (75.0 + 190.0 * exp(-t * 35.0)) / HZ
		out[i] = tanh(low * 1.3 * exp(-t * 15.0) + sin(phase) * 0.6 * exp(-t * 28.0)) * 0.8
	return _wav(out, HZ)


## Отскок: негромкий съезжающий вниз визг, смешанный с воздухом.
static func _whine(f0: float, f1: float, dur: float, number: int) -> AudioStreamWAV:
	const HZ := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 970 + number
	var out := PackedFloat32Array()
	out.resize(int(HZ * dur))
	var phase := 0.0
	var low := 0.0
	for i in out.size():
		var t := float(i) / HZ
		phase += TAU * f0 * pow(f1 / f0, t / dur) * (1.0 + 0.012 * sin(TAU * 31.0 * t)) / HZ
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.4
		out[i] = (sin(phase) * 0.4 + low * 0.35) * minf(t / 0.01, 1.0) * exp(-t * 9.0)
	return _wav(out, HZ)


## Пуля мимо уха: сухой щелчок и рассечённый воздух.
static func _whizz(number: int) -> AudioStreamWAV:
	const HZ := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 980 + number
	var out := PackedFloat32Array()
	out.resize(int(HZ * 0.2))
	var low := 0.0
	var slow := 0.0
	for i in out.size():
		var t := float(i) / HZ
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * (0.12 + 0.6 * exp(-t * 28.0)) # верха уходят: пуля удаляется
		slow += (low - slow) * 0.06
		out[i] = tanh((low - slow) * 2.2 * exp(-t * 17.0) + noise * 0.9 * exp(-t * 600.0)) * 0.8
	return _wav(out, HZ)


## Заряд в полёте: низкое гудение с шипением.
static func _flight() -> AudioStreamWAV:
	const HZ := 22050
	@warning_ignore("integer_division")
	var n := HZ / 2
	var out := _noise_loop(n, HZ, 0.5, 31)
	for i in n:
		var t := float(i) / HZ
		var tone := sin(TAU * 140.0 * t) + 0.6 * sin(TAU * 282.0 * t) + 0.35 * sin(TAU * 564.0 * t)
		out[i] = tanh(tone * 0.45 * (0.8 + 0.2 * sin(TAU * 38.0 * t)) + out[i] * 0.9) * 0.8
	return _wav(out, HZ, false, true)


## Звуки корабля: hum гул корпуса (стерео), vent вентиляция, buzz аварийные лампы, creaks скрипы. Первые три по кругу.
static func ship() -> Dictionary:
	return {hum = _hum_loop(), vent = _vent_loop(), buzz = _buzz_loop(), creaks = [_creak(1), _creak(2), _creak(3)]}


## Гул: низкие тона машин, которые медленно бьются друг о друга, и дыхание воздуха. Частоты кратны 1/8 Гц: шов не слышен.
static func _hum_loop() -> AudioStreamWAV:
	const HZ := 11025
	const DUR := 8
	var n := HZ * DUR
	var out := PackedFloat32Array()
	out.resize(n * 2)
	for side in 2:
		var tones := [[41.0, 0.30], [54.5 + side * 0.25, 0.34], [82.0 + side * 0.125, 0.20], [109.25 - side * 0.25, 0.13], [163.5, 0.05]]
		for row: Array in tones:
			var w := TAU * float(row[0]) / HZ
			var loud: float = row[1]
			for i in n:
				out[i * 2 + side] += sin(w * i) * loud
		var air := _noise_loop(n, HZ, 0.045, 11 + side)
		for i in n:
			var swell := 0.75 + 0.25 * sin(TAU * i / n + side * 1.3)
			out[i * 2 + side] = tanh((out[i * 2 + side] + air[i] * 2.2 * swell) * 0.7) * 0.8
	return _wav(out, HZ, true, true)


static func _vent_loop() -> AudioStreamWAV:
	const HZ := 11025
	var n := HZ * 2
	var out := _noise_loop(n, HZ, 0.22, 21)
	for i in n:
		var t := float(i) / HZ
		out[i] = tanh(out[i] * 1.6 * (0.8 + 0.2 * sin(TAU * 17.0 * t)) + 0.12 * sin(TAU * 136.0 * t)) * 0.8
	return _wav(out, HZ, false, true)


static func _buzz_loop() -> AudioStreamWAV:
	const HZ := 11025
	var n := HZ
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / HZ
		var v := sin(TAU * 100.0 * t) + 0.5 * sin(TAU * 200.0 * t) + 0.35 * sin(TAU * 300.0 * t) + 0.2 * sin(TAU * 700.0 * t)
		out[i] = tanh(v * (0.8 + 0.2 * sin(TAU * 7.0 * t))) * 0.6
	return _wav(out, HZ, false, true)


## Металл под нагрузкой: трение рывками, пропущенное через резонансы балки.
static func _creak(number: int) -> AudioStreamWAV:
	const HZ := 11025
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + number
	var dur := rng.randf_range(1.4, 2.4)
	var push := PackedFloat32Array()
	push.resize(int(HZ * dur))
	var phase := 0.0
	var from := rng.randf_range(38.0, 60.0)
	var to := from * rng.randf_range(0.5, 1.7)
	for i in push.size():
		var k := float(i) / push.size()
		phase += lerpf(from, to, k) * rng.randf_range(0.8, 1.2) / HZ
		if phase >= 1.0:
			phase -= 1.0
			push[i] = rng.randf_range(0.5, 1.0) * pow(sin(PI * k), 1.5)
	var out := PackedFloat32Array()
	out.resize(push.size())
	for row: Array in [[130.0, 14.0, 1.0], [217.0, 18.0, 0.8], [361.0, 22.0, 0.6], [590.0, 30.0, 0.4]]:
		var w := TAU * float(row[0]) * rng.randf_range(0.85, 1.15) / HZ
		var r := exp(-float(row[1]) / HZ)
		var y1 := 0.0
		var y2 := 0.0
		for i in out.size():
			var y := 2.0 * r * cos(w) * y1 - r * r * y2 + push[i] * sin(w) * float(row[2])
			y2 = y1
			y1 = y
			out[i] += y
	for i in out.size():
		out[i] = tanh(out[i] * 0.8) * 0.8
	return _wav(out, HZ)


## Мягкий шум без шва: хвост плавно переходит в начало.
static func _noise_loop(n: int, hz: int, k: float, number: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	@warning_ignore("integer_division")
	var over := hz / 2
	var raw := PackedFloat32Array()
	raw.resize(n + over)
	var a := 0.0
	var b := 0.0
	for i in raw.size():
		a += (rng.randf_range(-1.0, 1.0) - a) * k
		b += (a - b) * k
		raw[i] = b
	for i in over:
		var mix := float(i) / over
		raw[i] = raw[i] * sqrt(mix) + raw[n + i] * sqrt(1.0 - mix)
	raw.resize(n)
	return raw


static func _wav(samples: PackedFloat32Array, rate := RATE, stereo := false, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var fade := 600
	for i in samples.size():
		var k := 1.0 if loop else minf(float(samples.size() - i) / fade, 1.0)
		data.encode_s16(i * 2, int(clampf(samples[i] * k, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = stereo
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		@warning_ignore("integer_division")
		wav.loop_end = samples.size() / (2 if stereo else 1)
	return wav
