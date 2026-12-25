# Bảng Nhân vật. Mọi chỗ module chạm vào profile.gd nằm trong file này, trừ danh sách bảng đang mở của ui_state.gd.
extends RefCounted

var state
var panel
# Trang bị game gửi lần cuối. Đóng bảng thì hình bị bỏ, mở lại mà trang bị không đổi thì game không gửi nữa.
var gear := {}
var allocated := {}

func _init(shared):
	state = shared
	panel = shared.view.profile

func is_open() -> bool:
	return panel.panel.visible

func allocation() -> Control:
	return panel.allocation

# Nút mà bài kiểm trên web bấm: mở bảng, cộng điểm, và món đầu tiên đang mặc.
func buttons() -> Dictionary:
	var result := {"profile":panel.launch,"points":panel.points}
	for slot in panel.gear.equipment.size():
		if panel.gear.slots.has(slot):
			result.gear = panel.gear.equipment[slot]
			break
	return result

func reserve_gear() -> bool:
	return panel.gear.reserve.button_pressed

func act(intent:Dictionary):
	panel.gear.act(intent,state.view.chat.last_private)

# Chỉ số mới; bảng đang đóng thì mở. attributes rỗng khi bot đang xem chưa nhận bảng chỉ số nào.
func show(attributes:Dictionary):
	var opening:bool = not panel.panel.visible
	if opening:
		panel.populate(state.portraits(),state.textures,int(state.frame.hero.vitals.get("sex",0)==1))
	if attributes:
		panel.receive({1:attributes,2:true})
	else:
		panel.panel.show()
	if opening and gear:
		panel.gear.display_own(gear.card,state.textures,gear.state)

func show_gear(card:Dictionary,snapshot:Dictionary):
	gear = {"card":card,"state":snapshot} if card else {}
	if panel.panel.visible:
		panel.gear.display_own(card,state.textures,snapshot)

# Sau khi các bảng của khung này đã tới.
func settle():
	if allocated:
		panel.receive(allocated)
		allocated = {}

func forget():
	gear = {}

# Phần đọc thẳng từ Frame: mặt, chế độ PK, tài nguyên, danh hiệu, danh vọng.
func update():
	var hero = state.frame.hero
	# Tin "đã cộng điểm" tới sau bảng chỉ số trong cùng khung thì chờ game gửi bảng đó.
	var rows:Array = state.frame.events.profiles
	for i in rows.size():
		if rows[i].has("allocated"):
			if rows.slice(0,i).any(func(row): return not row.has("allocated")):
				allocated = rows[i]
			else:
				panel.receive(rows[i])
	panel.update_face(state.frame.link.role,hero.vitals.get("portrait",0),state.portraits(),state.textures)
	panel.update_mode(hero.relation.get(10,0),hero.pk_value,state.textures,state.margin)
	if not panel.panel.visible:
		return
	panel.update_resources(hero.vitals,hero.energy,state.symbols)
	panel.titles.update_list(hero.honors,hero.chosen,state.tables.get("titles",{}))
	if panel.standing.visible:
		panel.standing.refresh(state.tables.get("reputation",[]),hero.standing,hero.prestige,hero.honor,hero.wealth)
