extends SceneTree

var loot := preload("res://src/game/loot.gd").new()
const ITEMS := {"71":{"Name":"Test","View":"ring","MapSpriteBundleDir":"sheet","MapSpriteAtlasName":"items"}}
const ICONS := {"sheet/items/ring":[3,2,4,30,30]}
const AREA := Rect2(0,0,400,400)
var drops := {9:{2:9,3:60,4:100,5:71}}
var zones := PackedByteArray()

func sample(ms:int) -> Dictionary:
	loot.project(drops,ITEMS,ICONS,Vector2(0,300),AREA,Vector2.ZERO,1.0,null,ms,zones,16,35)
	return loot.labels[0]

func _initialize():
	check_drop_slots()
	zones.resize(256)
	zones[3*16+9] = 1
	var row := sample(0)
	assert(row.world==Vector2(60,130))
	row = sample(190)
	assert(row.world==Vector2(60,100))
	row = sample(210)
	assert(row.world==Vector2(60,106) and row.sort_at==row.world)
	assert(is_equal_approx(rad_to_deg(row.rotation),-108) and row.tint.a==0.5)
	row = sample(390)
	assert(row.world==Vector2(60,160) and row.sort_at==Vector2(60,106) and row.tint.a==0.5)
	assert(is_equal_approx(rad_to_deg(row.rotation),-81))
	row = sample(410)
	assert(row.sort_at==Vector2(60,166) and row.tint.a==1)
	row = sample(490)
	assert(row.world==Vector2(60,190))
	row = sample(530)
	assert(row.world==Vector2(60,190) and is_equal_approx(rad_to_deg(row.rotation),-54))
	sample(590)
	row = sample(690)
	assert(row.rotation==0 and row.sort_at==row.world)
	drops[9] = drops[9].duplicate()
	row = sample(800)
	assert(row.world==Vector2(60,130) and row.title=="")
	row = sample(1800)
	assert(row.world==Vector2(60,100) and is_equal_approx(rad_to_deg(row.rotation),-108))
	# Even long frames retain the last written height, including the apex.
	for ms in [2400,3000,3600,4200,4800]:
		assert(sample(ms).world==Vector2(60,100))
	assert(not loot.headers[9].toss)
	assert(loot.hit(Vector2(60,100))==9 and loot.hit(Vector2(60,200))==-1)
	assert(loot.order(drops[9],Vector2(60,100),null)=={"take":9,"goods":71})
	# A high visual can be clipped near the edge, but the logical drop and
	# header survive. Scrolling reveals the same sprite without a new toss.
	loot.project(drops,ITEMS,ICONS,Vector2(0,60),AREA.grow(120),Vector2.ZERO,1.0,null,4900)
	assert(not loot.labels and loot.headers.has(9) and drops[9][4]==100)
	assert(sample(5000).world==Vector2(60,100) and not loot.headers[9].toss)
	# Final samples from the single-precision reference coroutine.
	var heights := {24:12.5,30:9.99999,60:4.99998,90:3.33332,120:2.49999,144:2.08329,240:0.00004}
	for fps in heights:
		drops[9] = drops[9].duplicate()
		for i in range(fps+1):
			var now := 6000+int(1000.0*i/fps)
			loot.project(drops,ITEMS,ICONS,Vector2(0,300),AREA,Vector2.ZERO,1.0,null,now,zones,16,70,{},1.0/fps)
			row = loot.labels[0]
			if i==fps/6:
				assert(is_equal_approx(row.world.y,100))
		assert(row.rotation==0 and absf(200-row.world.y-heights[fps])<0.0001)
		assert(not loot.headers[9].toss and loot.headers[9].volume==0.7)
	print("PASS drop timing")
	quit()

func check_drop_slots():
	var ground := preload("res://src/game/loot.gd").new()
	var origin := Vector2(0,300)
	var items := {}
	var first
	var clock
	for i in 21:
		items[9] = {2:9,3:60,4:100,5:71}
		ground.project(items,ITEMS,ICONS,origin,AREA,Vector2.ZERO,1.0,null,i*1000)
		var body = ground.headers[9]
		if i==0:
			first = body
			clock = body.toss
			body.tint = Color.RED
			body.depth = 200
			body.toss.advance(0.3)
		else:
			assert(is_same(body,first)==(i==20))
			assert(is_same(body.toss,clock)==(i==20))
			assert(body.tint==Color.WHITE and body.depth==0 and body.toss.height==70)
			assert(body.toss.turns==5 and body.toss.rising and not body.toss.finished)
			assert(not ground.labels[0].title and is_same(body.row,items[9]))
	ground.project({},ITEMS,ICONS,origin,AREA,Vector2.ZERO,1.0,null,22000)
	items.clear()
	for id in range(1,102):
		items[id] = {2:id,3:50 if id<101 else 350,4:100,5:71}
	ground.project(items,ITEMS,ICONS,origin,AREA,Vector2.ZERO,1.0,null,23000)
	assert(ground.headers.size()==101 and ground.hit(Vector2(350,130))==101)
	ground.project({},ITEMS,ICONS,origin,AREA,Vector2.ZERO,1.0,null,24000)
	assert(ground.idle.size()==100 and not ground.headers and not ground.labels)
	print("PASS reused drop motion and identity, no stale metadata and pickup at capacity")
