#include "message.hpp"

namespace ktmbridge {
using namespace godot;

std::string utf8(const String& text) {
    auto bytes = text.utf8();
    return {bytes.get_data(), static_cast<std::size_t>(bytes.length())};
}

std::optional<wire::Value> from_variant(const Variant& value, unsigned depth) {
    if (depth > 192) return std::nullopt;
    using wire::Value;
    switch (value.get_type()) {
    case Variant::NIL: return Value{};
    case Variant::INT: return Value{static_cast<std::int64_t>(value)};
    case Variant::BOOL: return Value{static_cast<bool>(value)};
    case Variant::FLOAT: return Value{static_cast<double>(value)};
    case Variant::STRING: return Value{utf8(value)};
    case Variant::PACKED_BYTE_ARRAY: {
        const PackedByteArray bytes = value;
        const auto data = view(bytes);
        return Value{wire::Bytes(data.begin(), data.end())};
    }
    case Variant::ARRAY: {
        const Array list = value;
        wire::List result;
        result.reserve(list.size());
        for (int i = 0; i < list.size(); ++i) {
            auto element = from_variant(list[i], depth + 1);
            if (!element) return std::nullopt;
            result.push_back(std::move(*element));
        }
        return Value{std::move(result)};
    }
    case Variant::DICTIONARY: {
        const Dictionary dict = value;
        const Array keys = dict.keys();
        wire::Object result;
        result.reserve(keys.size());
        for (int i = 0; i < keys.size(); ++i) {
            if (keys[i].get_type() != Variant::INT) return std::nullopt;
            const std::int64_t id = keys[i];
            if (id < INT32_MIN || id > INT32_MAX) return std::nullopt;
            auto element = from_variant(dict[keys[i]], depth + 1);
            if (!element) return std::nullopt;
            result.emplace_back(id, std::move(*element));
        }
        return Value{std::move(result)};
    }
    default: return std::nullopt;
    }
}

Variant to_variant(const wire::Value& value) {
    if (auto list = std::get_if<wire::List>(&value.data)) {
        Array result;
        for (const auto& element : *list) result.push_back(to_variant(element));
        return result;
    }
    if (auto object = std::get_if<wire::Object>(&value.data)) {
        Dictionary result;
        for (const auto& [key, element] : *object) result[key] = to_variant(element);
        return result;
    }
    if (auto text = std::get_if<std::string>(&value.data)) return String::utf8(text->data(), text->size());
    if (auto bytes = std::get_if<wire::Bytes>(&value.data)) return pack(*bytes);
    if (auto n = std::get_if<std::int64_t>(&value.data)) return *n;
    if (auto b = std::get_if<bool>(&value.data)) return *b;
    if (auto d = std::get_if<double>(&value.data)) return *d;
    return {};
}
} // namespace ktmbridge
