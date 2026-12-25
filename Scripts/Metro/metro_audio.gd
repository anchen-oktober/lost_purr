extends Node

## Short, deterministic mono cues over a low hum. No music in this chapter.
const RATE := 22050
const LENGTHS := {"tap": .64, "pipe": 1.47, "creak": 2.25, "purr": 2.8, "step": .26, "door": 1.48, "train": 4., "strike": 1.05, "gasp": .72, "tear": 1.1}
const BED_RATE := 11025
const BED_SECONDS := 6
const SILENT := -60.
var sounds := {}
var rng := RandomNumberGenerator.new()
var bed := AudioStreamPlayer.new()
var bed_level := SILENT

func _ready() -> void:
	rng.seed = 41
	for key in LENGTHS:
		sounds[key] = _render(key, LENGTHS[key])
	bed.name = "Hum"
	bed.stream = _render_bed()
	bed.volume_db = SILENT
	add_child(bed)
	bed.play()

func _process(delta: float) -> void:
	# Fall silent quickly, return slowly.
	bed.volume_db = move_toward(bed.volume_db,bed_level,delta*(75. if bed_level<bed.volume_db else 16.))

func _render_bed() -> AudioStreamWAV:
	# Whole cycles in every partial keep the loop seamless.
	var frames := BED_RATE*BED_SECONDS
	var data := PackedByteArray()
	data.resize(frames*2)
	var low := 0.
	var air := PackedFloat32Array()
	air.resize(frames)
	for lap in 2:
		rng.seed = 97
		for i in frames:
			low = lerpf(low,rng.randf_range(-1.,1.),.03)
			air[i] = low
	for i in frames:
		var angle := TAU*i/BED_RATE
		var swell := .72+.28*sin(angle/3.)
		var wave := (.3*sin(angle*41.)+.24*sin(angle*61.5)+.13*sin(angle*65.)+.07*sin(angle*123.))*swell
		wave += .035*sin(angle*233.)*(.5+.5*sin(angle/6.))+air[i]*1.5
		data.encode_s16(i*2,int(clampf(wave,-1.,1.)*30000))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = BED_RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	return stream

func _render(key: String, duration: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var frames := int(RATE * duration)
	data.resize(frames * 2)
	var low := 0.
	var phase := 0.
	for i in frames:
		var t := float(i) / RATE
		var angle := t * TAU
		var white := rng.randf_range(-1.,1.)
		low = lerpf(low,white,.075)
		var wave := 0.
		match key:
			"tap", "pipe":
				wave = .68*sin(156.*angle)*exp(-22.*t) + .37*sin(288.*angle)*exp(-26.*t)
				wave += .48*white*exp(-180.*t) + .15*sin(93.*angle)*exp(-10.*t)
				if key == "pipe":
					wave += (.22*sin(566.*angle)+.108*sin(941.*angle)+.056*sin(1504.*angle))*exp(-3.9*t)
			"step":
				wave = (low*2.1 + white*.14 + .24*sin(111.*angle))*exp(-21.*t)
			"train":
				var clack := exp(-17.*fmod(t,.36))
				wave = (low*1.6 + .13*sin(angle*47.) + .18*clack*sin(angle*103.) + .046*sin(angle*685.))*exp(-.54*t)
			"strike":
				# A hard contact, then metal dragged over tile.
				phase += TAU*(590.-260.*t+70.*sin(41.*t)+low*160.)/RATE
				var scrape := (sin(phase)+.6*sin(phase*2.71)+.35*sin(phase*4.13))*minf(1.,t*16.)*exp(-4.2*t)
				wave = .95*white*exp(-75.*t) + .8*sin(angle*(74.-20.*t))*exp(-7.*t) + .2*scrape*(.6+.4*white) + .7*low*exp(-3.*t)
			"gasp":
				# Dry breath drawn in and cut off.
				var u := t/duration
				wave = (white-low*2.)*.3*pow(u,1.7)*(.75+.25*sin(angle*23.)) + .1*white*sin(angle*(310.+240.*u))*u
				wave *= 1.-smoothstep(.9,1.,u)
			"tear":
				phase += TAU*(240.-120.*t+low*300.)/RATE
				wave = (.55*white*(.5+.5*signf(sin(angle*(34.-15.*t)))) + .3*sin(phase) + 1.1*low)*minf(1.,t*30.)*exp(-3.4*t)
			"purr":
				phase += TAU*(24.8 + .8*sin(angle*1.39))/RATE
				var breath := .48 + .49*sin(angle*.71)
				wave = (.38*sin(phase*3.)+.275*sin(phase*4.)+.12*sin(phase*5.)+.44*low)*breath
				wave *= .64 + .35*cos(phase)
			"creak", "door":
				phase += TAU*(388. + 48.*sin(4.8*t) + 9.*sin(26.*t) + low*23.)/RATE
				wave = (sin(phase)+.32*sin(phase*2.04)+1.7*low)*.14
				if key == "door":
					wave = .55*low + .15*sin(angle*61.) + wave*.33
				wave *= sin(PI*t/duration)
		var gain := minf(1.,t*800.) * minf(1.,(duration-t)*10.)
		var value := wave * gain
		# Early reflections in the empty passage.
		for delay in [2351,3809]:
			if i > delay:
				value += data.decode_s16((i-delay)*2) * .22 / 32768.
		data.encode_s16(i*2,int(clampf(value,-1.,1.)*32000))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	return stream

func cue(key: String, at: Vector3, db := -5., pitch := 1.) -> void:
	var source := AudioStreamPlayer3D.new()
	source.stream = sounds[key]
	source.volume_db = db
	source.unit_size = 11.
	source.max_distance = 42.
	source.pitch_scale = pitch
	source.finished.connect(source.queue_free)
	add_child(source)
	source.global_position = at
	source.play()
