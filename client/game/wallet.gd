extends RefCounted

const Format = preload("res://game/tasks.gd")
static var headers_core := KtmHeaders.new()
const NAMES := ["Bạc khóa","Bạc","Đồng","Đồng khóa"]

# ktmcore/scene: captions and gain notices come from ktmcore state/headers.
# PlayZone_Network.cs colors the line red and everything gained yellow.
static func gain(text:String) -> Dictionary:
	const LEAD := "Nhận được "
	return {1:"",2:"",3:"<color=red>%s<color=yellow>%s</color></color>"%[LEAD,text.trim_prefix(LEAD)],4:0}

static func labels(funds:Array) -> Array:
	var rows := []
	for index in 4:
		rows.append(headers_core.wallet_label(index,funds[index]))
	return rows

static func messages(notices:Array) -> Array:
	var output := []
	for value in notices:
		if value is String:
			output.append({"text":value,"money":false})
		else:
			var notice:Array = headers_core.wallet(value.currency,value.amount)
			output.append({"money":true,"text":notice[0],"chat":gain(notice[1])})
	return output
