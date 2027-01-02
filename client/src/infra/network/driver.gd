extends Node
const Account = preload("account.gd")
const Proto = preload("proto.gd")
const Posture = preload("posture.gd")
const Wire = preload("wire.gd")
const Diagnostics = preload("diagnostics.gd")
const Updates = preload("updates.gd")
var perf := preload("load_performance.gd").new()
var release := preload("client_release.gd").new()
var notices := []
var population = preload("core_population.gd").new()
var bots := {}
var peers := {}
const RoleQueue = preload("role_queue.gd")
var player_stage = RoleQueue.new()
var bot_stage = RoleQueue.new()
const Link = preload("link.gd")
var socket := Link.new()
var parser := Wire.new()
const Timing = preload("timing.gd")
var timing := Timing.new()
# Keep a local time origin for the lifetime of this driver. Monotonic ticks
# continue through reconnects and changes to the device clock or time zone.
var protocol_origin_ms := Timing.wall_time_ms()-Time.get_ticks_msec()
var stage := "SDK"
var map_id := 0
var task_events := []
var steering := []
const Conversion = preload("map_conversion.gd")
var conversion := Conversion.new()
var transfer := false
const ServerSwitch = preload("core_server_switch.gd")
var route := ServerSwitch.new()
var progress_event := {}
var rejection := {}
var portal_error := ""
var pulse = preload("pulse.gd").new()
var role_id := 0
const RoleGate = preload("role_gate.gd")
var gate := RoleGate.new()
var roster := []
const Creation = preload("creation.gd")
var identity := ""
var villages := []
var failure := ""
const SignIn = preload("sign_in.gd")
# The platform owner fills this before the first request.
var device := ""
var device_fields := SignIn.device_fields(OS.get_name(),OS.get_model_name())
var failure_title := ""
var sdk_unavailable := false
var role_name := ""
var character := {}

var settings := {}
const Envelope = preload("legacy_envelope.gd")
var local_envelope := {}

func can_submit_editor() -> bool:
	return active and not transfer and not route.pending and role_id>0 and character.get(43,0)==1 and not local_envelope.is_empty()

func send_editor(data:Dictionary) -> bool:
	if not can_submit_editor() or data.get("role")!=role_id or not data.get("text") is String:
		return false
	var text:String = data.text
	var bytes := PackedByteArray()
	if not text.is_empty():
		if text.length()>Wire.MAX_OUT_BODY:
			return false
		var prefix := Envelope.random_prefix(local_envelope)
		bytes = Envelope.encrypt(text.to_utf8_buffer(),prefix,local_envelope)
		if bytes.is_empty():
			return false
	var packet := pack(50000,bytes)
	return not packet.is_empty() and write_frame(packet)==OK

const PROTOCOL := 20140624
var server_id := 1:
	set(value):
		server_id = value if value!=0 else 1
var history = preload("server_history.gd").new()
var directory = preload("directory.gd").new()
var verified_account := {}
const Portal = preload("recharge_portal.gd")
var opener := OS.shell_open
# Session.cs keeps the SDK token for the recharge page. Never log either value.
var sdk_token := ""
var recharge_account := ""
# The form values once VerifyAccount accepted them, until the owner takes them.
var accepted_login := []

func take_login() -> Array:
	var login := accepted_login
	accepted_login = []
	return login

var login_wait := "login"

const Endpoint = preload("endpoint.gd")

# session.json sits next to the catalog at the configured origin and names the
# account service and game ports. Account fields never enter this request.
func configure() -> bool:
	var origin := Endpoint.origin()
	if Endpoint.parse(origin).is_empty():
		return false
	var http := HTTPRequest.new()
	add_child(http)
	http.body_size_limit = 4096
	http.use_threads = true
	var response := await HttpTask.read(http,Endpoint.parse(origin).base+"session.json",null,5)
	if response.outcome!=HttpTask.Outcome.SUCCESS or response.status!=200:
		return false
	var config = JSON.parse_string(response.body.get_string_from_utf8())
	if not config is Dictionary:
		return false
	for key in ["sdk_port", "game_port"]:
		var port = config.get(key)
		if typeof(port) not in [TYPE_FLOAT,TYPE_INT] or int(port)!=port or port<1 or port>65535:
			return false
	for key in ["login_marker","verify_marker"]:
		if not config.get(key) is String or config[key].is_empty():
			return false
	var routes := Endpoint.services(origin,config)
	if routes.is_empty():
		return false
	config.merge(routes,true)
	config.erase("server_host")
	# The browser gateway only exposes the configured ports.
	if OS.has_feature("web"):
		config.erase("direct_servers")
	local_envelope = Envelope.local_profile()
	settings = config
	return true

const HttpTask = preload("http_task.gd")
var sdk_result := HttpTask.Outcome.SUCCESS

func new_sdk_request() -> Node:
	return HTTPRequest.new()

func fetch_sdk(path:String,content_type:String,payload:PackedByteArray) -> PackedByteArray:
	sdk_unavailable = true
	sdk_result = HttpTask.Outcome.REJECTED
	var seconds := HttpTask.sdk_seconds(path,content_type)
	var base = settings.get("sdk")
	if seconds<0 or not base is String or base.is_empty():
		return []
	var http = new_sdk_request()
	add_child(http)
	http.use_threads = true
	http.body_size_limit = 1048576
	stage = path
	var url:String = base+path
	var reply := await HttpTask.post(http,url,content_type,payload,seconds)
	sdk_result = reply.outcome
	sdk_unavailable = sdk_result!=HttpTask.Outcome.SUCCESS
	return PackedByteArray() if sdk_unavailable else reply.body

func post(path:String,content_type:String,payload:PackedByteArray) -> Dictionary:
	return Proto.new().fields(await fetch_sdk(path,content_type,payload))

func connect_qa() -> bool:
	var port := route.local_port(settings)
	if port==0:
		return false
	return await connect_local(port)

# A transfer address first, then the selected server, then the configured host.
func peer_host() -> String:
	for host in [route.host(settings),settings.get("server_host","")]:
		if host:
			return host
	return settings.get("game_host","127.0.0.1")

func new_link() -> Link:
	return preload("core_link.gd").new()

func connect_local(port:int) -> bool:
	if socket.state not in [Link.State.NEW,Link.State.CLOSED]:
		return false
	if OS.has_feature("web"):
		var bridge = Engine.get_singleton("JavaScriptBridge")
		if not bridge:
			return false
		var page = bridge.get_interface("window")
		var gateway := preload("browser_link.gd").new()
		if not page or not gateway.configure(port,page.gatewayRoutes,page.gatewayTickets):
			return false
		socket = gateway
	else:
		socket = new_link()
	var link := socket
	var host := Endpoint.socket_host(peer_host())
	if not link.open(port,Time.get_ticks_msec(),host):
		return false
	parser = Wire.new()
	while link.poll(Time.get_ticks_msec()):
		if link.state==Link.State.OPEN:
			return true
		await get_tree().process_frame
		if link!=socket:
			return false
	return false

var bag_updates = preload("core_goods.gd").new()
var early_items := []
var bag_events := []
var item_hints := []
var casts := []
var combat_frames := preload("core_combat_frames.gd").new()
var hits := []

func take_hits() -> Array:
	var batch := hits
	hits = []
	return batch

func results_frame(command:int,body:PackedByteArray):
	for row in combat_frames.decode(command,body):
		var event := combat_frames.hit(row,character,population.monsters,peers,bots)
		if event.is_empty():
			continue
		if event.monster:
			var unit:Dictionary = population.monsters[event.target]
			event.point = Vector2(unit[6],unit[7])
			population.changed = true
		elif not event.leader and peers.has(event.target):
			steering.append({"peer":event.target,"hp":event.hp})
		elif bots.has(event.target) and bots[event.target][16]<=0:
			bot_stage.bot_death(event.target)
		if event.show:
			hits.append(event)

func take_casts() -> Array:
	var list := casts
	casts = []
	return list

func sit(data:Dictionary) -> bool:
	if not active:
		return false
	var body := Posture.sit(data.point,data.direction,local_ms()+pulse.delta)
	return write_frame(pack(50008,body))==OK

func cast(data:Dictionary) -> bool:
	if not active:
		return false
	# Server cắt phiên của bot khi chiêu chưa học.
	if spectating and not learned(data.skill):
		# Trả lời thay server bằng mã "Không có kỹ năng tương ứng", để client không chờ mãi kết quả.
		casts.append({"result":4})
		return true
	var payload := Proto.encode("c2_g_use_skill",{1:data.skill,2:data.direction,3:data.target,4:data.point.x,5:data.point.y})
	return write_frame(pack(45009,payload))==OK
var status_events := []
var aura_events := []
var skill_events := []
var level_events := []

func status_frame(packet:PackedByteArray):
	var event := combat_frames.buff(packet,role_id,character,peers,bots,population.monsters,population.residents)
	if not event:
		return
	if event[3]>0:
		aura_events.append(event)
	if event[1]==role_id:
		status_events.append(event)

func take_status() -> Array:
	var result := status_events
	status_events = []
	return result

const REFUSALS := {1:"Túi đã đầy, không thể tháo trang bị!",2:"Túi đã đầy!"}

func inventory_frame(command:int,body:PackedByteArray):
	var event := {}
	if command==130:
		var data = bag_updates.decode(130,body)
		if data==null:
			return
		if character.is_empty():
			early_items.append(data)
			return
		event = warehouse.add(character,data) if data[7]==1 else bag_updates.add(character,data)
	elif command==237:
		var rows = bag_updates.decode(237,body)
		if rows!=null and not character.is_empty():
			character[27] = rows[1]
			event = {"amount":0,"reload":true}
	elif command==131:
		event = bag_updates.change(character,body)
		if event.has("refusal"):
			tips.append(REFUSALS[event.refusal])
			return
		if event.is_empty():
			event = warehouse.change(character,body)
			if event and event.row[7]==1:
				return
		elif event.row[7]==1 and event.row[9]>0:
			character[27].erase(event.row)
			warehouse.rows.append(event.row)
			event.amount = 0
			warehouse.changed = true
	if not event.is_empty() and entered:
		# A warehouse reward has a hint, but never refreshes the backpack.
		if event.amount>0:
			item_hints.append(event)
		if command!=130 or event.row[7]!=1:
			bag_events.append(event)

func bind_goods(role:Dictionary):
	character = role
	team.id = role.get(34,-1)
	team.leader = role.get(35,-1)
	team.changed = true
	for data in early_items:
		if data[7]==1:
			warehouse.add(character,data)
		else:
			bag_updates.add(character,data)
	early_items.clear()

func take_bag() -> Array:
	var batch := bag_events
	bag_events = []
	return batch

# A read can finish the handshake and carry the first state changes together.
var people := []
var icon_states := {}
var bonus_updates := []

func update_npc_states(code:int,body:PackedByteArray):
	if code==154:
		var data = Proto.parse(PackedStringArray(["*npctask_state"]),{1:[]},Proto.unwrap(body))
		if data!=null:
			var previous = character.get(29)
			character[29] = data[1]
			var first := {}
			var updates := {}
			for row in data[1]:
				# Broadcasts also update the first matching roster entry.
				first.get_or_add(row[1],row)[2] = row[2]
				updates[row[1]] = row[2]
			population.mark_tasks(updates,previous)
		return
	var pair := Wire.text(body).split(":")
	if pair.size()!=2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
		return
	population.mark_tasks({int(pair[0]):int(pair[1])})
	for row in character.get(29) if character.get(29) else []:
		if row[1]==int(pair[0]):
			row[2] = int(pair[1])
			break

const OtherRoles = preload("other_roles.gd")
var special_events = preload("core_special_events.gd").new()

func people_reply(code:int,body:PackedByteArray):
	OtherRoles.receive(code,body,people,tips)

func people_request(intent:Dictionary) -> bool:
	var packet := OtherRoles.request(intent,role_id)
	return packet.is_empty() or send_text(packet[0],packet[1])

var preferences = preload("preferences.gd").new()
var team = preload("core_team.gd").new()
var duel = preload("core_duel.gd").new()
var trade = preload("trade.gd").new()
var warehouse = preload("warehouse.gd").new()
var stalls = preload("stalls.gd").new()
var shop = preload("shop.gd").new()
var welfare = preload("core_welfare_tabs.gd").new()
var guild = preload("core_guild.gd").new()
var family = preload("core_family.gd").new()
var mail = preload("core_mail.gd").new()
var friends = preload("core_contacts.gd").new()

func send_team(action:String,other:int,invitation:int=0) -> bool:
	if action=="close":
		team.dismiss()
		return true
	var group:int = team.id
	if action in ["accept","decline"]:
		var reply:Dictionary = team.take_invite(other,invitation)
		if not reply:
			return true
		group = reply.team
	if action in ["promote","kick"] and (other==role_id or team.leader!=role_id or not team.roster().has(other)):
		return true
	if action in ["approve","reject"]:
		if not team.applicants.has(other):
			return true
		if group==-1:
			tips.append("Bạn chưa có nhóm, không thể thêm thành viên vào!")
			return true
		if team.leader!=role_id or (action=="approve" and team.roster().has(other)):
			return true
	if (action=="create" and group!=-1) or (action=="leave" and group==-1):
		return true
	var packet:Array = team.packet(action,other,group)
	return packet.is_empty() or send_text(packet[0],packet[1])

const Charts = preload("boards.gd")
var boards := []
const BOARDS := {50061:"g2_c_event_notification",50062:"g2_c_kill_streak",50063:"g2_c_event_state"}
var chat := []

# A line the client adds to the chat by itself, on the default channel.
static func report(text:String) -> Dictionary:
	return {1:"",2:"",3:"<color=red>%s</color>"%text,4:0}

func send_chat(data:Dictionary) -> bool:
	var body := Proto.encode("sprite_chat",{1:role_name,2:data.to,3:data.content,4:data.channel})
	return write_frame(pack(159,body))==OK

var prompts := []
var tips := []
var revival := {}

func receive_message(data:PackedByteArray):
	var row = Proto.decode("g2_c_show_message_box",Proto.unwrap(data))
	if row!=null:
		prompts.append(row)

func message_reply(data:Dictionary) -> bool:
	var text := "%d:%d:%s:%s"%[data.id,data.kind,"OK" if data.accepted else "Cancel",data.value]
	var ascii := ""
	for ch in text:
		ascii += ch if ch.unicode_at(0)<128 else ("??" if ch.unicode_at(0)>65535 else "?")
	return send_text(50060,ascii)

func show_revival(payload:PackedByteArray):
	var row = Proto.decode("g2_c_show_revive_frame",Proto.unwrap(payload))
	if row!=null:
		revival = {"message":str(row[1]) if row[1]!=null else "","allowed":row[2]}

func revived(payload:PackedByteArray):
	var row = Proto.decode("monster_realive_data",Proto.unwrap(payload),[1,2,3])
	if row==null:
		return
	var id:int = row[1]
	if population.monsters.has(id):
		var creature:Dictionary = population.monsters[id]
		creature[4] = row[5]
		creature[6] = row[2]
		creature[7] = row[3]
		creature[8] = row[4]
		creature[9] = row[6]
		if population.stage.live.has(id):
			population.stage.live[id] = creature
		elif creature not in population.stage.pending:
			population.stage.receive(creature)
		population.changed = true
		steering.append({"monster":id,"spawn":Vector2(row[2],row[3]),"direction":row[4]})
		return
	var unit:Dictionary = character if id==role_id else peers.get(id,bots.get(id,{}))
	if unit.is_empty():
		return
	unit[13] = row[2]
	unit[14] = row[3]
	for i in 3:
		unit[16+i*2] = row[6+i]
	var correction := {"stop":Vector2(row[2],row[3]),"direction":row[4]}
	if id==role_id:
		revival = {"close":true}
		unit[15] = row[4]
		spawn = correction.stop
		correction.revive = true
	else:
		steering.append({"peer":id,"hp":row[6]})
		correction.peer = id
	steering.append(correction)

func request_revival(method:int) -> bool:
	if method not in [1,2,3]:
		return false
	var payload := Proto.encode("c2_g_client_revive",{1:method})
	return write_frame(pack(50011,payload))==OK

var challenge = null

func receive_challenge(data:PackedByteArray):
	var row = Proto.decode("g2_c_captcha",Proto.unwrap(data),[1])
	if row!=null and row[1]!=null and not row[1].is_empty():
		challenge = row

var specials = null
var owners = null
var territory_replies := []

func receive_specials(data:PackedByteArray):
	var rows = Proto.parse(PackedStringArray(["*local_map_monster_data"]),{1:[]},Proto.unwrap(data))
	if rows==null:
		return
	specials = []
	for row in rows[1]:
		var kind := "SpecialBoss" if row[4] else ("DragonPillard" if row[5] else "SpecialMonster")
		specials.append({"name":str(row[1]),"point":Vector2(row[2],row[3]),"tag":kind})
	print("LOCAL_SPECIALS ",specials.size())

# Chuỗi tân thủ (KiemTheMobile#517). Danh sách phái và danh sách nơi chỉ tới một lần, nên giữ cả khi nối lại.
const Dojo = preload("../../../libs/gamedata/src/module.gd").Dojo
var dojo:Dojo = null
var dojo_kits := []
var dojo_places := []

func receive_dojo(data:PackedByteArray):
	var row = Proto.decode("dojo",Proto.unwrap(data))
	if row==null:
		return
	var next := Dojo.new()
	for i in Dojo.FIELDS.size():
		next.set(Dojo.FIELDS[i],row[i+1])
	if next.kits:
		dojo_kits = next.kits.map(func(kit): return [kit[1],kit[2],kit[3]])
	next.kits = dojo_kits
	if next.places:
		dojo_places = next.places.map(func(place): return [place[1],place[2]])
	next.places = dojo_places
	var before := dojo
	dojo = next
	# Gói đầu sau khi vào game thì thanh chiêu đã có trong dữ liệu nhân vật, có thể người chơi đã tự xếp.
	if before!=null and (before.faction!=next.faction or before.route!=next.route or (before.stage>0 and next.stage==0)):
		arrange_dojo()

# Server xếp thanh chiêu theo bộ của nhánh lúc đổi phái thử và lúc bái sư (DojoManager.GetQuickKeys) mà không gửi lại, nên ở đây xếp y như vậy.
# Không đợi danh sách kỹ năng 45000. Server đã lưu rồi nên bỏ luôn thanh cũ đang chờ gửi.
func arrange_dojo():
	for kit in dojo_kits:
		if kit[0]==dojo.faction and kit[1]==dojo.route and not character.is_empty():
			var slots:Array = kit[2].slice(0,10)
			while slots.size()<10:
				slots.append(-1)
			character[30] = "|".join(slots)
			if dojo.stage>0:
				character[31] = "-1_0"
			hotkeys.clear()

func receive_owners(data:PackedByteArray):
	var list = Proto.parse(PackedStringArray(["*guild_war_mini_map"]),{1:[]},Proto.unwrap(data))
	if list!=null:
		owners = list[1]
		print("TERRITORY_ROWS ",owners.size())

# Gói đến từ lúc đổi bản đồ tới khi có trả lời 106, theo đúng thứ tự đến. Unity xử lý chúng ngay cả khi đang tải bản đồ.
# Ở đây chúng đợi trả lời 106 rồi áp dụng một lượt, trước các gói đến sau trả lời đó.
var held := []
# Gói đo thời gian chỉ đúng vào lúc nhận, không giữ lại.
const MOMENTARY := [23,112,613]

enum Target { IGNORE, STOP, SWITCH, RELEASE, REPLY, INVENTORY, GAMEPLAY }
enum Clock { NONE, RECEIVED, CLEAR }

func ingest(chunk:PackedByteArray,expected:=-1):
	var frames := parser.feed(chunk)
	if parser.failed:
		socket.close("receive")
	return dispatch(frames,expected)

# Frames already split by the reader. The spectator path feeds them one by one.
func dispatch(frames:Array,expected:=-1):
	var reply = null
	var router := KtmIngest.new()
	router.setup(expected,role_id,ServerSwitch.COMMAND,release.COMMAND)
	var index := 0
	while index<frames.size():
		var frame:Array = frames[index]
		index += 1
		if not Wire.accepts(frame[0],frame[1]):
			continue
		var decision:Array = router.route(frame[0],frame[1],active,route.pending,transfer,parser.failed)
		if decision[0]==Target.STOP:
			return reply
		if frame[0]==ServerSwitch.COMMAND:
			if decision[0]==Target.SWITCH:
				if resume_state.has_all(["ticket","user","adult"]) and route.receive(frame[1],role_id,settings):
					return reply
				if not spectating:
					tips.append(ServerSwitch.BLOCKED)
			continue
		if decision[2]:
			gate.acknowledge(Time.get_ticks_msec())
		if decision[1]==Clock.RECEIVED:
			timing.received(frame[0],Time.get_ticks_msec())
		elif decision[1]==Clock.CLEAR:
			timing.waiting = 0
		if decision[0]==Target.RELEASE:
			release.receive(frame[1])
			continue
		if expected==106 and reply==null and decision[0]!=Target.REPLY and frame[0] not in MOMENTARY:
			held.append(frame)
			continue
		if decision[0]==Target.REPLY:
			reply = frame[1]
			if expected==106:
				frames = held+frames.slice(index)
				held = []
				index = 0
		elif decision[0]==Target.INVENTORY:
			inventory_frame(130,frame[1])
		elif decision[0]==Target.GAMEPLAY:
			if frame[0]==50071:
				bonus_updates.append(Proto.decode("bonus_download",Proto.unwrap(frame[1])))
				continue
			if frame[0]==616:
				var icons = Proto.decode("activity_icon_state_data",Proto.unwrap(frame[1]))
				if icons!=null and icons.get(1) is Dictionary:
					icon_states.merge(icons[1],true)
				continue
			if frame[0] in [50078,50079]:
				var form:Dictionary = bag_updates.form(frame[0],frame[1])
				if form:
					windows.append(form)
				continue
			if frame[0] in [163,428]:
				if bag_updates.notice(frame[0],character,frame[1]):
					bag_events.append({"amount":0,"reload":true})
				continue
			if frame[0]==50044:
				var window := bag_updates.window(frame[1])
				if window:
					if window[1]=="UIFamilyList":
						var listing:Array = family.list_packet(role_id)
						if not viewing() and not send_text(listing[0],listing[1]):
							interrupted()
						continue
					if window[1]=="UICreateGuild":
						guild.pending = {"create":true}
						continue
					if window[1]=="UICreateFamily":
						family.pending = {"mode":"create"}
						continue
					windows.append({"open":true,"name":window[1],"args":window[2]})
				continue
			if frame[0]==50045:
				var closing:String = frame[1].get_string_from_ascii()
				if bag_updates.closable(closing):
					windows.append({"open":false,"name":closing})
				continue
			if frame[0] in Forge.COMMANDS:
				var outcome:Dictionary = bag_updates.forge_result(frame[0],frame[1])
				if outcome:
					forge_results.append(outcome)
				continue
			if frame[0] in [213,50003,50067,50068,50069,50070,50122,50130,50131,50133]:
				var changed = honors.apply(frame[0],frame[1],character,peers,population.monsters)
				if frame[0]==50003 and changed:
					hotkeys.clear()
					# Gói đổi phái xóa thanh chiêu, tới sau gói 50155 thì xếp lại. Lúc bái sư cũng vậy, khi đó stage đã về 0.
					if dojo!=null and dojo.faction==character.get(4,-1) and dojo.route==character.get(45,-1):
						arrange_dojo()
				if frame[0]==50068:
					role_name = character.get(2,role_name)
					population.changed = true
				continue
			if frame[0]==50058:
				production.append(50058)
				continue
			if frame[0]==50059:
				if craft_feedback.finish(frame[1],character):
					production.append(craft_feedback.REFUSED if craft_feedback.refused(frame[1]) else 50059)
				continue
			if frame[0]==50140:
				prompts.append({2:2,4:"Nhập mật khẩu cấp 2",5:[],"pin":true})
				continue
			if frame[0] in [206,244,762,764]:
				warehouse.receive(frame[0],frame[1],character,tips)
				continue
			if frame[0] in [151,152]:
				update_pk(frame[0],Wire.text(frame[1]))
				continue
			if frame[0]==516:
				var fields:PackedStringArray = Wire.text(frame[1]).split(":")
				if fields.size()==2 and fields[0].is_valid_int() and fields[1].is_valid_int():
					if fields[0].to_int()==-1:
						tips.append("Cộng điểm tiềm năng thất bại!")
					else:
						tips.append("Cộng điểm tiềm năng thành công!")
						profiles.append({"allocated":true})
				continue
			if frame[0]==50001:
				var pair = Proto.parse(PackedStringArray(["role_attributes","bool"]),{1:null,2:false},frame[1],[1])
				if pair and pair[1]!=null:
					quiet_profile.hush(pair)
					profiles.append(pair)
				continue
			if frame[0] in [50034,50036,50037,50053,50054,50139]:
				duel.receive(frame[0],Wire.text(frame[1]),prompts,tips,role_id,entered)
				continue
			if frame[0] in [50065,50066,50076,50099,111]:
				people_reply(frame[0],frame[1])
				continue
			if frame[0]>=50016 and frame[0]<=50027:
				var serial:int = team.invitation_serial
				team.ingest(frame[0],frame[1],role_id,peers)
				if not team.tip.is_empty():
					tips.append(team.tip)
					team.tip = ""
				if frame[0]==50026:
					continue
				if frame[0]==50017 and team.id!=-1 and team.leader==role_id and not character.is_empty():
					team.members[role_id] = {"name":role_name,"level":character.get(5,0),"map":map_id,"x":int(spawn.x),"y":int(spawn.y),
						"hp":character.get(16,0),"max_hp":character.get(17,0),"portrait":character.get(24,0),"faction":character.get(4,0)}
				if frame[0]==50016 and team.invitation_serial!=serial and preferences.accepts() and not viewing():
					send_team("accept",team.invite.from)
				if not character.is_empty():
					character[34] = team.id
					character[35] = team.leader
				continue
			if frame[0] in [50072,50095,50154,50135,26] or Charts.TYPES.has(frame[0]):
				special_events.receive(frame[0],frame[1],boards,tips)
				continue
			if BOARDS.has(frame[0]):
				var row = Proto.decode(BOARDS[frame[0]],Proto.unwrap(frame[1]))
				if row!=null:
					boards.append([frame[0],row])
				continue
			if frame[0]==159:
				var line = Proto.decode("sprite_chat",Proto.unwrap(frame[1]),[3])
				if line!=null:
					chat.append(line)
				continue
			if frame[0]==50060:
				receive_message(frame[1])
				continue
			if frame[0]==50002:
				tips.append(Wire.text(frame[1]))
				continue
			if frame[0]==Diagnostics.TEST:
				Diagnostics.receive_test(frame[1])
				continue
			if frame[0]==marks.COMMAND:
				marks.receive(frame[1])
				continue
			if frame[0]==50010:
				show_revival(frame[1])
				continue
			if frame[0] in [120,161]:
				const SceneUpdates = preload("scene_updates.gd")
				if frame[0]==161:
					var relocation := SceneUpdates.relocate(frame[1],role_id,character,peers,bots)
					if relocation:
						if not relocation.has("peer"):
							progress_event = {1:2}
							spawn = relocation.relocate
						steering.append(relocation)
				else:
					var refresh := SceneUpdates.refresh(frame[1],role_id,character,peers,population.monsters,population.stage.live)
					if refresh.has("monster"):
						population.changed = true
					elif refresh:
						steering.append(refresh)
				continue
			if frame[0]==119:
				revived(frame[1])
				continue
			if frame[0]==50153:
				receive_challenge(frame[1])
				continue
			if frame[0]==Dojo.COMMAND:
				receive_dojo(frame[1])
				continue
			if frame[0]==50150:
				receive_specials(frame[1])
				continue
			# The wait ends on receipt, even when the territory payload is invalid.
			if frame[0] in [50109,50123] and frame[0] not in territory_replies:
				territory_replies.append(frame[0])
			if frame[0]==50123:
				receive_owners(frame[1])
				continue
			if frame[0] in [45014,45022]:
				results_frame(frame[0],frame[1])
				continue
			if frame[0]==45025:
				var speed = Proto.decode("g2_c_attack_speed_changed",Proto.unwrap(frame[1]),[1])
				if speed!=null:
					var target:Dictionary = character if speed[1]==role_id else peers.get(speed[1],{})
					if target:
						target[48] = speed[2]
						target[55] = speed[3]
					elif population.monsters.has(speed[1]):
						population.monsters[speed[1]][15] = speed[2]
				continue
			if frame[0] in [45016,45020,50007]:
				var posture := Posture.read(frame[0],frame[1],role_id,peers,population.monsters)
				if posture:
					if frame[0]==45020:
						var actor:Dictionary = peers.get(posture.peer,{}) if posture.has("peer") else character
						if actor:
							actor[13] = int(posture.point.x)
							actor[14] = int(posture.point.y)
					steering.append(posture)
				continue
			if frame[0] in [45009,45010]:
				var name:String = "g2_c_use_skill_result" if frame[0]==45009 else "g2_c_use_skill"
				var cast_data = Proto.decode(name,Proto.unwrap(frame[1]))
				if cast_data!=null:
					if frame[0]==45010:
						skill_events.append(cast_data)
					if frame[0]==45009:
						casts.append({"result":cast_data[1]})
					elif cast_data[1]==role_id:
						casts.append({"id":cast_data[3],"facing":cast_data[2],"point":Vector2(cast_data[4],cast_data[5]),"special":cast_data[6]})
					elif population.monsters.has(cast_data[1]):
						steering.append({"monster":cast_data[1],"spell":cast_data[3],"direction":cast_data[2],
							"point":Vector2(cast_data[4],cast_data[5]),"special":cast_data[6],
							"speed":population.monsters[cast_data[1]][15]})
				continue
			if frame[0] in [45000,45011,45024]:
				combat_frames.update(character,frame[0],frame[1])
				continue
			if frame[0]==45015:
				status_frame(frame[1])
				continue
			if frame[0]==137:
				bag_updates.equipment(frame[1],role_id,peers,player_stage.live,steering,bag_events)
				continue
			if frame[0] in [131,237]:
				inventory_frame(frame[0],frame[1])
				continue
			if frame[0]==174:
				var gone:Dictionary = warehouse.moved(character,frame[1])
				if gone and gone.bag and entered:
					bag_events.append(gone)
				continue
			if frame[0]==50042:
				var update = Proto.decode("g2_c_progress_bar",Proto.unwrap(frame[1]),[1])
				if update!=null and int(update[1]) in [1,2]:
					progress_event = update
				continue
			if frame[0] in [50005,50030,50033]:
				dialog_frame(frame[0],frame[1])
				continue
			if frame[0] in [125,139,156]:
				receive_task(frame[0],frame[1])
				continue
			if frame[0]==50200:
				var asked := prompts.size()
				shop.pack_reply(frame[1],prompts)
				if prompts.size()>asked:
					recharge_account = Portal.account(Wire.text(frame[1]))
				continue
			if frame[0]==177:
				stalls.announce(frame[1],role_id,peers)
				continue
			if frame[0]==173:
				trade.update(frame[1],role_id)
				continue
			if frame[0]==172:
				trade.receive(Wire.text(frame[1]),role_id,peers,prompts,tips)
				continue
			if frame[0] in [175,176]:
				var reply_order:Array = stalls.receive(frame[0],frame[1],role_id,character.get(54,false),tips)
				if reply_order and not viewing() and not send_text(reply_order[0],reply_order[1]):
					interrupted()
				continue
			if frame[0] in [128,129,50032,50043]:
				shop.receive(frame[0],frame[1],character)
				continue
			if frame[0] in [541,542,543,544,553,554,634,635,637,638,850,851]:
				welfare.receive(frame[0],frame[1],character.get(5,0),tips)
				continue
			if frame[0] in [50116,50118]:
				guild.invitation(frame[0],Wire.text(frame[1]),character,prompts)
				continue
			if frame[0] in [50100,50101,50102,50103,50104,50105,50106,50107,50115,50108,50109,50110,50111,50113,50114,50120]:
				var query:Array = guild.receive(frame[0],frame[1],character,tips)
				if query and not viewing() and not send_text(query[0],query[1]):
					interrupted()
				continue
			if frame[0] in [50082,50084,50085,50087,50089,50090,50092]:
				family.receive(frame[0],frame[1],tips)
				continue
			if frame[0] in [365,366,367,368]:
				var note:String = mail.receive(frame[0],frame[1])
				if note:
					tips.append(note)
				continue
			if frame[0] in [142,143,144,145,146]:
				var note:String = friends.receive(frame[0],frame[1],role_id)
				if note:
					tips.append(note)
				continue
			if frame[0] in [50012,50013]:
				ground_visual(frame[0],frame[1])
				continue
			if frame[0] in [45012,45013,45017,45018]:
				skill_visual(frame[0],frame[1])
				continue
			if frame[0]==45023:
				var state = Proto.decode("g2_c_sprite_invisible_state_changed",Proto.unwrap(frame[1]),[1])
				if state!=null:
					var id:int = state[1]
					var conceal:bool = state[2]==1
					if id==role_id:
						steering.append({"concealed":conceal})
					elif peers.has(id):
						steering.append({"peer":id,"concealed":conceal})
					elif population.monsters.has(id):
						steering.append({"monster":id,"concealed":conceal})
					elif population.residents.has(id):
						steering.append({"resident":id,"concealed":conceal})
				continue
			if frame[0]==45021:
				var status = Proto.decode("g2_c_sprite_series_state",Proto.unwrap(frame[1]),[1,2])
				if status!=null:
					var target_id:int = status[1]
					if target_id==role_id:
						steering.append({"condition":status})
					elif peers.has(target_id):
						steering.append({"peer":target_id,"condition":status})
					elif population.monsters.has(target_id):
						steering.append({"monster":target_id,"condition":status})
				continue
			if frame[0] in [153,154]:
				update_npc_states(frame[0],frame[1])
				continue
			if frame[0]==50046:
				var pair:PackedStringArray = Wire.text(frame[1]).split(":")
				if pair.size()==2 and pair[0].is_valid_int() and pair[1].is_valid_int():
					var who := int(pair[0])
					var mounted := int(pair[1])==1
					if who==role_id:
						character[54] = mounted
					elif peers.has(who):
						peers[who][54] = mounted
						if peers[who].has("appearance"):
							steering.append({"peer":who,"gear":peers[who].appearance,"mounted":mounted})
				continue
			if frame[0] in [110,127,50134,50073,50074]:
				receive_player(frame[0],frame[1])
			if frame[0]==211:
				var arrival = Proto.decode("load_already_data",Proto.unwrap(frame[1]),[1])
				if arrival==null:
					continue
				if peers.has(arrival[1]):
					player_stage.loaded(arrival,peers,true,steering)
				elif bots.has(arrival[1]):
					bot_stage.loaded(arrival,bots,false,steering)
				elif population.stage.loaded(arrival,steering):
					population.changed = true
				continue
			if frame[0] in [107,413,45019]:
				receive_motion(frame[0],frame[1])
				continue
			if frame[0]==162:
				if (active or expected==106) and not transfer and not viewing() and not forced_change(frame[1]):
					interrupted()
					break
				continue
			if frame[0]==123:
				map_change(frame[1])
				if transfer:
					held = frames.slice(index).filter(func(row): return row[0] not in MOMENTARY)
					break
				continue
			if frame[0]==832:
				timing.sync_reply(role_id,Wire.text(frame[1]),protocol_ms()*10000,false)
				continue
			if frame[0]==831:
				timing.clock_reply(role_id,frame[1],protocol_ms()*10000)
				adopt_clock()
				continue
			if frame[0]==23:
				pulse.sync(role_id,frame[1],local_ms())
			population.receive(frame[0],frame[1],map_id)
			var previous_level:int = character.get(5,0) if frame[0]==141 else 0
			for message in Updates.apply(frame[0],frame[1],character,peers,people):
				notices.append(message)
				if frame[0]==141:
					chat.append(report("Nhận được <color=yellow>%s Kinh nghiệm</color>"%message.get_slice("+",1)))
			if frame[0]==141 and character.get(5,0)!=previous_level:
				chat.append(report("Thăng cấp thành công lên <color=yellow>%d</color>"%character[5]))
				advance_effect()
			if frame[0]==183:
				const SceneUpdates = preload("scene_updates.gd")
				var fallen := SceneUpdates.fall(frame[1],character,peers,bots)
				if population.monsters.has(fallen):
					population.changed = SceneUpdates.monster_health(population.monsters,population.stage.live,fallen,0) or population.changed
				elif peers.has(fallen) or bots.has(fallen):
					steering.append({"peer":fallen,"hp":0,"refresh":true})
			if frame[0]==166:
				var hp = Proto.decode("sprite_life_change_data",Proto.unwrap(frame[1]),[1])
				if hp!=null and population.monsters.has(hp[1]):
					const SceneUpdates = preload("scene_updates.gd")
					population.changed = SceneUpdates.monster_health(population.monsters,population.stage.live,hp[1],hp[2],hp[5]) or population.changed
				if hp!=null and hp[1]==role_id and hp[2]>0:
					revival = {"close":true}
				if hp!=null and (peers.has(hp[1]) or bots.has(hp[1])):
					if bots.has(hp[1]):
						bots[hp[1]][16] = hp[2]
						bots[hp[1]][17] = hp[5]
					steering.append({"peer":hp[1],"hp":hp[2],"refresh":true})
	return reply

func request(command: int, body: String) -> PackedByteArray:
	stage = "GS "+str(command)
	perf.send(command)
	if write_frame(pack(command,body.to_utf8_buffer())) != OK:
		return []
	# The version report follows time sync on the same socket and has no
	# required reply. Continue to wait for the original sync command.
	if command==105 and not send_text(release.COMMAND,release.report(role_id)):
		return []
	var link := socket
	# Keep the independent reply watchdog after the first transport byte.
	var end := -1 if link.deadline>=0 else Time.get_ticks_msec()+12000
	while end<0 or Time.get_ticks_msec()<end:
		await get_tree().process_frame
		if socket!=link or not link.poll(Time.get_ticks_msec()):
			return []
		var chunk := link.read()
		if chunk.is_empty():
			if link.state!=Link.State.OPEN:
				return []
			continue
		if end<0:
			end = Time.get_ticks_msec()+12000
		var reply = ingest(chunk,command)
		if parser.failed:
			return []
		if reply!=null:
			perf.receive(command)
			print("SESSION cmd=",command," bytes=",reply.size())
			return reply
	link.close("timeout")
	return []

const Entry = preload("core_entry.gd")
var entry := Entry.new()
var uid := ""
var spawn := Vector2.ZERO
var active := false:
	set(value):
		active = value
		entered = entered or value
# PlayGame của Unity: bật khi vào game lần đầu, giữ nguyên khi đổi bản đồ, tắt khi mất kết nối.
var entered := false

func drain_notices() -> Array:
	var batch := notices
	notices = []
	return batch

var resume_state := {}

func interrupted():
	# A spectator never reconnects on its own. Its link decides the end.
	if spectating:
		return
	var saved := resume_state
	saved.role = role_id
	saved.token = pulse.token
	saved.server = server_id
	var destination := route
	var current_user := uid
	drop(false,true)
	uid = current_user
	route = destination
	resume_state = saved

func wait_redirect(milliseconds:int):
	# A SceneTree timer can include time already spent in the current frame.
	var until := Time.get_ticks_msec()+milliseconds
	var remaining := milliseconds
	while remaining>0:
		await get_tree().create_timer(remaining/1000.0,false).timeout
		remaining = until-Time.get_ticks_msec()

# Set when an in-game reconnect is refused with a dialog after which Unity
# quits the application.
var fatal := false

func resume_role() -> bool:
	fatal = false
	# A plain reconnect stays in the game scene, so PlayZone_Network.cs answers
	# the entry. A server switch goes back through the pre-game handler.
	var in_game := not route.pending
	if not resume_state.has_all(["ticket","user","role","token","server","adult"]) or resume_state.adult not in ["0","1"]:
		return false
	var state := resume_state
	role_id = state.role
	server_id = state.server
	var reply := ""
	var decision := ServerSwitch.Resume.RETRY
	for attempt in 2:
		route.pending = false
		if not route.allows(role_id) or not await connect_qa():
			return false
		# Command 100 accepts 13 fields including device and six route fields.
		var body := route.request_body(uid,state,PROTOCOL,device)
		if body.is_empty():
			socket.close()
			return false
		var resume_link := socket
		reply = Wire.text(await request(100,body)).get_slice(":",0)
		if socket!=resume_link:
			return false
		decision = route.classify(reply,attempt>0)
		if decision!=ServerSwitch.Resume.HOME or not route.go_home():
			break
		socket.close()
		# PreGameTCPCmdHandler waits for the previous connection to close.
		var returning := route
		await wait_redirect(2500)
		if returning!=route or socket!=resume_link or not is_same(state,resume_state):
			return false
	if reply.is_empty():
		socket.close()
		return false
	failure = pulse.sign_in(reply)
	if not failure.is_empty():
		socket.close()
		if decision!=ServerSwitch.Resume.RETRY:
			drop()
		return false
	state.token = pulse.token
	identity = uid+":"+str(state.user)
	if await enter(in_game):
		return true
	socket.close()
	return false

func check_role_connection() -> bool:
	if gate.next_check<0:
		return true
	if not socket.poll(Time.get_ticks_msec()):
		return false
	var chunk := socket.read()
	if not chunk.is_empty():
		ingest(chunk)
	if socket.state!=Link.State.OPEN or parser.failed:
		return false
	if socket.draining():
		return true
	match gate.check(Time.get_ticks_msec()):
		"close":
			return false
		"ping":
			var body := Proto.encode("scclient_heart",{1:role_id if gate.waiting else -1,2:pulse.token,4:local_ms()*10000})
			var now := Time.get_ticks_msec()
			if write_frame(pack(23,body))!=OK:
				return false
			timing.sent(23,now)
	return true

func drop(keep_servers:=false,keep_role:=false):
	entry = Entry.new()
	route = ServerSwitch.new()
	gate = RoleGate.new()
	people.clear()
	icon_states.clear()
	bonus_updates.clear()
	profiles.clear()
	windows.clear()
	forge_results.clear()
	production.clear()
	craft_feedback.clear()
	team.clear()
	shop.clear()
	trade.clear()
	warehouse.clear()
	stalls.clear()
	hotkeys.clear()
	welfare.clear()
	guild.clear()
	family.clear()
	mail.clear()
	friends.clear()
	duel = preload("core_duel.gd").new()
	preferences.data = {}
	preferences.needs_save = false
	boards.clear()
	chat.clear()
	prompts.clear()
	tips.clear()
	revival = {}
	challenge = null
	specials = null
	owners = null
	dojo = null
	territory_replies.clear()
	resume_state = {}
	uid = ""
	server_id = 1
	if not keep_servers:
		directory.reset()
		verified_account = {}
	progress_event = {}
	identity = ""
	villages.clear()
	roster.clear()
	lua_dialog.reset()
	task_events.clear()
	early_items.clear()
	held.clear()
	bag_events.clear()
	item_hints.clear()
	status_events.clear()
	aura_events.clear()
	skill_events.clear()
	level_events.clear()
	casts.clear()
	hits.clear()
	bursts.clear()
	marks.pending.clear()
	flights.clear()
	steering.clear()
	transfer = false
	rejection = {}
	portal_error = ""
	pulse.reset()
	timing.clear()
	timing = Timing.new(timing.local_minus_server)
	conversion = Conversion.new()
	role_id = 0
	notices.clear()
	release.warning = false
	population.clear()
	bots.clear()
	peers.clear()
	player_stage.clear()
	bot_stage.clear()
	# A reconnect temporarily retains the current role. Logout and a fresh
	# sign-in must not expose the previous player's map or name.
	if not keep_role:
		character.clear()
		role_name = ""
		map_id = 0
		spawn = Vector2.ZERO
	active = false
	entered = false
	if spectating:
		var watched = socket
		var stopped:bool = spectator_end.is_empty()
		watched.discard()
		spectator_frames.clear()
		if stopped:
			end_watch("Đã dừng xem")
	socket.close()

func _process(_dt):
	if spectating:
		spectate_step()
		return
	if not active or route.pending:
		return
	if socket.poll(Time.get_ticks_msec()) and socket.state==Link.State.OPEN:
		if not socket.draining():
			for packet in hotkeys.due(character,Time.get_ticks_msec()):
				if not send_text(packet[0],packet[1]):
					interrupted()
					return
			if not heartbeat(Time.get_ticks_msec()):
				interrupted()
				return
		var chunk := socket.read()
		if not chunk.is_empty():
			ingest(chunk)
		if socket.state==Link.State.OPEN and not parser.failed:
			return
	interrupted()

func login(account: String, password: String) -> bool:
	drop()
	login_wait = "login"
	sdk_token = ""
	failure = ""
	failure_title = ""
	sdk_unavailable = false
	sdk_result = HttpTask.Outcome.SUCCESS
	if not await configure():
		failure_title = "Lỗi kết nối"
		failure = SignIn.CONNECT
		return false
	var form := "UserName=%s&Password=%s&LoginType=%s" % [account.uri_encode(),password.uri_encode(),(account+settings.login_marker+password).md5_text()]
	perf.mark("sdk_login")
	var login_fields := await post("LoginSDK.aspx","application/x-www-form-urlencoded",form.to_utf8_buffer())
	perf.mark("sdk_verify")
	var login := Account.decode("login",login_fields)
	failure = SignIn.login_error(login_fields,login,sdk_unavailable)
	if failure:
		if sdk_unavailable:
			failure_title = "Lỗi kết nối"
		return false
	var now := timing.verification_stamp(protocol_ms())
	var verify := Proto.verify(login.access,now,(settings.verify_marker+str(now)).md5_text())
	var fields := await post("VerifyAccount.aspx","application/octet-stream",verify)
	perf.mark("sdk_ready")
	if sdk_unavailable:
		failure_title = "Lỗi kết nối"
		failure = SignIn.CONNECT
		return false
	var result := SignIn.verify(fields)
	if result.has("error"):
		failure = result.error
		return false
	var verified:Dictionary = result.identity
	sdk_token = login.access
	accepted_login = [account,password]
	if settings.has("forwards"):
		if not settings.forwards is Dictionary:
			return false
		login_wait = "directory"
		var raw := await fetch_sdk("GetServerList.aspx","application/x-www-form-urlencoded","strUID=-1".to_utf8_buffer())
		if not directory.load_list(raw):
			failure = directory.failure
			return false
		verified_account = verified
		return true
	return await open_server(verified)

const WorldLogin = preload("core_world_login.gd")

# Gặp phiên cũ của cùng tài khoản thì máy chủ dọn phiên đó rồi trả -2, lần sau mới nhận.
# Trước khi trả -2 phiên cũ đã được gỡ, dữ liệu nhân vật thì nằm trong hàng đợi ghi mỗi giây một lượt.
# Chờ 2,5 giây như lúc đổi máy chủ.
const TAKEOVER_MS := 2500
var occupied := false

func open_server(verified:Dictionary) -> bool:
	login_wait = "server"
	var opening_gate := gate
	var accepted := await join_server(verified)
	if not occupied or gate!=opening_gate:
		return accepted
	failure = ""
	socket.close()
	await wait_redirect(TAKEOVER_MS)
	if gate!=opening_gate:
		return false
	accepted = await join_server(verified)
	if occupied and gate==opening_gate:
		drop()
	return accepted

func join_server(verified:Dictionary) -> bool:
	occupied = false
	failure_title = "Lỗi đăng nhập"
	uid = verified.uid
	var opening_gate := gate
	var attempt := WorldLogin.new()
	if uid.begins_with("-") or not await connect_qa():
		failure = SignIn.UNREACHABLE
		return false
	if gate!=opening_gate:
		return false
	var auth_link := socket
	var auth_body:String = attempt.authorize(verified,server_id,PROTOCOL,device)
	if auth_body.is_empty():
		socket.close()
		failure = SignIn.INVALID
		return false
	var token := Wire.text(await request(20,auth_body))
	if socket!=auth_link or gate!=opening_gate:
		return false
	socket.close()
	var identity_reply := SignIn.ticket(token.split(":"),uid)
	var game:Dictionary = attempt.token(token,uid,identity_reply,PROTOCOL,route.suffix(),device)
	if identity_reply.has("error") or game.next!=100:
		failure = identity_reply.get("error",SignIn.INVALID)
		return false
	login_wait = "roster"
	await get_tree().create_timer(game.delay_ms/1000.0).timeout
	if socket!=auth_link or gate!=opening_gate:
		return false
	if not await connect_qa():
		failure = SignIn.UNREACHABLE
		return false
	if gate!=opening_gate:
		return false
	if game.body.is_empty():
		socket.close()
		failure = SignIn.INVALID
		return false
	var game_link := socket
	var session := Wire.text(await request(100,game.body)).get_slice(":",0)
	if socket!=game_link or gate!=opening_gate:
		return false
	failure = pulse.sign_in(session)
	var now := Time.get_ticks_msec()
	var listing:Dictionary = attempt.authenticated(session,now)
	if not failure.is_empty() or listing.next!=101:
		if failure.is_empty():
			failure = SignIn.INVALID
		if session=="-2":
			failure = "Tài khoản đang được dùng. Hãy thử lại sau ít phút."
			occupied = true
			return false
		drop()
		return false
	resume_state = identity_reply
	gate.start(now)
	login_wait = "role_list_sent"
	var roles := Wire.text(await request(101,listing.body))
	if gate!=opening_gate or socket!=game_link:
		return false
	identity = uid+":"+str(identity_reply.user)
	var result:Dictionary = attempt.roster(roles)
	if result.next==40000:
		# The list request is chosen by WorldLogin. Creation owns village
		# parsing for both new accounts and the existing "new role" action.
		identity = result.body
		var loaded := await load_villages()
		if loaded:
			print("KTM_WORLD_LOGIN native 20 100 101 VILLAGES")
		return loaded
	roster = result.rows
	role_id = result.role
	if role_id>0:
		print("KTM_WORLD_LOGIN native 20 100 101 ROSTER")
		return true
	gate.list_failed(roles)
	return false

const Roster = preload("roster.gd")

func receive_roster(reply:String) -> bool:
	roster = Roster.decode(reply)
	role_id = 0
	return choose(0)

func choose(index:int) -> bool:
	var id := Roster.selected_id(roster,index)
	if id<=0:
		return false
	role_id = id
	return true

func choices() -> Array:
	return Roster.choices(roster)

func note_server():
	if not directory.by_id.has(server_id):
		return
	# Before the first clock sync the game clock is monotonic.
	var data:PackedByteArray = history.visit(uid,server_id,Time.get_ticks_msec())
	if data.is_empty():
		return
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 12
	http.max_redirects = 0
	http.body_size_limit = 4096
	if not settings.get("sdk") is String:
		http.queue_free()
		return
	var url:String = settings.sdk+"WriteUserLogInServerId.aspx"
	if http.request_raw(url,["Content-Type: application/x-www-form-urlencoded"],HTTPClient.METHOD_POST,data)==OK:
		await http.request_completed
	http.queue_free()

func enter(in_game:=false) -> bool:
	if role_id<=0:
		return false
	early_items.clear()
	held.clear()
	entered = false
	dojo = null
	character.clear()
	entry = Entry.new()
	var attempt := entry
	var first:String = attempt.start(role_id,uid,device_fields[0],device)
	if first.is_empty():
		return false
	var data := await request(104,first)
	if attempt!=entry or attempt.selected!=role_id:
		return false
	var raw := Proto.unwrap(data)
	var role = Proto.decode("role_data",raw,[1,2,12,13,14])
	if role==null or role[1]!=role_id or role[2]==null:
		if data.is_empty():
			return false
		if not in_game:
			gate.init_failed(raw)
			return false
		var outcome:Array = gate.play_failed(raw)
		if outcome[1]:
			failure = gate.message
			failure_title = gate.title
			fatal = true
		elif outcome[0]==RoleGate.Play.RELOAD:
			# ReLoadGame(0) closes the socket and clears the game and cross-server data.
			drop()
		return false
	role_name = role[2]
	map_id = role[12]
	spawn = Vector2(role[13],role[14])
	if map_id<=0:
		return false
	var sync_body:String = attempt.sync_body(raw,protocol_ms())
	if sync_body.is_empty():
		return false
	var synced := Wire.text(await request(105,sync_body))
	if attempt!=entry or attempt.selected!=role_id:
		return false
	var ms := protocol_ms() if synced.get_slice(":",0)==str(role_id) else 0
	if not attempt.synchronized_reply(synced,ms):
		return false
	timing.sync_reply(role_id,synced,ms*10000)
	bind_goods(role)
	preferences.load_role(role.get(52,"") if role.get(52) else "")
	task_events.append({"command":104,"tasks":role[26] if role[26] else [],
		"history":role[61] if role[61] else []})
	return true

func begin_play() -> bool:
	var attempt := entry
	var selected := role_id
	var body:String = attempt.play(selected)
	if body.is_empty():
		return false
	var played := Wire.text(await request(106,body))
	if attempt!=entry or role_id!=selected:
		return false
	var now := Time.get_ticks_msec()
	var plan:Dictionary = attempt.play_reply(played,device_fields[1],transfer,route.pending,now)
	active = plan.active
	if not plan.announce:
		return plan.accepted
	timing.enter(now)
	if not send_text(688,plan.device):
		return false
	var cancel := conversion.take_cancel()
	if cancel and not send_text(cancel[0],cancel[1]):
		return false
	if not send_text(124,""):
		return false
	perf.send(124)
	if preferences.needs_save:
		var encoded:String = preferences.encode()
		if not send_text(50015,encoded):
			return false
		preferences.needs_save = false
		character[52] = encoded
	print("KTM_ENTRY native 106 READY")
	return true

# Gói cho server. Khi điều khiển bot thì worker tự đóng gói, client chỉ đưa command và body.
func pack(command:int,body:PackedByteArray) -> PackedByteArray:
	if not spectating:
		return Wire.payload(command,body,Time.get_ticks_msec())
	var packet := PackedByteArray([0,0])
	packet.encode_u16(0,command)
	packet.append_array(body)
	return packet

func write_frame(packet:PackedByteArray) -> Error:
	if packet.is_empty():
		return ERR_INVALID_DATA
	# Kênh xem đóng hay từ chối gói không phải là mất phiên game: spectate_step() lo việc đó.
	if spectating:
		control.post(socket,packet,Time.get_ticks_msec())
		return OK
	return socket.write(packet)

func send_test(message:String) -> bool:
	return send_text(Diagnostics.TEST,Diagnostics.ascii(message))

func send_text(command:int,body:String) -> bool:
	if write_frame(pack(command,body.to_utf8_buffer()))!=OK:
		return false
	if OS.is_debug_build():
		print("SESSION sent=",command)
	return true

func advance_monsters(frame:int):
	var id:int = population.stage.advance(frame)
	if id:
		population.changed = true
		if not viewing():
			send_text(211,"%d:%d"%[role_id,id])

func drain_population() -> Dictionary:
	var result:Dictionary = population.drain()
	if OS.is_debug_build() and not result.is_empty():
		print("POPULATION units=",result.units.size())
	return result

func vitals() -> Dictionary:
	if not active or character.is_empty():
		return {}
	return {"sex":character.get(3,0),"portrait":character.get(24,0),"level":character[5],"values":[character[16],character[18],character[20],character[9]],
		"limits":[character[17],character[19],character[21],character[44]]}

func load_villages() -> bool:
	var role_gate := gate
	var village_link := socket
	var response := await request(40000,identity)
	if gate!=role_gate or socket!=village_link:
		return false
	gate.village_error = ""
	villages = Creation.villages(Wire.text(response))
	if response.is_empty():
		return false
	failure = ""
	failure_title = ""
	if villages.is_empty():
		gate.keep("Không thể tải dữ liệu danh sách tân thủ thôn. Hãy thử lại lần nữa.")
	return not villages.is_empty()

func create_role(data:Dictionary) -> bool:
	if data.sex not in [0,1] or data.village not in villages or roster.size()>=4:
		return false
	var body := Creation.request(identity,data.sex,data.nickname,server_id,data.village)
	note_server()
	var result := Wire.text(await request(102,body))
	failure = Creation.error(result)
	if not result.is_empty() and not failure.is_empty():
		if Creation.can_retry(result):
			gate.keep(failure,"Lỗi thao tác")
		else:
			gate.reject(failure,"Lỗi thao tác")
	if not failure.is_empty() or not receive_roster(result):
		return false
	role_id = int(roster.back().id)
	return role_id>0

func local_ms() -> int:
	return Timing.wall_time_ms()

func protocol_ms() -> int:
	return protocol_origin_ms+Time.get_ticks_msec()

func move(data:Dictionary) -> bool:
	if not active:
		return false
	var stop := data.has("stop")
	var body:PackedByteArray
	if stop:
		body = Proto.encode("sprite_stop_move",{1:role_id,2:data.stop.x,3:data.stop.y,4:local_ms()+pulse.delta,6:data.direction})
	else:
		body = Proto.encode("sprite_move_data",{1:role_id,2:data.origin.x,3:data.origin.y,4:data.target.x,5:data.target.y,6:data.path})
	var ok := write_frame(pack(413 if stop else 107,body))==OK
	if ok and not stop:
		timing.sent(107,Time.get_ticks_msec())
	return ok

func use_items(ids:Array) -> bool:
	if not active or ids.is_empty():
		return false
	var packet := Proto.encode("cs_spr_use_goods",{1:role_id,2:ids})
	return write_frame(pack(160,packet))==OK

func open_recharge():
	if spectating:
		tips.append("Không nạp tiền được khi đang điều khiển bot.")
		return
	if Portal.page(settings.get("recharge_url")).is_empty():
		tips.append(Portal.MISSING)
		return
	var url := Portal.address(settings.recharge_url,recharge_account,sdk_token)
	if url.is_empty() or opener.call(url)!=OK:
		prompts.append(Portal.refused(settings.recharge_url))

func heartbeat(now:int) -> bool:
	if not active or transfer or not timing.due(23,now):
		return true
	var beat := pulse.due(role_id,local_ms())
	if beat.is_empty():
		return true
	if write_frame(pack(23,beat))!=OK:
		return false
	timing.sent(23,now)
	return true

func report_position(point:Vector2,now:int=Time.get_ticks_msec()) -> bool:
	if not active or transfer:
		return true
	if timing.position_due(now):
		var data := Proto.encode("sprite_position_data",{1:role_id,2:map_id,3:int(point.x),4:int(point.y),5:peers.keys()})
		if write_frame(pack(112,data))!=OK:
			return false
		timing.sent(112,now)
	if not timing.ready(613,now):
		return true
	var clock := local_ms()
	var text := timing.sample(role_id,now,clock)
	if not text.is_empty() and not send_text(613,text):
		return false
	if timing.expired(OS.is_debug_build()):
		Diagnostics.report("log",Diagnostics.Event.PING_TIMEOUT)
		return false
	var sync := timing.clock_request(role_id,protocol_ms())
	if sync.is_empty():
		return true
	var sent := send_text(831,sync)
	if sent and OS.has_feature("qa_load_perf") and perf.enabled:
		print("QA_CLOCK_SENT 831")
	return sent

func transfer_to(data:Dictionary) -> bool:
	if not active:
		return false
	var body := Proto.encode("c2_g_auto_path_change_map",{1:data.goal,2:data.item,3:data.use_npc})
	return write_frame(pack(50038,body))==OK

func forced_change(payload:PackedByteArray) -> bool:
	var target := conversion.target(payload,role_id,character)
	if not target:
		return true
	steering.append({"stand_for_transfer":true})
	return send_conversion(target)

func portal(data:Dictionary) -> bool:
	if not active:
		return false
	if conversion.waiting:
		return true
	return send_conversion(data)

func send_conversion(data:Dictionary) -> bool:
	if perf.enabled:
		perf.portal(data.map,data.key,data.get("attempt",0),data,map_id)
	var body := Proto.encode("scmap_change",{1:role_id,2:data.key,3:data.map,4:data.x,5:data.y,8:data.get("attempt",0)})
	return write_frame(pack(123,body))==OK

func map_change(payload:PackedByteArray):
	var reply := Conversion.reply(payload,role_id)
	if reply.has("malformed"):
		# PlayZone_Network.cs closes the revival frame before decoding.
		revival = {"close":true}
		tips.append("Không thể chuyển bản đồ do dữ liệu truyền về bị lỗi!")
		return
	if reply.is_empty():
		return
	revival = {"close":true}
	if reply.release:
		conversion.waiting = false
	if perf.active:
		var message = Proto.decode("scmap_change",Proto.unwrap(payload),[1])
		perf.response(message[3],message[2],message[8],message[7])
	if reply.has("rejection"):
		rejection = {"id":reply.rejection[0],"goal":reply.rejection[1]}
		return
	match reply.get("error",-1):
		-1:
			if not reply.has("scene"):
				return
			map_id = reply.scene[0]
			spawn = Vector2(reply.scene[1],reply.scene[2])
			for index in 4:
				character[index+12] = reply.scene[index]
			leave_scene()
			active = false
			transfer = true
		0: portal_error = "Bản đồ hiện tại không hợp lệ."
		1: portal_error = "Đường đi phía trước không thông."
		2: portal_error = "Cấp độ không đủ."
		3: portal_error = "Dữ liệu cổng dịch chuyển không tồn tại."
		4: portal_error = "Không thể tiến nhập bản đồ phía trước."
		_: portal_error = "Không thể tiến nhập bản đồ phía trước, lỗi chưa rõ!"

# Everything that belongs to the previous world, kept apart from the live role.
func leave_scene():
	lua_dialog.reset()
	bot_talk = {}
	talking = 0
	rejection = {}
	portal_error = ""
	conversion.leave(role_id,trade,stalls,team)
	duel = preload("core_duel.gd").new()
	people.clear()
	boards.clear()
	challenge = null
	prompts = prompts.filter(func(row):return not row.has("trade") and not row.has("duel"))
	family.clear()
	guild.clear()
	steering.clear()
	# Casts queued before this reply still refer to the previous world.
	# Replaying one can snap the leader back to its old cast point.
	casts.clear()
	hits.clear()
	skill_events.clear()
	level_events.clear()
	flights.clear()
	bursts.clear()
	marks.pending.clear()
	aura_events = aura_events.filter(func(row): return row[1]==role_id)
	bots.clear()
	peers.clear()
	player_stage.clear()
	bot_stage.clear()
	population.clear()

func receive_motion(command:int,payload:PackedByteArray):
	var forms := {107:"sprite_notify_other_move_data",413:"sprite_stop_move",45019:"g2_c_move_speed_changed"}
	var message = Proto.decode(forms[command],Proto.unwrap(payload),[1])
	if message==null or character.is_empty():
		return
	var id:int = message[1]
	if command==45019 and id==role_id and perf.enabled:
		perf.receive(124," signal=leader_speed_update")
	if population.monsters.has(id):
		var creature:Dictionary = population.monsters[id]
		if command==413 or command==45019:
			creature[13] = message[5] if command==413 else message[2]
		if command==413:
			creature[6] = message[2]
			creature[7] = message[3]
			creature[8] = message[6]
			steering.append({"monster":id,"stop":Vector2(message[2],message[3]),"direction":message[6]})
		elif command==107 and creature[9]>0:
			steering.append({"monster":id,"from":Vector2(message[2],message[3]),"to":Vector2(message[4],message[5]),
				"nodes":message[6] if message[6] is String else "","walk":message[7]==2})
		return
	var unit:Dictionary = character if id==role_id else peers.get(id,bots.get(id,{}))
	if unit.is_empty():
		return
	if command in [413,45019]:
		unit[50] = message[5] if command==413 else message[2]
		if id!=role_id:
			steering.append({"peer":id,"speed":unit[50]})
	match command:
		413:
			steering.append({"stop":Vector2(message[2],message[3]),"direction":message[6]})
		107:
			if unit[16]>0:
				steering.append({"from":Vector2(message[2],message[3]),"to":Vector2(message[4],message[5]),
					"nodes":message[6] if message[6] is String else "","walk":message[7]==2})

	if id!=role_id and (command==413 or (command==107 and unit[16]>0)):
		steering.back()["peer"] = id

func take_motion() -> Array:
	var batch := steering
	steering = []
	return batch

# Wire field numbers for the compact player list and full character state.
const PEER_FIELDS := {1:37,2:1,3:2,4:3,5:4,6:45,7:5,8:13,9:14,10:15,11:16,12:17,
	13:36,14:50,21:54,22:34,23:35,24:12,25:24,27:48,28:55,29:10,30:11,31:51,32:33,
	33:57,34:58,35:6,37:60,38:8,40:38,41:39,42:62,43:64}

func advance_people(frame:int):
	for queue in [player_stage,bot_stage]:
		var id:int = queue.advance(frame,steering)
		if id and active and not viewing():
			send_text(211,"%d:%d"%[role_id,id])

func receive_player(command:int,payload:PackedByteArray):
	var queue = bot_stage if command in [50073,50074] else player_stage
	var actors := bots if command in [50073,50074] else peers
	if command in [127,50074]:
		var parts := Wire.text(payload).split(":")
		if parts.size()==2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			var key := parts[0].to_int()
			if (command==127 or parts[1].to_int()==map_id) and actors.erase(key):
				queue.remove(key)
				steering.append({"peer":key,"leave":true})
		return
	var other = Proto.decode("role_data_mini",Proto.unwrap(payload),[2])
	if other==null or other[2]==role_id or other[2]<=0:
		return
	var id:int = other[2]
	if command in [110,50073]:
		var full := Proto.initial("role_data")
		for tag in PEER_FIELDS:
			full[PEER_FIELDS[tag]] = other[tag]
		actors[id] = full
		queue.push(full)
	if actors.has(id):
		var row:Dictionary = actors[id]
		row[54] = other[21]
		row.appearance = [other[15],other[16],other[18],other[19],other[20]]
		row.forge = other[17]
		row.series = other[26]
		if command==50134 and queue.live.has(id):
			steering.append(RoleQueue.equipment(row))

func receive_task(command:int,body:PackedByteArray):
	if command==139:
		var args := Wire.text(body).split(":")
		if args.size()!=5:
			return
		var values := []
		for token in args:
			if not token.strip_edges().is_valid_int() or int(token)<-2147483648 or int(token)>2147483647:
				return
			values.append(int(token))
		task_events.append({"command":command,"data":values})
	elif command in [125,156]:
		var task = Proto.decode("task_data",Proto.unwrap(body))
		if task!=null and (task[1]<0 or task[2]>0):
			task_events.append({"command":command,"data":task})

func take_tasks() -> Array:
	var result := task_events
	task_events = []
	return result

var lua_dialog := preload("core_lua_dialog.gd").new()

func dialog_frame(command:int,body:PackedByteArray):
	lua_dialog.receive(command,body)

func take_dialog() -> Dictionary:
	if viewing():
		var seen := lua_dialog.take(population.residents)
		if seen:
			bot_talk = {} if seen.has("close") or not spectator_live else seen
		return {}
	if bot_talk:
		var kept := bot_talk
		bot_talk = {}
		if not lua_dialog.pending and not stale_talk(kept.npc):
			talking = kept.npc
			return kept
	var view := lua_dialog.take(population.residents)
	if view:
		talking = 0 if view.has("close") else view.npc
	return view

func reply_bytes(data:Dictionary) -> PackedByteArray:
	return lua_dialog.reply(data).get("body",PackedByteArray())

func reply_dialog(data:Dictionary) -> bool:
	# Server cắt phiên của bot khi trả lời NPC không còn trên bản đồ.
	if spectating and stale_talk(data.get("npc",-1)):
		close_talk()
		return true
	var answer := lua_dialog.reply(data)
	return answer.is_empty() or write_frame(pack(answer.command,answer.body))==OK

var accounts := KtmAccounts.new()

# Register, recover and change the password through the SDK. The core keeps
# the recovery token and decides each form; this host posts it.
func account_request(action:String,data:Dictionary) -> Dictionary:
	if action in ["register","recover"]:
		if not await configure():
			accounts.prepare("cancel",{})
			return {"code":-1,"network":true} if action=="register" else {}
	var core_post:Dictionary = accounts.prepare(action,data)
	var plan := core_plan(action,core_post)
	if plan.has("reply"):
		return plan.reply
	var form := HTTPClient.new().query_string_from_dict(plan.parameters)
	var fields := await post(plan.endpoint,"application/x-www-form-urlencoded",form.to_utf8_buffer())
	return account_reply(action,accounts.complete(core_post.revision,fields,sdk_unavailable))

const ACCOUNT_ENDPOINTS := {"register":"RegisterSDK.aspx","recover":"ChangePasswordSDK.aspx",
	"email":"ChangePasswordSDK.aspx","replace":"ChangePasswordSDK.aspx"}

# The core form in the same shape. Query values are text, as the SDK receives them.
static func core_plan(action:String,post:Dictionary) -> Dictionary:
	if post.is_empty() or action=="cancel":
		return {"reply":{}}
	if post.immediate!=null:
		return {"reply":{"code":post.immediate.code,"message":"Token không hợp lệ!"}}
	return {"endpoint":ACCOUNT_ENDPOINTS[action],"parameters":post.query}

static func account_reply(action:String,result:Dictionary) -> Dictionary:
	var reply = result.account
	if reply==null:
		return {}
	if action=="register":
		if result.network or reply.code==-1 and reply.message==null:
			return {"code":-1,"network":result.network}
		return {"code":reply.code,"message":reply.message}
	reply = reply.duplicate()
	reply.erase("ticket")
	return reply

var production := []
var craft_feedback := preload("craft_feedback.gd").new()
var hotkeys = preload("hotkeys.gd").new()
var honors = preload("identity.gd").new()
const Forge = preload("forge.gd")
var forge_results := []
var windows := []
var profiles := []
var quiet_profile := preload("quiet_profile.gd").new()

func update_pk(command:int,body:String):
	var fields := body.split(":")
	if fields.size()!=(3 if command==151 else 2):
		return
	for field in fields:
		if not field.is_valid_int():
			return
	var id := fields[0].to_int()
	var actor:Dictionary = character if role_id==id else peers.get(id,{})
	if command==152:
		if not actor.is_empty():
			actor[11] = fields[1].to_int()
		return
	var camp := fields[2].to_int()
	if not actor.is_empty():
		actor[10] = fields[1].to_int()
		actor[51] = camp
	elif population.monsters.has(id):
		population.monsters[id][12] = camp
	elif bots.has(id):
		bots[id][51] = camp

func allocation_bytes(points:Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	var values := [role_id]+points
	for i in values.size():
		if values[i]!=0:
			Proto.append_value(bytes,i+1,"int",values[i])
	return bytes

func allocate(points:Array) -> bool:
	return active and write_frame(pack(516,allocation_bytes(points)))==OK

func profile_request() -> String:
	var keys := str(character.get(30,"")).split("|")
	var skill := -1
	if keys.size()==10 and keys[0].strip_edges().is_valid_int():
		var value := keys[0].to_int()
		if value>=-2147483648 and value<=2147483647:
			skill = value
	return "%d:%d"%[role_id,skill]

func forge(data:Dictionary) -> bool:
	if not active:
		return false
	var payload := bag_updates.order(data)
	return not payload.is_empty() and write_frame(pack(data.command,payload))==OK

func submit(order:Dictionary) -> bool:
	if order.command==252:
		return send_text(252,"%d:%s"%[role_id,order.code])
	if order.command not in [50078,50079]:
		return false
	return write_frame(pack(order.command,bag_updates.order(order)))==OK

func send_family(data:Dictionary) -> bool:
	var packet:Array
	if data.action in ["open","close","create","join"]:
		packet = family.request(data,role_id,character.get(8,0),tips)
	else:
		packet = family.manage(data,character,tips)
	if not packet:
		return true
	if packet[1] is PackedByteArray:
		return write_frame(pack(packet[0],packet[1]))==OK
	return send_text(packet[0],packet[1])

var marks := preload("scene_marks.gd").new()
var bursts := []
var flights := []

func take_flights() -> Array:
	var rows := flights
	flights = []
	return rows

func take_bursts() -> Array:
	var rows := bursts
	bursts = []
	return rows

func skill_visual(code:int,body:PackedByteArray):
	var creating := code in [45012,45017]
	var layout := "g2_c_create_bullet" if creating else "g2_c_bullet_explode"
	var output := flights if creating else bursts
	var data := Proto.unwrap(body)
	if code in [45012,45013]:
		var row = Proto.decode(layout,data,[2])
		if row:
			output.append(row)
	else:
		var rows = Proto.parse(PackedStringArray(["*"+layout]),{1:[]},data)
		if rows:
			output.append_array(rows[1])

func ground_visual(code:int,body:PackedByteArray):
	if code==50013:
		var fields := Wire.text(body).split(":")
		if fields.size()==2 and fields[0].is_valid_int() and fields[1].is_valid_int():
			flights.append({"remove":fields[0].to_int()})
		return
	var row = Proto.decode("trap_role",Proto.unwrap(body),[1,2])
	if row:
		flights.append({1:row[1],2:row[2],3:row[3],4:row[4],5:row[3],6:row[4],7:-1,8:0,
			9:row[5],10:true,11:0.0,12:row[6],"ground":true})

func take_auras() -> Array:
	var result := aura_events
	aura_events = []
	return result

func take_skill_events() -> Array:
	var result := skill_events
	skill_events = []
	return result

# Achievement and level share the cast-effect queue. Level changes are
# the only source wired in the upstream network handler.
func advance_effect(achievement:=false):
	level_events.append(88 if achievement else 86)

func take_levels() -> Array:
	var result := level_events
	level_events = []
	return result

func send_guild(intent:Dictionary) -> bool:
	var packet:Array = guild.request(intent,character,tips)
	if not packet:
		return true
	if packet[1] is PackedByteArray:
		return write_frame(pack(packet[0],packet[1]))==OK
	return send_text(packet[0],packet[1])

func distribute(data:Dictionary) -> bool:
	if not active:
		return false
	var payload := Proto.encode("c2_g_distribute_skill_point",{1:data.route,2:data.changes})
	return not payload.is_empty() and write_frame(pack(45001,payload))==OK

# Chế độ khán giả (#228). Trang host cấp route và vé, link chỉ nhận bản ghi
# từ dashboard. Driver dựng thế giới từ khung server gửi bot và vẽ chuyển động
# của chính bot từ khung bot gửi lên. Gói game chỉ đi khi control.driving(),
# qua control.post(); không có đường HTTP nào.
const SpectatorControl = preload("spectator_control.gd")
const SpectatorLink = preload("spectator_link.gd")
const SPECTATOR_BUDGET := 512
# Ảnh chụp có thể dài cả trăm nghìn khung. Áp theo thời gian, không theo số khung.
const CATCH_UP_USEC := 30000
const CATCH_UP_TRIM := 2048
const CATCH_UP_IDLE_MS := 2000
# The bot re-enters the game after long walks or network errors. The hub keeps
# the viewer and sends a new 104 after a quiet gap.
const REJOIN_GAP_MS := 3000
var spectating := false
var control := SpectatorControl.new()
var watch_route = ""
# Tăng mỗi lần được giao hoặc mất quyền, để session.gd dọn các bảng.
var grants := 0
# NPC của hội thoại đang mở trên màn hình, 0 khi không có.
var talking := 0
# Hội thoại bot đang mở, để người được giao trả lời tiếp. Bot trả lời hoặc đi chỗ khác thì bỏ.
var bot_talk := {}
var spectator_end := ""
# Lý do, mã đóng, byte/khung đã nhận và thời gian kết nối khi kênh đóng (#240).
var spectator_detail := ""
var spectator_frames := []
var bot_parser := Wire.new()
# The snapshot before the live marker is applied without drawing it. Only the
# last map is loaded and the bot appears where it last stood.
var catching_up := false
var spectator_live := false
var catch_up_idle := -1
# Số khung ảnh chụp đã áp, để màn chờ hiện tiến độ.
var catch_up_frames := 0
# Latest unapplied 166 body per role while catching up. 166 carries absolute
# life values, so only the last one per role matters until another server
# frame arrives. A bot idle for hours sends mostly these.
var catch_up_life := {}
var spectator_point := Vector2.ZERO
var spectator_spawn := Vector2.ZERO
# The bot's walk not finished yet, tracked while nothing is drawn: from the
# snapshot until the records that waited for the map are applied. The bot
# reports its place (112) every 800 ms while it walks, so the newest place
# and the time since then tell where on the route it is (#245).
var spectator_walk := {}
var spectator_point_ms := 0
var settling := false

func spectate(route,ticket,offered:=false) -> bool:
	control = SpectatorControl.new()
	control.offered = offered
	watch_route = route
	return open_watch(ticket)

func open_watch(ticket) -> bool:
	drop()
	spectating = true
	spectator_end = ""
	spectator_detail = ""
	spectator_frames.clear()
	catching_up = false
	catch_up_life.clear()
	spectator_live = false
	settling = false
	spectator_walk.clear()
	var link := SpectatorLink.new()
	socket = link
	parser = Wire.new()
	bot_parser = Wire.new()
	if not link.configure(watch_route,ticket):
		spectator_end = "Đường dẫn xem không hợp lệ"
		return false
	if not link.open(0,Time.get_ticks_msec()):
		if control.lost_ms>=0:
			return false
		end_watch(SpectatorLink.end_text(link.reason))
		return false
	print("WATCH_OPEN")
	return true

# Áp bản ghi khi chờ 104, khi bắt kịp ảnh chụp hoặc khi đang chơi. Lúc tải
# bản đồ, phần còn lại nằm chờ trong hàng đợi của link.
func spectate_step():
	if not spectator_end.is_empty():
		return
	var link = socket
	var now := Time.get_ticks_msec()
	link.poll(now)
	if link.state==Link.State.OPEN:
		control.greet(link)
		if control.driving() and active:
			drive(now)
	var budget := SPECTATOR_BUDGET
	var until := Time.get_ticks_usec()+CATCH_UP_USEC
	while spectator_end.is_empty() and link==socket and (character.is_empty() or active):
		if catching_up:
			if catch_up_frames%64==0 and Time.get_ticks_usec()>=until:
				break
		elif budget<=0:
			break
		if spectator_frames.is_empty():
			var record:Array = link.take_record()
			if record.is_empty():
				break
			catch_up_idle = -1
			unpack_record(record[0],record[1])
			continue
		var frame:Array = spectator_frames.pop_front()
		if frame[0]==SpectatorLink.Record.BOT:
			spectate_bot(frame[1],frame[2],frame[3])
		else:
			var queued := steering.size()
			spectate_server(frame[1],frame[2])
			if catching_up or settling:
				interrupt_walk(queued)
		if catching_up:
			follow_catch_up()
			catch_up_frames += 1
			# Nothing from the snapshot is drawn. Keep the queues small meanwhile.
			if catch_up_frames%CATCH_UP_TRIM==0:
				drop_transient()
		else:
			budget -= 1
	if settling and active and link==socket and spectator_frames.is_empty() and link.backlog()==0:
		settling = false
		continue_walk(Time.get_ticks_msec())
	if catching_up and spectator_frames.is_empty() and link.backlog()==0:
		# A dashboard without the live marker still starts after a quiet moment.
		if catch_up_idle<0:
			catch_up_idle = now
		elif now-catch_up_idle>=CATCH_UP_IDLE_MS or link.state==Link.State.CLOSED:
			finish_catch_up()
	if spectator_end.is_empty() and link==socket and link.state==Link.State.CLOSED and link.backlog()==0 and spectator_frames.is_empty():
		if control.lose(now):
			return
		end_watch(SpectatorLink.end_text(link.reason))

# Trang ghi lý do kết thúc kèm chẩn đoán của link, console in cùng một dòng.
func end_watch(text:String):
	spectator_end = text
	spectator_detail = socket.diagnosis_text()
	print("WATCH_END ",socket.diagnosis())

func unpack_record(kind:int,content:PackedByteArray):
	if kind==SpectatorLink.Record.LIVE:
		spectator_live = true
		finish_catch_up()
		return
	if kind==SpectatorLink.Record.CONTROL:
		take_control(content)
		return
	if kind==SpectatorLink.Record.END:
		finish_catch_up()
		socket.close("end")
		end_watch(SpectatorLink.end_text("end",content.get_string_from_utf8()))
		return
	var reader = bot_parser if kind==SpectatorLink.Record.BOT else parser
	var frames:Array = reader.feed(content)
	if reader.failed:
		socket.close("receive")
		return
	for frame in frames:
		spectator_frames.append([kind,frame[0],frame[1],socket.taken_ms])

func spectate_server(command:int,body:PackedByteArray):
	if catching_up and command==166 and not character.is_empty():
		var life = Proto.decode("sprite_life_change_data",Proto.unwrap(body),[1])
		if life!=null:
			catch_up_life[life[1]] = body
			return
	flush_life()
	if command==104:
		spectate_enter(body)
		return
	# 105 và 106 là phản hồi cho lượt vào game của bot. Bot tự trả lời 162.
	if character.is_empty() or command in [105,106] or command==162 and not control.driving():
		return
	if command==123:
		control.moving_until = 0
	dispatch([[command,body]])

func flush_life():
	if catch_up_life.is_empty():
		return
	var bodies:Array = catch_up_life.values()
	catch_up_life.clear()
	for body in bodies:
		dispatch([[166,body]])

func spectate_enter(body:PackedByteArray):
	var role = Proto.decode("role_data",Proto.unwrap(body),[1,2,12,13,14])
	if role==null or role[1]<=0 or role[2]==null or role[12]<=0:
		return
	if not character.is_empty():
		# The bot entered the game again. Drop the old session's world and load
		# the new map as on a map change, even when the map is the same.
		leave_scene()
		character.clear()
		revival = {}
		gate = RoleGate.new()
		active = false
		transfer = true
		print("WATCH_REJOIN map=",role[12])
	spectator_walk.clear()
	role_id = role[1]
	role_name = role[2]
	map_id = role[12]
	spawn = Vector2(role[13],role[14])
	dojo = null
	bind_goods(role)
	preferences.load_role(role.get(52,"") if role.get(52) else "")
	task_events.append({"command":104,"tasks":role[26] if role[26] else [],
		"history":role[61] if role[61] else []})
	if not spectator_live:
		if not catching_up:
			catch_up_frames = 0
		catching_up = true
		active = true
		transfer = false
		spectator_spawn = spawn
		spectator_point = spawn
	print("WATCH_ROLE map=",map_id)

# While catching up, a map change or revival moves the bot without loading anything.
func follow_catch_up():
	if transfer:
		transfer = false
		active = true
		spectator_walk.clear()
		spectator_spawn = spawn
		spectator_point = spawn
	if spawn!=spectator_spawn:
		spectator_spawn = spawn
		spectator_point = spawn

# The server moved the bot itself or a new map loads: the old walk is over.
func interrupt_walk(queued:int):
	if not active:
		spectator_walk.clear()
		settling = false
	for event in steering.slice(queued):
		if event.has("peer") or event.has("monster") or event.has("resident"):
			continue
		for place in ["relocate","stop","point","from"]:
			if event.has(place):
				spectator_walk.clear()
				spectator_point = event[place]

# Unity gets this from the server for others who walk into view: the current
# point and the rest of the path (LoadAlreadyData). Here both come from the bot.
func continue_walk(now:int):
	if spectator_walk and character.get(16,0)>0:
		steering.append(spectator_walk.merged({"continue_from":spectator_point,"speed":character.get(50,0),
			"elapsed":maxi(0,now-spectator_point_ms)/1000.0}))
	spectator_walk.clear()

func finish_catch_up():
	if not catching_up:
		return
	flush_life()
	catching_up = false
	settling = true
	active = false
	transfer = false
	spawn = spectator_point
	character[13] = int(spawn.x)
	character[14] = int(spawn.y)
	drop_transient()
	revival = {}
	print("WATCH_LIVE map=",map_id," frames=",catch_up_frames)

# Drop what only matters as an animation of the past: effects, floating text,
# sounds and motion queued while the snapshot was applied.
func drop_transient():
	for queue in [steering,casts,hits,skill_events,level_events,flights,bursts,bag_events,item_hints,tips,prompts]:
		queue.clear()
	marks.pending.clear()

# Khung bot gửi lên đi vào đúng đường vẽ cục bộ như khi client tự gửi.
func spectate_bot(command:int,body:PackedByteArray,received:int):
	if character.is_empty():
		return
	var data := Proto.unwrap(body)
	if command in [107,123,50004,50006,50031]:
		bot_talk = {}
	match command:
		107:
			var move = Proto.decode("sprite_move_data",data,[1])
			if move!=null and move[1]==role_id and character.get(16,0)>0:
				var walk := {"from":Vector2(move[2],move[3]),"to":Vector2(move[4],move[5]),
					"nodes":move[6] if move[6] is String else "","walk":false}
				if catching_up or settling:
					spectator_walk = walk
					spectator_point = walk.from
					spectator_point_ms = received
				else:
					steering.append(walk)
		413:
			var stop = Proto.decode("sprite_stop_move",data,[1])
			if stop!=null and stop[1]==role_id:
				halt_walk(Vector2(stop[2],stop[3]),stop[6])
				if not catching_up:
					steering.append({"stop":spectator_point,"direction":stop[6]})
		# 45009 is only a request. The client plays the attack once, when the
		# server's 45010 for this role arrives (Unity KTTCPSkilManager.cs:245-274).
		# Khung mục tiêu thì theo con quái bot nhắm trong gói này (KiemTheMobile#373).
		45009:
			var strike = Proto.decode("c2_g_use_skill",data)
			if strike!=null and strike[3]>0 and not catching_up:
				steering.append({"spectator_target":strike[3]})
		50008:
			var change = Proto.decode("c2_g_sprite_change_action",data,[4])
			if change!=null and change[4] in [2,3,8]:
				halt_walk(Vector2(change[2],change[3]),change[1])
				if not catching_up:
					steering.append({"point":spectator_point,"direction":change[1],"posture":change[4]})
		112:
			var place = Proto.decode("sprite_position_data",data,[1])
			if place!=null and place[1]==role_id and place[2]==map_id:
				spectator_point = Vector2(place[3],place[4])
				spectator_point_ms = received
				if not catching_up and not spectator_walk:
					steering.append({"spectator_position":spectator_point})

# The bot stopped. Records that waited for the map place it there at once.
func halt_walk(point:Vector2,direction:int):
	spectator_walk.clear()
	spectator_point = point
	if catching_up:
		character[15] = direction
	elif settling:
		steering.append({"continue_from":point})

# Live, no message for a while and no end yet: the bot is probably entering again.
func spectator_waiting(now:int) -> bool:
	var link = socket
	return viewing() and control.lost_ms<0 and spectator_live and spectator_end.is_empty() and not character.is_empty() \
		and link.state==Link.State.OPEN and link.received_ms>=0 and now-link.received_ms>REJOIN_GAP_MS

# Tiến độ nạp ảnh chụp cho màn chờ: số khung đã áp và byte đã nhận.
func spectator_loading() -> Dictionary:
	if not spectating or not catching_up:
		return {}
	return {"frames":catch_up_frames,"bytes":socket.received_bytes,"pending":socket.backlog()}

func resume_spectating() -> bool:
	if not spectating or character.is_empty() or catching_up:
		return false
	transfer = false
	active = true
	settling = true
	conversion.waiting = false
	timing.enter(Time.get_ticks_msec())
	var cancel := conversion.take_cancel()
	if cancel:
		send_text(cancel[0],cancel[1])
	return true

# --- Điều khiển bot (KiemTheMobile#295) ---

# Chỉ xem: không gói nào của client được đi.
func viewing() -> bool:
	return spectating and not control.driving()

# Bản ghi loại 4 nằm đúng thứ tự trong hàng đợi, nên mọi việc bot làm trước đó đã được áp.
func take_control(content:PackedByteArray):
	var held:bool = control.driving()
	var now := Time.get_ticks_msec()
	var data:Dictionary = control.receive(content,now)
	if control.driving()!=held:
		if held:
			end_control()
		else:
			begin_control(data,now)

func begin_control(data:Dictionary,now:int):
	grants += 1
	timing.enter(now)
	timing.waiting = 0
	conversion.waiting = false
	settling = false
	spectator_walk.clear()
	if int(data.get("map",0))==map_id:
		spectator_point = Vector2(data.get("x",spectator_point.x),data.get("y",spectator_point.y))
		steering.append({"spectator_position":spectator_point,"limit":100.0})
	print("WATCH_CONTROL state=human map=",map_id)
	send_text(831,"%d:%d"%[role_id,protocol_ms()*10000])
	if team.id>0:
		send_text(50020,"")

func end_control():
	grants += 1
	timing.clear()
	conversion.waiting = false
	conversion.take_cancel()
	close_talk()
	print("WATCH_CONTROL state=",control.state)

# Bấm trả hoặc hủy. Từ đây không gói nào đi nữa.
func return_control():
	if control.grip() not in [SpectatorControl.Grip.ASKING,SpectatorControl.Grip.MINE]:
		return
	var held:bool = control.driving()
	control.give_back(socket)
	if held:
		end_control()

# Xin quyền trên kết nối đang xem. Khi vừa mất kết nối thì mở kênh xem mới và gửi vé ngay lúc nó mở.
func request_control(ticket,watch_ticket) -> bool:
	if not SpectatorControl.valid_ticket(ticket):
		return false
	if control.lost_ms<0:
		if control.grip()==SpectatorControl.Grip.BOT:
			control.take(socket,ticket)
		return false
	control.ticket = ticket
	open_watch(watch_ticket)
	return true

# Việc tự động mỗi khung của client thường, trừ nhịp 23 do worker gửi.
func drive(now:int):
	for packet in hotkeys.due(character,now):
		send_text(packet[0],packet[1])
	if talking>0 and (stale_talk(talking) or control.moving(now)):
		close_talk()

# skill_data: 2 là mã chiêu, 3 là cấp đã học.
func learned(skill:int) -> bool:
	var rows = character.get(28)
	return rows is Array and rows.any(func(row): return row[2]==skill and row[3]>0)

func stale_talk(npc:int) -> bool:
	return npc>0 and not population.residents.has(npc)

func close_talk():
	if talking:
		talking = 0
		lua_dialog.receive(50033,PackedByteArray())

# Client thường lấy giờ server từ trả lời 23. Worker giữ nhịp đó, nên ở đây lấy từ 831.
func adopt_clock():
	if spectating:
		pulse.delta = protocol_ms()-int(timing.local_minus_server/10000.0)-local_ms()
