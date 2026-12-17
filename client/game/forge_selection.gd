extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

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
	return Core.route("gameplay",&"KtmForgeSelection","forge check",
		func(core): return core.check(event,session.get("local_id",0),session.get("goods"),items,target,slots,kind),
		script_check.bind(event,session,items,target,slots,kind))

static func script_check(event:Dictionary,session:Dictionary,items:Dictionary,target:int,slots:Dictionary,kind:int) -> bool:
	if event.action=="close":
		return true
	if event.get("owner",-1)!=session.get("local_id",0):
		return false
	var live := preload("res://game/bag_grid.gd").script_stock(session.goods,items)
	if event.action=="add":
		return live.has(event.id) and key(live[event.id])==event.key
	if event.action=="remove":
		var id:int = target if event.index==-1 else slots.get(event.index,-1)
		return live.has(id) and key(live[id])==event.key
	if event.action=="submit":
		if target!=-1 and not live.has(target):
			return false
		for id in slots.values():
			if not live.has(id):
				return false
		return event.selection==snapshot(target,slots,live,kind)
	return true
