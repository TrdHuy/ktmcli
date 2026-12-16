#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/gameplay/geometry.hpp>
#include <ktmcore/gameplay/motion.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
namespace geo = game::geometry;

game::Position position(Vector2 value) { return {value.x, value.y}; }
Vector2 vector(game::Position p) { return {p.x, p.y}; }
Variant checked(std::optional<game::Point> point) {
    return point ? Variant(Vector2i(point->x, point->y)) : Variant{};
}

class KtmSpatial : public RefCounted {
    GDCLASS(KtmSpatial, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("motion_sample","intent","now","locked","last","previous","held","facing"), &KtmSpatial::motion_sample);
        ClassDB::bind_method(D_METHOD("heading","step"), &KtmSpatial::heading);
        ClassDB::bind_method(D_METHOD("motion_sector","degrees"), &KtmSpatial::motion_sector);
        ClassDB::bind_method(D_METHOD("follow_point","origin","target","speed","walk"), &KtmSpatial::follow_point);
        ClassDB::bind_method(D_METHOD("cycle_ms","speed"), &KtmSpatial::cycle_ms);
        ClassDB::bind_method(D_METHOD("should_walk","current","maximum"), &KtmSpatial::should_walk);
        ClassDB::bind_method(D_METHOD("truncate_point","point"), &KtmSpatial::truncate_point);
        ClassDB::bind_method(D_METHOD("ceiling","point"), &KtmSpatial::ceiling);
        ClassDB::bind_method(D_METHOD("nearest","point"), &KtmSpatial::nearest);
        ClassDB::bind_method(D_METHOD("approach","hero","target"), &KtmSpatial::approach);
        ClassDB::bind_method(D_METHOD("camera","point","velocity","tracking","target","dt","smooth"), &KtmSpatial::camera);
        ClassDB::bind_method(D_METHOD("positions","kind","rows"), &KtmSpatial::positions);
        ClassDB::bind_method(D_METHOD("octant","degrees"), &KtmSpatial::octant);
        ClassDB::bind_method(D_METHOD("sector","degrees"), &KtmSpatial::sector);
        ClassDB::bind_method(D_METHOD("turn_steps","start","finish"), &KtmSpatial::turn_steps);
        ClassDB::bind_method(D_METHOD("axis","direction","steps"), &KtmSpatial::axis);
    }
public:
    Array motion_sample(Vector2 intent, std::int64_t now, bool locked, std::int64_t last,
                        int previous, bool held, int facing) const {
        game::Motion state;
        state.last = last;
        state.previous = previous;
        state.held = held;
        state.facing = facing;
        const auto command = state.sample(position(intent),now,locked);
        return Array::make(command,state.last,state.previous,state.held,state.facing);
    }
    int heading(Vector2 step) const { return game::Motion::heading(position(step)); }
    int motion_sector(double degrees) const { return game::Motion::sector(degrees); }
    Vector2 follow_point(Vector2 origin, Vector2 target, int speed, bool walk) const {
        return vector(game::Motion::follow_point(position(origin),position(target),speed,walk));
    }
    double cycle_ms(int speed) const { return game::Motion::cycle_ms(speed); }
    bool should_walk(int current, int maximum) const { return game::Motion::should_walk(current,maximum); }
    Variant truncate_point(Vector2 point) const { return checked(position(point).truncate()); }
    Variant ceiling(Vector2 point) const { return checked(position(point).ceiling()); }
    Variant nearest(Vector2 point) const { return checked(position(point).nearest()); }
    Variant approach(Vector2 hero, Vector2 target) const {
        auto p = game::approach(position(hero), position(target));
        return p ? Variant(vector(game::Position::from(*p))) : Variant{};
    }
    Array camera(Vector2 point, Vector2 velocity, bool tracking, Vector2 target, double dt, bool smooth) const {
        game::CameraFollow state{position(point), position(velocity), tracking};
        state.advance(position(target),dt,smooth);
        return Array::make(vector(state.point),vector(state.velocity),state.tracking);
    }
    Dictionary positions(int kind, const Array& rows) const {
        if (kind < 0 || kind > 2) return {};
        auto type = static_cast<game::LandmarkKind>(kind);
        game::MapPoints index;
        for (int i=0; i<rows.size(); ++i) {
            const Array row = rows[i];
            if (row.size()<4) continue;
            index.add(type,{int(row[0]),{}, {float(row[2]),float(row[3])}});
        }
        Dictionary result;
        for (const auto& row : index.rows(type))
            result[row.id] = vector(*index.lookup(type,row.id));
        return result;
    }
    int octant(double degrees) const { return geo::octant(degrees); }
    int sector(double degrees) const { return geo::sector(degrees); }
    Vector2 axis(int direction, int steps) const { return vector(geo::axis(direction,steps)); }
    Array turn_steps(int start, int finish) const {
        Array result;
        for (int n : geo::turn_steps(start,finish)) result.append(n);
        return result;
    }
};
}
void register_spatial() {
    ClassDB::register_class<KtmSpatial>();
}
