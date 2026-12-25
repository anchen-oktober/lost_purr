extends "res://Scripts/Tools/City/forms.gd"

const SLATE := "344753"

func block(w: float, d: float, floors: int, index: int, shops := false) -> void:
	var wall: String = ["b0715d","8c6258","967762","7d8981","b39579","977068"][index%6]
	var roof: String = ["455764","345058","50474b"][index%3]
	var h := floors*3.1+0.35
	box(0,h/2,0,w,h,d,wall,0,BRICK)
	box(0,.29,0,w+.18,.58,d+.18,"525059")
	for i in floors:
		box(0,3.1*(i+1),0,w+.17,.13,d+.17,TRIM)
	for side in 4:
		var span := w if side%2 == 0 else d
		var inset := d if side%2 == 0 else w
		var rotation := Basis(Vector3.UP,side*PI/2)
		frame = Transform3D(rotation,rotation.z*inset/2)
		for edge in [-1,1]:
			box(edge*(span/2-.16),h/2,.02,.3,h,.16,"bda78c")
			for j in floors:
				box(edge*(span/2-.16),3.1*j+.5,.08,.37,.64,.18,"938475")
		var bays := maxi(1,floori(span/2.65))
		for bay in bays:
			var x := (bay+.5)*span/bays-span/2
			for floor_id in floors:
				var y := 1.59 + 3.1*floor_id
				if shops and side == 0 and floor_id == 0: continue
				if floor_id == 0 and bay == bays/2 and side%2 == 0:
					box(x,1.24,.06,1.78,2.5,.2,"564641")
					box(x,1.2,.18,1.44,2.45,.07,"243c40")
					for k: int in [-1,1]:
						box(x+k*.34,1.68,.22,.51,1.07,.045,GLASS,.21)
						box(x+k*.11,.95,.26,.05,.35,.06,BRASS)
					box(x,2.68,.44,2.24,.14,1.12,SLATE,0,0,Vector3(.12,0,0))
					box(x,2.43,.28,.52,.1,.29,GLOW,1.7)
					box(x,.08,.35,1.95,.16,.82,"938475")
					continue
				var lit := randf() < .29
				var glass: String = [GOLD,"f59751","ffdc94","ed9958"].pick_random() if lit else ["243847","233040","3e5057"].pick_random()
				box(x,y,.065,1.53,1.94,.15,"514949")
				box(x,y,.155,1.3,1.67,.04,glass,randf_range(.48,1.5) if lit else .07)
				box(x,y,.2,.068,1.72,.06,IRON)
				box(x,y+.38,.2,1.34,.06,.06,IRON)
				box(x,y-.96,.16,1.68,.13,.39,TRIM)
				box(x,y+.96,.13,1.62,.16,.23,"c3b197")
				if lit and randf()<.6:
					box(x,y+.62,.2,1.3,.43,.05,"ab7251")
				if floor_id > 0 and (bay+index+side)%3 == 1:
					box(x,y-1.28,.52,2.14,.16,1.2,"968e82")
					box(x,y-.45,.99,2.1,.07,.07,IRON)
					for k in 10:
						box(x-.99+.22*k,y-.84,.99,.045,.78,.045,IRON)
					for sign_x in [-1,1]:
						box(x+sign_x,.0+y-.45,.52,.065,.065,1,IRON)
						box(x+sign_x,y-.84,.52,.04,.78,.04,IRON)
		if span > 5:
			rod(Vector3(-span/2+.53,0,.21),Vector3(-span/2+.53,h,.21),.082,IRON)
	frame = Transform3D.IDENTITY
	box(0,h,0,w+.54,.27,d+.54,TRIM)
	box(0,h+.19,0,w+.78,.16,d+.78,IRON)
	# Hipped metal roof with a ridge cap, flues and chimney pots.
	var a := w/2+.38
	var b := d/2+.38
	var peak := h+.25+minf(minf(a,b)*.48,2.25)
	var corners := [Vector3(-a,h+.23,b),Vector3(a,h+.23,b),Vector3(a,h+.23,-b),Vector3(-a,h+.23,-b)]
	var ridge := []
	for p: Vector3 in corners:
		var top := Vector3(signf(p.x)*maxf(0,a-b),peak,signf(p.z)*maxf(0,b-a))
		ridge.append(top)
		rod(p,top,.067,SLATE)
	for i in 4:
		face(corners[i-1],corners[i],ridge[i],ridge[i-1],roof,0,COPPER)
	rod(ridge[0],ridge[2],.09,SLATE)
	for i in maxi(1,roundi(w/7)):
		var x := w*(.56-(i+.8)/maxf(1,roundf(w/7)))
		box(x,peak-.5,-d*.17,.84,2.7,.85,wall,0,BRICK)
		box(x,peak+.86,-d*.17,1,.14,1,TRIM)
		for k: int in [-1,1]:
			disk(x+k*.21,peak+1.1,-d*.17,.14,.42,IRON)

func fence(length: float, height := 1.32) -> void:
	box(0,.13,0,length,.26,.3,"655d5a")
	for y in [.31,height-.18]:
		box(0,y,0,length,.07,.08,IRON)
	var count := ceili(length/.265)
	for i in count+1:
		var x := length*(float(i)/count-.5)
		if i%9 == 0:
			box(x,height*.5,0,.19,height,.19,IRON)
			disk(x,height+.07,0,.13,.14,BRASS,0,.045)
		else:
			box(x,height*.5,0,.045,height,.045,IRON)
			disk(x,height+.01,0,.075,.16,IRON,0,.006,4)

func lamp(safe := false) -> void:
	var hue := "8affd6" if safe else GLOW
	disk(0,.12,0,.32,.24,IRON,0,.27)
	disk(0,.55,0,.22,.76,IRON,0,.13)
	disk(0,2.08,0,.1,2.54,IRON,0,.075)
	for y in [.28,.91,3.21]:
		disk(0,y,0,.154,.085,BRASS)
	disk(0,3.39,0,.2,.22,IRON,0,.39,6)
	disk(0,3.8,0,.3,.64,hue,3.5,.4,6)
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)
		rod(a*.31+Vector3.UP*3.45,a*.43+Vector3.UP*4.15,.034,IRON)
	disk(0,4.17,0,.54,.12,IRON,0,.51,6)
	disk(0,4.36,0,.49,.32,"446262",0,.085,6)
	oval(Vector3(0,4.57,0),Vector3.ONE*.1,BRASS)
	if safe:
		for y in [1.0,1.25,1.5]:
			disk(0,y,0,.12,.064,hue,2.2)

func gate() -> void:
	for k: int in [-1,1]:
		var x := k*2.67
		box(x,1.81,0,.93,3.62,.96,"af7657",0,BRICK)
		for h in [.27,3.38,3.7]:
			box(x,h,0,1.14,.23,1.19,TRIM)
		disk(x,3.98,0,.45,.47,IRON,0,.19,8)
		oval(Vector3(x,4.35,0),Vector3.ONE*.29,GLOW,2.4)
		for j in 9:
			var dx := k*(2.19-j*.15)
			box(dx,1.18,-j*.205,.055,2.36,.06,IRON)
		for y in [.25,2.21]:
			rod(Vector3(k*2.19,y,0),Vector3(k*.99,y,-1.64),.06,IRON)
	arch(Vector3(0,3.2,0),5.4,1.45,.11,IRON)
	arch(Vector3(0,3.0,0),5.4,.9,.07,BRASS)
	for i in range(-8,9):
		var s := i*.29
		var top := sqrt(1.0-pow(s/2.7,2))
		box(s,3.1+top*1.17,0,.046,.2+top*.55,.046,IRON)
	cushion(Vector3(0,4.17,0),Vector3(2.65,.69,.24),.1,"1e4442")

func car(paint: String, van := false) -> void:
	# Front points along local +Z. The parked variants have a clear crawl space.
	for k: int in [-1,1]:
		for l in [-1,1]:
			rod(Vector3(k*.72,.37,l*1.4),Vector3(k*1.04,.37,l*1.4),.39,SHADE,0,16)
			rod(Vector3(k*1.04,.37,l*1.4),Vector3(k*1.07,.37,l*1.4),.245,"a3a499",0,12)
			rod(Vector3(k*1.07,.37,l*1.4),Vector3(k*1.09,.37,l*1.4),.132,IRON)
		box(k*.96,.64,0,.07,.1,3.94,IRON)
		box(k*1.05,1.32,.93,.28,.14,.21,paint)
	cushion(Vector3(0,.78,0),Vector3(2.03,.68,4.6),.28,paint)
	cushion(Vector3(0,.58,0),Vector3(2.11,.19,4.7),.29,IRON)
	for k: int in [-1,1]:
		box(k*.67,.93,2.26,.45,.21,.09,GLOW,2.9)
		box(k*.73,.86,-2.29,.34,.26,.09,"ff3d23",2.2)
		box(0,.68,k*2.34,.44,.11,.025,TRIM)
	for j in 3:
		box(0,.83+.063*j,2.31,.73,.03,.05,IRON)
	if not van:
		cushion(Vector3(0,1.33,-.21),Vector3(1.85,.74,2.75),.32,GLASS)
		box(0,1.36,1.14,1.54,.78,.09,"496775",0,0,Vector3(-.6,0,0))
		cushion(Vector3(0,1.69,-.23),Vector3(1.83,.15,2.41),.25,paint)
		for k: int in [-1,1]:
			box(k*.923,1.36,-.23,.05,.69,.11,IRON)
			box(k*.826,1.38,1.15,.1,.8,.095,paint,0,0,Vector3(-.6,0,0))
			box(k*.98,1.065,-.23,.04,.048,3.32,TRIM)
		return
	cushion(Vector3(0,1.49,1.31),Vector3(1.94,.95,1.31),.16,GLASS)
	cushion(Vector3(0,2,1.28),Vector3(2.06,.17,1.59),.14,paint)
	box(0,2.49,-.87,2.25,.15,3.48,paint)
	box(0,1.73,.74,2.23,1.55,.12,IRON)
	for k: int in [-1,1]:
		box(k*1.06,1.65,-.88,.12,1.66,3.38,paint)
		box(k*1.13,1.46,-.88,.03,.26,3.34,"37807d")
		box(k*1.46,1.64,-2.96,1.07,1.63,.11,paint,0,0,Vector3(0,k*.84,0))
		box(k*1.39,1.76,-3, .79,.94,.13,SLATE,0,0,Vector3(0,k*.84,0))
	for x in [-.44,.38]:
		box(x,1.45,-1.02,.75,.74,.94,"bc8f59")
		box(x,1.45,-1.02,.12,.75,.96,"dfc78e")
	# The checked wool blanket hangs over the tailgate.
	for j in 13:
		var z := -1.51 - minf(j*.139,.99)
		var y := 1.21 - maxf(j-7,0)*.155
		for k in 10:
			var color: String = ["a33a2c","e06536","ffb858","ffe0a4"][(1 if j%4 == 0 else 0)+(2 if k%4 == 0 else 0)]
			box((k-4.5)*.14,y,z,.141,.17 if j>=7 else .06,.145 if j<=7 else .061,color,.13)
			if j == 12: box((k-4.5)*.14,y-.13,z,.044,.21,.048,TRIM)


func stall(color: String, fish: bool) -> void:
	for k: int in [-1,1]:
		for l in [-1,1]:
			box(k*2.14,1.39,l*1.05,.12,2.78,.12,WOOD)
	for i in 13:
		var x := (i-6)*.372
		var stripe := TRIM if i%2 else color
		for s in [-1,1]:
			box(x,2.83,s*.72,.373,.072,1.54,stripe,0,0,Vector3(.36*s,0,0))
			box(x,2.43,s*1.43,.373,.32,.064,stripe)
			oval(Vector3(x,2.29,s*1.43),Vector3(.185,.14,.038),stripe,0,8)
	box(0,.52,.57,4.38,1.04,.99,WOOD,0,TIMBER)
	for j in 4:
		box(0,.13+j*.24,1.08,4.45,.21,.1,"ba8153",0,TIMBER)
	box(0,1.07,.57,4.6,.12,1.22,"dfb176",0,TIMBER)
	for i in 4:
		var cx := (i-1.5)*1.1
		box(cx,1.14,.57,1,.11,.95,"69483b")
		for s in [-1,1]:
			box(cx+s*.499,1.2,.57,.05,.22,.98,TRIM)
			box(cx,1.2,.57+s*.46,1,.22,.045,TRIM)
		for j in 3:
			var x := cx+(j-1)*.286
			if fish:
				oval(Vector3(x,1.33,.6),Vector3(.118,.104,.33),"8fbdc5",0,8)
				box(x,1.34,.226,.18,.065,.15,"4e8395",0,0,Vector3(0,.72,0))
				oval(Vector3(x,1.404,.798),Vector3.ONE*.028,IRON)
			else:
				for z in 3:
					oval(Vector3(x,1.29,.29+.28*z),Vector3.ONE*.155,["e25a34","ef9b20","8aaf57","b63646"][i],0,7)
	cable(Vector3(-2.17,2.32,1.14),Vector3(2.17,2.32,1.14),.15,true)

func walker(index: int, umbrella: bool) -> void:
	var coat: String = ["455361","ba5a44","3e797c","916553","b49757","4d4057","607487"][index%7]
	var skin: String = ["de996d","b27050","efc6a0"][index%3]
	disk(0,1.12,0,.345,.85,coat,0,.256,10)
	oval(Vector3(0,1.53,0),Vector3(.31,.138,.24),coat)
	for k: int in [-1,1]:
		rod(Vector3(k*.26,1.48,0),Vector3(k*.34,.99,.09),.103,coat,0,8,.078)
		oval(Vector3(k*.34,.95,.09),Vector3(.075,.102,.075),skin)
	oval(Vector3(0,1.8,0),Vector3(.206,.259,.221),skin)
	oval(Vector3(0,1.921,-.035),Vector3(.235,.182,.239),IRON)
	disk(0,1.61,0,.239,.147,TRIM,0,.19)
	box(-.11,1.402,.241,.11,.42,.07,TRIM)
	if umbrella:
		rod(Vector3(.34,.95,.09),Vector3(.16,2.51,.05),.022,IRON)
		var hue: String = ["a54a39","2d5d62","ce9239","473954"][index%4]
		for i in 10:
			var u := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/10)
			var v := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/10)
			var p := Vector3(.16,2.51,.05)
			face(p,p+u*.51-Vector3.UP*.13,p+v*.51-Vector3.UP*.13,p+v*.51-Vector3.UP*.13,hue)
			face(p+u*.51-Vector3.UP*.13,p+u*.86-Vector3.UP*.39,p+v*.86-Vector3.UP*.39,p+v*.51-Vector3.UP*.13,hue)
			rod(p,p+u*.51-Vector3.UP*.124,.011,IRON)
			rod(p+u*.51-Vector3.UP*.124,p+u*.86-Vector3.UP*.39,.011,IRON)
		disk(.16,2.53,.05,.04,.17,BRASS)
	else:
		disk(0,1.994,0,.264,.12,coat,0,.169)
		cushion(Vector3(-.31,.764,.102),Vector3(.196,.45,.51),.08,WOOD)

func leg() -> void:
	rod(Vector3.ZERO,Vector3(0,-.72,0),.128,IRON,0,8,.09)
	cushion(Vector3(0,-.775,.046),Vector3(.212,.145,.33),.079,SHADE)

func quiet() -> void:
	var void_hue := "080d19"
	disk(0,1.09,0,.476,2.16,void_hue,0,.226,11)
	oval(Vector3(0,2.07,0),Vector3(.39,.24,.29),void_hue)
	oval(Vector3(0,2.45,.078),Vector3(.19,.316,.219),void_hue)
	for k: int in [-1,1]:
		rod(Vector3(k*.307,2.09,0),Vector3(k*.425,.53,.135),.09,void_hue,0,7,.029)
		rod(Vector3(k*.27,2.2,.04),Vector3(k*.395,.25,.12),.017,"58979b",.6,5,.003)
	# A break in the collar makes the direction legible in the overhead view.
	arch(Vector3(0,2.43,.08),.421,.336,.021,"aad9cf",.72)
	rod(Vector3(0,2.09,.272),Vector3(0,2.34,.249),.015,"b8efe4",.86)

