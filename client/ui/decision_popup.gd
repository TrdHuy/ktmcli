extends "res://ui/number_popup.gd"

# Keep the selected entity and amount local to the full-screen confirmation.
var pending := {}

func confirm(title:String,body:String,order:Dictionary,spans:Array=[]):
	if dialog.visible:
		return
	layout()
	pending = order.duplicate()
	dialog.present({1:0,2:0,3:title,4:body,5:["1"],"highlights":spans},true)

func confirmed() -> Dictionary:
	if not pending or not dialog.events:
		return {}
	var order := pending
	pending = {}
	if not dialog.events.pop_front().accepted:
		return {}
	order.confirmed = true
	return order

func close():
	pending = {}
	super.close()
