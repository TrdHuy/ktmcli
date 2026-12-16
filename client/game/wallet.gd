extends RefCounted

const Format = preload("res://game/tasks.gd")
const NAMES := ["Bạc khóa","Bạc","Đồng","Đồng khóa"]

static func labels(funds:Array) -> Array:
	var rows := []
	for index in 4:
		rows.append("%s  %s"%[NAMES[index],Format.money(funds[index])])
	return rows

static func messages(notices:Array) -> Array:
	var output := []
	for value in notices:
		if value is String:
			output.append({"text":value,"money":false})
		else:
			var name:String = NAMES[value.currency]
			var amount := Format.money(value.amount)
			output.append({"money":true,"text":"%s +%s"%[name,amount],"chat":{1:"",2:"",3:"Nhận được %s %s"%[amount,name],4:0}})
	return output
