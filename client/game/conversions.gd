extends RefCounted

static var conversions_core := KtmConversions.new()

# Every helper runs in ktmcore gameplay/conversions.

static func to_octant(sector:int) -> int:
	return conversions_core.to_octant(sector)

static func to_sector(octant:int) -> int:
	return conversions_core.to_sector(octant)

static func grid(point:Vector2,cell:=Vector2(20,20)) -> Vector2:
	return conversions_core.grid(point,cell)

static func from_grid(cell_index:Vector2,cell:=Vector2(20,20)) -> Vector2:
	return conversions_core.from_grid(cell_index,cell)

static func map_position(point:Vector2,world:Vector2,image:Vector2) -> Vector2:
	return conversions_core.map_position(point,world,image)

static func world_position(pixel:Vector2,world:Vector2,image:Vector2) -> Vector2:
	return conversions_core.world_position(pixel,world,image)

# Supply the local epoch offset used by the legacy DateTime converter.
static func unix_seconds(local_ticks:int,epoch_offset_minutes:int) -> int:
	return conversions_core.unix_seconds(local_ticks,epoch_offset_minutes)

static func days(seconds:int) -> String:
	return conversions_core.days(seconds)

static func duration(seconds:int,long_names:=true,with_days:=true) -> String:
	return conversions_core.duration(seconds,long_names,with_days)

static func signed(value) -> String:
	return conversions_core.signed_label(value)

static func decimal_label(number) -> String:
	return conversions_core.decimal_label(number)
