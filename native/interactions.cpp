#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <ktmcore/gameplay/interactions.hpp>

// Gathering, NPC shortcuts and quest residents from ktmcore
// gameplay/interactions. The scene writes these records directly, so each
// call loads the host's state, runs one core step and returns the new state.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::gameplay;

game::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }
Vector2 vector(game::Position point) { return {point.x,point.y}; }

// Residents as [id, code, point, name].
std::vector<game::Resident> residents(const Array& rows) {
    std::vector<game::Resident> result;
    result.reserve(rows.size());
    for (int i=0; i<rows.size(); ++i) {
        const Array row=rows[i];
        result.push_back({int64_t(row[0]),int(int64_t(row[1])),position(row[2]),row.size()>3 ? utf8(row[3]) : std::string()});
    }
    return result;
}
game::Navigation navigation(const Callable& walkable) {
    game::Navigation terrain;
    // No terrain: nothing is reachable, and the core then makes no walk.
    if (!walkable.is_valid()) return terrain;
    terrain.walkable=[walkable](game::Position point) { return bool(walkable.call(vector(point))); };
    return terrain;
}
void interaction(Dictionary& result,const game::Interaction& out) {
    if (out.wait) result["wait"]=true;
    if (!out.warning.empty()) result["warning"]=String::utf8(out.warning.c_str());
    if (out.npc) result["npc"]=*out.npc;
    if (out.approach) result["approach"]=*out.approach;
    if (out.collect) result["collect"]=*out.collect;
    if (out.selected) result["selected"]=*out.selected;
    if (out.goal) result["goal"]=vector(*out.goal);
    if (out.fallback) result["fallback"]=vector(*out.fallback);
    if (out.walk) result["walk"]=vector(*out.walk);
}

// {text, current, duration, next_click, resume_at, approach, quest}
class KtmGathering : public RefCounted {
    GDCLASS(KtmGathering,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("call_step","state","name","now"),&KtmGathering::call_step);
        ClassDB::bind_method(D_METHOD("pending_click","state"),&KtmGathering::pending_click);
        ClassDB::bind_method(D_METHOD("update","state","kind","duration","current","text","dt"),&KtmGathering::update);
        ClassDB::bind_method(D_METHOD("tick","state","now","code","hero","points","busy","walkable"),&KtmGathering::tick);
    }
    static game::Gathering load(const Dictionary& state) {
        game::Gathering gather;
        gather.text=utf8(state["text"]);
        gather.current=state["current"];
        gather.duration=state["duration"];
        gather.next_click=state["next_click"];
        gather.resume_at=state["resume_at"];
        gather.approach=int64_t(state["approach"]);
        gather.quest=state["quest"];
        return gather;
    }
    static Dictionary save(const game::Gathering& gather) {
        Dictionary state;
        state["text"]=String::utf8(gather.text.c_str());
        state["current"]=gather.current;
        state["duration"]=gather.duration;
        state["next_click"]=gather.next_click;
        state["resume_at"]=gather.resume_at;
        state["approach"]=gather.approach;
        state["quest"]=gather.quest;
        return state;
    }
public:
    // begin_quest, stop_quest, reset_progress or clear.
    Dictionary call_step(const Dictionary& state,const String& name,int64_t now) const {
        auto gather=load(state);
        if (name=="begin_quest") gather.begin_quest(now);
        else if (name=="stop_quest") gather.stop_quest();
        else if (name=="reset_progress") gather.reset_progress();
        else if (name=="clear") gather.clear();
        return save(gather);
    }
    bool pending_click(const Dictionary& state) const { return load(state).pending_click(); }
    // {state, progress: {text, percent} or absent}
    Dictionary update(const Dictionary& state,int64_t kind,double duration,double current,const String& text,double dt) const {
        auto gather=load(state);
        auto progress=gather.update({int(kind),duration,current,utf8(text)},dt);
        Dictionary result;
        if (progress) {
            Dictionary shown;
            shown["text"]=String::utf8(progress->text.c_str());
            shown["percent"]=progress->percent;
            result["progress"]=shown;
        }
        result["state"]=save(gather);
        return result;
    }
    // points: [id, code, point]. {state, warning | collect | walk}
    Dictionary tick(const Dictionary& state,int64_t now,int64_t code,const Vector2& hero,const Array& rows,bool busy,
                    const Callable& walkable) const {
        auto gather=load(state);
        auto points=residents(rows);
        auto out=gather.tick(now,int(code),position(hero),points,busy,navigation(walkable));
        Dictionary result;
        interaction(result,out);
        result["state"]=save(gather);
        return result;
    }
};
std::optional<game::Position> path_end(const Variant& value) {
    if (value.get_type()!=Variant::VECTOR2) return {};
    return position(value);
}

// {target: {id, name} or {}, generation, scan_at, approaching, destination}
class KtmNpcShortcut : public RefCounted {
    GDCLASS(KtmNpcShortcut,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("nearest","units","hero"),&KtmNpcShortcut::nearest);
        ClassDB::bind_method(D_METHOD("step","state","scene","walkable","now","clicked"),&KtmNpcShortcut::step);
        ClassDB::bind_method(D_METHOD("walked","state","id","path_end"),&KtmNpcShortcut::walked);
    }
    static game::NpcShortcut load(const Dictionary& state) {
        game::NpcShortcut shortcut;
        const Dictionary target=state["target"];
        if (!target.is_empty()) shortcut.target=game::Resident{int64_t(target["id"]),0,{},utf8(target["name"])};
        shortcut.generation=state["generation"];
        shortcut.scan_at=state["scan_at"];
        shortcut.approaching=int64_t(state["approaching"]);
        shortcut.destination=position(state["destination"]);
        return shortcut;
    }
    static Dictionary save(const game::NpcShortcut& shortcut) {
        Dictionary state,target;
        if (shortcut.target) {
            target["id"]=shortcut.target->id;
            target["name"]=String::utf8(shortcut.target->name.c_str());
        }
        state["target"]=target;
        state["generation"]=shortcut.generation;
        state["scan_at"]=shortcut.scan_at;
        state["approaching"]=shortcut.approaching;
        state["destination"]=vector(shortcut.destination);
        return state;
    }
public:
    // units: [id, code, point, name] in display order. {} or {id, name}
    Dictionary nearest(const Array& rows,const Vector2& hero) const {
        auto units=residents(rows);
        Dictionary result;
        if (auto found=game::NpcShortcut::nearest(units,position(hero))) {
            result["id"]=found->id;
            result["name"]=String::utf8(found->name.c_str());
        }
        return result;
    }
    // scene: {units, labels (displayed units, optional), generation, hero, intent, playing, online, frozen, selling, alive, flying,
    //  steer_allowed, striking, ready_to_move, action_allowed, path_end or null}.
    // {state, warning | selected [npc | walk]}
    Dictionary step(const Dictionary& state,const Dictionary& scene,const Callable& walkable,int64_t now,int64_t clicked) const {
        auto shortcut=load(state);
        auto units=residents(scene["units"]);
        std::vector<game::Resident> labels;
        game::InteractionState s;
        s.units=units;
        if (scene.has("labels")) {
            labels=residents(scene["labels"]);
            s.labels=labels;
        }
        s.generation=scene["generation"];
        s.hero=position(scene["hero"]);
        s.intent=position(scene["intent"]);
        s.playing=scene["playing"];
        s.online=scene["online"];
        s.frozen=scene["frozen"];
        s.selling=scene["selling"];
        s.alive=scene["alive"];
        s.flying=scene["flying"];
        s.steer_allowed=scene["steer_allowed"];
        s.striking=scene["striking"];
        s.ready_to_move=scene["ready_to_move"];
        s.action_allowed=scene["action_allowed"];
        s.path_end=path_end(scene["path_end"]);
        auto out=shortcut.step(s,navigation(walkable),now,clicked);
        Dictionary result;
        interaction(result,out);
        result["state"]=save(shortcut);
        return result;
    }
    Dictionary walked(const Dictionary& state,int64_t id,const Vector2& end) const {
        auto shortcut=load(state);
        shortcut.walked(id,position(end));
        return save(shortcut);
    }
};

// {deadline, poll_at, selected, generation, destination}
class KtmQuestResident : public RefCounted {
    GDCLASS(KtmQuestResident,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("reset","state"),&KtmQuestResident::reset);
        ClassDB::bind_method(D_METHOD("nearest","units","code","hero","only"),&KtmQuestResident::nearest);
        ClassDB::bind_method(D_METHOD("interrupted","state","path_end","current"),&KtmQuestResident::interrupted);
        ClassDB::bind_method(D_METHOD("lookup","state","units","code","hero","current","pickup","now"),&KtmQuestResident::lookup);
        ClassDB::bind_method(D_METHOD("resume","state","id","current","goal"),&KtmQuestResident::resume);
    }
    static game::QuestResident load(const Dictionary& state) {
        game::QuestResident npc;
        npc.deadline=state["deadline"];
        npc.poll_at=state["poll_at"];
        npc.selected=int64_t(state["selected"]);
        npc.generation=state["generation"];
        npc.destination=position(state["destination"]);
        return npc;
    }
    static Dictionary save(const game::QuestResident& npc) {
        Dictionary state;
        state["deadline"]=npc.deadline;
        state["poll_at"]=npc.poll_at;
        state["selected"]=npc.selected;
        state["generation"]=npc.generation;
        state["destination"]=vector(npc.destination);
        return state;
    }
public:
    Dictionary reset(const Dictionary& state) const {
        auto npc=load(state);
        npc.reset();
        return save(npc);
    }
    // The id of the nearest resident with this code, or -1.
    int64_t nearest(const Array& rows,int64_t code,const Vector2& hero,int64_t only) const {
        auto units=residents(rows);
        auto found=game::QuestResident::nearest(units,int(code),position(hero),only);
        return found ? found->id : -1;
    }
    bool interrupted(const Dictionary& state,const Variant& end,int64_t current) const {
        return load(state).interrupted(path_end(end),current);
    }
    // {state, wait | warning | npc | approach, goal, fallback}
    Dictionary lookup(const Dictionary& state,const Array& rows,int64_t code,const Vector2& hero,int64_t current,
                      bool pickup,int64_t now) const {
        auto npc=load(state);
        auto units=residents(rows);
        auto out=npc.lookup(units,int(code),position(hero),current,pickup,now);
        Dictionary result;
        interaction(result,out);
        result["state"]=save(npc);
        return result;
    }
    Dictionary resume(const Dictionary& state,int64_t id,int64_t current,const Vector2& goal) const {
        auto npc=load(state);
        npc.resume(id,current,position(goal));
        return save(npc);
    }
};
} // namespace

void register_interactions() {
    ClassDB::register_class<KtmGathering>();
    ClassDB::register_class<KtmNpcShortcut>();
    ClassDB::register_class<KtmQuestResident>();
}
