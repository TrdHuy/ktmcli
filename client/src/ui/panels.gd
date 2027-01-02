# Bảng và hộp thoại theo sự kiện: mỗi PanelView đổi thành lời gọi vào view.gd.
extends "contract/panels.gd"

const HINT_ICON := "Icon/EquipIcon1.unity3d/hoicham"
const Dialogs = preload("dialog_queue.gd")

var state
var view
var profile
var dialogs:Dialogs
var inputs
# Vòng chúc phúc đang quay: chỉ khóa nút một lần lúc bắt đầu.
var spinning := false
var token_funds := []

func _init(shared,profile_panel,queue:Dialogs):
	state = shared
	view = shared.view
	profile = profile_panel
	dialogs = queue
	inputs = preload("input_forms.gd").new(shared)

func notice(text:String) -> void:
	view.notice(text)

func dialog(next:Dialog) -> void:
	dialogs.receive(next)

func account(page:AccountPage) -> void:
	view.access.set_busy(page.busy)
	if page.busy:
		return
	var data := {"error":page.error,"message":page.message,"text":page.text,"marked":page.marked,"seconds":page.seconds,
		"address":page.address}
	if page.page:
		data.page = page.page
	if page.back:
		data.back = page.back
	# Lỗi đã có hộp thoại thì không nhắc lại ở dòng chữ dưới form.
	if page.error and view.client_dialog.visible:
		data.dialog = true
	view.access.render(data)

# Mật khẩu vào thẳng ô nhập, không giữ ở đâu khác. Gọi khi màn đăng nhập đang mở.
func prefill(user:String,password:String,available:bool) -> void:
	view.form.offer_remember(available)
	view.remembers = available
	if user or password:
		view.form.prefill(user,password)

func recording(clip:Dictionary) -> void:
	var voice = view.chat.voice
	voice.record.set_pressed_no_signal(false)
	voice.record.text = "Ghi âm"
	voice.completed(clip.ready)

# Bảng đang đóng thì bỏ qua View chỉ là cập nhật.
func show(next:PanelView) -> void:
	if not PanelView.PANELS.has(next.panel):
		push_error("ui: không có bảng %s"%next.panel)
		return
	var data := next.data
	match next.panel:
		"notice": view.notice(data.text)
		"confirm": view.message_box.present(data.prompt)
		"gain": show_gain(data.row)
		"reward": view.rewards.push(data.item,state.icons.get(HINT_ICON,[]))
		"wallet": view.wallet(data.labels)
		"close": close(data.panel)
		"bag": view.open_bag(data.cells)
		"item": show_item(data.card)
		"warehouse": view.warehouse.display(data.state,view.hud.textures,view.chat.last_private)
		"submission": inputs.show(data)
		"shop": view.shop.display(data.state)
		"shop_stock": view.shop.set_inventory(data.cells,view.hud.textures)
		"tokens": show_tokens(data.catalog)
		"stall": view.stalls.display(data.state,view.hud.textures,data.limit)
		"stall_stock":
			if view.stalls.visible:
				view.stalls.set_inventory(data.rows)
		"trade": view.trade.display(data.state,view.hud.textures)
		"trade_stock":
			if view.trade.visible:
				view.trade.set_inventory(data.cells,view.hud.textures)
		"level_up","enhance","signet": state.nodes()[next.panel].display(data.result,state.icons,view.hud.textures,data.cells)
		"crystals":
			if data.opening or view.crystals.visible:
				view.crystals.display(data.state,view.hud.textures,data.opening)
		"crafting": show_crafting(data.choices,data.depth)
		"crafting_parts":
			if view.crafting.panel.visible:
				view.crafting.display_components(data.parts,view.hud.textures)
		"crafting_status":
			if view.crafting.panel.visible:
				view.crafting.update_status(data.status)
		"crafting_enough":
			if view.crafting.panel.visible:
				view.crafting.show_enough(data.recipes)
		"dojo": view.dojo.display(data.state,view.hud.textures)
		"dojo_show": view.dojo.perform(data)
		"dojo_joined": view.dojo_rite.start(state.factions().get(str(data.faction),{}),data["items"],view.dojo.figure.poses)
		"crafting_result":
			if view.crafting.panel.visible:
				view.crafting.receive(data["items"],data.turn)
		"profile": profile.show(data.attributes)
		"profile_gear": profile.show_gear(data.card,data.state)
		"preview_pose": answer_pose(data)
		"skills": show_skills(data)
		"skills_confirm":
			if view.skill_tree.panel.visible:
				view.skill_tree.ask(data.intent,view.skill_tree.selected,data.group)
		"hotkeys": show_hotkeys(data)
		"auto_panel": show_auto(data)
		"settings": view.settings.open(data.values)
		"lock_move": view.bottom.set_locked(data.locked)
		"outfit": view.outfit_status(data.text,data.loading)
		"dialogue": view.show_dialog(data.state)
		"book": view.book.show_list(data.rows,data.side)
		"book_detail":
			if view.book.panel.visible:
				view.book.show_detail(data.row)
		"book_status":
			if view.book.panel.visible:
				view.book.refresh_status(data.completed)
		"agenda": view.agenda.show_day(data.day,view.hud.textures)
		"mail": view.mail.receive(data.state)
		"nearby": view.nearby.display(data.people,state.portraits(),view.hud.textures)
		"inspection": view.inspection.display(data.card,view.hud.textures)
		"team": show_team(data.state,data.cards)
		"guild": view.guild.receive(data.state,state.factions())
		"local_map": view.local_map.present(data.state)
		"map_image":
			# Phiếu ảnh mang mã map: phiếu cũ của cùng map vẫn đúng ảnh.
			if data.token==view.local_map.map_id:
				view.local_map.receive(view.local_map.revision,data.image)
		"map_note": view.local_map.info.text = data.text
		"world_map": view.local_map.show_world(data.token,data.atlas,data.art)
		"chat_place":
			view.chat.draft.text += data.text
			view.chat.change(view.chat.draft.text)
		"quest_path": view.chat.preview.quest_path(data.route)
		"shells":
			if data.opening or view.shells.panel.visible:
				view.shells.display(data.state,data.opening,view.hud.textures)
		"draw":
			if data.opening or view.draw_panel.visible:
				var locked:bool = view.draw_panel.claim.disabled
				view.draw_panel.display(data.state,data.opening,view.hud.textures)
				if state.frame.link.trace_visual and locked and not data.opening and not view.draw_panel.claim.disabled:
					print("VISUAL draw claim ready")
		"rounds": view.rounds.display(data.state,state.items,state.icons,view.hud.textures,data.gear,data.guide)
		"prayer": show_prayer(data)
		"prayer_spin": spin_prayer(data)
		"bonus": view.resource_bonus.receive(data.award,data.missing,state.items,state.icons,view.hud.textures,data.gear)
		"bonus_progress": view.resource_bonus.progress(data.token,data.percent,data.verifying)
		"bonus_result": view.resource_bonus.finish(data.token,data.outcome)

func close(name:String):
	match name:
		"local_map": view.local_map.dismiss()
		"bonus": view.resource_bonus.dismiss()
		"level_up","enhance","signet":
			var forge = state.nodes()[name]
			forge.inspections.clear()
			forge.hide()
			forge.drain()
		_:
			if state.nodes().has(name):
				state.nodes()[name].hide()
			else:
				push_error("ui: không đóng được bảng %s"%name)

func show_gain(row:Dictionary):
	view.gains.enqueue(row)
	if row.has("chat"):
		view.chat.append(row.chat)

# Kỹ năng và món đồ lấy ảnh ở hai bảng khác nhau.
func show_item(card:Dictionary):
	if card.is_empty():
		return
	var skill:bool = card.main.get("skill",false)
	if not skill:
		view.npc_preview = state.inspected.npc
		view.submission.preview = state.inspected.submission
	view.item_details.display(card,state.skill_icons if skill else state.icons,view.hud.textures)

func show_tokens(catalog:Dictionary):
	var shop = view.tokens
	if not shop.panel.visible:
		shop.open(catalog,view.hud.textures)
	else:
		shop.catalog = catalog
		if token_funds!=catalog.get("funds",[]):
			shop.refresh()
	token_funds = catalog.get("funds",[]).duplicate()

func show_crafting(choices:Dictionary,depth:int):
	if not view.crafting.panel.visible:
		if depth!=0:
			return
		view.crafting.panel.show()
	view.crafting.refresh(choices,depth,view.hud.textures)

# index từ 0 là chỉ đổi số của một dòng; -1 là dựng lại cả bảng.
func show_skills(data:Dictionary):
	var tree = view.skill_tree
	if data.index>=0 and not tree.panel.visible:
		return
	if data.restore or not tree.panel.visible:
		tree.configure(view.hud.textures,state.skill_icons)
	tree.display(data.state,data.index,data.restore)

# changed -2: mở bảng; -1: xóa hết phím; từ 0: ô vừa gán.
func show_hotkeys(data:Dictionary):
	if data.changed!=-2:
		if view.hotkeys.visible:
			view.hotkeys.refresh(data.bindings,data.changed)
		return
	view.hotkeys.open(data.bindings)
	if view.skill_tree.panel.visible:
		view.hotkeys.move_to_front()

# Bảng đang mở thì giữ phần người chơi đang sửa, chỉ đổi danh sách chiêu và thuốc.
func show_auto(data:Dictionary):
	if view.auto_panel.panel.visible:
		view.auto_panel.choices = keep_medicines(data.choices)
		view.auto_panel.refresh()
	else:
		view.auto_panel.open(data.options,data.choices,view.hud.state.get("directional",false))

# Thuốc vừa chọn mà chưa lưu thì game không biết. Uống hết viên cuối thì danh sách mới thiếu nó, ô vẫn giữ ảnh cũ.
func keep_medicines(next:Dictionary) -> Dictionary:
	var panel = view.auto_panel
	var saved:Dictionary = next.saved.duplicate()
	for slot in [["hp",12],["mp",13]]:
		var id:int = panel.draft[1][slot[1]]
		var row := picture(panel.choices,slot[0],id)
		if row and picture(next,slot[0],id).is_empty():
			saved[slot[0]] = saved[slot[0]].merged({id:row})
	return next.merged({"saved":saved},true)

static func picture(choices:Dictionary,kind:String,id:int) -> Dictionary:
	for row in choices[kind]:
		if row.id==id:
			return row
	return choices.saved[kind].get(id,{})

func show_team(team:Dictionary,cards:Dictionary):
	view.people.leader = team.leader
	view.people.team_id = team.id
	view.team.receive(team,state.factions(),state.portraits(),view.hud.textures,state.tables.get("maps",{}),cards)
	if team.get("tip",""):
		view.notice(team.tip)

func show_prayer(data:Dictionary):
	if data.state.action!=0 and not view.prayer.panel.visible:
		return
	spinning = false
	view.prayer.display(data.state,data.result,view.hud.textures)
	view.prayer.point(data.angle,data.selected)

func spin_prayer(data:Dictionary):
	if not view.prayer.panel.visible:
		spinning = false
		return
	if not spinning:
		spinning = true
		view.prayer.lock()
	view.prayer.point(data.angle,data.selected)

# Mỗi lần hỏi có một câu trả lời, theo thứ tự hỏi.
func answer_pose(data:Dictionary):
	for preview in view.role_previews:
		if preview.waiting_for_pose and preview.model_id==data.model:
			preview.animate(data.poses,data.glow)
			return
