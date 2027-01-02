extends RefCounted

const Relations = preload("relations.gd")
const Quick = preload("quickbar.gd")
const Aid = preload("aid.gd")
static var casting_core := KtmCasting.new()
const DEAD := "Các hạ đã tử nạn, không thể sử dụng kỹ năng!"
const NOBODY := "Không tìm thấy mục tiêu xung quanh!"            # câu của ktmcore
const STALL := "Trong trạng thái bán hàng không thể sử dụng kỹ năng!"
var directional := false
var waiting := false
var selected := -1
var pending := -1
var chasing := -1
var radius := 0

# ktmcore/gameplay: target choice and cast preparation run in ktmcore
# gameplay/targeting on the state kept here. The scene also writes these
# fields directly, so each step loads them and writes the new values back.
func state() -> Dictionary:
	return {"directional":directional,"waiting":waiting,"selected":selected,"pending":pending,
		"chasing":chasing,"radius":radius}

func apply(next:Dictionary):
	directional = next.directional
	waiting = next.waiting
	selected = next.selected
	pending = next.pending
	chasing = next.chasing
	radius = next.radius
# The core returns the next state, alone or beside a result.
func applied(decided:Dictionary):
	var next:Dictionary = decided.get("state",decided)
	apply(next)
	if not decided.has("state"):
		return null
	var result := decided.duplicate()
	result.erase("state")
	return result

# [id, x, y, hp, camp, type, live point or null] in scene order.
static func mob_rows(monsters:Dictionary,creatures:Dictionary={}) -> Array:
	var rows := []
	for id in monsters:
		var row:Dictionary = monsters[id]
		if row.is_empty():
			continue
		rows.append([id,row[6],row[7],row[9],row.get(12,-1),row.get(17,-1),creatures[id].point if creatures.has(id) else null])
	return rows

# [id, point, nearby, alive, attackable] from the relation layer.
static func people_rows(data:Dictionary,players:Dictionary,allowed:bool) -> Array:
	var rows := []
	for id in players:
		var unit:Dictionary = players[id]
		rows.append([id,unit.point,data.get("nearby",{}).has(id),Relations.alive(data,id,unit),Relations.attackable(data,id,allowed)])
	return rows

func reset():
	applied(casting_core.reset(state()))

func resolve(code:int) -> String:
	var message = applied(casting_core.resolve(state(),code))
	return message.message

static func eligible(row:Dictionary,camp:int) -> bool:
	return not row.is_empty() and row[9]>0 and Relations.camp_enemy(camp,row[12],row[17])

func closest(monsters:Dictionary,camp:int,pos:Vector2) -> int:
	return casting_core.closest(state(),mob_rows(monsters),camp,pos)

static func mob_position(id:int,row:Dictionary,creatures:Dictionary) -> Vector2:
	if creatures.has(id):
		return creatures[id].point
	return Vector2(row[6],row[7])

# This second pass happens just before casting, after the attack-range priorities.
# It uses only distance and the live target state, never the HP/element ordering.
func choose_target(skill:Dictionary,data:Dictionary,hero:Vector2,players:Dictionary,allowed:bool,
		training:bool,find_nearest:bool,creatures:Dictionary) -> Dictionary:
	return casting_core.choose_target(state(),skill.Type,skill.TargetType,mob_rows(data.get("monsters",{}),creatures),
		people_rows(data,players,allowed),hero,data.get("camp",0),allowed,training,find_nearest)

# Không có mục tiêu thì peer chỉ có id -1, không có point; ktmcore thấy id đó sẽ trả câu báo.
func prepare(id:int,book,weapon:Dictionary,session:Dictionary,pos:Vector2,direction:int,again:bool,ally:int=-1,peer:Dictionary={},ignore_target:=false) -> Dictionary:
	var spells = book.core_book()
	if not spells:
		return {}
	return applied(casting_core.prepare(state(),id,spells,Aid.school(session,weapon),session.get("learned"),
		session.get("vitals",{}).get("values",[]),session.get("now",0),mob_rows(session.get("monsters",{})),pos,
		session.get("camp",0),direction,again,session.get("has_stall",false),ally,[peer.id,peer.get("point",pos)] if peer else null,ignore_target))
