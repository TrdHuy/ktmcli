extends RefCounted

const ICONS := ["Colony Icon","Main Icon","Village Icon","Attack Icon"]
const SIZES := [Vector2(27,27),Vector2(32,33),Vector2(35,36),Vector2(24,23),Vector2(43,10),Vector2(43,10)]
const OFFSETS := [Vector2.ZERO,Vector2(0,-1.8),Vector2(1.5,-4.5),Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var spots := {}
var guilds := {}
var maps := {}
var disputed := false

func load_nodes(catalog:Dictionary,entries:Array):
	maps = catalog.maps
	spots.clear()
	disputed = false
	guilds.clear()
	for code in catalog.colonies:
		var info:Dictionary = catalog.colonies[code]
		spots[int(code)] = {"point":Vector2(info.PosX,info.PosY),"node":info,"color":Color.WHITE,"kind":0,"owner":null}
	for row in entries:
		var guild:int = row[1]
		if not guilds.has(guild):
			guilds[guild] = {"name":row[2],"color":Color.from_string(str(row[4]),Color.WHITE),"count":0}
		guilds[guild].count += 1
		if spots.has(int(row[3])):
			var spot:Dictionary = spots[int(row[3])]
			spot.color = Color.from_string(str(row[4]),Color.WHITE)
			spot.kind = int(row[5])
			spot.owner = row
	for spot in spots.values():
		if spot.kind in [3,4]:
			disputed = true
			break

func travel(id:int) -> Dictionary:
	if not spots.has(id):
		return {}
	var destination := int(spots[id].node.MapFightID)
	if not maps.has(str(destination)):
		return {"op":"world_travel","warning":"Bản đồ này chưa mở tranh đoạt!"}
	return {"op":"world_travel","destination":destination,"battle":true}

func detail(id:int) -> String:
	if not spots.has(id) or not maps.has(str(id)):
		return ""
	var spot:Dictionary = spots[id]
	var node:Dictionary = spot.node
	var name:String = maps.get(str(id),{}).get("Name","")
	var fight_id := int(node.MapFightID)
	var fight:String = maps.get(str(fight_id),{}).get("Name","Chưa mở" if fight_id==-1 else "")
	var kind := "Tân thủ thôn" if node.Type=="village" else "Dã ngoại"
	var owner := ""
	if spot.owner!=null and maps.has(str(fight_id)):
		kind = "Thành chính" if spot.kind==1 else ("Tân thủ thôn" if spot.kind==2 else "Dã ngoại")
		owner = "\n%s  ·  %d lãnh thổ  ·  Thuế %d%%"%[spot.owner[2],guilds[spot.owner[1]].count,spot.owner[6]]
	return "%s  %s  ·  %s\nChiến trường %s%s"%[name,"★".repeat(int(node.Star)),kind,fight,owner]
