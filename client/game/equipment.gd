extends RefCounted

const WEAPONS := {11:"Triền thủ",12:"Kiếm",13:"Đao",14:"Côn",15:"Thương",16:"Chùy",22:"Phi đao",23:"Tụ tiễn"}

# Indexed by detail type. Both weapon types share one slot.
const SLOT := [-1,3,3,1,7,8,6,4,2,0,5,9,10,11,12,13,14,15,16]
const PAIRS := [[1,8],[7,2],[9,5],[8,1],[3,0],[4,6],[0,3],[5,9],[2,7],[6,4],[10,10],[11,11],[12,12]]
const FEEDS := [0,3,4,2,5,1]
const DEFEATS := [0,2,5,4,1,3]
const FED_BY := [0,5,3,1,2,4]
const DEFEATED_BY := [0,4,1,5,3,2]

static func fits(series:Array,source:int,target:int) -> bool:
	return source>=0 and source<series.size() and target==series[source]

static func slot(detail:int) -> int:
	return SLOT[detail] if detail>=0 and detail<SLOT.size() else -1

static func activation(index:int) -> Array:
	return PAIRS[index] if index>=0 and index<PAIRS.size() else []

static func label(item:Dictionary) -> String:
	return "ID = %d, Name = %s, Value = %d"%[item.ItemID,item.Name,item.ItemValue]

# The display scale stores half stars. Tiers start at 6.5, 7.5, 8.5 and 9.5.
static func tier(units:int) -> int:
	return clampi((units-11)/2,0,4)
