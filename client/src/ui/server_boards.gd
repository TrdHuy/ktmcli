# Bảng chỉ hiện dữ liệu server: gia tộc, bạn bè, phúc lợi, xếp hạng, chat, hồi sinh, câu hỏi. Đọc thẳng Frame.
extends RefCounted

# Mã tin của driver. Tin ngoài các mã này đi thẳng vào bảng nhận nó.
const PORTRAIT := 50055
const RANKING := 50076
const CARDS := [111,50099]
const EVENT_STATE := 50063
# Vòng quay, chúc phúc, vỏ sò, bầu cua: game đọc rồi gửi lại bằng PanelView.
const GAMES := [50072,50095,50154,50135]

var state
var view
var profile
# Ảnh chân dung của người khác, chờ game gửi thẻ thông tin của người đó trong cùng khung.
var pictures := []

func _init(shared,profile_panel):
	state = shared
	view = shared.view
	profile = profile_panel

# Câu hỏi và tin gấp, chỉ khi đang chơi.
func ask():
	var events = state.frame.events
	if events.prompt:
		view.present_prompt(events.prompt)
	if events.tip:
		view.notice(events.tip)
	if events.revival:
		view.revival.update_prompt(events.revival)
	if events.challenge!=null:
		view.challenge.present(events.challenge)

# Trả lời cho một câu truy vấn; tới lúc chuyển màn vẫn phải nhận.
func answer():
	var events = state.frame.events
	if events.specials!=null:
		view.local_map.replace_specials(events.specials)
	if events.welfare_reply:
		view.query_progress.finish(events.welfare_reply)
	for code in events.territory_replies:
		view.query_progress.finish(code)
	if events.owners!=null:
		view.local_map.world_map.populate(events.owners)

# Tin một lần được nhận ở mọi phase: chat và thư có thể tới khi đang đổi map.
func update():
	var frame = state.frame
	if state.playing():
		view.top_functions.apply(frame.replies.icon_states)
		view.people.affiliation = frame.hero.affiliation
		view.people.factions = state.factions()
	else:
		leave()
	if frame.events.portal_error:
		view.notice(frame.events.portal_error)
	if frame.events.bag_events and view.bag.visible:
		view.bag.before_update(frame.events.bag_events)
	if view.trade.visible and not frame.replies.trade:
		view.trade.available = frame.hero.money
	replies(frame.replies)
	for row in frame.events.people:
		person(row[0],row[1],row[2] if row.size()>2 else 0)
	for row in frame.events.boards:
		if not row[0] in GAMES:
			board(row[0],row[1])
	for line in frame.events.chat:
		if line[4]==1 and line[3] is String:
			view.notifications.broadcast(line[3])
		view.chat.append(line)
	if state.playing():
		profile.update()

# Rời game: danh sách bạn và đội là của phiên cũ.
func leave():
	view.people.contacts = []
	view.people.team_id = -1
	view.people.leader = -1

func replies(data):
	if data.welfare:
		var rolling:bool = view.welfare.rolling
		view.welfare.receive(data.welfare,state.items,state.icons,view.hud.textures)
		if state.frame.link.trace_visual and rolling and not view.welfare.rolling:
			print("VISUAL welfare ready ",data.welfare.kind)
	if data.family:
		view.family.receive(data.family,state.factions(),view.hud.textures.get("family"))
	if data.friends:
		view.people.contacts = data.friends.contacts
		view.friends.receive(data.friends,state.factions(),state.portraits(),view.hud.textures)

func person(code:int,data,picture:int):
	if code==PORTRAIT:
		portrait(data,picture)
	elif not code in CARDS:
		view.people.names = state.tables.get("maps",{})
		view.people.receive(code,data,state.portraits(),view.hud.textures)
		if code==RANKING and not view.people.loading.visible:
			view.query_progress.finish(RANKING)

func portrait(role:int,picture:int):
	var textures:Dictionary = view.hud.textures
	var info:Dictionary = state.portraits().get(str(picture),{})
	view.team.mini.portrait(role,picture,state.portraits(),textures)
	view.friends.portrait(role,picture)
	view.nearby.portrait(role,info,textures)
	view.people.avatar(role,info,textures)
	pictures.append([role,picture])

# Sau khi các bảng của khung này đã tới.
func settle():
	for row in pictures:
		view.inspection.portrait(row[0],row[1],state.visuals,view.hud.textures)
	pictures.clear()

func board(code:int,data):
	view.board.chart.factions = state.factions()
	if code==EVENT_STATE:
		view.nearby.panel.hide()
	var text:String = view.board.accept(code,data)
	if text:
		view.notice(text)
