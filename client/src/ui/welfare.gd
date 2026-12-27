extends Control

var recharge := preload("recharge.gd").new()
const Card = preload("recharge_card.gd")
var bonus_back := Card.new()
var bonus_pages := {}
var bonus_title := Label.new()
var bonus_page := 0
var launch := Button.new()
var hints := {}
var panel := Panel.new()
const TAB_LABELS := {637:"Thưởng nạp",541:"Online",543:"7 ngày",553:"Tích lũy",634:"Tăng cấp",850:"Thẻ tháng"}
var close := Button.new()
var tabs := {}
var headers := preload("tab_panel.gd").new()
var pages := {}
var started := {}
var views := {}
var claims := {}
var daily_pages := {}
var award_pages := {}
var first_recharge := false
var claim:Button:
	get:
		return claims.get(kind)
var slots:
	get:
		return daily_pages.get(kind)
var milestones:
	get:
		return award_pages.get(kind)
var rows:Array:
	get:
		return views.get(kind,{}).get("rows",[])
var rolling:bool:
	get:
		return views.get(kind,{}).get("rolling",false)
var buy := Button.new()
var monthly := preload("monthly.gd").new()
var events := []
var kind := 0
var items := {}
var icons := {}
var textures := {}
var seconds := -1
# Khung dựng từ prefab. null khi gói nội dung chưa có bảng này, lúc đó dùng khung vẽ bằng code.
var window:Control

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(410,180)
	launch.size = Vector2(126,45)
	launch.text = "Phúc lợi"
	launch.pressed.connect(open_window)
	add_child(panel)
	panel.hide()
	set_process(false)
	panel.size = Vector2(900,480)
	for code in TAB_LABELS:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.button_group = headers
		tab.toggled.connect(tab_changed.bind(code))
		tab.position = Vector2(15+132*tabs.size(),12)
		tab.size = Vector2(128,48)
		tab.text = TAB_LABELS[code]
		tab.pressed.connect(choose.bind(code))
		tabs[code] = tab
		panel.add_child(tab)
		var hint := preload("activity_hint.gd").new()
		hint.hide()
		tab.add_child(hint)
		hint.position = Vector2(tab.size.x-15,-6)
		hints[code] = hint
		var content := Control.new()
		content.mouse_filter = MOUSE_FILTER_IGNORE
		content.size = panel.size
		content.hide()
		panel.add_child(content)
		pages[code] = content
		if code in [541,543]:
			var daily := preload("welfare_slots.gd").new()
			content.add_child(daily)
			daily_pages[code] = daily
			add_child(daily.popup)
		if code in [634,553]:
			var awards := preload("milestones.gd").new()
			content.add_child(awards)
			award_pages[code] = awards
		if code in [541,543,850]:
			var button := Button.new()
			button.position = Vector2(361,342)
			button.size = Vector2(162,52)
			button.text = "Nhận thưởng"
			button.disabled = true
			button.visible = code!=850
			button.pressed.connect(claim_reward.bind(code))
			content.add_child(button)
			claims[code] = button
	close.position = Vector2(806,12)
	close.size = Vector2(90,48)
	close.text = "Đóng"
	close.pressed.connect(dismiss)
	panel.add_child(close)
	panel.visibility_changed.connect(func():
		if not panel.visible and kind:
			dismiss())
	for node in [recharge,bonus_back,bonus_title]:
		pages[637].add_child(node)
		node.hide()
	for activity in recharge.buttons:
		recharge.buttons[activity].pressed.connect(open_bonus.bind(activity))
		var page := preload("recharge_rows.gd").new()
		pages[637].add_child(page)
		bonus_pages[activity] = page
	bonus_back.position = Vector2(15,80)
	bonus_back.size = Vector2(150,45)
	bonus_back.text = "Quay lại"
	bonus_back.pressed.connect(open_bonus.bind(0))
	bonus_title.position = Vector2(185,80)
	bonus_title.size = Vector2(680,45)
	pages[850].add_child(monthly)
	pages[850].add_child(buy)
	claims[850].move_to_front()
	claims[850].position = Vector2(700,342)
	claims[850].size = Vector2(142,49)
	buy.position = Vector2(686,405)
	buy.size = Vector2(170,55)
	buy.text = "Mua ngay"
	buy.hide()
	buy.pressed.connect(func():
		if kind==850 and buy.visible and not buy.disabled:
			events.append({"op":"welfare","action":"buy","kind":850}))

# Đổi sang khung dựng từ prefab. Các trang nội dung chuyển vào khung mới và xếp lại theo số đo của prefab, nút tab cũ nằm
# trong một hộp ẩn để giữ trạng thái.
func dress(layout:Dictionary,kit=null):
	if window or layout.is_empty():
		return
	var next := preload("welfare_window.gd").new()
	next.ink(kit)
	if not next.build(layout):
		push_warning("Bố cục bảng Phúc Lợi trong gói nội dung thiếu phần cần dùng, giữ bảng cũ")
		next.free()
		return
	window = next
	var view := panel.position*2+panel.size                  # khung cũ nằm giữa màn hình
	var shelf := Control.new()
	shelf.hide()
	panel.add_child(shelf)
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	panel.add_child(window)
	close.reparent(shelf,false)
	if window.font_of([]):
		window.theme = Theme.new()
		window.theme.default_font = window.font_of([])
	window.press(window.CLOSE).pressed.connect(dismiss)
	for i in TAB_LABELS.size():
		var code:int = TAB_LABELS.keys()[i]
		var header:String = window.tab(i).header
		window.at(header+window.HINT).hide()
		hints[code].reparent(window.at(header),false)
		window.arrange(header,[[window.HINT,hints[code]]])
		tabs[code].reparent(shelf,false)
		window.press(header).pressed.connect(choose.bind(code))
		window.seat(content(code),pages[code])
	for pages_of in [daily_pages,award_pages,{637:recharge,850:monthly}]:
		for code in pages_of:
			pages_of[code].dress(window,content(code))
	window.arrange(content(541),[["/Item List Box/Button Get",claims[541]]])
	window.arrange(content(543),[["/Button Get",claims[543]]])
	window.arrange(content(850),[["/Right Panel/Button Buy Now",buy],["/Right Panel/Button Get Award",claims[850]]])
	if window.kit:
		ink(window.kit)
	bonus_back.window = window
	for activity in bonus_pages:
		bonus_pages[activity].dress(window,content(637),event_part(activity))
	if kind:
		window.open_tab(window.TABS,TAB_LABELS.keys().find(kind))
	layout(view)

func ink(kit):
	for button in [claims[541],claims[543],claims[850]]:
		kit.button(button,"chung/nut_chinh",32)
	kit.button(buy,"chung/nut_nguy_hiem",34)
	for hint in hints.values()+recharge.hints.values():
		hint.picture = kit.image("chung/cham_do")
	for daily in daily_pages.values():
		daily.popup.dress(kit)
	for page in daily_pages.values()+award_pages.values()+bonus_pages.values():
		var area:ScrollContainer = page if page is ScrollContainer else page.scroll
		kit.scrollbar(area.get_v_scroll_bar())
		kit.scrollbar(area.get_h_scroll_bar())

# Bốn mục nạp xếp trong prefab cùng thứ tự với bốn thẻ.
func event_part(activity:int) -> String:
	return "/Event Contents"+window.child(content(637)+"/Event Contents",recharge.NAMES.keys().find(activity))

func content(code:int) -> String:
	return window.tab(TAB_LABELS.keys().find(code)).content

func claim_reward(code:int):
	if kind!=code or not claim.visible or claim.disabled:
		return
	if code==850:
		events.append({"op":"welfare","action":"claim","kind":850,"id":monthly.selected})
		monthly.pending = true
	elif not slots.popup.visible:
		events.append({"op":"welfare","action":"claim","kind":kind})
	else:
		return
	claim.disabled = true

# Máy chủ từ chối trao quà: quà còn nguyên nên mở lại nút Nhận.
func reopen(code:int,id:int):
	if award_pages.has(code):
		for card in award_pages[code].cards:
			if card.id==id:
				card.claim.disabled = card.state!=1
	elif views.has(code):
		claims[code].disabled = views[code].get("rolling",false) or not views[code].rows.any(func(row): return row.state==1)

func layout(view:Vector2):
	if window:
		panel.position = Vector2.ZERO
		panel.size = view
		window.layout(view)
	else:
		panel.position = (view-panel.size)/2
	for daily in daily_pages.values():
		daily.popup.layout(view)

func drain_previews() -> Array:
	var batch := []
	for daily in daily_pages.values():
		batch.append_array(daily.popup.events)
		daily.popup.events.clear()
	for page in award_pages.values()+bonus_pages.values()+[monthly]:
		for event in page.previews:
			if event:
				batch.append(event)
		page.previews.clear()
	return batch

func draw_tabs():
	var sheet:Texture2D = textures.get("welfare")
	var skinned := sheet!=null and sheet.get_size()==Vector2(1664,154)
	for code in tabs:
		var tab:Button = tabs[code]
		tab.flat = skinned
		tab.expand_icon = true
		tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.tooltip_text = TAB_LABELS[code]
		tab.text = "" if skinned else TAB_LABELS[code]
		var region := Rect2(tabs.keys().find(code)*264,77 if code==kind else 0,264,77)
		tab.icon = Card.region(sheet,region) if skinned else null
	close.flat = skinned
	close.expand_icon = true
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.text = "" if skinned else "Đóng"
	close.tooltip_text = "Đóng"
	close.icon = Card.region(sheet,Rect2(1584,0,72,72)) if skinned else null

func open_window(first:=false,atlas:Dictionary={}):
	if panel.visible:
		return
	textures = atlas
	first_recharge = first
	panel.show()
	choose(637)

func dismiss():
	if not kind:
		panel.hide()
		return
	kind = 0
	panel.hide()
	first_recharge = false
	seconds = -1
	set_process(false)
	for code in tabs:
		hints[code].hide()
		pages[code].hide()
	for page in daily_pages.values()+award_pages.values()+bonus_pages.values():
		page.hide()
		page.clear()
	for button in claims.values():
		button.disabled = true
		button.icon = null
		button.flat = false
		button.text = "Nhận thưởng"
	claims[850].hide()
	buy.hide()
	monthly.clear()
	recharge.refresh({},null)
	bonus_page = 0
	bonus_back.hide()
	bonus_title.hide()
	recharge.hide()
	started.clear()
	views.clear()
	events.append({"op":"welfare","action":"close","kind":0})

func tab_changed(active:bool,code:int):
	if active:
		choose(code)

func choose(code:int):
	if code==0:
		dismiss()
		return
	if window and tabs.has(code):                            # bấm lại tab đang mở thì nút tab vẫn sáng
		window.open_tab(window.TABS,TAB_LABELS.keys().find(code))
	if code==kind or not tabs.has(code):
		return
	kind = code
	headers.select(tabs.values(),pages.values(),tabs.keys().find(code))
	draw_tabs()
	set_process(code==541 and views.has(541) and daily_pages[541].opened)
	if started.has(code):
		if code==541 and is_processing():
			advance(Time.get_ticks_msec())
		return
	started[code] = true
	if code==637:
		recharge.show()
	events.append({"op":"welfare","action":"open","kind":code})

func open_bonus(activity:int):
	if not started.has(637) or (activity!=0 and not bonus_pages.has(activity)):
		return
	bonus_page = activity
	recharge.visible = activity==0
	for code in bonus_pages:
		bonus_pages[code].visible = activity==code
	bonus_back.visible = activity!=0
	bonus_title.hide()
	if activity==0:
		return
	var total:String = recharge.totals[activity].text if recharge.totals.has(activity) else ""
	if window:
		bonus_back.spot = content(637)+event_part(activity)+"/Button Close"
		window.arrange(content(637),[[event_part(activity)+"/Button Close",bonus_back]])
	bonus_back.display(textures.get("recharge"),recharge.NAMES.keys().find(activity),"Quay lại",total,true)
	bonus_title.text = recharge.title(activity)
	bonus_title.visible = not bonus_back.flat and not window

func claim_bonus(card:Dictionary):
	if kind==637 and bonus_page==card.activity and not card.claim.disabled:
		events.append({"op":"welfare","action":"claim","kind":637,"activity":card.activity,"id":card.id})

func update_bonuses(view:Dictionary):
	var full := view.has("overview")
	for activity in bonus_pages:
		var group:Array = view.rows.filter(func(row):return row.activity==activity)
		var page = bonus_pages[activity]
		if full:
			page.populate(activity,group,items,icons,textures)
			for card in page.cards:
				# Repeatable pages attach their callback only on an eligible full refresh.
				if card.can_bind:
					card.claim.pressed.connect(claim_bonus.bind(card))
		else:
			page.update_states(group)
	if full:
		open_bonus(1 if first_recharge else bonus_page)

func claim_milestone(card:Dictionary,code:int):
	if kind!=code or card.state!=1 or card.claim.disabled:
		return
	events.append({"op":"welfare","kind":kind,"action":"claim","id":card.id})
	card.claim.disabled = true

func update_milestones(view:Dictionary):
	var awards = award_pages[view.kind]
	if not view.get("refresh",not awards.has_data):
		var states := {}
		for row in view.rows:
			states[row.id] = row.state
		for card in awards.cards:
			if states.has(card.id):
				awards.update(card,states[card.id])
		return
	awards.display(view,items,icons,textures)
	for card in awards.cards:
		card.claim.pressed.connect(claim_milestone.bind(card,view.kind))
	if view.kind==634 or view.get("open",true):
		update_hint(view)

func choose_day(index:int):
	var button:Button = claims[850]
	monthly.select(index,textures)
	button.visible = monthly.cells[index].row.state==1
	button.disabled = not claim.visible or monthly.pending

func update_month(view:Dictionary):
	var button:Button = claims[850]
	monthly.display(view,items,icons,textures)
	buy.show()
	buy.disabled = view.owned
	button.hide()
	button.disabled = true
	for spec in [[buy,"Mua ngay",Rect2(372,312,196,68)],[button,"Nhận thưởng",Rect2(228,312,141,51)]]:
		var action:Button = spec[0]
		if window and window.kit:                            # nút đã có hình và chữ thật
			action.text = "Mua ngay" if action==buy else "Nhận"
			continue
		action.flat = monthly.sheet!=null
		action.text = "" if action.flat else spec[1]
		action.expand_icon = true
		action.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.icon = Card.region(monthly.sheet,spec[2]) if action.flat else null
	for index in monthly.cells.size():
		var cell:Dictionary = monthly.cells[index]
		cell.box.pressed.connect(choose_day.bind(index))
		if cell.row.id==monthly.selected:
			choose_day(index)

func advance(now:int):
	if kind!=541 or not views.has(541):
		return
	var view:Dictionary = views[541]
	var current:int = view.record+maxi(0,int((now-view.get("received_ms",0))/1000.0))
	if current!=seconds:
		seconds = current
		slots.update(true,seconds,view.step,hints[541].visible)

func update_daily(view:Dictionary,was_rolling:bool):
	var daily = daily_pages[view.kind]
	var button:Button = claims[view.kind]
	var spinning:bool = view.get("rolling",false)
	if (not spinning and not was_rolling and view.get("refresh",true)) or not daily.visible:
		daily.display(view,items,icons,textures)
	if view.kind==541:
		seconds = view.record
		set_process(kind==541 and daily.opened)
	if not daily.opened:
		button.disabled = true
		return
	update_hint(view)
	daily.update(view.kind==541,view.record,view.step,hints[view.kind].visible)
	if spinning:
		for cell in daily.cells:
			if cell.row.id==view.roll_id:
				cell.play(view.prize)
				break
	button.disabled = spinning or not view.rows.any(func(row):return row.state==1)
	if window and window.kit:
		button.text = "Đang quay…" if spinning else "Nhận"
		return
	button.flat = daily.sheet!=null
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon = Card.region(daily.sheet,Rect2(0,400,196,60)) if daily.sheet else null
	button.text = "" if button.flat else ("Đang quay…" if spinning else "Nhận thưởng")

func _process(_dt:float):
	if kind==541 and panel.is_visible_in_tree():
		advance(Time.get_ticks_msec())

func update_hint(view:Dictionary):
	var hint = hints[view.kind]
	hint.apply(textures.get("top_functions"))
	match view.kind:
		541:
			# Eligibility uses server time. Only the countdown advances locally.
			hint.visible = view.rows.any(func(row):return row.id>view.step and view.record>row.threshold)
		543:
			hint.visible = view.record>view.step+1
		637:
			if view.has("overview"):
				hint.visible = recharge.refresh(view.overview,textures.get("top_functions"),textures.get("recharge"))
		850:
			hint.hide()
			hint.show()
		_:
			hint.visible = view.get("hint",view.rows.any(func(row):return row.state==1))

func receive(view:Dictionary,definitions:Dictionary,images:Dictionary={},atlas:Dictionary={}):
	if view.get("dismiss",false):
		dismiss()
		return
	if view.has("updates"):
		for update in view.updates:
			receive(update,definitions,images,atlas)
		return
	if not started.has(view.kind):
		return
	if view.has("refused"):
		reopen(view.kind,view.refused)
		return
	items = definitions
	icons = images
	var changed:bool = textures.get("welfare")!=atlas.get("welfare")
	textures = atlas
	if changed:
		draw_tabs()
	if view.get("empty_month",false):
		monthly.clear()
		buy.show()
		buy.disabled = true
		claims[850].hide()
		hints[850].hide()
		views[850] = view
		return
	var was_rolling:bool = views.get(view.kind,{}).get("rolling",false)
	views[view.kind] = view.duplicate()
	match view.kind:
		541,543:
			update_daily(view,was_rolling)
		634,553:
			update_milestones(view)
		637:
			update_hint(view)
			update_bonuses(view)
		850:
			update_hint(view)
			update_month(view)
