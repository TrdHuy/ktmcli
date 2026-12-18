extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var tab := {}
var changed := false
var opening := false
var catalog := {}
var fresh := false
static var shop_core := KtmShop.new()
var bridge := KtmShop.new()

func clear():
	bridge.close()
	bridge.close_catalog()
	clear_view()

func clear_view():
	catalog = {}
	fresh = false
	tab.clear()
	changed = false
	opening = false

func receive(code:int,body:PackedByteArray,role:Dictionary):
	match code:
		50043:
			var data = Proto.decode("token_shop",Proto.unwrap(body))
			if data:
				bridge.catalog(data)
		50032:
			var source = Proto.decode("shop_tab",Proto.unwrap(body),[2])
			if source!=null:
				bridge.open(source)
		128:
			bridge.recovered(body.get_string_from_utf8())
		129:
			var result = Proto.decode("g2_c_player_sell_item_to_npcshop",Proto.unwrap(body))
			if result!=null:
				role[41] = result[3]
				if result[2]:
					bridge.sold(result[2])

func snapshot() -> Dictionary:
	return bridge.snapshot()

func request(data:Dictionary,role:int,goods=null) -> Array:
	return core_request(data,role,goods)

func core_request(data:Dictionary,role:int,goods) -> Array:
	var body := ""
	match data.action:
		"pack":
			body = bridge.pack(data.id)
			return [50200,body] if body else []
		"purchase":
			body = bridge.purchase(role,data.id,data.count,data.group,data.store,data.coupon)
		"close":
			bridge.close()
			return []
		"close_catalog":
			bridge.close_catalog()
			return []
		"catalog":
			return [50043,""]
		"buy":
			body = bridge.buy(role,data.id,data.count)
		"recover":
			body = bridge.recover(role,data.id)
		"sell":
			if not data.has("key") or not goods is Array:
				return []
			for row in goods:
				if row and row[1]==data.id:
					body = bridge.sell(role,data.id,row,data.key)
					if body:
						return [129,body]
			return []
	return [128,body] if body else []

# The open tab without consuming a snapshot, read through the core.
func current_tab() -> Dictionary:
	return bridge.tab()

func take_catalog() -> Dictionary:
	return bridge.take_catalog()

static func pack_reply(body:PackedByteArray,prompts:Array):
	var text := body.get_string_from_utf8()
	var fields := text.split(":")
	# Convert.ToInt32 accepts leading zeroes and ASCII whitespace. Only
	# the insufficient-funds reply is actionable. Never retain the account.
	var short := fields.size()>=2 and RegEx.create_from_string(r"^[\x09-\x0d ]*-0*1[\x09-\x0d ]*$").search(fields[0])!=null
	var actual:bool = shop_core.top_up(text)
	short = actual
	if short:
		prompts.append({1:0,2:0,3:"Nạp tiền",4:"Hiện tại Xu không đủ, đồng ý nạp tiền thêm không?",5:["1"],
			"top_up":true,"highlights":[["Xu","66daf4"]]})
