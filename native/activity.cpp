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

    protocol::Monthly card;
    Array gifts;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("bonuses","data"), &KtmActivityCodec::bonuses);
        ClassDB::bind_method(D_METHOD("bonus_update","reply","rows"), &KtmActivityCodec::bonus_update);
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
        ClassDB::bind_method(D_METHOD("card_load","data"), &KtmActivityCodec::card_load);
        ClassDB::bind_method(D_METHOD("card_request","action","day","role"), &KtmActivityCodec::card_request);
        ClassDB::bind_method(D_METHOD("card_reply","text"), &KtmActivityCodec::card_reply);
        ClassDB::bind_method(D_METHOD("event_request","op","data"), &KtmActivityCodec::event_request);
        ClassDB::bind_method(D_METHOD("draw_status","values"), &KtmActivityCodec::draw_status);
    }

public:
    Array bonuses(const Dictionary& data) const {
        Array result;
        Dictionary overview;
        constexpr std::pair<int,int> pages[] = {{1,3},{27,4},{38,2},{39,1}};
        for (const auto& [kind,index] : pages) {
            if (data[index].get_type() != Variant::DICTIONARY) continue;
            const Dictionary page = data[index];
            auto field = page[kind == 1 ? 4 : 2];
            if (field.get_type() != Variant::STRING) continue;
            const String text = field;
            std::vector<protocol::Prize> prizes;
            if (page[1].get_type() == Variant::ARRAY) {
                const Array gifts = page[1];
                for (int i = 0; i < gifts.size(); ++i) {
                    const Dictionary row = gifts[i];
                    auto goods = row.get(3,{});
                    prizes.push_back({row[1],row[2],goods.get_type() == Variant::STRING ? ktmbridge::utf8(goods) : ""});
                }
            }
            auto decoded = protocol::bonus_page(static_cast<protocol::BonusKind>(kind),ktmbridge::utf8(text),
                                                prizes,text.get_slice(":",1).to_int());
            if (decoded.invalid_total) overview["invalid_total"] = true;
            if (!decoded.summary) continue;
            Dictionary summary;
            summary["hint"] = decoded.summary->hint;
            summary["amount"] = decoded.summary->amount;
            overview[kind] = summary;
            for (const auto& value : decoded.rows) {
                Dictionary row;
                row["activity"] = kind;
                row["id"] = value.prize.id;
                row["state"] = value.state;
                row["goods"] = String::utf8(value.prize.goods.data(),value.prize.goods.size());
                row["threshold"] = value.prize.threshold;
                row["amount"] = value.amount;
                result.append(row);
            }
        }
        return Array::make(result,overview);
    }

    Array bonus_update(const String& reply, const Array& rows) const {
        std::vector<protocol::BonusRow> entries;
        for (int i = 0; i < rows.size(); ++i) {
            const Dictionary row = rows[i];
            const int64_t id = row["activity"];
            entries.push_back({static_cast<protocol::BonusKind>(id),{},row["state"],0});
        }
        auto update = protocol::bonus_update(ktmbridge::utf8(reply),entries);
        if (update.error)
            return Array::make(false,Array::make(static_cast<int64_t>(*update.activity),*update.error));
        if (update.changed) {
            for (int i = 0; i < rows.size(); ++i) {
                Dictionary row = rows[i];
                row["state"] = entries[i].state;
            }
        }
        return Array::make(update.changed,Variant());
    }
    Array card_load(const Dictionary& data) {
        if (data.get(5,{}).get_type() != Variant::DICTIONARY) return {};
        const Dictionary config = data[5];
        if (config.get(1,{}).get_type() != Variant::ARRAY) return {};
        const Array rows = config[1];
        if (rows.is_empty()) return {};
        std::vector<int> ids;
        for (int i = 0; i < rows.size(); ++i) {
            const Dictionary row = rows[i];
            ids.push_back(row[1]);
        }
        gifts = rows.duplicate(true);
        const String days = data[3].get_type() == Variant::STRING ? String(data[3]) : String();
        card.load(data[1],data[2],ktmbridge::utf8(days),std::move(ids));
        return card_rows();
    }

    Array card_rows() const {
        Array result;
        for (int i = 0; i < gifts.size(); ++i) {
            const Dictionary gift = gifts[i];
            const int day = gift[1];
            Dictionary row;
            row["id"] = day;
            row["threshold"] = day;
            row["goods"] = gift[2].get_type() == Variant::STRING ? gift[2] : Variant("");
            row["state"] = card.status(day);
            row["available"] = card.state(day) == 0;
            result.append(row);
        }
        return result;
    }

    Array card_request(const String& action, int day, int64_t role) {
        if (action == "buy" && card.buy()) return Array::make(811,"");
        if (action == "claim") {
            if (auto text = card.claim(role,day)) return Array::make(851,String(text->c_str()));
        }
        return {};
    }

    Array card_reply(const String& text) {
        auto code = card.reply(ktmbridge::utf8(text));
        if (!code) return {};
        return Array::make(*code,card_rows());
    }

    Array event_request(const String& op, const Dictionary& data) const {
        if (op == "standings") {
            switch (static_cast<int>(data["event"])) {
            case 20: return Array::make(50064,"");
            case 21: return Array::make(50081,"");
            case 50: return Array::make(50124,"");
            default: return {};
            }
        }
        protocol::EventKind kind;
        int command;
        if (op == "shells") { kind = protocol::EventKind::shells; command = 50072; }
        else if (op == "rounds") { kind = protocol::EventKind::rounds; command = 50095; }
        else if (op == "draw") { kind = protocol::EventKind::draw; command = 50154; }
        else if (op == "prayer") { kind = protocol::EventKind::prayer; command = 50135; }
        else return {};
        auto text = protocol::event_request(kind,data["action"],data.get(op == "draw" ? "method" : "bet",0));
        if (!text) return {};
        return Array::make(command,String(text->c_str()));
    }

    int draw_status(const Array& values) const {
        const int64_t kind = values.is_empty() ? -1 : static_cast<int64_t>(values[0]);
        return static_cast<int>(protocol::draw_status(kind,values.size()));
    }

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
