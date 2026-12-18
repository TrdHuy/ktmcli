#include <ktmcore/serialization/framing.hpp>
#include <ktmcore/protocol/dispatch.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include "bytes.hpp"

namespace {
using godot::Array;
using godot::ClassDB;
using godot::D_METHOD;
using godot::PackedByteArray;
namespace wire = ktmcore::serialization;

using ktmbridge::pack;
using ktmbridge::view;

class KtmFrameCodec : public godot::RefCounted {
    GDCLASS(KtmFrameCodec, godot::RefCounted)

    wire::ServerFrameReader reader;
    ktmcore::protocol::DispatchTable dispatch;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure_dispatch", "boundaries"), &KtmFrameCodec::configure_dispatch);
        ClassDB::bind_method(D_METHOD("accepts", "command", "body"), &KtmFrameCodec::accepts);
        ClassDB::bind_method(D_METHOD("encode", "command", "body", "ticks", "mask", "offset"),
                             &KtmFrameCodec::encode);
        ClassDB::bind_method(D_METHOD("feed", "chunk", "offset"), &KtmFrameCodec::feed);
        ClassDB::bind_method(D_METHOD("failed"), &KtmFrameCodec::failed);
        ClassDB::bind_method(D_METHOD("reset"), &KtmFrameCodec::reset);
    }

public:
    bool configure_dispatch(const godot::PackedInt32Array& boundaries) {
        std::vector<std::uint32_t> ranges;
        for (int i = 0; i < boundaries.size(); ++i) ranges.push_back(boundaries[i]);
        return dispatch.configure(std::move(ranges), {{1, ':'}, {20, ':'}}, {50079});
    }

    bool accepts(std::int32_t command, const PackedByteArray& payload) const {
        return dispatch.accepts(command, view(payload));
    }

    PackedByteArray encode(std::uint16_t command, const PackedByteArray& body,
                           std::uint32_t ticks, std::uint8_t mask, std::uint16_t offset) const {
        return pack(wire::encode_client_frame(command, view(body), ticks, mask, offset));
    }

    Array feed(const PackedByteArray& chunk, std::uint16_t offset) {
        Array result;
        for (const auto& frame : reader.feed(view(chunk), offset)) {
            result.push_back(Array::make(frame.command, pack(frame.body)));
        }
        return result;
    }

    bool failed() const { return reader.failed(); }
    void reset() { reader.reset(); }
};
} // namespace

void register_framing() {
    GDREGISTER_CLASS(KtmFrameCodec);
}
