# Các loại điều kiện của kịch bản, và vài thứ phải đếm qua nhiều khung hình.
extends RefCounted

const Scenario = preload("contract/scenario.gd")
const Sight = preload("contract/sight.gd")

var idle := 0.0                 # giây không chạm, không đi, không đánh
var walked := 0                 # số ô tự đi kể từ lúc bước hiện
var made := 0                   # Sight.crafted lúc bước hiện
var last_map := -1
var last_cell := Vector2i.ZERO

# Tên lượt mà bước này thuộc về, rỗng khi là bước tự hiện.
static func starter(row:Dictionary) -> String:
	for rule in row.when:
		if rule["is"]=="started":
			return rule.name
	return ""

# read chỉ hợp lệ trong done, started chỉ trong when.
static func valid(rows,reading:bool) -> bool:
	return rows is Array and rows.all(func(rule): return rule is Dictionary and Scenario.CONDITIONS.has(rule.get("is")) \
		and rule.has_all(Scenario.CONDITIONS[rule["is"]]) and rule["is"]!=("started" if reading else "read") \
		and (rule["is"]!="quest" or rule.state in Scenario.QUEST_STATES))

func reset() -> void:
	idle = 0.0
	walked = 0
	last_map = -1

func observe(sight:Sight) -> void:
	var shift := (sight.cell-last_cell).abs()
	var moved := last_map==sight.map_id and shift!=Vector2i.ZERO
	if moved and not sight.pathing:
		walked += maxi(shift.x,shift.y)
	last_map = sight.map_id
	last_cell = sight.cell
	idle = 0.0 if moved or sight.touched or sight.pathing or sight.fighting or sight.auto else idle+sight.elapsed

func any(rows:Array,sight:Sight) -> bool:
	return rows.any(func(rule): return holds(rule,sight))

func all(rows:Array,sight:Sight) -> bool:
	return rows.all(func(rule): return holds(rule,sight))

func holds(rule:Dictionary,sight:Sight) -> bool:
	return test(rule,sight)!=(rule.get("not",false)==true)

# Số trong JSON là float, còn khóa của các bảng trong Sight là int.
func test(rule:Dictionary,sight:Sight) -> bool:
	match rule["is"]:
		"quest":
			if rule.state=="done":
				return sight.completed.has(int(rule.id))
			return sight.quest.get("id",0)==int(rule.id) and sight.quest.state==rule.state
		"quest_type": return sight.quest.get("state","")=="taken" and sight.quest.type==int(rule.type)
		"quest_ready": return sight.quest.get("state","")=="ready"
		"quest_any": return not sight.quest.is_empty()
		"level": return sight.level>=rule.min
		"joined": return sight.joined
		"dojo": return sight.dojo==int(rule.stage)
		"points": return sight.points>0
		"skill_points": return sight.skill_points>0
		"wearable": return sight.wearable
		"item": return sight.items.get(int(rule.id),0)>0
		"mount": return sight.mount
		"riding": return sight.riding
		"map": return sight.map_id==int(rule.id)
		"moved": return walked>=rule.cells
		"pathing": return sight.pathing
		"fighting": return sight.fighting
		"auto": return sight.auto
		"panel": return sight.panels.has(rule.name)
		"idle": return idle>=rule.seconds
		"product": return sight.product==int(rule.id)
		"crafted": return sight.crafted>made
		"craft_gene": return sight.craft_gene==int(rule.gene)
		"craft_trade": return sight.craft_trade==int(rule.id)
		"crafting": return sight.crafting
	# read: chỉ xong khi bấm Tiếp, xem next(). started: bước chỉ hiện trong lượt của start().
	return false
