extends RefCounted

const PREFIX := [0,1001,1022,1002,1023,1003,1024]
# Huy hiệu của gói nhan-ten (KiemTheMobile#426). NPCTaskStates của server: số lẻ là có nhiệm vụ để nhận (!), số chẵn là NPC trả nhiệm vụ (?),
# server gửi cùng một số khi nhiệm vụ còn làm dở. Từng cặp là chính tuyến, phụ, tuần hoàn: giữ ba màu vàng, lam, lục của hình cũ. Hình gốc màu
# vàng nên hai màu kia nhân lên quá 1 ở kênh thiếu.
const PIECES := ["nhan-ten/nv_tra","nhan-ten/nv_nhan"]
const TINTS := [Color.WHITE,Color(0.42,1.12,3.0),Color(0.5,1.3,1.15)]

# Both local and mini map sprites use a 20-frame, two-second loop.
var timing := preload("sprite_timing.gd").new()

func _init():
	restart()

func restart():
	timing.start(20,2.0)

func advance(delta:float) -> bool:
	return timing.advance(delta)

# Nhấp nhô từ -1 tới 1, một vòng bằng một vòng của hình cũ.
func sway() -> float:
	return sin(TAU*timing.index/timing.count)

# Vẽ huy hiệu, false khi gói chưa có hình. Kit.install() đặt hai hình vào textures.
static func stamp(canvas:CanvasItem,textures:Dictionary,state:int,center:Vector2,side:float) -> bool:
	var badges:Array = textures.get("quest_badges",[])
	if not badges or state<1 or state>=PREFIX.size():
		return false
	@warning_ignore("integer_division")
	canvas.draw_texture_rect(badges[state%2],Rect2(center-Vector2.ONE*side/2,Vector2.ONE*side),false,TINTS[(state-1)/2])
	return true

func sprite(state:int) -> String:
	if state<1 or state>=PREFIX.size():
		return ""
	return "%d-%d"%[PREFIX[state],timing.index+1]
