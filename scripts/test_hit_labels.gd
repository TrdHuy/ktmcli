extends SceneTree

const Hits = preload("res://src/game/hits.gd")
const Index = preload("res://src/game/actors/sprite_index.gd")
const View = preload("res://src/ui/view.gd")

func _initialize():
	call_deferred("verify")

func verify():
	check_capacity()
	var hits := Hits.new()
	var hero := Vector2(230,400)
	var monsters := {80:{"point":Vector2(40,300)}}
	var people := {9:{"point":Vector2(161,200)}}
	var fallen := {}
	for target in [7,80,9]:
		for kind in [4,5,1,2,3]:
			hits.queue({"target":target,"leader":target==7,"monster":target==80,"show":true,
				"kind":kind,"amount":57,"taken":target==7},Vector2.ZERO)
	var origin := Vector2(72,902)
	var rows := hits.advance(0,origin,hero,people,monsters,fallen)
	assert(rows.size()==3 and rows[0].size==30 and rows[1].size==36)
	assert(rows[0].screen==Vector2(302,342) and rows[1].screen==Vector2(112,482))
	hero.x += 15
	people[9].point.x += 40
	monsters[80].point.x += 72
	assert(hits.advance(99,origin,hero,people,monsters,fallen).size()==3)
	rows = hits.advance(100,origin,hero,people,monsters,fallen)
	assert(rows.size()==6 and rows[3].size==30 and rows[4].size==46)
	assert(rows[3].point==hero and rows[4].point==monsters[80].point and rows[5].point==people[9].point)
	assert(rows[0].point.x==230 and rows[1].point.x==40 and rows[2].point.x==161)
	Index.new().release(people,9,{},hits)
	fallen[80] = monsters[80]
	monsters.clear()
	fallen[80].point = Vector2(500,100)
	rows = hits.advance(200,origin,hero,people,monsters,fallen)
	assert(rows.size()==8 and rows[7].point==fallen[80].point and rows[7].text=="Né")
	assert(not 9 in hits.waiting())
	var view := View.new()
	root.add_child(view)
	var overlay = view.hit_labels
	assert(overlay in view.layers.underlay.get_children())
	assert(overlay.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	var focus := Vector2(100,200)
	overlay.display({"hits":rows,"focus":focus,"zoom":2.0})
	assert(overlay.visible and overlay.project(Vector2(105,207))==Vector2(110,214))
	rows = hits.advance(300,origin)
	assert(rows[-1].text=="Hóa giải")
	rows = hits.advance(400,origin)
	assert(rows[-1].text=="Miễn dịch" and rows[-1].color==Color.WHITE)
	rows = hits.advance(750,origin+Vector2(25,30))
	assert(rows[0].screen==Vector2(327,322))
	rows = hits.advance(1900,origin)
	assert(rows.is_empty())
	overlay.display({"hits":rows})
	assert(not overlay.visible)
	view.free()
	print("PASS hit labels sample at playback, follow camera, preserve launched rows, pass through underlay")
	quit()

func check_capacity():
	var hits := Hits.new()
	for cycle in 2:
		for i in 501:
			var kinds := [1+i%3,4+i%2,5,4]
			for group in 4:
				hits.queue({"target":1000*group+i+1,"show":true,"monster":false,
					"kind":kinds[group],"taken":group==1,"amount":12},Vector2.ZERO)
		var rows := hits.advance(0,Vector2.ZERO)
		assert(rows.size()==2000)
		var totals := {}
		for row in rows:
			var key:int = row.size if row.number else 0
			totals[key] = totals.get(key,0)+1
		assert(totals=={0:500,30:500,46:500,36:500})
		assert(hits.waiting().is_empty() and hits.recent().size()==2004)
		if cycle==0:
			hits.clear()
	var dodge := {"target":501,"kind":1,"amount":0,"show":true,"monster":false}
	hits.queue(dodge,Vector2.ZERO)
	hits.advance(99,Vector2.ZERO)
	assert(501 in hits.waiting())
	assert(hits.advance(100,Vector2.ZERO).size()==2000)
	assert(hits.waiting().is_empty() and 501 in hits.recent())
	assert(hits.advance(1500,Vector2.ZERO).is_empty())
	hits.queue(dodge,Vector2.ZERO)
	assert(hits.advance(1501,Vector2.ZERO).size()==1)
