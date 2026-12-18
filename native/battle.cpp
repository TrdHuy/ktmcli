#include <ktmcore/gameplay/targeting.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace {
using namespace godot;
using std::int64_t;
namespace game = ktmcore::gameplay;

game::Position point(Vector2 value) {
    return {value.x, value.y};
}

game::TargetRules read_rules(const Dictionary& data) {
    Dictionary config = data.get("auto_config",Dictionary());
    Dictionary prefs = config.get(1,Dictionary());
    Dictionary farm = config.get(3,Dictionary());
    return {prefs.get(10,false),prefs.get(9,false),
            farm.get(7,false),farm.get(6,false)};
}

std::vector<game::Monster> read_monsters(const Dictionary& data) {
    std::vector<game::Monster> monsters;
    Dictionary units = data.get("monsters",Dictionary());
    Dictionary live = data.get("creatures",Dictionary());
    const Array keys = data.has("monster_slots") ? Array(data["monster_slots"]) : units.keys();
    monsters.reserve(keys.size());
    for (int i = 0; i < keys.size(); ++i) {
        if (keys[i].get_type() != Variant::INT || !units.has(keys[i])) continue;
        const int64_t id = keys[i];
        if (units[id].get_type() == Variant::NIL) {
            if (monsters.empty()) return {};
            continue;
        }
        Dictionary row = units[id];
        if (row.is_empty()) continue;
        auto& mob = monsters.emplace_back();
        mob.id = id;
        mob.hp = row.get(9,0);
        mob.code = row.get(11,0);
        mob.camp = row.get(12,-1);
        mob.type = row.get(17,0);
        if (live.has(id)) {
            Dictionary actor = live[id];
            mob.live = point(actor["point"]);
        } else {
            mob.point = {float(row.get(6,0)),float(row.get(7,0))};
        }
    }
    return monsters;
}

// Keep the timer fields on the actor. Movement, map entry and manual skill
// cancellation can reset them independently of the next server confirmation.
class KtmBattle : public RefCounted {
    GDCLASS(KtmBattle, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("hunt_step","state","data","hero","now","code","done","monster",
                                      "busy","moving","radius","replace"), &KtmBattle::hunt_step);
        ClassDB::bind_method(D_METHOD("ready","now","regular","independent","speed"), &KtmBattle::ready);
        ClassDB::bind_method(D_METHOD("confirm","skill","now","attack","cast","regular","independent","end"),
                             &KtmBattle::confirm);
        ClassDB::bind_method(D_METHOD("distance_order","distances"),&KtmBattle::distance_order);
        ClassDB::bind_method(D_METHOD("search","data","players","hero","element","radius","pk",
                                      "only_players","code","exclude","skip"), &KtmBattle::search);
    }
public:
    // Indexes of the rows in reference List.Sort order by truncated distance.
    PackedInt64Array distance_order(const PackedFloat64Array& distances) const {
        std::vector<double> values(distances.ptr(),distances.ptr()+distances.size());
        PackedInt64Array result;
        for (auto index:ktmcore::gameplay::distance_order(values)) result.append(int64_t(index));
        return result;
    }
    // A hunt belongs to a field, not the shared extension. Rehydrate the
    // snapshot so movement failures, cancellations and map changes win.
    Dictionary hunt_step(Dictionary state, const Dictionary& data, Vector2 hero, int64_t now, int code,
                         bool done, bool monster, bool busy, bool moving, int radius, bool replace) const {
        game::Hunt hunt;
        hunt.next_attack = state["next_attack"];
        hunt.report_at = state["report_at"];
        hunt.assigned = state["assigned"];
        hunt.failed = state["failed"];
        hunt.changed = state["changed"];
        hunt.hp = state["hp"];
        hunt.stationary = state["stationary"];
        Vector2 previous = state["previous"];
        if (previous.is_finite()) hunt.previous = point(previous);
        Dictionary ignored = state["ignored"];
        auto keys = ignored.keys();
        for (int i = 0; i < keys.size(); ++i) hunt.ignored.insert(int64_t(keys[i]));
        hunt.diagnostics = [&](game::Recovery r) {
            state["recovery"] = Array::make(r.target,r.previous_hp,r.current_hp,r.elapsed,
                                             r.loops,r.moving,r.timeout,r.blocked);
        };
        std::vector<game::Monster> monsters;
        if (replace || (!done && hunt.report_at < 0 && !busy && now >= hunt.next_attack && monster))
            monsters = read_monsters(data);
        game::Population scene{monsters,{},point(hero),data.get("camp",0),0,false,read_rules(data)};
        Dictionary action;
        if (replace) {
            action["attack"] = hunt.replace_target(now,scene,code);
        } else {
            auto result = hunt.tick(now,done,monster,code,scene,busy,moving,radius);
            if (result.stop) action["stop"] = true;
            if (result.report) action["report"] = true;
            if (result.attack >= 0) action["attack"] = result.attack;
        }
        state["next_attack"] = hunt.next_attack;
        state["report_at"] = hunt.report_at;
        state["assigned"] = hunt.assigned;
        state["failed"] = hunt.failed;
        state["changed"] = hunt.changed;
        state["hp"] = hunt.hp;
        state["stationary"] = hunt.stationary;
        if (hunt.previous) state["previous"] = Vector2(hunt.previous->x,hunt.previous->y);
        else state["previous"] = Vector2(INFINITY,INFINITY);
        ignored.clear();
        for (auto id : hunt.ignored) ignored[id] = true;
        return action;
    }
    bool ready(int64_t now, int64_t regular, int64_t independent, int speed) const {
        game::SkillTiming timing;
        timing.regular = regular;
        timing.independent = independent;
        timing.speed = speed;
        return timing.ready(now);
    }
    Array confirm(const Dictionary& skill, int64_t now, int attack, int cast, int64_t regular,
                  int64_t independent, int64_t end) const {
        game::SkillTiming timing;
        timing.regular = regular;
        timing.independent = independent;
        timing.action_end = end;
        timing.update(attack,cast);
        timing.confirm({skill.get("CastActionID",0), skill.get("IsPhysical",true),
                        skill.get("FixedAttackActionCount",-1),
                        skill.get("IsSkillNoAddAttackSpeedCooldown",false)}, now);
        return Array::make(timing.regular,timing.independent,timing.action_end);
    }
    int64_t search(const Dictionary& data, const Array& players, Vector2 hero, int element,
                   int radius, bool pk, bool only_players, int code, const Dictionary& exclude,
                   int64_t skip) const {
        auto monsters = read_monsters(data);
        auto rules = read_rules(data);
        // Player relations come from the host's current duel and team state.
        std::vector<game::Player> peers;
        peers.reserve(players.size());
        for (int i = 0; i < players.size(); ++i) {
            Array actor = players[i];
            if (actor.size() != 4) continue;
            peers.push_back({actor[0],actor[1],point(actor[2]),actor[3],false,true,true,true});
        }
        game::Exclusions ignored;
        auto keys = exclude.keys();
        for (int i = 0; i < keys.size(); ++i) ignored.insert(int64_t(keys[i]));
        game::Population scene{monsters,peers,point(hero),data.get("camp",0),element,!peers.empty(),rules};
        return game::AutoTarget::search(scene,radius,pk,only_players,code,ignored,skip);
    }
};
} // namespace

void register_battle() { ClassDB::register_class<KtmBattle>(); }
