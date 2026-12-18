#include <ktmcore/gameplay/buffs.hpp>
#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <ktmcore/gameplay/quest_trace.hpp>

// Opt-in monster quest diagnostics from ktmcore gameplay/quest_trace. The
// host passes the UTC stamp of each call and prints the returned line.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::gameplay;

game::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }
String text(const std::string& value) { return String::utf8(value.c_str()); }

class KtmQuestTrace : public RefCounted {
    GDCLASS(KtmQuestTrace,RefCounted)
    game::QuestTrace trace;
    std::string stamp;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure","search"),&KtmQuestTrace::configure);
        ClassDB::bind_method(D_METHOD("set_player","id"),&KtmQuestTrace::set_player);
        ClassDB::bind_method(D_METHOD("role"),&KtmQuestTrace::role);
        ClassDB::bind_method(D_METHOD("watching","map","now"),&KtmQuestTrace::watching);
        ClassDB::bind_method(D_METHOD("follow","id","map","hero","now","stamp"),&KtmQuestTrace::follow);
        ClassDB::bind_method(D_METHOD("position_line","stage","id","map","hero","now","stamp"),&KtmQuestTrace::position_line);
        ClassDB::bind_method(D_METHOD("destination","code","map","point","now","stamp"),&KtmQuestTrace::destination);
        ClassDB::bind_method(D_METHOD("spawn","stage","row","map","now","stamp"),&KtmQuestTrace::spawn);
        ClassDB::bind_method(D_METHOD("target","id","map","selected","code","now","stamp"),&KtmQuestTrace::target);
    }
    void at(const String& value) { stamp=utf8(value); }
public:
    KtmQuestTrace() { trace.utc_stamp=[this] { return stamp; }; }
    void configure(const String& search) { trace.configure(utf8(search)); }
    void set_player(int64_t id) { trace.player=id; }
    int64_t role() const { return trace.role(); }
    int64_t watching(int64_t map,int64_t now) const { return trace.watching(int(map),now); }
    String follow(int64_t id,int64_t map,const Vector2& hero,int64_t now,const String& when) {
        at(when);
        return text(trace.follow(int(id),int(map),position(hero),now));
    }
    String position_line(const String& stage,int64_t id,int64_t map,const Vector2& hero,int64_t now,const String& when) {
        at(when);
        return text(trace.position_line(utf8(stage),int(id),int(map),position(hero),now));
    }
    String destination(int64_t code,int64_t map,const Vector2& point,int64_t now,const String& when) {
        at(when);
        return text(trace.destination(int(code),int(map),position(point),now));
    }
    // row: [id, code, hp, x, y]
    String spawn(const String& stage,const Array& row,int64_t map,int64_t now,const String& when) {
        at(when);
        game::Monster unit;
        unit.id=int64_t(row[0]);
        unit.code=int(int64_t(row[1]));
        unit.hp=int64_t(row[2]);
        unit.point={float(double(row[3])),float(double(row[4]))};
        return text(trace.spawn(utf8(stage),unit,int(map),now));
    }
    // code: the selected monster's template, or null when it is unknown.
    String target(int64_t id,int64_t map,int64_t selected,const Variant& code,int64_t now,const String& when) {
        at(when);
        std::vector<game::Monster> units;
        if (code.get_type()==Variant::INT && selected>0) {
            game::Monster unit;
            unit.id=selected;
            unit.code=int(int64_t(code));
            units.push_back(unit);
        }
        game::Population data;
        data.monsters=units;
        return text(trace.target(int(id),int(map),selected,data,now));
    }
};
// The leader's sampled pixel and grid cell for the map icon and GM readout.
class KtmLeader : public RefCounted {
    GDCLASS(KtmLeader,RefCounted)
    game::Leader leader;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("reset"),&KtmLeader::reset);
        ClassDB::bind_method(D_METHOD("observe","point"),&KtmLeader::observe);
        ClassDB::bind_method(D_METHOD("grid"),&KtmLeader::grid);
        ClassDB::bind_method(D_METHOD("sample"),&KtmLeader::sample);
    }
public:
    void reset() { leader.reset(); }
    bool observe(const Vector2& point) { return leader.observe(position(point)); }
    Vector2i grid() const { return {leader.grid.x,leader.grid.y}; }
    Vector2 sample() const { return {leader.sample.x,leader.sample.y}; }
};
} // namespace

void register_quest_trace() {
    ClassDB::register_class<KtmLeader>();
    ClassDB::register_class<KtmQuestTrace>();
}
