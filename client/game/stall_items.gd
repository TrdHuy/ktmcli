extends RefCounted

static var commerce_core := KtmCommerce.new()

# Each listing is a stack with its own database id. Repeated records in one
# update replace that stack, preserving the position where it was first seen.
static func listings(rows:Array,prices:Dictionary) -> Array:
	return commerce_core.listings(rows,prices)

static func decorate(rows:Array,items:Dictionary,icons:Dictionary,rating) -> Array:
	return rating.gear_core.stall_rows(rows,items,icons)
