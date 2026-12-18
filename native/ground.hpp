#pragma once

#include "bytes.hpp"
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <algorithm>
#include <cmath>
#include <cstdint>

namespace ktmbridge {

// The walk mask of one map as data: [mask, side, extent in cells]. The bytes
// are shared with the host, not copied. An empty array means no terrain.
class Ground {
    PackedByteArray mask;
    std::int64_t side{};
    godot::Vector2i extent;
public:
    explicit Ground(const godot::Array& data) {
        if (data.size() != 3) return;
        mask = PackedByteArray(data[0]);
        side = std::int64_t(data[1]);
        extent = godot::Vector2i(data[2]);
    }
    [[nodiscard]] bool present() const { return side > 0; }
    [[nodiscard]] bool walkable(float x, float y) const {
        if (!(x >= 0 && y >= 0 && x < float(extent.x*20) && y < float(extent.y*20))) return false;
        // The movement path casts to a world point before dividing by grid size.
        const auto column = std::int64_t(x)/20, row = std::int64_t(y)/20;
        return column < std::min<std::int64_t>(extent.x,side-1) && row < std::min<std::int64_t>(extent.y,side-1) &&
            mask.size() == side*side && mask[column*side+row] != 0;
    }
};
} // namespace ktmbridge
