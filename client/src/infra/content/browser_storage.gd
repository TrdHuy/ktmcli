extends RefCounted

# The web export keeps FS inside the engine module. Use local eval (global=false),
# never window.FS. Only integer request IDs cross this boundary.
const BEGIN := """
(() => {
  if (typeof FS === 'undefined' || typeof FS.syncfs !== 'function') return -1;
  const key = Symbol.for('content.flush');
  if (!FS[key]) {
    const waiting = new Map();
    let count = 0, queue = [], running = false;
    function drain() {
      if (running || !queue.length || FS.syncFSRequests > 0) return;
      const batch = queue;
      queue = [];
      running = true;
      let finished = false;
      function finish(error) {
        if (finished) return;
        finished = true;
        for (const id of batch) {
          if (waiting.has(id)) waiting.set(id, error ? -1 : 1);
        }
        running = false;
        drain();
      }
      try { FS.syncfs(false, finish); }
      catch (_) { finish(true); }
    }
    FS[key] = {
      begin() {
        const id = ++count;
        waiting.set(id, 0);
        queue.push(id);
        drain();
        return id;
      },
      read(id, expired) {
        if (!expired) drain();
        const state = waiting.get(id);
        if (!state && expired) queue = queue.filter(x => x !== id);
        if (state || expired) waiting.delete(id);
        return state === undefined || (!state && expired) ? -1 : state;
      }
    };
  }
  return FS[key].begin();
})()
"""
const READ := "FS[Symbol.for('content.flush')].read(%d,%d)"
const LIMIT_MS := 30000

static func result(state,elapsed:int) -> int:
	if typeof(state) not in [TYPE_INT,TYPE_FLOAT]:
		return -1
	if state==1:
		return 1
	return 0 if state==0 and elapsed<LIMIT_MS else -1

static func flush(tree:SceneTree) -> bool:
	if not OS.has_feature("web"):
		return true
	var bridge = Engine.get_singleton("JavaScriptBridge")
	if not bridge or not OS.is_userfs_persistent():
		return false
	# A file close schedules the engine’s own persistence work on the next frame.
	# Let it start before issuing a distinct request with a checked callback.
	var start := Time.get_ticks_msec()
	await tree.process_frame
	await tree.process_frame
	if Time.get_ticks_msec()-start>=LIMIT_MS:
		return false
	var id = bridge.eval(BEGIN,false)
	if typeof(id) not in [TYPE_INT,TYPE_FLOAT] or id<1:
		return false
	while true:
		var elapsed := Time.get_ticks_msec()-start
		var state := result(bridge.eval(READ%[int(id),int(elapsed>=LIMIT_MS)],false),elapsed)
		if state!=0:
			return state==1
		await tree.process_frame
	return false
