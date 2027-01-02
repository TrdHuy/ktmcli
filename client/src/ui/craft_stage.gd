# Khung giữa của bảng Kỹ Năng Sống: món đang chọn lơ lửng trên đài, linh trận và hiệu ứng chế tác (KiemTheMobile#492).
# Hiệu ứng chỉ để nhìn, không giữ lại lần chế nào: lần sau tới sớm thì hiệu ứng cũ nhường ngay.
extends Control

const GOLD := Color("ffd77a")
const CENTER := Vector2(307,300)
const FULL := 1.1              # giây của lúc khai phẩm
const BRIEF := 0.4             # bản ngắn khi còn lần sau trong đợt
const SPARKS := 46
# Ba dải sáng bay quanh món: bán kính ngang, cao, chiều cao tâm, lệch pha.
const RIBBONS := [[225.0,64.0,330.0,0.0],[185.0,50.0,400.0,2.1],[245.0,58.0,250.0,4.2]]

var kit = null
var calm := false
var clock := 0.0
var heat := 0.0                # 0 lúc nghỉ, 1 lúc đang chế
var running := false
var flash := 0.0               # phần còn lại của lúc khai phẩm, 1 xuống 0
var span := FULL
var hue := GOLD
var dim := false
var circle:Texture2D
var emblem:Texture2D
var padlock:Texture2D
var picture:Texture2D
var glow:GradientTexture2D
var beam := PackedVector2Array([Vector2(247,520),Vector2(367,520),Vector2(440,330),Vector2(174,330)])

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	var fade := Gradient.new()
	fade.colors = [Color(1,1,1,0.85),Color(1,1,1,0)]
	glow = GradientTexture2D.new()
	glow.gradient = fade
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5,0.5)
	glow.fill_to = Vector2(0.5,0)
	glow.width = 128
	glow.height = 128
	visibility_changed.connect(rest)
	rest()

func rest():
	set_process(is_visible_in_tree())

func show_item(next:Texture2D,locked:bool):
	picture = next
	dim = locked
	flash = 0
	hue = GOLD
	queue_redraw()

func charge(on:bool):
	if on and not running:
		flash = 0
		hue = GOLD
	running = on
	queue_redraw()

# color: màu phẩm chất của món thật nhận được.
func reveal(color:Color,more:bool):
	hue = GOLD if color.s<0.15 else color
	span = BRIEF if more else FULL
	flash = 1.0
	queue_redraw()

func _process(delta:float):
	if calm:
		if heat!=float(running) or flash>0:
			heat = float(running)
			flash = move_toward(flash,0,delta/span)
			queue_redraw()
		return
	clock += delta*(1+heat*1.8)
	heat = move_toward(heat,float(running),delta*3)
	flash = move_toward(flash,0,delta/span)
	queue_redraw()

func ring(at:Vector2,radius:float,color:Color):
	draw_texture_rect(glow,Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,color)

func _draw():
	if circle:
		draw_set_transform(CENTER,0.0 if calm else clock*0.16)
		draw_texture_rect(circle,Rect2(-235,-235,470,470),false,Color(1,1,1,0.7+0.3*maxf(heat,flash)))
		draw_set_transform(Vector2.ZERO)
	var breath := 0.0 if calm else sin(clock*2.2)
	var power := 0.34+0.3*maxf(heat,flash)+0.06*breath
	draw_polygon(beam,[Color(hue,power),Color(hue,power),Color(hue,0),Color(hue,0)])
	if not calm:
		ribbons()
	ring(CENTER,210,Color(hue,0.3+0.45*maxf(heat,flash)))
	if picture:
		var fit:float = 260/maxf(picture.get_width(),picture.get_height())
		var extent := picture.get_size()*fit*(1+0.1*flash)
		var place := CENTER+Vector2(0,breath*7)
		draw_texture_rect(picture,Rect2(place-extent/2,extent),false,Color(0.5,0.5,0.55) if dim else Color.WHITE)
	if dim and padlock:
		draw_texture_rect(padlock,Rect2(CENTER-Vector2(37,42),Vector2(74,84)),false)
	if flash>0:
		var gone := 1-flash
		for i in 2:
			draw_arc(CENTER,110+(170-i*50)*gone,0,TAU,72,Color(hue.lightened(0.4),flash*0.9),9*flash+1,true)
		ring(CENTER,280,Color(hue.lightened(0.5),flash*0.7))
	if not calm:
		sparks()

# Lúc chế thì hạt sáng bay vào món, lúc nghỉ thì bay lên, lúc khai phẩm thì tỏa ra. Chỗ của mỗi hạt tính thẳng từ giờ nên không phải nhớ hạt nào.
func sparks():
	for i in (SPARKS if heat>0 or flash>0 else SPARKS/3):
		var seed := fmod(i*0.6180339,1.0)
		var age := fmod(clock*(0.35+seed*0.4)+seed*7,1.0)
		var turn := i*2.399+clock*0.5
		var at := CENTER+Vector2(cos(turn)*(60+seed*190),220-age*420)
		if heat>0:
			at = at.lerp(CENTER+Vector2(cos(turn),sin(turn)*0.7)*300*(1-age),heat)
		if flash>0:
			at = CENTER+Vector2(cos(turn),sin(turn))*(80+(1-flash)*260*(0.5+seed))
		ring(at,4+seed*6,Color(hue.lightened(0.45),sin(PI*age)))

func ribbons():
	for k in RIBBONS.size():
		var row:Array = RIBBONS[k]
		var way := -1.0 if k==1 else 1.0
		var head:float = (clock*1.1+row[3])*way
		var path := PackedVector2Array()
		var tints := PackedColorArray()
		for i in 26:
			var a := head-(25-i)*0.07*way
			path.append(Vector2(CENTER.x+cos(a)*row[0],row[2]+sin(a)*row[1]-cos(a)*26))
			var f := i/25.0
			tints.append(Color(hue.lightened(f*0.5),f*f*(0.45+0.5*heat)*(0.35 if sin(a)<-0.1 else 1.0)))
		draw_polyline_colors(path,tints,4+heat*2,true)
