extends RefCounted

static var equipment_core := KtmEquipment.new()

const WEAPONS := {11:"Triền thủ",12:"Kiếm",13:"Đao",14:"Côn",15:"Thương",16:"Chùy",22:"Phi đao",23:"Tụ tiễn"}

const FEEDS := [0,3,4,2,5,1]
const DEFEATS := [0,2,5,4,1,3]
const FED_BY := [0,5,3,1,2,4]
const DEFEATED_BY := [0,4,1,5,3,2]

# ktmcore/gameplay: these come from ktmcore gameplay/pickup equipment. The
# series cycles stay constants here; test_core_equipment compares them.
static func fits(series:Array,source:int,target:int) -> bool:
	return equipment_core.fits(PackedInt32Array(series),source,target)

static func slot(detail:int) -> int:
	return equipment_core.slot(detail)

static func activation(index:int) -> Array:
	return equipment_core.activation(index)

static func label(item:Dictionary) -> String:
	return equipment_core.label(int(item.ItemID),str(item.Name),int(item.ItemValue))

# The display scale stores half stars. Tiers start at 6.5, 7.5, 8.5 and 9.5.
static func tier(units:int) -> int:
	return equipment_core.tier(units)
