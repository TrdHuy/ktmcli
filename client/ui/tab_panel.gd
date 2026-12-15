extends ButtonGroup

# Assign the header state before showing its content. A native toggle may
# synchronously reenter this method, including on programmatic selection.
var changing := false

func select(headers:Array,pages:Array,index:int):
	if changing or index<0 or index>=headers.size() or headers.size()!=pages.size():
		return
	changing = true
	headers[index].button_pressed = true
	for i in pages.size():
		pages[i].visible = i==index
	changing = false
