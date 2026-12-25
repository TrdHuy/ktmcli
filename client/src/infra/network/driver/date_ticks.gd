extends RefCounted

# protobuf-net stores UTC-independent DateTime ticks as a signed span since 1970.
const EPOCH := 621355968000000000
const LAST := 3155378975999999999
const STEPS := [864000000000,36000000000,600000000,10000000,10000,1]

static var codec := KtmProtobufCodec.new()

static func from_fields(fields:Dictionary):
	var scale = fields.get(2,0)
	var raw = fields.get(1,0)
	if not scale is int or not raw is int or raw<0:
		return null
	return codec.join_ticks(raw,scale)

static func to_fields(ticks:int) -> Array:
	# The legacy writer accepts arbitrary integers outside the DateTime domain.
	if ticks>=0 and ticks<=LAST:
		var pair = codec.split_ticks(ticks)
		if pair is Array and pair.size()==2:
			return pair
		push_error("KTM_DATES invalid pair")
	return raw_fields(ticks)

static func raw_fields(ticks:int) -> Array:
	if ticks==0 or ticks==LAST:
		return [1 if ticks==0 else 2,15]
	var delta := ticks-EPOCH
	for i in STEPS.size():
		if delta%STEPS[i]==0:
			@warning_ignore("integer_division")
			var count:int = delta/int(STEPS[i])
			return [(count<<1)^(count>>63),i]
	return []
