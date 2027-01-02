# Phiên với server: đổi bảng session() của services.gd thành Frame, và chuyển lệnh theo ba bảng của Command.
extends "contract/connection.gd"

var services
var frame:Data.Frame
var previous := ""

func _init(source,shared:Data.Frame):
	services = source
	frame = shared

func poll() -> Data.Frame:
	fill_update()
	var data:Dictionary = services.session()
	frame.phase = data.phase
	fill_link(data)
	fill_hero(data)
	fill_world(data)
	fill_events(data)
	fill_replies(data)
	fill_watch(data)
	var playing:bool = data.phase=="playing"
	if playing!=(previous=="playing"):
		services.voice_session(playing)
	previous = data.phase
	return frame

func send(command:Command) -> void:
	if Command.WATCH.has(command.op):
		services.control(command.op)
		return
	if not Command.PLAY.has(command.op):
		push_error("infra: %s không phải lệnh trong game"%command.op)
		return
	if services.gateway.phase()=="playing" and (not services.gateway.spectating() or frame.watch.grip==Data.Watch.Grip.MINE):
		services.perform(command.op,command.data)

func enter(command:Command) -> String:
	if not Command.ENTRY.has(command.op):
		push_error("infra: %s không phải bước đăng nhập"%command.op)
	elif not services.gateway.spectating():
		await services.perform(command.op,command.data)
	return services.gateway.phase()

func account(action:String,fields:Dictionary) -> Dictionary:
	return await services.gateway.account_request(action,fields)

func watch(route:String,ticket:String) -> void:
	services.perform("watch",{"route":route,"ticket":ticket})

# Khi đã ready thì tiến độ không đổi nữa, trừ khi có lần kiểm mới.
func fill_update():
	var update := frame.update
	var data:Dictionary = services.library.status()
	if update.phase=="ready" and data.phase=="ready":
		return
	update.phase = data.phase
	update.version = data.get("version","")
	update.reason = data.get("reason","")
	update.percent = data.get("percent",0)
	update.progress = data.progress
	update.app = data.app
	update.background = data.background
	update.hint = data.get("hint","")
	update.message = data.get("message","")
	update.minimum = data.get("minimum",0)
	update.attempts = data.get("attempts",0)
	update.response_code = data.get("response_code",0)
	update.pack_retry = data.get("pack_retry",{})
	update.archive_error = data.get("archive_error",false)
	update.opening_zip = data.get("opening_zip",false)
	update.web_retry = data.get("web_retry",false)

func fill_link(data:Dictionary):
	var link := frame.link
	link.role = data.role
	link.name = data.name
	link.spawn = data.spawn
	link.saved = data.get("saved",[])
	link.login_wait = data.get("login_wait","")
	link.enabled = data.enabled
	link.failure = data.failure
	link.failure_title = data.failure_title
	link.role_error = data.role_error
	link.role_title = data.role_title
	link.servers = data.servers
	link.recent = data.recent
	link.choices = data.choices
	link.villages = data.villages
	link.loading = data.get("loading",{})
	link.now = data.now
	link.ping = data.ping
	link.responses = data.responses
	link.rate = data.rate
	link.charge = data.charge
	link.gm_auth = data.gm_auth
	link.gm_help = data.get("gm_help",[])
	link.editor_ready = data.editor_ready
	link.trace_visual = data.trace_visual

func fill_hero(data:Dictionary):
	var hero := frame.hero
	hero.local_id = data.local_id
	hero.vitals = data.vitals
	hero.direction = data.direction
	hero.speed = data.speed
	hero.attack_speed = data.attack_speed
	hero.cast_speed = data.cast_speed
	hero.riding = data.riding
	hero.effects = data.effects
	hero.funds = data.funds
	hero.money = data.money
	hero.locked = data.locked
	hero.goods = data.goods
	hero.capacity = data.capacity
	hero.trades = data.trades
	hero.energy = data.energy
	hero.faction = data.faction
	hero.route = data.route
	hero.points = data.points
	hero.learned = data.learned
	hero.shortcuts = data.shortcuts
	hero.aura_key = data.aura_key
	hero.auto_config = data.auto_config
	hero.auto_role_load = data.auto_role_load
	hero.display = data.display
	hero.standing = data.standing
	hero.wealth = data.wealth
	hero.prestige = data.prestige
	hero.honor = data.honor
	hero.honors = data.honors
	hero.chosen = data.chosen
	hero.pk_value = data.pk_value
	hero.camp = data.camp
	hero.relation = data.relation
	hero.affiliation = data.affiliation
	hero.role_extra = data.role_extra
	hero.group_id = data.group_id
	hero.group_size = data.group_size
	hero.members = data.members
	hero.has_stall = data.has_stall
	hero.own_stall = data.own_stall
	hero.duel_id = data.duel_id
	hero.hostile = data.hostile
	hero.npc_states = data.npc_states
	hero.dojo = data.get("dojo")
	hero.guide_progress = data.get("guide_progress")

# Bảng sống của driver, chỉ trỏ tới, không chép.
func fill_world(data:Dictionary):
	var world := frame.world
	world.nearby = data.nearby
	world.bot_headers = data.bot_headers
	world.monsters = data.monsters
	world.pending_monsters = data.pending_monsters
	world.residents = data.residents
	world.npc_revision = data.npc_revision
	world.drops = data.drops
	world.drop_slots = data.drop_slots
	world.gather_points = data.gather_points
	world.zones = data.zones
	world.population = data.population

# Mỗi khung một đối tượng mới: tin của khung trước không còn ở khung này.
func fill_events(data:Dictionary):
	var events := Data.Events.new()
	events.steering = data.steering
	events.casts = data.casts
	events.skill_events = data.skill_events
	events.effect_events = data.effect_events
	events.auras = data.auras
	events.hits = data.hits
	events.bursts = data.bursts
	events.flights = data.flights
	events.levels = data.levels
	events.scene_marks = data.scene_marks
	events.attackers = data.attackers
	events.duel_result = data.duel_result
	events.revival = data.revival
	events.bag_events = data.bag_events
	events.tasks = data.tasks
	events.progress = data.progress
	events.rewards = data.rewards
	events.item_hints = data.item_hints
	events.bonus_updates = data.bonus_updates
	events.windows = data.windows
	events.forge_results = data.forge_results
	events.production = data.production
	events.profiles = data.profiles
	events.rejection = data.rejection
	events.portal_error = data.portal_error
	events.tip = data.tip
	events.prompt = data.prompt
	events.chat = data.chat
	events.boards = data.boards
	events.people = data.people
	events.challenge = data.challenge
	events.specials = data.specials
	events.owners = data.owners
	events.territory_replies = data.territory_replies
	events.welfare_reply = data.welfare_reply
	frame.events = events

func fill_replies(data:Dictionary):
	var replies := frame.replies
	replies.dialog = data.dialog
	replies.team = data.team
	replies.trade = data.trade
	replies.stall = data.stall
	replies.shop = data.shop
	replies.tokens = data.tokens
	replies.warehouse = data.warehouse
	replies.welfare = data.welfare
	replies.guild = data.guild
	replies.family = data.family
	replies.mail = data.mail
	replies.friends = data.friends
	replies.icon_states = data.icon_states

func fill_watch(data:Dictionary):
	var watch := frame.watch
	watch.active = services.gateway.spectating()
	if not data.has("spectator"):
		return
	var spectator:Dictionary = data.spectator
	watch.name = spectator.name
	watch.ended = spectator.ended
	watch.detail = spectator.detail
	watch.rejoining = spectator.rejoining
	watch.loading = spectator.loading
	watch.attributes = spectator.attributes
	watch.grip = spectator.grip
	watch.note = spectator.note
