extends RefCounted

var units := []
var portals := []
var clips := {}
var unavailable := {}
var pending := ""
var generation := 0
var live := false

func reset(playing:bool,markers:Dictionary):
	generation += 1
	live = playing
	units.clear()
	portals.clear()
	clips.clear()
	unavailable.clear()
	pending = ""
	if playing:
		for point in markers.get("portal",[]):
			portals.append([point[0],"portal",point[1],point[2],point[3],0,false])

func replace(data:Dictionary):
	if live and data.has("units"):
		units = data.units

func visible(area:Rect2,origin:Vector2) -> Array:
	var items := []
	if not live:
		return items
	for group in [portals,units]:
		for row in group:
			var pos := origin+Vector2(row[3],-row[4])
			if area.has_point(pos):
				var key := "%s/%d"%[str(row[1]),row[5]]
				items.append({"key":key,"pos":pos,"title":row[2] if row[2] is String else "",
					"hostile":row[6],"portal":row[1] is String})
	return items

func next(items:Array) -> Dictionary:
	if not pending.is_empty():
		return {}
	var keep := {}
	var request := {}
	for item in items:
		var key:String = item.key
		keep[key] = true
		if pending.is_empty() and not clips.has(key) and not unavailable.has(key):
			pending = key
			request = {"key":key,"generation":generation,"resource":key.get_slice("/",0),
				"direction":key.get_slice("/",1).to_int()}
	for key in clips.keys():
		if not keep.has(key):
			clips.erase(key)
	return request

func complete(request:Dictionary,clip:Dictionary):
	if request.generation!=generation or request.key!=pending:
		return
	if clip.is_empty():
		unavailable[pending] = true
	else:
		clips[pending] = clip
	pending = ""

func frame(item:Dictionary,elapsed:float) -> Dictionary:
	var clip = clips.get(item.key)
	if not clip:
		return {}
	var frames:Array = clip.frames
	var index := floori(fposmod(elapsed,1.0)*frames.size())%frames.size()
	return {"image":clip.image,"rect":frames[index]}
