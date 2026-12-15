extends SceneTree

var loot := preload("res://game/loot.gd").new()
const ITEMS := {"71":{"Name":"Test","View":"ring","MapSpriteBundleDir":"sheet","MapSpriteAtlasName":"items"}}
const ICONS := {"sheet/items/ring":[3,2,4,30,30]}
const AREA := Rect2(0,0,400,400)
var drops := {9:{2:9,3:60,4:100,5:71}}
var zones := PackedByteArray()

func sample(ms:int) -> Dictionary:
	loot.project(drops,ITEMS,ICONS,Vector2(0,300),AREA,Vector2.ZERO,1.0,null,ms,zones,16,35)
	return loot.labels[0]

func _initialize():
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
	assert(row.world==Vector2(60,200) and is_equal_approx(rad_to_deg(row.rotation),-54))
	sample(590)
	row = sample(690)
	assert(row.rotation==0 and row.sort_at==row.world)
	drops[9] = drops[9].duplicate()
	row = sample(800)
	assert(row.world==Vector2(60,130) and row.title=="")
	row = sample(1800)
	assert(row.world==Vector2(60,200) and is_equal_approx(rad_to_deg(row.rotation),-108))
	for fps in [30,60,120]:
		drops[9] = drops[9].duplicate()
		for i in range(fps/2+1):
			var now := 2000+int(1000.0*i/fps)
			loot.project(drops,ITEMS,ICONS,Vector2(0,300),AREA,Vector2.ZERO,1.0,null,now,zones,16,70,{},1.0/fps)
			row = loot.labels[0]
			if i==fps/6:
				assert(is_equal_approx(row.world.y,100))
		assert(row.rotation==0 and row.world==Vector2(60,200))
		assert(not loot.headers[9].toss and loot.headers[9].volume==0.7)
	print("PASS drop timing")
	quit()
