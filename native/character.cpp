#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/updates.hpp>

// Character updates: funds, experience, stamina, portraits, professions,
// life and mana, relocation and life refresh. The host's rows are shared by
// the scene, so the core works on copies and returns the field writes for the
// host to apply in place: [kind (0 role or player, 1 monster), id, path, value].
namespace {
using namespace godot;
using ktmbridge::from_variant;
using ktmbridge::to_variant;
using ktmbridge::utf8;
namespace state = ktmcore::state;
namespace wire = ktmcore::serialization;

wire::Object object(const Dictionary& row) {
    wire::Object result;
    const Array keys=row.keys();
    for (int i=0; i<keys.size(); ++i) {
        if (keys[i].get_type()!=Variant::INT) continue;
        if (auto value=from_variant(row[keys[i]])) result.emplace_back(int32_t(int64_t(keys[i])),std::move(*value));
    }
    return result;
}
state::Record record(const Dictionary& row) {
    auto entity=std::make_shared<state::Entity>();
    entity->fields=object(row);
    return entity;
}
const wire::Value* find(const wire::Object& row,int32_t tag) {
    for (auto& [key,value]:row) if (key==tag) return &value;
    return nullptr;
}
// Nested objects, and lists of the same length, are compared element by
// element so host dictionaries keep their identity; any other change
// replaces the value at that path.
void diff(const wire::Value& before,const wire::Value& after,int64_t kind,int64_t id,const Array& path,Array& writes);
void diff(const wire::Object& before,const wire::Object& after,int64_t kind,int64_t id,const Array& path,Array& writes) {
    for (auto& [tag,value]:after) {
        Array next=path.duplicate();
        next.append(tag);
        if (auto old=find(before,tag)) diff(*old,value,kind,id,next,writes);
        else writes.append(Array::make(kind,id,next,to_variant(value)));
    }
}
void diff(const wire::Value& before,const wire::Value& after,int64_t kind,int64_t id,const Array& path,Array& writes) {
    if (before==after) return;
    auto left=std::get_if<wire::Object>(&before.data);
    auto right=std::get_if<wire::Object>(&after.data);
    if (left && right) return diff(*left,*right,kind,id,path,writes);
    auto first=std::get_if<wire::List>(&before.data);
    auto second=std::get_if<wire::List>(&after.data);
    if (first && second && first->size()==second->size()) {
        for (std::size_t i=0; i<first->size(); ++i) {
            Array next=path.duplicate();
            next.append(int64_t(i));
            diff((*first)[i],(*second)[i],kind,id,next,writes);
        }
        return;
    }
    writes.append(Array::make(kind,id,path,to_variant(after)));
}

// The role and the peer or bot named by the packet, loaded from host rows.
struct Scene {
    state::Character character;
    state::Population population;
    std::vector<std::pair<int64_t,wire::Object>> actors,monsters;

    Scene(const Dictionary& player,const Dictionary& peers,const Dictionary& bots,int64_t id) {
        character.role.fields=object(player);
        // The host treats any non-empty role as loaded, with or without an id.
        if (!player.is_empty() && !player.has(1)) character.role.set(1,0);
        actors.emplace_back(character.role.number(1),character.role.fields);
        if (peers.has(id)) {
            auto row=record(peers[id]);
            character.peers.emplace(id,row);
            actors.emplace_back(id,row->fields);
        } else if (bots.has(id)) {
            auto row=record(bots[id]);
            character.bots.emplace(id,row);
            actors.emplace_back(id,row->fields);
        }
    }
    // A monster row, and whether the visible actor is that same row.
    void monster(const Dictionary& rows,int64_t id,bool shown) {
        if (!rows.has(id)) return;
        auto row=record(rows[id]);
        population.monsters.emplace(id,row);
        if (shown) population.stage.live.emplace(id,row);
        monsters.emplace_back(id,row->fields);
    }
    Array writes() {
        Array result;
        for (auto& [id,before]:actors) {
            auto actor=character.actor(id);
            if (!actor) {
                auto it=character.bots.find(id);
                if (it!=character.bots.end()) actor=it->second.get();
            }
            if (actor) diff(before,actor->fields,0,id,Array(),result);
        }
        for (auto& [id,before]:monsters) diff(before,population.monsters.at(id)->fields,1,id,Array(),result);
        return result;
    }
};
int64_t first(const String& payload) {
    const PackedStringArray fields=payload.split(":");
    return fields.is_empty() ? 0 : fields[0].strip_edges().to_int();
}

class KtmCharacter : public RefCounted {
    GDCLASS(KtmCharacter,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("text","command","payload","player","peers","catalog"),&KtmCharacter::text);
        ClassDB::bind_method(D_METHOD("apply","command","row","player","peers","monsters"),&KtmCharacter::apply);
        ClassDB::bind_method(D_METHOD("relocate","payload","player","peers","bots"),&KtmCharacter::relocate);
        ClassDB::bind_method(D_METHOD("fall","payload","player","peers","bots"),&KtmCharacter::fall);
        ClassDB::bind_method(D_METHOD("refresh","row","player","peers","monsters","shown"),&KtmCharacter::refresh);
        ClassDB::bind_method(D_METHOD("health","monsters","id","hp","limit","shown"),&KtmCharacter::health);
    }
public:
    // {"gains": [[gain, amount]], "portrait": [id, value] or null, "writes": [...]}.
    // Gains: 0 bound silver, 1 silver, 2 coins, 3 bound coins, 4 stamina, 5 activity, 6 experience.
    Dictionary text(int64_t command,const String& payload,const Dictionary& player,const Dictionary& peers,
                    const PackedInt64Array& catalog) const {
        Scene scene(player,peers,Dictionary(),first(payload));
        std::set<int64_t> titles(catalog.ptr(),catalog.ptr()+catalog.size());
        auto changes=scene.character.text(int(command),utf8(payload),titles);
        Array gains;
        for (auto [gain,amount]:changes.gains) gains.append(Array::make(int64_t(gain),amount));
        Dictionary result;
        result["gains"]=gains;
        result["portrait"]=changes.portrait ? Variant(Array::make(changes.portrait->first,changes.portrait->second)) : Variant();
        result["writes"]=scene.writes();
        return result;
    }
    // {"applied": bool, "writes": [...]} for a decoded row.
    Dictionary apply(int64_t command,const Dictionary& row,const Dictionary& player,const Dictionary& peers,
                     const Dictionary& monsters) const {
        const int64_t id=row.get(1,0);
        Scene scene(player,peers,Dictionary(),id);
        scene.monster(monsters,id,false);
        state::Records rows;
        if (!scene.population.monsters.empty()) rows=scene.population.monsters;
        Dictionary result;
        result["applied"]=scene.character.apply(int(command),object(row),rows);
        result["writes"]=scene.writes();
        return result;
    }
    // {"relocation": [id, x, y, direction] or null, "writes": [...]}
    Dictionary relocate(const String& payload,const Dictionary& player,const Dictionary& peers,const Dictionary& bots) const {
        Scene scene(player,peers,bots,first(payload));
        auto moved=scene.character.relocate(utf8(payload));
        Dictionary result;
        result["relocation"]=moved ? Variant(Array::make(moved->id,moved->x,moved->y,moved->direction)) : Variant();
        result["writes"]=scene.writes();
        return result;
    }
    // {"id": the fallen unit or 0, "writes": [...]}
    Dictionary fall(const String& payload,const Dictionary& player,const Dictionary& peers,const Dictionary& bots) const {
        Scene scene(player,peers,bots,first(payload));
        auto id=scene.character.fall(utf8(payload));
        Dictionary result;
        result["id"]=id.value_or(0);
        result["writes"]=scene.writes();
        return result;
    }
    // shown: the visible monster actor is the network row itself.
    // {"refresh": 0 none, 1 local, 2 peer, 3 monster, "detach": the visible
    //  fallen actor must keep a copy of its row, "writes": [...]}
    Dictionary refresh(const Dictionary& row,const Dictionary& player,const Dictionary& peers,const Dictionary& monsters,
                       bool shown) const {
        const int64_t id=row.get(1,0);
        Scene scene(player,peers,Dictionary(),id);
        if (!scene.character.actor(id)) scene.monster(monsters,id,shown);
        auto before=scene.population.stage.live.contains(id) ? scene.population.stage.live.at(id) : state::Record();
        auto kind=scene.character.refresh(object(row),scene.population);
        Dictionary result;
        result["refresh"]=int64_t(kind);
        result["detach"]=before && scene.population.stage.live.at(id)!=before;
        result["writes"]=scene.writes();
        return result;
    }
    // {"changed": the visible actor shows the new life, "detach", "writes"}
    Dictionary health(const Dictionary& monsters,int64_t id,int64_t hp,int64_t limit,bool shown) const {
        Scene scene(Dictionary(),Dictionary(),Dictionary(),0);
        scene.monster(monsters,id,shown);
        auto before=scene.population.stage.live.contains(id) ? scene.population.stage.live.at(id) : state::Record();
        Dictionary result;
        result["changed"]=state::monster_health(scene.population,id,hp,limit);
        result["detach"]=before && scene.population.stage.live.at(id)!=before;
        result["writes"]=scene.writes();
        return result;
    }
};
} // namespace

void register_character() { ClassDB::register_class<KtmCharacter>(); }
