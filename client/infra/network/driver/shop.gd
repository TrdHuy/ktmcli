extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var tab := {}
var changed := false
var opening := false
var catalog := {}
var fresh := false

func clear():
	catalog = {}
	fresh = false
	tab.clear()
	changed = false
	opening = false

func receive(code:int,body:PackedByteArray,role:Dictionary):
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
	if not changed:
		return {}
	var state := {"open":opening,"tab":tab.duplicate(true)}
	changed = false
	opening = false
	return state

func request(data:Dictionary,role:int,goods=null) -> Array:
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

func take_catalog() -> Dictionary:
	if not fresh:
		return {}
	fresh = false
	return catalog.duplicate(true)

static func pack_reply(body:PackedByteArray,prompts:Array):
	var fields := body.get_string_from_utf8().split(":")
	# Convert.ToInt32 accepts leading zeroes and ASCII whitespace. Only
	# the insufficient-funds reply is actionable. Never retain the account.
	if fields.size()>=2 and RegEx.create_from_string(r"^[\x09-\x0d ]*-0*1[\x09-\x0d ]*$").search(fields[0]):
		prompts.append({1:0,2:0,3:"Nạp tiền",4:"Hiện tại Xu không đủ, đồng ý nạp tiền thêm không?",5:["1"],
			"top_up":true,"highlights":[["Xu","66daf4"]]})
