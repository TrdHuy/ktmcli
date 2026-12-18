#include "message.hpp"
#include <ktmcore/gameplay/crystals.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using Panel = game::UpgradePanel;
using Mixer = game::Crystals;
using Id = game::ItemId;

String text(const std::string& value) {
    return String::utf8(value.data(), value.size());
}

game::UpgradeItem definition(const Dictionary& row) {
    game::UpgradeItem item;
    item.record.equipment = row.get("IsEquip", false);
    item.genre = row.get("Genre", 0);
    item.category = row.get("Category", 0);
    item.detail = row.get("DetailType", 0);
    item.particular = row.get("ParticularType", 0);
    item.level = row.get("Level", 0);
    item.series = row.get("Series", 0);
    item.value = row.get("ItemValue", 0);
    item.artifact = row.get("IsArtifact", false);
    item.binding = row.get("BindType", 0);
    item.make_cost = row.get("MakeCost", 0);
    return item;
}

game::BagItem source(const Dictionary& row) {
    game::BagItem entry;
    entry.item = {row.get(1,-1), row.get(2,-1), row.get(3,-1), row.get(4,0),
                  row.get(7,0), row.get(9,1), row.get(10,0), row.get(11,-1)};
    if (row.get(14,Variant()).get_type() == Variant::DICTIONARY) {
        Dictionary values = row[14];
        for (int key : {0,1,3})
            if (values.has(key) && values[key].get_type() == Variant::STRING)
                entry.params[key] = ktmbridge::utf8(values[key]);
    }
    return entry;
}

void prices(game::Upgrades& data, const Dictionary& table) {
    Array steps = table.get("List_Enhance_Value", Array());
    for (int i = 0; i < steps.size(); ++i) {
        Dictionary step = steps[i];
        data.steps.emplace_back(int(step["EnhanceTimes"]), std::int64_t(step["Value"]));
    }
    Array types = table.get("List_Equip_Type_Rate", Array());
    for (int i = 0; i < types.size(); ++i) {
        Dictionary type = types[i];
        data.types.emplace_back(int(type["EquipType"]), std::int64_t(type["Value"]));
    }
}

Array ids(const std::vector<Id>& entries) {
    Array result;
    for (auto id : entries) result.append(id);
    return result;
}

Dictionary order(const game::UpgradeUpdate& update) {
    Dictionary result;
    if (!update.warning.empty()) result["warning"] = text(update.warning);
    if (!update.request) return result;
    auto command = update.request->command;
    auto& value = update.request->order;
    Dictionary request;
    request["command"] = command;
    if (command != 50048) request["item"] = value.item;
    if (command == 50047 || command == 50048 || command == 50049)
        request["currency"] = value.currency;
    if (command == 50047 || command == 50048 || command == 50075 || command == 50137)
        request["stones"] = ids(value.stones);
    if (command == 50075) request["kind"] = value.kind;
    if (command == 50137) {
        request["recipe"] = value.recipe;
        request["product"] = value.product;
    }
    if (command == 50048 || command == 50049 || command == 50138) return request;
    result["order"] = request;
    return result;
}

// The caller validates the owner and inventory snapshot first. Only selected
// rows enter the quote, never the full bag or the network driver.
struct Selection {
    game::Upgrades data;
    Panel panel;

    Selection(Panel::Mode mode, const Dictionary& state, const Dictionary& items)
        : panel(mode) {
        panel.target = state["target"];
        panel.kind = state["kind"];
        panel.recipe = state.get("recipe",-1);
        panel.free_mode = state.get("free",false);
        Dictionary stock = state["stock"], slots = state["slots"];
        auto include = [&](Id id) {
            Dictionary item = items.get(String::num_int64(id),Dictionary());
            if (!item.is_empty()) data.items.try_emplace(id,definition(item));
        };
        auto read = [&](Id db) {
            if (db == -1 || !stock.has(db)) return;
            auto& value = panel.stock.emplace_back(source(stock[db]));
            value.item.db = db;
            include(value.item.id);
        };
        read(panel.target);
        read(panel.recipe);
        Array keys = slots.keys();
        for (int i = 0; i < keys.size(); ++i) {
            Id id = slots[keys[i]];
            panel.slots[int(keys[i])] = id;
            read(id);
        }
        auto target = game::BagGrid::find(panel.stock, panel.target);
        if (!target) return;
        Id gear = target->item.id;
        if (mode == Panel::enhance) {
            Dictionary refined = state.get("refined",Dictionary());
            if (refined.has(gear)) data.recipes.push_back({0,0,gear});
        } else if (mode == Panel::level_up) {
            // A stale material must not reach the pricing table or produce an order.
            for (const auto& row : panel.stock)
                if (!data.items.contains(row.item.id)) return;
            auto scroll = game::BagGrid::find(panel.stock, panel.recipe);
            if (!scroll || panel.stock.size() != panel.slots.size()+2) return;
            Array products = state["options"];
            for (int i = 0; i < products.size(); ++i) {
                Id product = products[i];
                include(product);
                data.recipes.push_back({gear,scroll->item.id,product});
            }
        }
    }
    Dictionary quote(bool requirement) const {
        auto value = requirement ? panel.requirement(data) : panel.quote(data);
        Dictionary result;
        result["money"] = value.money;
        result["rate"] = value.rate;
        if (panel.mode == Panel::level_up) {
            Dictionary preview;
            if (value.product) {
                auto& row = *value.product;
                preview[1] = row.item.db;
                preview[2] = row.item.id;
                preview[3] = row.item.slot;
                preview[4] = row.item.forge;
                preview[9] = row.item.count;
                preview[10] = row.item.binding;
                preview[11] = row.item.index;
                preview[12] = row.strong;
                preview[13] = row.series;
            }
            result["product"] = preview;
            result["count"] = std::int64_t(value.count);
        }
        return result;
    }
};

struct Crystals {
    Mixer mixer;
    game::Upgrades data;
    Crystals(const Dictionary& levels, const Dictionary& stones) {
        Array known = stones.keys();
        for (int i = 0; i < known.size(); ++i) {
            Id id = known[i];
            mixer.stones.insert(id);
            data.items.try_emplace(id,definition(stones[id]));
        }
        Array keys = levels.keys();
        for (int i = 0; i < keys.size(); ++i) {
            Id id = levels[keys[i]];
            if (mixer.stones.contains(id)) mixer.levels[int(keys[i])] = id;
        }
    }
};

class KtmForge : public RefCounted {
    GDCLASS(KtmForge, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("quote","command","state","items","table","requirement"), &KtmForge::quote);
        ClassDB::bind_method(D_METHOD("submit","command","state","items","table","session"), &KtmForge::submit);
        ClassDB::bind_method(D_METHOD("validate","state","items"), &KtmForge::validate);
        ClassDB::bind_method(D_METHOD("preview","state","levels"), &KtmForge::preview);
        ClassDB::bind_method(D_METHOD("combine","levels","stones","rows","bound"), &KtmForge::combine);
        ClassDB::bind_method(D_METHOD("split","levels","stones","row","item","table","percent","gear"), &KtmForge::split);
        ClassDB::bind_method(D_METHOD("refined","row","item","now","expiry","expires"), &KtmForge::refined);
        ClassDB::bind_method(D_METHOD("crystal_order","levels","stones","state"), &KtmForge::crystal_order);
    }
public:
    Dictionary quote(int command, const Dictionary& state, const Dictionary& items,
                     const Dictionary& table, bool requirement) const {
        Selection input(command == 50137 ? Panel::level_up : Panel::enhance,state,items);
        prices(input.data,table);
        return input.quote(requirement);
    }
    String validate(const Dictionary& state, const Dictionary& items) const {
        Selection input(Panel::enhance,state,items);
        return text(input.panel.validate(input.panel.target,input.data));
    }
    Dictionary submit(int command, const Dictionary& state, const Dictionary& items,
                      const Dictionary& table, const Dictionary& session) const {
        if (command != 50047 && command != 50075 && command != 50137) return {};
        Selection input(Panel::Mode(command),state,items);
        prices(input.data,table);
        game::UpgradeSession funds;
        funds.money = session.get("money",0);
        funds.locked = session.get("locked",0);
        return order(input.panel.submit(funds,input.data));
    }
    String preview(const Dictionary& state, const Dictionary& levels) const {
        Selection input(Panel::signet,state,Dictionary());
        Array keys = levels.keys();
        for (int i = 0; i < keys.size(); ++i) {
            Dictionary row = levels[keys[i]];
            input.data.experience[String(keys[i]).to_int()] = row["UpgardeExp"];
        }
        return text(input.panel.preview(input.data));
    }
    Dictionary combine(const Dictionary& levels, const Dictionary& stones, const Array& rows, bool bound) const {
        Crystals input(levels,stones);
        game::Stock selected;
        for (int i = 0; i < rows.size(); ++i) selected.push_back(source(rows[i]));
        auto value = input.mixer.combine(selected,bound,input.data);
        Dictionary result;
        result["fee"] = value.fee;
        result["low"] = value.low;
        result["high"] = value.high;
        result["lo"] = value.lo;
        result["hi"] = value.hi;
        return result;
    }
    Array split(const Dictionary& levels, const Dictionary& stones, const Dictionary& row,
                const Dictionary& item, const Dictionary& table, int percent, bool gear) const {
        if (item.is_empty()) return {};
        Crystals input(levels,stones);
        auto value = source(row);
        input.data.items[value.item.id] = definition(item);
        prices(input.data,table);
        return ids(input.mixer.split_stones(value,input.data,percent,gear));
    }
    Variant refined(const Dictionary& row, const Dictionary& item, std::int64_t now,
                    std::int64_t expiry, bool expires) const {
        auto value = source(row);
        if (expires) value.expires = ktmbridge::utf8(row[6]);
        auto amount = Mixer::refined(value,definition(item),now,expiry);
        return amount ? Variant(*amount) : Variant();
    }
    Dictionary crystal_order(const Dictionary& levels, const Dictionary& stones, const Dictionary& state) const {
        Crystals input(levels,stones);
        auto& mixer = input.mixer;
        int mode = state["mode"];
        if (mode != 0 && mode != -1 && mode != -2 && mode != 50138) return {};
        mixer.mode = Mixer::Mode(mode);
        mixer.bound = state["bound"];
        mixer.minimum = state["minimum"];
        mixer.money = state["money"];
        mixer.locked = state["locked"];
        Dictionary slots = state["slots"];
        Array keys = slots.keys();
        for (int i = 0; i < keys.size(); ++i)
            mixer.slots[Id(keys[i])] = source(slots[keys[i]]);
        if (mode && !mixer.slots.empty() && !mixer.slots.contains(0)) return {};
        if (mode == -2 && mixer.slots.contains(0) && !mixer.stones.contains(mixer.slots.at(0).item.id)) return {};
        return order(mixer.order(input.data));
    }
};
} // namespace

void register_forge() { ClassDB::register_class<KtmForge>(); }
