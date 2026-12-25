extends Node2D

const REFERENCE := Vector2(2230,1080)
var rows := []
var points := 0
var font := ThemeDB.fallback_font

func refresh(drops:Array) -> bool:
	if not drops and not rows:
		return false
	var ratio := get_viewport_rect().size/REFERENCE
	var next := maxi(1,roundi(24*minf(ratio.x,ratio.y)))
	var changed := next!=points
	points = next
	var count := 0
	for index in mini(drops.size(),preload("res://ui/hud/header_slots.gd").CAPACITY):
		var drop:Dictionary = drops[index]
		if not drop.title:
			continue
		var anchor:Vector2 = drop.header.round()
		if count==rows.size():
			rows.append({"anchor":anchor,"name":drop.title,"color":drop.color})
			changed = true
		else:
			var row:Dictionary = rows[count]
			if row.anchor!=anchor or row.name!=drop.title or row.color!=drop.color:
				row.anchor = anchor
				row.name = drop.title
				row.color = drop.color
				changed = true
		count += 1
	if count<rows.size():
		rows.resize(count)
		changed = true
	if changed:
		queue_redraw()
	return changed

func _draw():
	if rows.is_empty():
		return
	var offset := Vector2(300,font.get_descent(points))
	for row in rows:
		var at:Vector2 = row.anchor-offset
		draw_string_outline(font,at,row.name,HORIZONTAL_ALIGNMENT_CENTER,600,points,4,Color("16120f"))
		draw_string(font,at,row.name,HORIZONTAL_ALIGNMENT_CENTER,600,points,row.color)
