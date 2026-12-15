extends RefCounted

const Activity = preload("res://infra/network/driver/activity.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const PAGES := {1:3,27:4,38:2,39:1}

static func decode(body:PackedByteArray,overview:Dictionary={}) -> Array:
	var data = Proto.decode("rechage_acitivty",Proto.unwrap(body))
	var result := []
	if not data:
		overview["invalid"] = true
		return result
	for activity in PAGES:
		var page = data[PAGES[activity]]
		if not page:
			continue
		var state = page[4 if activity==1 else 2]
		if not state:
			continue
		var fields = state.split(":")
		if fields.size()!=2 or (activity in [38,39] and not fields[1].is_valid_int()):
			if activity in [38,39]:
				overview["invalid_total"] = true
			continue
		overview[activity] = {"hint":Activity.hint(state),"amount":fields[1].to_int()}
		if not page[1]:
			continue
		if activity==1:
			if not fields[0].is_valid_int():
				continue
			var prizes := PackedStringArray()
			for item in page[1]:
				prizes.append("%d,%d"%[item[1],item[2]])
			result.append({"activity":1,"id":-1,"state":fields[0].to_int(),"goods":"|".join(prizes),"threshold":0,"amount":0})
			continue
		var buttons = fields[0].split(",")
		if buttons.size()!=page[1].size() or not fields[1].is_valid_int():
			continue
		var section := []
		for i in buttons.size():
			if not buttons[i].is_valid_int():
				section.clear()
				break
			var gift = page[1][i]
			section.append({"activity":activity,"id":gift[1],"state":buttons[i].to_int(),"goods":gift[3] if gift[3] else "","threshold":gift[2],"amount":fields[1].to_int()})
		result.append_array(section)
	return result

static func apply(rows:Array,body:PackedByteArray,tips:Array) -> bool:
	var fields := body.get_string_from_utf8().split(":")
	if fields.size()!=3 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
		return false
	var result := fields[0].to_int()
	var activity := fields[1].to_int()
	if not PAGES.has(activity):
		return false
	var errors := {-1:"Phúc lợi không tồn tại!",-20:"Túi đồ của bạn đã đầy, không thể nhận thưởng!",-10:"Bạn đã nhận thưởng gói phúc lợi này rồi!"}
	match activity:
		1:
			errors = {-1:"Bạn đã nhận thưởng ở mốc này rồi!",-20:"Túi của bạn đã đầy, không thể nhận thưởng!",-10:"Bạn chưa nạp thẻ!",-30:"Bạn chưa nạp thẻ!"}
		27:
			errors[-5] = "Hôm nay bạn chưa nạp đủ số lượng để nhận quà phúc lợi này!"
		38:
			errors[-30] = "Bạn chưa nạp đủ số lượng để nhận quà phúc lợi này!"
		39:
			errors[-30] = "Bạn chưa tiêu đủ số lượng để nhận quà phúc lợi này!"
	if errors.has(result):
		tips.append(errors[result])
		return false
	var states := fields[2].split(",")
	var group := rows.filter(func(row):return row.activity==activity)
	if not states[0].is_valid_int() or states.size()>group.size():
		return false
	# The reference reads the first value for every returned position.
	for index in states.size():
		group[index].state = states[0].to_int()
	return true
