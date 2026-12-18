#include <ktmcore/gameplay/graph.hpp>
#include <ktmcore/gameplay/route.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include "ground.hpp"

namespace {
using godot::Array;
using godot::ClassDB;
using godot::D_METHOD;
using godot::PackedInt32Array;
using godot::Vector2i;
namespace game = ktmcore::gameplay;

class KtmNavigation : public godot::RefCounted {
    GDCLASS(KtmNavigation, godot::RefCounted)
    game::MapGraph graph;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("add_link", "source", "target", "cost"), &KtmNavigation::add_link);
        ClassDB::bind_method(D_METHOD("maps", "source", "goals", "linear"), &KtmNavigation::maps);
        ClassDB::bind_method(D_METHOD("route", "mask", "side", "start", "goal"), &KtmNavigation::route);
        ClassDB::bind_method(D_METHOD("walkable", "ground", "point"), &KtmNavigation::walkable);
    }
public:
    bool add_link(int source, int target, int cost) { return graph.add(source, target, cost); }
    Array maps(int source, const PackedInt32Array& goals, bool linear) const {
        Array result;
        for (auto id : graph.path(source, {goals.ptr(), static_cast<std::size_t>(goals.size())}, linear))
            result.push_back(id);
        return result;
    }
    bool walkable(const Array& ground, godot::Vector2 point) const {
        return ktmbridge::Ground(ground).walkable(point.x, point.y);
    }
    Array route(const godot::PackedByteArray& mask, int side, Vector2i start, Vector2i goal) const {
        Array result;
        game::Route search(ktmbridge::view(mask), side);
        search.configure_scene();
        const auto path = search.find({start.x, start.y}, {goal.x, goal.y});
        for (auto p : search.smooth(path)) result.push_back(Vector2i(p.x, p.y));
        return result;
    }
};
} // namespace

void register_navigation() { GDREGISTER_CLASS(KtmNavigation); }
