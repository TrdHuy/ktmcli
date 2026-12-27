extends Control

# Each pair contains the half-star frame prefix followed by the full-star one.
const SETS := {"green":[3479,3481],"blue":[3480,3482],"purple":[3496,3498],"orange":[3492,3494],"yellow":[3499,3500]}
const DURATION := 2.0

class Sequence:
	var index := 0
	var elapsed := 0.0
	var count:int
	var first:int

	func _init(length:int,start:=1):
		count = length
		first = start

	func advance(dt:float) -> bool:
		elapsed += dt
		if elapsed<DURATION/count:
			return false
		elapsed = 0
		index = (index+1)%count
		return true

var full := 0
var half := false
var style := "green"
var tint := Color.WHITE
var sheet := {}
# Hai hình [đủ, nửa] của bộ Thủy Mặc, xem kit.gd. Rỗng thì dùng dãy hình theo phẩm chất.
var drawn := []
var whole_cycle := Sequence.new(1)
var half_cycle := Sequence.new(1)

func configure(units:int,quality:String,color:Color,textures:Dictionary,tooltip:=false):
	full = clampi(units/2,0,12)
	half = units>0 and units%2==1
	style = quality if SETS.has(quality) else "green"
	tint = color
	sheet = textures
	# Both tooltip cards override the yellow arrays to sizes 3 and 7.
	# The half-star array starts at 3499-2 and ends at 3499-4.
	var count := 1 if style=="green" else 10
	var custom := tooltip and style=="yellow"
	whole_cycle = Sequence.new(7 if custom else count)
	half_cycle = Sequence.new(3,2) if custom else Sequence.new(count)
	visible = units>0
	set_process(visible and style!="green" and not drawn)
	queue_redraw()

func frame(partial:bool) -> String:
	var id:int = SETS[style][0 if partial else 1]
	var cycle := half_cycle if partial else whole_cycle
	return "%d-%d"%[id,cycle.first+cycle.index]

func _process(dt:float):
	if not is_visible_in_tree() or style=="green":
		return
	# Each icon waits independently. Even after a slow frame the coroutine
	# advances once, then starts the next wait from that rendered frame.
	var full_changed := full>0 and whole_cycle.advance(dt)
	var half_changed := half and half_cycle.advance(dt)
	if full_changed or half_changed:
		queue_redraw()

func _draw():
	for i in full+int(half):
		var partial := i==full
		var pos := Vector2(i*24+11,12)
		var image:Texture2D = drawn[int(partial)] if drawn else sheet.get(frame(partial))
		if image:
			draw_texture_rect(image,Rect2(pos-Vector2(11,11),Vector2(22,22)),false)
		else:
			var points := PackedVector2Array()
			for j in (6 if partial else 10):
				points.append(pos+Vector2.UP.rotated(-j*PI/5)*(11 if j%2==0 else 5))
			draw_colored_polygon(points,tint)
