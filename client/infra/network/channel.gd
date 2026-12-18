extends RefCounted

static var requests_core := KtmRequests.new()
var native_queue := KtmRequests.new()

# A bounded, length-prefixed UTF-8 envelope for the loopback demo.
const LIMIT := 65536
var pending := PackedByteArray()
var rejected := false

static func wrap(payload: Dictionary) -> PackedByteArray:
	return requests_core.wrap(payload)

func consume(fragment: PackedByteArray) -> Array:
	var native := native_queue
	var actual = native.consume(fragment)
	rejected = native.rejected()
	return actual
