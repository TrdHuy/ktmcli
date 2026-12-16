#include "message.hpp"
#include <ktmcore/serialization/protobuf.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>

namespace {
using godot::Array;
using godot::ClassDB;
using godot::D_METHOD;
using godot::PackedByteArray;
using godot::Variant;
namespace wire = ktmcore::serialization;

// Tuples keep occurrence order and duplicate tags without importing the game schema.
class KtmProtobufCodec : public godot::RefCounted {
    GDCLASS(KtmProtobufCodec, godot::RefCounted)

    wire::Schema schema;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure", "types", "defaults"), &KtmProtobufCodec::configure);
        ClassDB::bind_method(D_METHOD("encode_message", "name", "data"), &KtmProtobufCodec::encode_message);
        ClassDB::bind_method(D_METHOD("decode_message", "name", "bytes", "required"),
                             &KtmProtobufCodec::decode_message);
        ClassDB::bind_method(D_METHOD("encode", "fields"), &KtmProtobufCodec::encode);
        ClassDB::bind_method(D_METHOD("decode", "bytes"), &KtmProtobufCodec::decode);
        ClassDB::bind_method(D_METHOD("split_ticks", "ticks"), &KtmProtobufCodec::split_ticks);
        ClassDB::bind_method(D_METHOD("join_ticks", "delta", "scale"), &KtmProtobufCodec::join_ticks);
    }

public:
    bool configure(const godot::Dictionary& types, const godot::Dictionary& defaults) {
        wire::Schema next;
        const Array names = types.keys();
        for (int i = 0; i < names.size(); ++i) {
            if (names[i].get_type() != Variant::STRING || types[names[i]].get_type() != Variant::STRING)
                return false;
            auto& layout = next[ktmbridge::utf8(names[i])];
            const godot::String description = types[names[i]];
            const auto fields = description.split(" ");
            for (int j = 0; j < fields.size(); ++j) layout.types.push_back(ktmbridge::utf8(fields[j]));
            if (defaults.has(names[i])) {
                auto initial = ktmbridge::from_variant(defaults[names[i]]);
                if (!initial || !std::holds_alternative<wire::Object>(initial->data)) return false;
                layout.defaults = std::move(std::get<wire::Object>(initial->data));
            }
        }
        schema = std::move(next);
        return true;
    }

    Variant decode_message(const godot::String& name, const PackedByteArray& bytes,
                           const Array& required) const {
        std::vector<std::uint32_t> fields;
        for (int i = 0; i < required.size(); ++i) {
            if (required[i].get_type() != Variant::INT) return {};
            fields.push_back(static_cast<std::uint32_t>(required[i]));
        }
        auto result = wire::decode_message(schema, ktmbridge::utf8(name), ktmbridge::view(bytes),
                                            std::move(fields));
        return result ? ktmbridge::to_variant(wire::Value{std::move(*result)}) : Variant{};
    }

    Variant encode_message(const godot::String& name, const godot::Dictionary& data) const {
        auto object = ktmbridge::from_variant(data);
        if (!object) return {};
        auto bytes = wire::encode_message(schema, ktmbridge::utf8(name), std::get<wire::Object>(object->data));
        return bytes ? Variant(ktmbridge::pack(*bytes)) : Variant{};
    }

    Variant encode(const Array& fields) const {
        wire::Bytes output;
        for (int i = 0; i < fields.size(); ++i) {
            if (fields[i].get_type() != Variant::ARRAY) return {};
            const Array row = fields[i];
            if (row.size() != 3 || row[0].get_type() != Variant::INT ||
                row[1].get_type() != Variant::INT) return {};
            const std::int64_t number = row[0];
            if (number < 1 || number >= (1 << 29)) return {};
            wire::ProtoField field{static_cast<std::uint32_t>(number), {}};
            switch (static_cast<std::int64_t>(row[1])) {
            case 0:
                if (row[2].get_type() != Variant::INT) return {};
                field.value = static_cast<std::uint64_t>(row[2]);
                break;
            case 1:
                if (row[2].get_type() != Variant::FLOAT) return {};
                field.value = static_cast<double>(row[2]);
                break;
            case 2: {
                if (row[2].get_type() != Variant::PACKED_BYTE_ARRAY) return {};
                const PackedByteArray bytes = row[2];
                const auto data = ktmbridge::view(bytes);
                field.value = wire::Bytes(data.begin(), data.end());
                break;
            }
            case 5:
                if (row[2].get_type() != Variant::FLOAT) return {};
                field.value = static_cast<float>(row[2]);
                break;
            default:
                return {};
            }
            if (!wire::append_field(output, field)) return {};
        }
        return ktmbridge::pack(output);
    }

    Variant decode(const PackedByteArray& data) const {
        auto bytes = ktmbridge::view(data);
        Array result;
        while (!bytes.empty()) {
            auto field = wire::read_field(bytes);
            if (!field) return {};
            const auto index = field->number;
            if (auto value = std::get_if<std::uint64_t>(&field->value)) {
                result.push_back(Array::make(index, 0, static_cast<std::int64_t>(*value)));
            } else if (auto value = std::get_if<double>(&field->value)) {
                result.push_back(Array::make(index, 1, *value));
            } else if (auto value = std::get_if<wire::Bytes>(&field->value)) {
                result.push_back(Array::make(index, 2, ktmbridge::pack(*value)));
            } else {
                result.push_back(Array::make(index, 5, std::get<float>(field->value)));
            }
        }
        return result;
    }

    Variant split_ticks(std::int64_t ticks) const {
        auto fields = wire::split_ticks(ticks);
        if (!fields) return {};
        return Array::make(fields->delta, fields->scale);
    }

    Variant join_ticks(std::int64_t delta, std::int64_t scale) const {
        if (delta < 0 || scale < 0 || scale > UINT32_MAX) return {};
        auto result = wire::join_ticks({static_cast<std::uint64_t>(delta), static_cast<std::uint32_t>(scale)});
        return result ? Variant(*result) : Variant{};
    }
};
} // namespace

void register_protobuf() {
    GDREGISTER_CLASS(KtmProtobufCodec);
}
