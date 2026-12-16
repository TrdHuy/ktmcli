extends RefCounted

const Commerce = preload("res://game/commerce.gd")

# Each listing is a stack with its own database id. Repeated records in one
# update replace that stack, preserving the position where it was first seen.
static func listings(rows:Array,prices:Dictionary) -> Array:
	var bridge := Commerce.bridge()
	if bridge and Commerce.mode=="native":
		return bridge.listings(rows,prices)
	# Both versions annotate their input. Compare against a separate copy.
	var copy := rows.duplicate(true) if bridge else []
	var by_id := {}
	for row in rows:
		if prices.has(row.id):
			row.price = prices[row.id]
			by_id[row.id] = row
	var result := by_id.values()
	if bridge:
		Commerce.compare("listings",bridge.listings(copy,prices),result)
		Commerce.compare("prices",copy,rows)
	return result

static func decorate(rows:Array,items:Dictionary,icons:Dictionary,rating) -> Array:
	var core = rating.gear_core if Commerce.bridge() else null
	if core and Commerce.mode=="native":
		return core.stall_rows(rows,items,icons)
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
	if core:
		Commerce.compare("stall_rows",core.stall_rows(rows,items,icons),result)
	return result
