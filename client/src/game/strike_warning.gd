# Vệt đỏ báo đòn của boss (KiemTheMobile#517): vòng tròn đúng bán kính server tính trúng, và một vòng bên trong lớn dần, chạm mép đúng lúc
# nổ. Nằm trên nền map, dưới mọi người. Server tính theo khoảng cách thẳng trên bản đồ nên vòng không ép dẹt.
extends Node2D

const FILL := Color(0.82,0.04,0.03,0.20)
const CORE := Color(0.95,0.10,0.05,0.34)
const EDGE := Color("ff3a26")
const SHADE := Color(0.08,0,0,0.75)                          # lót tối để viền còn rõ trên map sáng
const LAST := 600.0                                          # mili giây cuối thì viền nhấp nháy
const BEAT := 150.0

var zones := {}                # bảng zones sống của phiên, chỉ dòng có born là vệt báo đòn
var calm := false              # giảm chuyển động: viền không nhấp nháy
var rings := []                # khung đang vẽ: [tâm, bán kính, phần đã qua 0..1, độ rõ của viền]

func follow(now:int,origin:Vector2,area:Rect2,playing:bool):
	var next := []
	if playing:
		for row in zones.values():
			if not row.has("born"):
				continue
			var center := origin+Vector2(row[2],-row[3])
			var radius := float(row[6])
			if not area.grow(radius).has_point(center):
				continue
			var left := maxf(0,row.born+row[7]-now)
			var blink := not calm and left>0 and left<LAST and fmod(left,BEAT*2)<BEAT
			next.append([center,radius,1.0 if row[7]<=0 else clampf(1-left/row[7],0,1),0.45 if blink else 1.0])
	if next!=rings:
		rings = next
		queue_redraw()

func _draw():
	for ring in rings:
		draw_circle(ring[0],ring[1],FILL)
		if ring[2]>0:
			draw_circle(ring[0],ring[1]*ring[2],CORE)
			band(ring[0],ring[1]*ring[2],2,Color(EDGE,0.8))
		band(ring[0],ring[1],6,SHADE)
		band(ring[0],ring[1]-1,3,Color(EDGE,ring[3]))

# Viền nằm gọn trong bán kính, để mép ngoài là đúng chỗ còn trúng đòn.
func band(center:Vector2,radius:float,width:float,color:Color):
	if radius>width:
		draw_arc(center,radius-width/2,0,TAU,clampi(int(radius),32,128),color,width,true)
