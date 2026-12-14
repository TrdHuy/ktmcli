extends RefCounted

const ICONS := ["Colony Icon","Main Icon","Village Icon","Attack Icon","Node","Node"]
var spots := {}
var guilds := {}
var maps := {}

func load_nodes(catalog:Dictionary,entries:Array):
	maps = catalog.maps
	spots.clear()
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

func detail(id:int) -> String:
	if not spots.has(id):
		return ""
	var spot:Dictionary = spots[id]
	var node:Dictionary = spot.node
	var name:String = maps.get(str(id),{}).get("Name","")
	var fight:String = maps.get(str(int(node.MapFightID)),{}).get("Name","Chưa mở")
	var kind := "Tân thủ thôn" if node.Type=="village" else "Dã ngoại"
	var owner := ""
	if spot.owner!=null:
		kind = "Thành chính" if spot.kind==1 else ("Tân thủ thôn" if spot.kind==2 else "Dã ngoại")
		owner = "\n%s  ·  %d lãnh thổ  ·  Thuế %d%%"%[spot.owner[2],guilds[spot.owner[1]].count,spot.owner[6]]
	return "%s  %s  ·  %s  ·  Chiến trường %s%s"%[name,"★".repeat(int(node.Star)),kind,fight,owner]
