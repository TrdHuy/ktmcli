extends RefCounted

var bridge := KtmDraw.new()

const SIGNS := ["Kim","Mộc","Thủy","Hỏa","Thổ"]
var start := 0
var target := 0
var total := 0
var walked := 0.0
var speed := 0.0
var life := 0.0
var snap := false
var rolling := false
var selected := -1

const COLORS := ["ffea29","5eff29","29b4ff","ff2929","d3d1cf"]

static func describe(state:Dictionary,prayers:Array,skills:Dictionary,items:Dictionary,icons:Dictionary={}) -> Dictionary:
	var reader := KtmDraw.new()
	return reader.describe(state.key,prayers,skills,items,icons)

static func position(angle:int) -> int:
	var degree := absi(angle)%360
	if degree==0 or degree>288:
		return 1
	return 5-int((degree-1)/72.0)

static func destination(slot:int,offset:int) -> int:
	return (slot-1 if slot in [1,2,3,4] else 4)*72+offset

func snapshot() -> Array:
	return [start,target,total,walked,speed,life,snap,rolling,selected,angle()]

func restore(values:Array):
	start = values[0]
	target = values[1]
	total = values[2]
	walked = values[3]
	speed = values[4]
	life = values[5]
	snap = values[6]
	rolling = values[7]
	selected = values[8]

func apply(state:Dictionary,offset:int):
	var values:Array = bridge.apply_prayer(state,offset)
	restore(values)

func step(delta:float):
	if not rolling:
		return
	var values:Array = bridge.advance_prayer(delta)
	restore(values)

func angle() -> float:
	return start+walked if rolling else float(target)
