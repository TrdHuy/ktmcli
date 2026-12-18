#pragma once

#include "bytes.hpp"
#include <ktmcore/serialization/message.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace ktmbridge {
namespace wire = ktmcore::serialization;

std::optional<wire::Value> from_variant(const godot::Variant& value, unsigned depth = 0);
godot::Variant to_variant(const wire::Value& value);
std::string utf8(const godot::String& text);
} // namespace ktmbridge
