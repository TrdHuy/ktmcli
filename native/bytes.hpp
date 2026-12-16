#pragma once

#include <ktmcore/serialization/bytes.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <algorithm>
#include <span>

namespace ktmbridge {
using godot::PackedByteArray;

inline std::span<const std::uint8_t> view(const PackedByteArray& data) {
    return {data.ptr(), static_cast<std::size_t>(data.size())};
}

inline PackedByteArray pack_view(std::span<const std::uint8_t> data) {
    PackedByteArray output;
    if (!data.empty()) {
        output.resize(data.size());
        std::copy(data.begin(), data.end(), output.ptrw());
    }
    return output;
}
inline PackedByteArray pack(const ktmcore::serialization::Bytes& data) {
    return pack_view(data);
}
} // namespace ktmbridge
