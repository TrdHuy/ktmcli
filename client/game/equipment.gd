extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

const WEAPONS := {11:"Triền thủ",12:"Kiếm",13:"Đao",14:"Côn",15:"Thương",16:"Chùy",22:"Phi đao",23:"Tụ tiễn"}

# Indexed by detail type. Both weapon types share one slot.
const SLOT := [-1,3,3,1,7,8,6,4,2,0,5,9,10,11,12,13,14,15,16]
const PAIRS := [[1,8],[7,2],[9,5],[8,1],[3,0],[4,6],[0,3],[5,9],[2,7],[6,4],[10,10],[11,11],[12,12]]
const FEEDS := [0,3,4,2,5,1]
const DEFEATS := [0,2,5,4,1,3]
const FED_BY := [0,5,3,1,2,4]
const DEFEATED_BY := [0,4,1,5,3,2]

# ktmcore/gameplay: these come from ktmcore gameplay/pickup equipment. The
# series cycles stay constants here; test_core_equipment compares them.
static func fits(series:Array,source:int,target:int) -> bool:
	return Core.route("gameplay",&"KtmEquipment","equipment fits",
		func(core): return core.fits(PackedInt32Array(series),source,target),script_fits.bind(series,source,target))

static func script_fits(series:Array,source:int,target:int) -> bool:
	return source>=0 and source<series.size() and target==series[source]

static func slot(detail:int) -> int:
	return Core.route("gameplay",&"KtmEquipment","equipment slot",func(core): return core.slot(detail),script_slot.bind(detail))

static func script_slot(detail:int) -> int:
	return SLOT[detail] if detail>=0 and detail<SLOT.size() else -1

static func activation(index:int) -> Array:
	return Core.route("gameplay",&"KtmEquipment","equipment activation",func(core): return core.activation(index),
		script_activation.bind(index))

static func script_activation(index:int) -> Array:
	return PAIRS[index] if index>=0 and index<PAIRS.size() else []

static func label(item:Dictionary) -> String:
	return Core.route("gameplay",&"KtmEquipment","equipment label",
		func(core): return core.label(int(item.ItemID),str(item.Name),int(item.ItemValue)),script_label.bind(item))

static func script_label(item:Dictionary) -> String:
	return "ID = %d, Name = %s, Value = %d"%[item.ItemID,item.Name,item.ItemValue]

# The display scale stores half stars. Tiers start at 6.5, 7.5, 8.5 and 9.5.
static func tier(units:int) -> int:
	return Core.route("gameplay",&"KtmEquipment","equipment tier",func(core): return core.tier(units),script_tier.bind(units))

static func script_tier(units:int) -> int:
	return clampi((units-11)/2,0,4)
