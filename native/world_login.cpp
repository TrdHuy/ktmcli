#include "message.hpp"
#include <ktmcore/session/world_login.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace session = ktmcore::session;

// Never own a socket. Only a request body, a transition or decoded roster
// leaves the bridge. No ticket or server reply is logged.
class KtmWorldLogin : public RefCounted {
    GDCLASS(KtmWorldLogin,RefCounted)
    session::WorldLogin login;
    session::Receiver scratch;

    Array rows() const {
        Array result;
        for (const auto& entry:login.roster().rows()) {
            Dictionary row;
            row["slot"]=entry.slot;
            row["id"]=entry.id;
            row["sex"]=entry.sex;
            row["faction"]=entry.faction;
            row["name"]=String::utf8(entry.name.data(),entry.name.size());
            row["level"]=entry.level;
            row["deletion"]=entry.deletion;
            Array gear;
            for (auto value:entry.gear) gear.append(value);
            row["gear"]=gear;
            result.append(row);
        }
        return result;
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("authorize","uid","account","mode","ticket","stamp","server","version","device"),
                             &KtmWorldLogin::authorize);
        ClassDB::bind_method(D_METHOD("receive","command","reply","now"),&KtmWorldLogin::receive);
    }
public:
    String authorize(const String& uid,const String& account,const String& mode,const String& ticket,
                     std::int64_t stamp,int server,std::int64_t version,const String& device) {
        auto packet=login.authorize({utf8(uid),utf8(account),utf8(mode),utf8(ticket),stamp},server,version,utf8(device));
        return packet?ktmbridge::pack(packet->body).get_string_from_utf8():String{};
    }
    Dictionary receive(int command,const String& reply,std::int64_t now) {
        auto step=login.receive(scratch,login.revision(),command,utf8(reply),now);
        Dictionary result;
        result["next"]=step.packet?step.packet->command:0;
        result["body"]=step.packet?ktmbridge::pack(step.packet->body).get_string_from_utf8():String{};
        result["delay_ms"]=step.reconnect_ms;
        if (command==101) {
            result["rows"]=rows();
            result["role"]=login.role();
        }
        return result;
    }
};
} // namespace

void register_world_login() { godot::ClassDB::register_class<KtmWorldLogin>(); }
