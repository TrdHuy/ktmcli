#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/gameplay/consumables.hpp>

// Automatic food and medicine, and the two quick item slots, from ktmcore
// gameplay/consumables. The host passes only the item facts the core reads:
// products [id, name, usable, life growth or null, mana growth or null] and
// goods [db id, item id, count, binding]. Names and icons stay in the host.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace gameplay = ktmcore::gameplay;
namespace protocol = ktmcore::protocol;

gameplay::Products products(const Array& rows) {
    gameplay::Products result;
    for (int i=0; i<rows.size(); ++i) {
        const Array row=rows[i];
        gameplay::Consumable item;
        item.name=utf8(row[1]);
        item.medicine=bool(row[2]);
        if (row[3].get_type()!=Variant::NIL) item.life_growth=int(int64_t(row[3]));
        if (row[4].get_type()!=Variant::NIL) item.mana_growth=int(int64_t(row[4]));
        result.insert_or_assign(int64_t(row[0]),std::move(item));
    }
    return result;
}
std::optional<std::vector<protocol::Item>> goods(const Variant& value) {
    if (value.get_type()!=Variant::ARRAY) return {};
    const Array rows=value;
    std::vector<protocol::Item> result;
    for (int i=0; i<rows.size(); ++i) {
        // A malformed row is skipped rather than read out of bounds.
        if (rows[i].get_type()!=Variant::ARRAY) continue;
        const Array row=rows[i];
        if (row.size()<4) continue;
        protocol::Item item{};
        item.db=row[0];
        item.id=row[1];
        item.count=row[2];
        item.binding=row[3];
        result.push_back(item);
    }
    return result;
}
std::optional<gameplay::Goods> view(const std::optional<std::vector<protocol::Item>>& rows) {
    if (!rows) return {};
    return gameplay::Goods(*rows);
}

class KtmConsumables : public RefCounted {
    GDCLASS(KtmConsumables,RefCounted)
    gameplay::Consumables state;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("tick","now","config","goods","products","food_buff","vitals"),&KtmConsumables::tick);
    }
public:
    // config: [food, medicine, life id, mana id, life threshold, mana threshold] or null.
    // vitals: [life, mana, life limit, mana limit] or null. {} or {uses, messages}.
    Dictionary tick(int64_t now,const Variant& config,const Variant& stock,const Array& items,bool food_buff,const Variant& vitals) {
        std::optional<gameplay::SupplyConfig> setup;
        if (config.get_type()==Variant::ARRAY) {
            const Array row=config;
            setup.emplace();
            setup->food=row[0];
            setup->medicine=row[1];
            setup->ids={int64_t(row[2]),int64_t(row[3])};
            setup->thresholds={int(int64_t(row[4])),int(int64_t(row[5]))};
        }
        std::optional<gameplay::Vitals> body;
        if (vitals.get_type()==Variant::ARRAY) {
            const Array row=vitals;
            body.emplace();
            body->values={int64_t(row[0]),int64_t(row[1])};
            body->limits={int64_t(row[2]),int64_t(row[3])};
        }
        auto rows=goods(stock);
        auto out=state.tick(now,setup ? &*setup : nullptr,view(rows),products(items),food_buff,body ? &*body : nullptr);
        Dictionary result;
        if (!out) return result;
        Array uses,messages;
        for (auto& group:out->uses) {
            Array ids;
            for (auto id:group) ids.append(id);
            uses.append(ids);
        }
        for (auto& text:out->messages) messages.append(String::utf8(text.c_str()));
        result["uses"]=uses;
        result["messages"]=messages;
        return result;
    }
};

Array entry(const gameplay::QuickEntry& value) {
    return Array::make(value.id,value.count,value.flash,value.usable,value.unbound);
}

class KtmQuickItems : public RefCounted {
    GDCLASS(KtmQuickItems,RefCounted)
    gameplay::QuickItems state;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmQuickItems::clear);
        ClassDB::bind_method(D_METHOD("use","id","goods","products","allowed"),&KtmQuickItems::use);
        ClassDB::bind_method(D_METHOD("tick","role","slots","goods","products","allowed","events","now"),&KtmQuickItems::tick);
    }
    static Dictionary action(const gameplay::QuickResult& out) {
        Dictionary result;
        if (out.use) result["use"]=*out.use;
        if (!out.warning.empty()) result["warning"]=String::utf8(out.warning.c_str());
        return result;
    }
public:
    void clear() { state.clear(); }
    Dictionary use(int64_t id,const Array& stock,const Array& items,bool allowed) const {
        auto rows=goods(stock);
        return action(gameplay::QuickItems::use(id,*rows,products(items),allowed));
    }
    // slots: [first, second] or null; events: [[slot, select or null, hold, binding]].
    // {slots, entries: [[id, count, flash, usable, unbound]], options: [[id, binding]], slot, use, warning, save}
    Dictionary tick(int64_t role,const Variant& slots,const Variant& stock,const Array& items,bool allowed,
                    const Array& events,int64_t now) {
        std::optional<gameplay::QuickSlots> boxes;
        if (slots.get_type()==Variant::ARRAY) {
            const Array row=slots;
            boxes=gameplay::QuickSlots{int64_t(row[0]),int64_t(row[1])};
        }
        std::vector<gameplay::QuickEvent> list;
        for (int i=0; i<events.size(); ++i) {
            const Array row=events[i];
            gameplay::QuickEvent event;
            event.slot=int(int64_t(row[0]));
            if (row[1].get_type()!=Variant::NIL) event.select=int64_t(row[1]);
            event.hold=row[2];
            event.binding=row[3];
            list.push_back(event);
        }
        auto rows=goods(stock);
        auto out=state.tick(role,boxes ? &*boxes : nullptr,view(rows),products(items),allowed,list,now);
        Dictionary result=action(out);
        if (boxes) result["slots"]=Array::make((*boxes)[0],(*boxes)[1]);
        if (out.entries) result["entries"]=Array::make(entry((*out.entries)[0]),entry((*out.entries)[1]));
        if (out.slot) {
            Array options;
            for (auto& option:out.options) options.append(Array::make(option.id,option.binding));
            result["options"]=options;
            result["slot"]=int64_t(out.slot);
        }
        if (out.save) result["save"]=true;
        return result;
    }
};
} // namespace

void register_supplies() {
    ClassDB::register_class<KtmConsumables>();
    ClassDB::register_class<KtmQuickItems>();
}
