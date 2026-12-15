extends "res://ui/upgrade_list.gd"

var recipe := Button.new()
var product := Button.new()

func _ready():
	super._ready()
	bag.size.y = 183
	for i in 2:
		tabs[i].text = "Thành phẩm %d"%(i+1)
		var cell:Button = [recipe,product][i]
		add_child(cell)
		cell.position = Vector2(20,260+i*59)
		cell.size = Vector2(420,54)
		cell.clip_text = true
		cell.expand_icon = true
		cell.add_theme_constant_override("icon_max_width",42)
	recipe.pressed.connect(func():select(recipe.get_meta("entry"),-3))
	product.mouse_filter = Control.MOUSE_FILTER_IGNORE
	product.focus_mode = Control.FOCUS_NONE
	submit.text = "Nâng cấp trang bị"

func display(result:Dictionary,icons:Dictionary={},textures:Dictionary={}):
	super.display(result,icons,textures)
	if not result.has("view"):
		return
	var data:Dictionary = result.view
	if not data.target:
		target.text = "Trang bị"
	for i in 2:
		tabs[i].disabled = i>=data.count
	recipe.set_meta("entry",data.recipe)
	recipe.disabled = data.recipe.is_empty()
	recipe.text = data.recipe.get("name","Công thức")
	recipe.icon = texture(data.recipe,icons,textures)
	product.text = "Thành phẩm  "+data.product.get("name","")
	product.icon = texture(data.product,icons,textures)
	submit.disabled = not data.ready
