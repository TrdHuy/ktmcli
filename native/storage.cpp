#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/protocol/storage.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;

proto::Item item(const Dictionary& row) {
    return {row.get(1,0),row.get(2,0),row.get(3,0),row.get(4,0),row.get(7,0),row.get(9,0),
            row.get(10,0),row.get(11,0)};
}

// Warehouse money, item eligibility and transfer lines.
class KtmStorage : public RefCounted {
    GDCLASS(KtmStorage, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("money","role","amount","carried","stored"),&KtmStorage::money);
        ClassDB::bind_method(D_METHOD("eligible","row","role","actor","site","db","worn","key"),&KtmStorage::eligible);
        ClassDB::bind_method(D_METHOD("transfer","role","row"),&KtmStorage::transfer);
        ClassDB::bind_method(D_METHOD("value","text"),&KtmStorage::value);
    }
public:
    // [body, error]: error -1 carried silver short, -2 stored silver short.
    Array money(int64_t role,int64_t amount,int64_t carried,int64_t stored) const {
        const auto result = proto::storage_money(role,amount,carried,stored);
        return Array::make(String::utf8(result.body.data(),result.body.size()),result.error);
    }
    bool eligible(const Dictionary& row,int64_t role,int64_t actor,int site,int64_t db,bool worn,
                  const Variant& key) const {
        std::optional<proto::StorageKey> expected;
        if (key.get_type() == Variant::DICTIONARY) {
            const Dictionary k = key;
            expected = proto::StorageKey{k.get("owner",0),k.get("site",0),k.get("db",0),k.get("index",0),
                                         k.get("id",0),k.get("count",0)};
        }
        return proto::storage_item(item(row),role,actor,site,db,worn,expected);
    }
    String transfer(int64_t role,const Dictionary& row) const {
        const auto text = proto::transfer(role,item(row));
        return String::utf8(text.data(),text.size());
    }
    Variant value(const String& text) const {
        const auto parsed = proto::storage_value(ktmbridge::utf8(text));
        return parsed ? Variant(*parsed) : Variant();
    }
};
}
void register_storage() { ClassDB::register_class<KtmStorage>(); }
