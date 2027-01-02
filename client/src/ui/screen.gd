# Phần vẽ mỗi khung hình: màn khởi động, các màn đăng nhập, bảng đọc thẳng từ Frame và lớp trên cảnh.
extends "contract/screen.gd"

# Bảng mục tiêu đọc lại người đang chọn theo nhịp này.
const TARGET_SECONDS := 0.2
# Unity giữ nguyên HUD sau hộp "Mất Kết Nối" và trong lúc nối lại. Phiên đã bỏ dữ liệu nhân vật thì vẽ tiếp số liệu cuối.
const LOST := ["disconnected","reconnecting"]
const HERO := ["vitals","portrait","element_icon","bar","aura","directional","skill_mode","skill_shift","effects","armed"]
const Dialogs = preload("dialog_queue.gd")

var state
var view
var profile
var dialogs:Dialogs
var boot
var phases
var boards
var riding := false
var last := {}
var drawn := false

func _init(shared,profile_panel,queue:Dialogs):
	state = shared
	view = shared.view
	profile = profile_panel
	dialogs = queue
	boot = preload("boot_screen.gd").new(shared)
	phases = preload("phase_screens.gd").new(shared,profile_panel)
	boards = preload("server_boards.gd").new(shared,profile_panel)

func update(delta:float,frame:Data.Frame) -> void:
	state.frame = frame
	state.spectator = state.spectator or frame.watch.active
	state.watching = state.spectator and frame.watch.grip!=Data.Watch.Grip.MINE
	if not state.opened:
		boot.advance(delta)
		dialogs.advance()
		return
	view.nearby.age += delta
	view.fit()
	if state.playing():
		boards.ask()
		hear(frame.events,frame.hero.local_id)
	boards.answer()
	phases.update()
	if state.spectator:
		show_spectator(frame.watch)
	boards.update()
	view.sync_admin({"phase":frame.phase,"gm_auth":frame.link.gm_auth,"gm_help":frame.link.gm_help,
		"role":frame.link.role,"editor_ready":frame.link.editor_ready})
	if state.playing() and riding!=frame.hero.riding:
		riding = frame.hero.riding
		view.set_riding(riding)
	view.network_info(frame.link.ping if state.playing() else -1,frame.link.responses,frame.link.rate,frame.link.charge)
	dialogs.advance()

# Ô kỹ năng nháy theo từng nhát của nhân vật đang hiện, kể cả khi xem bot. Tiếng thì chỉ cho việc của chính mình. Tin 125 là nhận nhiệm vụ. Tin 139 với tiến độ -2 là trả xong, -1 là hủy nên im.
func hear(events,hero:int):
	for row in events.skill_events:
		if row[1]==hero:
			view.hud.skill_bar.strike(row[3])
			if not state.watching:
				view.hud.skill_bar.accept(row[3])
	if state.watching:
		return
	for event in events.tasks:
		var shown:Dictionary = view.clicks.table.hien
		if event.command==125 and event.data[1]>=0:
			view.clicks.say(shown.thong_bao.am)
		elif event.command==139 and event.data[2]==-2:
			if view.team.mini.sealable():                    # tiếng kêu lúc dấu chạm giấy
				view.team.mini.complete(event.data[1],state.now())
			else:
				view.clicks.say(shown.con_dau.am)

func holding() -> bool:
	return not state.opened and boot.holding()

func open(assets:Data.Assets) -> void:
	boot.finish()
	state.open(assets)
	view.open(state.textures,state.visuals.get("panels",{}),state.visuals.get("kit",{}),state.skill_icons,true,state.icons)
	view.clicks.dress(view.pictures)

func decorate(kind:Art,art:Dictionary) -> void:
	match kind:
		Art.FIRST:
			if art:
				view.first_screen.present(art)
				if art.has("nen_tai"):
					view.startup.dress(art)
				decorate_login(art)
		Art.CONFIG:
			boot.decorate(art)
		Art.LOGIN:
			decorate_login(art)
		Art.ROSTER_WAIT:
			phases.keep_waiting(art.get("skins",{}))
		Art.ROSTER:
			phases.decorate(art)
		Art.WELCOME:
			dialogs.welcome_art = art

func decorate_login(art:Dictionary):
	view.client_dialog.frame.decorate(art.get("role_intro_dialog.png"))
	view.form.set_logo(art.get("role_intro_logo.png"))
	boot.sign()

func layout(size:Vector2,margin:float) -> void:
	var fresh:bool = state.size!=size or state.margin!=margin
	state.size = size
	state.margin = margin
	# draw() đã xếp chỗ rồi mới trượt thanh nút; xếp lại sau đó thì thanh nút giật về chỗ cũ.
	if fresh or not drawn:
		view.layout(size,margin)
	drawn = false

func show_spectator(watch):
	view.show_spectator({"name":watch.name,"ended":watch.ended,"rejoining":watch.rejoining,"grip":watch.grip,"note":watch.note},state.watching)

# Thứ tự cố định: nhãn, radar và HUD của cùng một khung.
func draw(scene:Scene) -> void:
	var frame:Data.Frame = state.frame
	var textures:Dictionary = view.hud.textures
	var now:int = state.now()
	var playing:bool = state.playing()
	var lost:bool = frame.phase in LOST and not last.is_empty()
	drawn = true
	if state.size!=Vector2.ZERO:
		view.layout(state.size,state.margin)
	state.target_role = scene.target_role
	state.can_act = scene.can_act
	refuse_put()
	boards.settle()
	profile.settle()
	if playing:
		watch_health(scene)
		show_target(scene)
		if not state.watching:
			view.quick_items.display(scene.quick_items,textures)
	view.monster_face.display(scene.target_monster,frame.world.monsters,state.elements,textures,now,
		playing and scene.target_monster>0,view.nearby.launch.visible and not view.nearby.target.visible)
	view.npc_talk.display(scene.talk_target,view.nearby.launch.visible and view.nearby.visible and not view.dialogue.visible
		and not view.bag.visible and not view.local_map.visible)
	show_map(scene)
	var moved:bool = view.headers.update_rows(scene.state,scene.actors,scene.clips,frame.world.monsters,frame.world.residents,
		state.elements,textures,scene.generation,now,frame.world.zones)
	moved = view.role_headers.update_rows(scene.role_rows,textures,scene.generation,now,playing and scene.entering) or moved
	view.stall_labels.update_rows(view.role_headers.admitted,scene.vendors,scene.own_stall,scene.state.get("zoom",1.0),
		scene.generation,now,textures.get("top_functions"))
	if view.plates:
		view.hud.drops.visible = view.plates.refresh(moved,view.role_headers,view.headers,state.title_code,scene.target_role,scene.target_monster,
			view.stall_labels,scene.state.get("loot",[]))
	view.measure_labels(moved)
	view.feel(frame.events.hits if playing else [],frame.hero.vitals if playing else {},now)
	if textures.has("quest_badges"):
		view.quest_layer().refresh(scene.state,scene.actors,frame.world.residents,frame.hero.npc_states,view.headers.active,view.plates,textures,now)
	if not lost:
		view.radar.refresh(scene.radar,scene.map_tiles,scene.map_positions,textures,scene.generation,now,scene.map_props)
	view.local_map.sync_quests(frame.hero.npc_states,textures)
	view.track_life(frame.events.hits if playing else [],now)
	view.caption.display(state.size,textures.get("decoration"),scene.finding_path,scene.fighting)
	view.gains.avoid = view.caption.shown()
	# view.gd ghi thêm độ lệch của thanh nút, nên vẽ trên một bản riêng ở lớp ngoài.
	var picture:Dictionary = scene.state.duplicate()
	picture.plaque = view.radar.plaque() if view.radar.visible else Rect2()
	if playing:
		last = picture
	elif lost:
		for key in HERO:
			if last.has(key):
				picture[key] = last[key]
	else:
		last = {}
	view.press_seal(now)
	view.draw_state(picture)
	view.settings.note_guide(scene.guide_off,playing and not state.watching)
	show_dojo(scene.dojo,playing)
	view.guide.refresh(scene.cue if playing and not state.watching else null,state.size,state.margin)
	if playing and not scene.entering and not view.awaiting_plates(now):
		view.cover.hide()

# Game không nhận món vừa bấm "Đặt lên" thì mở lại chi tiết món như cũ.
func refuse_put():
	if state.putting:
		state.putting = false
		view.item_details.show()

# Máu về 0 có thể tới trước tin hồi sinh của server: mở bảng ngay, tin sau chỉ bổ sung người đánh.
func watch_health(scene:Scene):
	var frame:Data.Frame = state.frame
	if state.watching or scene.entering or frame.events.revival or not frame.hero.vitals.has("values"):
		return
	view.revival.sync_health(frame.hero.vitals.values[0]>0,state.tables.get("maps",{}),state.map_id,
		scene.state.get("hero",Vector2.ZERO))

# Nút đứng bên phải bảng nhiệm vụ, dời lên theo bảng. Người xem bot không có nút.
func show_dojo(dojo,playing:bool):
	var mini = view.team.mini
	var fit := minf(state.size.x/2230,state.size.y/1080)
	var place := Vector2(state.margin+mini.aside(state.size,state.margin)+548*fit,(mini.TOP-mini.lift+200)*fit)
	view.dojo_hud.refresh(dojo,playing,playing and not state.watching,view.get_process_delta_time(),fit,place,view.chat_frame(),state.size)

func show_target(scene:Scene):
	var panel = view.nearby
	if not scene.target_role and panel.target.role<=0:
		return
	var due:bool = panel.age>=TARGET_SECONDS or panel.target.role!=scene.target_role
	if due:
		panel.age = 0.0
	panel.target.display(scene.target_role,state.frame.world.nearby,state.frame.world.bot_headers,state.factions(),
		state.portraits(),state.elements,view.hud.textures,due,panel.launch.visible)

func show_map(scene:Scene):
	var map = view.local_map
	if not map.visible:
		return
	map.sync_motion(scene.path,state.frame.hero.members,view.team.me)
	if scene.map_point!=null and map.hero!=scene.map_point:
		map.follow(map.map_id,scene.map_point,true)
