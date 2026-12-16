extends "res://ui/number_popup.gd"

# A local confirmation shares the numeric dialog's full-screen input shield.
# Keep the selected territory or amount in the prompt until it is answered.
func confirm(title:String,body:String,order:Dictionary,spans:Array=[]):
	if dialog.visible:
		return
	layout()
	dialog.present({1:0,2:0,3:title,4:body,5:["1"],"guild":order,"highlights":spans},true)

func confirmed() -> Dictionary:
	if not dialog.events or dialog.events.front().get("op")!="guild":
		return {}
	var order:Dictionary = dialog.events.pop_front()
	if not order.get("accepted",false):
		return {}
	order.erase("accepted")
	order.confirmed = true
	return order
