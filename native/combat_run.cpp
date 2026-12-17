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
} // namespace

void register_combat_run() { ClassDB::register_class<KtmAid>(); }
