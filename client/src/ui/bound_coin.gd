extends Texture2D
# Hình bạc khóa, đồng khóa của bộ Thủy Mặc: đồng tiền với ổ khóa ở góc dưới phải. Là một hình nên dùng được cả trong dòng chữ.
const EXTENT := Vector2i(140,110)
const COIN := Rect2(0,8,128,81)
const LOCK := Rect2(68,28,72,82)
var coin:Texture2D
var lock:Texture2D

func _get_width() -> int:
	return EXTENT.x

func _get_height() -> int:
	return EXTENT.y

func _has_alpha() -> bool:
	return true

func _draw(item:RID,place:Vector2,tint:Color,_turned:bool):
	paint(item,Rect2(place,EXTENT),tint)

func _draw_rect(item:RID,area:Rect2,_tile:bool,tint:Color,_turned:bool):
	paint(item,area,tint)

func _draw_rect_region(item:RID,area:Rect2,_part:Rect2,tint:Color,_turned:bool,_clip:bool):
	paint(item,area,tint)

func paint(item:RID,area:Rect2,tint:Color):
	var scale := area.size/Vector2(EXTENT)
	for part in [[coin,COIN],[lock,LOCK]]:
		part[0].draw_rect(item,Rect2(area.position+part[1].position*scale,part[1].size*scale),false,tint)
