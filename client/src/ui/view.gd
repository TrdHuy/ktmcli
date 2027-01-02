extends CanvasLayer
const Spans = preload("name_spans.gd")
const Hole = preload("camera_hole.gd")
var layers := preload("canvas.gd").new()
const HurtEdge = preload("hurt_edge.gd")
const Meters = preload("meters.gd")
var hit_labels = preload("hit_labels.gd").new()
var resource_bonus = preload("resource_bonus.gd").new()
var top_functions = preload("top_functions.gd").new()
var menu_skins := {}
var bottom = preload("bottom_bar.gd").new()
var admin_sheet
var admin_open := false
var shortcuts := {}
var caption = preload("decoration_text.gd").new()
var hud = preload("overlay.gd").new()
var first_screen = preload("first_screen.gd").new()
var startup = preload("startup.gd").new()
var query_progress := preload("query_progress.gd").new()
var cover := preload("loading.gd").new()
const Account = preload("account/module.gd")
var servers = Account.make_servers()
var login_scene := TextureRect.new()
var form = Account.make()
var build := Label.new()                                     # số bản ở góc màn đăng nhập
var notifications = preload("notifications.gd").new()
var hint := Label.new()
# Chế độ khán giả: tên bot đang xem, luôn hiện trên cảnh.
var spectator := Label.new()
var spectator_note := Label.new()
var watch_bar = preload("watch_bar.gd").new()
var watch_dim = preload("watch_dim.gd").new(self)
var button := Button.new()
var npc_talk = preload("npc_talk.gd").new()
var npc_preview := false
var dialogue = preload("conversation.gd").new()
var access = Account.make_access()
var quick = Account.make_quick()
var remembers := false                                   # máy không nhớ được tài khoản thì không có thẻ nhanh
var signing_user := ""                                   # tài khoản đang đăng nhập, để thẻ nhanh hiện vòng chờ
var board = preload("event_board.gd").new()
var submission = preload("submission.gd").new()
var rounds = preload("rounds.gd").new()
var draw_panel = preload("prize_draw.gd").new()
var shop = preload("shop.gd").new()
var trade = preload("trade.gd").new()
var warehouse = preload("warehouse.gd").new()
var stalls = preload("stalls.gd").new()
var hurt_edge = null                                         # hurt_edge.gd, chỉ có từ lúc trúng đòn lần đầu
var quest_marks = null                                       # quest_marks.gd, chỉ có khi gói có huy hiệu
var headers = preload("monster_headers.gd").new()
var life_trail := preload("life_trail.gd").new()
var stall_labels = preload("stall_labels.gd").new()
var role_headers = preload("role_headers.gd").new()
var plates = null                                            # name_plates.gd, chỉ có khi bật nút Nhãn mới
var level_up = preload("equip_level_up.gd").new()
var enhance = preload("enhance.gd").new()
var signet = preload("signet.gd").new()
var crystals = preload("crystals.gd").new()
var crafting = preload("crafting.gd").new()
var dojo = preload("dojo.gd").new()
var dojo_hud = preload("dojo_hud.gd").new()
var dojo_rite = preload("dojo_rite.gd").new()
var profile = preload("profile.gd").new()
var book = preload("quest_book.gd").new()
var shells = preload("shells.gd").new()
var prayer = preload("prayer.gd").new()
var welfare = preload("welfare.gd").new()
var tokens = preload("tokens.gd").new()
var skill_tree = preload("skill_tree.gd").new()
var hotkeys = preload("hotkeys.gd").new()
var guild = preload("guild.gd").new()
var family = preload("family.gd").new()
var mail = preload("mail.gd").new()
var friends = preload("friends.gd").new()
var quick_items = preload("quick_items.gd").new()
var auto_panel = preload("auto_panel.gd").new()
var mount := Button.new()
var settings = preload("settings.gd").new()
var agenda = preload("agenda.gd").new()
var monster_face = preload("monster_face.gd").new()
var nearby = preload("nearby.gd").new()
var radar = preload("radar.gd").new()
var item_details = preload("item_details.gd").new()
var client_dialog = preload("client_dialog.gd").new()
var inspection = preload("inspection.gd").new()
var people = preload("people.gd").new()
var team = preload("team.gd").new()
var chat = preload("chat.gd").new()
var pin_box = preload("message_box.gd").new()
var message_box = preload("prompt_stack.gd").new()
var revival = preload("revival.gd").new()
var challenge = preload("challenge.gd").new()
var offline = preload("disconnected.gd").new()
var local_map = preload("local_map.gd").new()
var bag = preload("bag.gd").new()
var gains = preload("gains.gd").new()
var rewards = preload("rewards.gd").new()
var guide = preload("guide_layer.gd").new(self)
var clicks = preload("button_audio.gd").new()
var swipes = preload("swipe_scroll.gd").new()
var keyboard = preload("keyboard_lift.gd").new()
var events := []
var network := preload("ping.gd").new()
var ready_to_play := false
# Unity loads login, roster and creation as scenes of their own. Here the world
# and its controls stay mounted, so these phases are the only ones showing them.
const SCENE_PHASES := ["playing","entering","loading_region","disconnected","reconnecting"]
var in_scene := false
# The eight display surfaces are owned by this view. Only their active
# models belong to a scene. Release their references on scene exit.
var role_previews := []

# Keep insertion order and remove one registration at a time, as in the
# Unity preview manager. The owner iterates directly instead of using callbacks.
func add_preview(panel):
	role_previews.append(panel)

func remove_preview(panel):
	role_previews.erase(panel)

func release_previews():
	if inspection.current or inspection.underneath:
		inspection.reset()
	if profile.gear.state:
		profile.gear.reset()
	for preview in role_previews:
		if preview.model_id!=-1:
			preview.release_model()

func _ready():
	add_child(clicks)
	add_child(swipes)
	swipes.screen = layers
	add_child(layers)
	keyboard.layers = layers
	add_child(keyboard)
	for child in [headers,role_headers,stall_labels,caption,hit_labels]:
		layers.add_underlay(child)
	for child in [radar,hud]:
		layers.add_main(child)
	login_scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	login_scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login_scene.hide()
	build.text = preload("build_name.gd").text()
	build.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build.add_theme_font_size_override("font_size",16)
	build.add_theme_color_override("font_outline_color",Color.BLACK)
	build.add_theme_constant_override("outline_size",5)
	build.hide()
	for child in [login_scene,build,quick,form,hint,button,network]:
		layers.add_ui(child)
	spectator.hide()
	spectator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spectator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spectator.add_theme_font_size_override("font_size",22)
	spectator.add_theme_color_override("font_color",Color(1.0,0.86,0.45))
	spectator.add_theme_color_override("font_outline_color",Color.BLACK)
	spectator.add_theme_constant_override("outline_size",5)
	layers.add_ui(spectator)
	spectator_note.hide()
	spectator_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spectator_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spectator_note.add_theme_font_size_override("font_size",16)
	spectator_note.add_theme_color_override("font_outline_color",Color.BLACK)
	spectator_note.add_theme_constant_override("outline_size",4)
	spectator_note.text = "Bot đang vào lại game…"
	layers.add_ui(spectator_note)
	watch_bar.layers = layers
	watch_bar.veil = dialogue
	layers.add_ui(watch_bar)
	hud.popup.visibility_changed.connect(update_launchers)
	network.hide()
	layers.add_ui(servers)
	layers.add_ui(board)
	layers.add_ui(agenda)
	layers.add_main(monster_face)
	layers.add_ui(nearby)
	layers.add_ui(people)
	layers.add_ui(team)
	layers.add_ui(chat)
	layers.add_ui(settings,true)
	settings.plates.toggled.connect(switch_plates)
	bottom.quick.friends.pressed.connect(friends.launch.pressed.emit)
	bottom.quick.guild.pressed.connect(guild.launch.pressed.emit)
	layers.add_ui(quick_items)
	layers.add_main(top_functions)
	top_functions.hide()
	layers.add_main(bottom)
	# Thuộc vòng kỹ năng. Nằm trong settings thì theo lớp on_top, vẽ đè mọi cửa sổ (KiemTheMobile#517).
	bottom.add_child(mount)
	mount.position = Vector2(800,130)
	mount.size = Vector2(126,45)
	mount.pressed.connect(func(): events.append({"op":"mount"}))
	bottom.hide()
	layers.add_ui(auto_panel)
	layers.add_ui(shells)
	layers.add_ui(prayer)
	layers.add_ui(welfare)
	layers.add_ui(tokens)
	layers.add_ui(skill_tree)
	layers.add_ui(hotkeys)
	layers.add_ui(guild)
	layers.add_ui(family)
	layers.add_ui(mail)
	layers.add_ui(friends)
	layers.add_ui(book)
	layers.add_ui(profile)
	profile.portrait_hit.set_meta("picture",hud.portrait)       # nút trong suốt, chân dung mới là thứ nhúc nhích
	profile.fold.pressed.connect(func(): fold_role(not hud.compact))
	layers.add_ui(crafting)
	layers.add_ui(dojo)
	layers.add_window(dojo.panel)
	dojo.panel.visibility_changed.connect(update_launchers)
	layers.add_ui(rounds)
	layers.add_ui(draw_panel)
	layers.add_ui(shop)
	layers.add_ui(trade)
	layers.add_ui(stalls)
	layers.add_ui(warehouse)
	layers.add_ui(crystals)
	layers.add_ui(level_up)
	layers.add_ui(enhance)
	layers.add_ui(signet)
	layers.add_ui(submission)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("24221d")
	surface.border_color = Color("aa8850")
	surface.set_border_width_all(2)
	surface.set_corner_radius_all(7)
	team.dialog.panel.add_theme_stylebox_override("panel",surface)
	for panel in [board.chart,submission,rounds,draw_panel,trade,stalls,warehouse,shop,level_up,enhance,signet,crystals,crafting.panel,profile.panel,profile.modes,profile.allocation,profile.standing,profile.titles,profile.picker,book.panel,shells.panel,prayer.panel,welfare.panel,skill_tree.panel,hotkeys,tokens.panel,tokens.order,guild.panel,guild.list,guild.board,guild.land,guild.prompt,family.panel,mail.panel,friends.panel,quick_items.picker,auto_panel.panel,settings.panel,agenda.panel,nearby.panel,people.panel,inspection,item_details,team.panel,team.dialog,chat.panel]:
		panel.add_theme_stylebox_override("panel",surface)
		panel.visibility_changed.connect(update_launchers)
		layers.add_window(panel)
	for window in [local_map,bag,dialogue,resource_bonus.box,revival,challenge]:
		layers.add_window(window)
		window.visibility_changed.connect(update_launchers)
	layers.add_ui(local_map)
	layers.add_ui(bag)
	layers.add_main(npc_talk)
	layers.add_main(dojo_hud)
	layers.add_main(gains)                                   # trên màn chính, dưới mọi cửa sổ
	layers.add_main(rewards)
	layers.add_ui(dialogue)
	layers.add_ui(resource_bonus)
	layers.add_ui(inspection)
	for panel in [inspection,profile.gear]+team.previews:
		add_preview(panel)
	for ad in [warehouse.advertisement,bag.advertisement,profile.gear.prompt]:
		ad.top_level = false
		layers.add_ui(ad,true)
	layers.add_ui(item_details,true)
	layers.add_static(notifications)
	notifications.placing.connect(survey)
	layers.add_static(query_progress)
	layers.add_static(cover)
	layers.add_static(dojo_rite)
	layers.add_static(first_screen)
	layers.add_static(startup)
	layers.add_static(access)
	layers.add_ui(message_box,true)
	layers.add_ui(guide,true)                                # trên mọi bảng, dưới các hộp của lớp cố định
	layers.add_static(pin_box)
	layers.add_ui(revival)
	layers.add_ui(challenge)
	layers.add_static(offline)
	layers.add_static(client_dialog)
	cover.hide()
	hud.hide()
	form.hide()
	button.hide()
	button.pressed.connect(queue_choice)
	button.size = Vector2(160,48)
	hint.add_theme_constant_override("outline_size",6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE

# Thu gọn cụm nhân vật thành một dải, bảng nhiệm vụ, tổ đội và bảng sự kiện dời lên (KiemTheMobile#429). Giữ tới khi thoát game.
func fold_role(compact:bool):
	hud.compact = compact
	hud.strip.compact = compact
	profile.compact = compact
	profile.arrow.flip_h = compact
	profile.modes.hide()
	team.mini.lift = team.mini.LIFT if compact else 0.0
	board.lift = team.mini.lift
	update_launchers()

func update_launchers():
	var available:bool = not (local_map.visible or resource_bonus.box.visible or submission.visible or board.chart.visible or rounds.visible or draw_panel.visible or trade.visible or warehouse.visible or stalls.visible or shop.visible or level_up.visible or enhance.visible or signet.visible or crystals.visible or hud.popup.visible or crafting.panel.visible or dojo.panel.visible or profile.panel.visible or book.panel.visible or shells.panel.visible or prayer.panel.visible or skill_tree.panel.visible or hotkeys.visible or tokens.panel.visible or welfare.panel.visible or guild.panel.visible or family.panel.visible or mail.panel.visible or friends.panel.visible or quick_items.picker.visible or auto_panel.panel.visible or settings.panel.visible or agenda.panel.visible or item_details.visible or inspection.visible or people.panel.visible or team.panel.visible or team.dialog.visible or chat.panel.visible)
	top_functions.visible = settings.visible and available
	bottom.available = available
	settings.launch.visible = available
	quick_items.bar.visible = available
	auto_panel.launch.visible = available
	mount.visible = available and not bag.visible
	notifications.hold(not available or [bag,dialogue,revival,challenge,profile.modes].any(func(window): return window.visible))
	shells.launch.visible = false
	prayer.launch.visible = false
	welfare.launch.visible = false
	tokens.launch.visible = false
	skill_tree.launch.visible = available
	guild.launch.visible = available
	family.launch.visible = available
	mail.launch.visible = available
	friends.launch.visible = available
	book.launch.visible = available
	profile.launch.visible = available
	profile.mode.visible = available
	profile.portrait_hit.visible = available
	profile.fold.visible = available and hud.kit!=null
	crafting.launch.visible = available
	team.available = available
	team.launcher.visible = available and not hud.compact
	agenda.open.visible = false
	nearby.launch.visible = available
	board.sync_nearby(nearby.panel.visible)
	nearby.enemies.visible = available
	nearby.target.visible = available and nearby.target.role>0
	people.launch.visible = false
	chat.preview.visible = available
	for key in shortcuts:
		if key!="nearby":
			shortcuts[key].visible = bottom.visible_key(key)
	bottom.admin.visible = available and bottom.authorized

func admin_visible() -> bool:
	return is_instance_valid(admin_sheet) and admin_sheet.visible

func request_admin():
	admin_open = bottom.authorized and bottom.available and bottom.admin.is_visible_in_tree()

func sync_admin(data:Dictionary):
	bottom.sync_access(data)
	var opening:bool = admin_open and bottom.authorized and bottom.available and bottom.admin.is_visible_in_tree()
	admin_open = false
	if not is_instance_valid(admin_sheet):
		if not opening:
			return
		admin_sheet = preload("admin_sheet.gd").new(hud.textures)
		layers.add_ui(admin_sheet)
		layers.add_window(admin_sheet)
		if hud.kit:
			admin_sheet.dress(hud.kit)
		admin_sheet.layout(get_viewport().get_visible_rect().size)
		admin_sheet.populate(data.get("gm_help",[]))
	if opening or admin_sheet.visible:
		for message in admin_sheet.refresh(data,opening):
			notice(message)
		events.append_array(admin_sheet.submissions)
		admin_sheet.submissions.clear()

func layout(view:Vector2,margin:=0.0):
	if admin_visible():
		admin_sheet.layout(view)
	var holes := Hole.current(view)
	bottom.holes = holes
	team.mini.holes = holes
	query_progress.layout(view)
	resource_bonus.layout(view)
	radar.layout(view,margin)
	top_functions.layout(view,margin)
	top_functions.covered = layers.opened.size()>0 or message_box.visible or client_dialog.visible or offline.visible
	servers.layout(view)
	access.layout(view)
	quick.layout(view)
	board.layout(view,holes)
	settings.layout(view)
	quick_items.layout(view)
	auto_panel.layout(view)
	shells.layout(view)
	prayer.layout(view)
	welfare.layout(view)
	tokens.layout(view)
	skill_tree.panel.position = (view-skill_tree.panel.size)/2
	hotkeys.layout(view)
	guild.layout(view)
	family.layout(view)
	mail.layout(view)
	friends.layout(view)
	book.layout(view)
	profile.layout(view)
	crafting.size = view
	dojo.layout(view)
	dojo_rite.layout(view)
	rounds.layout(view)
	draw_panel.position = (view-draw_panel.size)/2
	shop.position = (view-shop.size)/2
	trade.position = (view-trade.size)/2
	warehouse.position = (view-warehouse.size)/2
	stalls.position = (view-stalls.size)/2
	level_up.position = (view-level_up.size)/2
	enhance.position = (view-enhance.size)/2
	signet.position = (view-signet.size)/2
	crystals.position = (view-crystals.size)/2
	submission.layout(view)
	crafting.panel.position = (view-crafting.panel.size)/2
	agenda.layout(view)
	# Khung mục tiêu nằm ngay bên phải bảng nhiệm vụ nên lui theo bảng.
	var beside:float = margin+team.mini.aside(view,margin)
	nearby.layout(view,beside,holes)
	monster_face.layout(view,beside)
	people.layout(view)
	client_dialog.layout(view)
	item_details.layout(view)
	inspection.position = (view-inspection.size)/2
	team.layout(view)
	chat.layout(view,margin)
	message_box.layout(view)
	pin_box.layout(view)
	revival.layout(view)
	challenge.layout(view)
	offline.layout(view)
	local_map.layout(view)
	bag.layout(view)
	dialogue.layout(view)
	cover.layout(view)
	first_screen.layout(view)
	startup.layout(view)
	form.layout(view)
	# Thẻ Đăng ký và Quên mật khẩu mở trên cùng hình nền, thay chỗ ô đăng nhập.
	var covered:bool = access.visible and access.covering()
	form.modulate.a = 0.0 if covered else 1.0
	hint.modulate.a = 0.0 if covered and hint.text else 1.0
	quick.visible = remembers and quick.theme!=null and form.visible and access.visible and not covered
	login_scene.size = view
	build.size = build.get_minimum_size()
	build.position = Vector2(margin+24,view.y-build.size.y-12)
	button.position = Vector2(view.x/2+(165 if form.visible else -80),view.y-78)
	notifications.layout(view)
	spectator.size = Vector2(view.x*0.6,32)
	spectator.position = Vector2(view.x*0.2,watch_bar.TOP)
	spectator_note.size = Vector2(view.x*0.6,24)
	watch_bar.arrange(view)
	spectator_note.position = Vector2(view.x*0.2,watch_bar.position.y+(96 if watch_bar.visible and watch_bar.button.visible else 34))
	hint.size = Vector2(650,38)
	hint.position = Vector2(view.x/2-325,view.y-118 if ready_to_play else view.y/2-24)

# Khai lại chỗ phải chừa cho bảng thông báo. Chỉ được gọi khi có câu đang hiện. Đi hết các cửa sổ và mảnh HUD mỗi khung thì phí,
# nên chỉ làm khi signs() đổi, hoặc sau SURVEY mili giây cho những thay đổi không có trong signs() (nút trượt, khung đổi cỡ).
const SURVEY := 250
var surveyed := []
var survey_at := 0

func survey():
	var now := Time.get_ticks_msec()
	var next := signs()
	if next==surveyed and now<survey_at:
		return
	surveyed = next
	survey_at = now+SURVEY
	var own := own_figure()
	notifications.avoid = uncovered(notifications.size)+([own] if own.has_area() else [])
	notifications.spare = hud_pieces()
	notifications.faint = caption.shown()
	notifications.bed = chat_frame()

func signs() -> Array:
	var result := [notifications.size,hud.visible,monster_face.visible,nearby.target.visible,top_functions.expanded,message_box.stack.size(),
		client_dialog.visible,offline.visible,team.dialog.visible,friends.pending.visible,hud.state.get("focus"),hud.state.get("margin"),caption.shown().size(),spectator.visible,watch_bar.visible,watch_bar.grip,watch_bar.note.visible,guide.box.is_visible_in_tree(),guide.box.position,auto_panel.launch.menu.visible]
	for window in layers.opened:
		if is_instance_valid(window):
			result.append_array([window.get_instance_id(),window.visible,window.position,window.size])
	return result

# Những chỗ bảng thông báo không được che: khung mục tiêu, nút chức năng, dòng xem bot, mọi cửa sổ và hộp đang mở.
func uncovered(area:Vector2) -> Array:
	var result := []
	for face in [monster_face,nearby.target]:
		if face.is_visible_in_tree():
			result.append(face.get_global_transform()*face.border.get_rect().merge(face.strip.get_rect()).merge(face.bar.get_rect()))
	for icon in top_functions.buttons:
		if icon.is_visible_in_tree():
			result.append(icon.get_global_rect())
	if spectator.is_visible_in_tree():
		result.append(spectator.get_global_rect())
	result.append_array(watch_bar.places())
	if guide.box.is_visible_in_tree():
		result.append(guide.box.get_global_rect())
	if auto_panel.launch.menu.is_visible_in_tree():
		result.append(auto_panel.launch.menu.get_global_rect())
	return (result+windows_shown(area)).filter(func(place): return place.has_area())

# Chỗ của mọi cửa sổ và hộp đang mở.
func windows_shown(area:Vector2) -> Array:
	return (layers.opened+message_box.stack+[client_dialog,offline,team.dialog,friends.pending]).filter(func(window):
		return is_instance_valid(window) and window.is_visible_in_tree()).map(func(window):
		return drawn(window,area).intersection(Rect2(Vector2.ZERO,area)))

func press_seal(now:int):
	var mini = team.mini
	if mini.due:
		var place:Rect2 = mini.seal.get_global_rect()
		mini.press_seal(clicks.bloom,windows_shown(layers.size).any(func(window): return window.intersects(place)),now)

# Nhân vật của mình: người, ngựa và nhãn trên đầu. Mép map giữ khung nhìn lại nên người không luôn ở giữa màn.
const FIGURE := Vector2(45,105)                              # nửa bề ngang và chiều cao từ chân tới chỗ đặt nhãn, ở mức thu phóng 1
const MOUNTED := 75.0                                         # nửa bề ngang khi cưỡi ngựa

func own_figure() -> Rect2:
	if not hud.is_visible_in_tree() or not hud.state.has("focus"):
		return Rect2()
	var own:Array = role_headers.rows.filter(func(row): return row.leader)
	var feet:Vector2 = hud.state.focus
	var zoom:float = hud.state.get("zoom",1.0)
	var half:float = MOUNTED if own and own[0].mounted else FIGURE.x
	var result := Rect2(feet-Vector2(half,FIGURE.y)*zoom,Vector2(half*2,FIGURE.y+20)*zoom)
	var label := own_label()
	return result.merge(label) if label.has_area() else result

# Vùng nhãn trên đầu của nhân vật mình, rỗng khi nhãn chưa hiện.
func own_label() -> Rect2:
	for row in role_headers.rows:
		if row.leader:
			return plates.layer.vung("v%s"%row.id) if plates and plates.layer else role_headers.area(row)
	return Rect2()

# Surface.label_heights. Một bảng dùng suốt, chỉ ghi vào mục nào đổi; hàng đứng yên và nhãn không thay thì không làm gì.
var label_heights := {}
var measured = null                                          # lớp nhãn của lần đo trước, null là nhãn cũ

func measure_labels(moved:bool):
	var layer = plates.layer if plates else null
	if not moved and is_same(layer,measured):
		return
	measured = layer
	var count := 0
	for row in role_headers.rows:
		var tall:float = -layer.song["v%d"%row.id].hop.position.y if layer else role_headers.height(row)
		if tall>0:
			count += 1
			if label_heights.get(row.id)!=tall:
				label_heights[row.id] = tall
		else:
			label_heights.erase(row.id)
	if label_heights.size()>count:
		var kept := {}
		for row in role_headers.rows:
			kept[row.id] = true
		for id in label_heights.keys():
			if not kept.has(id):
				label_heights.erase(id)

# Hoạt ảnh thanh máu trên đầu mình và trên đầu quái, xem life_trail.gd. Server chỉ báo chí mạng của đòn mình đánh ra hoặc nhận vào.
# Máu tối đa của mình đổi (lên ngựa, thay đồ) thì thanh bắt đầu lại từ mức mới, không coi là mất máu.
func track_life(hits:Array,now:int):
	var struck := {}
	for hit in hits:
		if hit.kind==5 and (hit.taken if hit.leader else hit.monster):
			struck[hit.target] = true
	if hud.visible:
		for row in role_headers.rows:
			if row.leader:
				if row.hp>=0 and life_trail.touch(row.id,hud.meters.limits[0],row.hp,struck.has(row.id),now):
					place_life(row.id,"v%d"%row.id,role_headers,row,now)
				break
	for row in headers.rows:
		if row.bar and life_trail.touch(row.id,row,row.percent,struck.has(row.owner[1]),now):
			place_life(row.id,"q"+row.id,headers,row,now)
	life_trail.settle()
	for labels in [headers,role_headers,plates]:
		if labels:
			labels.life_sheets.settle()

# Chỗ, hình và tờ vẽ của thanh máu lấy từ lớp nhãn đang vẽ nó. plate: khóa của nhãn mới, labels: node nhãn cũ.
func place_life(key,plate:String,labels:Control,row:Dictionary,now:int):
	if plates and plates.layer:
		life_trail.place(key,plates.life_sheet(plate),plates.life_box(plate),now,plates.life_rim(plate),plates.life_edge(plate))
	else:
		life_trail.place(key,labels.life_sheet(row),labels.life_box(row),now,labels.life_rim())

# Các mảnh của màn chính mà bảng thông báo nên chừa.
func hud_pieces() -> Array:
	if not hud.is_visible_in_tree():
		return []
	var result := [hud.cluster()]
	for piece in [hud.strip,team.launcher,team.mini.frame,dojo_hud.change,dojo_hud.strip,profile.mode,profile.fold,radar,radar.fold,network,top_functions.fold,top_functions.unfold,
			board.panel,board.launch,resource_bonus.launch,quick_items.bar,chat.preview.launcher,bottom.jump,bottom.setup,bottom.sit,bottom.lock_move]:
		if piece.is_visible_in_tree():
			result.append(piece.get_global_rect())
	return result+[radar.plaque(),bottom.nearby,bottom.mount_area,bottom.config_area,chat_frame()].filter(func(place): return place.has_area())

func chat_frame() -> Rect2:
	return chat.preview.background.get_global_rect() if chat.preview.is_visible_in_tree() else Rect2()

# Phần nhìn thấy của một cửa sổ. Lớp phủ cả màn và nút chỉ để chứa thì xét các con, khung có hình thì tính cả biển và nút nhô ra ngoài.
static func drawn(node:Control,area:Vector2) -> Rect2:
	var rect := node.get_global_rect()
	var holder:bool = rect.size.x>=area.x-1 and rect.size.y>=area.y-1 or node is Container or node.get_class()=="Control"
	var result := Rect2() if holder else rect
	for child in node.get_children():
		if child is Control and child.visible:
			var part:Rect2 = drawn(child,area) if holder else child.get_global_rect()
			if part.has_area():
				result = result.merge(part) if result.has_area() else part
	return result

func queue_choice():
	events.append({"op":"retry"})

func present_prompt(row:Dictionary):
	if row.has("pin"):
		pin_box.present(row)
	else:
		message_box.present(row)

func drain() -> Array:
	if form.has_error() and not client_dialog.visible:
		client_dialog.present(form.take_error())
	for ad in [warehouse.advertisement,bag.advertisement,profile.gear.prompt]:
		if ad.inspection:
			events.append(ad.inspection)
			ad.inspection = {}
		if ad.warning:
			notice(ad.warning)
			ad.warning = ""
	if pin_box.warning:
		notice(pin_box.warning)
		pin_box.warning = ""
	if not pin_box.events.is_empty():
		events.append_array(pin_box.events)
		pin_box.events.clear()
	var warning:String = message_box.take_warning()
	if warning:
		notice(warning)
	local_map.handle_places()
	shop.handle_shelf()
	for action in friends.popup.events:
		friends.dispatch(action)
	friends.popup.events.clear()
	events.append_array(bottom.drain())
	events.append_array(watch_bar.drain())
	events.append_array(welfare.drain_previews())
	var result:Array = events+board.events+bag.events+submission.events+rounds.events+draw_panel.events+trade.events+warehouse.events+stalls.events+shop.events+shop.counter.events+crystals.events+level_up.inspections+enhance.inspections+signet.inspections+crafting.events+dojo.events+dojo_hud.events+profile.titles.events+profile.allocation.events+profile.events+profile.gear.events+book.events+shells.events+prayer.events+skill_tree.events+hotkeys.events+tokens.events+welfare.events+guild.take_events()+family.events+mail.events+friends.events+auto_panel.events+settings.events+agenda.events+nearby.events+people.events+top_functions.drain()+resource_bonus.drain()+inspection.events+item_details.events+team.events+team.mini.events+chat.events+chat.take_voice()+message_box.drain()+revival.events+access.drain()+challenge.events+offline.events+forgetting(client_dialog.events)+local_map.world_map.events+local_map.events+servers.drain()+signing(form.drain())+choose_account()+guide.drain()+dialogue.drain()
	events = []
	offline.events = []
	challenge.events = []
	revival.events = []
	chat.events = []
	team.events = []
	team.mini.events = []
	nearby.events = []
	client_dialog.events = []
	people.events = []
	inspection.events = []
	item_details.events = []
	settings.events = []
	auto_panel.events = []
	shells.events = []
	prayer.events = []
	welfare.events = []
	tokens.events = []
	hotkeys.events = []
	skill_tree.events = []
	family.events = []
	mail.events = []
	friends.events = []
	book.events = []
	profile.allocation.events = []
	profile.events = []
	profile.gear.events = []
	profile.titles.events = []
	crafting.events = []
	dojo.events = []
	dojo_hud.events = []
	rounds.events = []
	if rounds.warning:
		notifications.push(rounds.warning)
		rounds.warning = ""
	draw_panel.events = []
	shop.events = []
	shop.counter.events = []
	trade.events = []
	warehouse.events = []
	stalls.events = []
	crystals.events = []
	level_up.inspections = []
	enhance.inspections = []
	signet.inspections = []
	submission.events = []
	board.events = []
	bag.events = []
	agenda.events = []
	local_map.events = []
	local_map.world_map.events = []
	return result

const DownloadNotice = preload("download_notice.gd")

func show_update_status(data:Dictionary):
	var blocking:bool = data.get("web_retry",false) or data.reason in ["app_update","missing_pack","pack_exhausted","browser_storage"]
	blocking = blocking or data.phase=="error" and DownloadNotice.fatal(data.reason)
	if data.reason=="app_update":
		startup.release()
	if data.has("pack_retry") or blocking:
		var notice := DownloadNotice.describe(data)
		if client_dialog.current!=notice:
			client_dialog.present(notice)
		if blocking:
			button.hide()
			return
	elif client_dialog.current.has("download_notice"):
		client_dialog.dismiss()
	if first_screen.visible and data.phase not in ["idle","checking","confirm"]:
		startup.prepare_download(first_screen.art)
		first_screen.dismiss()
	startup.display(data)
	ready_to_play = data.phase=="ready"
	hint.text = data.phase+"  "+data.version+"  "+data.reason
	button.visible = data.phase=="error"
	button.text = "Thử lại"
	if data.reason=="loading_image":
		hint.text = "Không thể tải ảnh cập nhật. Vui lòng khởi động lại trò chơi."
		button.text = "Thoát"

func show_session(data:Dictionary):
	if data.phase!="roster" and client_dialog.current.has("selection"):
		client_dialog.dismiss()
	if data.phase!="playing":
		admin_open = false
		if admin_visible():
			admin_sheet.dismiss()
	if data.phase!="playing" and query_progress.visible:
		query_progress.clear()
	if data.phase!="playing" and settings.visible:
		notifications.reset()
	if data.phase=="playing" and not settings.visible:
		hint.text = ""
	settings.visible = data.phase=="playing"
	bottom.visible = settings.visible
	update_launchers()
	if not settings.visible:
		if data.phase!="loading_region":
			top_functions.reset()
		bottom.reset()
		if data.phase!="loading_region":
			resource_bonus.dismiss()
	resource_bonus.suspend(data.phase=="loading_region")
	if bottom.visible:
		bottom.select(false,true)
	set_riding(data.get("riding",false))
	quick_items.visible = settings.visible
	auto_panel.visible = settings.visible
	shells.visible = settings.visible
	prayer.visible = settings.visible
	welfare.visible = settings.visible
	tokens.visible = settings.visible
	skill_tree.visible = settings.visible
	guild.visible = settings.visible
	family.visible = settings.visible
	mail.visible = settings.visible
	friends.visible = settings.visible
	book.visible = settings.visible
	profile.visible = settings.visible
	crafting.visible = settings.visible
	if not settings.visible:
		settings.panel.hide()
		quick_items.reset()
		# A map transition closes system settings, but the auto-fight dialog
		# survives on the hidden UI layer until gameplay resumes.
		if data.phase!="loading_region":
			auto_panel.panel.hide()
		shells.panel.hide()
		prayer.panel.hide()
		welfare.dismiss()
		tokens.panel.hide()
		hotkeys.dismiss()
		hotkeys.hide()
		hotkeys.events.clear()
		skill_tree.panel.hide()
		guild.panel.hide()
		family.panel.hide()
		if data.phase!="loading_region":
			mail.dismiss()
		friends.panel.hide()
		book.panel.hide()
		profile.panel.hide()
		crafting.panel.hide()
		dojo.panel.hide()
		rounds.hide()
		draw_panel.hide()
		shop.hide()
		trade.display({"open":false})
		trade.dialog.hide()
		trade.events.clear()
		warehouse.hide()
		stalls.hide()
		stalls.clear_review()
		stalls.events.clear()
		level_up.hide()
		enhance.hide()
		signet.hide()
		crystals.hide()
		submission.hide()
	agenda.visible = data.phase=="playing"
	if not agenda.visible:
		agenda.panel.hide()
	people.visible = data.phase=="playing"
	nearby.visible = people.visible
	people.me = data.role
	if not people.visible:
		inspection.hide()
		release_previews()
		item_details.hide()
		people.panel.hide()
		nearby.reset()
	team.visible = data.phase=="playing"
	team.me = data.role
	if data.phase in ["disconnected","guest","lost"]:
		team.reset()
		dojo_rite.hide()
	chat.visible = data.phase=="playing"
	if chat.visible:
		chat.me = data.name
	else:
		board.reset()
		chat.panel.hide()
		if data.phase=="guest":
			profile.gear.reserve.button_pressed = false
			board.event_enabled = false
			chat.reset()
	offline.display("" if data.phase=="reconnecting" else data.phase)
	# Đang đăng nhập thì hai thẻ nằm trong khung giấy vẫn hiện, chỉ khóa lại.
	var busy:bool = data.phase=="authenticating" and access.theme!=null
	access.visible = data.enabled and (busy or data.phase in ["guest","lost"])
	access.set_busy(busy)
	quick.set_waiting(signing_user if busy else "")
	if data.phase!="playing":
		message_box.dismiss()
		pin_box.dismiss()
		revival.update_prompt({"close":true})
		challenge.dismiss()
		if data.phase=="loading_region":
			rewards.clear_pending()
			gains.clear_pending()
		else:
			rewards.clear()
			gains.clear()
		local_map.dismiss()
		bag.hide()
		dialogue.display({"close":true})
	cover.visible = data.phase in ["loading_region","entering"]
	in_scene = data.phase in SCENE_PHASES
	hud.visible = in_scene
	layers.underlay.visible = in_scene
	if cover.visible:
		load_plates()
	settings.show_shortcuts(data.enabled,ready_to_play)
	button.hide()
	form.visible = data.enabled and data.phase not in ["playing","servers","disconnected","reconnecting"]
	login_scene.visible = form.visible or data.phase=="servers"
	build.visible = data.enabled and data.phase in ["guest","lost","authenticating"]
	if data.phase=="servers":
		form.clear_credentials()
		servers.open(data)
	else:
		servers.hide()
	if form.visible or data.phase=="playing":
		form.show_phase(data.phase,data.get("choices",[]),data.get("options",[]))
		if data.phase=="guest":
			hint.text = ""
		elif data.phase!="creation" and not data.get("failure","").is_empty():
			notice(data.failure)

# Nút rời game đang ẩn vì người xem đang điều khiển bot.
var exits := []

func show_spectator(data:Dictionary,viewing:=true):
	watch_dim.apply(viewing)
	# Phiên là của bot: không thoát hay đổi nhân vật được.
	if viewing:
		for exit in exits:
			exit.show()
		exits.clear()
	else:
		for exit in [settings.leave,settings.quit_game]:
			if exit.visible:
				exit.hide()
				exits.append(exit)
	watch_bar.display(data.get("grip",0) if in_scene else 0,data.get("note",""))
	var name:String = data.get("name","")
	var ended:String = data.get("ended","")
	spectator.visible = ((in_scene and not name.is_empty()) or not ended.is_empty()) and not watch_bar.status.is_visible_in_tree()
	spectator.text = ("Đang xem: "+Spans.plain(name) if name else "Chế độ xem")+("\n"+ended if ended else "")
	spectator.size.y = 64 if ended else 32
	# A quiet gap while the bot enters the game again. Hidden once frames return.
	spectator_note.visible = data.get("rejoining",false) and ended.is_empty() and not watch_bar.note.is_visible_in_tree()

# Thẻ Tài khoản nhanh (KiemTheMobile#433). Chọn thì chờ, thiếu mật khẩu thì điền tên, xóa thì hỏi lại.
func choose_account() -> Array:
	var result := []
	for event in quick.drain():
		match event.op:
			"login_saved":
				signing_user = event.user
				result.append(event)
			"type_password":
				form.prefill(event.user,"")
			"add_account":
				form.prefill("","")
			"forget_account":
				client_dialog.present({"title":"Xóa tài khoản","content":"Xóa %s khỏi máy này? Mật khẩu đã nhớ cũng bị xóa."%event.user,
					"ok":event,"cancel":{},"welcome":false})
	return result

# Người chơi vừa đồng ý xóa: ô đăng nhập đang giữ đúng tài khoản đó thì cũng phải trống (KiemTheMobile#443).
func forgetting(rows:Array) -> Array:
	for row in rows:
		if row.op=="forget_account":
			form.forget(row.user)
	return rows

func signing(rows:Array) -> Array:
	for row in rows:
		if row.op=="login":
			signing_user = row.user
	return rows

func notice(message:String):
	if settings.visible and message:
		notifications.push(message)
	else:
		hint.text = message

func outfit_status(text:String,loading:bool):
	settings.outfit.disabled = loading
	notice(text)

func wallet(labels:Array):
	bag.wallet(labels,hud.textures)
	submission.wallet(labels)
	shop.wallet(labels,hud.textures)
	for window in [signet,enhance,level_up,crystals,trade,warehouse,stalls,tokens]:
		window.purse.wallet(labels,hud.textures)

func set_riding(riding:bool):
	mount.tooltip_text = "Xuống ngựa" if riding else "Lên ngựa"
	mount.text = "" if mount.icon else mount.tooltip_text

const MessageBox = preload("message_box.gd")
const Kit = preload("kit.gd")
const HudDress = preload("hud_dress.gd")
const EntryDress = preload("entry_dress.gd")

var pictures:Kit

# Dịch shader lần đầu mất gần một giây trên tablet, nên nhãn mới nạp trong màn chờ vào map đầu tiên, rồi giữ tới khi thoát game. Nhãn cũ chỉ ẩn khi nhãn
# mới đã nạp xong và vẽ được trên máy này. Tắt thì nhãn mới bị xóa ngay.
func switch_plates(on:bool):
	settings.note_plates("chờ" if on else "tắt")
	if plates:
		plates.stop()
		plates = null
		show_headers(true)

func load_plates():
	if plates or not settings.plates.button_pressed or not pictures:
		return
	plates = preload("name_plates.gd").new()
	plates.settled.connect(judge_plates)
	layers.underlay.add_child(plates)
	layers.underlay.move_child(plates,role_headers.get_index()+1)
	settings.note_plates("nạp…")
	plates.prepare(pictures)

# Màn chờ đợi nhãn mới nhiều nhất PATIENCE. Quá thì vào game bằng nhãn cũ.
func awaiting_plates(now:int) -> bool:
	if plates and plates.expired(now):
		judge_plates("quá lâu")
	return plates!=null and plates.loading

func judge_plates(fault:String):
	if fault:
		push_warning("NAME_PLATES ",fault)
		settings.plates.set_pressed_no_signal(false)
		switch_plates(false)
	else:
		show_headers(false)
	settings.note_plates("lỗi" if fault else "bật")

func show_headers(shown:bool):
	headers.visible = shown
	role_headers.visible = shown
	hud.drops.visible = shown
	stall_labels.lend(not shown)

const FIT_BUDGET := 6000                                     # micro giây mỗi khung hình ở màn đăng nhập
var fitting := []                                             # việc mặc hình chưa làm, theo thứ tự: [nơi có hàm, tên hàm, tham số]

# Mặc các màn đăng nhập ngay. Hơn ba mươi bảng còn lại chưa ai mở được: later thì fit() làm dần, không thì làm luôn.
func open(textures:Dictionary,panels:={},art:={},skills:={},later:=false,wares:={}):
	var kit := Kit.new(art)
	pictures = kit
	kit.install(textures,skills,wares)
	EntryDress.apply(self,kit,textures)
	client_dialog.frame.dress(kit)
	message_box.kit = kit
	cover.textures = textures
	form.decorate(textures.get("login_controls"))
	login_scene.texture = textures.get("login_scene")
	access.decorate(textures.get("login_controls"),textures.get("challenge_glyphs"))
	servers.decorate(textures.get("login_controls"))
	kit.settle(EntryDress.FIRST)
	hud.show()                                               # ngay ở đây, vì màn đăng nhập ẩn nó trước khi fit() xong
	fitting = windows(kit,textures,panels)
	fitting.append([self,&"furnish",[kit,textures]])
	if not later:
		fit(false)

func fit(paced:=true):
	var limit := Time.get_ticks_usec()+FIT_BUDGET
	while fitting:
		var work:Array = fitting.pop_front()
		work[0].callv(work[1],work[2])
		if paced and Time.get_ticks_usec()>limit:
			return

func windows(kit:Kit,textures:Dictionary,panels:Dictionary) -> Array:
	var result := []
	for window in [bag,profile.picker,skill_tree,hotkeys,crafting,dojo,dojo_hud,dojo_rite,crystals,enhance,signet,team,people,nearby,inspection,family,guild,
			bag.advertisement,warehouse.advertisement,profile.gear.prompt,level_up,warehouse,trade,stalls,shop,settings,
			auto_panel,quick_items.picker,agenda,draw_panel,board.chart,prayer,
			shells,submission,rounds,resource_bonus,challenge,query_progress,gains,hit_labels,network,dialogue,item_details,offline,revival,notifications,rewards,guide]:
		result.append([window,&"dress",[kit]])
	result.append_array([[self,&"dress_boxes",[kit]],[self,&"dress_hud",[kit,textures]],[caption,&"dress",[kit]],
		[profile,&"dress",[panels.get("role_info",{}),panels.get("role_points",{}),kit]]])
	for row in [[local_map,"local_map"],[tokens,"token_shop"],[book,"quest_book"],[mail,"mail_box"],[friends,"friend_box"],[chat,"chat_box"],[welfare,"welfare"]]:
		result.append([row[0],&"dress",[panels.get(row[1],{}),kit]])
	return result

# Giảm chuyển động: nút, cửa sổ, vệt sáng của 7 nút và của thẻ chi tiết, huy hiệu nhiệm vụ, rìa đỏ. Mảnh tạo muộn thì lúc tạo lấy theo radar.
func calm(on:bool):
	clicks.calm(on)
	for piece in [top_functions,radar,local_map,guide,item_details,quest_marks,hurt_edge,life_trail,crafting,dojo,dojo_rite]:
		if piece:
			piece.calm = on

# Nằm dưới mọi nhãn. Gói chưa có hình thì không tạo.
func quest_layer() -> Control:
	if not quest_marks:
		quest_marks = under(preload("quest_marks.gd").new())
		quest_marks.calm = radar.calm
	return quest_marks

func under(layer:Control) -> Control:
	layers.underlay.add_child(layer)
	layers.underlay.move_child(layer,0)
	return layer

func feel(hits:Array,vitals:Dictionary,now:int):
	if not hurt_edge and (hits.any(HurtEdge.hurts.bind(vitals)) or Meters.low(vitals)):
		hurt_edge = HurtEdge.new()
		hurt_edge.calm = radar.calm
		layers.add_main(hurt_edge)
	if hurt_edge:
		hurt_edge.refresh(hits,vitals,now)

# Hộp hỏi nằm rải trong các bảng, nên tìm hết rồi thay một lượt.
func dress_boxes(kit:Kit):
	for box in find_children("*","ColorRect",true,false):
		if box is MessageBox:
			box.dress(kit)

func dress_hud(kit:Kit,textures:Dictionary):
	HudDress.apply(self,kit,textures)

func furnish(kit:Kit,textures:Dictionary):
	offline.decorate(textures.get("disconnect"))
	if not notifications.kit:
		notifications.marquee.texture = textures.get("Input_ThongBao")
	local_map.world_map.effects = textures.get("bag_effects")
	chat.set_stickers(textures.get("stickers"),kit)
	chat.preview.artwork(textures)
	rewards.textures = textures
	dialogue.textures = textures
	submission.textures = textures
	team.mini.decorate(textures.get("mini_frame"))
	board.apply_images(textures)
	hotkeys.textures = textures
	hud.textures = textures
	query_progress.spinner.setup(textures.get("query_progress"),10,1.0)
	bottom.artwork(textures)
	settings.artwork(textures.get("system_menu"))
	top_functions.set_art(textures.get("top_functions"))
	for pair in [[mount,"Brn_ngua2"],[auto_panel.launch,"btn_auto"]]:
		var control:Button = pair[0]
		control.icon = textures.get(pair[1])
		control.flat = control.icon!=null
		control.expand_icon = true
		control.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		control.clip_text = true
		control.add_theme_font_size_override("font_size",12)
	shortcuts = {"bag":bottom.bag,"profile":profile.launch,"skills":skill_tree.launch,"guild":guild.launch,"family":family.launch,
		"book":book.launch,"friends":friends.launch,"settings":settings.launch,"mail":mail.launch,
		"crafting":crafting.launch,"people":people.search_button,"nearby":nearby.launch}
	for key in shortcuts:
		var link:Button = shortcuts[key]
		var icon := "Btn_gan" if key=="nearby" else "Bottom_Icon_"+str(bottom.ART[key])
		if not link.text.is_empty():
			link.tooltip_text = link.text
		if not menu_skins.has(key):
			var skin := preload("bottom_skin.gd").new()
			link.add_child(skin)
			menu_skins[key] = skin
		menu_skins[key].setup(null if key=="nearby" or bottom.kit else textures.get("bottom_base"),textures.get(icon),textures.get("cham"))
		if bottom.kit:
			menu_skins[key].write(bottom.kit,bottom.CAPTIONS[key])
		link.text = "" if textures.get(icon) else link.tooltip_text
		link.flat = textures.get(icon)!=null
		link.clip_text = true
		link.add_theme_font_size_override("font_size",13)
	auto_panel.textures = textures
	book.textures = textures
	mail.textures = textures
	kit.tidy(self)

func draw_state(data:Dictionary):
	bag.advertisement.refresh_private(chat.last_private)
	profile.gear.prompt.refresh_private(chat.last_private)
	if bottom.visible:
		var view := get_viewport().get_visible_rect().size
		bottom.layout(view,data.get("margin",0),get_process_delta_time())
		# The ping panel sits above the function icons and ends at the minimap frame.
		var factor := minf(view.x/2230,view.y/1080)
		network.scale = Vector2.ONE*factor
		network.position = Vector2(radar.axis-(radar.SIZE.x/2+34)*factor,20*factor)-network.size*Vector2(1,0.5)*factor
		if nearby.target.visible and nearby.target.get_global_rect().intersects(Rect2(network.position,network.size*factor)):
			network.position.y = nearby.target.get_global_rect().end.y+1
		bottom.toggle.visible = bottom.available
		mount.position = bottom.mount_area.position
		mount.size = bottom.mount_area.size
		auto_panel.launch.position = bottom.config_area.position
		auto_panel.launch.size = bottom.config_area.size
		auto_panel.launch.refresh(data.get("skill_mode",0),factor)
		for key in shortcuts:
			var link:Button = shortcuts[key]
			var area:Rect2 = bottom.nearby if key=="nearby" else bottom.cells[key]
			link.visible = bottom.available if key=="nearby" else bottom.visible_key(key)
			link.disabled = bottom.disabled_key(key)
			menu_skins[key].update(link.disabled,bottom.marked(key))
			link.size = area.size
			link.position = area.position
		quick_items.bar.visible = bottom.showing_skills()
		quick_items.seat(view,data.get("margin",0),bottom.skill_shift)
		data.skill_shift = bottom.skill_shift if bottom.showing_skills() else Vector2(0,view.y)
	team.mini_active(data.get("margin",0),board.active or nearby.panel.visible)
	team.mini.update_tasks(data.get("tasks",[]))
	if hud.visible and data.get("hits"):
		var label := own_label()
		hit_labels.display(data,Vector2(data.get("focus",Vector2.ZERO).x,label.position.y) if label.has_area() else null)
	else:
		hit_labels.display({})
	hud.update_state(data)
	profile.fold.scale = team.launcher.scale
	profile.fold.position = hud.fold_spot()-profile.fold.size/2

func bag_at(point:Vector2) -> bool:
	return not cover.visible and not dialogue.visible and bottom.bag.is_visible_in_tree() and bottom.bag.get_global_rect().has_point(point)

func open_bag(data:Dictionary):
	bag.display(data,hud.textures)

func quick_at(point:Vector2) -> int:
	if not cover.visible and not dialogue.visible:
		return hud.skill_bar.at(point)
	return -1

func show_dialog(data:Dictionary):
	if npc_preview:
		item_details.hide()
		npc_preview = false
	if not data.get("close",false):
		bag.hide()
	dialogue.display(data)

func inspect_effect(point:Vector2) -> bool:
	return not cover.visible and not dialogue.visible and hud.inspect_effect(point)

func network_info(ping:int,responses:int,fps:float,charge:int):
	network.refresh(ping,responses,fps,charge)
