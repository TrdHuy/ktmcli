extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

var residents = preload("res://game/actors/resident_opacity.gd").new()
var units := []
var portals = preload("res://game/actors/portals.gd").new()
var clips := {}
var unavailable := {}
var pending := ""
var generation := 0
var moving := {}
var fallen := {}
var previous := {}
var live := false
const RAD_TO_DEG := Vector2(180.0/Vector2(PI,0).x,0).x
const Timers = preload("res://game/actors/timers.gd")
var watching := {}
const Player = preload("res://game/actors/monster_player.gd")
var players := {}
var tick := 0

# Reuse only animation clocks. Entity IDs, combat and movement stay owned
# by the live population, including while the actor is outside the viewport.
class Clocks:
	var idle:Array[Player] = []
	var count:int
	var limit:int

	func _init(initial:int,maximum:int):
		count = initial
		limit = maximum
		for i in initial:
			idle.append(Player.new())

	func take() -> Player:
		if idle:
			return idle.pop_front()
		if count>=limit:
			return null
		count += 1
		return Player.new()

var monsters := Clocks.new(20,1000)
var npcs := Clocks.new(20,100)
var gathering := Clocks.new(10,100)
var zones := Clocks.new(5,100)
var gates := Clocks.new(3,10)

func clocks(actor:Array) -> Clocks:
	if actor[1] is String:
		return gates
	if actor[2]:
		return monsters
	if actor.size()>3:
		if actor[3]=="gather":
			return gathering
		if actor[3]=="zone":
			return zones
	return npcs

func release_track(actor:Array):
	var track:Player = players.get(actor)
	if track:
		players.erase(actor)
		track.clear()
		clocks(actor).idle.append(track)

func reset(playing:bool,markers:Dictionary,maps=null):
	generation += 1
	watching.clear()
	for actor in players.keys():
		release_track(actor)
	live = playing
	units.clear()
	residents.replace([],Time.get_ticks_msec())
	residents.changes.clear()
	moving = {}
	fallen = {}
	previous.clear()
	portals.reset(playing,markers.get("portal",[]),maps,Time.get_ticks_msec())
	clips.clear()
	unavailable.clear()
	pending = ""

func replace(data:Dictionary):
	if live and data.has("units"):
		units = data.units
		residents.replace(units,Time.get_ticks_msec())

# A new spawn can reuse the exact same ID and template in one scene tick.
# Keep the shared clip, but never carry the old action or its last drawn pose.
func respawn(id:int,template:int):
	var actor := [id,template,true]
	release_track(actor)
	previous.erase(actor)

func retire_npc(id:int,template:int):
	var actor := [id,template,false]
	release_track(actor)
	previous.erase(actor)
	watching.erase(id)
	residents.active.erase(id)

# Both forms use the same timer. A newer turn replaces the prior turn
# without advancing any other actor or overwriting its base direction.
func turn_for(id:int,direction:int,now:int,delay_ms:int):
	var timers := Timers.new()
	timers.once("turn",now,delay_ms)
	watching[id] = {"timers":timers,"direction":direction}

func watch(id:int,hero:Vector2,now:int,duration:=10.0):
	var timers := Timers.new()
	timers.repeat("turn",now,duration,200)
	watching[id] = {"timers":timers,"direction":0}
	orient_one(id,hero,now)

func orient(hero:Vector2,now:int):
	if not watching:
		return
	for id in watching.keys():
		orient_one(id,hero,now)

func orient_one(id:int,hero:Vector2,now:int):
	var job:Dictionary = watching[id]
	var index := units.find_custom(func(row): return row[0]==id and not row[6] and row.size()==7)
	if index<0:
		watching.erase(id)
		return
	var action:int = job.timers.advance("turn",now)
	if action==Timers.WAITING:
		return
	if action==Timers.DONE:
		watching.erase(id)
		return
	var row:Array = units[index]
	job.direction = Core.route("scene",&"KtmCrowd","crowd facing",func(core): return core.facing(hero,Vector2(row[3],row[4])),
		script_facing.bind(hero,row))

# ktmcore/scene: resident facing and clip requests come from ktmcore
# state/crowd. Timers, the clip data and the drawn items stay here.
static func script_facing(hero:Vector2,row:Array) -> int:
	var delta := hero-Vector2(row[3],row[4])
	# The single-precision conversion and wrap precede the 22.5 degree test.
	# Rounding a negative bearing directly can select the neighbouring pose.
	var radians := Vector2(atan2(delta.y,delta.x),0).x
	var degrees := Vector2(radians*RAD_TO_DEG,0).x
	if degrees<0:
		degrees = Vector2(degrees+360.0,0).x
	return posmod(6-floori((degrees+22.5)/45.0),8)

func visible(area:Rect2,origin:Vector2) -> Array:
	var items := []
	if not live:
		return items
	var remains := []
	for actor in fallen.values():
		remains.append(actor.row)
	for group in [portals.units,units,remains]:
		for row in group:
			var unit:Dictionary = moving.get(row[0],fallen.get(row[0],{})) if row[6] else {}
			var point:Vector2 = unit.point if unit else Vector2(row[3],row[4])
			var pos := origin+point*Vector2(1,-1)
			if area.has_point(pos):
				var heading:int = unit.motion.facing if unit else row[5]
				if not row[6] and row.size()==7 and row[1] is int and watching.has(row[0]):
					heading = watching[row[0]].direction
				if heading==-1:
					heading = 0
				var action:String = unit.get("action","normalstand1")
				var actor:Array = row[7] if row.size()>7 and row[7] is Array else [row[0],row[1],row[6]]
				var track:Player = players.get(actor)
				if track and track.resume_stand:
					# Both idle stances resume through Stand after Hide NPC.
					if action=="fightstand":
						action = "normalstand1"
					else:
						track.resume_stand = false
				var key := "%s/%d/%s"%[str(row[1]),heading,action]
				if unavailable.has(key) and action!="normalstand1":
					key = "%s/%d/normalstand1"%[str(row[1]),heading]
				var visual:Dictionary = row[7] if row[1] is String else unit
				var depth:float = point.y
				if row[1] is String:
					depth = visual.get("depth",depth)
				elif unit.has("conditions"):
					depth = unit.conditions.opacity.depth
				elif unit.has("opacity"):
					depth = unit.opacity.depth
				elif residents.active.has(row[0]):
					depth = residents.active[row[0]].opacity.depth
				items.append({"depth":depth,"trail":unit.dash.trail if unit.has("dash") else null,"key":key,"actor":actor,"pos":pos,"title":row[2] if row[2] is String else "",
					"tint":visual.get("tint",Color.WHITE) if row[6] or row[1] is String else residents.tint(row[0]),"phase":visual.get("phase",-1.0),"hostile":row[6],"portal":row[1] is String})
	return items

func request_for(key:String) -> Dictionary:
	return {"key":key,"generation":generation,"resource":key.get_slice("/",0),
		"direction":key.get_slice("/",1).to_int(),"motion":key.get_slice("/",2)}

# The cache as the core reads it, with actors replaced by handles.
func cache_state(handles:Dictionary) -> Dictionary:
	var last := []
	for actor in previous:
		last.append([handle(handles,actor),previous[actor]])
	return {"live":live,"generation":generation,"pending":pending,"clips":clips.keys(),
		"unavailable":unavailable.keys(),"previous":last}

static func handle(handles:Dictionary,actor) -> int:
	if not handles.has(actor):
		handles[actor] = handles.size()
	return handles[actor]

func next(items:Array,display:Array=[]) -> Dictionary:
	var core = Core.stateless("scene",&"KtmCrowd")
	if not core:
		return script_next(items,display)
	if not live or not pending.is_empty():
		return {}
	var handles := {}
	var host := cache_state(handles)
	var rows := []
	for item in items:
		var hidden:bool = display and not item.portal and item.get("prefs",display)[7]!=0
		rows.append([handle(handles,item.actor),item.key,hidden])
	var decided:Dictionary = core.next(host,rows)
	var actors := handles.keys()
	var last := {}
	for row in decided.previous:
		last[actors[row[0]]] = row[1]
	var request:Dictionary = request_for(decided.request) if decided.request else {}
	if Core.mode("scene")!="native":
		var original := script_next(items,display)
		var kept:Array = clips.keys()
		kept.sort()
		Core.check("scene","crowd request",[request,last,decided.clips],[original,previous,kept])
		return original
	previous = last
	var kept := {}
	for key in decided.clips:
		kept[key] = true
	for key in clips.keys():
		if not kept.has(key):
			clips.erase(key)
	pending = decided.request
	return request

func script_next(items:Array,display:Array=[]) -> Dictionary:
	if not live or not pending.is_empty():
		return {}
	var keep := {}
	var active := {}
	var request := {}
	for item in items:
		if display and not item.portal and item.get("prefs",display)[7]!=0:
			continue
		var key:String = item.key
		keep[key] = true
		if clips.has(key):
			active[item.actor] = key
		elif previous.has(item.actor):
			active[item.actor] = previous[item.actor]
			keep[previous[item.actor]] = true
		if pending.is_empty() and not clips.has(key) and not unavailable.has(key):
			pending = key
			request = request_for(key)
	previous = active
	for key in clips.keys():
		if not keep.has(key):
			clips.erase(key)
	return request

func complete(request:Dictionary,clip:Dictionary):
	var core = Core.stateless("scene",&"KtmCrowd")
	if not core:
		return script_complete(request,clip)
	var accepted:bool = request.generation==generation and request.key==pending
	var decided:bool = core.complete(cache_state({}),request.key,request.generation,not clip.is_empty())
	if Core.mode("scene")=="native":
		accepted = decided
	else:
		Core.check("scene","crowd complete",decided,accepted)
	if not accepted:
		return
	if clip.is_empty():
		unavailable[pending] = true
	else:
		clips[pending] = clip
	pending = ""

func script_complete(request:Dictionary,clip:Dictionary):
	if request.generation!=generation or request.key!=pending:
		return
	if clip.is_empty():
		unavailable[pending] = true
	else:
		clips[pending] = clip
	pending = ""

func animate(items:Array,now:float,display:Array):
	tick += 1
	var seen := 0
	var reclaimed := false
	for item in items:
		var actor:Array = item.actor
		var track:Player = players.get(actor)
		if track==null:
			var pool := clocks(actor)
			track = pool.take()
			# The previous frame can still own every clock during a viewport
			# change. Only build the full lookup if a group actually fills.
			if not track and not reclaimed:
				reclaimed = true
				var visible_now := {}
				for row in items:
					visible_now[row.actor] = true
				for old in players.keys():
					if not visible_now.has(old):
						release_track(old)
				track = pool.take()
			if not track:
				item.silent = true
				item.slot = -1
				continue
			players[actor] = track
		if track.seen!=tick:
			track.seen = tick
			seen += 1
		if not item.portal and item.get("prefs",display)[7]!=0:
			if item.get("trail"):
				var unit:Dictionary = moving.get(actor[0],{})
				if unit.has("dash"):
					unit.dash.stop_trail()
				item.trail = null
			track.disabled = true
			track.resume_stand = true
			track.image = null
			track.rect = null
			item.silent = true
			continue
		var clip:Dictionary = clips.get(item.key,{})
		if not clip:
			# A network load keeps the last fully rendered frame, including
			# when an intervening attack ended without producing any sprite.
			if track.image!=null:
				item.held = {"image":track.image,"rect":track.rect}
			item.slot = -1
			track.key = ""
			continue
		var unit:Dictionary = moving.get(actor[0],fallen.get(actor[0],{})) if item.hostile else {}
		var revision:int = unit.get("animation_serial",0)
		if track.disabled or track.key!=item.key or track.serial!=revision:
			track.bind(item.key,revision,unit,now)
			track.disabled = false
		var count:int = clip.frames.size()
		var slot := track.sample(now,count,false)
		item.slot = slot
		item.silent = not track.voiced
		item.first = track.cursor==0
		if slot>=0:
			track.image = clip.image
			track.rect = clip.frames[slot]
			item.phase = float(slot)/count
		elif track.image!=null:
			# A carried attack may finish before assigning a sprite.
			item.held = {"image":track.image,"rect":track.rect}
	if players.size()!=seen:
		for actor in players.keys():
			if players[actor].seen!=tick:
				release_track(actor)

func frame(item:Dictionary,elapsed:float) -> Dictionary:
	if item.get("slot",0)<0:
		return item.get("held",{})
	var clip = clips.get(item.key,clips.get(previous.get(item.actor,"")))
	if not clip:
		return {}
	var frames:Array = clip.frames
	var phase:float = item.phase if item.phase>=0 else fposmod(elapsed,1.0)
	var index:int = item.get("slot",mini(floori(phase*frames.size()),frames.size()-1))
	if index>=frames.size():
		return {}
	return {"image":clip.image,"rect":frames[index]}

func sounds(items:Array,elapsed:float) -> Dictionary:
	var cues := {}
	for item in items:
		if item.portal or item.get("silent",false) or not clips.has(item.key):
			continue
		var clip:Dictionary = clips[item.key]
		if not clip.get("sound"):
			continue
		var phase:float = item.phase if item.phase>=0 else fposmod(elapsed,1.0)
		var frame_id:int = item.get("slot",floori(phase*clip.frames.size()))
		cues[item.actor] = {"action":item.key.get_slice("/",2),"first":item.get("first",frame_id==0),
			"phase":phase,"clip":clip.sound}
		if item.has("prefs"):
			cues[item.actor].volume = item.prefs[1]
	return cues
