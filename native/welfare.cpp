#include "message.hpp"
#include <ktmcore/protocol/welfare.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;

Array list(const Variant& value) {
    return value.get_type() == Variant::ARRAY ? Array(value) : Array();
}

std::string text(const Variant& value) {
    return value.get_type() == Variant::STRING ? ktmbridge::utf8(value) : std::string();
}

class KtmWelfare : public RefCounted {
    GDCLASS(KtmWelfare, RefCounted)
    proto::Welfare page;
    proto::WelfareTabs tabs;
    int category = 0;
    bool open = false;
    bool refresh = false;
    bool pending = false;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("daily","code","data","now"), &KtmWelfare::daily);
        ClassDB::bind_method(D_METHOD("milestones","code","data","level"), &KtmWelfare::milestones);
        ClassDB::bind_method(D_METHOD("roll","reply","now"), &KtmWelfare::roll);
        ClassDB::bind_method(D_METHOD("reward","reply"), &KtmWelfare::reward);
        ClassDB::bind_method(D_METHOD("snapshot","now","delta"), &KtmWelfare::snapshot);
        ClassDB::bind_method(D_METHOD("claim","role","id"), &KtmWelfare::claim);
        ClassDB::bind_method(D_METHOD("open_tab","code"), &KtmWelfare::open_tab);
        ClassDB::bind_method(D_METHOD("tab_reply","code"), &KtmWelfare::tab_reply);
    }

public:
    bool open_tab(int code) { return tabs.open(code); }

    Array tab_reply(int code) {
        (void)tabs.receive(code);
        return Array::make(tabs.waiting(),tabs.replied());
    }

    Array claim(int64_t role, int64_t id) const {
        auto payload = page.claim(role,id);
        if (!payload) return {};
        return Array::make(category+1,String(payload->c_str()));
    }

    void daily(int code, const Dictionary& data, int64_t now) {
        const bool online = code == 541;
        category = code;
        const Array values = list(data[online ? 3 : 1]);
        std::vector<proto::Prize> gifts;
        for (int i = 0; i < values.size(); ++i) {
            const Dictionary row = values[i];
            const Array prizes = list(row[online ? 3 : 1]);
            std::string labels;
            for (int j = 0; j < prizes.size(); ++j) {
                const Dictionary prize = prizes[j];
                if (!labels.empty()) labels += '|';
                labels += std::to_string(static_cast<int64_t>(prize[1])) + "," + std::to_string(static_cast<int64_t>(prize[2]));
            }
            gifts.push_back({row[online ? 1 : 2],row[online ? 2 : 3],std::move(labels)});
        }
        open = data[online ? 2 : 3];
        page.daily(online,open,data[4],data[5],text(data[6]),std::move(gifts),now);
        pending = true;
    }

    void milestones(int code, const Dictionary& data, int level) {
        const bool by_level = code == 634;
        category = code;
        const Array values = list(data[1]);
        std::vector<proto::Prize> gifts;
        for (int i = 0; i < values.size(); ++i) {
            const Dictionary row = values[i];
            gifts.push_back({row[1],row[2],text(row[3])});
        }
        std::vector<uint32_t> flags;
        if (by_level) {
            const Array words = list(data[2]);
            for (int i = 0; i < words.size(); ++i) flags.push_back(static_cast<uint32_t>(words[i]));
        } else flags.push_back(static_cast<uint32_t>(data[5]));
        open = by_level || static_cast<bool>(data[3]);
        page.milestones(by_level,by_level ? level : static_cast<int>(data[4]),std::move(flags),std::move(gifts));
        pending = refresh = true;
    }

    void roll(const String& reply, int64_t now) {
        if (page.roll(ktmbridge::utf8(reply),now)) pending = true;
    }

    Variant reward(const String& reply) {
        auto code = page.reward(ktmbridge::utf8(reply));
        if (code && *code == 1) {
            refresh = false;
            pending = true;
        }
        return code ? Variant(*code) : Variant{};
    }

    Dictionary snapshot(int64_t now, double delta) {
        if (page.advance(now,delta)) pending = true;
        if (!pending) return {};
        pending = false;
        Dictionary result;
        result["kind"] = category;
        result["record"] = page.record();
        result["open"] = open;
        Array rows;
        for (const auto& entry : page.rows()) {
            Dictionary row;
            row["id"] = entry.prize.id;
            row["threshold"] = entry.prize.threshold;
            row["goods"] = String::utf8(entry.prize.goods.data(),entry.prize.goods.size());
            row["state"] = entry.state;
            rows.append(row);
        }
        result["rows"] = rows;
        if (category == 541 || category == 543) {
            const auto& rolling = page.rolling();
            result["step"] = page.step();
            result["received_ms"] = page.received_ms();
            result["rolling"] = rolling.has_value();
            result["roll_id"] = rolling ? rolling->step : -1;
            result["prize"] = rolling ? String::utf8(rolling->goods.data(),rolling->goods.size()) : String();
        } else {
            result["refresh"] = refresh;
            result["hint"] = page.hint();
        }
        return result;
    }
};
} // namespace

void register_welfare() {
    GDREGISTER_CLASS(KtmWelfare);
}
