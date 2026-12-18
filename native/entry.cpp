#include "message.hpp"
#include <ktmcore/session/entry.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace session = ktmcore::session;
namespace wire = ktmcore::serialization;

String body(const std::optional<wire::Frame>& packet) {
    return packet ? ktmbridge::pack(packet->body).get_string_from_utf8() : String{};
}

// One isolated state machine per selection. The host keeps the complete
// decoded role, live clock, transport and all observable side effects.
class KtmEntry : public RefCounted {
    GDCLASS(KtmEntry, RefCounted)
    session::Entry entry;
    session::Receiver scratch;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("start","role","uid","model","device"),&KtmEntry::start);
        ClassDB::bind_method(D_METHOD("role_reply","data","ms"),&KtmEntry::role_reply);
        ClassDB::bind_method(D_METHOD("synchronized_reply","reply","ms"),&KtmEntry::synchronized_reply);
        ClassDB::bind_method(D_METHOD("play"),&KtmEntry::play);
        ClassDB::bind_method(D_METHOD("play_reply","reply","device","transfer","pending","now"),&KtmEntry::play_reply);
    }
public:
    String start(int role,const String& uid,const String& model,const String& device) {
        return body(entry.start(scratch,role,utf8(uid),utf8(model),utf8(device)));
    }
    String role_reply(const PackedByteArray& data,std::int64_t ms) {
        // Only the required fields participate in the 104 gate. In particular
        // no inventory or task arrays are bound a second time.
        static const wire::Schema schema{{"role_data",{{"int","text","-","-","-","-","-","-","-","-","-",
                                                        "int","int","int"},{}}}};
        auto bytes=ktmbridge::view(data);
        return body(entry.role_reply(scratch,wire::Bytes(bytes.begin(),bytes.end()),schema,ms));
    }
    bool synchronized_reply(const String& reply,std::int64_t ms) {
        return entry.synchronized(scratch,utf8(reply),ms);
    }
    String play() { return body(entry.play()); }
    Dictionary play_reply(const String& reply,const String& device,bool transfer,bool pending,std::int64_t now) {
        scratch.context.transfer=transfer;
        scratch.route.pending=pending;
        Dictionary decision;
        bool announce=false;
        String device_body;
        const bool accepted=entry.play_reply(scratch,utf8(reply),utf8(device),now,{},
            [&](int command,std::span<const std::uint8_t> bytes) {
                if (command==688) device_body=ktmbridge::pack_view(bytes).get_string_from_utf8();
                else if (command==124) announce=true;
                else return false;
                return true;
            });
        decision["accepted"]=accepted;
        decision["active"]=scratch.context.active;
        decision["announce"]=announce;
        decision["device"]=device_body;
        return decision;
    }
};
} // namespace

void register_entry() { godot::ClassDB::register_class<KtmEntry>(); }
