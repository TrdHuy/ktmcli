extends RefCounted

const EPOCH := 621355968000000000
const GROUPS = preload("res://game/tasks.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")

# ktmcore/gameplay: every helper runs in ktmcore gameplay/conversions; the
# script_ versions stay as the compare record.

static func to_octant(sector:int) -> int:
	return Core.route("gameplay",&"KtmConversions","conversion to_octant",func(core): return core.to_octant(sector),
		script_to_octant.bind(sector))

static func script_to_octant(sector:int) -> int:
	if sector<0 or sector>=13:
		return 7
	return 2*int(sector/4)+int(sector%4!=0)

static func to_sector(octant:int) -> int:
	return Core.route("gameplay",&"KtmConversions","conversion to_sector",func(core): return core.to_sector(octant),
		script_to_sector.bind(octant))

static func script_to_sector(octant:int) -> int:
	return octant*2 if octant>=0 and octant<7 else 14

static func grid(point:Vector2,cell:=Vector2(20,20)) -> Vector2:
	return Core.route("gameplay",&"KtmConversions","conversion grid",func(core): return core.grid(point,cell),
		script_grid.bind(point,cell))

static func script_grid(point:Vector2,cell:=Vector2(20,20)) -> Vector2:
	return point/cell

static func from_grid(cell_index:Vector2,cell:=Vector2(20,20)) -> Vector2:
	return Core.route("gameplay",&"KtmConversions","conversion from_grid",func(core): return core.from_grid(cell_index,cell),
		script_from_grid.bind(cell_index,cell))

static func script_from_grid(cell_index:Vector2,cell:=Vector2(20,20)) -> Vector2:
	return cell_index*cell

static func map_position(point:Vector2,world:Vector2,image:Vector2) -> Vector2:
	return Core.route("gameplay",&"KtmConversions","conversion map_position",func(core): return core.map_position(point,world,image),
		script_map_position.bind(point,world,image))

static func script_map_position(point:Vector2,world:Vector2,image:Vector2) -> Vector2:
	return point*image/world

static func world_position(pixel:Vector2,world:Vector2,image:Vector2) -> Vector2:
	return Core.route("gameplay",&"KtmConversions","conversion world_position",func(core): return core.world_position(pixel,world,image),
		script_world_position.bind(pixel,world,image))

static func script_world_position(pixel:Vector2,world:Vector2,image:Vector2) -> Vector2:
	return pixel*world/image

# Supply the local epoch offset used by the legacy DateTime converter.
static func unix_seconds(local_ticks:int,epoch_offset_minutes:int) -> int:
	return Core.route("gameplay",&"KtmConversions","conversion unix_seconds",func(core): return core.unix_seconds(local_ticks,epoch_offset_minutes),
		script_unix_seconds.bind(local_ticks,epoch_offset_minutes))

static func script_unix_seconds(local_ticks:int,epoch_offset_minutes:int) -> int:
	return (local_ticks-EPOCH-epoch_offset_minutes*600000000)/10000000

static func days(seconds:int) -> String:
	return Core.route("gameplay",&"KtmConversions","conversion days",func(core): return core.days(seconds),
		script_days.bind(seconds))

static func script_days(seconds:int) -> String:
	return "%d ngày"%(seconds/86400)

static func duration(seconds:int,long_names:=true,with_days:=true) -> String:
	return Core.route("gameplay",&"KtmConversions","conversion duration",func(core): return core.duration(seconds,long_names,with_days),
		script_duration.bind(seconds,long_names,with_days))

static func script_duration(seconds:int,long_names:=true,with_days:=true) -> String:
	var units := PackedStringArray()
	if with_days and seconds>=86400:
		units.append(script_days(seconds))
		seconds %= 86400
	for part in [[3600,"giờ"],[60,"phút"],[1,"giây"]]:
		var amount:int = seconds/part[0]
		if amount>0:
			units.append("%d %s"%[amount,part[1]] if long_names else str(amount))
		seconds %= part[0]
	if not units:
		return "0 giây" if long_names else "00:00"
	return (" " if long_names else ":").join(units)

static func signed(value) -> String:
	return Core.route("gameplay",&"KtmConversions","conversion signed",func(core): return core.signed_label(value),
		script_signed.bind(value))

static func script_signed(value) -> String:
	var digits := str(abs(value)).trim_suffix(".0")
	return ("+" if value>=0 else "-")+digits

static func decimal_label(number) -> String:
	return Core.route("gameplay",&"KtmConversions","conversion decimal_label",func(core): return core.decimal_label(number),
		script_decimal_label.bind(number))

static func script_decimal_label(number) -> String:
	if number==null:
		return ","
	# Convert Single to seven significant decimal digits before truncating
	# the signed fractional part. The original formatter does not pad it.
	var v:float = absf(number)
	var scale := pow(10,6-floor(log(v)/log(10.0))) if v>0 else 1.0
	var hundredths := int(round(v*scale)*100.0/scale)
	return "%s,%d"%[GROUPS.number(int(number)),int(signf(number))*(hundredths%100)]
