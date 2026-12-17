#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <ktmcore/gameplay/feedback.hpp>

// Floating combat text from ktmcore gameplay/feedback: one queue per target,
// a 100 ms interval per target, a pool per style and 1.5 s of flight.
namespace {
using namespace godot;
namespace gameplay = ktmcore::gameplay;

gameplay::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }
Vector2 vector(gameplay::Position point) { return {point.x,point.y}; }
// id -> {point} rows, keeping only rows that carry a point.
gameplay::ActorPoints points(const Dictionary& rows) {
    gameplay::ActorPoints result;
    const Array ids=rows.keys();
    for (int i=0; i<ids.size(); ++i) {
        const Variant row=rows[ids[i]];
        if (row.get_type()!=Variant::DICTIONARY) continue;
        const Dictionary entry=row;
        if (entry.has("point")) result.emplace(int64_t(ids[i]),position(entry["point"]));
    }
    return result;
}

class KtmHits : public RefCounted {
    GDCLASS(KtmHits,RefCounted)
    gameplay::Hits hits;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmHits::clear);
        ClassDB::bind_method(D_METHOD("queue","event","point"),&KtmHits::queue);
        ClassDB::bind_method(D_METHOD("forget","id"),&KtmHits::forget);
        ClassDB::bind_method(D_METHOD("reset_intervals"),&KtmHits::reset_intervals);
        ClassDB::bind_method(D_METHOD("waiting"),&KtmHits::waiting);
        ClassDB::bind_method(D_METHOD("recent"),&KtmHits::recent);
        ClassDB::bind_method(D_METHOD("advance","now","origin","hero","players","monsters","fallen","turns"),&KtmHits::advance);
    }
public:
    void clear() { hits.clear(); }
    void queue(const Dictionary& event,const Vector2& point) {
        hits.queue({int64_t(event.get("target",0)),int(int64_t(event.get("kind",0))),int64_t(event.get("amount",0)),
                    bool(event.get("show",false)),bool(event.get("taken",false)),bool(event.get("leader",false)),
                    bool(event.get("monster",false))},position(point));
    }
    void forget(int64_t id) { hits.forget(id); }
    void reset_intervals() { hits.reset_intervals(); }
    Array waiting() const {
        Array ids;
        for (auto id:hits.waiting()) ids.append(id);
        return ids;
    }
    Array recent() const {
        Array ids;
        for (auto id:hits.recent()) ids.append(id);
        return ids;
    }
    Array advance(int64_t now,const Vector2& origin,const Variant& hero,const Dictionary& players,
                  const Dictionary& monsters,const Dictionary& fallen,const Variant& turns) {
        std::optional<gameplay::Position> leader;
        if (hero.get_type()==Variant::VECTOR2) leader=position(hero);
        std::vector<gameplay::ActorId> order;
        std::optional<std::span<const gameplay::ActorId>> turn;
        if (turns.get_type()!=Variant::NIL) {
            // The scene passes its turn set as a Dictionary keyed by actor id.
            const Array ids=turns.get_type()==Variant::DICTIONARY ? Dictionary(turns).keys() : Array(turns);
            for (int i=0; i<ids.size(); ++i) order.push_back(int64_t(ids[i]));
            turn=order;
        }
        gameplay::ActorPoints people;
        const Array ids=players.keys();
        for (int i=0; i<ids.size(); ++i) {
            const Dictionary entry=players[ids[i]];
            people.emplace(int64_t(ids[i]),position(entry["point"]));
        }
        Array result;
        for (auto& row:hits.advance(now,position(origin),leader,people,points(monsters),points(fallen),turn)) {
            Dictionary label;
            label["style"]=int64_t(row.style);
            label["point"]=vector(row.point);
            label["leader"]=row.leader;
            label["monster"]=row.monster;
            label["number"]=row.number;
            label["lift"]=int64_t(row.lift);
            label["text"]=String::utf8(row.text.c_str());
            label["size"]=int64_t(row.size);
            label["color"]=Color(row.color.r,row.color.g,row.color.b,row.color.a);
            label["start"]=row.start;
            label["screen"]=vector(row.screen);
            result.append(label);
        }
        return result;
    }
};
} // namespace

void register_hits() { ClassDB::register_class<KtmHits>(); }
