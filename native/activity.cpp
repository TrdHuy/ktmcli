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

std::vector<protocol::Step> steps(const Array& rows, int id = 1, int threshold = 2) {
    std::vector<protocol::Step> result;
    result.reserve(rows.size());
    for (int i = 0; i < rows.size(); ++i) {
        const Dictionary row = rows[i];
        result.push_back({static_cast<int>(row[id]), static_cast<int>(row[threshold])});
    }
    return result;
}

class KtmActivityCodec : public RefCounted {
    GDCLASS(KtmActivityCodec, RefCounted)

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("items", "text"), &KtmActivityCodec::items);
        ClassDB::bind_method(D_METHOD("received", "text", "index"), &KtmActivityCodec::received);
        ClassDB::bind_method(D_METHOD("hint", "text"), &KtmActivityCodec::hint);
        ClassDB::bind_method(D_METHOD("day_state", "record", "day"), &KtmActivityCodec::day_state);
        ClassDB::bind_method(D_METHOD("update_day", "text", "day", "value"), &KtmActivityCodec::update_day);
        ClassDB::bind_method(D_METHOD("quote_price", "tab", "item", "prices"), &KtmActivityCodec::quote_price);
        ClassDB::bind_method(D_METHOD("reward_state", "rows", "progress", "flags", "id", "by_level"), &KtmActivityCodec::reward_state);
        ClassDB::bind_method(D_METHOD("online", "record", "received", "now"), &KtmActivityCodec::online);
        ClassDB::bind_method(D_METHOD("week", "record"), &KtmActivityCodec::week);
        ClassDB::bind_method(D_METHOD("rounds", "packet"), &KtmActivityCodec::rounds);
        ClassDB::bind_method(D_METHOD("prayer", "packet"), &KtmActivityCodec::prayer);
        ClassDB::bind_method(D_METHOD("shells", "packet"), &KtmActivityCodec::shells);
    }

public:
    Array items(const String& text) const {
        Array result;
        for (const auto& [id, amount] : protocol::items(ktmbridge::utf8(text)))
            result.push_back(Array::make(id, amount));
        return result;
    }

    Array received(const String& text, int index) const {
        auto value = protocol::received(ktmbridge::utf8(text), index);
        return Array::make(value.valid, value.id, value.amount);
    }

    bool hint(const Variant& text) const {
        return text.get_type() == Variant::STRING && protocol::hint(ktmbridge::utf8(text));
    }

    Variant day_state(const Dictionary& record, int day) const {
        auto value = protocol::day_state(ktmbridge::utf8(record[3]), record[2], day);
        return value ? Variant(*value) : Variant{};
    }

    String update_day(const String& text, int day, int value) const {
        return protocol::update_day(ktmbridge::utf8(text), day, value).c_str();
    }

    Dictionary quote_price(const Dictionary& tab, const Dictionary& item, const Dictionary& prices) const {
        const int listed = prices.get(item[2], 0);
        const int discount = tab[5];
        Dictionary result;
        result["original"] = listed;
        result["price"] = protocol::quote_price(listed, item.get(12, 0), tab[4], discount);
        result["discount"] = discount > 0;
        return result;
    }

    Dictionary reward_state(const Array& rows, int progress, const Array& flags, int id, bool by_level) const {
        std::vector<std::uint32_t> bits;
        for (int i = 0; i < flags.size(); ++i) bits.push_back(static_cast<std::int64_t>(flags[i]));
        auto state = protocol::reward_state(steps(rows), progress, bits, id, by_level);
        Dictionary result;
        result["available"] = state.available;
        result["state"] = state.state;
        return result;
    }

    Dictionary online(const Dictionary& record, std::int64_t received, std::int64_t now) const {
        const Array rows = record[3];
        auto state = protocol::online_reward(steps(rows), record[4], record[5], received, now);
        Dictionary result;
        result["seconds"] = state.seconds;
        result["available"] = state.available;
        result["next"] = state.next;
        result["current"] = state.current;
        result["info"] = Variant{};
        if (state.current >= 0) {
            for (int i = 0; i < rows.size(); ++i) {
                const Dictionary row = rows[i];
                if (static_cast<int>(row[1]) == state.current) {
                    result["info"] = row;
                    break;
                }
            }
        }
        return result;
    }

    Dictionary week(const Dictionary& record) const {
        const Array rows = record[1];
        auto state = protocol::weekly_reward(steps(rows, 2, 3), record[4], record[5]);
        Dictionary result;
        result["available"] = state.available;
        result["info"] = state.index ? rows[*state.index] : Variant{};
        return result;
    }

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
