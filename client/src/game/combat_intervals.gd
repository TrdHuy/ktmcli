extends RefCounted

# Durations in milliseconds, using the same monotonic clock as actor actions.
# ktmcore/gameplay: the decisions that use them run in ktmcore, which owns the
# same table (gameplay/combat_state interval_ms). GDScript constants cannot be
# read from the extension, so test_core_intervals keeps both tables equal.
const LOOP := 200
const MISS := 5000
const BUFF := 10000
const HEAL := 1000
const MEDICINE := 1000
const FOOD := 2000
const WINE := 2000
const MISSING := 5000
const DROP := 500
const CLEAR_DROPS := 60000
const CAMP := 2000
const INVITE := 5000
