extends RefCounted

# List-based bag views follow the same slot order as the inventory grid.
# Retain row references so the caller can reconcile local selections by DB id.
static func rows(goods,items:Dictionary) -> Array:
	var indexed := {}
	var unindexed := []
	if goods is Array:
		for row in goods:
			if not row or row[3]>=0 or row.get(7,0)!=0 or row[9]<=0:
				continue
			if row.has(11):
				if row[11]>=0:
					indexed[row[11]] = row
			else:
				unindexed.append(row)
	var indices := indexed.keys()
	indices.sort()
	var ordered := []
	for index in indices:
		ordered.append(indexed[index])
	ordered.append_array(unindexed)
	return ordered.filter(func(row): return items.has(str(row[2])))

static func stock(goods,items:Dictionary) -> Dictionary:
	var result := {}
	for row in rows(goods,items):
		result[row[1]] = row
	return result
