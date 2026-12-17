#include "message.hpp"
#include <ktmcore/gameplay/bag.hpp>
#include <ktmcore/gameplay/pickup.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <optional>
#include <vector>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using std::int64_t;

// Goods rows with their position in `series`, which the grid never reads, so
// the host can return its own dictionaries. Rows that are not dictionaries,
// or are empty, are skipped like the script's `not row` test.
struct Input {
    std::vector<game::BagItem> rows;
    game::BagCatalog items;
};

// Every parameter as text, so keys compare like the script's dictionaries.
game::ItemParams params(const Variant& value) {
    game::ItemParams result;
    if (value.get_type() != Variant::DICTIONARY) return result;
    const Dictionary source = value;
    const Array keys = source.keys();
    for (int i = 0; i < keys.size(); ++i)
        result[int(int64_t(keys[i]))] = ktmbridge::utf8(String(source[keys[i]]));
    return result;
}

// [db, id, index, count, binding, forge, params] as forge_selection.key builds it.
std::optional<game::ForgeKey> forge_key(const Variant& value) {
    if (value.get_type() != Variant::ARRAY) return {};
    const Array key = value;
    if (key.size() != 7) return {};
    return game::ForgeKey{key[0], key[1], key[2], key[3], key[4], key[5], params(key[6])};
}

Input input(const Variant& goods, const Dictionary& items) {
    Input result;
    if (goods.get_type() != Variant::ARRAY) return result;
    const Array source = goods;
    for (int i = 0; i < source.size(); ++i) {
        if (source[i].get_type() != Variant::DICTIONARY) continue;
        const Dictionary row = source[i];
        if (row.is_empty()) continue;
        game::BagItem entry;
        entry.item = {row.get(1,0), row.get(2,0), row.get(3,-1), row.get(4,0), row.get(7,0),
                      row.get(9,0), row.get(10,0), row.get(11,-1)};
        entry.indexed = row.has(11);
        entry.series = i;
        entry.params = params(row.get(14,Variant()));
        if (items.has(String::num_int64(entry.item.id))) result.items.try_emplace(entry.item.id);
        result.rows.push_back(std::move(entry));
    }
    return result;
}

PackedInt32Array positions(const game::Stock& rows) {
    PackedInt32Array result;
    for (auto& row : rows) result.append(int(row.series));
    return result;
}

class KtmBagGrid : public RefCounted {
    GDCLASS(KtmBagGrid, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("rows","goods","items"),&KtmBagGrid::rows);
        ClassDB::bind_method(D_METHOD("stock","goods","items"),&KtmBagGrid::stock);
    }
public:
    // Positions in goods, in grid order.
    PackedInt32Array rows(const Variant& goods, const Dictionary& items) const {
        auto data = input(goods,items);
        return positions(game::BagGrid::rows(data.rows,data.items));
    }
    // Positions in goods, one per database id: the last row wins, in the
    // place of the first.
    PackedInt32Array stock(const Variant& goods, const Dictionary& items) const {
        auto data = input(goods,items);
        return positions(game::BagGrid::stock(data.rows,data.items));
    }
};
// Window events checked against the live bag before they act.
class KtmForgeSelection : public RefCounted {
    GDCLASS(KtmForgeSelection, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("check","event","role","goods","items","target","slots","kind"),
                             &KtmForgeSelection::check);
    }
public:
    // event: {action, owner?, id?, index?, key?, selection?: {kind, keys}};
    // slots: {index: db}.
    bool check(const Dictionary& event, int64_t role, const Variant& goods, const Dictionary& items,
               int64_t target, const Dictionary& slots, int64_t kind) const {
        game::ForgeEvent value;
        const String action = event.get("action","");
        value.action = action == "close" ? game::ForgeEvent::close : action == "add" ? game::ForgeEvent::add
            : action == "remove" ? game::ForgeEvent::remove : action == "submit" ? game::ForgeEvent::submit
            : game::ForgeEvent::other;
        value.owner = event.get("owner",-1);
        value.id = event.get("id",0);
        value.index = int(int64_t(event.get("index",0)));
        if (value.action == game::ForgeEvent::add || value.action == game::ForgeEvent::remove) {
            auto key = forge_key(event.get("key",Variant()));
            if (!key && value.owner == role) return false;
            if (key) value.key = *key;
        }
        if (event.get("selection",Variant()).get_type() == Variant::DICTIONARY) {
            const Dictionary selection = event["selection"];
            const Variant keys = selection.get("keys",Variant());
            game::ForgeSelection data{int(int64_t(selection.get("kind",0))),{}};
            bool complete = keys.get_type() == Variant::DICTIONARY;
            if (complete) {
                const Dictionary rows = keys;
                const Array indices = rows.keys();
                for (int i = 0; i < indices.size() && complete; ++i) {
                    auto key = forge_key(rows[indices[i]]);
                    if (key) data.keys[int(int64_t(indices[i]))] = *key;
                    else complete = false;
                }
            }
            if (complete) value.selection = std::move(data);
        }
        game::ForgeSelection::Slots chosen;
        const Array indices = slots.keys();
        for (int i = 0; i < indices.size(); ++i) chosen[int(int64_t(indices[i]))] = int64_t(slots[indices[i]]);
        auto data = input(goods,items);
        return value.check(role,data.rows,data.items,target,chosen,int(kind));
    }
};
// Equipment slots, series cycles and item labels.
class KtmEquipment : public RefCounted {
    GDCLASS(KtmEquipment, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("fits","series","source","target"),&KtmEquipment::fits);
        ClassDB::bind_method(D_METHOD("slot","detail"),&KtmEquipment::slot);
        ClassDB::bind_method(D_METHOD("activation","index"),&KtmEquipment::activation);
        ClassDB::bind_method(D_METHOD("label","id","name","value"),&KtmEquipment::label);
        ClassDB::bind_method(D_METHOD("tier","units"),&KtmEquipment::tier);
        ClassDB::bind_method(D_METHOD("tables"),&KtmEquipment::tables);
    }
    template <std::size_t N>
    static Array array(const std::array<int,N>& values) {
        Array result;
        for (int value : values) result.append(value);
        return result;
    }
public:
    bool fits(const PackedInt32Array& series, int64_t source, int64_t target) const {
        std::vector<int> values(series.ptr(),series.ptr()+series.size());
        return game::equipment::fits(values,int(source),int(target));
    }
    int64_t slot(int64_t detail) const { return game::equipment::slot(int(detail)); }
    Array activation(int64_t index) const {
        auto pair = game::equipment::activation(int(index));
        return pair ? array(*pair) : Array();
    }
    String label(int64_t id, const String& name, int64_t value) const {
        auto text = game::equipment::label(id,ktmbridge::utf8(name),value);
        return String::utf8(text.data(),int(text.size()));
    }
    int64_t tier(int64_t units) const { return game::equipment::tier(int(units)); }
    // The series cycles by their GDScript names.
    Dictionary tables() const {
        namespace e = game::equipment;
        Dictionary result;
        result["FEEDS"] = array(e::feeds);
        result["DEFEATS"] = array(e::defeats);
        result["FED_BY"] = array(e::fed_by);
        result["DEFEATED_BY"] = array(e::defeated_by);
        return result;
    }
};
} // namespace

void register_bag_grid() {
    ClassDB::register_class<KtmEquipment>();
    ClassDB::register_class<KtmBagGrid>();
    ClassDB::register_class<KtmForgeSelection>();
}
