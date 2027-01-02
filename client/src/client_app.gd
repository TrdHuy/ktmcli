# File lắp ráp của client: dựng flow, infra, game, ui và chuyển dữ liệu giữa chúng. Không có luật chơi, không có chữ cho
# người chơi đọc. Thứ tự trong frame() ghi ở AGENTS.md và là một phần của contract.
extends "contract/client.gd"

const Data = preload("../libs/gamedata/src/module.gd")
const Flow = preload("flow/module.gd")
const Infra = preload("infra/module.gd")
const Game = preload("game/module.gd")
const Ui = preload("ui/module.gd")
const Art = Infra.Content.Art
const Action = Flow.Verdict.Action
# Màn chọn và tạo nhân vật dùng bộ ảnh riêng, trả lại khi rời.
const ROSTER := ["roster","creation"]
const ROSTER_WAIT := ["roster","role_list_sent"]
# Màn đăng nhập hiện ở các phase này. Ba bước ở SILENT giữ nguyên màn trước.
const LOGIN := ["guest","lost","authenticating"]
const SILENT := ["creating","entering","role_error"]
const FULL_VOLUME := 100

var flow := Flow.make()
var infra := Infra.make()
var game := Game.make()
var ui := Ui.make()
var plan := Flow.Plan.new()
var launch := Infra.Launch.new()
# Khung vừa nhận từ infra. Giữ tới khung sau để trả snapshot().
var frame := Data.Frame.new()
var opened := false
# Đã đưa ảnh màn cấu hình cho lần tải này.
var dressed := false
var phase := ""
var roster_waiting := false
var login_shown := false
var entering := false
var world_shown := false
# Đang chờ ảnh bản đồ thế giới. Đóng bản đồ lúc này cũng phải trả, không thì ảnh tới muộn nằm lại trong bộ nhớ.
var world_asked:Game.Load = null
# Cặp phiếu đang tải bản đồ của bảng quà: của game và của infra.
var bonus := []
# Âm lượng nhạc và tiếng nút trong thiết lập, theo khung đã vẽ gần nhất.
var volume := [FULL_VOLUME,FULL_VOLUME]
var online := false
# Ngón vừa nhấn, chờ biết nút của ui có nhận hay không.
var pressed:InputEventScreenTouch

func _init():
	add_child(infra)
	add_child(game)
	add_child(ui)

func _ready():
	launch = infra.device().launch()
	var setup := Flow.Setup.new()
	setup.origin = launch.origin
	setup.platform = launch.platform
	setup.reachability = launch.reachability
	setup.watch_route = launch.watch_route
	setup.watch_ticket = launch.watch_ticket
	if launch.trace_portals:
		game.trace_portals()
	if launch.trace_panels:
		ui.trace_panels()
	ui.feel(launch.vibration,launch.calm)
	plan = flow.start(setup)
	if plan.spectate:
		game.watch()
		ui.read_only()
		print("WATCH_MODE")
	decorate(Art.FIRST)
	infra.device().mark("first_screen",null)
	print("NETWORK_STATUS ",launch.reachability)
	send_dialogs()
	if plan.update_now:
		check_content()

func check_content():
	infra.content().start(plan.origin,plan.app_version)

func decorate(kind:Art):
	dress(kind,infra.content().art(kind,plan.app_version))

func dress(kind:Art,art:Dictionary):
	ui.screen().decorate(kind as Ui.Screen.Art,art)

func _process(delta:float):
	release_press()
	if infra.device().observe_due("login" in ui.actions().screens()):
		report()
	# Mở nội dung trước khi đọc phiên, để màn đăng nhập hoặc kênh xem bot hiện ngay trong khung này.
	if not opened and frame.update.phase=="ready" and not ui.screen().holding():
		open()
	read(delta)
	for intent in ui.actions().drain():
		route(intent.op,intent.data)
	if opened:
		play(delta)
	send_dialogs()
	warn_version()
	var view := get_viewport().get_visible_rect().size
	ui.screen().layout(view,infra.device().margin(view.x) if opened else 0.0)
	respond()

# Tiếng và nhịp rung của khung này.
func respond():
	for sound in ui.actions().take_sounds():
		infra.sound().play(sound,volume[1] if online else FULL_VOLUME)
	var buzz := ui.actions().take_vibration()
	if buzz:
		infra.device().vibrate(buzz)

func open():
	opened = true
	var assets := infra.content().take_assets()
	game.simulation().open(assets)
	ui.screen().open(assets)
	if plan.spectate:
		infra.connection().watch(plan.watch_route,plan.watch_ticket)
	infra.device().mark("login_ui_ready",null)
	RenderingServer.frame_post_draw.connect(infra.device().frame_drawn)

# Bước 1 và 2: đọc phiên, cho flow và ui xem, đưa ảnh của màn sắp hiện.
func read(delta:float):
	frame = infra.connection().poll()
	flow.observe(frame,infra.content().failed_pack())
	var changed := opened and phase!=frame.phase
	if changed:
		roster_waiting = false
		change_art()
	if opened and frame.phase=="authenticating" and not roster_waiting and frame.link.login_wait in ROSTER_WAIT:
		roster_waiting = true
		decorate(Art.ROSTER_WAIT)
	ui.screen().update(delta,frame)
	var ready:bool = frame.update.phase=="ready"
	if ready and not dressed:
		decorate(Art.CONFIG)
		decorate(Art.LOGIN)
	dressed = ready
	if changed:
		fill_login()

func change_art():
	if frame.phase in ROSTER:
		decorate(Art.ROSTER)
	elif frame.phase!="loading_villages":
		infra.content().release_art(Art.ROSTER)
		dress(Art.ROSTER,{})

# Điền tài khoản đã lưu khi màn đăng nhập vừa hiện lại, không đè lên chữ người chơi đang gõ.
func fill_login():
	if frame.phase in SILENT:
		return
	var showing:bool = frame.phase in LOGIN
	if showing and not login_shown:
		var saved := infra.device().saved_account()
		ui.panels().prefill(saved.get("user",""),saved.get("password",""),launch.remembers)
	login_shown = showing

# Bước 3: một thao tác của người chơi.
func route(op:String,data:Dictionary):
	var verdict := flow.decide(op,data)
	match verdict.action:
		Action.START_UPDATE:
			check_content()
		Action.ANSWER_UPDATE:
			if infra.content().answer(verdict.accepted) and not verdict.accepted:
				quit()
		Action.QUIT:
			if verdict.url:
				open_store(verdict.url)
			quit()
		Action.PASS:
			forward(verdict,data)

func open_store(url:String):
	OS.shell_open(url)

func quit():
	get_tree().quit()

func forward(verdict:Flow.Verdict,data:Dictionary):
	var op := verdict.op
	if op=="access":
		manage_account(data)
	elif op=="retry_scene_pack":
		infra.content().retry_pack(data.serial)
	elif op=="toggle_trial":
		infra.device().toggle_trial()
	elif op=="save_feel":
		infra.device().save_feel(data.vibration,data.calm)
	elif op in Game.Controls.HANDLES:
		game.controls().handle(op,data)
	elif Infra.Command.ENTRY.has(op):
		enter(command(op,data),verdict.quit_after)
	elif Infra.Command.VOICE.has(op):
		talk(command(op,data))
	else:
		infra.connection().send(command(op,data))

func command(op:String,data:Dictionary) -> Infra.Command:
	var next := Infra.Command.new()
	next.op = op
	next.data = data
	return next

func enter(step:Infra.Command,quit_after:bool):
	await infra.connection().enter(step)
	if quit_after:
		quit()

func talk(step:Infra.Command):
	var text:String = await infra.sound().voice(step)
	if text:
		ui.panels().notice(text)

func manage_account(data:Dictionary):
	var accounts := flow.accounts()
	if data.action=="cancel":
		accounts.clear()
		infra.connection().account("cancel",{})
		return
	var page := accounts.step(data.action,data.fields)
	if page.submit:
		var waiting := Ui.AccountPage.new()
		waiting.busy = true
		ui.panels().account(waiting)
		send_dialogs()
		page = accounts.complete(await infra.connection().account(page.submit,page.fields))
	send_dialogs()
	show_account(page)

func show_account(page:Flow.AccountPage):
	var next := Ui.AccountPage.new()
	next.page = page.page
	next.error = page.error
	next.message = page.message
	next.back = page.back
	next.text = page.text
	next.marked = page.marked
	next.seconds = page.seconds
	next.address = page.address
	ui.panels().account(next)

# Bước 4 tới 7: chạy game và vẽ.
func play(delta:float):
	var clip := infra.sound().take_recording()
	if clip:
		ui.panels().recording(clip)
	if phase!=frame.phase:
		change_phase()
	var wanted := game.simulation().step(delta,frame,surface())
	if wanted.entrance:
		infra.content().plan_entrance(wanted.entrance)
	var want := tiles(wanted)
	var images := infra.content().tiles(want)
	wanted.bare_shown = want.bare_shown
	var scene := game.simulation().draw(images)
	online = game.simulation().snapshot().online
	volume = scene.state.display.slice(0,2)
	send_orders()
	fetch_loads()
	send_views()
	clean_up()
	mark(scene)
	infra.sound().mix(scene.state,scene.muted)
	infra.sound().music(delta,volume[0])
	draw(scene)

func change_phase():
	phase = frame.phase
	if phase in ["playing","lost"]:
		game.simulation().change_region(infra.content().take_region())
	if phase=="playing":
		infra.device().mark("scene_config_loaded",null)
		infra.device().mark("presentation_begin",null)

func surface() -> Game.Surface:
	var shown := ui.actions().surface()
	var next := Game.Surface.new()
	next.view = shown.view
	next.margin = infra.device().margin(shown.view.x)
	next.panels = shown.panels
	next.skills_shown = shown.skills_shown
	next.reserve_gear = shown.reserve_gear
	next.book_quest = shown.book_quest
	next.touched = shown.touched
	next.label_heights = shown.label_heights
	next.calm = shown.calm
	next.trial = infra.device().trial()
	return next

func tiles(wanted:Game.Wanted) -> Infra.Tiles:
	var next := Infra.Tiles.new()
	next.map_id = wanted.map_id
	next.ids = wanted.ids
	next.slots = wanted.slots
	next.margin = wanted.margin
	next.bare = wanted.bare
	return next

func send_orders():
	for order in game.controls().take_orders():
		infra.connection().send(command(order.op,order.data))

# Phiếu đọc tại chỗ được trả lời ngay, nên bảng nó sinh ra kịp hiện trong khung này.
func fetch_loads():
	if bonus:
		bonus[0].percent = bonus[1].percent
		bonus[0].verifying = bonus[1].verifying
	for load in game.loads().take():
		fetch(load)

func fetch(ticket:Game.Load):
	var job := Infra.Job.new()
	job.kind = ticket.kind as Infra.Job.Kind
	job.request = ticket.request
	if job.kind==Infra.Job.Kind.BONUS_MAP:
		bonus = [ticket,job]
	if job.kind==Infra.Job.Kind.WORLD_ART:
		world_asked = ticket
	var data:Dictionary = await infra.content().load_job(job)
	# Không có ảnh thì không có gì để trả.
	if world_asked==ticket and data.is_empty():
		world_asked = null
	if bonus and bonus[0]==ticket:
		bonus = []
	game.loads().complete(ticket,data)

func send_views():
	for view in game.controls().take_views():
		var next := Ui.PanelView.new()
		next.panel = view.panel
		next.data = view.data
		ui.panels().show(next)
		if view.panel=="close" and view.data.panel=="bonus":
			bonus = []
			infra.content().cancel_bonus()

func clean_up():
	var panels := ui.actions().surface().panels
	var shown:bool = panels.has("world_map")
	if world_shown and not shown or world_asked and not panels.has("local_map"):
		infra.content().release_world()
		world_asked = null
	elif shown:
		world_asked = null
	world_shown = shown

func mark(scene:Game.Scene):
	if frame.phase=="playing":
		infra.device().mark("move",scene.state.hero)
		if entering and not scene.entering:
			infra.device().mark("reveal",scene.state.hero)
		if scene.entry_blocker:
			infra.device().mark("blocked",scene.entry_blocker)
	entering = scene.entering

func draw(scene:Game.Scene):
	var next := Ui.Scene.new()
	next.state = scene.state
	next.generation = scene.generation
	next.actors = scene.actors
	next.clips = scene.clips
	next.role_rows = scene.role_rows
	next.vendors = scene.vendors
	next.own_stall = scene.own_stall
	next.radar = scene.radar
	next.map_tiles = scene.map_tiles
	next.map_positions = scene.map_positions
	next.map_props = scene.map_props
	next.path = scene.path
	next.map_point = scene.map_point
	next.target_role = scene.target_role
	next.target_monster = scene.target_monster
	next.talk_target = scene.talk_target
	next.quick_items = scene.quick_items
	next.finding_path = scene.finding_path
	next.fighting = scene.fighting
	next.entering = scene.entering
	next.can_act = scene.can_act
	next.cue = scene.cue
	next.guide_off = scene.guide_off
	next.dojo = scene.dojo
	ui.screen().draw(next)

func send_dialogs():
	for dialog in flow.take_dialogs():
		var next := Ui.Dialog.new()
		next.key = dialog.key
		next.close = dialog.close
		next.polite = dialog.polite
		next.title = dialog.title
		next.content = dialog.content
		next.ok = dialog.ok
		next.cancel = dialog.cancel
		ui.panels().dialog(next)

# Lời nhắc bản cũ chỉ đọc được một lần, nên chờ tới khi màn hình rảnh. Câu hỏi của server ("confirm") không chặn nó.
func warn_version():
	if not opened or entering or not (frame.phase in ROSTER or frame.phase=="playing"):
		return
	var screens := ui.actions().screens()
	if "map-loading" in screens or "dialog" in screens and not ui.actions().surface().panels.has("confirm"):
		return
	var text := infra.content().take_version_warning()
	if text:
		flow.warn_version(text)
		send_dialogs()

# Trạng thái cho trang web chứa game.
func report():
	var state := Infra.Observation.new()
	state.scene = str(name)
	state.screens = ui.actions().screens()
	if opened:
		var hero := game.simulation().snapshot()
		state.online = hero.online
		state.hero = hero.hero
	state.extra = ui.actions().watch_report()
	infra.device().observe(state)

func snapshot() -> Snapshot:
	var result := Snapshot.new()
	result.phase = frame.phase
	result.content = frame.update.phase
	result.spectating = plan.spectate
	result.driving = plan.spectate and not viewing()
	# Bảng chỉ ẩn khi đã vào cây.
	if is_node_ready():
		result.screens = ui.actions().screens()
		result.panels = ui.actions().surface().panels.keys()
	if opened:
		var hero := game.simulation().snapshot()
		result.online = hero.online
		result.map_id = hero.map_id
		result.hero = hero.hero
		result.facing = hero.facing
		result.action = hero.action
		result.armed = hero.armed
		result.striking = hero.striking
		result.intent = hero.intent
		result.owner = hero.owner
	return result

func _notification(what:int):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and opened:
		game.controls().release_all()

# Mở bằng kênh xem bot mà không giữ quyền điều khiển: mọi lần chạm vào cảnh đều bỏ.
func viewing() -> bool:
	return plan.spectate and frame.watch.grip!=Data.Watch.Grip.MINE

# Ngón tay. ui là con nên thấy sự kiện trước. Nhấc tay phải tới game kể cả khi một nút giữ sự kiện, để nhả cần điều khiển
# và nút kỹ năng. Nhấn thì chờ: nút của ui nhận rồi thì game chỉ ghi nhớ ngón đó.
func _input(event:InputEvent):
	release_press()
	if not opened or viewing() or not event is InputEventScreenTouch:
		return
	if event.pressed:
		pressed = event
	elif touch(event):
		get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent):
	if not opened or viewing() or event is InputEventScreenTouch and not event.pressed:
		return
	if event is InputEventScreenTouch:
		pressed = null
		touch(event)
	elif ui.actions().surface().click_ready:
		touch(event)

func release_press():
	if pressed:
		var event := pressed
		pressed = null
		send_touch(event,Game.Touch.Where.CONTROL,-1)

# true: game giữ sự kiện này.
func touch(event:InputEvent) -> bool:
	if not event is InputEventScreenTouch:
		return send_touch(event,Game.Touch.Where.WORLD,-1)
	var hit := ui.actions().hit(event.position)
	var where:int = hit.where
	# Bảng, hộp thoại hoặc màn che đang chặn cảnh. Nhấc tay trên đúng nút kỹ năng thì chiêu vẫn ra.
	if not ui.actions().surface().click_ready and (event.pressed or where==Game.Touch.Where.WORLD):
		where = Game.Touch.Where.CONTROL
	return send_touch(event,where,hit.slot)

func send_touch(event:InputEvent,where:int,slot:int) -> bool:
	var next := Game.Touch.new()
	next.event = event
	next.where = where as Game.Touch.Where
	next.slot = slot
	return game.controls().touch(next)
