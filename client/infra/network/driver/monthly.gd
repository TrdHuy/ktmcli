extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const ERRORS := ["","Không có thẻ tháng, không thể nhận thưởng!","Đã quá hạn nhận thưởng!","Đã nhận quà ngày hôm nay rồi!","Chưa đến thời gian nhận quà này!","Túi đồ không đủ khoảng trống!","Lỗi tham số!","Thiết lập hệ thống bị lỗi!","Thiết lập hệ thống bị lỗi!"]
var data := {}
var selected := -1

func state(day:int) -> int:
	if not data or not data[3] or day<1 or day>data[2]:
		return 2
	if day>data[3].length():
		return 0 if day==data[2] else 2
	return data[3].unicode_at(day-1)-48

func request(intent:Dictionary,role:int) -> Array:
	if not data:
		return []
	if intent.action=="buy" and not data[1]:
		return [811,""]
	if intent.action=="claim" and data[1] and intent.id>=1 and intent.id<=30 and state(intent.id)==0 and selected==-1:
		for gift in data[5][1]:
			if gift[1]==intent.id:
				selected = intent.id
				return [851,"%d:%d"%[role,selected]]
	return []

func update(code:int,body:PackedByteArray,tips:Array) -> Dictionary:
	if code==850:
		var page = Proto.decode("yue_ka_data",Proto.unwrap(body))
		if not page or not page[5] or not page[5][1]:
			return {}
		data = page
		selected = -1
	elif code==851 and selected>0:
		var fields := body.get_string_from_utf8().split(":")
		if fields.size()<2 or not fields[1].is_valid_int():
			return {}
		var error := fields[1].to_int()
		if error==0 and selected<=data[3].length():
			data[3] = data[3].left(selected-1)+"1"+data[3].substr(selected)
		elif error>0 and error<ERRORS.size():
			tips.append(ERRORS[error])
		selected = -1
	else:
		return {}
	var rows := []
	for gift in data[5][1]:
		var day:int = gift[1]
		var value := state(day)
		var status := 2 if value==1 else (1 if value==0 and data[1] and day<=30 else 0)
		rows.append({"id":day,"threshold":day,"goods":gift[2] if gift[2] else "","state":status,"available":value==0})
	return {"refresh":code==850,"kind":850,"rows":rows,"owned":data[1],"remaining":data[4],"credit":data[6],"slogan":data[7]}
