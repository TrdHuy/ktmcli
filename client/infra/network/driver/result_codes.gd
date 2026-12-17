extends RefCounted

# Values overlap. Interpret a response only within the command that produced it.
enum World {
	SILENT = 0, OK = 1, BOUND = 2,
	BAD_RECORD = -1, BAD_SLOT = -2, BAD_CONFIG = -3, STALE = -4,
	BAD_ACTION = -5, SHORT_ITEMS = -6, EQUIPPED = -7, MISSING_ITEM = -8,
	SHORT_COINS = -9, SHORT_GEMS = -10, FAILED = -11, FORBIDDEN = -12,
	WRONG_TYPE = -13, NO_CURRENCY = -14, STORAGE_FAILED = -15, NO_ATTEMPTS = -16,
	SHORT_BOUND_GEMS = -17, BAD_ARGUMENTS = -18, LEVEL_REQUIRED = -19,
	MISSING = -20, MAP_RESTRICTED = -21, PLAYER_LIMIT = -22, SHORT_POINTS = -24,
	WISH_TEXT_FORBIDDEN = -25, WISH_TOO_LONG = -26, SELF_WISH = -27,
	WISH_TARGET_MISSING = -28, WISH_TARGET_SINGLE = -29, WISH_COOLDOWN = -30,
	WISH_SETTLEMENT = -31, BAG_FULL = -100, CLAIMED = -200, SILENT_FAILURE = -201,
	HAS_TROPHY = -300, DISTANCE = -301, TAKEN = -302, GATHER_INTERRUPTED = -303,
	OUTSIDE_GUILD = -1000, GUILD_MISSING = -1001, LEADER_ONLY = -1002,
	GUILD_INELIGIBLE = -1003, OTHER_BID = -1004, RANK_UNDEFINED = -1005,
	CITY_LOCKED = -1006, SIEGE_LOCKED = -1007, OUTSIDE_WINDOW = -2001,
	EVENT_LOCKED = -2002, ENDED = -2003, PENALTY = -2004, THROTTLED = -2005,
	SHORT_MEMBERSHIP = -2006, NOT_CITY_OWNER = -3001, SINGLE = -3002,
	INSTANCE_MISSING = -4000, QUEUED = -4001, IN_INSTANCE = -4002,
	BAD_MODE = -4003, AT_CAP = -4004, GUILD_REGISTERED = -4005,
	STORAGE_TIMEOUT = -10000, BUSY = -11000, UNREGISTERED = -11001,
	DUPLICATE_SERVER = -11002, SERVER_FAULT = -11003, UNSUPPORTED = -11004,
	DISABLED = -11005, CLOSING = -11006, HOME = -11007,
}
enum Ticket { EXPIRED = -100, OLD_CLIENT = -2 }
enum Login { FULL = -100, OLD_CLIENT = -3, EXPIRED = -1, CLOSING = -2 }
const MATCH_ENDED := -4006

# Constants stay compile-time enums. With the bridge enabled the table is
# checked once against ktmcore, the single source shared with ktmbot.
static func verify() -> bool:
	var native := preload("res://infra/network/driver/core_mode.gd").stateless("protocol",&"KtmProtocol")
	if not native:
		return true
	var expected := {"World":World,"Ticket":Ticket,"Login":Login,"Match":{"MATCH_ENDED":MATCH_ENDED}}
	var same:bool = native.codes()==expected
	if not same:
		push_error("KTM_PROTOCOL mismatch result codes")
	return same
