#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/population.hpp>

// Scene queues run in step with the host. The host keeps the full rows
// (names, buffs, gear, task marks); each record here carries only the fields
// a queue decision reads. Every call returns the decision for the host to apply.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace state = ktmcore::state;

state::Record record(std::initializer_list<std::pair<int,int64_t>> fields) {
    auto row=std::make_shared<state::Entity>();
    for (auto [key,value]:fields) row->set(key,value);
    return row;
}
Array ids(const state::Keys& keys) {
    Array result;
    for (auto id:keys) result.append(id);
    return result;
}
state::Arrival arrival(const Dictionary& reply) {
    const Variant path=reply.get(6,Variant());
    return {int64_t(reply.get(1,0)),int64_t(reply.get(2,0)),int64_t(reply.get(3,0)),int64_t(reply.get(4,0)),
            int64_t(reply.get(5,0)),path.get_type()==Variant::STRING ? utf8(path) : std::string(),
            int64_t(reply.get(7,0)),int64_t(reply.get(8,0)),int64_t(reply.get(9,0))};
}
Dictionary steering(const std::optional<state::Steering>& value) {
    Dictionary result;
    if (!value) return result;
    result["action"]=value->action;
    result["moving"]=value->moving;
    result["walk"]=value->walk;
    result["dead"]=value->dead;
    return result;
}

// Other players and bots: one spawn every fifth frame, bot corpses leave after 3 s.
class KtmRoleQueue : public RefCounted {
    GDCLASS(KtmRoleQueue,RefCounted)
    state::RoleQueue queue;
    std::map<int64_t,state::Record> actors;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmRoleQueue::clear);
        ClassDB::bind_method(D_METHOD("push","id"),&KtmRoleQueue::push);
        ClassDB::bind_method(D_METHOD("remove","id"),&KtmRoleQueue::remove);
        ClassDB::bind_method(D_METHOD("bot_death","id","now"),&KtmRoleQueue::bot_death);
        ClassDB::bind_method(D_METHOD("advance","frame","now"),&KtmRoleQueue::advance);
        ClassDB::bind_method(D_METHOD("loaded","reply","known","player","stall","now"),&KtmRoleQueue::loaded);
        ClassDB::bind_method(D_METHOD("live"),&KtmRoleQueue::live);
    }
public:
    void clear() { queue=state::RoleQueue{}; actors.clear(); }
    void push(int64_t id) { queue.pending.push_back(record({{1,id}})); }
    void remove(int64_t id) { queue.remove(id); }
    void bot_death(int64_t id,int64_t now) { queue.bot_death(id,now); }
    // {"leave": [ids whose corpse expired], "consumed": a frame slot was used,
    //  "spawn": id or 0 when the slot held a cancelled arrival}
    Dictionary advance(int64_t frame,int64_t now) {
        const auto before=queue.pending.size();
        auto events=queue.advance(frame,now);
        Dictionary result;
        result["leave"]=ids(events.leave);
        result["consumed"]=queue.pending.size()<before;
        result["spawn"]=events.spawn ? events.spawn->number(1) : 0;
        return result;
    }
    // known: the host has the actor row. stall: a player's stall title is set.
    Dictionary loaded(const Dictionary& reply,bool known,bool player,bool stall,int64_t now) {
        state::Record actor;
        if (known) {
            actor=record({});
            if (stall) actor->fields.push_back({33,{std::string("stall")}});
        }
        return steering(queue.loaded(arrival(reply),actor,player,now));
    }
    Array live() const {
        state::Keys keys(queue.live.begin(),queue.live.end());
        return ids(keys);
    }
};

// Monsters: the network table is authoritative, scene actors appear in FIFO order.
class KtmMonsterQueue : public RefCounted {
    GDCLASS(KtmMonsterQueue,RefCounted)
    state::MonsterQueue queue;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmMonsterQueue::clear);
        ClassDB::bind_method(D_METHOD("receive","id","hp"),&KtmMonsterQueue::receive);
        ClassDB::bind_method(D_METHOD("depart","id"),&KtmMonsterQueue::depart);
        ClassDB::bind_method(D_METHOD("advance","frame","head_hp"),&KtmMonsterQueue::advance);
        ClassDB::bind_method(D_METHOD("loaded","reply","hp"),&KtmMonsterQueue::loaded);
        ClassDB::bind_method(D_METHOD("live"),&KtmMonsterQueue::live);
        ClassDB::bind_method(D_METHOD("pending_size"),&KtmMonsterQueue::pending_size);
    }
public:
    void clear() { queue=state::MonsterQueue{}; }
    void receive(int64_t id,int64_t hp) { queue.receive(record({{1,id},{9,hp}})); }
    void depart(int64_t id) { queue.depart(id); }
    // head_hp is the current life of the host's next pending row: combat may
    // change it between arrival and the frame slot. Returns [consumed, id or 0].
    Array advance(int64_t frame,int64_t head_hp) {
        if (!queue.pending.empty() && queue.pending.front()) queue.pending.front()->set(9,head_hp);
        const auto before=queue.pending.size();
        const auto id=queue.advance(frame);
        return Array::make(queue.pending.size()<before,id);
    }
    // hp is the current life of the live row, which revival may have replaced.
    Dictionary loaded(const Dictionary& reply,int64_t hp) {
        auto it=queue.live.find(int64_t(reply.get(1,0)));
        if (it!=queue.live.end()) it->second->set(9,hp);
        return steering(queue.loaded(arrival(reply)));
    }
    Array live() const { return ids(queue.order); }
    int64_t pending_size() const { return int64_t(queue.pending.size()); }
};

// Gathering points and dynamic areas: one per fifth frame, with a lifetime serial.
class KtmFieldObjects : public RefCounted {
    GDCLASS(KtmFieldObjects,RefCounted)
    state::FieldObjects queue;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmFieldObjects::clear);
        ClassDB::bind_method(D_METHOD("receive","id"),&KtmFieldObjects::receive);
        ClassDB::bind_method(D_METHOD("erase","id"),&KtmFieldObjects::erase);
        ClassDB::bind_method(D_METHOD("advance","frame"),&KtmFieldObjects::advance);
        ClassDB::bind_method(D_METHOD("live"),&KtmFieldObjects::live);
    }
public:
    void clear() { queue.clear(); }
    void receive(int64_t id) { queue.pending.push_back(record({{1,id}})); }
    bool erase(int64_t id) { return queue.erase(id); }
    // [] when nothing appears, else [id, serial].
    Array advance(int64_t frame) {
        auto before=queue.pending.empty() ? std::optional<int64_t>() : std::optional(queue.pending.front()->number(1));
        if (!queue.advance(frame)) return {};
        return Array::make(*before,queue.serial);
    }
    Array live() const { return ids(queue.order); }
};

// Dropped item packs: frame-slotted arrival, 60 s lifetime checked two keys
// per pass, and slot reuse that follows the most recently vacated position.
class KtmDrops : public RefCounted {
    GDCLASS(KtmDrops,RefCounted)
    state::Drops drops;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmDrops::clear);
        ClassDB::bind_method(D_METHOD("receive","id"),&KtmDrops::receive);
        ClassDB::bind_method(D_METHOD("remove","id"),&KtmDrops::remove);
        ClassDB::bind_method(D_METHOD("advance","frame","local_ms","server_delta"),&KtmDrops::advance);
        ClassDB::bind_method(D_METHOD("live"),&KtmDrops::live);
        ClassDB::bind_method(D_METHOD("slots"),&KtmDrops::slots);
    }
public:
    void clear() { drops=state::Drops{}; }
    void receive(int64_t id) { drops.pending.push_back(record({{2,id}})); }
    void remove(int64_t id) { drops.remove(id); }
    // {"consumed": a frame slot was used, "expired": [ids hidden by the lifetime pass]}
    Dictionary advance(int64_t frame,int64_t local_ms,int64_t server_delta) {
        const auto before=drops.pending.size();
        drops.advance(frame,local_ms,server_delta);
        Dictionary result;
        result["consumed"]=drops.pending.size()<before;
        result["expired"]=ids(drops.expired);
        return result;
    }
    Array live() const { return ids(drops.order); }
    // Render slots with null for a vacated position, like the host's packs.slots.
    Array slots() const {
        Array result;
        for (auto slot:drops.slot_ids()) result.append(slot ? Variant(*slot) : Variant());
        return result;
    }
};
} // namespace

void register_queues() {
    ClassDB::register_class<KtmRoleQueue>();
    ClassDB::register_class<KtmMonsterQueue>();
    ClassDB::register_class<KtmFieldObjects>();
    ClassDB::register_class<KtmDrops>();
}
