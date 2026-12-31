# Hàng đợi thao tác, điểm chạm và trạng thái màn hình.
extends "contract/actions.gd"

const Account = preload("account/module.gd")
const FORGES := ["level_up","enhance","signet"]
const QUERIES := ["welfare","people","territories","guild"]
# Lời nhắc chuyển màn: xóa dòng báo cũ trước khi gửi.
const STEPS := ["login","server","back_login","select","leave","new_role","create","answer"]

var state
var view
var profile
var queue:Array[Intent] = []
# Cử chỉ mới nhất đi qua cây nút, vì hit() chỉ nhận vị trí.
var dragging := false
var lifting := false
var touched := false
# Bảng xem trước đã hỏi dáng đứng -> dáng đã hỏi.
var poses := {}

func _init(shared,profile_panel):
	state = shared
	view = shared.view
	profile = profile_panel

func emit(op:String,data:Dictionary={}):
	if not Intent.OPS.has(op):
		push_error("ui: %s không có trong Intent.OPS"%op)
		return
	var next := Intent.new()
	next.op = op
	next.data = data
	queue.append(next)

func drain() -> Array[Intent]:
	# Hàng đợi đã có sẵn lần chạm vào radar, tới theo sự kiện.
	for event in view.drain():
		var data:Dictionary = event.duplicate()
		data.erase("op")
		if allowed(event) and not handle(event.op,event):
			emit(event.op,complete(event.op,data))
	collect()
	var result := queue
	queue = []
	return result

func take_sounds() -> PackedStringArray:
	return view.clicks.take()

func take_vibration() -> int:
	var result:int = view.clicks.take_buzz()
	return result if state.vibration else 0

# Thao tác của một hộp thoại hoặc bảng đã đổi nội dung thì bỏ.
func allowed(event:Dictionary) -> bool:
	if event.has("submit_revision") and not view.submission.accepts(event):
		return false
	return not event.has("dialog_revision") or (view.dialogue.visible and event.dialog_revision==view.dialogue.revision)

# true: ui tự xử lý xong, hoặc thao tác không còn hợp lệ trên màn hình này.
func handle(op:String,event:Dictionary) -> bool:
	if op=="answer" and event.has("dialog_revision"):
		view.dialogue.select_from_card(event)
		return true
	if op in QUERIES and state.playing() and not state.watching:
		view.query_progress.begin(event)
	if op in STEPS:
		view.notice("")
	match op:
		# Đặt món từ chi tiết món: xếp vào hàng đợi của bảng đang mở, sau các lần bấm trên bảng đó.
		"level_up_item","enhance_item","signet_item":
			var forge = state.nodes()[op.trim_suffix("_item")]
			if forge.visible:
				forge.events.append(event)
		"top_function": open_function(event.action)
		"bag_action": act_on_item(event)
		"whisper": view.chat.whisper(event.name)
		"open_admin": view.request_admin()
		"token_remove": view.tokens.remove_coupon(event.id)
		"token_notice","voice_notice": view.notice(event.text)
		"chat_warning": view.notice(event.message)
		"people":
			if event.action!="browse":
				return false
			browse(event.role)
		"trade":
			var warning:String = event.get("warning","")
			if event.get("action",0) in [5,6]:
				warning = view.trade.item_warning(event)
			if warning.is_empty():
				return false
			view.notice(warning)
		"stall":
			if event.has("review"):
				view.stalls.review(event)
				return true
			if event.action==1 and not state.frame.hero.riding:
				view.bag.hide()
			if not event.has("warning"):
				return false
			view.notice(event.warning)
		"open_bag": return not state.playing() or not view.bottom.visible_key("bag") or view.bottom.disabled_key("bag")
		"submit_editor": return not view.admin_visible()
		"confirm_quit","settings_quit": return not view.settings.panel.visible
		"bonus_claim": return not (view.resource_bonus.state.can_claim and view.resource_bonus.state.phase=="done")
		"quest_detail": return not event.get("mini",false) and not follows_book(event)
		_: return false
	return true

# Trường mà bảng không biết, và dấu vết cần nhớ tới khi game trả lời.
func complete(op:String,data:Dictionary) -> Dictionary:
	match op:
		"inspect_item":
			state.inspected = {"npc":data.has("dialog_revision"),"submission":data.has("submit_revision")}
			if state.watching:
				data.actions = []
				data.erase("shop")
		"submission": state.putting = data.action=="put" and view.submission.preview
		"share_location":
			data.draft = view.chat.draft.text
			data.limit = view.chat.draft.max_length
		"reconnect":
			view.offline.display("")
			state.reconnecting = true
	return data

func open_function(name:String):
	match name:
		"shop": emit("shop",{"action":"catalog"})
		"shells": view.shells.request(0)
		"first_recharge","welfare": view.welfare.open_window(name=="first_recharge",view.hud.textures)
		"agenda": view.agenda.select(0)
		"rank": view.people.choose("rank",{})
		"prayer": view.prayer.request(0)

func act_on_item(event:Dictionary):
	if event.get("profile",false) and profile.is_open():
		profile.act(event)
	elif event.get("warehouse",false) and view.warehouse.visible:
		view.warehouse.act(event)
	elif view.bag.visible:
		view.bag.act(event,state.can_act,view.chat.last_private)

func browse(role:int):
	var face = view.nearby.target
	if role==state.target_role and face.role==role and not face.bot and is_same(face.source,state.frame.world.nearby.get(role)):
		view.people.other(face.source,state.portraits(),view.hud.textures)

func follows_book(event:Dictionary) -> bool:
	return view.book.panel.visible and (not event.get("follow",false) or view.book.selected.get("id")==event.id)

# Các bảng có hàng đợi riêng.
func collect():
	# Lấy ra cả khi không dùng, để thao tác của map trước không chạy ở map sau.
	var stall:int = view.stall_labels.take()
	var npc:int = view.npc_talk.take()
	for panel in FORGES:
		for event in state.nodes()[panel].drain():
			if state.playing():
				# event có khi chính là intent của nút trên thẻ món, nút đó còn bấm lại được.
				var data:Dictionary = event.duplicate()
				data.erase("op")
				emit(panel+"_item",data)
	if state.playing() and not state.watching:
		for event in view.quick_items.drain():
			emit("quick_item",event)
		if stall:
			emit("visit_stall",{"id":stall})
		if npc:
			emit("talk_npc",{"npc":npc})
	ask_poses()

# Nhân vật xem trước cần dáng đứng: hỏi một lần cho mỗi bộ đồ. Câu trả lời chỉ mang mã nhân vật, nên hai bảng cùng
# nhân vật hỏi lần lượt.
func ask_poses():
	var asking := {}
	for preview in view.role_previews:
		if not preview.waiting_for_pose or not preview.is_visible_in_tree():
			poses.erase(preview)
			continue
		if asking.has(preview.model_id):
			continue
		asking[preview.model_id] = true
		var look := [preview.model_id,preview.skin,preview.male,preview.glow]
		if poses.get(preview)!=look:
			poses[preview] = look.duplicate(true)
			emit("preview_pose",{"model":preview.model_id,"skin":preview.skin,"male":preview.male,"glow":preview.glow})

# Theo dõi cử chỉ; không giữ lại sự kiện nào.
func observe(event:InputEvent):
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		dragging = true
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		dragging = false
		lifting = not event.pressed
		touched = touched or event.pressed
	if event is InputEventScreenTouch and not event.pressed:
		view.hud.skill_bar.release(event.index,Vector2.INF if event.canceled else event.position)

# Phần chạm của ui nằm dưới các bảng: radar và biểu tượng trạng thái.
func press(event:InputEvent):
	if not event is InputEventScreenTouch or not event.pressed or not state.click_ready():
		return
	if state.playing() and not state.watching and view.quick_at(event.position)>=0 and not on_attack(event.position):
		view.hud.skill_bar.press(event.index,event.position)
	if view.radar.hits_map(event.position,state.size):
		emit("open_map" if state.playing() else "toggle_trial")
		view.clicks.tap("menu")
	elif state.playing() and not on_attack(event.position):
		view.inspect_effect(event.position)

# Vùng nút đánh khi thanh nút đang mở menu.
func on_attack(point:Vector2) -> bool:
	return view.bottom.blocks_attack(point,state.size,state.margin) and not view.bag_at(point)

func hit(point:Vector2) -> Hit:
	var result := Hit.new()
	# Kéo cần điều khiển qua một nút vẫn là việc của cảnh.
	if dragging:
		return result
	if view.radar.hits_map(point,state.size):
		result.where = Hit.Where.CONTROL
	elif view.quick_at(point)>=0:
		if lifting or not on_attack(point):
			result.where = Hit.Where.SKILL
			result.slot = view.quick_at(point)
		else:
			result.where = Hit.Where.CONTROL
	elif view.bag_at(point) or on_effect(point) or (view.layers.blocks_release(point) if lifting else on_attack(point)):
		result.where = Hit.Where.CONTROL
	return result

func on_effect(point:Vector2) -> bool:
	return view.hud.effect_hits.any(func(row): return row[0].has_point(point))

func surface() -> Surface:
	var result := Surface.new()
	result.view = state.size
	var nodes:Dictionary = state.nodes()
	for name in nodes:
		if nodes[name].visible:
			result.panels[name] = true
	result.skills_shown = view.bottom.showing_skills()
	result.reserve_gear = profile.reserve_gear()
	result.book_quest = view.book.selected.get("id",0)
	result.click_ready = state.click_ready()
	result.touched = touched
	touched = false
	result.label_heights = view.label_heights
	result.calm = state.calm
	return result

func screens() -> Array:
	var ids := []
	var entry:Account.Entry.Screen = view.form.screen()
	if entry==Account.Entry.Screen.LOGIN:
		ids.append("login")
	if view.servers.is_visible_in_tree():
		ids.append("server-select")
	# Khung chọn nhân vật mở trước khi danh sách tới.
	if entry==Account.Entry.Screen.SELECT:
		ids.append("role-select")
	elif entry==Account.Entry.Screen.CREATE:
		ids.append("role-create")
	if view.startup.is_visible_in_tree():
		ids.append("resource-update" if view.startup.downloading else "game-loading")
	if view.cover.is_visible_in_tree():
		ids.append("map-loading")
	var popup:bool = view.client_dialog.is_visible_in_tree() and not view.client_dialog.current.get("welcome",false)
	if popup or view.message_box.is_visible_in_tree():
		ids.append("dialog")
	return ids

func watch_report() -> Dictionary:
	if not state.spectator:
		return {}
	var loading:bool = state.frame.phase=="entering" and state.frame.watch.loading and state.frame.watch.ended.is_empty()
	return {"spectator":view.spectator.text if view.spectator.visible else "",
		"spectatorNote":view.spectator_note.text if view.spectator_note.visible else "",
		"spectatorProgress":view.client_dialog.current.get("content","") if loading else "",
		"spectatorPanels":watch_panels(),"spectatorTargets":watch_targets(),
		"spectatorControl":{"grip":state.Data.Watch.Grip.find_key(state.frame.watch.grip),"note":state.frame.watch.note}}

func watch_panels() -> Array:
	var open := []
	for pair in [["bag",view.bag],["profile",state.nodes().profile],["skills",view.skill_tree.panel],
			["allocation",profile.allocation()],["item",view.item_details]]:
		if pair[1].is_visible_in_tree():
			open.append(pair[0])
	return open

# Tâm các nút theo pixel của cửa sổ, để bài kiểm trên web bấm như người xem.
func watch_targets() -> Dictionary:
	var controls := {"toggle":view.bottom.toggle,"bag":view.bottom.bag,"skills":view.skill_tree.launch,"control":view.watch_bar.button}
	controls.merge(profile.buttons())
	var targets := {}
	for key in controls:
		var control:Control = controls[key]
		if control.is_visible_in_tree():
			var point:Vector2 = control.get_viewport().get_screen_transform()*control.get_global_rect().get_center()
			targets[key] = [int(point.x),int(point.y)]
	return targets
