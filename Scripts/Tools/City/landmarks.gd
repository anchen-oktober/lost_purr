extends "res://Scripts/Tools/City/forms.gd"

func apartment() -> void:
	# Room centre (70.4, 49.6). North is a balcony, west opens on the alley.
	for i in 27:
		for j in 5:
			box((j-2)*2.1,.025,(i-13)*.3,2.093,.05,.294,["b67442","955338","ad6742","ad6237"].pick_random(),0,TIMBER)
	for s: int in [-1,1]:
		var x := s*3.22
		box(x,1.85,-4,4,3.7,.23,"c68857")
		box(x,.55,-3.87,4,1.1,.1,"6c3c30",0,TIMBER)
		for y in [.16,1.1,3.6]:
			box(x,y,-3.79,4,.11,.19,BRASS)
		for i in 12:
			box(x+(i-5.5)*.324,.6,-3.795,.048,.94,.05,"99583a")
		box(s*5.17,1.77,-2.26,.2,3.54,3.65,"91513a",0,BRICK)
		box(s*5.17,1.77,3,.2,3.54,2.14,"91513a",0,BRICK)
		box(s*1.21,1.6,-4,.16,3.2,.41,"5a3324")
		box(s*1.62,1.65,-4,.86,3.3,.39,GLASS,.5)
		for i in 4:
			box(s*(1.28+i*.215),1.64,-4,.046,3.2,.44,TRIM)
		for y in [.62,1.95,2.6]:
			box(s*1.63,y,-4,.85,.06,.43,TRIM)
		# Separate folds run down both faces of the window.
		for i in 7:
			var offset := s*(1.13+.155*i)
			var height := 3.07+.09*sin(i*1.5)
			box(offset,3.3-height*.5,-4.32+.06*sin(i*1.5),.19,height,.14,"398e88" if i%2 else "62bfad",.19)
			box(offset,3.3-height*.5,-3.63+.06*sin(i*1.5),.19,height,.14,"429b89" if i%2 else "72bc99")
		for side: int in [-1,1]:
			var z := -4+side*.445
			box(s*1.53,1.06,z,.46,.55,.061,"edb463",.15,0,Vector3(0,0,.18))
			for i in 5:
				box(s*1.53+(i-2)*.09,1.31+(i-2)*.015,z+side*.036,.036,.11,.018,WOOD)
	box(0,3.53,-4,4.48,.36,.74,WOOD,0,TIMBER)
	rod(Vector3(-2.2,3.32,-3.58),Vector3(2.2,3.32,-3.58),.047,BRASS)
	# Woven oval rug and small diamond border.
	for i in 8:
		disk(0,.062+.004*i,.42,[2.57,2.46,2.41,2.29,2.03,1.97,1.8,1.76][i],.008,["722f29","d89b51","69272b","9a5036","f1ba70","683337","c07a42","77312a"][i],0,-1,64)
	for i in 36:
		var a := i*TAU/36
		box(2.17*sin(a),.096,.42+2.17*cos(a),.132,.009,.132,"e6ab6b",0,0,Vector3(0,a+.785,0))
	# Framed landscape of the old house.
	box(-3.37,2.26,-3.8,2.06,1.44,.17,WOOD)
	box(-3.37,2.26,-3.7,1.92,1.32,.07,TRIM)
	box(-3.37,2.26,-3.65,1.69,1.12,.052,"62888b")
	box(-3.37,1.94,-3.61,1.69,.49,.05,"67744d")
	rod(Vector3(-3.84,2.55,-3.62),Vector3(-3.84,2.55,-3.55),.176,GLOW,.5,18)
	box(-3.18,2.14,-3.53,.7,.45,.049,"ffe0a2")
	for s: int in [-1,1]:
		box(-3.18+s*.212,2.45,-3.49,.56,.1,.06,WOOD,0,0,Vector3(0,0,-s*.52))
	box(-3.18,2.12,-3.48,.18,.38,.045,WOOD)
	# Bookcase and half-empty shelves.
	for s: int in [-1,1]: box(3.4+s*.9,1.51,-3.23,.12,2.91,.79,WOOD)
	for i in 5:
		box(3.4,.2+i*.68,-3.23,1.92,.095,.8,WOOD)
		if i<4:
			for j in 5+i:
				var h := randf_range(.34,.58)
				box(2.67+j*.18,.24+i*.68+h/2,-3.17,.155,h,.47,["42736a","c58a48","ad5034","513943"].pick_random())
				box(2.67+j*.18,.3+i*.68,-2.925,.145,.026,.02,BRASS)

func chair() -> void:
	# Rolled arms, turned feet, piping, recessed cushion and a buttoned back.
	for k: int in [-1,1]:
		for l: int in [-1,1]:
			disk(.79*k,.244,l*.6,.102,.36,WOOD,0,.13)
	cushion(Vector3(0,.458,0),Vector3(2.16,.42,1.87),.26,"772c24")
	cushion(Vector3(0,1.27,-.72),Vector3(2.01,1.92,.49),.228,"a33d26")
	oval(Vector3(0,1.53,-.476),Vector3(.92,.736,.225),"c64d2c",0,18)
	for i in 3:
		for j in 2:
			oval(Vector3((i-1)*.45,1.36+j*.356,-.272-abs(i-1)*.038),Vector3.ONE*.051,"70271d",0,7)
	for k: int in [-1,1]:
		cushion(Vector3(k*.884,.92,.068),Vector3(.406,.901,1.737),.19,"ab3922")
		rod(Vector3(k*.884,1.26,.95),Vector3(k*.884,1.26,-.647),.227,"c74c28",0,14)
		rod(Vector3(k*.884,1.26,.966),Vector3(k*.884,1.26,.951),.164,"e08b43",0,14)
		rod(Vector3(k*.884,1.26,.971),Vector3(k*.884,1.26,.968),.136,"9b3623",0,14)
	cushion(Vector3(0,.739,.22),Vector3(1.43,.268,1.54),.13,"d0582a")
	cushion(Vector3(0,.733,.225),Vector3(1.451,.037,1.57),.14,"e49052")
	oval(Vector3(0,.83,.228),Vector3(.578,.057,.48),"9a4428")

func table() -> void:
	for k: int in [-1,1]:
		for l: int in [-1,1]:
			disk(.79*k,.55,l*.49,.068,.98,WOOD,0,.11)
	cushion(Vector3(0,1.094,0),Vector3(1.97,.164,1.44),.15,"a75b33")
	disk(.42,1.23,-.21,.319,.094,BRASS)
	disk(.42,1.56,-.21,.048,.67,BRASS)
	oval(Vector3(.42,1.42,-.21),Vector3(.16,.21,.16),"336961")
	disk(.42,2.011,-.21,.518,.581,GLOW,1.57,.272,24)
	disk(.42,1.733,-.21,.523,.038,BRASS)
	disk(.42,2.3,-.21,.28,.046,BRASS)
	disk(.42,2.37,-.21,.049,.13,BRASS)
	# Split ring and two different keys.
	for i in 18:
		var a := i*TAU/18
		var b := (i+1)*TAU/18
		rod(Vector3(-.435+.155*cos(a),1.226,.19+.155*sin(a)),Vector3(-.435+.155*cos(b),1.226,.19+.155*sin(b)),.023,"ffdb80",.48)
	for k: int in [-1,1]:
		var paint := "ffcf69" if k==1 else "e4e7dd"
		rod(Vector3(-.34,1.22,.19+k*.1),Vector3(.135,1.22,.2+k*.245),.036,paint,.32)
		for j in 2:
			box(.095-j*.079,1.22,.24+k*.244,.038,.068,.147,paint,.32)

func carton() -> void:
	box(0,.1,0,1.23,.12,1.08,"775338")
	for k: int in [-1,1]:
		box(.59*k,.59,0,.066,1,1.08,"b8804e")
		box(0,.59,.518*k,1.24,1,.065,"cc985d")
		box(.77*k,1.241,0,.524,.052,1.06,"bd804d",0,0,Vector3(0,0,k*.718))
		box(0,1.23,.718*k,1.22,.057,.531,"e5ae71",0,0,Vector3(-k*.62,0,0))
		box(0,.52,.558*k,.514,.289,.025,TRIM)
		for j in 3: box(-.07,.46+.062*j,.577*k,.263,.019,.01,IRON)
		box(k*.638,.818,0,.02,.105,.34,SHADE)
	oval(Vector3(0,.83,0),Vector3(.55,.276,.413),"6d8c86")

func grate() -> void:
	box(0,.039,0,2.29,.062,1.364,IRON)
	box(0,.071,0,2.13,.025,1.213,"040b16")
	for i in 14:
		box((i-6.5)*.151,.096,0,.081,.041,1.214,"617077")
	for s: int in [-1,1]:
		box(0,.091,.61*s,2.188,.067,.071,"988468")
		for k in [-1,1]: disk(s*1.059,.1,.578*k,.038,.047,TRIM)


func station(old: bool) -> void:
	# Mouth is at z = 0, landing at z = -6.4. A second, lower arch frames the void.
	var wall := "796b60" if old else "bcd4cb"
	var trim := "4c6866" if old else "2b666d"
	var neon := "9dcfd1" if old else GLOW
	var energy := .46 if old else 2.4
	for i in 16:
		var y := -i*.165
		box(0,y-.14,-.2-i*.4,6,.277,.4,"817978" if old else "a4a6a2")
		box(0,y+.003,-.036-i*.4,6,.012,.067,"beae88" if old else GLOW,0 if old else .68)
	box(0,-1.012,-6.475,6.01,3.406,.16,SHADE)
	for s: int in [-1,1]:
		box(3.29*s,-.85,-3.2,.58,4.24,6.72,wall,0,BRICK)
		box(3.29*s,1.31,-3.2,.736,.155,6.805,trim)
		box(3.34*s,1.95,-5.64,.95,3.94,1.21,wall,0,BRICK)
		for y in [1.5,3.5,3.83]:
			box(3.34*s,y,-5.64,1.16,.172,1.465,trim)
		for i in 7:
			disk(s*2.788,.542-i*.412,-.22-i,.038,1,BRASS)
		rod(Vector3(2.788*s,1.08,-.08),Vector3(2.788*s,-1.45,-6.3),.079,BRASS)
		disk(s*3.29,1.74,0,.135,.88,IRON)
		oval(Vector3(s*3.29,2.32,0),Vector3.ONE*.322,neon,energy)
		box(s*2.988,.71,-3.08,.086,.111,5.974,neon,energy)
	arch(Vector3(0,3.77,-5.64),6.79,1.53,.24,trim)
	arch(Vector3(0,3.63,-5.59),6.5,1.13,.061,neon,energy)
	box(0,3.35,-5.55,6.03,1.014,.57,trim)
	for s in [-1,1]:
		box(0,3.35+s*.52,-5.55,6.35,.092,.724,BRASS)
	disk(0,5.42,-5.62,.061,.86,BRASS)
	rod(Vector3(0,5.58,-5.8),Vector3(0,5.58,-5.45),.853,trim,0,32)
	if old:
		# A jammed rolling grille with a bent lower edge.
		for i in 23:
			var x := (i-11)*.25
			var gap := 1.18 if absf(x)<1.02 else .23
			box(x,1.35+gap*.5,-.94,.053,2.71-gap,.071,"655244")
		for i in 4: box(0,1.47+i*.41,-.94,6.1,.064,.09,"785437")
		box(0,2.836,-.94,6.5,.278,.39,trim)
		for i in 112:
			var step := randi_range(0,14)
			box(randf_range(-2.6,2.6),.016-.165*step,-step*.4-randf_range(.05,.35),randf_range(.021,.16),.021,.074,"c8b28c",0,0,Vector3(0,randf(),0))
	else:
		for i in range(-1,2):
			rod(Vector3(1.89*i,1.08,-.08),Vector3(1.89*i,-1.45,-6.3),.077,trim)
			for j in 4: disk(1.89*i,.573-j*.66,-.23-j*1.6,.063,1,trim)

func footprint() -> void:
	cushion(Vector3(0,.022,.098),Vector3(.206,.022,.145),.043,"332c2a")
	cushion(Vector3(0,.022,-.067),Vector3(.227,.021,.168),.075,"332c2a")
	for i in 4:
		box(0,.035,-.121+i*.045,.179,.009,.017,"9c8b70")

