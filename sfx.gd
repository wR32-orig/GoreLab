extends RefCounted
# звуки синтезируются кодом: шум + низкий тон с затуханием
static var cache := {}
static func stream(n: String) -> AudioStreamWAV:
	if n in cache:
		return cache[n]
	var d: Array = {shot = [0.35, 12.0, 70.0, 0.8], click = [0.05, 90.0, 1800.0, 0.4], rack = [0.14, 25.0, 420.0, 0.6], wet = [0.3, 10.0, 90.0, 0.25], saw = [0.2, 0.0, 95.0, 0.4]}[n]
	var rate := 22050
	var count: int = int(d[0] * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var low := 0.0
	for i in count:
		var t := float(i) / rate
		low = lerpf(low, randf_range(-1, 1), 0.15 if n == "wet" else 0.7)
		var v: float = (low * d[3] + sin(TAU * d[2] * t) * (1.0 - d[3])) * exp(-d[1] * t)
		bytes.encode_s16(i * 2, int(clampf(v, -1, 1) * 28000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = bytes
	if n == "saw":
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = count
	cache[n] = w
	return w

static func play(parent: Node3D, n: String, pos: Vector3) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(n)
	p.pitch_scale = randf_range(0.92, 1.08)
	parent.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
