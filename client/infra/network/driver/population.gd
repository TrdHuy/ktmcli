extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var packs = preload("res://infra/network/driver/drop_queue.gd").new()
var drops:Dictionary:
	get: return packs.live
const Objects = preload("res://infra/network/driver/field_objects.gd")
var areas = Objects.new(Objects.AREA_BASE)
var plants = Objects.new(Objects.POINT_BASE)
var zones:Dictionary:
	get: return areas.live
var points:Dictionary:
	get: return plants.live
var residents := {}
var monsters := {}
var stage = preload("res://infra/network/driver/monster_queue.gd").new()
var changed := false
var watch := 0
var observed := []
var departed_npcs := []
var departed_points := []
var npc_revision := 0

# A task broadcast applies to the scene objects that already exist.
# Store it on the live instance, not the template or any queued spawn.
func mark_tasks(updates:Dictionary,previous=null):
	# Replacing the saved list does not broadcast "none" to omitted NPCs.
	# Keep the initial state on this lifetime only, never on a respawn.
	if previous:
		var prior := {}
		for row in previous:
			if not prior.has(row[1]):
				prior[row[1]] = row[2]
		for npc in residents.values():
			if not npc.has("scene_task") and prior.has(npc[2]):
				npc.scene_task = prior[npc[2]]
	if not updates:
		return
	var touched := false
	for npc in residents.values():
		if updates.has(npc[2]):
			npc.scene_task = updates[npc[2]]
			touched = true
	if touched:
		npc_revision += 1
	for monster in stage.live.values():
		if updates.has(monster[11]):
			monster.scene_task = updates[monster[11]]
	for point in points.values():
		if updates.has(point[2]):
			point.scene_task = updates[point[2]]
	for area in zones.values():
		if updates.has(area[4]):
			area.scene_task = updates[area[4]]

func clear():
	observed.clear()
	departed_npcs.clear()
	departed_points.clear()
	packs.clear()
	areas.clear()
	plants.clear()
	residents.clear()
	monsters.clear()
	stage.clear()
	changed = false

func receive(command:int,payload:PackedByteArray,map_id:int):
	match command:
		147,148:
			packs.receive(command,payload)
		50050:
			areas.receive(payload)
		50039:
			plants.receive(payload)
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
				if residents.erase(id):
					departed_npcs.append(id)
					changed = true
			elif command==50040 and fields[1].to_int()==map_id:
				if plants.erase(id):
					departed_points.append(id)
					changed = true
			elif command==50051 and fields[1].to_int()==map_id:
				changed = areas.erase(id) or changed
			elif command==127:
				if monsters.erase(id):
					stage.depart(id)
					changed = true

func advance_objects(frame:int):
	changed = plants.advance(frame) or changed
	changed = areas.advance(frame) or changed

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
	units.append_array(plants.rows.values())
	units.append_array(areas.rows.values())
	var snapshot := {"units":units}
	# A snapshot alone loses removal order, which determines slot reuse.
	if departed_npcs:
		snapshot.departed_npcs = departed_npcs
		departed_npcs = []
	if departed_points:
		snapshot.departed_points = departed_points
		departed_points = []
	if stage.inserted:
		snapshot.inserted = stage.inserted
		stage.inserted = 0
	if observed:
		snapshot.observed = observed
		observed = []
	return snapshot
