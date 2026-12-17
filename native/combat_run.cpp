#include "message.hpp"
#include "spellbook.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <ktmcore/gameplay/combat_run.hpp>

// Support casts (heal, revive, self buffs) from ktmcore gameplay/combat_run.
// Skills come from a KtmSpellBook; learned rows are the session's rows.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::gameplay;

game::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }

// school: [faction, route, weapon category or null, equipped]
game::School school(const Array& row) {
    game::School result;
    result.faction=int(int64_t(row[0]));
    result.route=int(int64_t(row[1]));
    if (row[2].get_type()!=Variant::NIL) result.category=int(int64_t(row[2]));
    result.equipped=row[3];
    return result;
}
std::vector<game::Learned> learned(const Variant& value) {
    std::vector<game::Learned> result;
    if (value.get_type()!=Variant::ARRAY) return result;
    const Array rows=value;
    for (int i=0; i<rows.size(); ++i) {
        const Dictionary row=rows[i];
        result.push_back({int(int64_t(row.get(2,0))),int(int64_t(row.get(3,0))),int(int64_t(row.get(6,0))),
                          int64_t(row.get(4,0)),int64_t(row.get(5,0)),bool(row.get(7,false))});
    }
    return result;
}
std::array<std::int64_t,3> bars(const Array& values) {
    std::array<std::int64_t,3> result{};
    for (int i=0; i<3 && i<values.size(); ++i) result[i]=int64_t(values[i]);
    return result;
}
std::unordered_set<int> ids(const Array& list) {
    std::unordered_set<int> result;
    for (int i=0; i<list.size(); ++i) result.insert(int(int64_t(list[i])));
    return result;
}

class KtmAid : public RefCounted {
    GDCLASS(KtmAid,RefCounted)
    game::Aid aid;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("select","now","book","school","learned","bars","clock","party","ready","pk_enemy"),
                             &KtmAid::select);
    }
public:
    // party: {role, grouped, heal, revive, threshold, maximum, hero, members: [[id, hp, max, name]],
    //  players: [[id, point, hp, dead or null]], effects: [ids], server_effects: [ids] or null} or null.
    // {cast: [id, target] or null, notices, healer_at, positive_at}
    Dictionary select(int64_t now,const Variant& book,const Array& kind,const Variant& rows,const Array& values,
                      int64_t clock,const Variant& party,bool ready,bool pk_enemy) {
        Dictionary result;
        const auto* spells=spells_from(book);
        if (!spells) return result;
        auto known=learned(rows);
        game::CombatSkills data{*spells,school(kind),known,rows.get_type()==Variant::ARRAY,bars(values),clock};
        std::optional<game::Healing> healing;
        if (party.get_type()==Variant::DICTIONARY) {
            const Dictionary info=party;
            auto& h=healing.emplace();
            h.role=int64_t(info["role"]);
            h.grouped=info["grouped"];
            h.heal=info["heal"];
            h.revive=info["revive"];
            h.threshold=int(int64_t(info["threshold"]));
            h.maximum=int64_t(info["maximum"]);
            h.hero=position(info["hero"]);
            const Array members=info["members"];
            for (int i=0; i<members.size(); ++i) {
                const Array row=members[i];
                h.members.push_back({int64_t(row[0]),int64_t(row[1]),int64_t(row[2]),utf8(row[3])});
            }
            const Array players=info["players"];
            for (int i=0; i<players.size(); ++i) {
                const Array row=players[i];
                game::PatientState state{position(row[1]),int64_t(row[2]),{}};
                if (row[3].get_type()!=Variant::NIL) state.dead=bool(row[3]);
                h.players.insert_or_assign(int64_t(row[0]),state);
            }
            h.effects=ids(info["effects"]);
            if (info["server_effects"].get_type()==Variant::ARRAY) h.server_effects=ids(info["server_effects"]);
        }
        auto cast=aid.select(now,data,healing ? &*healing : nullptr,ready,pk_enemy);
        Array notices;
        for (auto& text:aid.drain()) notices.append(String::utf8(text.c_str()));
        result["cast"]=cast ? Variant(Array::make(cast->id,cast->target)) : Variant();
        result["notices"]=notices;
        result["healer_at"]=aid.healer_at();
        result["positive_at"]=aid.positive_at();
        return result;
    }
};
// The combat run kept by the host: {mode, training, region, origin, radius_check, return_at,
// pause_until, priority: {id: uses}, slots: {false: [ids], true: [ids]}, fallback, chosen}.
// Each call loads it, runs one core step and returns the new state.
class KtmCombatRun : public RefCounted {
    GDCLASS(KtmCombatRun,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("reset","state"),&KtmCombatRun::reset);
        ClassDB::bind_method(D_METHOD("start","state","fight","map","point","now"),&KtmCombatRun::start);
        ClassDB::bind_method(D_METHOD("configure","state","train","duel","book","school","learned"),&KtmCombatRun::configure);
        ClassDB::bind_method(D_METHOD("select","state","pk","main","book","school","learned","bars","clock","combo"),
                             &KtmCombatRun::select);
        ClassDB::bind_method(D_METHOD("used","state"),&KtmCombatRun::used);
        ClassDB::bind_method(D_METHOD("before_attack","state","now","horse","has_target","position","radius"),
                             &KtmCombatRun::before_attack);
        ClassDB::bind_method(D_METHOD("resume","state","now","fight","map","idle"),&KtmCombatRun::resume);
    }
    static game::CombatRun load(const Dictionary& state) {
        game::CombatRun run;
        run.mode=int(int64_t(state["mode"]));
        run.training=state["training"];
        run.region=int(int64_t(state["region"]));
        run.origin=position(state["origin"]);
        run.radius_check=state["radius_check"];
        run.return_at=state["return_at"];
        run.pause_until=state["pause_until"];
        run.fallback=int(int64_t(state["fallback"]));
        run.chosen=int(int64_t(state["chosen"]));
        std::unordered_map<int,std::uint64_t> priority;
        const Dictionary uses=state["priority"];
        const Array keys=uses.keys();
        for (int i=0; i<keys.size(); ++i) priority[int(int64_t(keys[i]))]=uint64_t(int64_t(uses[keys[i]]));
        std::array<std::vector<int>,2> slots;
        const Dictionary lists=state["slots"];
        for (int pk=0; pk<2; ++pk) {
            const Array ids=lists.get(bool(pk),Array());
            for (int i=0; i<ids.size(); ++i) slots[pk].push_back(int(int64_t(ids[i])));
        }
        run.restore(std::move(priority),std::move(slots));
        return run;
    }
    static Dictionary save(const game::CombatRun& run) {
        Dictionary state;
        state["mode"]=run.mode;
        state["training"]=run.training;
        state["region"]=run.region;
        state["origin"]=Vector2(run.origin.x,run.origin.y);
        state["radius_check"]=run.radius_check;
        state["return_at"]=run.return_at;
        state["pause_until"]=run.pause_until;
        state["fallback"]=run.fallback;
        state["chosen"]=run.chosen;
        Dictionary priority,slots;
        for (auto& [id,uses]:run.priority()) priority[id]=int64_t(uses);
        for (int pk=0; pk<2; ++pk) {
            Array ids;
            for (auto id:run.slots()[pk]) ids.append(id);
            slots[bool(pk)]=ids;
        }
        state["priority"]=priority;
        state["slots"]=slots;
        return state;
    }
    static Dictionary step(const game::BeforeAttack& out,const game::CombatRun& run) {
        Dictionary result;
        result["state"]=save(run);
        if (out.wait) result["wait"]=true;
        if (out.dismount) result["dismount"]=true;
        if (out.centre) {
            result["centre"]=Vector2(float(out.centre->x),float(out.centre->y));
            result["notice"]=String::utf8(out.notice.c_str());
        }
        return result;
    }
    static std::vector<int> list(const Array& ids) {
        std::vector<int> result;
        for (int i=0; i<ids.size(); ++i) result.push_back(int(int64_t(ids[i])));
        return result;
    }
public:
    Dictionary reset(const Dictionary& state) const {
        auto run=load(state);
        run.reset();
        return save(run);
    }
    Dictionary start(const Dictionary& state,int64_t fight,int64_t map,const Vector2& point,int64_t now) const {
        auto run=load(state);
        run.start(int(fight),int(map),position(point),now);
        return save(run);
    }
    Dictionary configure(const Dictionary& state,const Array& train,const Array& duel,const Variant& book,
                         const Array& kind,const Variant& rows) const {
        auto run=load(state);
        if (const auto* spells=spells_from(book)) {
            auto known=learned(rows);
            game::CombatSkills data{*spells,school(kind),known,rows.get_type()==Variant::ARRAY,{},0};
            run.configure(list(train),list(duel),data);
        }
        return save(run);
    }
    // {state, skill}
    Dictionary select(const Dictionary& state,bool pk,int64_t main,const Variant& book,const Array& kind,
                      const Variant& rows,const Array& values,int64_t clock,bool combo) const {
        auto run=load(state);
        Dictionary result;
        if (const auto* spells=spells_from(book)) {
            auto known=learned(rows);
            game::CombatSkills data{*spells,school(kind),known,rows.get_type()==Variant::ARRAY,bars(values),clock};
            result["skill"]=run.select(pk,int(main),data,combo);
        }
        result["state"]=save(run);
        return result;
    }
    Dictionary used(const Dictionary& state) const {
        auto run=load(state);
        run.used();
        return save(run);
    }
    // {state, wait, dismount}
    Dictionary before_attack(const Dictionary& state,int64_t now,bool horse,bool has_target,const Vector2& point,
                             const Variant& radius) const {
        auto run=load(state);
        std::optional<double> limit;
        if (radius.get_type()!=Variant::NIL) limit=double(radius);
        auto out=run.before_attack(now,horse,has_target,position(point),limit);
        return step(out,run);
    }
    // {state, wait, centre, notice}
    Dictionary resume(const Dictionary& state,int64_t now,int64_t fight,int64_t map,bool idle) const {
        auto run=load(state);
        auto out=run.resume(now,int(fight),int(map),idle);
        return step(out,run);
    }
};
} // namespace

void register_combat_run() {
    ClassDB::register_class<KtmAid>();
    ClassDB::register_class<KtmCombatRun>();
}
