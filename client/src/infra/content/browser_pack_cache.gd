extends RefCounted
const Digest = preload("resource_digest.gd")

# Web Locks share a single download across tabs. Only a transient CacheStorage
# namespace is eligible for eviction. IndexedDB, installed ZIPs and offline
# packs are never removed by this layer.
const LIMIT := 256*1024*1024
const START := """
((sha, path, size, budget) => {
  try {
    if (typeof FS === 'undefined' || !globalThis.caches) return 0;
  } catch (_) { return 0; }
  const key = Symbol.for('content.web.packs');
  if (!FS[key]) FS[key] = {sequence:0, jobs:new Map(), writes:Promise.resolve()};
  const shared = FS[key], id = ++shared.sequence;
  const name = 'temporary-packs-v1', url = location.origin + '/.packs/' + sha;
  const job = {state:0, done:null};
  shared.jobs.set(id, job);
  const completed = new Promise(resolve => job.done = resolve);
  // Do not leave a lease held if the caller disappears mid-transfer.
  const timer = setTimeout(() => {
    shared.jobs.delete(id);
    job.done(false);
  },120000);
  async function save(cache, data) {
    let total = size;
    const entries = [];
    // Each region pack is one pose, so the cache holds hundreds of entries. Read
    // every header in one call: a match() per entry costs a frame each (#245).
    const [requests, stored] = await Promise.all([cache.keys(), cache.matchAll()]);
    if (requests.length !== stored.length) return;
    for (let i = 0; i < requests.length; i++) {
      const request = requests[i];
      if (request.url === url) continue;
      const n = Number(stored[i].headers.get('X-Size'));
      if (!Number.isSafeInteger(n) || n<=0) {await cache.delete(request); continue;}
      entries.push({request, n, time:Number(stored[i].headers.get('X-Used')) || 0});
      total += n;
    }
    entries.sort((a,b) => a.time - b.time);
    for (const row of entries) {
      if (total<=budget) break;
      await cache.delete(row.request);
      total -= row.n;
    }
    await cache.put(url, new Response(data, {headers:{'X-Used':String(Date.now()),'X-Size':String(size)}}));
  }
  async function transfer() {
    if (!shared.jobs.has(id)) return;
    const cache = await caches.open(name);
    const cached = await cache.match(url);
    let data = null;
    if (cached) {
      if (Number(cached.headers.get('X-Size'))===size) {
        const bytes = await cached.arrayBuffer();
        if (bytes.byteLength===size) {
          const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
          if (Array.from(hash, x=>x.toString(16).padStart(2,'0')).join('')===sha)
            data = new Uint8Array(bytes);
        }
      }
      if (!data) await cache.delete(url);
    }
    if (!shared.jobs.has(id)) return;
    if (data) FS.writeFile(path+'.part',data);
    job.state = data ? 2 : 1;
    if (!(await completed)) return;
    // Only the Godot installer can signal success after a length and hash check.
    if (!data) data = FS.readFile(path);
    if (data.length!==size) return;
    const saveNow = () => save(cache,data);
    if (navigator.locks) await navigator.locks.request(name,saveNow);
    else await (shared.writes = shared.writes.then(saveNow,saveNow));
  }
  const task = navigator.locks ? navigator.locks.request(name+':'+sha,transfer) : transfer();
  task.catch(() => {}).finally(() => {
    clearTimeout(timer);
    shared.jobs.delete(id);
  });
  return id;
})(%s,%s,%d,%d)
"""
const STATUS := "FS[Symbol.for('content.web.packs')].jobs.get(%d)?.state ?? -1"
const RELEASE := "FS[Symbol.for('content.web.packs')].jobs.get(%d)?.done(%s)"

var bridge
var id := 0
var deadline := 0

func status() -> int:
	var value = bridge.eval(STATUS%id,false)
	return int(value) if value!=null else -1

func acquire(tree:SceneTree,item:Dictionary,path:String) -> bool:
	deadline = Time.get_ticks_msec()+120000
	var size := int(item.size)
	var digest:String = item.sha256.to_lower()
	if size<=0 or size>LIMIT or not Digest.valid(digest):
		return false
	if path!="user://content/"+digest+".zip":
		return false
	bridge = Engine.get_singleton("JavaScriptBridge")
	if not bridge:
		return false
	var command := START%[JSON.stringify(digest),JSON.stringify(ProjectSettings.globalize_path(path)),size,LIMIT]
	var result = bridge.eval(command,false)
	if not result:
		return false
	id = int(result)
	var state := status()
	while state==0 and Time.get_ticks_msec()<deadline:
		await tree.process_frame
		state = status()
	return state==2

# The browser may keep saving its copy after this call. Nothing waits for that copy:
# the installed file is already verified.
func finish(verified:bool):
	if not id:
		return
	bridge.eval(RELEASE%[id,"true" if verified else "false"],false)

func release(tree:SceneTree,verified:bool):
	finish(verified)
	while id and status()!=-1 and Time.get_ticks_msec()<deadline:
		await tree.process_frame
	id = 0
