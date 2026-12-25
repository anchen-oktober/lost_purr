extends RefCounted

## Mono 22 kHz foley. Both knock cues share a 340 ms separation and envelope.
const RATE := 22050

func bake(directory: String) -> void:
	for key in ["Traffic","Murmur","Purr","Memory","Underfloor","Iron","Steps"]:
		var duration: float = {"Traffic":8.0,"Murmur":6.0,"Purr":2.5,"Memory":1.24,"Underfloor":1.45,"Iron":1.49,"Steps":.28}[key]
		var looped := key in ["Traffic","Murmur"]
		var data := PackedByteArray()
		data.resize(int(duration*RATE)*2)
		var low := 0.0
		var high := 0.0
		var phase := 0.0
		for i in data.size()/2:
			var t := i/float(RATE)
			var air := randf_range(-1,1)
			low = lerpf(low,air,.027)
			high = lerpf(high,air,.34)
			var sample := 0.0
			match key:
				"Traffic":
					var cycle := TAU*t/duration
					var passby := pow(.5+.5*cos(cycle*2.0+1.2),4.0)
					phase += TAU*(84+16*sin(cycle)-6*cos(cycle*2))/RATE
					sample = low*.73 + (.18*sin(phase)+.087*sin(phase*2)+.49*high)*passby + .08*high
				"Murmur":
					sample = .31*high+.66*low
					for j in 5:
						var pulse := TAU*(3+j)*t/duration + j*.73
						sample += .052*sin(TAU*(120+j*36)*t+sin(pulse)*6+sin(pulse*3))*smoothstep(-.4,1,sin(pulse))
				"Purr":
					phase += TAU*(24.7+1.2*sin(t*5.7)+low*.5)/RATE
					sample = (.24*sin(phase*2)+.13*sin(phase*4)+.08*sin(phase*5)+.69*low+.12*high)*(.52+.48*sin(phase))*(.74-.26*cos(t*6.1))
				"Steps":
					sample = (high*.65+low+sin(t*373)*.41)*exp(-16*t)
				_:
					for tap in 2:
						var s := t-.027-tap*.34
						if s < 0: continue
						var wood := 92.0 if key=="Underfloor" else 126.0
						var hit := (.64*sin(TAU*wood*s)+.24*sin(TAU*wood*2.39*s)+.34*low)*exp(-24*s)
						hit += (.61*high+.12*air)*exp(-119*s)
						if key=="Iron": hit += (.18*sin(TAU*487*s)+.073*sin(TAU*689*s))*exp(-6*s)
						sample += hit*(1.0 if tap==0 else .83)
			var fade := minf(1.0,minf(t,duration-t)/(.022 if looped else (.26 if key=="Purr" else .003)))
			data.encode_s16(i*2,int(32760*clampf(sample*fade,-1,1)))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.data = data
		if looped:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = data.size()/2
		assert(ResourceSaver.save(stream,directory+key+".res",ResourceSaver.FLAG_COMPRESS)==OK)
