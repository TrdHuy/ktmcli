extends "target_face.gd"

var element := Label.new()
var check_at := 0

func _ready():
	setup(false)
	caption(element,Rect2(260,34,100,32),23)

func dress(next):
	super.dress(next)
	kit.caption(element,25)

func clear():
	super.clear()
	element.text = ""
	check_at = 0

func display(id:int,monsters:Dictionary,elements:Dictionary,textures:Dictionary,now:int,active:bool,available:bool):
	if not active or id<=0:
		if role!=-1:
			clear()
		return
	var data:Dictionary = monsters.get(id,{})
	var valid:bool = data.get(1)==id
	var changed := role!=id
	if changed:
		clear()
		if not valid:
			return
		role = id
	if now>=check_at:
		if not valid:
			clear()
			return
		check_at = now+200
	visible = available
	if not visible or not valid:
		return
	if changed or not is_same(art,textures):
		decorate(textures)
		changed = true
	vitals(data,9)
	if changed or element.text.is_empty() or last_element!=data[4]:
		last_element = data[4]
		var school:Dictionary = elements.get(last_element,{})
		icon.texture = textures.get(school.icons[2]) if school else null
		icon.visible = icon.texture!=null
		element.visible = not icon.visible
		element.text = school.get("name","")
