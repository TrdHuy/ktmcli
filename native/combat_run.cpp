#include <algorithm>
#include "message.hpp"
#include "spellbook.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <ktmcore/gameplay/targeting.hpp>
#include <ktmcore/gameplay/tasks.hpp>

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
        ClassDB::bind_method(D_METHOD("intervals"),&KtmAid::intervals);
    }
public:
    // The combat durations in milliseconds, by their GDScript names.
    Dictionary intervals() const {
        namespace ms = game::interval_ms;
        Dictionary result;
        result["LOOP"]=ms::loop;
        result["MISS"]=ms::miss;
        result["BUFF"]=ms::buff;
        result["HEAL"]=ms::heal;
        result["MEDICINE"]=ms::medicine;
        result["FOOD"]=ms::food;
        result["WINE"]=ms::wine;
        result["MISSING"]=ms::missing;
        result["DROP"]=ms::drop;
        result["CLEAR_DROPS"]=ms::clear_drops;
        result["CAMP"]=ms::camp;
        result["INVITE"]=ms::invite;
        return result;
    }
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
// Monsters as [id, x, y, hp, camp, type, live point or null]: the row's own
// point, and the drawn creature's point when it has one.
std::vector<game::Monster> monsters(const Array& rows) {
    std::vector<game::Monster> result;
    result.reserve(rows.size());
    for (int i=0; i<rows.size(); ++i) {
        const Array row=rows[i];
        auto& mob=result.emplace_back();
        mob.id=int64_t(row[0]);
        mob.point={float(double(row[1])),float(double(row[2]))};
        mob.hp=int64_t(row[3]);
        mob.camp=int(int64_t(row[4]));
        mob.type=int(int64_t(row[5]));
        if (row[6].get_type()!=Variant::NIL) mob.live=position(row[6]);
    }
    return result;
}
// Players as [id, point, nearby, alive, attackable] from the relation layer.
std::vector<game::Player> players(const Array& rows) {
    std::vector<game::Player> result;
    result.reserve(rows.size());
    for (int i=0; i<rows.size(); ++i) {
        const Array row=rows[i];
        game::Player player{};
        player.id=int64_t(row[0]);
        player.point=position(row[1]);
        player.nearby=row[2];
        player.alive=row[3];
        player.attackable=row[4];
        result.push_back(player);
    }
    return result;
}
Dictionary aim(const game::Aim& target) {
    Dictionary result;
    result["id"]=target.id;
    if (target.id!=-1) result["point"]=Vector2(target.point.x,target.point.y);
    return result;
}

// Skill casts and their targets, kept by the host as {directional, waiting,
// selected, pending, chasing, radius}; each call loads and returns it.
class KtmCasting : public RefCounted {
    GDCLASS(KtmCasting,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("reset","state"),&KtmCasting::reset);
        ClassDB::bind_method(D_METHOD("resolve","state","code"),&KtmCasting::resolve);
        ClassDB::bind_method(D_METHOD("closest","state","monsters","camp","hero"),&KtmCasting::closest);
        ClassDB::bind_method(D_METHOD("choose_target","state","type","target","monsters","players","hero","camp",
                                      "allowed","training","find_nearest"),&KtmCasting::choose_target);
        ClassDB::bind_method(D_METHOD("prepare","state","id","book","school","learned","bars","clock","monsters",
                                      "hero","camp","direction","again","stall","ally","peer","ignore_target"),
                             &KtmCasting::prepare);
    }
public:
    static game::Casting load(const Dictionary& state) {
        game::Casting cast;
        cast.directional=state["directional"];
        cast.waiting=state["waiting"];
        cast.selected=int64_t(state["selected"]);
        cast.pending=int(int64_t(state["pending"]));
        cast.chasing=int(int64_t(state["chasing"]));
        cast.radius=int(int64_t(state["radius"]));
        return cast;
    }
    static Dictionary save(const game::Casting& cast) {
        Dictionary state;
        state["directional"]=cast.directional;
        state["waiting"]=cast.waiting;
        state["selected"]=cast.selected;
        state["pending"]=cast.pending;
        state["chasing"]=cast.chasing;
        state["radius"]=cast.radius;
        return state;
    }
public:
    Dictionary reset(const Dictionary& state) const {
        auto cast=load(state);
        cast.reset();
        return save(cast);
    }
    // {state, message}
    Dictionary resolve(const Dictionary& state,int64_t code) const {
        auto cast=load(state);
        Dictionary result;
        result["message"]=String::utf8(cast.resolve(int(code)).c_str());
        result["state"]=save(cast);
        return result;
    }
    int64_t closest(const Dictionary& state,const Array& rows,int64_t camp,const Vector2& hero) const {
        auto mobs=monsters(rows);
        game::Population scene{mobs,{},position(hero),int(camp),0,false,{}};
        return load(state).closest(scene);
    }
    // {id: -1} or {id, point}
    Dictionary choose_target(const Dictionary& state,int64_t type,const String& target,const Array& mob_rows,
                             const Array& player_rows,const Vector2& hero,int64_t camp,bool allowed,bool training,
                             bool find_nearest) const {
        game::Skill skill;
        skill.type=int(type);
        skill.target=utf8(target);
        auto mobs=monsters(mob_rows);
        auto people=players(player_rows);
        game::Population scene{mobs,people,position(hero),int(camp),0,allowed,{}};
        return aim(load(state).choose_target(skill,scene,training,find_nearest));
    }
    // {state, warning} | {state, approach, stop} | {state, skill, direction, target, point} | {state}
    Dictionary prepare(const Dictionary& state,int64_t id,const Variant& book,const Array& kind,const Variant& rows,
                       const Array& values,int64_t clock,const Array& mob_rows,const Vector2& hero,int64_t camp,
                       int64_t direction,bool again,bool stall,int64_t ally,const Variant& peer,bool ignore_target) const {
        auto cast=load(state);
        Dictionary result;
        if (const auto* spells=spells_from(book)) {
            auto known=learned(rows);
            game::CombatSkills data{*spells,school(kind),known,rows.get_type()==Variant::ARRAY,bars(values),clock};
            auto mobs=monsters(mob_rows);
            game::Population scene{mobs,{},position(hero),int(camp),0,false,{}};
            std::optional<game::Aim> other;
            if (peer.get_type()==Variant::ARRAY) {
                const Array row=peer;
                other=game::Aim{int64_t(row[0]),position(row[1])};
            }
            auto out=cast.prepare(int(id),data,scene,int(direction),again,stall,ally,other,ignore_target);
            if (!out.warning.empty()) result["warning"]=String::utf8(out.warning.c_str());
            else if (out.approach) {
                result["approach"]=Vector2(out.approach->x,out.approach->y);
                result["stop"]=out.stop;
            } else if (out.skill) {
                result["skill"]=out.skill;
                result["direction"]=out.direction;
                result["target"]=out.target;
                result["point"]=Vector2i(out.point.x,out.point.y);
            }
        }
        result["state"]=save(cast);
        return result;
    }
};
std::vector<int> int_list(const Variant& value,std::size_t limit=SIZE_MAX) {
    std::vector<int> result;
    if (value.get_type()!=Variant::ARRAY) return result;
    const Array ids=value;
    for (int i=0; i<ids.size() && std::size_t(i)<limit; ++i) result.push_back(int(int64_t(ids[i])));
    return result;
}
template <class List> Array ids_of(const List& list) {
    Array result;
    for (auto& entry:list) result.append(entry.id);
    return result;
}
template <class Map> Array sorted_keys(const Map& map) {
    std::vector<std::int64_t> keys;
    for (auto& entry:map) keys.push_back(entry.first);
    std::ranges::sort(keys);
    Array result;
    for (auto key:keys) result.append(key);
    return result;
}

// Skill and medicine pickers for automatic fighting, from ktmcore
// gameplay/spells. Results are ids; names and icons are added by the host.
class KtmAutomation : public RefCounted {
    GDCLASS(KtmAutomation,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("crystal_level","id"),&KtmAutomation::crystal_level);
        ClassDB::bind_method(D_METHOD("crystal_allowed","id","minimum"),&KtmAutomation::crystal_allowed);
        ClassDB::bind_method(D_METHOD("selections","ids","learned","book"),&KtmAutomation::selections);
        ClassDB::bind_method(D_METHOD("applied","ids","book"),&KtmAutomation::applied);
        ClassDB::bind_method(D_METHOD("choices","learned","book","school","items","directory","goods","saved"),
                             &KtmAutomation::choices);
    }
public:
    int64_t crystal_level(int64_t id) const { return game::automation::crystal_level(id); }
    bool crystal_allowed(int64_t id,int64_t minimum) const { return game::automation::crystal_allowed(id,int(minimum)); }
    Array selections(const Variant& ids,const Variant& rows,const Variant& book) const {
        Array result;
        const auto* spells=spells_from(book);
        if (!spells) return result;
        auto known=learned(rows);
        for (auto id:game::automation::selections(int_list(ids),known,*spells)) result.append(id);
        return result;
    }
    Array applied(const Variant& ids,const Variant& book) const {
        Array result;
        const auto* spells=spells_from(book);
        if (!spells) return result;
        for (auto id:game::automation::applied(int_list(ids,5),*spells)) result.append(id);
        return result;
    }
    // items: known item ids; directory: [[id, hp, mp]] in directory order; goods: [[db, id, count, binding]];
    // saved: [training, duel, hp id, mp id] or null.
    // {skills, hp, mp, saved_skills, saved_hp, saved_mp} as id lists.
    Dictionary choices(const Variant& rows,const Variant& book,const Array& kind,const Array& items,
                       const Array& directory,const Array& stock,const Variant& saved) const {
        Dictionary result;
        const auto* spells=spells_from(book);
        if (!spells) return result;
        auto known=learned(rows);
        game::Products products;
        for (int i=0; i<items.size(); ++i) products.try_emplace(int64_t(items[i]));
        std::vector<game::MedicineChoice> list;
        for (int i=0; i<directory.size(); ++i) {
            const Array row=directory[i];
            list.push_back({int64_t(row[0]),bool(row[1]),bool(row[2])});
        }
        std::vector<ktmcore::protocol::Item> goods;
        for (int i=0; i<stock.size(); ++i) {
            if (stock[i].get_type()!=Variant::ARRAY) continue;
            const Array row=stock[i];
            if (row.size()<4) continue;
            ktmcore::protocol::Item item{};
            item.db=row[0];
            item.id=row[1];
            item.count=row[2];
            item.binding=row[3];
            goods.push_back(item);
        }
        std::optional<game::SavedChoices> previous;
        if (saved.get_type()==Variant::ARRAY) {
            const Array row=saved;
            previous=game::SavedChoices{int_list(row[0]),int_list(row[1]),int64_t(row[2]),int64_t(row[3])};
        }
        auto picker=game::automation::choices(known,*spells,school(kind),products,list,goods,previous ? &*previous : nullptr);
        result["skills"]=ids_of(picker.skills);
        result["hp"]=ids_of(picker.hp);
        result["mp"]=ids_of(picker.mp);
        result["saved_skills"]=sorted_keys(picker.saved_skills);
        result["saved_hp"]=sorted_keys(picker.saved_hp);
        result["saved_mp"]=sorted_keys(picker.saved_mp);
        return result;
    }
};
} // namespace

// The quest cast keeps one quest, template, monster and skill beside the
// casting fields. Each step loads the host state and returns the new one.
class KtmQuestCasting : public RefCounted {
    GDCLASS(KtmQuestCasting,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("queue_quest","state","task","template","unit","id"),&KtmQuestCasting::queue_quest);
        ClassDB::bind_method(D_METHOD("stop_quest","state"),&KtmQuestCasting::stop_quest);
        ClassDB::bind_method(D_METHOD("reset","state"),&KtmQuestCasting::reset);
        ClassDB::bind_method(D_METHOD("cancel_input","state"),&KtmQuestCasting::cancel_input);
        ClassDB::bind_method(D_METHOD("valid_quest","state","task","goal","monster","code","camp","active","definitions"),
                             &KtmQuestCasting::valid_quest);
    }
    static game::QuestCasting load(const Dictionary& state) {
        game::QuestCasting cast;
        static_cast<game::Casting&>(cast)=KtmCasting::load(state);
        cast.quest=int(int64_t(state["quest"]));
        cast.monster=int64_t(state["monster"]);
        cast.code=int(int64_t(state["code"]));
        cast.skill_id=int(int64_t(state["skill_id"]));
        return cast;
    }
    static Dictionary save(const game::QuestCasting& cast) {
        Dictionary state=KtmCasting::save(cast);
        state["quest"]=cast.quest;
        state["monster"]=cast.monster;
        state["code"]=cast.code;
        state["skill_id"]=cast.skill_id;
        return state;
    }
public:
    Dictionary queue_quest(const Dictionary& state,int64_t task,int64_t code,int64_t unit,int64_t id) const {
        auto cast=load(state);
        cast.queue_quest(int(task),int(code),unit,int(id));
        return save(cast);
    }
    Dictionary stop_quest(const Dictionary& state) const {
        auto cast=load(state);
        cast.stop_quest();
        return save(cast);
    }
    Dictionary reset(const Dictionary& state) const {
        auto cast=load(state);
        cast.reset();
        return save(cast);
    }
    Dictionary cancel_input(const Dictionary& state) const {
        auto cast=load(state);
        cast.cancel_input();
        return save(cast);
    }
    // goal: {type, id, db?}; monster: the tracked monster as a casting row, or
    // empty; code: its template or null; active: the task rows {1: db, 2: id,
    // 3: progress}; definitions: the task table keyed by id as text.
    bool valid_quest(const Dictionary& state,int64_t task,const Dictionary& goal,const Array& monster,
                     const Variant& code,int64_t camp,const Array& active,const Dictionary& definitions) const {
        auto cast=load(state);
        game::Goal target;
        if (String(goal.get("type",""))=="monster") target.type=game::Goal::monster;
        const Variant id=goal.get("id",Variant());
        if (id.get_type()!=Variant::INT) return false;
        target.id=int(int64_t(id));
        if (goal.has("db")) target.db=int64_t(goal["db"]);
        std::vector<game::Monster> units;
        if (!monster.is_empty() && code.get_type()==Variant::INT) {
            Array rows;
            rows.append(monster);
            units=monsters(rows);
            units[0].code=int(int64_t(code));
        }
        std::vector<game::ActiveTask> tasks;
        std::vector<game::Task> rows;
        for (int i=0; i<active.size(); ++i) {
            if (active[i].get_type()!=Variant::DICTIONARY) continue;
            const Dictionary row=active[i];
            game::ActiveTask entry;
            entry.db=int64_t(row.get(1,-1));
            entry.id=int(int64_t(row.get(2,0)));
            entry.progress=int(int64_t(row.get(3,0)));
            tasks.push_back(entry);
            const String key=String::num_int64(entry.id);
            if (entry.id!=cast.quest || !definitions.has(key) || definitions[key].get_type()!=Variant::DICTIONARY) continue;
            const Dictionary record=definitions[key];
            game::Task definition;
            definition.id=entry.id;
            definition.kind=int(int64_t(record.get("TargetType",-1)));
            definition.count=int(int64_t(record.get("TargetNum",0)));
            rows.push_back(definition);
        }
        game::Tasks book;
        book.start(rows,tasks,{});
        game::Population scene{units,{},{},int(camp),0,false,{}};
        return cast.valid_quest(int(task),target,book,scene);
    }
};

void register_combat_run() {
    ClassDB::register_class<KtmAutomation>();
    ClassDB::register_class<KtmAid>();
    ClassDB::register_class<KtmCombatRun>();
    ClassDB::register_class<KtmCasting>();
    ClassDB::register_class<KtmQuestCasting>();
}
