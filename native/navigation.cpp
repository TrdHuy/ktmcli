#include <ktmcore/gameplay/graph.hpp>
#include <ktmcore/gameplay/route.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include "ground.hpp"
#include <algorithm>
#include <cstdlib>

namespace {
using godot::Array;
using godot::ClassDB;
using godot::D_METHOD;
using godot::PackedInt32Array;
using godot::Vector2i;
namespace game = ktmcore::gameplay;
using game::Point;

constexpr int CELL = 20;

Point cell_of(Point p) { return {p.x/CELL, p.y/CELL}; }
Point middle(Point cell) { return {cell.x*CELL + CELL/2, cell.y*CELL + CELL/2}; }

// Every cell under the straight walk from a to b is free. A pose is truncated
// to whole pixels, so a point on the border belongs to the higher cell.
bool clear(const game::Route& grid, Point a, Point b) {
    const std::int64_t dx = std::abs(b.x-a.x), dy = std::abs(b.y-a.y);
    const int sx = b.x < a.x ? -1 : 1, sy = b.y < a.y ? -1 : 1;
    const Point end = cell_of(b);
    for (Point c = cell_of(a);;) {
        if (!grid.cost(c)) return false;
        if (c == end) return true;
        // Compare the two border crossings as fractions of the walk.
        const auto across = std::abs((c.x + (sx > 0))*CELL - a.x)*dy;
        const auto along = std::abs((c.y + (sy > 0))*CELL - a.y)*dx;
        const bool step_x = c.y == end.y || (c.x != end.x && across <= along);
        const bool step_y = c.x == end.x || (c.y != end.y && along <= across);
        if (step_x && step_y && (!grid.cost({c.x+sx,c.y}) || !grid.cost({c.x,c.y+sy}))) return false;
        c.x += step_x ? sx : 0;
        c.y += step_y ? sy : 0;
    }
}

class KtmNavigation : public godot::RefCounted {
    GDCLASS(KtmNavigation, godot::RefCounted)
    game::MapGraph graph;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("add_link", "source", "target", "cost"), &KtmNavigation::add_link);
        ClassDB::bind_method(D_METHOD("maps", "source", "goals", "linear"), &KtmNavigation::maps);
        ClassDB::bind_method(D_METHOD("route", "mask", "side", "origin", "target"), &KtmNavigation::route);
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
    // Whole-pixel points from origin to target, both included. Unity joined cell corners after testing the
    // line between cells, so the walk ran through walls (KiemTheMobile#401). Here each leg is tested as walked.
    Array route(const godot::PackedByteArray& mask, int side, Vector2i origin, Vector2i target) const {
        const Point from{origin.x, origin.y}, to{target.x, target.y};
        game::Route search(ktmbridge::view(mask), side);
        search.configure_scene();
        game::Route::Path cells;
        search.debug_path = true;
        search.visit = [&](const game::RouteVisit& step) { cells.push_back(step.cell); };
        search.find(cell_of(from), cell_of(to));
        Array result;
        if (cells.empty()) return result;
        std::reverse(cells.begin(), cells.end());
        game::Route::Path stops;
        for (std::size_t i = 0; i < cells.size(); ++i) {
            // Go round a wall corner where one of the two side cells is free.
            if (i && cells[i-1].x != cells[i].x && cells[i-1].y != cells[i].y)
                for (Point side_cell : {Point{cells[i].x, cells[i-1].y}, Point{cells[i-1].x, cells[i].y}})
                    if (search.cost(side_cell)) {
                        stops.push_back(middle(side_cell));
                        break;
                    }
            stops.push_back(middle(cells[i]));
        }
        stops.push_back(to);
        result.push_back(origin);
        Point last = from;
        for (std::size_t i = 0; i < stops.size(); ++i) {
            // Keep the furthest stop in sight, looking a little past the first hidden one.
            for (std::size_t next = i+1, hidden = 0; next < stops.size() && hidden < 40; ++next) {
                if (clear(search, last, stops[next])) {
                    i = next;
                    hidden = 0;
                } else ++hidden;
            }
            last = stops[i];
            result.push_back(Vector2i(last.x, last.y));
        }
        return result;
    }
};
} // namespace

void register_navigation() { GDREGISTER_CLASS(KtmNavigation); }
