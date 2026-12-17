#include "message.hpp"
#include <ktmcore/network/websocket.hpp>

#include <godot_cpp/classes/stream_peer_tcp.hpp>
#include <godot_cpp/classes/tls_options.hpp>
#include <godot_cpp/classes/web_socket_peer.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace net = ktmcore::network;

class KtmTransport : public RefCounted {
    GDCLASS(KtmTransport, RefCounted)

    net::Connection tcp;
    net::WebSocketStream ws;
    Ref<StreamPeerTCP> socket;
    Ref<WebSocketPeer> channel;
    String endpoint;
    String remote;

    net::State state() const { return channel.is_valid() ? ws.state() : tcp.state(); }

    Error flush() {
        while (!tcp.pending().empty()) {
            const auto bytes = tcp.pending();
            const auto sent = socket->put_partial_data(ktmbridge::pack_view(bytes));
            const int error = sent[0];
            const std::int64_t count = sent[1];
            if (!tcp.complete(error == OK ? std::optional<std::size_t>(count) : std::nullopt)) {
                socket->disconnect_from_host();
                return error == OK ? FAILED : static_cast<Error>(error);
            }
            if (static_cast<std::size_t>(count) < bytes.size()) break;
        }
        return OK;
    }

    bool poll_web(std::uint64_t now) {
        net::Peer peer = net::Peer::closed;
        if (!ws.draining()) {
            channel->poll();
            const auto status = channel->get_ready_state();
            if (status == WebSocketPeer::STATE_OPEN) peer = net::Peer::connected;
            if (status == WebSocketPeer::STATE_CONNECTING) peer = net::Peer::connecting;
            while (channel->get_available_packet_count() > 0) {
                const auto packet = channel->get_packet();
                const bool invalid = channel->get_packet_error() != OK || channel->was_string_packet();
                if (!ws.collect(ktmbridge::view(packet), invalid)) {
                    channel->close(-1);
                    break;
                }
            }
        }
        if (ws.poll(now, peer)) return true;
        if (ws.reason() != net::CloseReason::receive) channel->close(-1);
        return false;
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure", "port", "route", "ticket"), &KtmTransport::configure);
        ClassDB::bind_method(D_METHOD("open", "port", "now", "host"), &KtmTransport::open, DEFVAL("127.0.0.1"));
        ClassDB::bind_method(D_METHOD("poll", "now"), &KtmTransport::poll);
        ClassDB::bind_method(D_METHOD("write", "bytes", "wall_ms"), &KtmTransport::write);
        ClassDB::bind_method(D_METHOD("read"), &KtmTransport::read);
        ClassDB::bind_method(D_METHOD("close", "cause"), &KtmTransport::close, DEFVAL("closed"));
        ClassDB::bind_method(D_METHOD("status"), &KtmTransport::status);
    }

public:
    bool configure(int port, const String& route, const String& ticket) {
        if (state() != net::State::fresh || !ws.configure(port, ktmbridge::utf8(route))) return false;
        channel.instantiate();
        endpoint = route;
        if (!ticket.is_empty()) {
            PackedStringArray protocols;
            protocols.push_back("ktm");
            protocols.push_back(ticket);
            channel->set_supported_protocols(protocols);
        }
        return true;
    }

    bool open(int port, std::uint64_t now, const String &host) {
        if (channel.is_valid()) {
            if (!ws.open(port, now)) return false;
            remote = "127.0.0.1:" + String::num_int64(port);
            channel->set_inbound_buffer_size(1048576);
            channel->set_outbound_buffer_size(1048576);
            if (channel->connect_to_url(endpoint) == OK) return true;
            ws.close(net::CloseReason::connect);
            channel->close(-1);
            return false;
        }
        if (host.is_empty() || !tcp.open(port, now)) return false;
        remote = (host.contains(":") ? String("[") + host + String("]:") : host + String(":")) + String::num_int64(port);
        socket.instantiate();
        if (socket->connect_to_host(host, port) == OK) return true;
        tcp.close(net::CloseReason::connect);
        socket->disconnect_from_host();
        return false;
    }

    bool poll(std::uint64_t now) {
        if (state() == net::State::closed || state() == net::State::fresh) return false;
        if (channel.is_valid()) return poll_web(now);
        auto peer = net::Peer::closed;
        if (socket->poll() == OK) {
            const auto status = socket->get_status();
            if (status == StreamPeerTCP::STATUS_CONNECTING) peer = net::Peer::connecting;
            if (status == StreamPeerTCP::STATUS_CONNECTED) peer = net::Peer::connected;
        }
        if (!tcp.poll(now, peer, peer == net::Peer::connected && socket->get_available_bytes() > 0)) {
            socket->disconnect_from_host();
            return false;
        }
        return flush() == OK;
    }

    int write(const PackedByteArray& bytes, std::uint64_t wall_ms) {
        if (state() != net::State::open) return ERR_UNCONFIGURED;
        if (channel.is_valid()) {
            switch (ws.begin_write(bytes.size(), channel->get_current_outbound_buffered_amount())) {
            case net::Submit::unavailable: return ERR_UNCONFIGURED;
            case net::Submit::empty: return ERR_INVALID_DATA;
            case net::Submit::overflow:
                channel->close(-1);
                return ERR_OUT_OF_MEMORY;
            default: break;
            }
            const auto error = channel->put_packet(bytes);
            if (!ws.complete_write(error == OK, wall_ms)) channel->close(-1);
            return error;
        }
        const bool stalled = !tcp.pending().empty();
        if (!tcp.submit(ktmbridge::view(bytes), wall_ms)) return ERR_INVALID_DATA;
        return stalled ? OK : flush();
    }

    PackedByteArray read() {
        if (channel.is_valid()) {
            const bool active = ws.state() != net::State::closed;
            auto data = ws.read();
            if (active && ws.state() == net::State::closed && ws.reason() != net::CloseReason::receive)
                channel->close(-1);
            return ktmbridge::pack(data);
        }
        if (tcp.state() != net::State::open) return {};
        const auto available = socket->get_available_bytes();
        if (available <= 0) return {};
        const auto result = socket->get_data(available);
        if (static_cast<int>(result[0]) != OK) {
            tcp.close(net::CloseReason::receive);
            socket->disconnect_from_host();
            return {};
        }
        const PackedByteArray data = result[1];
        tcp.received(data.size());
        return data;
    }

    void close(const String& cause) {
        const auto reason = cause == "receive" ? net::CloseReason::receive :
                            cause == "timeout" ? net::CloseReason::timeout : net::CloseReason::closed;
        if (state() == net::State::closed) return;
        if (channel.is_valid()) {
            ws.close(reason);
            if (ws.reason() != net::CloseReason::receive) channel->close(-1);
        } else {
            tcp.close(reason);
            if (socket.is_valid()) socket->disconnect_from_host();
        }
    }

    Dictionary status() const {
        constexpr const char* reasons[]{"", "closed", "connect", "eof", "receive", "send", "timeout"};
        const bool web = channel.is_valid();
        Dictionary result;
        const auto deadline = web ? ws.deadline() : tcp.deadline();
        result["deadline"] = deadline ? static_cast<std::int64_t>(*deadline) : -1;
        result["remote"] = remote;
        result["state"] = static_cast<int>(state());
        result["reason"] = reasons[static_cast<int>(web ? ws.reason() : tcp.reason())];
        result["draining"] = web && ws.draining();
        result["sent"] = web ? ws.sent_size() : tcp.sent_size();
        result["received"] = web ? ws.received_size() : tcp.received_size();
        result["last_send_ms"] = web ? ws.last_send() : tcp.last_send();
        return result;
    }
};
} // namespace

void register_transport() {
    GDREGISTER_CLASS(KtmTransport);
}
