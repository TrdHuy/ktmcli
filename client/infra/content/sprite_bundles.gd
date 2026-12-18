extends RefCounted

# An archive can be reopened during the ten-second grace period. Collection
# only drops this cache's references. A visible Control still owns its texture.
const PERIOD := 10000
var bundles := {}
var next_scan:int

func _init(now:int=Time.get_ticks_msec()):
	next_scan = now+PERIOD

func acquire(key:String,atlas:Dictionary) -> bool:
	if bundles.has(key):
		bundles[key].users += 1
		return true
	if key.is_empty() or atlas.is_empty():
		return false
	bundles[key] = {"users":1,"atlases":atlas,"last":0}
	return true

func references(key:String) -> int:
	return bundles[key].users if bundles.has(key) else 0

func atlas(key:String,name:String) -> Dictionary:
	return bundles[key].atlases.get(name.to_lower(),{}) if bundles.has(key) else {}

func lookup(key:String,name:String,sprite:String):
	return atlas(key,name).get(sprite)

func release(key:String,now:int=Time.get_ticks_msec()):
	if not bundles.has(key):
		return
	bundles[key].users -= 1
	bundles[key].last = now

func collect(now:int=Time.get_ticks_msec()):
	if now<next_scan:
		return
	next_scan = now+PERIOD
	for key in bundles.keys():
		var bundle:Dictionary = bundles[key]
		if bundle.users<=0 and now-bundle.last>=PERIOD:
			bundles.erase(key)
