extends RefCounted

static func run(loot,rating):
	var hidden := {"Index":4,"MagicName":"hidden","MagicLevel":1}
	var green := {"Index":5,"MagicName":"regular","MagicLevel":3}
	rating.setup({"levels":{},"modifiers":[{"MagicName":"hidden","Level":1,"Suffix":"A"},{"MagicName":"regular","Level":3,"Suffix":"B"}],
		"values":{"Magic_Combine_Def":{"MagicSourceDef":[],"MagicDescDef":[]},"List_Equip_Random_Pos":[],"List_Equip_Type_Rate":[],
			"List_Equip_Level":[],"List_Enhance_Value":[],"List_StarLevelStruct":[],"List_Equip_StarLevel":[]}})
	var items := {"71":{"Name":"Áo","HiddenProp":[hidden],"GreenProp":[green],
		"IsEquip":true,"DetailType":3,"IconBundleDir":"a","Icon":"b"},
		"72":{"Name":"Đá","IsEquip":false,"IconBundleDir":"c","Icon":"d"}}
	var icons := {"a/b":[1,2,3,4,5]}
	var drops := {31:{2:31,3:150,4:100,5:71,8:"#00ff00",10:3,11:7}}
	var origin := Vector2(0,200)
	var area := Rect2(0,0,300,300)
	var center := Vector2(100,100)
	for now in [20,119,120]:
		loot.project(drops,items,icons,origin,area,center,2.0,rating,now)
		assert(loot.labels.size()==1)
		var entry:Dictionary = loot.labels[0]
		assert(entry.title==("Áo - A +7" if now==120 else ""))
		assert(entry.point==Vector2(200,100) and entry.header==Vector2(200,20))
		assert(entry.icon==icons["a/b"] and entry.color==Color.GREEN)
	loot.project(drops,items,icons,origin+Vector2(10,20),area,center,0.5,rating,121)
	assert(loot.labels[0].point==Vector2(130,110) and loot.labels[0].header==Vector2(130,90))
	var tap := InputEventScreenTouch.new()
	tap.position = loot.labels[0].point
	tap.pressed = true
	assert(loot.press(tap))
	tap.index = 1
	assert(not loot.release(tap))
	tap.index = 0
	tap.pressed = false
	assert(loot.release(tap) and not loot.release(tap))
	tap.pressed = true
	assert(loot.press(tap))
	tap.position = Vector2.ZERO
	tap.pressed = false
	assert(not loot.release(tap))
	tap.position = loot.labels[0].point
	tap.pressed = true
	assert(loot.press(tap))
	tap.canceled = true
	tap.pressed = false
	assert(not loot.release(tap))
	tap.canceled = false
	tap.pressed = true
	assert(loot.press(tap))
	drops[31] = {2:31,3:150,4:100,5:72,8:"#ff0000",11:5}
	loot.project(drops,items,icons,origin,area,center,1.0,rating,122)
	tap.pressed = false
	assert(not loot.release(tap) and loot.labels[0].title.is_empty())
	loot.project(drops,items,icons,origin,area,center,1.0,rating,222)
	assert(loot.labels[0].title=="Đá" and loot.labels[0].color==Color.RED)
	drops[32] = {2:32,3:150,4:100,5:71,8:"#ffffff",11:0}
	drops[33] = {2:33,3:150,4:100,5:404}
	loot.project(drops,items,icons,origin,area,center,1.0,rating,223)
	assert(loot.labels.size()==2 and loot.hit(Vector2(150,100))==32)
	tap.pressed = true
	tap.position = Vector2(150,100)
	assert(loot.press(tap))
	loot.project(drops,items,icons,origin,area,center,1.0,rating,323)
	assert(loot.labels[1].title=="Áo - A - Chưa cường hóa")
	loot.project({},items,icons,origin,area,center,1.0,rating,324)
	assert(loot.labels.is_empty() and loot.headers.is_empty() and loot.touches.is_empty())
	tap.pressed = false
	assert(not loot.release(tap))
	print("PASS drop headers, world offset, enhancement, delayed labels, touch release and reuse")
