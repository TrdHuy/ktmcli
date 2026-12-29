extends RefCounted

const Quick = preload("quickbar.gd")
const Intervals = preload("combat_intervals.gd")
const Aid = preload("aid.gd")
static var combat_run_core := KtmCombatRun.new()

# A positive mode is a button, a negative one owns a specific quest.
var mode := 0
# Manual casts use the most recent auto-fight mode even after it stops.
var training := false
var region := -1
var origin := Vector2.ZERO
var radius_check := 0
var return_at := 0
var pause_until := 0
var priority := {}
var slots := {}
var fallback := -1
var chosen := -1
# Vòng nút lúc dựng danh sách, và danh sách nào (false luyện công, true PK) đang lấy chiêu từ vòng nút.
var ring := []
var borrowed := {}

# ktmcore/gameplay: every step runs in ktmcore gameplay/combat_run on the
# state kept here, then the new state is written back. The scene and tests
# may change these fields between steps.
func state() -> Dictionary:
	return {"mode":mode,"training":training,"region":region,"origin":origin,"radius_check":radius_check,
		"return_at":return_at,"pause_until":pause_until,"priority":priority.duplicate(),
		"slots":{false:slots.get(false,[]).duplicate(),true:slots.get(true,[]).duplicate()},
		"fallback":fallback,"chosen":chosen}

enum Slots { KEEP, CLEAR, SET }

func apply(next:Dictionary,slot_mode:=Slots.KEEP):
	mode = next.mode
	training = next.training
	region = next.region
	origin = next.origin
	radius_check = next.radius_check
	return_at = next.return_at
	pause_until = next.pause_until
	priority = next.priority
	fallback = next.fallback
	chosen = next.chosen
	# An empty dictionary means the run has not been configured.
	if slot_mode==Slots.CLEAR:
		slots = {}
	elif slot_mode==Slots.SET:
		slots = next.slots
# The core returns the next state, alone or beside a result.
func applied(decided:Dictionary,slot_mode:=Slots.KEEP):
	var next:Dictionary = decided.get("state",decided)
	apply(next,slot_mode)
	if not decided.has("state"):
		return null
	var result := decided.duplicate()
	result.erase("state")
	return result

static func book_of(book):
	return book.core_book()

func reset():
	applied(combat_run_core.reset(state()),Slots.CLEAR)

func start(fight:int,map_id:int,point:Vector2,now:int):
	applied(combat_run_core.start(state(),fight,map_id,point,now),Slots.CLEAR)

func configure(train:Array,duel:Array,session:Dictionary,book,weapon:Dictionary,bar:=[]):
	var spells = book_of(book)
	if not spells:
		return
	var school := Aid.school(session,weapon)
	applied(combat_run_core.configure(state(),train,duel,spells,school,session.get("learned")),Slots.SET)
	ring = bar.duplicate()
	# Unity chỉ đánh bằng nút chính khi Thiết Lập Tự Đánh không có chiêu nào dùng được. Ở đây không có chiêu đánh nào thì
	# dùng cả vòng nút, buff trong danh sách vẫn giữ (#402).
	var lists := {}
	for pk in [false,true]:
		borrowed[pk] = not slots[pk].any(func(id): return Quick.strikes(book.skill(id)))
		lists[pk] = slots[pk]+(Quick.attacks(book.data.skills,bar) if borrowed[pk] else [])
	if borrowed[false] or borrowed[true]:
		applied(combat_run_core.configure(state(),lists[false],lists[true],spells,school,session.get("learned")),Slots.SET)

# active: các buff đang có trên người.
func select(pk:bool,main:int,session:Dictionary,book,active:=[]) -> int:
	var spells = book_of(book)
	if not spells:
		return -1
	var config:Dictionary = session.get("auto_config",{})
	# Chiêu lấy từ vòng nút thì luân phiên: chiêu chính thường không có hồi chiêu, xét theo thứ tự thì chỉ có nó được dùng.
	var combo:bool = borrowed.get(pk,false) or (config.get(1,{}).get(19,false) if pk else config.get(3,{}).get(10,false))
	# Unity giữ nút chính tới hết lượt sau một lần mọi chiêu cùng hồi. Bỏ, để chiêu hồi xong lại được dùng (#402).
	fallback = -1
	# Phần lớn buff không có hồi chiêu nên Unity dùng nó mãi, không tới lượt chiêu đánh. Ở đây còn buff thì bỏ qua (#402).
	var run := state()
	run.slots[pk] = run.slots[pk].filter(func(id): return id not in active or Quick.strikes(book.skill(id)))
	# Selection reads cooldowns and costs only; the school is not checked here.
	var chosen_skill = applied(combat_run_core.select(run,pk,main,spells,
		Aid.school(session,{}),session.get("learned"),session.get("vitals",{}).get("values",[]),session.get("now",0),combo))
	return chosen_skill.skill

func used():
	applied(combat_run_core.used(state()))

func before_attack(now:int,horse:bool,has_target:bool,position:Vector2,config:Dictionary) -> Dictionary:
	var farm:Dictionary = config.get(3,{})
	var radius = farm[2] if farm.get(1,false) else null
	return applied(combat_run_core.before_attack(state(),now,horse,has_target,position,radius))

func resume(now:int,fight:int,map_id:int,idle:bool) -> Dictionary:
	return applied(combat_run_core.resume(state(),now,fight,map_id,idle))
