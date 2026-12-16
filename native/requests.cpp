#include "message.hpp"
#include <ktmcore/network/requests.hpp>
#include <godot_cpp/classes/http_request.hpp>
#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace net = ktmcore::network;

class KtmRequests : public RefCounted {
    GDCLASS(KtmRequests, RefCounted)

    struct Listener {
        std::int64_t id;
        Variant argument;
    };
    net::LocalChannel channel;
    net::RequestQueue queue;
    net::RequestId serial = 0;
    std::map<net::RequestId, Listener> listeners;
    std::map<net::RequestId, Variant> bodies;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("enqueue", "path", "mode", "listener", "argument", "timeout", "body"),
                             &KtmRequests::enqueue);
        ClassDB::bind_method(D_METHOD("dispatch", "now"), &KtmRequests::dispatch);
        ClassDB::bind_method(D_METHOD("update", "now", "states"), &KtmRequests::update);
        ClassDB::bind_method(D_METHOD("sdk_seconds", "path", "kind"), &KtmRequests::sdk_seconds);
        ClassDB::bind_method(D_METHOD("response", "result", "status", "body"), &KtmRequests::response);
        ClassDB::bind_method(D_METHOD("wrap", "payload"), &KtmRequests::wrap);
        ClassDB::bind_method(D_METHOD("consume", "chunk"), &KtmRequests::consume);
        ClassDB::bind_method(D_METHOD("rejected"), &KtmRequests::rejected);
    }

public:
    void enqueue(const String& path, int mode, std::int64_t listener, const Variant& argument,
                 double timeout, const Variant& body) {
        if (mode < 0 || mode > static_cast<int>(net::Mode::progress)) return;
        const auto id = ++serial;
        const bool present = body.get_type() != Variant::NIL;
        if (!queue.enqueue(ktmbridge::utf8(path), static_cast<net::Mode>(mode), id, timeout, present)) return;
        listeners.emplace(id, Listener{listener, argument});
        if (present) bodies.emplace(id, body);
    }

    Array dispatch(double now) {
        Array result;
        for (const auto& item : queue.dispatch(now)) {
            Dictionary row;
            row["id"] = item.id;
            row["path"] = String::utf8(item.path.c_str());
            row["method"] = item.method == net::Method::get ? "GET" : "POST";
            if (item.method != net::Method::get) row["body"] = bodies.at(item.owner);
            if (item.method == net::Method::binary) row["type"] = "application/octet-stream";
            result.push_back(row);
        }
        bodies.clear();
        return result;
    }

    Array update(double now, const Dictionary& states) {
        std::map<net::RequestId, net::Response> observations;
        const Array keys = states.keys();
        for (int i = 0; i < keys.size(); ++i) {
            if (keys[i].get_type() != Variant::INT || states[keys[i]].get_type() != Variant::DICTIONARY) continue;
            const Dictionary state = states[keys[i]];
            observations[static_cast<net::RequestId>(keys[i])] =
                {static_cast<bool>(state.get("done", false)), static_cast<double>(state.get("progress", 0.0))};
        }
        Array events;
        for (const auto& event : queue.update(now, observations)) {
            const auto& listener = listeners.at(event.listener);
            Dictionary row;
            row["id"] = listener.id;
            if (event.kind == net::EventKind::progress) {
                row["progress"] = event.progress;
            } else {
                const bool done = event.kind == net::EventKind::done;
                row["argument"] = done ? listener.argument : Variant(String::utf8(event.path.c_str()));
                row["response"] = done ? states[event.id] : Variant{};
                listeners.erase(event.listener);
            }
            events.push_back(row);
        }
        return events;
    }

    int sdk_seconds(const String& path, const String& kind) const {
        auto route = net::Route::unknown;
        if (path == "VerifyAccount.aspx") route = net::Route::verify;
        if (path == "LoginSDK.aspx") route = net::Route::sign_in;
        if (path == "GetServerList.aspx" || path == "RegisterSDK.aspx" || path == "ChangePasswordSDK.aspx")
            route = net::Route::form;
        auto content = net::Content::unknown;
        if (kind == "application/octet-stream") content = net::Content::binary;
        if (kind == "application/x-www-form-urlencoded") content = net::Content::form;
        return net::sdk_timeout(route, content);
    }

    Dictionary response(int result, int status, const PackedByteArray& body) const {
        auto transfer = net::Transfer::failed;
        if (result == HTTPRequest::RESULT_SUCCESS) transfer = net::Transfer::complete;
        if (result == HTTPRequest::RESULT_TIMEOUT) transfer = net::Transfer::timeout;
        const auto outcome = net::outcome(transfer, status);
        Dictionary output;
        output["outcome"] = static_cast<int>(outcome);
        if (transfer == net::Transfer::complete) output["status"] = status;
        if (outcome == net::Outcome::success) output["body"] = body;
        return output;
    }

    PackedByteArray wrap(const Dictionary& payload) const {
        const auto frame = net::LocalChannel::wrap(ktmbridge::utf8(JSON::stringify(payload)));
        return ktmbridge::pack_view({reinterpret_cast<const std::uint8_t*>(frame.data()), frame.size()});
    }

    Array consume(const PackedByteArray& chunk) {
        const auto bytes = ktmbridge::view(chunk);
        const std::string_view data = bytes.empty() ? std::string_view{} :
            std::string_view(reinterpret_cast<const char*>(bytes.data()), bytes.size());
        Array messages;
        for (const auto& text : channel.consume(data)) {
            auto value = JSON::parse_string(String::utf8(text.data(), text.size()));
            if (value.get_type() != Variant::DICTIONARY) {
                channel.reject();
                return {};
            }
            messages.push_back(value);
        }
        return messages;
    }

    bool rejected() const { return channel.rejected(); }
};
} // namespace

void register_requests() {
    GDREGISTER_CLASS(KtmRequests);
}
