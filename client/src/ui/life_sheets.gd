extends RefCounted
# Các tờ vẽ của hoạt ảnh máu (life_trail.gd), chen vào giữa các nhãn để hoạt ảnh nằm đúng lớp của thanh nó chạy (KiemTheMobile#472). Mỗi lớp nhãn giữ
# một bộ. Mỗi khung: take() cho từng thanh đang chạy, life_trail.gd đổ hình lên tờ, rồi settle() thu các tờ không ai hỏi tới.
# Nhãn mới chỉ cần mỗi tầng một tờ. Nhãn cũ vẽ mọi hàng trên một node, nên _draw() dùng begin() và after() để cắt node ngay sau hàng có thanh đang chạy.
var sheets := {}                                             # khóa -> tờ đang dùng
var asked := {}
var spare:Array[RID] = []
var pieces:Array[RID] = []                                   # các phần nhãn cũ nằm trên một tờ
var used := 0
var host:RID

func take(key,parent:RID) -> RID:
	asked[key] = true
	if not sheets.has(key):
		var sheet:RID = spare.pop_back() if spare else RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(sheet,parent)
		RenderingServer.canvas_item_set_draw_index(sheet,1)  # nhãn trong cùng tầng đều ở 0
		sheets[key] = sheet
	return sheets[key]

func settle():
	if asked.size()<sheets.size():
		for key in sheets.keys():
			if not asked.has(key):
				RenderingServer.canvas_item_clear(sheets[key])
				spare.append(sheets[key])
				sheets.erase(key)
	asked.clear()

# Trả về chỗ vẽ hàng đầu tiên.
func begin(canvas:RID) -> RID:
	host = canvas
	for piece in pieces:
		RenderingServer.canvas_item_clear(piece)
	used = 0
	return canvas

# Trả về chỗ vẽ hàng kế tiếp: vẫn canvas, hoặc một phần mới nằm trên tờ của hàng key.
func after(key,canvas:RID) -> RID:
	if not sheets.has(key):
		return canvas
	if used==pieces.size():
		pieces.append(RenderingServer.canvas_item_create())
		RenderingServer.canvas_item_set_parent(pieces[used],host)
		RenderingServer.canvas_item_set_draw_index(pieces[used],used*2+2)
	RenderingServer.canvas_item_set_draw_index(sheets[key],used*2+1)
	used += 1
	return pieces[used-1]

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE:
		for sheet in sheets.values()+spare+pieces:
			RenderingServer.free_rid(sheet)
