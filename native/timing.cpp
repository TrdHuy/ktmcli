#include "message.hpp"
#include <ktmcore/network/timing.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using std::int64_t;
namespace net = ktmcore::network;

class KtmTiming : public RefCounted {
    GDCLASS(KtmTiming, RefCounted)
    net::Timing timer;
    net::Heartbeat pulse;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("enter", "now"), &KtmTiming::enter);
        ClassDB::bind_method(D_METHOD("due", "command", "now"), &KtmTiming::due);
        ClassDB::bind_method(D_METHOD("sent", "command", "now"), &KtmTiming::sent);
        ClassDB::bind_method(D_METHOD("received", "command", "now"), &KtmTiming::received);
        ClassDB::bind_method(D_METHOD("sample", "role", "now", "wall"), &KtmTiming::sample);
        ClassDB::bind_method(D_METHOD("label", "now"), &KtmTiming::label);
        ClassDB::bind_method(D_METHOD("expired", "debug"), &KtmTiming::expired);
        ClassDB::bind_method(D_METHOD("clock_request", "role", "now"), &KtmTiming::clock_request);
        ClassDB::bind_method(D_METHOD("clock_reply", "role", "body", "now"), &KtmTiming::clock_reply);
        ClassDB::bind_method(D_METHOD("sync_reply", "role", "body", "now", "initial"), &KtmTiming::sync_reply);
        ClassDB::bind_method(D_METHOD("verification_stamp", "local_ms"), &KtmTiming::verification_stamp);
        ClassDB::bind_method(D_METHOD("sign_in", "reply"), &KtmTiming::sign_in);
        ClassDB::bind_method(D_METHOD("heartbeat", "role", "now"), &KtmTiming::heartbeat);
        ClassDB::bind_method(D_METHOD("sync_heartbeat", "role", "packet", "now"), &KtmTiming::sync_heartbeat);
        ClassDB::bind_method(D_METHOD("status"), &KtmTiming::status);
    }

public:
    void enter(int64_t now) { timer.enter(now); }
    bool due(int command, int64_t now) { return timer.due(command, now); }
    void sent(int command, int64_t now) { timer.sent(command, now); }
    void received(int command, int64_t now) { timer.received(command, now); }
    String sample(int64_t role, int64_t now, int64_t wall) { return timer.sample(role, now, wall).c_str(); }
    int64_t label(int64_t now) const { return timer.label(now); }
    bool expired(bool debug) const { return timer.expired(debug); }
    String clock_request(int64_t role, int64_t now) { return timer.clock_request(role, now).c_str(); }
    void clock_reply(int64_t role, const String& body, int64_t now) {
        timer.adjust(role, ktmbridge::utf8(body), now, net::Sync::periodic);
    }
    void sync_reply(int64_t role, const String& body, int64_t now, bool initial) {
        timer.adjust(role, ktmbridge::utf8(body), now, initial ? net::Sync::initial : net::Sync::server);
    }
    int64_t verification_stamp(int64_t local_ms) const { return timer.verification_stamp(local_ms); }
    Variant sign_in(const String& reply) {
        auto result = pulse.sign_in(ktmbridge::utf8(reply));
        return result ? Variant(*result) : Variant{};
    }
    PackedByteArray heartbeat(int64_t role, int64_t now) { return ktmbridge::pack(pulse.due(role, now)); }
    void sync_heartbeat(int64_t role, const PackedByteArray& packet, int64_t now) {
        pulse.sync(role, ktmbridge::view(packet), now);
    }
    Dictionary status() const {
        Dictionary result;
        result["half_trip"] = timer.half_trip();
        result["waiting"] = timer.waiting();
        result["samples"] = timer.samples();
        result["offset"] = timer.offset();
        result["delta"] = pulse.delta();
        return result;
    }
};
} // namespace

void register_timing() {
    GDREGISTER_CLASS(KtmTiming);
}
