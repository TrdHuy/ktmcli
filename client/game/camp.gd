extends RefCounted

var invite_at := 0
var wine_at := 0
var warn_at := 0
var check_at := 0
var clear_at := 0
var ignored := {}
var awaiting := 0

func support(now:int,session:Dictionary,items:Dictionary) -> Dictionary:
	var result := {"invite":[]}
	var config:Dictionary = session.auto_config
	if config[1][14] and now>=invite_at:
		invite_at = now+5000
		if session.group_id!=-1 and session.group_size<6:
			for id in session.nearby:
				if session.nearby[id][34]==-1:
					result.invite.append(id)
	if not config[3][8] or now<wine_at:
		return result
	wine_at = now+2000
	if session.effects is Array and session.effects.any(func(effect): return effect[1]==378):
		return result
	if not session.goods is Array or not session.zones.values().any(func(area): return area[4]==20022):
		return result
	for row in session.goods:
		var item:Dictionary = items.get(str(row[2]),{})
		if row[9]>0 and item.get("DetailType")==1 and item.ParticularType>=48 and item.ParticularType<=52:
			result.wine = row[1]
			result.notice = "Tự dùng rượu - "+item.Name
	if not result.has("wine") and now>=warn_at:
		result.notice = "Không tìm thấy rượu!"
		warn_at = now+5000
	return result

func choose(now:int,hero:Vector2,points:Dictionary) -> int:
	if now<check_at:
		return -1
	check_at = now+2000
	if now>=clear_at:
		clear_at = now+10000
		ignored.clear()
	var selected := -1
	var best := INF
	for id in points:
		var row:Dictionary = points[id]
		if row[2]!=20016 or ignored.has(id):
			continue
		var distance := hero.distance_to(Vector2(row[4],row[5]))
		if distance<best:
			selected = id
			best = distance
	if selected>=0:
		ignored[selected] = true
	return selected
