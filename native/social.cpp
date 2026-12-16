#include "message.hpp"
#include <ktmcore/protocol/social.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;
using WireObject = ktmbridge::wire::Object;

Array event(const proto::ContactMessage& message) {
    if (message.type == proto::ContactNotice::none) return {};
    return Array::make(String::utf8(message.name.data(),message.name.size()),
                       static_cast<int>(message.type),message.group);
}

Array to_rows(std::vector<WireObject>& rows) {
    Array result;
    for (auto& row : rows)
        result.append(ktmbridge::to_variant(ktmbridge::wire::Value{std::move(row)}));
    return result;
}

class KtmContacts : public RefCounted {
    GDCLASS(KtmContacts, RefCounted)
    proto::Contacts contacts;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("request","intent","me"), &KtmContacts::request);
        ClassDB::bind_method(D_METHOD("team_request","op","other","team"), &KtmContacts::team_request);
        ClassDB::bind_method(D_METHOD("receive","command","row"), &KtmContacts::receive);
        ClassDB::bind_method(D_METHOD("notice","command","text","me"), &KtmContacts::notice);
        ClassDB::bind_method(D_METHOD("snapshot"), &KtmContacts::snapshot);
        ClassDB::bind_method(D_METHOD("clear"), &KtmContacts::clear);
    }

public:
    Array request(const Dictionary& intent, int64_t me) const {
        using Op = proto::ContactAction;
        const String action = intent["action"];
        const struct { const char* name; int command; Op op; } commands[] = {
            {"list",142,Op::list},{"add",143,Op::add},{"remove",144,Op::remove},
            {"ask",146,Op::ask},{"reject",145,Op::reject}
        };
        for (const auto& entry : commands) {
            if (entry.name != action) continue;
            auto body = proto::contact_request(entry.op,me,intent.get("role",0),intent.get("db",0),
                                                ktmbridge::utf8(intent.get("name","")),intent.get("kind",-1));
            if (body) return Array::make(entry.command,String::utf8(body->data(),body->size()));
        }
        return {};
    }

    Array team_request(const String& action, int64_t other, int64_t team) const {
        using Op = proto::TeamOp;
        const struct { const char* name; int command; Op op; } commands[] = {
            {"create",50017,Op::create},{"info",50020,Op::info},{"invite",50016,Op::invite},
            {"request",50027,Op::request},{"accept",50018,Op::accept},{"approve",50018,Op::approve},
            {"decline",50019,Op::decline},{"reject",50019,Op::reject},{"kick",50021,Op::kick},
            {"promote",50022,Op::promote},{"leave",50025,Op::leave}
        };
        for (const auto& entry : commands) {
            if (entry.name == action)
                return Array::make(entry.command,String(proto::team_request(entry.op,other,team).c_str()));
        }
        return {};
    }

    Array receive(int command, const Dictionary& data) {
        if (command == 142) {
            const Array rows = data[1];
            std::vector<WireObject> list;
            for (int i = 0; i < rows.size(); ++i) {
                auto value = ktmbridge::from_variant(rows[i]);
                if (!value || !std::holds_alternative<WireObject>(value->data)) return {};
                list.push_back(std::move(std::get<WireObject>(value->data)));
            }
            contacts.load(std::move(list));
            return {};
        }
        auto value = ktmbridge::from_variant(data);
        if (!value) return {};
        auto& row = std::get<WireObject>(value->data);
        if (command == 143) return event(contacts.add(std::move(row)));
        if (command == 146) return event(contacts.invite(std::move(row)));
        return {};
    }

    Array notice(int command, const String& text, int64_t me) {
        if (command == 144) return event(contacts.remove(ktmbridge::utf8(text)));
        if (command == 145) return event(contacts.decline(ktmbridge::utf8(text),me));
        return {};
    }

    Dictionary snapshot() {
        auto state = contacts.snapshot();
        if (!state) return {};
        Dictionary result;
        result["open"] = state->open;
        result["contacts"] = to_rows(state->contacts);
        result["requests"] = to_rows(state->requests);
        return result;
    }

    void clear() { contacts = proto::Contacts{}; }
};
} // namespace

void register_social() {
    GDREGISTER_CLASS(KtmContacts);
}
