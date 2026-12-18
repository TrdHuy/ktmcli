#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/protocol/trade.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;
namespace wire = ktmcore::serialization;

String text(const std::string& value) { return String::utf8(value.data(),value.size()); }
String text(const std::optional<std::string>& value) { return value ? text(*value) : String(); }

// exchange_data keeps items, silver and lock per role in three maps.
Variant entry(const Dictionary& row, int field, int64_t role, const Variant& initial) {
    const Variant maps = row.get(field,Variant());
    if (maps.get_type() != Variant::DICTIONARY) return initial;
    return Dictionary(maps).get(role,initial);
}

proto::Offer offer(const Dictionary& row, int64_t role) {
    proto::Offer result;
    result.silver = entry(row,5,role,0);
    result.lock = entry(row,6,role,0);
    const Variant items = entry(row,4,role,Array());
    if (auto value = ktmbridge::from_variant(items); value && std::holds_alternative<wire::List>(value->data))
        result.items = std::get<wire::List>(value->data);
    return result;
}

Dictionary view(const proto::Offer& side) {
    Dictionary result;
    result["silver"] = side.silver;
    result["lock"] = side.lock;
    result["items"] = ktmbridge::to_variant(wire::Value{side.items});
    return result;
}

class KtmTrade : public RefCounted {
    GDCLASS(KtmTrade, RefCounted)
    proto::Trade trade;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmTrade::clear);
        ClassDB::bind_method(D_METHOD("invite","role","peer","nearby"),&KtmTrade::invite);
        ClassDB::bind_method(D_METHOD("answer","role","peer","ticket","accepted"),&KtmTrade::answer);
        ClassDB::bind_method(D_METHOD("receive","text","role","peers"),&KtmTrade::receive);
        ClassDB::bind_method(D_METHOD("update","role","row"),&KtmTrade::update);
        ClassDB::bind_method(D_METHOD("snapshot","role"),&KtmTrade::snapshot);
        ClassDB::bind_method(D_METHOD("change","role","action","ticket","amount","item","locked","cash"),&KtmTrade::change);
        ClassDB::bind_method(D_METHOD("partner"),&KtmTrade::partner);
        ClassDB::bind_method(D_METHOD("ticket"),&KtmTrade::ticket);
    }
public:
    void clear() { trade.clear(); }
    String invite(int64_t role,int64_t peer,bool nearby) const { return text(trade.invite(role,peer,nearby)); }
    String answer(int64_t role,int64_t peer,int64_t ticket,bool accepted) {
        return text(trade.answer(role,peer,ticket,accepted));
    }
    // notice follows proto::TradeNotice. The host formats every message.
    Dictionary receive(const String& line,int64_t role,const Array& peers) {
        std::set<int64_t> nearby;
        for (int i = 0; i < peers.size(); ++i) nearby.insert(peers[i]);
        const auto event = trade.receive(ktmbridge::utf8(line),role,nearby);
        Dictionary result;
        result["notice"] = static_cast<int>(event.notice);
        result["result"] = event.result;
        result["peer"] = event.peer;
        result["action"] = event.action;
        result["mine"] = event.mine;
        return result;
    }
    bool update(int64_t role,const Dictionary& row) {
        proto::TradeSheet sheet{row.get(1,0),row.get(2,0),row.get(3,0),{},{}};
        sheet.left = offer(row,sheet.first);
        sheet.right = offer(row,sheet.second);
        return trade.update(role,std::move(sheet));
    }
    Dictionary snapshot(int64_t role) {
        Dictionary result;
        const auto state = trade.snapshot(role);
        if (!state) return result;
        result["open"] = state->open;
        result["valid"] = state->valid;
        result["fixed"] = state->fixed;
        result["ready"] = state->ready;
        result["ticket"] = state->ticket;
        result["peer"] = state->peer;
        result["mine"] = view(state->mine);
        result["theirs"] = view(state->theirs);
        return result;
    }
    // ticket < -1 means the request named no ticket.
    String change(int64_t role,int action,int64_t ticket,int64_t amount,int64_t item,bool locked,int64_t cash) {
        proto::TradeChange op{action,ticket < -1 ? std::nullopt : std::optional<int64_t>{ticket},amount,item,locked};
        return text(trade.change(role,op,cash));
    }
    int64_t partner() const { return trade.partner(); }
    int64_t ticket() const { return trade.ticket(); }
};
}
void register_trade() { ClassDB::register_class<KtmTrade>(); }
