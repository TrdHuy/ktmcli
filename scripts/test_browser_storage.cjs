const {runInNewContext} = require("node:vm");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const reference = require("node:child_process").execFileSync("python3", ["-c",
    "import sys,inputs;sys.stdout.buffer.write(inputs.read('Client','Assets/Plugins/WebGL/KiemTheStorage.jslib'))"],
    {encoding:"utf8", env:{...process.env, PYTHONPATH:__dirname}});
const source = fs.readFileSync(__dirname + "/../client/src/infra/content/browser_storage.gd", "utf8");
const begin = source.split('const BEGIN := """')[1].split('"""')[0];
const read = source.match(/const READ := "(.+)"/)[1];

function probe(original) {
    const queue = [];
    let failed = false;
    const context = {FS: {syncfs(populate, done) {
        assert.equal(populate, false);
        if (failed) throw Error("denied");
        queue.push(done);
    }}};
    if (original) {
        const library = {};
        Object.assign(context, {mergeInto: Object.assign, LibraryManager: {library}});
        runInNewContext(reference, context);
        Object.assign(context, {KTMStorage: library.$KTMStorage, KTMStorageRun: library.$KTMStorageRun});
    }
    const start = () => original ? context.LibraryManager.library.KTM_StorageFlush() : runInNewContext(begin, context);
    const check = (id, expired=0) => original ? context.LibraryManager.library.KTM_StorageStatus(id) :
        runInNewContext(read.replace("%d",id).replace("%d",expired), context);
    const a = start(), b = start(), c = start();
    assert.equal(queue.length, 1);
    const states = [check(a),check(b),check(c)];
    const first = queue.shift();
    first(null);
    assert.equal(queue.length, 1);
    states.push(check(a),check(a),check(b),check(c));
    queue.shift()(Error("quota"));
    states.push(check(b),check(c),check(-1));
    failed = true;
    states.push(check(start()));
    failed = false;
    const retry = start();
    queue.shift()(null);
    states.push(check(retry));
    if (!original) {
        context.FS.syncFSRequests = 1;
        const blocked = start();
        assert.equal(queue.length, 0);
        assert.equal(check(blocked), 0);
        context.FS.syncFSRequests = 0;
        assert.equal(check(blocked), 0);
        assert.equal(queue.length, 1);
        queue.shift()(null);
        assert.equal(check(blocked), 1);
        const timeout = start(), expired = start(), next = start();
        assert.equal(check(timeout,1),-1);
        assert.equal(check(expired,1),-1);
        const late = queue.shift();
        late(null);
        late(null);
        assert.equal(check(timeout),-1);
        assert.equal(queue.length,1);
        assert.equal(check(next),0);
        queue.shift()(null);
        assert.equal(check(next,1),1);
        assert.equal(runInNewContext(begin, {}),-1);
    }
    return states;
}
const expected = probe(true);
assert.deepEqual(expected,[0,0,0,1,-1,0,0,-1,-1,-1,-1,1]);
assert.deepEqual(probe(false),expected);
console.log("PASS original JS flush queue, coalescing, failure, duplicate reads, retry and late callbacks");
