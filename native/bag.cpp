#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/inventory.hpp>

// Bag rules: attribute arithmetic, item eligibility and actions, enhancement
// limits and the role's worn and bag indexes. The host keeps the goods rows
// and the item catalogue; the core returns decisions and row indexes.
namespace {
using namespace godot;
using ktmbridge::from_variant;
using ktmbridge::to_variant;
namespace state = ktmcore::state;
namespace wire = ktmcore::serialization;

wire::Object object(const Dictionary& row) {
    wire::Object result;
    const Array keys=row.keys();
    for (int i=0; i<keys.size(); ++i) {
        if (keys[i].get_type()!=Variant::INT) continue;
        if (auto value=from_variant(row[keys[i]])) result.emplace_back(int32_t(int64_t(keys[i])),std::move(*value));
    }
    return result;
}
state::Attr attribute(const Variant& value) {
    if (value.get_type()!=Variant::DICTIONARY) return {};
    const Dictionary row=value;
    const Array values=row.get("values",Array());
    const Array types=row.get("types",Array());
    state::Attribute result{int64_t(row.get("id",0)),{}};
    for (int i=0; i<3; ++i) {
        if (i<values.size()) result.values[i]=int32_t(int64_t(values[i]));
        if (i<types.size()) result.types[i]=int32_t(int64_t(types[i]));
    }
    return result;
}
Variant attribute(const state::Attr& value) {
    if (!value) return Variant();
    Dictionary row;
    row["id"]=value->id;
    row["values"]=Array::make(value->values[0],value->values[1],value->values[2]);
    row["types"]=Array::make(value->types[0],value->types[1],value->types[2]);
    return row;
}
// A catalogue entry (ItemID, BindType, Level, DetailType, ParticularType ...).
state::ItemInfo info(const Dictionary& item) {
    state::ItemInfo result;
    result.id=int64_t(item.get("ItemID",0));
    result.binding=int64_t(item.get("BindType",0));
    result.level=int64_t(item.get("Level",0));
    result.detail=int64_t(item.get("DetailType",0));
    result.kind=int64_t(item.get("ParticularType",-1));
    result.equipment=item.get("IsEquip",false);
    result.medicine=item.get("IsMedicine",false);
    result.script=item.get("IsScriptItem",false);
    result.artifact=item.get("IsArtifact",false);
    const Array requirements=item.get("ListReqProp",Array());
    for (int i=0; i<requirements.size(); ++i) {
        const Dictionary req=requirements[i];
        result.requirements.emplace_back(int(int64_t(req.get("ReqPropType",0))),int64_t(req.get("ReqPropValue",0)));
    }
    return result;
}
// route, level, faction, sex, reserve and the faction table for the element.
state::ItemContext context(const Dictionary& ctx) {
    state::ItemContext result;
    result.route=int64_t(ctx.get("route",-1));
    result.level=int64_t(ctx.get("level",0));
    result.faction=int64_t(ctx.get("faction",-1));
    result.sex=int64_t(ctx.get("sex",-1));
    result.reserve=ctx.get("reserve",false);
    const Dictionary factions=ctx.get("factions",Dictionary());
    const String key=String::num_int64(result.faction);
    if (factions.has(key)) {
        const Dictionary faction=factions[key];
        if (!faction.is_empty()) result.element=int64_t(faction.get("Elemental",0));
    }
    return result;
}

class KtmBag : public RefCounted {
    GDCLASS(KtmBag,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("same","a","b"),&KtmBag::same);
        ClassDB::bind_method(D_METHOD("different","a","b"),&KtmBag::different);
        ClassDB::bind_method(D_METHOD("combine","a","op","b"),&KtmBag::combine);
        ClassDB::bind_method(D_METHOD("item","item"),&KtmBag::item);
        ClassDB::bind_method(D_METHOD("can_sell","item","forge"),&KtmBag::can_sell);
        ClassDB::bind_method(D_METHOD("eligible","item","context"),&KtmBag::eligible);
        ClassDB::bind_method(D_METHOD("duration","seconds"),&KtmBag::duration);
        ClassDB::bind_method(D_METHOD("weapon","record","catalog"),&KtmBag::weapon);
        ClassDB::bind_method(D_METHOD("decorate","row","item","context","units"),&KtmBag::decorate);
    }
public:
    bool same(const Variant& a,const Variant& b) const { return state::same(attribute(a),attribute(b)); }
    bool different(const Variant& a,const Variant& b) const { return state::different(attribute(a),attribute(b)); }
    // b is an attribute or a number applied to all three values.
    Variant combine(const Variant& a,const String& op,const Variant& b) const {
        if (op.length()!=1) return Variant();
        const char code=char(op.unicode_at(0));
        if (b.get_type()==Variant::DICTIONARY) return attribute(state::combine(attribute(a),code,attribute(b)));
        if (b.get_type()==Variant::NIL) return Variant();
        return attribute(state::combine(attribute(a),code,int32_t(int64_t(b))));
    }
    // [usable, coupon, enhanceable]
    Array item(const Dictionary& item) const {
        auto value=info(item);
        return Array::make(value.usable(),value.coupon(),value.enhanceable());
    }
    bool can_sell(const Dictionary& item,int64_t forge) const { return !item.is_empty() && state::can_sell(info(item),forge); }
    bool eligible(const Dictionary& item,const Dictionary& ctx) const { return state::eligible(info(item),context(ctx)); }
    String duration(int64_t seconds) const { return String::utf8(state::duration(seconds).c_str()); }
    Dictionary weapon(const Dictionary& record,const PackedInt64Array& catalog) const {
        std::set<int64_t> ids(catalog.ptr(),catalog.ptr()+catalog.size());
        return to_variant(wire::Value{state::weapon(object(record),ids)});
    }
    // {equip, usable, blocked, unbound, strong, tier, actions: [0 equip, 1 use,
    //  2 discard, 3 split, 4 share], snapshot: {db, id, index, count, binding, position?}}
    Dictionary decorate(const Dictionary& row,const Dictionary& item,const Dictionary& ctx,int64_t units) const {
        auto cell=state::decorate(object(row),info(item),context(ctx),units);
        Dictionary snapshot;
        snapshot["db"]=cell.snapshot.db;
        snapshot["id"]=cell.snapshot.id;
        snapshot["index"]=cell.snapshot.index;
        snapshot["count"]=cell.snapshot.count;
        snapshot["binding"]=cell.snapshot.binding;
        if (cell.snapshot.position) snapshot["position"]=*cell.snapshot.position;
        Array actions;
        for (auto action:cell.actions) actions.append(int64_t(action));
        Dictionary result;
        result["equip"]=cell.equip;
        result["usable"]=cell.usable;
        result["blocked"]=cell.blocked;
        result["unbound"]=cell.unbound;
        result["strong"]=cell.strong;
        result["tier"]=cell.tier;
        result["actions"]=actions;
        result["snapshot"]=snapshot;
        return result;
    }
};

// The role's goods: worn positions, bag slots, counts and enhancement limits.
class KtmBagIndex : public RefCounted {
    GDCLASS(KtmBagIndex,RefCounted)
    state::Inventory inventory;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("load","rows"),&KtmBagIndex::load);
        ClassDB::bind_method(D_METHOD("first","rows","position"),&KtmBagIndex::first);
        ClassDB::bind_method(D_METHOD("has_item","rows","id"),&KtmBagIndex::has_item);
        ClassDB::bind_method(D_METHOD("count","rows","id"),&KtmBagIndex::count);
        ClassDB::bind_method(D_METHOD("set_refined","ids"),&KtmBagIndex::set_refined);
        ClassDB::bind_method(D_METHOD("limit","item"),&KtmBagIndex::limit);
    }
public:
    // The host's goods list is shared with the role and changes between
    // loads, so lookups read the rows passed with each call.
    void read(const Array& rows) {
        std::vector<wire::Object> entries;
        entries.reserve(rows.size());
        for (int i=0; i<rows.size(); ++i) entries.push_back(object(rows[i]));
        inventory.load(std::move(entries));
    }
    // rows: the role's goods without nulls. {"worn": {position: row}, "slots": {bag index: row}}
    Dictionary load(const Array& rows) {
        read(rows);
        Dictionary worn,slots;
        for (auto [position,index]:inventory.worn) worn[position]=int64_t(index);
        for (auto [key,index]:inventory.slots) slots[key]=int64_t(index);
        Dictionary result;
        result["worn"]=worn;
        result["slots"]=slots;
        return result;
    }
    int64_t first(const Array& rows,int64_t position) {
        read(rows);
        auto index=inventory.first(position);
        return index ? int64_t(*index) : -1;
    }
    bool has_item(const Array& rows,int64_t id) { read(rows); return inventory.has(id); }
    int64_t count(const Array& rows,int64_t id) { read(rows); return inventory.count(id); }
    void set_refined(const PackedInt64Array& ids) { inventory.refined=std::set<int64_t>(ids.ptr(),ids.ptr()+ids.size()); }
    int64_t limit(const Dictionary& item) const { return inventory.limit(info(item)); }
};
} // namespace

void register_bag() {
    ClassDB::register_class<KtmBag>();
    ClassDB::register_class<KtmBagIndex>();
}
