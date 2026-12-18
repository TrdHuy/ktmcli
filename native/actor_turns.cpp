#include <ktmcore/gameplay/combat_state.hpp>
#include <ktmcore/gameplay/effects.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

class KtmActorTurns : public RefCounted {
    GDCLASS(KtmActorTurns,RefCounted)
    game::Conditions status;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("change","key","op","seconds","target","point"),&KtmActorTurns::change);
        ClassDB::bind_method(D_METHOD("remove","key"),&KtmActorTurns::remove);
        ClassDB::bind_method(D_METHOD("refresh","dt","due"),&KtmActorTurns::refresh);
        ClassDB::bind_method(D_METHOD("advance","dt"),&KtmActorTurns::advance);
        ClassDB::bind_method(D_METHOD("clock","key"),&KtmActorTurns::clock);
        ClassDB::bind_method(D_METHOD("tint"),&KtmActorTurns::tint);
        ClassDB::bind_method(D_METHOD("stunned"),&KtmActorTurns::stunned);
        ClassDB::bind_method(D_METHOD("expire","job","dt","dead","due"),&KtmActorTurns::expire);
    }
public:
    Array change(int key,int op,double seconds,Vector2 target,Vector2 point) {
        // Only the host may cancel a real path or schedule the returned flight.
        game::Motion probe;
        probe.walking = true;
        auto flight = status.change(key,op,seconds,{target.x,target.y},{point.x,point.y},probe);
        Dictionary result;
        if (flight) {
            result["flight"] = true;
            result["blink"] = flight->blink;
            result["dragged"] = flight->dragged;
            result["point"] = Vector2(flight->point.x,flight->point.y);
            result["duration"] = flight->duration;
        }
        return Array::make(!probe.walking,result);
    }
    void remove(int key) { status.remove(key); }
    void refresh(double dt,bool due) { status.refresh(dt,due); }
    void advance(double dt) { status.advance(dt); }
    Vector2 clock(int key) const { return {status.duration(key),status.elapsed(key)}; }
    bool stunned() const { return status.stunned(); }
    Color tint() const {
        const auto color = status.tint();
        return {color.r,color.g,color.b,color.a};
    }
    bool expire(Dictionary job,double dt,bool dead,bool due) const {
        double remaining = job["time"];
        const bool expired = game::Effects::advance_aura_timer(remaining,dt,dead,due);
        job["time"] = remaining;
        return expired;
    }
};
} // namespace

void register_actor_turns() { godot::ClassDB::register_class<KtmActorTurns>(); }
