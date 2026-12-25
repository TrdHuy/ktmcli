extends Button

var current := 0
var requested := 0

func _ready():
	hide()
	position = Vector2(700,380)
	size = Vector2(198,52)
	clip_text = true
	pressed.connect(func():requested = current)

func display(target:Dictionary,available:bool):
	current = target.get("id",0)
	visible = available and current>0
	text = target.get("name","")
	if not visible:
		requested = 0

func take() -> int:
	var result := requested
	requested = 0
	return result
