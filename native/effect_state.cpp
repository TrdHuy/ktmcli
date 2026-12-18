#include "message.hpp"
#include <cmath>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <ktmcore/gameplay/feedback.hpp>

// Effect sampling, terrain dimming and attached visibility from ktmcore
// gameplay/feedback. The job dictionary is the host's effect record: the
// binding reads the fields it uses and writes back the ones the core changed,
// leaving absent fields absent when the core did not set them.
namespace {
using namespace godot;
namespace gameplay = ktmcore::gameplay;

constexpr double unset = std::numeric_limits<double>::quiet_NaN();
double number(const Dictionary& job,const char* key,double fallback) {
    return job.has(key) ? double(job[key]) : fallback;
}

class KtmEffectState : public RefCounted {
    GDCLASS(KtmEffectState,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("due","job","dt"),&KtmEffectState::due);
        ClassDB::bind_method(D_METHOD("terrain","job","dt","zones","side"),&KtmEffectState::terrain);
        ClassDB::bind_method(D_METHOD("attached","job","dt","hide","owner_alpha"),&KtmEffectState::attached);
        ClassDB::bind_method(D_METHOD("sample","job","count","looping","dt","duration"),&KtmEffectState::sample);
    }
public:
    bool due(Dictionary job,double dt) const {
        gameplay::EffectState state;
        state.sample_age=number(job,"sample_age",0);
        bool result=state.due(dt);
        job["sample_age"]=state.sample_age;
        return result;
    }
    void terrain(Dictionary job,double dt,const PackedByteArray& zones,int64_t side) const {
        gameplay::EffectState state;
        state.sample_age=number(job,"sample_age",0);
        state.alpha=float(unset);
        const Vector2 point=job["point"];
        state.terrain({float(point.x),float(point.y)},dt,{zones.ptr(),std::size_t(zones.size())},int(side));
        job["sample_age"]=state.sample_age;
        if (!std::isnan(state.alpha)) job["alpha"]=double(state.alpha);
    }
    bool attached(Dictionary job,double dt,bool hide,double owner_alpha) const {
        gameplay::EffectState state;
        state.sample_age=number(job,"sample_age",0);
        state.alpha=float(unset);
        if (job.has("hidden")) state.hidden=bool(job["hidden"]);
        const bool before=state.hidden.value_or(hide);
        bool shown=state.attached(dt,hide,float(owner_alpha));
        job["sample_age"]=state.sample_age;
        if (!std::isnan(state.alpha)) {
            // The core keeps alpha as float; the host keeps the owner's value.
            job["alpha"]=owner_alpha;
            if (before && !hide) {
                job["age"]=0.0;
                job.erase("slot");
            }
        }
        job["hidden"]=*state.hidden;
        return shown;
    }
    int64_t sample(Dictionary job,int64_t count,bool looping,double dt,double duration) const {
        gameplay::EffectState state;
        state.slot=int(int64_t(job.get("slot",-1)));
        state.age=number(job,"age",0);
        state.next_frame=number(job,"next_frame",unset);
        const int slot=state.slot;
        int64_t result=state.sample(int(count),looping,dt,duration);
        if (count<=0) return result;
        if (state.slot!=slot) job["slot"]=state.slot;
        if (!std::isnan(state.next_frame)) job["next_frame"]=state.next_frame;
        if (result>=0) job["age"]=state.age;
        return result;
    }
};
} // namespace

void register_effect_state() { ClassDB::register_class<KtmEffectState>(); }
