extends Node
var driver = preload("res://infra/network/driver/session.gd").new()
var bag_requests := preload("res://infra/network/driver/core_bag_request.gd").new()
var phase := "guest"
var login_revision := 0

func _ready():
	# QA bridge builds check the shared result table once at startup.
	preload("res://infra/network/driver/result_codes.gd").verify()
	add_child(driver)

func leave_roles() -> String:
	var keep:bool = not driver.verified_account.is_empty() and not driver.directory.groups.is_empty()
	driver.drop(keep)
	driver.failure = ""
	return "servers" if keep else "guest"

func role_failure() -> String:
	# A malformed village list leaves the creation form open. No village
	# is selected, and acknowledging the error does not leave the server.
	if driver.gate.village_error:
		driver.failure = driver.gate.village_error
		driver.gate.village_error = ""
		driver.failure_title = "Lỗi"
		return "creation"
	if driver.gate.waiting:
		return "entering"
	if driver.gate.message:
		return "role_error"
	return leave_roles()

func take_switch() -> bool:
	if phase!="playing" or not driver.route.pending:
		return false
	if driver.active:
		driver.interrupted()
	phase = "disconnected"
	return true

func snapshot() -> Dictionary:
	if (phase in ["roster","creation"] or (phase=="entering" and driver.gate.waiting)) and not driver.check_role_connection():
		phase = leave_roles()
	if phase=="playing" and driver.active:
		driver.advance_monsters(Engine.get_process_frames())
		driver.advance_people(Engine.get_process_frames())
		driver.population.advance_objects(Engine.get_process_frames())
		driver.population.packs.advance(Engine.get_process_frames(),Time.get_ticks_msec(),driver.pulse.delta)
	var transfer:bool = phase=="playing" and driver.transfer
	if transfer:
		driver.transfer = false
		phase = "loading_region"
	elif phase=="playing" and not driver.active:
		phase = "disconnected" if driver.resume_state.has("role") else "lost"
		print("SESSION_LOST")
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
	var profiles:Array = driver.profiles
	driver.profiles = []
	var production:Array = driver.production
	driver.production = []
	var forge_results:Array = driver.forge_results
	driver.forge_results = []
	var windows:Array = driver.windows
	driver.windows = []
	return {"money":driver.character.get(7,0),"locked":driver.character.get(41,0),"windows":windows,"forge_results":forge_results,"standing":driver.character.get(59),"wealth":driver.character.get(60,0),"prestige":driver.character.get(47,0),"honor":driver.character.get(46,0),"honors":driver.character.get(63),"chosen":driver.character.get(64,-1),"energy":[driver.character.get(23,0),driver.character.get(22,0)],"trades":driver.character.get(56),"production":production,"profiles":profiles,"pk_value":driver.character.get(11,0),"warehouse":driver.warehouse.snapshot(driver.character),"has_stall":not driver.stalls.mine.is_empty(),"nearby":driver.peers,"members":driver.team.members,"group_size":driver.team.members.size(),"group_id":driver.team.id,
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
		"friends":driver.friends.snapshot() if phase=="playing" else {},"riding":driver.character.get(54,false),"drops":driver.population.drops,"zones":driver.population.zones,"display":driver.character.get(53,""),"auto_config":driver.preferences.data,"auto_role_load":driver.preferences.role_load,"responses":driver.timing.samples,"ping":driver.timing.label(Time.get_ticks_msec()),"bonus_updates":bonus_updates,"icon_states":driver.icon_states,"npc_states":driver.character.get(29,[]),"people":people,"team":driver.team.snapshot() if phase=="playing" else {},"boards":boards,"chat":chat,"prompt":prompt,"tip":tip,"revival":revival,"challenge":challenge,"specials":specials,"owners":owners,"servers":driver.directory.groups if phase=="servers" else [],"recent":driver.directory.last,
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

func perform(op:String,data:Dictionary):
	const Modify = preload("res://infra/network/driver/bag_modify.gd")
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
			phase = "entering" if driver.route.pending else "reconnecting"
			if await driver.resume_role():
				phase = "loading_region"
			else:
				phase = "guest" if driver.resume_state.is_empty() else "disconnected"
		"people":
			if phase=="playing" and not driver.people_request(data):
				driver.interrupted()
				phase = "disconnected"
		"abandon":
			if phase=="playing" and not driver.send_text(156,"%d:%d:%d"%[driver.role_id,data.db,data.id]):
				driver.interrupted()
				phase = "disconnected"
		"title":
			if phase=="playing" and not driver.send_text(50130,str(data.id)):
				driver.interrupted()
				phase = "disconnected"
		"submission":
			if phase=="playing" and not driver.submit(data):
				driver.interrupted()
				phase = "disconnected"
		"forge":
			if phase=="playing" and not driver.forge(data):
				driver.interrupted()
				phase = "disconnected"
		"sell":
			if phase=="playing":
				var sale:String = bag_requests.request(op,data,driver.character,driver.role_id)
				if sale:
					# The original client announces the sale before receiving the reply.
					driver.tips.append("[%s] Bán vật phẩm: %s thành công!"%[Time.get_datetime_string_from_system(false,true),data.label])
					if not driver.send_text(129,sale):
						driver.interrupted()
						phase = "disconnected"
		"sort_bag":
			if phase=="playing" and (driver.character.get(27) or data.get("automatic",false)) and not driver.send_text(237,str(driver.role_id)):
				driver.interrupted()
				phase = "disconnected"
		"swap_set":
			if phase=="playing" and not driver.send_text(50077,""):
				driver.interrupted()
				phase = "disconnected"
		"craft":
			if phase=="playing":
				if not driver.send_text(50058,str(data.id)):
					driver.interrupted()
					phase = "disconnected"
				elif data.has("profession"):
					driver.craft_feedback.sent(data.id,data.profession)
		"warehouse":
			if phase=="playing":
				var packet:Array = driver.warehouse.request(data,driver.character,driver.role_id,driver.role_name,driver.tips)
				if packet:
					var ok:bool = driver.write_frame(packet[1])==OK if packet[0]==159 else driver.send_text(packet[0],packet[1])
					if not ok:
						driver.interrupted()
						phase = "disconnected"
					elif packet[0]==159:
						driver.tips.append("Gửi tin nhắn quảng bá vật phẩm thành công!")
		"pk_mode":
			if phase=="playing" and data.mode in [0,1,2,3,4,6] and not driver.send_text(151,"%d:%d"%[driver.role_id,data.mode]):
				driver.interrupted()
				phase = "disconnected"
		"attributes":
			if phase=="playing" and not driver.allocate(data.points):
				driver.interrupted()
				phase = "disconnected"
		"profile","portrait":
			if phase=="playing":
				var query:bool = op=="profile"
				if not driver.send_text(50001 if query else 50055,driver.profile_request() if query else str(data.id)):
					driver.interrupted()
					phase = "disconnected"
		"fight":
			if phase=="playing" and data.get("confirmed") and not driver.send_text(50052,str(data.role)):
				driver.interrupted()
				phase = "disconnected"
		"trade":
			if phase=="playing":
				var packet:Array
				if data.get("action",0)==1:
					packet = driver.trade.invite(data.role,driver.role_id,driver.peers,driver.tips)
				else:
					packet = driver.trade.request(data,driver.role_id,driver.character.get(7,0))
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					phase = "disconnected"
		"duel":
			if phase=="playing":
				var packet:Array = driver.duel.request(data,driver.peers,driver.tips)
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					phase = "disconnected"
		"shells","rounds","draw","prayer","standings":
			if phase=="playing":
				var packet:Array = driver.special_events.request(op,data)
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					phase = "disconnected"
		"toggle_aura":
			if phase=="playing":
				var request:Array = driver.hotkeys.toggle(driver.character)
				if request and not driver.send_text(request[0],request[1]):
					driver.interrupted()
					phase = "disconnected"
		"distribute":
			if phase=="playing" and not driver.distribute(data):
				driver.interrupted()
				phase = "disconnected"
		"hotkey":
			if phase=="playing":
				driver.hotkeys.change(data,driver.character,Time.get_ticks_msec())
		"stall":
			if phase=="playing":
				var order:Array = driver.stalls.request(data,driver.role_id,driver.character.get(54,false),driver.tips,driver.peers)
				if order and not driver.send_text(order[0],order[1]):
					driver.interrupted()
					phase = "disconnected"
		"shop":
			if phase=="playing" and data.action=="top_up":
				driver.tips.append("Chưa cấu hình cổng nạp trên bản thử nghiệm.")
				return
			var packet:Array = driver.shop.request(data,driver.role_id,driver.character.get(27))
			if phase=="playing" and packet and not driver.send_text(packet[0],packet[1]):
				driver.interrupted()
				phase = "disconnected"
		"welfare":
			if phase=="playing":
				var packet:Array = driver.welfare.request(data,driver.role_id)
				if packet and not driver.send_text(packet[0],packet[1]):
					driver.interrupted()
					phase = "disconnected"
		"guild":
			if phase=="playing":
				if not driver.send_guild(data):
					driver.interrupted()
					phase = "disconnected"
		"family":
			if phase=="playing":
				if not driver.send_family(data):
					driver.interrupted()
					phase = "disconnected"
		"mail":
			var packet:Array = driver.mail.request(data,driver.role_id)
			if phase=="playing" and packet and not driver.send_text(packet[0],packet[1]):
				driver.interrupted()
				phase = "disconnected"
		"friends":
			var packet:Array = driver.friends.request(data,driver.role_id)
			if phase=="playing" and packet and not driver.send_text(packet[0],packet[1]):
				driver.interrupted()
				phase = "disconnected"
		"team":
			if phase=="playing" and not driver.send_team(data.action,data.other,data.get("invitation",0)):
				driver.interrupted()
				phase = "disconnected"
		"chat":
			if phase=="playing" and not driver.send_chat(data):
				driver.interrupted()
				phase = "disconnected"
		"second_password":
			if phase=="playing" and not driver.send_text(50140,data.value):
				driver.interrupted()
				phase = "disconnected"
			data.erase("value")
		"message_reply":
			if phase=="playing" and not driver.message_reply(data):
				driver.interrupted()
				phase = "disconnected"
		"revive":
			if phase=="playing" and not driver.request_revival(data.method):
				driver.interrupted()
				phase = "disconnected"
		"challenge":
			if phase=="playing":
				var ascii := ""
				for ch in str(data.answer):
					ascii += ch if ch.unicode_at(0)<128 else "?"
				if not driver.send_text(50153,ascii):
					driver.interrupted()
					phase = "disconnected"
		"specials":
			if phase=="playing" and not driver.send_text(50150,""):
				driver.interrupted()
				phase = "disconnected"
		"territories":
			if phase=="playing" and not driver.send_text(50123,""):
				driver.interrupted()
				phase = "disconnected"
		"sit":
			if phase=="playing" and not driver.sit(data):
				driver.interrupted()
				phase = "disconnected"
		"cast":
			if phase=="playing" and not driver.cast(data):
				driver.interrupted()
				phase = "disconnected"
		"answer":
			if phase=="playing" and not driver.reply_dialog(data):
				driver.interrupted()
				phase = "disconnected"
		"talk":
			if phase=="playing" and not driver.send_text(50004,str(data.npc)):
				driver.interrupted()
				phase = "disconnected"
		"take":
			if phase=="playing" and not driver.send_text(150,"%d:%d:%d"%[driver.role_id,data.take,data.goods]):
				driver.interrupted()
				phase = "disconnected"
		"collect":
			if phase=="playing" and not driver.send_text(50041,str(data.collect)):
				driver.interrupted()
				phase = "disconnected"
		"travel":
			if phase=="playing" and not driver.transfer_to(data):
				driver.interrupted()
				phase = "disconnected"
		"portal":
			if phase=="playing" and not driver.portal(data):
				driver.interrupted()
				phase = "disconnected"
		"mount":
			if phase=="playing" and not driver.send_text(50046,""):
				driver.interrupted()
				phase = "disconnected"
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
						phase = "disconnected"
						break
		"save_settings":
			if phase=="playing":
				driver.character[53] = data.text
				if not driver.send_text(50014,data.text):
					driver.interrupted()
					phase = "disconnected"
		"use_items":
			if phase=="playing" and not driver.use_items(data.ids):
				driver.interrupted()
				phase = "disconnected"
		"location":
			if phase=="playing" and not driver.report_position(data.point):
				driver.interrupted()
				phase = "disconnected"
		"motion":
			if phase=="playing" and not driver.move(data):
				driver.interrupted()
				phase = "disconnected"
		"back_login":
			if phase=="servers":
				driver.drop()
				driver.failure = ""
				phase = "guest"
		"server":
			if phase!="servers":
				return
			driver.failure_title = ""
			var selected:Dictionary = driver.directory.select(data.id,driver.settings.forwards)
			if not selected.has("port"):
				print("SERVER_UNAVAILABLE")
				driver.failure = selected.get("error","")
				return
			phase = "authenticating"
			driver.failure = ""
			driver.settings.game_port = selected.port
			driver.server_id = data.id
			driver.history.select(data.id)
			var identity:Dictionary = driver.verified_account
			var revision := login_revision
			var accepted:bool = await driver.open_server(identity)
			if revision!=login_revision:
				return
			if accepted:
				phase = "creation" if driver.roster.is_empty() else "roster"
			elif driver.gate.next_check>=0:
				phase = role_failure()
			else:
				var retry:bool = not driver.verified_account.is_empty() and not driver.directory.groups.is_empty()
				driver.drop(retry)
				phase = "servers" if retry else "guest"
		"login":
			phase = "authenticating"
			var revision := login_revision
			var accepted:bool = await driver.login(data.user,data.password)
			if revision!=login_revision:
				return
			if accepted:
				if not driver.verified_account.is_empty():
					phase = "servers"
					print("SERVER_LIST_READY")
					return
				phase = "creation" if driver.roster.is_empty() else "roster"
			elif driver.gate.next_check>=0:
				phase = role_failure()
			else:
				phase = "servers" if driver.directory.failure else "guest"
		"role_back","role_exit":
			var waiting_roles:bool = phase=="authenticating" and driver.login_wait=="role_list_sent"
			if waiting_roles:
				login_revision += 1
			if op=="role_back" and (waiting_roles or phase in ["roster","creation","role_error"]):
				phase = leave_roles()
			elif waiting_roles or phase=="roster":
				driver.drop()
				driver.failure = ""
				phase = "guest"
		"new_role":
			if phase!="roster":
				return
			phase = "loading_villages"
			phase = "creation" if await driver.load_villages() else role_failure()
		"select","create":
			if (op=="select" and phase!="roster") or (op=="create" and phase!="creation"):
				return
			phase = "creating" if op=="create" else "entering"
			if op=="select":
				if not driver.choose(data.get("index",-1)):
					phase = "roster"
					return
				driver.note_server()
			elif not await driver.create_role(data):
				phase = role_failure()
				return
			phase = "entering"
			if await driver.enter():
				driver.verified_account = {}
				driver.gate = driver.RoleGate.new()
				phase = "loading_region"
			else:
				phase = role_failure()
		"leave":
			driver.drop()
			phase = "lost"

func pending_map() -> int:
	return driver.map_id if phase=="loading_region" else 0

func finish_region(loaded:bool,missing_pack:=false,map_error:="",map_title:=""):
	if phase!="loading_region":
		return
	if not loaded or not await driver.begin_play():
		driver.drop()
		driver.failure_title = map_title if not loaded else ""
		driver.failure = "Thiếu gói bản đồ. Vui lòng liên hệ hỗ trợ." if missing_pack else (map_error if not map_error.is_empty() else "Không thể tải bản đồ.")
		phase = "resource_error" if missing_pack or not map_error.is_empty() else "lost"
		return
	phase = "playing"
	print("ENTER_OK map=",driver.map_id," spawn=",driver.spawn)

func account_request(action:String,data:Dictionary) -> Dictionary:
	if phase not in ["guest","lost"]:
		return {}
	return await driver.account_request(action,data)

func bind_dialog_items(records:Dictionary):
	driver.lua_dialog.catalog = records
	driver.population.packs.catalog = records

func bind_titles(records:Dictionary):
	driver.honors.catalog = records
