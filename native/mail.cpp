#include "message.hpp"
#include <ktmcore/protocol/mail.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using namespace ktmcore::protocol;
using WireObject = ktmbridge::wire::Object;

class KtmMailbox : public RefCounted {
    GDCLASS(KtmMailbox, RefCounted)
    Mailbox box;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("request","intent","role"), &KtmMailbox::request);
        ClassDB::bind_method(D_METHOD("inbox","rows"), &KtmMailbox::inbox);
        ClassDB::bind_method(D_METHOD("read","row"), &KtmMailbox::read);
        ClassDB::bind_method(D_METHOD("acknowledge","command","reply"), &KtmMailbox::acknowledge);
        ClassDB::bind_method(D_METHOD("snapshot"), &KtmMailbox::snapshot);
        ClassDB::bind_method(D_METHOD("clear"), &KtmMailbox::clear);
    }

public:
    Array request(const Dictionary& intent, int64_t role) {
        const String name = intent["action"];
        MailAction action;
        int command;
        if (name == "list") { action = MailAction::list; command = 365; }
        else if (name == "read") { action = MailAction::read; command = 366; }
        else if (name == "claim") { action = MailAction::claim; command = 367; }
        else if (name == "delete") { action = MailAction::erase; command = 368; }
        else return {};
        auto body = box.request(action,role,intent.get("id",0),intent.get("refresh",false));
        if (!body) return {};
        return Array::make(command,String(body->c_str()));
    }

    void inbox(const Array& rows) {
        std::vector<WireObject> letters;
        for (int i = 0; i < rows.size(); ++i) {
            auto value = ktmbridge::from_variant(rows[i]);
            if (!value || !std::holds_alternative<WireObject>(value->data)) return;
            letters.push_back(std::move(std::get<WireObject>(value->data)));
        }
        box.load(std::move(letters));
    }

    bool read(const Dictionary& row) {
        auto value = ktmbridge::from_variant(row);
        return value && box.read(std::get<WireObject>(value->data));
    }

    Variant acknowledge(int command, const String& reply) {
        if (command != 367 && command != 368) return {};
        auto status = box.acknowledge(command == 367 ? MailAction::claim : MailAction::erase,
                                      ktmbridge::utf8(reply));
        return status ? Variant(*status) : Variant{};
    }

    Dictionary snapshot() {
        auto state = box.snapshot();
        if (!state) return {};
        Array letters;
        for (auto& letter : state->letters)
            letters.append(ktmbridge::to_variant(ktmbridge::wire::Value{std::move(letter)}));
        Dictionary result;
        result["letters"] = letters;
        result["selected"] = state->selected;
        result["open"] = state->open;
        result["detail"] = state->detail;
        return result;
    }

    void clear() { box = Mailbox{}; }
};
} // namespace

void register_mail() {
    GDREGISTER_CLASS(KtmMailbox);
}
