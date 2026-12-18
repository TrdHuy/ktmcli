#include "message.hpp"
#include <ktmcore/protocol/dialog.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;

class KtmDialog : public RefCounted {
    GDCLASS(KtmDialog, RefCounted)
    proto::Dialog dialog;
    Dictionary view;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("receive","command","data","catalog"), &KtmDialog::receive);
        ClassDB::bind_method(D_METHOD("take","residents"), &KtmDialog::take);
        ClassDB::bind_method(D_METHOD("reply","intent"), &KtmDialog::reply);
        ClassDB::bind_method(D_METHOD("reset"), &KtmDialog::reset);
    }

public:
    void reset() {
        dialog.reset();
        view = Dictionary();
    }

    void receive(int command, const Dictionary& data, const Dictionary& catalog) {
        if (command == 50033) {
            dialog.close();
            view = Dictionary();
            return;
        }
        const bool item = command == 50030;
        if (!item && command != 50005) return;
        const int start = item ? 4 : 3;
        if (data.get(start,{}).get_type() != Variant::STRING) return;
        const int64_t actor = data[2];
        proto::DialogIdentity identity{data[1],item ? 0 : actor,{}};
        Dictionary next;
        next["id"] = identity.id;
        next["npc"] = identity.npc;
        next["title"] = "";
        if (item) {
            const String key = String::num_int64(actor);
            if (!catalog.has(key)) return;
            const Dictionary product = catalog[key];
            next["title"] = product["Name"];
            next["item_id"] = actor;
            next["db_id"] = data[3];
            identity.item = proto::ItemIdentity{actor,data[3]};
        }
        const auto options = data.get(start+1,{});
        const Dictionary choices = options.get_type() == Variant::DICTIONARY ? Dictionary(options) : Dictionary();
        const auto rewards = data.get(start+2,{});
        const Array rows = rewards.get_type() == Variant::ARRAY ? Array(rewards) : Array();
        auto values = ktmbridge::from_variant(rows);
        auto params = ktmbridge::from_variant(data.get(start+4,{}));
        if (!values || !params) return;
        proto::DialogInput input{identity,{},std::move(std::get<ktmbridge::wire::List>(values->data)),
                                 data.get(start+3,false),std::move(*params)};
        const Array keys = choices.keys();
        for (int i = 0; i < keys.size(); ++i) input.choices.insert(static_cast<int64_t>(keys[i]));
        Array items;
        for (int i = 0; i < rows.size(); ++i) {
            const Dictionary row = rows[i];
            Dictionary reward;
            reward["id"] = row[1];
            reward["quantity"] = row[2];
            reward["bound"] = row[3];
            items.append(reward);
        }
        dialog.open(std::move(input));
        next["body"] = data[start];
        next["selectable"] = dialog.selectable();
        next["choices"] = dialog.selectable() ? Dictionary() : choices.duplicate();
        next["items"] = items;
        view = next;
    }

    Dictionary take(const Dictionary& residents) {
        switch (dialog.take()) {
        case proto::DialogUpdate::none: return {};
        case proto::DialogUpdate::close: {
            Dictionary result;
            result["close"] = true;
            return result;
        }
        case proto::DialogUpdate::open: break;
        }
        Dictionary result = view;
        view = Dictionary();
        const int64_t npc = result["npc"];
        if (npc > 0 && residents.has(npc)) {
            const Variant record = residents[npc];
            if (record.get_type() != Variant::NIL) {
                bool valid = false;
                auto title = record.get(3,&valid);
                if (valid && title.get_type() == Variant::STRING) result["title"] = title;
            }
        }
        return result;
    }

    Array reply(const Dictionary& data) const {
        if (data.get("id",{}).get_type() != Variant::INT || data.get("npc",{}).get_type() != Variant::INT) return {};
        proto::DialogIdentity identity{data["id"],data["npc"],{}};
        if (data.has("item_id")) {
            if (data["item_id"].get_type() != Variant::INT || data.get("db_id",{}).get_type() != Variant::INT) return {};
            identity.item = proto::ItemIdentity{data["item_id"],data["db_id"]};
        }
        std::optional<int64_t> choice;
        if (data.get("choice",{}).get_type() == Variant::INT) choice = static_cast<int64_t>(data["choice"]);
        auto fields = dialog.reply(identity,choice,data.get("item",-1));
        if (!fields) return {};
        return Array::make(identity.item ? 50031 : 50006,ktmbridge::to_variant(ktmbridge::wire::Value{std::move(*fields)}));
    }
};
} // namespace

void register_dialog() {
    GDREGISTER_CLASS(KtmDialog);
}
