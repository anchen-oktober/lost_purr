extends Node2D
# Self-contained temporary cutscene artwork; no gameplay state is modified here.
var elapsed := 0.0
func _ready():
	var audio := AudioStreamPlayer.new()
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(22050 * 2 * 2)
	for i in 44100:
		var t := float(i) / 22050.0
		var sample := sin(TAU * (1800.0*t - 210.0*t*t)) * 0.2 * maxf(0.0,1.0-t/1.6)
		if t > 1.5: sample += sin(t*190.0) * exp(-(t-1.5)*30.0) * 0.5
		data.encode_s16(i*2, int(clampf(sample,-1,1)*32767))
	sound.data = data
	audio.stream = sound
	add_child(audio)
	audio.play()
func _process(delta: float):
	elapsed += delta
	queue_redraw()
func _draw():
	var viewport := get_viewport_rect().size
	var factor := viewport / Vector2(1600, 900)
	draw_set_transform(Vector2.ZERO, 0, factor)
	draw_rect(Rect2(0, 0, 1600, 900), Color("17171e"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,650),Vector2(1600,650),Vector2(1600,900),Vector2(0,900)]), Color("39313a"))
	# Window, night street and disappearing silhouette.
	draw_rect(Rect2(1000, 100, 340, 410), Color("8b96a0"))
	if elapsed < 4.2:
		draw_circle(Vector2(1170, 225), 30, Color("090a12"))
		draw_rect(Rect2(1142, 255, 56, 240), Color("090a12"))
	var sway := sin(elapsed * 3.5) * 28.0 if elapsed < 4.2 else 0.0
	for x in [980.0, 1260.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(x,80),Vector2(x+100,80),Vector2(x+105+sway,530),Vector2(x-10+sway,530)]), Color("635768"))
	# Disordered owner belongings.
	for pos in [Vector2(340,660),Vector2(860,700),Vector2(1020,760)]:
		draw_rect(Rect2(pos,Vector2(95,35)), Color("795b4c"))
		if elapsed > 4.2:
			draw_arc(pos+Vector2(45,15),65,0,TAU,48,Color(0.2,0.6,1,0.8),8)
	# Sleeping cat raises its head after the screech.
	var head_y := 640.0 - clampf(elapsed,0,1.5)*24
	_draw_cat_body(Vector2(650,670), Vector2(95,40), Color("b7966d"))
	draw_circle(Vector2(705,head_y),38,Color("b7966d"))
	draw_colored_polygon(PackedVector2Array([Vector2(674,head_y-15),Vector2(674,head_y-58),Vector2(702,head_y-29)]),Color("b7966d"))
	draw_colored_polygon(PackedVector2Array([Vector2(709,head_y-29),Vector2(739,head_y-54),Vector2(737,head_y-10)]),Color("b7966d"))
	if elapsed > 1.2:
		for x in [693,721]: draw_circle(Vector2(x,head_y-2),4,Color("d3db7c"))
	if elapsed > 6.5:
		draw_circle(Vector2(280,605),24,Color("78b0a8"))
		draw_circle(Vector2(273,600),3,Color.WHITE)
		draw_circle(Vector2(287,600),3,Color.WHITE)
		draw_rect(Rect2(0,0,1600,900),Color(0.05,0.3,0.35,0.15))
func _draw_cat_body(center: Vector2, radius: Vector2, color: Color):
	var points := PackedVector2Array()
	for i in 48: points.append(center + Vector2(cos(i*TAU/48), sin(i*TAU/48))*radius)
	draw_colored_polygon(points,color)
