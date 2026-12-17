extends RefCounted

const Format = preload("res://game/tasks.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const NAMES := ["Bạc khóa","Bạc","Đồng","Đồng khóa"]

# ktmcore/scene: captions and gain notices come from ktmcore state/headers.
static func labels(funds:Array) -> Array:
	return Core.route("scene",&"KtmHeaders","wallet labels",func(core):
		var rows := []
		for index in 4:
			rows.append(core.wallet_label(index,funds[index]))
		return rows,
		script_labels.bind(funds))

static func messages(notices:Array) -> Array:
	return Core.route("scene",&"KtmHeaders","wallet messages",func(core):
		var output := []
		for value in notices:
			if value is String:
				output.append({"text":value,"money":false})
			else:
				var notice:Array = core.wallet(value.currency,value.amount)
				output.append({"money":true,"text":notice[0],"chat":{1:"",2:"",3:notice[1],4:0}})
		return output,
		script_messages.bind(notices))

static func script_labels(funds:Array) -> Array:
	var rows := []
	for index in 4:
		rows.append("%s  %s"%[NAMES[index],Format.money(funds[index])])
	return rows

static func script_messages(notices:Array) -> Array:
	var output := []
	for value in notices:
		if value is String:
			output.append({"text":value,"money":false})
		else:
			var name:String = NAMES[value.currency]
			var amount := Format.money(value.amount)
			output.append({"money":true,"text":"%s +%s"%[name,amount],"chat":{1:"",2:"",3:"Nhận được %s %s"%[amount,name],4:0}})
	return output
