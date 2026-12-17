extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var tab := {}
var changed := false
var opening := false
var catalog := {}
var fresh := false
const Core = preload("res://infra/network/driver/core_mode.gd")
var bridge := Core.create("shop",&"KtmShop")

func native() -> bool:
	return bridge!=null and Core.mode("shop")=="native"

func clear():
	if bridge:
		bridge.close()
		bridge.close_catalog()
	script_clear()

func script_clear():
	catalog = {}
	fresh = false
	tab.clear()
	changed = false
	opening = false

func receive(code:int,body:PackedByteArray,role:Dictionary):
	if bridge:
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
					if native():
						role[41] = result[3]
					if result[2]:
						bridge.sold(result[2])
		if native():
			return
	script_receive(code,body,role)

func script_receive(code:int,body:PackedByteArray,role:Dictionary):
	match code:
		50043:
			if catalog:
				return
			var data = Proto.decode("token_shop",Proto.unwrap(body))
			if data:
				catalog = data
				fresh = true
			return
		50032:
			if tab:
				return
			var source = Proto.decode("shop_tab",Proto.unwrap(body),[2])
			if source==null:
				return
			tab = source
			if not tab[8]:
				tab[8] = []
			opening = true
		128:
			var parts := body.get_string_from_utf8().split(":")
			if parts.size()!=3 or parts[0]!="1" or not parts[1].is_valid_int() or not parts[2].is_valid_int() or not tab:
				return
			for i in tab[8].size():
				if tab[8][i][1]==int(parts[2]):
					tab[8].remove_at(i)
					break
		129:
			var result = Proto.decode("g2_c_player_sell_item_to_npcshop",Proto.unwrap(body))
			if result==null:
				return
			role[41] = result[3]
			if not tab or not result[2]:
				return
			for entry in tab[8]:
				if entry[1]==result[2][1]:
					return
			tab[8].append(result[2])
		_:
			return
	changed = true

func snapshot() -> Dictionary:
	if not bridge:
		return script_snapshot()
	var actual:Dictionary = bridge.snapshot()
	if native():
		return actual
	var expected := script_snapshot()
	Core.check("shop","snapshot",actual,expected)
	return expected

func script_snapshot() -> Dictionary:
	if not changed:
		return {}
	var state := {"open":opening,"tab":tab.duplicate(true)}
	changed = false
	opening = false
	return state

func request(data:Dictionary,role:int,goods=null) -> Array:
	if not bridge:
		return script_request(data,role,goods)
	var actual := core_request(data,role,goods)
	if native():
		return actual
	var expected := script_request(data,role,goods)
	Core.check("shop","request "+str(data.action),actual,expected)
	return expected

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

func script_request(data:Dictionary,role:int,goods=null) -> Array:
	if data.action=="pack" and catalog and catalog[3]:
		for product in catalog[3]:
			if product[1]==data.id:
				var ascii := "2024:"
				for ch in data.id:
					ascii += ch if ch.unicode_at(0)<128 else ("??" if ch.unicode_at(0)>65535 else "?")
				return [50200,ascii]
		return []
	if data.action=="purchase" and catalog and data.group in [1,2] and catalog[data.group] and data.count>0:
		for category in catalog[data.group]:
			if category[2]==data.store and category[3]:
				for entry in category[3]:
					if entry[1]==data.id:
						return [128,"%d:%d:%d:%d:%d"%[role,data.id,data.count,data.store,data.coupon]]
		return []
	if data.action=="close":
		tab = {}
		changed = false
		opening = false
		return []
	if data.action=="close_catalog":
		catalog = {}
		fresh = false
		return []
	if data.action=="catalog":
		return [50043,""]
	if not tab:
		return []
	match data.action:
		"buy":
			if tab[3] and data.count>0:
				for offer in tab[3]:
					if offer[1]==data.id:
						return [128,"%d:%d:%d:%d:-1"%[role,data.id,data.count,tab[2]]]
		"recover":
			for entry in tab[8]:
				if entry[1]==data.id:
					return [128,"%d:%d:%d:9999:-1"%[role,data.id,entry[9]]]
		"sell":
			if not data.has("key") or data.key.owner!=role or not goods is Array:
				return []
			var key:Dictionary = data.key
			for row in goods:
				if not row or row[1]!=data.id or row[3]>=0 or row[7]!=0 or row[9]<=0:
					continue
				if row[2]==key.id and row[11]==key.slot and row[9]==key.count and row[10]==key.bind and row[4]==key.forge:
					return [129,"%d:%d"%[role,data.id]]
	return []

# The open tab without consuming a snapshot, read through the core in native mode.
func current_tab() -> Dictionary:
	if not bridge:
		return tab
	if not native():
		Core.check("shop","tab",bridge.tab(),tab)
		return tab
	return bridge.tab()

func take_catalog() -> Dictionary:
	if not bridge:
		return script_take_catalog()
	var actual:Dictionary = bridge.take_catalog()
	if native():
		return actual
	var expected := script_take_catalog()
	Core.check("shop","catalog",actual,expected)
	return expected

func script_take_catalog() -> Dictionary:
	if not fresh:
		return {}
	fresh = false
	return catalog.duplicate(true)

static func pack_reply(body:PackedByteArray,prompts:Array):
	var text := body.get_string_from_utf8()
	var fields := text.split(":")
	# Convert.ToInt32 accepts leading zeroes and ASCII whitespace. Only
	# the insufficient-funds reply is actionable. Never retain the account.
	var short := fields.size()>=2 and RegEx.create_from_string(r"^[\x09-\x0d ]*-0*1[\x09-\x0d ]*$").search(fields[0])!=null
	var core := Core.stateless("shop",&"KtmShop")
	if core:
		var actual:bool = core.top_up(text)
		if Core.mode("shop")=="native":
			short = actual
		else:
			Core.check("shop","top up",actual,short)
	if short:
		prompts.append({1:0,2:0,3:"Nạp tiền",4:"Hiện tại Xu không đủ, đồng ý nạp tiền thêm không?",5:["1"],
			"top_up":true,"highlights":[["Xu","66daf4"]]})
