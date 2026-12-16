#include <ktmcore/state/population.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace {
using namespace godot;
namespace state = ktmcore::state;
using Kind = state::UnitKind;

// Project only the numeric fields used by Population::drain. The host still
// owns the live rows, including localized names, task markers and buffs.
state::Record actor(const Dictionary& row,std::initializer_list<int> tags) {
    auto record = std::make_shared<state::Entity>();
    record->fields.reserve(tags.size());
    for (int tag : tags) record->set(tag,row.get(tag,0));
    return record;
}

void actors(state::Population& scene,const Dictionary& residents,const Dictionary& monsters) {
    const Array npcs = residents.values();
    for (int i=0; i<npcs.size(); ++i)
        scene.add(408,actor(npcs[i],{1,2,5,6,8}));
    const Array live = monsters.values();
    scene.stage.order.reserve(live.size());
    for (int i=0; i<live.size(); ++i) {
        const Dictionary row = live[i];
        const int64_t id = row[1];
        scene.stage.live.emplace(id,actor(row,{6,7,8,9,11}));
        scene.stage.order.push_back(id);
    }
}

// Use only objects that have passed the host's frame queue. Replacement
// serials belong to the source lifetime even when the same ID is reused.
void objects(state::FieldObjects& target,const Dictionary& source,bool point) {
    const Array keys = source.keys();
    target.order.reserve(keys.size());
    for (int i=0; i<keys.size(); ++i) {
        const int64_t id = keys[i];
        const Array row = source[id];
        const Array identity = row[7];
        auto entry = std::make_shared<state::Entity>();
        entry->set(point ? 2 : 4,row[1]);
        entry->set(point ? 4 : 2,row[3]);
        entry->set(point ? 5 : 3,row[4]);
        entry->serial = identity[4];
        target.order.push_back(id);
        target.live.emplace(id,std::move(entry));
    }
}

class KtmPopulation : public RefCounted {
    GDCLASS(KtmPopulation,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("snapshot","residents","monsters","plants","areas","inserted"),
                             &KtmPopulation::snapshot);
    }
public:
    Dictionary snapshot(const Dictionary& residents,const Dictionary& monsters,
                        const Dictionary& plants,const Dictionary& areas,int64_t inserted) const {
        state::Population scene;
        actors(scene,residents,monsters);
        objects(scene.plants,plants,true);
        objects(scene.areas,areas,false);
        scene.changed = true;
        scene.stage.inserted = inserted;
        auto view = scene.drain();
        Array units;
        units.resize(view->units.size());
        std::size_t plant=0,area=0;
        for (std::size_t i=0; i<view->units.size(); ++i) {
            const auto& unit = view->units[i];
            const bool monster = unit.kind==Kind::monster;
            if (monster || unit.kind==Kind::npc) {
                const Dictionary row = monster ? monsters[unit.id] : residents[unit.id];
                units[i] = Array::make(unit.id,unit.resource,row[monster ? 2 : 3],unit.x,unit.y,unit.direction,monster);
            } else {
                const bool point = unit.kind==Kind::gather;
                const Array row = point ? plants[scene.plants.order[plant++]] : areas[scene.areas.order[area++]];
                const Array identity = Array::make(unit.id,unit.resource,false,point ? "gather" : "zone",unit.serial);
                units[i] = Array::make(unit.id,unit.resource,row[2],unit.x,unit.y,unit.direction,false,identity);
            }
        }
        Dictionary result;
        result["units"] = units;
        if (view->inserted) result["inserted"] = view->inserted;
        return result;
    }
};
} // namespace

void register_population() { godot::ClassDB::register_class<KtmPopulation>(); }
