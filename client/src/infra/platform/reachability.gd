extends RefCounted

# Unity reads Application.internetReachability before the version check.
# Android answers through ConnectivityManager. Any platform or permission
# failure returns "unknown", which never blocks the player.
static func status() -> String:
	if OS.get_name()!="Android" or not Engine.has_singleton("AndroidRuntime"):
		return "unknown"
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity() if runtime else null
	if activity==null or activity.checkSelfPermission("android.permission.ACCESS_NETWORK_STATE")!=0:
		return "unknown"
	var manager = activity.getSystemService("connectivity")
	if manager==null:
		return "unknown"
	var network = manager.getActiveNetwork()
	if network==null:
		return "none"
	var capabilities = manager.getNetworkCapabilities(network)
	if capabilities==null:
		return "none"
	# NetworkCapabilities.TRANSPORT_CELLULAR
	return "carrier" if capabilities.hasTransport(0) else "local"
