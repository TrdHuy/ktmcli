#include <ktmcore/gameplay/buffs.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/vector2.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

game::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }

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
}
