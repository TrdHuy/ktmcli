#include "message.hpp"
#include <ktmcore/protocol/activity.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace protocol = ktmcore::protocol;

std::string_view view_text(const PackedByteArray& bytes) {
    if (bytes.is_empty()) return {};
    return {reinterpret_cast<const char*>(bytes.ptr()), static_cast<std::size_t>(bytes.size())};
}

Dictionary event(const protocol::Event& data) {
    Dictionary result;
    for (const auto& [key, value] : data) result[key.c_str()] = ktmbridge::to_variant(value);
    return result;
}

class KtmActivityCodec : public RefCounted {
    GDCLASS(KtmActivityCodec, RefCounted)

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("rounds", "packet"), &KtmActivityCodec::rounds);
        ClassDB::bind_method(D_METHOD("prayer", "packet"), &KtmActivityCodec::prayer);
        ClassDB::bind_method(D_METHOD("shells", "packet"), &KtmActivityCodec::shells);
    }

public:
    Dictionary rounds(const PackedByteArray& packet) const {
        return event(protocol::round_event(view_text(packet)));
    }

    Dictionary prayer(const PackedByteArray& packet) const {
        return event(protocol::prayer_event(view_text(packet)));
    }

    Dictionary shells(const PackedByteArray& packet) const {
        return event(protocol::shell_event(view_text(packet)));
    }
};
} // namespace

void register_activity() {
    GDREGISTER_CLASS(KtmActivityCodec);
}
