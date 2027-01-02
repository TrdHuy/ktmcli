extends Node
var driver = preload("driver.gd").new()
var bag_requests := preload("core_bag_request.gd").new()
# Internal steps write state. An outside write to phase (a test or host
# restore) is passed to the core as an override.
var state := "guest"
# Chế độ khán giả: chỉ đặt bởi thao tác "watch".
var spectating := false
var phase:String:
	get:
		return state
	set(value):
		state = value
		life.set_phase(value)
var login_revision := 0
var life := KtmLifecycle.new()

func _ready():
	# QA bridge builds check the shared result table once at startup.
	preload("result_codes.gd").verify()
	add_child(driver)

# The core tracks the phase from the same outcomes. Read it after every step.
func settle(part:String):
	state = life.phase()

func keeps_servers() -> bool:
	return not driver.verified_account.is_empty() and not driver.directory.groups.is_empty()

# Read the role gate before role_failure() clears it.
func report_flags(directory=null):
	life.flags(keeps_servers() if directory==null else directory,driver.gate.waiting,
		true if driver.gate.message else false,true if driver.gate.village_error else false,
		driver.login_wait=="role_list_sent")

func interrupt_play():
	if spectating:
		return
	life.interrupted()
	state = "disconnected"
	settle("send")

func resources_failed():
	life.resources_failed()
	state = "resource_error"
	settle("resources")

# Unity về màn trước mà không báo gì ở cả hai trường hợp, người chơi tưởng game lỗi.
const IDLE := "Bạn ở màn nhân vật quá lâu nên máy chủ đã ngắt kết nối. Hãy vào lại để tiếp tục."
const LOST := "Mất kết nối tới máy chủ. Hãy vào lại để tiếp tục."

func leave_roles(reason:="") -> String:
	var keep := keeps_servers()
	driver.drop(keep)
	driver.failure = reason
	if reason:
		driver.failure_title = "Thông báo"
	return "servers" if keep else "guest"

func role_failure() -> String:
	# A malformed village list or a refused name leaves the creation form open.
	# Acknowledging the error does not leave the server.
	if driver.gate.village_error:
		driver.failure = driver.gate.village_error
		driver.failure_title = driver.gate.village_title
		driver.gate.keep("")
		return "creation"
	if driver.gate.waiting:
		return "entering"
	if driver.gate.message:
		return "role_error"
	return leave_roles(cut_off())

func cut_off() -> String:
	return IDLE if driver.gate.overstayed(Time.get_ticks_msec()) else LOST

func take_switch() -> bool:
	var pending:bool = driver.route.pending
	life.take_switch(pending)
	if phase!="playing" or not pending:
		settle("switch")
		return false
	if driver.active:
		driver.interrupted()
	state = "disconnected"
	settle("switch")
	return true

func snapshot() -> Dictionary:
	# A spectator receives the bot's 104 instead of answering one itself.
	# Its first map loads like the region after a transfer.
	if grants!=driver.grants:
		grants = driver.grants
		forget_windows()
	var spectator_entered := false
	if spectating and phase=="entering" and driver.role_id>0 and driver.map_id>0 and not driver.catching_up:
		spectator_entered = life.entered(true,driver.map_id,int(driver.spawn.x),int(driver.spawn.y))
		settle("watch")
	var checked:bool = phase in ["roster","creation"] or (phase=="entering" and driver.gate.waiting)
	var connected:bool = driver.check_role_connection() if checked else true
	report_flags()
	life.snapshot(connected,driver.active,driver.transfer,driver.resume_state.has("role"))
	if not connected:
		state = leave_roles(cut_off())
	if phase=="playing" and driver.active:
		driver.advance_monsters(Engine.get_process_frames())
		driver.advance_people(Engine.get_process_frames())
		driver.population.advance_objects(Engine.get_process_frames())
		driver.population.packs.advance(Engine.get_process_frames(),Time.get_ticks_msec(),driver.pulse.delta)
	var transfer:bool = phase=="playing" and driver.transfer
	if transfer:
		driver.transfer = false
		state = "loading_region"
	elif phase=="playing" and not driver.active:
		state = "disconnected" if driver.resume_state.has("role") else "lost"
		print("SESSION_LOST")
	transfer = transfer or spectator_entered
	settle("snapshot")
	var progress:Dictionary = driver.progress_event
	driver.progress_event = {}
	var rejection:Dictionary = driver.rejection
	driver.rejection = {}
	var error:String = driver.portal_error
	driver.portal_error = ""
	var welfare_reply:int = driver.welfare.replied
	driver.welfare.replied = 0
	var territory_replies:Array = driver.territory_replies
	driver.territory_replies = []
	var owners = driver.owners
	driver.owners = null
	var specials = driver.specials
	driver.specials = null
	var challenge = driver.challenge
	driver.challenge = null
	var bonus_updates:Array = []
	var item_hints:Array = []
	if phase=="playing":
		item_hints = driver.item_hints
		driver.item_hints = []
		bonus_updates = driver.bonus_updates
		driver.bonus_updates = []
	var people:Array = driver.people
	driver.people = []
	var boards:Array = driver.boards
	driver.boards = []
	var chat:Array = driver.chat
	driver.chat = []
	var prompt:Dictionary = driver.prompts.pop_front() if phase=="playing" and not driver.prompts.is_empty() else {}
	var tip:String = driver.tips.pop_front() if phase=="playing" and not driver.tips.is_empty() else ""
	var revival:Dictionary = driver.revival
	driver.revival = {}
	if quiet_profile_due():
		driver.send_text(50001,driver.profile_request())
	var profiles:Array = driver.profiles
	driver.profiles = []
	var production:Array = driver.production
	driver.production = []
	var forge_results:Array = driver.forge_results
	driver.forge_results = []
	var windows:Array = driver.windows
	driver.windows = []
	var data := {"money":driver.character.get(7,0),"locked":driver.character.get(41,0),"windows":windows,"forge_results":forge_results,"standing":driver.character.get(59),"wealth":driver.character.get(60,0),"prestige":driver.character.get(47,0),"honor":driver.character.get(46,0),"honors":driver.character.get(63),"chosen":driver.character.get(64,-1),"energy":[driver.character.get(23,0),driver.character.get(22,0)],"trades":driver.character.get(56),"production":production,"profiles":profiles,"pk_value":driver.character.get(11,0),"warehouse":driver.warehouse.snapshot(driver.character),"has_stall":not driver.stalls.mine.is_empty(),"nearby":driver.peers,"members":driver.team.members,"group_size":driver.team.members.size(),"group_id":driver.team.id,
		"gm_auth":driver.character.get(43,0),"editor_ready":driver.can_submit_editor(),
		"aura_key":driver.character.get(31,""),
		"trade":driver.trade.snapshot(driver.role_id,driver.peers) if phase=="playing" else {},
		"own_stall":driver.stalls.title,
		"stall":driver.stalls.snapshot() if phase=="playing" else {},
		"tokens":driver.shop.take_catalog() if phase=="playing" else {},
		"shop":driver.shop.snapshot() if phase=="playing" else {},
		"funds":[driver.character.get(41,0),driver.character.get(7,0),driver.character.get(32,0),driver.character.get(40,0)],
		"duel_result":driver.duel.take_result() if phase=="playing" else {},
		"duel_id":driver.duel.opponent,"hostile":driver.duel.hostile,"attackers":driver.duel.take_attackers(),
		"relation":{6:driver.character.get(6,0),8:driver.character.get(8,0),10:driver.character.get(10,0),
			11:driver.character.get(11,0),37:driver.character.get(37,0),51:driver.character.get(51,-1)},
		"trace_visual":driver.settings.get("trace_visual",false)==true,
		"flights":driver.take_flights() if phase=="playing" else [],
		"scene_marks":driver.marks.take() if phase=="playing" else [],
		"bursts":driver.take_bursts() if phase=="playing" else [],"local_id":driver.role_id,
		"affiliation":[driver.character.get(6,0),driver.character.get(38,0),driver.character.get(8,0),driver.character.get(39,0)],
		"territory_replies":territory_replies,"welfare_reply":welfare_reply,
		"welfare":driver.welfare.snapshot(Time.get_ticks_msec(),get_process_delta_time()) if phase=="playing" else {},
		"guild":driver.guild.snapshot().merged({"rank":driver.character.get(38,0),"family_rank":driver.character.get(39,0),"silver":driver.character.get(7,0)}) if phase=="playing" and driver.guild.pending else {},
		"family":driver.family.snapshot().merged({"member":driver.character.get(8,0)>0,"rank":driver.character.get(39,0),"role":driver.role_id}) if phase=="playing" and driver.family.pending else {},
		"mail":driver.mail.snapshot() if phase=="playing" else {},
		"drop_slots":driver.population.packs.slots,
		"friends":driver.friends.snapshot() if phase=="playing" else {},"riding":driver.character.get(54,false),"drops":driver.population.drops,"zones":driver.population.zones,"display":driver.character.get(53,""),"auto_config":driver.preferences.data,"auto_role_load":driver.preferences.role_load,"responses":driver.timing.samples,"ping":driver.timing.label(Time.get_ticks_msec()),"bonus_updates":bonus_updates,"icon_states":driver.icon_states,"npc_states":driver.character.get(29,[]),"people":people,"team":driver.team.snapshot() if phase=="playing" else {},"boards":boards,"chat":chat,"prompt":prompt,"tip":tip,"revival":revival,"challenge":challenge,"specials":specials,"owners":owners,"dojo":driver.dojo,"servers":driver.directory.groups if phase=="servers" else [],"recent":driver.directory.last,
		"progress":progress,"gather_points":driver.population.points,"rejection":rejection,"hits":driver.take_hits() if phase=="playing" else [],"camp":driver.character.get(51,0),"bot_headers":driver.bots,
		"role_extra":{57:driver.character.get(57),58:driver.character.get(58),34:driver.character.get(34,-1),
			35:driver.character.get(35,-1),62:driver.character.get(62,0)},"residents":driver.population.residents,"monsters":driver.population.stage.live,
		"pending_monsters":driver.population.stage.pending,"npc_revision":driver.population.npc_revision,
		"casts":driver.take_casts() if phase=="playing" else [],"shortcuts":driver.character.get(30,""),"learned":driver.character.get(28),
		"attack_speed":driver.character.get(48,0),"cast_speed":driver.character.get(55,0),
		"points":driver.character.get(49,0),"faction":driver.character.get(4,0),"route":driver.character.get(45,0),
		"levels":driver.take_levels() if phase=="playing" else [],
		"skill_events":driver.take_skill_events() if phase=="playing" else [],
		"auras":driver.take_auras() if phase=="playing" else [],
		"effect_events":driver.take_status() if phase=="playing" else [],"effects":driver.character.get(36),
		"item_hints":item_hints,
		"now":driver.local_ms()+driver.pulse.delta if phase=="playing" else 0,"bag_events":driver.take_bag() if phase=="playing" else [],"goods":driver.character.get(27),"capacity":driver.character.get(25,0),
		"dialog":driver.take_dialog() if phase=="playing" else {},"tasks":driver.take_tasks() if phase=="playing" else [],"steering":driver.take_motion() if phase=="playing" else [],"transfer":transfer,"portal_error":error,"speed":driver.character.get(50,0),"direction":driver.character.get(15,0),"population":driver.drain_population() if phase=="playing" else {},
		"villages":driver.villages.duplicate() if phase=="creation" else [],
		"role_error":driver.gate.message,"role_title":driver.gate.title,
		"failure":driver.failure,"failure_title":driver.failure_title,"enabled":true,"choices":driver.choices() if phase=="roster" else [],"vitals":driver.vitals(),"rewards":driver.drain_notices(),"phase":phase,"role":driver.role_id,"spawn":driver.spawn,"name":driver.role_name}
	if spectating:
		if driver.viewing():
			spectator_view(data)
		else:
			hand_over(data)
			# Worker giữ nhịp 23 nên client không đo được ping.
			data.ping = -1
		data.spectator = watch_state()
	return data

var grants := 0
# Bảng hồi sinh server đang mở cho bot.
var bot_revival := {}

# Vừa được giao: nhân vật đang chết thì hiện bảng hồi sinh mà server đã mở cho bot.
func hand_over(data:Dictionary):
	if bot_revival and not data.revival and driver.character.get(16,0)<=0:
		data.revival = bot_revival
	bot_revival = {}

# Bảng của lượt trước không được hiện lại ở lượt sau.
func forget_windows():
	driver.shop.clear()
	driver.trade.clear()
	driver.stalls.clear()
	driver.guild.pending = {}
	driver.family.pending = {}
	driver.prompts.clear()

func watch_state() -> Dictionary:
	var now := Time.get_ticks_msec()
	var control = driver.control
	var ended:bool = not driver.spectator_end.is_empty()
	return {"name":driver.role_name,"ended":driver.spectator_end,"detail":driver.spectator_detail,
		"attributes":spectator_attributes,"rejoining":driver.spectator_waiting(now),"loading":driver.spectator_loading(),
		"grip":control.Grip.NONE if ended else control.grip(),"note":"" if ended else control.current_note(now),
		"lost":control.lost_ms>=0 and not ended and driver.socket.state==driver.Link.State.CLOSED}

# Panels and prompts opened for the bot itself stay closed for a spectator.
const SPECTATOR_HIDDEN := ["windows","forge_results","production","people","tokens","shop","trade",
	"stall","guild","family","mail","friends","welfare","prompt","challenge","dialog","boards","duel_result",
	"territory_replies","owners","specials","bonus_updates","attackers"]

# Bảng chỉ số mới nhất server gửi cho bot (50001), để người xem mở bảng Nhân vật (#237).
var spectator_attributes := {}

func quiet_profile_due() -> bool:
	return phase=="playing" and not driver.spectating and driver.quiet_profile.due(driver.entered,int(driver.character.get(5,0)))

func spectator_view(data:Dictionary):
	# Chỉ số của bot chỉ cập nhật bảng đang mở, không tự mở bảng. Bỏ phản hồi cộng điểm của bot.
	var rows := []
	for row in data.profiles:
		if row.get(1) is Dictionary:
			spectator_attributes = row[1]
			rows.append({1:row[1],2:false})
	data.profiles = rows
	if data.revival:
		bot_revival = {} if data.revival.has("close") else data.revival
	for key in SPECTATOR_HIDDEN:
		match typeof(data[key]):
			TYPE_ARRAY:
				data[key] = []
			TYPE_DICTIONARY:
				data[key] = {}
			_:
				data[key] = null
	if not data.revival.has("close"):
		data.revival = {}
	data.welfare_reply = 0
	data.editor_ready = false
	# No heartbeat goes out, so there is no ping to show.
	data.ping = -1

# Bước đăng nhập và rời game không thuộc về người điều khiển bot.
const ENTRY_OPS := ["login","server","back_login","role_back","role_exit","new_role","select","create","reconnect","leave","watch"]
const MOST_BOUGHT := 9999

func perform(op:String,data:Dictionary):
	if spectating:
		match op:
			"control_take":
				if driver.request_control(data.get("ticket"),data.get("watch_ticket")):
					phase = "entering"
				return
			"control_return":
				driver.return_control()
				return
		if driver.viewing() or op in ENTRY_OPS:
			return
		# Server cắt phiên của bot khi số lượng mua không hợp lệ.
		if op=="shop" and data.has("count") and (data.count<1 or data.count>MOST_BOUGHT):
			driver.tips.append("Số lượng mua phải từ 1 đến %d."%MOST_BOUGHT)
			return
	const Modify = preload("bag_modify.gd")
	if op in ["use_items","warehouse"] and data.has("item") and not Modify.current(data.item,driver.character):
		return
	match op:
		"submit_editor":
			if phase=="playing" and not driver.send_editor(data):
				driver.tips.append("Không thể gửi yêu cầu.")
		"bag_modify":
			if phase=="playing":
				var request:String = bag_requests.request(op,data,driver.character,driver.role_id)
				if request and not driver.send_text(131,request):
					driver.interrupted()
		"bonus_claim":
			if phase=="playing" and not driver.send_text(50071,"%d:2"%driver.role_id):
				driver.interrupted()
		"reconnect":
			if phase!="disconnected":
				return
			life.resume(driver.route.pending)
			state = "entering" if driver.route.pending else "reconnecting"
			settle("resume")
			var resumed:bool = await driver.resume_role()
			life.resumed(resumed,not driver.resume_state.is_empty(),driver.fatal)
			if resumed:
				state = "loading_region"
			elif driver.fatal:
				state = "resource_error"
			else:
				state = "guest" if driver.resume_state.is_empty() else "disconnected"
			settle("resumed")
		"people":
			if phase=="playing" and not driver.people_request(data):
				driver.interrupted()
				interrupt_play()
		"abandon":
			if phase=="playing" and not driver.send_text(156,"%d:%d:%d"%[driver.role_id,data.db,data.id]):
				driver.interrupted()
				interrupt_play()
		"title":
			if phase=="playing" and not driver.send_text(50130,str(data.id)):
				driver.interrupted()
				interrupt_play()
		"submission":
			if phase=="playing" and not driver.submit(data):
				driver.interrupted()
				interrupt_play()
		"forge":
			if phase=="playing" and not driver.forge(data):
				driver.interrupted()
				interrupt_play()
		"sell":
			if phase=="playing":
				var sale:String = bag_requests.request(op,data,driver.character,driver.role_id)
				if sale:
					# The original client announces the sale before receiving the reply.
					driver.tips.append("[%s] Bán vật phẩm: %s thành công!"%[Time.get_datetime_string_from_system(false,true),data.label])
					if not driver.send_text(129,sale):
						driver.interrupted()
						interrupt_play()
		"sort_bag":
			if phase=="playing" and (driver.character.get(27) or data.get("automatic",false)) and not driver.send_text(237,str(driver.role_id)):
				driver.interrupted()
				interrupt_play()
		"swap_set":
			if phase=="playing" and not driver.send_text(50077,""):
				driver.interrupted()
				interrupt_play()
		"craft":
			if phase=="playing":
				if not driver.send_text(50058,str(data.id)):
					driver.interrupted()
					interrupt_play()
				elif data.has("profession"):
					driver.craft_feedback.sent(data.id,data.profession)
		"warehouse":
			if phase=="playing":
				var packet:Array = driver.warehouse.request(data,driver.character,driver.role_id,driver.role_name,driver.tips)
				if packet:
					var ok:bool = driver.write_frame(driver.pack(159,packet[1]))==OK if packet[0]==159 else driver.send_text(packet[0],packet[1])
					if not ok:
						driver.interrupted()
						interrupt_play()
					elif packet[0]==159:
						driver.tips.append("Gửi tin nhắn quảng bá vật phẩm thành công!")
		"pk_mode":
			if phase=="playing" and data.mode in [0,1,2,3,4,6] and not driver.send_text(151,"%d:%d"%[driver.role_id,data.mode]):
				driver.interrupted()
				interrupt_play()
		"attributes":
			if phase=="playing" and not driver.allocate(data.points):
				driver.interrupted()
				interrupt_play()
		"profile","portrait":
			if phase=="playing":
				var query:bool = op=="profile"
				if not driver.send_text(50001 if query else 50055,driver.profile_request() if query else str(data.id)):
					driver.interrupted()
					interrupt_play()
		"fight":
			if phase=="playing" and data.get("confirmed") and not driver.send_text(50052,str(data.role)):
				driver.interrupted()
				interrupt_play()
		"trade":
			if phase=="playing":
				var packet:Array
				if data.get("action",0)==1:
					packet = driver.trade.invite(data.role,driver.role_id,driver.peers,driver.tips)
				else:
					packet = driver.trade.request(data,driver.role_id,driver.character.get(7,0))
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					interrupt_play()
		"duel":
			if phase=="playing":
				var packet:Array = driver.duel.request(data,driver.peers,driver.tips)
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					interrupt_play()
		"shells","rounds","draw","prayer","standings":
			if phase=="playing":
				var packet:Array = driver.special_events.request(op,data)
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					interrupt_play()
		"toggle_aura":
			if phase=="playing":
				var request:Array = driver.hotkeys.toggle(driver.character)
				if request and not driver.send_text(request[0],request[1]):
					driver.interrupted()
					interrupt_play()
		"distribute":
			if phase=="playing" and not driver.distribute(data):
				driver.interrupted()
				interrupt_play()
		"hotkey":
			if phase=="playing":
				driver.hotkeys.change(data,driver.character,Time.get_ticks_msec())
		"stall":
			if phase=="playing":
				var order:Array = driver.stalls.request(data,driver.role_id,driver.character.get(54,false),driver.tips,driver.peers)
				if order and not driver.send_text(order[0],order[1]):
					driver.interrupted()
					interrupt_play()
		"shop":
			if phase=="playing" and data.action=="top_up":
				driver.open_recharge()
				return
			var packet:Array = driver.shop.request(data,driver.role_id,driver.character.get(27))
			if phase=="playing" and packet and not driver.send_text(packet[0],packet[1]):
				driver.interrupted()
				interrupt_play()
		"welfare":
			if phase=="playing":
				var packet:Array = driver.welfare.request(data,driver.role_id)
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					interrupt_play()
		"guild":
			if phase=="playing":
				if not driver.send_guild(data):
					driver.interrupted()
					interrupt_play()
		"family":
			if phase=="playing":
				if not driver.send_family(data):
					driver.interrupted()
					interrupt_play()
		"mail":
			var packet:Array = driver.mail.request(data,driver.role_id)
			if phase=="playing" and packet and not driver.send_text(packet[0],packet[1]):
				driver.interrupted()
				interrupt_play()
		"friends":
			var packet:Array = driver.friends.request(data,driver.role_id)
			if phase=="playing" and packet and not driver.send_text(packet[0],packet[1]):
				driver.interrupted()
				interrupt_play()
		"team":
			if phase=="playing" and not driver.send_team(data.action,data.other,data.get("invitation",0)):
				driver.interrupted()
				interrupt_play()
		"chat":
			if phase=="playing" and not driver.send_chat(data):
				driver.interrupted()
				interrupt_play()
		"second_password":
			if phase=="playing" and not driver.send_text(50140,data.value):
				driver.interrupted()
				interrupt_play()
			data.erase("value")
		"message_reply":
			if phase=="playing" and not driver.message_reply(data):
				driver.interrupted()
				interrupt_play()
		"revive":
			if phase=="playing" and not driver.request_revival(data.method):
				driver.interrupted()
				interrupt_play()
		"challenge":
			if phase=="playing":
				var ascii := ""
				for ch in str(data.answer):
					ascii += ch if ch.unicode_at(0)<128 else "?"
				if not driver.send_text(50153,ascii):
					driver.interrupted()
					interrupt_play()
		"dojo":
			if phase=="playing" and not driver.send_text(driver.Dojo.COMMAND,"%d:%d:%d"%[driver.Dojo.ACTIONS[data.action],data.faction,data.route]):
				driver.interrupted()
				interrupt_play()
		"specials":
			if phase=="playing" and not driver.send_text(50150,""):
				driver.interrupted()
				interrupt_play()
		"territories":
			if phase=="playing" and not driver.send_text(50123,""):
				driver.interrupted()
				interrupt_play()
		"sit":
			if phase=="playing" and not driver.sit(data):
				driver.interrupted()
				interrupt_play()
		"cast":
			if phase=="playing" and not driver.cast(data):
				driver.interrupted()
				interrupt_play()
		"answer":
			if phase=="playing" and not driver.reply_dialog(data):
				driver.interrupted()
				interrupt_play()
		"talk":
			if phase=="playing" and not driver.send_text(50004,str(data.npc)):
				driver.interrupted()
				interrupt_play()
		"take":
			if phase=="playing" and not driver.send_text(150,"%d:%d:%d"%[driver.role_id,data.take,data.goods]):
				driver.interrupted()
				interrupt_play()
		"collect":
			if phase=="playing" and not driver.send_text(50041,str(data.collect)):
				driver.interrupted()
				interrupt_play()
		"travel":
			if phase=="playing" and not driver.transfer_to(data):
				driver.interrupted()
				interrupt_play()
		"portal":
			if phase=="playing" and not driver.portal(data):
				driver.interrupted()
				interrupt_play()
		"mount":
			if phase=="playing" and not driver.send_text(50046,""):
				driver.interrupted()
				interrupt_play()
		"save_auto":
			if phase=="playing":
				driver.preferences.data = data.values
				var encoded:String = driver.preferences.encode()
				driver.character[52] = encoded
				# The panel saves once, then ExecuteAutoSettings saves again.
				# A delayed quick-item save bypasses the panel.
				for attempt in (2 if data.get("from_panel",false) else 1):
					if not driver.send_text(50015,encoded):
						driver.interrupted()
						interrupt_play()
						break
		"save_settings":
			if phase=="playing":
				driver.character[53] = data.text
				if not driver.send_text(50014,data.text):
					driver.interrupted()
					interrupt_play()
		"use_items":
			if phase=="playing" and not driver.use_items(data.ids):
				driver.interrupted()
				interrupt_play()
		"location":
			if phase=="playing" and not driver.report_position(data.point):
				driver.interrupted()
				interrupt_play()
		"motion":
			if phase=="playing" and not driver.move(data):
				driver.interrupted()
				interrupt_play()
		"back_login":
			if phase=="servers":
				life.back_login()
				driver.drop()
				driver.failure = ""
				state = "guest"
				settle("back login")
		"server":
			if phase!="servers":
				return
			driver.failure_title = ""
			var selected:Dictionary = driver.directory.select(data.id,driver.settings.forwards,driver.settings.get("direct_servers")==true)
			if not selected.has("port"):
				print("SERVER_UNAVAILABLE")
				driver.failure = selected.get("error","")
				return
			var core_revision:int = life.start(true)
			state = "authenticating"
			settle("server")
			driver.failure = ""
			driver.settings.game_port = selected.port
			driver.settings.server_host = selected.host
			driver.server_id = data.id
			driver.history.select(data.id)
			var identity:Dictionary = driver.verified_account
			var revision := login_revision
			var accepted:bool = await driver.open_server(identity)
			if revision!=login_revision:
				return
			report_flags()
			life.authenticated(core_revision,accepted,driver.gate.next_check>=0,not driver.roster.is_empty(),false)
			if accepted:
				state = "creation" if driver.roster.is_empty() else "roster"
			elif driver.gate.next_check>=0:
				state = role_failure()
			else:
				var retry:bool = not driver.verified_account.is_empty() and not driver.directory.groups.is_empty()
				driver.drop(retry)
				state = "servers" if retry else "guest"
			settle("server reply")
		"login":
			var core_revision:int = life.start(false)
			state = "authenticating"
			settle("login")
			var revision := login_revision
			var accepted:bool = await driver.login(data.user,data.password)
			if revision!=login_revision:
				return
			report_flags(not driver.verified_account.is_empty() if accepted else null)
			life.authenticated(core_revision,accepted,driver.gate.next_check>=0,not driver.roster.is_empty(),
				true if driver.directory.failure else false)
			if accepted:
				if not driver.verified_account.is_empty():
					state = "servers"
					settle("login reply")
					print("SERVER_LIST_READY")
					return
				state = "creation" if driver.roster.is_empty() else "roster"
			elif driver.gate.next_check>=0:
				state = role_failure()
			else:
				state = "servers" if driver.directory.failure else "guest"
			settle("login reply")
		"role_back","role_exit":
			var waiting_roles:bool = phase=="authenticating" and driver.login_wait=="role_list_sent"
			report_flags()
			life.back(op=="role_exit")
			if waiting_roles:
				login_revision += 1
			if op=="role_back" and (waiting_roles or phase in ["roster","creation","role_error"]):
				state = leave_roles()
			elif waiting_roles or phase=="roster":
				driver.drop()
				driver.failure = ""
				state = "guest"
			settle(op)
		"new_role":
			if phase!="roster":
				return
			life.load_villages()
			state = "loading_villages"
			settle("villages")
			var loaded:bool = await driver.load_villages()
			report_flags()
			life.villages_loaded(loaded)
			state = "creation" if loaded else role_failure()
			settle("villages reply")
		"select","create":
			if (op=="select" and phase!="roster") or (op=="create" and phase!="creation"):
				return
			state = "creating" if op=="create" else "entering"
			if op=="select":
				var chosen:bool = driver.choose(data.get("index",-1))
				life.select(driver.role_id if chosen else 0)
				if not chosen:
					state = "roster"
					settle("select")
					return
				driver.note_server()
			else:
				life.create()
				settle("create")
				var created:bool = await driver.create_role(data)
				report_flags()
				life.created(created)
				if not created:
					state = role_failure()
					settle("created")
					return
			state = "entering"
			settle(op)
			var entered:bool = await driver.enter()
			report_flags()
			life.entered(entered,driver.map_id,int(driver.spawn.x),int(driver.spawn.y))
			if entered:
				driver.verified_account = {}
				driver.gate = driver.RoleGate.new()
				state = "loading_region"
			else:
				state = role_failure()
			settle("entered")
		"watch":
			if phase!="guest":
				return
			phase = "entering"
			spectating = true
			driver.spectate(data.get("route"),data.get("ticket"),data.get("control",false))
		"leave":
			life.leave()
			driver.drop()
			state = "lost"
			settle("leave")

func pending_map() -> int:
	return driver.map_id if phase=="loading_region" else 0

func finish_region(loaded:bool,missing_pack:=false,map_error:="",map_title:=""):
	if phase!="loading_region":
		return
	var played := false
	if loaded and spectating:
		played = driver.resume_spectating()
	elif loaded:
		played = await driver.begin_play()
	life.finish_region(loaded,played,missing_pack,not map_error.is_empty())
	if not played:
		driver.drop()
		driver.failure_title = map_title if not loaded else ""
		driver.failure = "Thiếu gói bản đồ. Vui lòng liên hệ hỗ trợ." if missing_pack else (map_error if not map_error.is_empty() else "Không thể tải bản đồ.")
		state = "resource_error" if missing_pack or not map_error.is_empty() else "lost"
		settle("region")
		return
	state = "playing"
	settle("region")
	print("ENTER_OK map=",driver.map_id," spawn=",driver.spawn)

func account_request(action:String,data:Dictionary) -> Dictionary:
	if spectating or phase not in ["guest","lost"]:
		return {}
	return await driver.account_request(action,data)

func bind_dialog_items(records:Dictionary):
	driver.lua_dialog.catalog = records
	driver.population.packs.catalog = records

func bind_titles(records:Dictionary):
	driver.honors.catalog = records
