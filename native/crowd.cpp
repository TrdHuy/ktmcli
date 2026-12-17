#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/crowd.hpp>

// Resident facing and the one-at-a-time clip request queue. The host owns
// the clip cache (loaded clips, missing clips, last drawn pose per actor) and
// changes it elsewhere, so each call restores that state into the core.
// Actors are passed as handles: indexes the host assigns for this call.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace state = ktmcore::state;

String text(const std::string& value) { return String::utf8(value.c_str()); }
state::ActorKey key(int64_t handle) { return {state::UnitKind::gather,handle,0,0}; }
std::set<std::string> names(const Array& list) {
    std::set<std::string> result;
    for (int i=0; i<list.size(); ++i) result.insert(utf8(list[i]));
    return result;
}

class KtmCrowd : public RefCounted {
    GDCLASS(KtmCrowd,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("facing","hero","origin"),&KtmCrowd::facing);
        ClassDB::bind_method(D_METHOD("next","state","items"),&KtmCrowd::next);
        ClassDB::bind_method(D_METHOD("complete","state","key","generation","loaded"),&KtmCrowd::complete);
    }
    // state: {live, generation, pending, clips: [keys], unavailable: [keys], previous: [[handle, key]]}
    static state::Crowd load(const Dictionary& host) {
        std::map<state::ActorKey,std::string> previous;
        const Array rows=host.get("previous",Array());
        for (int i=0; i<rows.size(); ++i) {
            const Array row=rows[i];
            previous.emplace(key(row[0]),utf8(row[1]));
        }
        state::Crowd crowd;
        crowd.restore(host.get("live",false),uint64_t(int64_t(host.get("generation",0))),utf8(host.get("pending","")),
                      names(host.get("clips",Array())),names(host.get("unavailable",Array())),std::move(previous));
        return crowd;
    }
public:
    int64_t facing(const Vector2& hero,const Vector2& origin) const {
        return state::Crowd::facing({float(hero.x),float(hero.y)},{float(origin.x),float(origin.y)});
    }
    // items: [[handle, key, hidden]]. {"request": key or "", "previous": [[handle, key]],
    //  "clips": loaded keys still in use}
    Dictionary next(const Dictionary& host,const Array& items) const {
        auto crowd=load(host);
        std::vector<state::Visible> shown;
        shown.reserve(items.size());
        for (int i=0; i<items.size(); ++i) {
            const Array row=items[i];
            shown.push_back({key(row[0]),utf8(row[1]),bool(row[2])});
        }
        auto request=crowd.next(shown);
        Array previous,clips;
        for (auto& [actor,clip]:crowd.active()) previous.append(Array::make(actor.id,text(clip)));
        for (auto& clip:crowd.loaded()) clips.append(text(clip));
        Dictionary result;
        result["request"]=request ? text(request->clip) : String();
        result["previous"]=previous;
        result["clips"]=clips;
        return result;
    }
    // Whether the loaded or missing clip belongs to the current request.
    bool complete(const Dictionary& host,const String& clip,int64_t generation,bool loaded) const {
        auto crowd=load(host);
        return crowd.complete({utf8(clip),uint64_t(generation)},loaded);
    }
};
} // namespace

void register_crowd() { ClassDB::register_class<KtmCrowd>(); }
