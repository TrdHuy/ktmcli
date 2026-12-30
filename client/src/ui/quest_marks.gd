extends Control
# Huy hiệu nhiệm vụ trên nhãn NPC (KiemTheMobile#426), thay hiệu ứng vàng mờ của Unity. nhan_lop.gd cũng vẽ được huy hiệu nhưng chỉ khi nhãn
# mới đang bật, không tô màu và không nhấp nhô; ở đây dùng chung cho nhãn mới lẫn nhãn cũ. Node này nằm dưới mọi nhãn nên không đè danh hiệu của ai.
# Gói chưa có hình thì view.gd không tạo node này và game vẫn phát hiệu ứng cũ.
const Marker = preload("quest_marker.gd")
const SIDE := 52.0                                           # px trên khung 2230x1080, bằng chiều cao huy hiệu trong nhan.json
const GAP := 6.0
const SWAY := 4.0
const PERIOD := 2000                                         # mili giây một vòng nhấp nhô, bằng một vòng của hiệu ứng cũ
# Nhãn cũ: từ điểm neo tới đỉnh chữ khi chỉ có tên, và khi có thêm chức vụ. Xem monster_headers.gd.
const NAME_TOP := 30.0
const TITLE_TOP := 71.0
var rows := []                                               # [trạng thái, tâm lúc đứng giữa, pha]
var textures := {}
var clock := 0

func _init():
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# headers: hàng của monster_headers.gd, có chiều cao đã đo của từng NPC và thời gian chờ hiện nhãn.
func refresh(state:Dictionary,actors:Array,residents:Dictionary,states,headers:Dictionary,plates,images:Dictionary,now:int):
	var fresh := []
	if not state.trial.actors:
		var tasks := {}
		for row in states if states is Array else []:
			tasks.get_or_add(row[1],row[2])
		var view := get_viewport_rect().size
		var factor := minf(view.x/2230,view.y/1080)
		for entry in actors:
			if entry.hostile or entry.portal:
				continue
			var id:int = entry.actor[0]
			var npc:Dictionary = residents.get(id,{})
			var header:Dictionary = headers.get(entry.actor,{})
			if not npc or not header or header.height==0 or now<header.ready:
				continue
			var task:int = npc.get("scene_task",tasks.get(npc[2],0))
			if task<1 or task>=Marker.PREFIX.size():
				continue
			var foot:Vector2 = state.focus+(entry.pos-Vector2(0,header.height)-state.focus)*state.zoom
			var center := Vector2(foot.x,top(header,foot.y,plates,factor,state.display[3]==0)-(GAP+SWAY+SIDE/2)*factor)
			fresh.append([task,center,id*0.37])
	if fresh or rows:
		rows = fresh
		textures = images
		clock = now
		queue_redraw()

# Mép trên của nhãn đang hiện. Người chơi tắt tên NPC thì huy hiệu xuống sát đầu.
func top(header:Dictionary,foot:float,plates,factor:float,named:bool) -> float:
	if plates and plates.layer:
		var box:Rect2 = plates.layer.vung("q"+header.id)
		return box.position.y if box.has_area() else foot
	if not named or not header.get("name"):
		return foot
	return foot-(TITLE_TOP if header.title else NAME_TOP)*factor

func _draw():
	var view := get_viewport_rect().size
	var factor := minf(view.x/2230,view.y/1080)
	for row in rows:
		Marker.stamp(self,textures,row[0],row[1]+Vector2(0,sin(TAU*(float(clock%PERIOD)/PERIOD+row[2]))*SWAY*factor),SIDE*factor)
