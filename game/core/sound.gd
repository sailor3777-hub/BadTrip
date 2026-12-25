extends RefCounted
## Общая акустика отсека: шина с эхом и шина «за стеной».

const SPACE := &"Space" # всё, что звучит в отсеке
const BEHIND := &"Behind" # то же, но источник закрыт стеной: глуше и тише


static func setup() -> void:
	if AudioServer.get_bus_index(SPACE) >= 0:
		return
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, SPACE)
	var rev := AudioEffectReverb.new()
	# Светлое и негромкое: тёмное гулкое эхо звучит как ведро на голове.
	rev.room_size = 0.65
	rev.damping = 0.2
	rev.predelay_msec = 30.0
	rev.predelay_feedback = 0.0
	rev.hipass = 0.4
	rev.wet = 0.09
	AudioServer.add_bus_effect(bus, rev)
	AudioServer.add_bus(bus + 1)
	AudioServer.set_bus_name(bus + 1, BEHIND)
	AudioServer.set_bus_send(bus + 1, SPACE)
	AudioServer.set_bus_volume_db(bus + 1, -5.0)
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 2400.0
	low.resonance = 0.3
	AudioServer.add_bus_effect(bus + 1, low)


## Пустить звук бойца или предмета: сначала выяснить, не закрыт ли он стеной.
static func play(a: AudioStreamPlayer3D, pitch := 1.0) -> void:
	setup()
	a.bus = BEHIND if blocked(a) else SPACE
	a.attenuation_filter_db = -5.0 # движок сам срезает верха на расстоянии, по умолчанию так сильно, что даль звучит из-под подушки
	a.pitch_scale = pitch
	a.play()


## Закрыт, если до слушателя нет прямой ни от самого звука, ни над ним: низкий ящик звук не держит.
static func blocked(a: Node3D) -> bool:
	if not a.is_inside_tree():
		return false
	var ear := a.get_viewport().get_camera_3d()
	if ear == null:
		return false
	var space := a.get_world_3d().direct_space_state
	for up: float in [0.1, 1.6]:
		var q := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * up, ear.global_position, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D:
			return false
	return true
