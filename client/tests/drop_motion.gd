extends RefCounted

static func run(loot):
	var items := {"71":{"Name":"Ring","IconBundleDir":"bag","Icon":"ring",
		"MapSpriteBundleDir":"ground","MapSpriteAtlasName":"gear","View":"ring"},
		"72":{"Name":"Other","MapSpriteBundleDir":"ground","MapSpriteAtlasName":"gear","View":"missing"}}
	var icons := {"ground/gear/ring":[3,2,4,20,24],"bag/ring":[2,0,0,64,64],loot.DEFAULT_ART:[3,40,0,22,16]}
	var drops := {9:{2:9,3:60,4:100,5:71,8:"#ff0000"}}
	var origin := Vector2(0,300)
	var area := Rect2(0,0,300,300)
	var zones := PackedByteArray()
	zones.resize(16*16)
	zones[3*16+9] = 1
	zones[3*16+6] = 3
	var angles := {0:-135,99:-135,100:-108,167:-108,200:-81,300:-54,400:-27,499:-27,500:0,501:0}
	for ms in angles:
		loot.project(drops,items,icons,origin,area,Vector2.ZERO,1.5,null,500+ms,zones,16,35,{"ground/gear/ring":Vector2(11,12)})
		var sample:Dictionary = loot.labels[0]
		assert(sample.sheet=="items3" and sample.bounds==Rect2(-11,-12,20,24))
		assert(sample.region==Rect2(2,4,20,24))
		assert(is_equal_approx(rad_to_deg(sample.rotation),float(angles[ms])))
		assert(sample.header==sample.point-Vector2(0,60))
		assert(sample.title==("Ring" if ms>=100 else ""))
		assert(sample.tint.a==(0.5 if ms>=200 and ms<400 else 1.0))
		if ms==0:
			assert(sample.world==Vector2(60,130) and sample.point==Vector2(90,195))
		if ms==167:
			assert(absf(sample.world.y-100.0)<0.15)
		if ms in [500,501]:
			assert(is_equal_approx(sample.world.y,199.9))
	assert(is_equal_approx(loot.headers[9].volume,0.35))
	drops[9] = {2:9,3:60,4:100,5:72}
	loot.project(drops,items,icons,origin,area,Vector2.ZERO,1.0,null,1400)
	var fallback:Dictionary = loot.labels[0]
	assert(fallback.world.y==130 and fallback.title=="" and fallback.rotation<0)
	assert(fallback.bounds==Rect2(-11,-8,22,16) and fallback.region==Rect2(40,0,22,16))
	drops[10] = {2:10,3:60,4:100,5:71}
	loot.project(drops,items,icons,origin,Rect2(),Vector2.ZERO,1.0,null,1500)
	assert(loot.labels.is_empty())
	drops.erase(9)
	loot.project(drops,items,icons,origin,area,Vector2.ZERO,1.0,null,2200)
	assert(not loot.headers.has(9) and loot.labels[0].world.y==100 and is_equal_approx(rad_to_deg(loot.labels[0].rotation),-108))
	# An inventory icon cannot supply a ground sprite without an atlas.
	items["73"] = {"Name":"No bundle","MapSpriteBundleDir":"","MapSpriteAtlasName":"gear","View":"ring"}
	icons["/gear/ring"] = icons["ground/gear/ring"]
	drops[10] = {2:10,3:60,4:100,5:73}
	loot.project(drops,items,icons,origin,area,Vector2.ZERO,1.0,null,2300)
	assert(loot.labels[0].region==fallback.region)
	drops[10] = {2:10,3:60,4:100,5:74}
	loot.project(drops,items,icons,origin,area,Vector2.ZERO,1.0,null,2400)
	assert(loot.labels.is_empty() and not loot.headers.has(10))
	# Không có hình rơi riêng thì dùng hình trong túi, giữ đúng tỉ lệ, không rơi ra dấu hỏi.
	items["75"] = {"Name":"Quest","IconBundleDir":"bag","Icon":"key","MapSpriteBundleDir":"ground","MapSpriteAtlasName":"gear","View":"key"}
	icons["bag/key"] = [1,8,8,64,48]
	drops[10] = {2:10,3:60,4:100,5:75}
	loot.project(drops,items,icons,origin,area,Vector2.ZERO,1.0,null,2500)
	assert(loot.labels[0].sheet=="items1" and loot.labels[0].region==Rect2(8,8,64,48) and loot.labels[0].bounds==Rect2(-16,-12,32,24))
	print("PASS drop atlas, pivot, fallback, throw, rotation, opacity, volume and offscreen lifetime")
