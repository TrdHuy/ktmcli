#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/relations.hpp>

// PK relations between roles, the nearby-player list and enemy choice. The
// host keeps the roster rows and the faction table; it passes positions and
// flags, and builds the visible entries from the ids and slots returned here.
namespace {
using namespace godot;
namespace state = ktmcore::state;
namespace wire = ktmcore::serialization;

state::Allegiance allegiance(const Dictionary& row) {
    return {state::Mode(int64_t(row.get(10,0))),int64_t(row.get(11,0)),int64_t(row.get(6,0)),
            int64_t(row.get(8,0)),int64_t(row.get(37,0)),int64_t(row.get(51,-1))};
}
state::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }
Vector2 vector(state::Position point) { return {point.x,point.y}; }

// [id, record point, actor point or null, same record, kind, enemy]
std::vector<state::Peer> peers(const Array& rows) {
    std::vector<state::Peer> result(rows.size());
    for (int i=0; i<rows.size(); ++i) {
        const Array row=rows[i];
        auto& peer=result[i];
        peer.id=row[0];
        peer.record=position(row[1]);
        if (row[2].get_type()==Variant::VECTOR2) peer.actor=position(row[2]);
        peer.same_record=row[3];
        peer.relation.kind=state::Kind(int64_t(row[4]));
        peer.relation.enemy=row[5];
    }
    return result;
}
// [id, point, nearby, alive, attackable]
std::vector<state::Player> players(const Array& rows) {
    std::vector<state::Player> result;
    result.reserve(rows.size());
    for (int i=0; i<rows.size(); ++i) {
        const Array row=rows[i];
        result.push_back({int64_t(row[0]),position(row[1]),bool(row[2]),bool(row[3]),bool(row[4])});
    }
    return result;
}
Array player(const std::optional<state::Player>& found) {
    return found ? Array::make(found->id,vector(found->point)) : Array();
}

class KtmRelations : public RefCounted {
    GDCLASS(KtmRelations,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("relation","me","peer","allowed","challenged","teammate"),&KtmRelations::relation);
        ClassDB::bind_method(D_METHOD("camp_enemy","own","other","monster_type"),&KtmRelations::camp_enemy);
        ClassDB::bind_method(D_METHOD("alive","dead","hp","roster_hp"),&KtmRelations::alive);
        ClassDB::bind_method(D_METHOD("closest","hero","peers"),&KtmRelations::closest);
        ClassDB::bind_method(D_METHOD("nearest_enemy","hero","players","allowed"),&KtmRelations::nearest_enemy);
        ClassDB::bind_method(D_METHOD("candidate","hero","players","target","allowed","training","revive"),
                             &KtmRelations::candidate);
    }
public:
    // [kind (0 neutral, 1 enemy, 2 danger), enemy, attackable]
    Array relation(const Dictionary& me,const Dictionary& peer,bool allowed,bool challenged,bool teammate) const {
        auto value=state::relation(allegiance(me),allegiance(peer),allowed,challenged,teammate);
        return Array::make(int64_t(value.kind),value.enemy,value.attackable);
    }
    bool camp_enemy(int64_t own,int64_t other,int64_t type) const { return state::camp_enemy(own,other,type); }
    bool alive(bool dead,int64_t hp,const Variant& roster) const {
        return state::alive(dead,hp,roster.get_type()==Variant::NIL ? std::nullopt : std::optional<int64_t>(roster));
    }
    // [[id, distance]] for at most four enemies, nearest first.
    Array closest(const Vector2& hero,const Array& rows) const {
        const auto list=peers(rows);
        Array result;
        for (auto& rival:state::closest(position(hero),list)) result.append(Array::make(rival.id,rival.distance));
        return result;
    }
    Array nearest_enemy(const Vector2& hero,const Array& rows,bool allowed) const {
        const auto list=players(rows);
        return player(state::nearest_enemy(position(hero),list,allowed));
    }
    Array candidate(const Vector2& hero,const Array& rows,int64_t target,bool allowed,bool training,bool revive) const {
        const auto list=players(rows);
        return player(state::candidate(position(hero),list,target,allowed,training,revive));
    }
};

// Ten fixed slots: a freed slot is refilled first, the others stay in place.
class KtmNearby : public RefCounted {
    GDCLASS(KtmNearby,RefCounted)
    state::Nearby nearby;
    int64_t generation=0;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmNearby::clear);
        ClassDB::bind_method(D_METHOD("refresh","hero","peers"),&KtmNearby::refresh);
    }
public:
    void clear() { nearby=state::Nearby{}; }
    // [[id, kind, slot, fresh]] in slot order. A label keeps the description
    // copied when it was placed; level carries the call number so the host
    // knows which entries to describe again, even after a same-slot refill.
    Array refresh(const Vector2& hero,const Array& rows) {
        auto list=peers(rows);
        ++generation;
        for (auto& peer:list) peer.level=generation;
        Array result;
        for (auto& label:nearby.refresh(position(hero),list))
            result.append(Array::make(label.id,int64_t(label.kind),int64_t(label.slot),label.level==generation));
        return result;
    }
};
} // namespace

void register_relations() {
    ClassDB::register_class<KtmRelations>();
    ClassDB::register_class<KtmNearby>();
}
