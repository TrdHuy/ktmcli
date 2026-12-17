#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/protocol/commerce.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;
namespace wire = ktmcore::serialization;

String text(const std::optional<std::string>& value) {
    return value ? String::utf8(value->data(),value->size()) : String();
}
std::optional<wire::Object> object(const Dictionary& data) {
    auto value = ktmbridge::from_variant(data);
    if (!value || !std::holds_alternative<wire::Object>(value->data)) return {};
    return std::get<wire::Object>(value->data);
}
Dictionary dictionary(const wire::Object& data) { return ktmbridge::to_variant(wire::Value{data}); }

// NPC shop tab, buyback list and the token catalog.
class KtmShop : public RefCounted {
    GDCLASS(KtmShop, RefCounted)
    proto::Shop shop;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("open","tab"),&KtmShop::open);
        ClassDB::bind_method(D_METHOD("close"),&KtmShop::close);
        ClassDB::bind_method(D_METHOD("catalog","data"),&KtmShop::catalog);
        ClassDB::bind_method(D_METHOD("close_catalog"),&KtmShop::close_catalog);
        ClassDB::bind_method(D_METHOD("recovered","text"),&KtmShop::recovered);
        ClassDB::bind_method(D_METHOD("sold","row"),&KtmShop::sold);
        ClassDB::bind_method(D_METHOD("snapshot"),&KtmShop::snapshot);
        ClassDB::bind_method(D_METHOD("take_catalog"),&KtmShop::take_catalog);
        ClassDB::bind_method(D_METHOD("buy","role","id","count"),&KtmShop::buy);
        ClassDB::bind_method(D_METHOD("recover","role","id"),&KtmShop::recover);
        ClassDB::bind_method(D_METHOD("sell","role","id","row","key"),&KtmShop::sell);
        ClassDB::bind_method(D_METHOD("purchase","role","id","count","group","store","coupon"),&KtmShop::purchase);
        ClassDB::bind_method(D_METHOD("pack","id"),&KtmShop::pack);
        ClassDB::bind_method(D_METHOD("top_up","text"),&KtmShop::top_up);
        ClassDB::bind_method(D_METHOD("tab"),&KtmShop::tab);
    }
public:
    void open(const Dictionary& tab) { if (auto data = object(tab)) shop.open(std::move(*data)); }
    void close() { shop.close(); }
    void catalog(const Dictionary& data) { if (auto value = object(data)) shop.catalog(std::move(*value)); }
    void close_catalog() { shop.close_catalog(); }
    void recovered(const String& line) { shop.recovered(ktmbridge::utf8(line)); }
    void sold(const Dictionary& row) { if (auto data = object(row)) shop.sold(std::move(*data)); }
    Dictionary snapshot() {
        Dictionary result;
        auto view = shop.snapshot();
        if (!view) return result;
        result["open"] = view->open;
        result["tab"] = dictionary(view->tab);
        return result;
    }
    Dictionary tab() const { return dictionary(shop.tab()); }
    Dictionary take_catalog() {
        auto data = shop.take_catalog();
        return data ? dictionary(*data) : Dictionary();
    }
    String buy(int64_t role,int64_t id,int64_t count) const { return text(shop.buy(role,id,count)); }
    String recover(int64_t role,int64_t id) const { return text(shop.recover(role,id)); }
    String sell(int64_t role,int64_t id,const Dictionary& row,const Dictionary& key) const {
        const proto::Item item{row.get(1,0),row.get(2,0),row.get(3,0),row.get(4,0),row.get(7,0),row.get(9,0),
                               row.get(10,0),row.get(11,0)};
        const proto::SaleKey sale{key.get("owner",0),key.get("id",0),key.get("slot",0),key.get("count",0),
                                  key.get("bind",0),key.get("forge",0)};
        return text(shop.sell(role,id,item,sale));
    }
    String purchase(int64_t role,int64_t id,int64_t count,int group,int64_t store,int64_t coupon) const {
        return text(shop.purchase(role,id,count,group,store,coupon));
    }
    String pack(const String& id) const { return text(shop.pack(ktmbridge::utf8(id))); }
    bool top_up(const String& line) const { return proto::Shop::top_up(ktmbridge::utf8(line)); }
};
}
void register_shop() { ClassDB::register_class<KtmShop>(); }
