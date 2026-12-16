extends RefCounted

# Directly drawn headers still have a per-prefab limit. DisplayUI requests
# one slot at activation, not once per frame. Never evict a living owner
# just because the draw order changed.
const CAPACITY := 500
var declined := {}

func crowded(count:int) -> bool:
	return count>CAPACITY or not declined.is_empty()

func reserve(sources:Dictionary,active:Dictionary,field:String):
	var available := CAPACITY
	var newcomers := []
	var missed := {}
	for key in sources:
		var owner = sources[key]
		if active.has(key) and is_same(active[key][field],owner):
			available -= 1
		elif declined.has(key) and is_same(declined[key],owner):
			missed[key] = owner
		else:
			newcomers.append(key)
	for i in range(available,newcomers.size()):
		var key = newcomers[i]
		missed[key] = sources[key]
	declined = missed
