extends Control

var split := {}
var popup := preload("res://ui/decision_popup.gd").new()

func _ready():
	hide()
	add_child(popup)
	popup.dialog.cancel.pressed.connect(hide)
	hidden.connect(clear)

func clear():
	split = {}
	popup.close()

func ask(intent:Dictionary,body:String):
	if visible:
		return
	show()
	match intent.action:
		"split":
			split = intent.duplicate()
			popup.ask(body,1,intent.item.count-1,1)
		"discard":
			var prefix := "Xác nhận vứt bỏ vật phẩm "
			popup.confirm("Vứt bỏ",prefix+body+"?",intent,[[body,"ffff00",prefix.length()]])
		"equip":
			popup.confirm("Thông báo",body,intent)
		_:
			hide()

func result() -> Dictionary:
	if not visible:
		return {}
	var next:Dictionary
	if split:
		var amount := popup.take()
		if amount.is_empty():
			return {}
		next = split.merged({"confirmed":true,"amount":amount.to_int()},true)
	else:
		next = popup.confirmed()
	if next:
		hide()
	return next
