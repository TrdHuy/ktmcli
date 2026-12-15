extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var packs = preload("res://infra/network/driver/drop_queue.gd").new()
var drops:Dictionary:
	get: return packs.live
var zones := {}
var points := {}
var residents := {}
var monsters := {}
var stage = preload("res://infra/network/driver/monster_queue.gd").new()
var changed := false
var watch := 0
var observed := []

func clear():
	observed.clear()
	packs.clear()
	zones.clear()
	points.clear()
	residents.clear()
	monsters.clear()
	stage.clear()
	changed = false

func receive(command:int,payload:PackedByteArray,map_id:int):
	match command:
		147,148:
			packs.receive(command,payload)
		50050:
			var area = Proto.decode("dynamic_area",Proto.unwrap(payload),[1,4])
			if area!=null:
				zones[area[1]] = area
				changed = true
		50039:
			var point = Proto.decode("grow_point_object",Proto.unwrap(payload),[1,2])
			if point!=null and not points.has(point[1]):
				points[point[1]] = point
				changed = true
		408:
			var npc = Proto.decode("npcrole",Proto.unwrap(payload),[1,2])
			if npc!=null and not residents.has(npc[1]):
				residents[npc[1]] = npc
				changed = true
		122:
			var monster = Proto.decode("monster_data",Proto.unwrap(payload),[1])
			if monster!=null:
				monsters[monster[1]] = monster
				stage.receive(monster)
				if watch and monster[11]==watch:
					observed.append(monster.duplicate())
				changed = true
		409,127,50040,50051:
			var fields := payload.get_string_from_utf8().split(":")
			if fields.size()!=2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
				return
			var id := fields[0].to_int()
			if command==409 and fields[1].to_int()==map_id:
				changed = residents.erase(id) or changed
			elif command==50040 and fields[1].to_int()==map_id:
				changed = points.erase(id) or changed
			elif command==50051 and fields[1].to_int()==map_id:
				changed = zones.erase(id) or changed
			elif command==127:
				if monsters.erase(id):
					stage.depart(id)
					changed = true

func drain() -> Dictionary:
	if not changed:
		return {}
	changed = false
	var units := []
	for record in residents.values():
		units.append([record[1],record[2],record[3],record[5],record[6],record[8],false])
	for record in stage.live.values():
		if record[9]>0:
			units.append([record[1],record[11],record[2],record[6],record[7],record[8],true])
	for point in points.values():
		units.append([point[1],point[2],point[3],point[4],point[5],0,false,true])
	for zone in zones.values():
		units.append([zone[1],zone[4],zone[5],zone[2],zone[3],0,false,true])
	var snapshot := {"units":units}
	if stage.inserted:
		snapshot.inserted = stage.inserted
		stage.inserted = 0
	if observed:
		snapshot.observed = observed
		observed = []
	return snapshot
