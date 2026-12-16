extends RefCounted

# protobuf-net stores UTC-independent DateTime ticks as a signed span since 1970.
const EPOCH := 621355968000000000
const LAST := 3155378975999999999
const STEPS := [864000000000,36000000000,600000000,10000000,10000,1]

static var mode := str(ProjectSettings.get_setting("ktmcore/dates","script"))
static var cached:RefCounted

static func codec() -> RefCounted:
	if mode=="script":
		return null
	if not cached:
		if not ClassDB.class_exists(&"KtmProtobufCodec"):
			push_error("KTM_DATES missing extension")
			return null
		cached = ClassDB.instantiate(&"KtmProtobufCodec") as RefCounted
	return cached

static func from_fields(fields:Dictionary):
	var scale = fields.get(2,0)
	var raw = fields.get(1,0)
	if not scale is int or not raw is int or raw<0:
		return null
	var bridge := codec()
	if bridge:
		var result = bridge.join_ticks(raw,scale)
		if mode=="native":
			return result
		var expected = script_join(raw,scale)
		if result!=expected:
			push_error("KTM_DATES mismatch join")
		return expected
	return script_join(raw,scale)

static func script_join(raw:int,scale:int):
	var value:int = (raw>>1)^(-(raw&1))
	if scale==15:
		return LAST if value==1 else (0 if value==-1 else null)
	if scale<0 or scale>=STEPS.size():
		return null
	var unit:int = STEPS[scale]
	@warning_ignore("integer_division")
	if value< -EPOCH/unit or value>(LAST-EPOCH)/unit:
		return null
	return EPOCH+value*unit

static func to_fields(ticks:int) -> Array:
	# The legacy writer accepts arbitrary integers outside the DateTime domain.
	if ticks>=0 and ticks<=LAST:
		var bridge := codec()
		if bridge:
			var pair = bridge.split_ticks(ticks)
			if pair is Array and pair.size()==2:
				if mode=="native":
					return pair
				var expected := script_split(ticks)
				if pair!=expected:
					push_error("KTM_DATES mismatch split")
				return expected
			push_error("KTM_DATES invalid pair")
	return script_split(ticks)

static func script_split(ticks:int) -> Array:
	if ticks==0 or ticks==LAST:
		return [1 if ticks==0 else 2,15]
	var delta := ticks-EPOCH
	for i in STEPS.size():
		if delta%STEPS[i]==0:
			@warning_ignore("integer_division")
			var count:int = delta/int(STEPS[i])
			return [(count<<1)^(count>>63),i]
	return []
