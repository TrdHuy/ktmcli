extends "res://ui/signet.gd"

func _ready():
	super._ready()
	tabs[0].text = "Bạc khóa"
	tabs[1].text = "Bạc"

func display(result:Dictionary,icons:Dictionary={},textures:Dictionary={}):
	super.display(result,icons,textures)
	if result.has("view") and result.view.target.is_empty():
		target.text = "Trang bị"
