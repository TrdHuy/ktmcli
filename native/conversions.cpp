#include "message.hpp"
#include <ktmcore/gameplay/conversions.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using Convert = game::Conversions;
using std::int64_t;

String text(const std::string& value) { return String::utf8(value.data(),int(value.size())); }
game::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }
Vector2 vector(game::Position point) { return {point.x,point.y}; }

// Directions, map scales, ticks and the labels the original formatters print.
class KtmConversions : public RefCounted {
    GDCLASS(KtmConversions,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("to_octant","sector"),&KtmConversions::to_octant);
        ClassDB::bind_method(D_METHOD("to_sector","octant"),&KtmConversions::to_sector);
        ClassDB::bind_method(D_METHOD("grid","point","cell"),&KtmConversions::grid);
        ClassDB::bind_method(D_METHOD("from_grid","index","cell"),&KtmConversions::from_grid);
        ClassDB::bind_method(D_METHOD("map_position","point","world","image"),&KtmConversions::map_position);
        ClassDB::bind_method(D_METHOD("world_position","pixel","world","image"),&KtmConversions::world_position);
        ClassDB::bind_method(D_METHOD("unix_seconds","ticks","offset"),&KtmConversions::unix_seconds);
        ClassDB::bind_method(D_METHOD("days","seconds"),&KtmConversions::days);
        ClassDB::bind_method(D_METHOD("duration","seconds","long_names","with_days"),&KtmConversions::duration);
        ClassDB::bind_method(D_METHOD("signed_label","value"),&KtmConversions::signed_label);
        ClassDB::bind_method(D_METHOD("decimal_label","value"),&KtmConversions::decimal_label);
    }
public:
    int64_t to_octant(int64_t sector) const { return Convert::to_octant(int(sector)); }
    int64_t to_sector(int64_t octant) const { return Convert::to_sector(int(octant)); }
    Vector2 grid(const Vector2& point,const Vector2& cell) const { return vector(Convert::grid(position(point),position(cell))); }
    Vector2 from_grid(const Vector2& index,const Vector2& cell) const { return vector(Convert::from_grid(position(index),position(cell))); }
    Vector2 map_position(const Vector2& point,const Vector2& world,const Vector2& image) const {
        return vector(Convert::map_position(position(point),position(world),position(image)));
    }
    Vector2 world_position(const Vector2& pixel,const Vector2& world,const Vector2& image) const {
        return vector(Convert::world_position(position(pixel),position(world),position(image)));
    }
    int64_t unix_seconds(int64_t ticks,int64_t offset) const { return Convert::unix_seconds(ticks,int(offset)); }
    String days(int64_t seconds) const { return text(Convert::days(seconds)); }
    String duration(int64_t seconds,bool long_names,bool with_days) const {
        return text(Convert::duration(seconds,long_names,with_days));
    }
    // Integers keep every digit; floats print like the original Single.
    String signed_label(const Variant& value) const {
        if (value.get_type()==Variant::INT) return text(Convert::signed_label(int64_t(value)));
        return text(Convert::signed_label(double(value)));
    }
    String decimal_label(const Variant& value) const {
        if (value.get_type()==Variant::NIL) return text(Convert::decimal_label(std::nullopt));
        return text(Convert::decimal_label(double(value)));
    }
};
} // namespace

void register_conversions() { ClassDB::register_class<KtmConversions>(); }
