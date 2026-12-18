extends RefCounted

# Each listing is a stack with its own database id. Repeated records in one
# update replace that stack, preserving the position where it was first seen.
static func listings(rows:Array,prices:Dictionary) -> Array:
	var by_id := {}
	for row in rows:
		if prices.has(row.id):
			row.price = prices[row.id]
			by_id[row.id] = row
	return by_id.values()

static func decorate(rows:Array,items:Dictionary,icons:Dictionary,rating) -> Array:
	var result := []
	for row in rows:
		var source:Dictionary = row.source
		var item:Dictionary = items.get(str(source[2]),{})
		if item.is_empty():
			continue
		var entry:Dictionary = row.duplicate()
		var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
		entry.icon = icons.get(key,[])
		entry.name = rating.label(item,source.get(4,0))
		if item.IsEquip:
			var score:Dictionary = rating.calculate(item,source.get(4,0),source.get(14) if source.get(14)!=null else {})
			entry.color = rating.score_color(score)
			entry.tier = preload("res://game/equipment.gd").tier(int(score.get("StarLevel",0)))
		result.append(entry)
	return result
