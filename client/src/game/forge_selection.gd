extends RefCounted

static var forge_selection_core := KtmForgeSelection.new()

static func key(row:Dictionary) -> Array:
	return [row[1],row[2],row[11],row[9],row.get(10,0),row.get(4,0),row.get(14,{})]

static func snapshot(target:int,slots:Dictionary,stock:Dictionary,kind:int) -> Dictionary:
	var keys := {}
	if stock.has(target):
		keys[-1] = key(stock[target])
	for i in slots:
		keys[i] = key(stock[slots[i]])
	return {"kind":kind,"keys":keys.duplicate(true)}

# ktmcore/gameplay: the decision comes from ktmcore gameplay/bag ForgeEvent.
# key and snapshot only record the rows a window showed.
static func check(event:Dictionary,session:Dictionary,items:Dictionary,target:int,slots:Dictionary,kind:int) -> bool:
	return forge_selection_core.check(event,session.get("local_id",0),session.get("goods"),items,target,slots,kind)
