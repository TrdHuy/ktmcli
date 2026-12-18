extends RefCounted

static func compare(path:String,layers,cache) -> int:
	var input := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while input.get_position()<input.get_length():
		var row:Dictionary = JSON.parse_string(input.get_line())
		var start := Vector2(row.start.x,row.start.y)
		var goal := Vector2(row.end.x,row.end.y)
		layers.configure(row.definition)
		layers.follow(start,0.0)
		var ids := func(value):return int(value)
		assert(layers.slots==row.initial.map(ids),str(row.id))
		cache.clear()
		cache.focus(layers.slots)
		var total:int = layers.slots.size()
		assert(total==60 and row.progress.size()==61)
		for done in total+1:
			assert(cache.percent(done,total)==row.progress[done])
		assert(cache.pending==layers.slots.filter(func(id):return id>0))
		layers.follow(goal,0.5)
		assert(layers.slots==row.after.map(ids),str(row.id))
		count += 1
	return count
