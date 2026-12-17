#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/protocol/commerce.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;
namespace wire = ktmcore::serialization;

String text(const std::string& value) { return String::utf8(value.data(),value.size()); }

// error follows proto::StallError: none, riding, missing_inventory,
// missing_vendor, server. The host writes every message.
Dictionary reply(const proto::StallReply& value) {
    Dictionary result;
    result["body"] = value.body ? text(*value.body) : String();
    result["error"] = static_cast<int>(value.error);
    result["status"] = value.status;
    result["action"] = value.action;
    return result;
}

class KtmStalls : public RefCounted {
    GDCLASS(KtmStalls, RefCounted)
    proto::Stalls stalls;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmStalls::clear);
        ClassDB::bind_method(D_METHOD("inventory","role","data"),&KtmStalls::inventory);
        ClassDB::bind_method(D_METHOD("announce","text","role","peers"),&KtmStalls::announce);
        ClassDB::bind_method(D_METHOD("request","role","intent","riding","nearby"),&KtmStalls::request);
        ClassDB::bind_method(D_METHOD("response","text","role","riding"),&KtmStalls::response);
        ClassDB::bind_method(D_METHOD("snapshot"),&KtmStalls::snapshot);
        ClassDB::bind_method(D_METHOD("title"),&KtmStalls::title);
    }
public:
    void clear() { stalls.clear(); }
    void inventory(int64_t role,const Dictionary& data) {
        auto value = ktmbridge::from_variant(data);
        if (value && std::holds_alternative<wire::Object>(value->data))
            stalls.inventory(role,std::get<wire::Object>(value->data));
    }
    // [id, name] for a nearby vendor, otherwise empty. The own title is kept.
    Array announce(const String& line,int64_t role,const Array& peers) {
        const auto bytes = ktmbridge::utf8(line);
        const auto split = bytes.find(':');
        bool nearby = false;
        if (split != std::string::npos) {
            const auto id = String::utf8(bytes.data(),static_cast<int>(split));
            nearby = id.is_valid_int() && peers.has(id.to_int());
        }
        auto vendor = stalls.announce(bytes,role,nearby);
        if (!vendor) return {};
        return Array::make(vendor->first,text(vendor->second));
    }
    Dictionary request(int64_t role,const Dictionary& intent,bool riding,bool nearby) {
        proto::StallRequest in{intent.get("action",-1)};
        in.id = intent.get("id",-1);
        in.price = intent.get("price",-1);
        in.vendor = intent.get("vendor",-1);
        in.kind = intent.get("kind",-1);
        in.amount = intent.get("amount",-1);
        in.text = ktmbridge::utf8(intent.get("text",String()));
        return reply(stalls.request(role,in,riding,nearby));
    }
    Dictionary response(const String& line,int64_t role,bool riding) {
        return reply(stalls.response(ktmbridge::utf8(line),role,riding));
    }
    // mode: 0 name, 1 sell, 2 buy.
    Dictionary snapshot() {
        Dictionary result;
        auto view = stalls.snapshot();
        if (!view) return result;
        result["mode"] = static_cast<int>(view->mode);
        result["data"] = ktmbridge::to_variant(wire::Value{view->data});
        return result;
    }
    String title() const { return text(stalls.title()); }
};
}
void register_stalls() { ClassDB::register_class<KtmStalls>(); }
