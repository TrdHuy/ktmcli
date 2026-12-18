#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/protocol/orders.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;
namespace wire = ktmcore::serialization;

String text(const std::string& value) { return String::utf8(value.data(),value.size()); }

proto::OrderContext context(const Dictionary& in) {
    return {in.get("role",0),in.get("server",0),in.get("zone",0),ktmbridge::utf8(in.get("token","")),
            ktmbridge::utf8(in.get("device","")),ktmbridge::utf8(in.get("platform",""))};
}

// Store purchase states and the two request messages. No platform calls.
class KtmOrders : public RefCounted {
    GDCLASS(KtmOrders, RefCounted)
    proto::StoreOrders orders;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("initialize","ids","disabled"),&KtmOrders::initialize);
        ClassDB::bind_method(D_METHOD("initialized","rows","extensions"),&KtmOrders::initialized);
        ClassDB::bind_method(D_METHOD("ready"),&KtmOrders::ready);
        ClassDB::bind_method(D_METHOD("price","id"),&KtmOrders::price);
        ClassDB::bind_method(D_METHOD("failed"),&KtmOrders::failed);
        ClassDB::bind_method(D_METHOD("stage"),&KtmOrders::stage);
        ClassDB::bind_method(D_METHOD("request","id","context"),&KtmOrders::request);
        ClassDB::bind_method(D_METHOD("receipt","value","context"),&KtmOrders::receipt);
        ClassDB::bind_method(D_METHOD("response","verify","connected","empty","result"),&KtmOrders::response);
    }
public:
    Array initialize(const Array& ids,bool disabled) {
        std::vector<std::string> list;
        for (int i = 0; i < ids.size(); ++i) list.push_back(ktmbridge::utf8(ids[i]));
        Array result;
        for (const auto& id : orders.initialize(std::move(list),disabled)) result.append(text(id));
        return result;
    }
    // rows: {id: {price, available, transaction}}.
    void initialized(const Dictionary& rows,bool extensions) {
        std::map<std::string,proto::Product> products;
        const Array keys = rows.keys();
        for (int i = 0; i < keys.size(); ++i) {
            const Dictionary row = rows[keys[i]];
            const Variant transaction = row.get("transaction",Variant());
            products[ktmbridge::utf8(keys[i])] = {ktmbridge::utf8(row.get("price","")),row.get("available",false),
                transaction.get_type() == Variant::NIL ? std::nullopt : std::optional{ktmbridge::utf8(transaction)}};
        }
        orders.initialized(std::move(products),extensions);
    }
    bool ready() const { return orders.ready(); }
    String price(const String& id) const { return text(orders.price(ktmbridge::utf8(id))); }
    void failed() { orders.failed(); }
    // 0 idle, 1 request, 2 verify.
    int stage() const { return static_cast<int>(orders.loading()); }
    Variant request(const String& id,const Dictionary& in) {
        auto message = orders.request(ktmbridge::utf8(id),context(in));
        return message ? ktmbridge::to_variant(wire::Value{std::move(*message)}) : Variant();
    }
    Dictionary receipt(const String& value,const Dictionary& in) {
        return ktmbridge::to_variant(wire::Value{orders.receipt(ktmbridge::utf8(value),context(in))});
    }
    // type: 0 none, 1 network, 2 unavailable, 3 error, 4 product, 5 success.
    Dictionary response(bool verify,bool connected,bool empty,const Variant& row) {
        std::optional<proto::OrderResult> result;
        if (row.get_type() == Variant::DICTIONARY) {
            const Dictionary r = row;
            // The decoder leaves an absent string field as null, which reads as empty.
            auto field = [&](int key) {
                const Variant value = r.get(key,Variant());
                return value.get_type() == Variant::NIL ? std::string() : ktmbridge::utf8(value);
            };
            result = proto::OrderResult{r.get(1,0),field(2),field(3),field(4)};
        }
        const auto message = orders.response(verify,connected,empty,result);
        Dictionary out;
        out["type"] = static_cast<int>(message.type);
        out["text"] = text(message.text);
        out["product"] = text(message.product);
        out["order"] = text(message.order);
        return out;
    }
};
}
void register_orders() { ClassDB::register_class<KtmOrders>(); }
