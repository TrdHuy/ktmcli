#include "message.hpp"
#include <ktmcore/session/access.hpp>
#include <ktmcore/session/lifecycle.hpp>
#include <ktmcore/session/servers.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace session = ktmcore::session;

double numeric(const Variant& value) {
    if (value.get_type() != Variant::FLOAT && value.get_type() != Variant::INT) return 0;
    return static_cast<double>(value);
}

session::Routes routes(const Dictionary& settings) {
    session::Routes result{numeric(settings.get("game_port",{})),{}};
    const auto direct = settings.get("direct_servers",{});
    result.direct = direct.get_type()==Variant::BOOL && static_cast<bool>(direct);
    const auto allowed = settings.get("cross_forwards",{});
    if (allowed.get_type() != Variant::DICTIONARY) return result;
    const Dictionary entries = allowed;
    const Array keys = entries.keys();
    for (int i=0; i<keys.size(); ++i) {
        if (keys[i].get_type() != Variant::STRING && keys[i].get_type() != Variant::STRING_NAME) continue;
        result.forwards.emplace(utf8(keys[i]),numeric(entries[keys[i]]));
    }
    return result;
}

// The host controls when a connection is torn down. Destinations come from the
// configured forwards, or from the published address when direct_servers is on.
class KtmServerSwitch : public RefCounted {
    GDCLASS(KtmServerSwitch,RefCounted)
    session::ServerSwitch route;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("receive","body","role","settings","pending"),&KtmServerSwitch::receive);
        ClassDB::bind_method(D_METHOD("go_home"),&KtmServerSwitch::go_home);
        ClassDB::bind_method(D_METHOD("suffix"),&KtmServerSwitch::suffix);
        ClassDB::bind_method(D_METHOD("local_port","settings"),&KtmServerSwitch::local_port);
        ClassDB::bind_method(D_METHOD("host","settings"),&KtmServerSwitch::host);
        ClassDB::bind_method(D_METHOD("allows","role"),&KtmServerSwitch::allows);
        ClassDB::bind_method(D_METHOD("request_body","uid","ticket","nonce","protocol","device"),&KtmServerSwitch::request_body);
        ClassDB::bind_method(D_METHOD("resume","code","retried"),&KtmServerSwitch::resume);
    }
public:
    bool receive(const PackedByteArray& body,int64_t role,const Dictionary& settings,bool pending) {
        const auto bytes = ktmbridge::view(body);
        route.pending = pending;
        return route.receive({bytes.begin(),bytes.end()},role,routes(settings));
    }
    bool go_home() { return route.go_home(); }
    String suffix() const { return String::utf8(route.suffix().c_str()); }
    int local_port(const Dictionary& settings) const { return route.local_port(routes(settings)); }
    String host(const Dictionary& settings) const { return String::utf8(route.host(routes(settings)).c_str()); }
    bool allows(int64_t role) const { return route.allows(role); }

    String request_body(const String& uid,const Dictionary& ticket,int64_t nonce,int64_t protocol,
                        const String& device) const {
        const session::SessionTicket state{utf8(ticket["user"]),utf8(ticket["ticket"]),utf8(ticket["adult"])};
        const auto text = session::game_request(utf8(uid),state,nonce,protocol,utf8(device),route.suffix());
        return String::utf8(text.data(),text.size());
    }

    int resume(const String& code,bool retried) const {
        return static_cast<int>(session::resume_reply(utf8(code),route.redirected(),retried));
    }
};
} // namespace

void register_server_switch() { godot::ClassDB::register_class<KtmServerSwitch>(); }
