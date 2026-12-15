extends "res://ui/item_box.gd"

var sheet:Texture2D
var effect := -1
var amount := 0
var highlighted := false
var pulse := -1
var frame := -1

func configure(row:Dictionary,textures:Dictionary):
	sheet = textures.get("lucky")
	amount = row.qty
	effect = row.effect if row.effect>=0 and row.effect<7 else -1
	highlighted = false
	pulse = -1
	frame = 0
	display(row if row.source else {},textures,false)
	quantity_visible = false

func animate(time:float,age:float):
	var next := floori(time*(12 if effect==0 else 15)) if effect>=0 else -1
	var mark := floori(age*20) if age>=0 and age<0.2 else -1
	if frame!=next or pulse!=mark:
		frame = next
		pulse = mark
		queue_redraw()

func _draw():
	super._draw()
	if sheet and effect>=0:
		draw_texture_rect_region(sheet,Rect2((size-Vector2(106,106))/2,Vector2(106,106)),Rect2(frame*80,893+80*effect,80,80))
	label(str(amount),size.y-3,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	if highlighted or pulse>=0:
		if sheet:
			var slot := 0 if highlighted else pulse
			draw_texture_rect_region(sheet,Rect2((size-Vector2(98,98))/2,Vector2(98,98)),Rect2(1434+slot*98,636,98,98))
		else:
			draw_rect(Rect2(Vector2.ZERO,size),Color.GOLD,false,4)
