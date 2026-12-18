extends RefCounted

const EffectText = preload("res://game/effect_text.gd")
static var buffs_core := KtmBuffs.new()

# Reserved by the original client. A definition alone does not start a visual effect.
const LEVEL_UP := 100000
const RANK_UP := 100001
const TARGET := 100002

var symbols := {}
var active := {}
var visuals := {}
var initial := {}
var refresh_frames := 0
# ktmcore/gameplay: the strip, its timers and removals come from ktmcore
# gameplay/buffs Buffs. The host keeps the event dictionaries and icons, and
# rebuilds `active` from the core slots in place.
var mirror := KtmBuffs.new()
var sources := {}
var icon_table := {}

# The text of one attribute string, empty when the skill summary applies.
func describe(attributes) -> Dictionary:
	var encoded := str(attributes) if attributes!=null else ""
	return {encoded:EffectText.describe(symbols,encoded,"")}

# One slot dictionary as the script keeps it, from a core slot row.
func fill(effect:Dictionary,row:Array) -> Dictionary:
	effect.merge({"id":row[0],"level":row[1],"name":row[2],"description":row[3],"icon":icon_table.get(row[4],[]),
		"timer":row[5],"attributes":row[6],"timed":row[7],"end":row[8],"source":sources.get(row[0],{})},true)
	return effect

func adopt():
	var previous := active
	active = {}
	for row in mirror.slots():
		active[row[0]] = fill(previous.get(row[0],{}),row)
	visuals = mirror.visuals()
	for id in sources.keys():
		if not active.has(id):
			sources.erase(id)

func reset():
	mirror.reset()
	sources.clear()
	clear_view()

func clear_view():
	active.clear()
	visuals.clear()
	initial.clear()
	refresh_frames = 0

func receive(skills:Dictionary,icons:Dictionary,event:Dictionary,now:int):
	icon_table = icons
	if mirror.receive(skills,event,now,describe(event.get(8,""))):
		sources[event[2]] = event
	adopt()

func start(skills:Dictionary,icons:Dictionary,entries,now:int):
	icon_table = icons
	sources.clear()
	var texts := {}
	if entries is Array:
		for entry in entries:
			texts.merge(describe(entry[6]))
			sources[entry[1]] = start_event(entry)
	mirror.start(skills,entries,now,texts)
	adopt()

# The event the original builds for a saved effect row.
static func start_event(entry) -> Dictionary:
	return {2:entry[1],3:0,4:entry[2],5:entry[3],6:entry[4],7:1,8:entry[6]}

static func clock(seconds:int) -> String:
	return buffs_core.clock(seconds)

func visible(now:int) -> Array:
	var rows:Array = mirror.visible(now)
	adopt()
	return rows.map(func(row): return active[row[0]])
