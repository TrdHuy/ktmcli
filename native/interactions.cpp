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
} // namespace

void register_interactions() {
    ClassDB::register_class<KtmGathering>();
}
