#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <array>
#include <map>
#include <ktmcore/gameplay/portals.hpp>
#include <ktmcore/gameplay/travel.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

game::Link read_link(const Array& row) {
    return {int(row[0]), int(row[1]), {int(row[2]), int(row[3])},
            {int(row[4]), int(row[5])}, int(row[6])};
}

// Keep the original Godot row. JSON numbers are floats, while scripted maps
// can use integers. An int-only reconstruction breaks Godot Array equality.
using Rows = std::map<std::array<int, 7>, Array>;
std::array<int, 7> key(const game::Link& link) {
    return {link.from, link.to, link.position.x, link.position.y,
            link.arrival.x, link.arrival.y, link.weight};
}

bool append_links(const Array& rows, std::vector<game::Link>& target, Rows& source) {
    target.reserve(rows.size());
    for (int i = 0; i < rows.size(); ++i) {
        Array row = rows[i];
        if (row.size() != 7) return false;
        target.push_back(read_link(row));
        source.try_emplace(key(target.back()), row);
    }
    return true;
}

class KtmTravel : public RefCounted {
    GDCLASS(KtmTravel, RefCounted)
    Rows source;
    game::Travel travel{game::TravelData{}};
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure", "data"), &KtmTravel::configure);
        ClassDB::bind_method(D_METHOD("prepare", "item"), &KtmTravel::prepare);
        ClassDB::bind_method(D_METHOD("route", "start", "goals"), &KtmTravel::route);
        ClassDB::bind_method(D_METHOD("edge", "start", "goal", "hero"), &KtmTravel::edge);
        ClassDB::bind_method(D_METHOD("action", "row", "hero"), &KtmTravel::action);
        ClassDB::bind_method(D_METHOD("wait_action", "now", "deadline", "retried"), &KtmTravel::wait_action);
    }
public:
    bool configure(const Dictionary& data) {
        game::TravelData incoming;
        Rows originals;
        Array sets = data.get("sets", Array());
        for (int i = 0; i < sets.size(); ++i)
            if (!append_links(sets[i], incoming.sets.emplace_back(), originals)) return false;
        if (!append_links(data.get("common", Array()), incoming.common, originals)) return false;
        Dictionary items = data.get("items", Dictionary());
        Array keys = items.keys();
        for (int i = 0; i < keys.size(); ++i) {
            String key = keys[i];
            if (!key.is_valid_int()) return false;
            auto& indices = incoming.items[key.to_int()];
            Array order = items[key];
            for (int j = 0; j < order.size(); ++j) {
                int index = order[j];
                if (index < 0 || index >= sets.size()) return false;
                indices.push_back(index);
            }
        }
        travel = game::Travel(std::move(incoming));
        source = std::move(originals);
        return true;
    }

    int prepare(int item) {
        travel.prepare(item);
        return travel.selected();
    }

    Variant route(int start, const Array& goals) {
        std::vector<game::MapId> targets;
        for (int i = 0; i < goals.size(); ++i) targets.push_back(int(goals[i]));
        const auto& path = travel.find(travel.selected(), start, targets);
        if (path.empty()) return {};
        Array output;
        for (auto id : path) output.append(id);
        return output;
    }

    Array edge(int start, int goal, Vector2 hero) {
        auto result = travel.edge(start, goal, {hero.x, hero.y});
        if (!result) return {};
        auto row = source.find(key(*result));
        return row == source.end() ? Array{} : row->second;
    }

    int action(const Array& row, Vector2 hero) const {
        if (row.size() != 7) return int(game::Travel::Action::stop);
        return int(game::Travel::action(read_link(row), {hero.x, hero.y}));
    }

    int wait_action(double now, double deadline, bool retried) const {
        return int(game::Travel::wait_action(now, deadline, retried));
    }
};

class KtmGates : public RefCounted {
    GDCLASS(KtmGates, RefCounted)
    game::Gates gates;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("sample", "hero", "level", "portals", "maps"), &KtmGates::sample);
    }
public:
    Dictionary sample(Vector2 hero, int level, const Array& portals, const Dictionary& maps) {
        std::vector<game::Portal> rows;
        game::MapCatalog catalog;
        for (int i = 0; i < portals.size(); ++i) {
            Array row = portals[i];
            if (row.size() < 9) continue;
            int destination = row[4];
            Dictionary map = maps.get(String::num_int64(destination), Dictionary());
            if (map.is_empty()) continue;
            catalog.try_emplace(destination, game::MapInfo{{}, int(map.get("Level", 0))});
            rows.push_back({int(row[0]), {}, {float(row[2]), float(row[3])}, destination,
                            int(row[5]), {int(row[6]), int(row[7])}, double(row[8])});
        }
        // Godot batches the crossing test every two seconds. Do not marshal map rows per frame.
        auto event = gates.poll(2.0, {hero.x, hero.y}, level, rows, catalog);
        Dictionary result;
        if (!event) return result;
        if (!event->warning.empty()) {
            result["warning"] = String::utf8(event->warning.c_str());
        } else {
            result["key"] = event->key;
            result["map"] = event->map;
            result["x"] = event->exit.x;
            result["y"] = event->exit.y;
            result["distance"] = event->distance;
            result["radius"] = event->radius;
        }
        return result;
    }
};
} // namespace

void register_travel() {
    ClassDB::register_class<KtmTravel>();
    ClassDB::register_class<KtmGates>();
}
