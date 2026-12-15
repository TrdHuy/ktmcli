extends Control

# Each pair contains the half-star frame prefix followed by the full-star one.
const SETS := {"green":[3479,3481],"blue":[3480,3482],"purple":[3496,3498],"orange":[3492,3494],"yellow":[3499,3500]}
var full := 0
var half := false
var style := "green"
var tint := Color.WHITE
var sheet := {}
var elapsed := 0.0

func configure(units:int,quality:String,color:Color,textures:Dictionary):
	full = clampi(units/2,0,12)
	half = units>0 and units%2==1
	style = quality if SETS.has(quality) else "green"
	tint = color
	sheet = textures
	elapsed = 0
	visible = units>0
	set_process(visible and style!="green")
	queue_redraw()

func frame(partial:bool) -> String:
	var id:int = SETS[style][0 if partial else 1]
	var n := 1
	if style=="yellow":
		# The tooltip overrides the generic yellow set to seven frames.
		n = (int(elapsed*3.5)+1)%7+1 if partial else int(elapsed*3.5)%7+1
	elif style!="green":
		n = int(elapsed*5)%10+1
	return "%d-%d"%[id,n]

func _process(dt:float):
	if not is_visible_in_tree():
		return
	var before := frame(false)
	elapsed = fmod(elapsed+dt,2.0)
	if before!=frame(false):
		queue_redraw()

func _draw():
	for i in full+int(half):
		var partial := i==full
		var pos := Vector2(i*24+11,12)
		var image:Texture2D = sheet.get(frame(partial))
		if image:
			draw_texture_rect(image,Rect2(pos-Vector2(11,11),Vector2(22,22)),false)
		else:
			var points := PackedVector2Array()
			for j in (6 if partial else 10):
				points.append(pos+Vector2.UP.rotated(-j*PI/5)*(11 if j%2==0 else 5))
			draw_colored_polygon(points,tint)
