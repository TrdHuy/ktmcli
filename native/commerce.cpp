#include "message.hpp"
#include <ktmcore/gameplay/shop.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using std::int64_t;

String text(const std::string& value) {
    return String::utf8(value.data(), value.size());
}

// These projections don't use the database ID to decide visibility. Carry the
// source index there so repeated slots keep the exact winning wire dictionary.
game::BagItem entry(const Dictionary& row, int source) {
    game::BagItem value;
    value.item = {source, row.get(2,0), row.get(3,-1), row.get(4,0), row.get(7,0),
                  row.get(9,0), row.get(10,0), row.get(11,-1)};
    value.indexed = row.has(11);
    return value;
}

void include(game::BagCatalog& catalog, const Dictionary& items, int64_t id) {
    if (items.has(String::num_int64(id))) catalog.try_emplace(id);
}

Dictionary slots(const game::ItemGrid& grid, const Array& rows) {
    Dictionary result;
    for (const auto& [index, value] : grid.slots) result[index] = rows[value.item.db];
    return result;
}

game::ExchangeState::Rows offer(const Array& rows, const Dictionary& items, game::BagCatalog& catalog) {
    game::ExchangeState::Rows result;
    // One extra element signals overflow. Never marshal the hidden tail.
    result.resize(std::min<int>(rows.size(), game::Exchange::capacity + 1));
    for (int i = 0; i < rows.size() && i < game::Exchange::capacity; ++i) {
        if (rows[i].get_type() != Variant::DICTIONARY) continue;
        Dictionary row = rows[i];
        if (row.is_empty()) continue;
        auto value = entry(row, i);
        include(catalog, items, value.item.id);
        result[i] = std::move(value);
    }
    return result;
}

class KtmCommerce : public RefCounted {
    GDCLASS(KtmCommerce, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("warehouse", "session", "items", "can_move"), &KtmCommerce::warehouse);
        ClassDB::bind_method(D_METHOD("exchange", "trade", "money", "items"), &KtmCommerce::exchange);
        ClassDB::bind_method(D_METHOD("stock", "rows", "items", "recover"), &KtmCommerce::stock);
        ClassDB::bind_method(D_METHOD("listings", "rows", "prices"), &KtmCommerce::listings);
    }
public:
    Dictionary warehouse(const Dictionary& session, const Dictionary& items, bool can_move) const {
        Dictionary store = session["warehouse"];
        Array events = session.get("bag_events", Array());
        game::WarehouseState state;
        state.owner = session.get("local_id", 0);
        state.open = store["open"];
        state.changed = store.get("changed", false);
        state.money = session["money"];
        state.silver = store["silver"];
        // Movement restrictions are checked on the host's live actor.
        state.alive = can_move;
        bool reload = false;
        for (int i = 0; i < events.size() && !reload; ++i)
            reload = Dictionary(events[i]).get("reload", false);
        if (!events.is_empty()) state.reload_events = std::span(&reload, 1);
        Array rows;
        game::Stock sources;
        game::BagCatalog catalog;
        if (state.open || state.changed || !events.is_empty()) {
            rows = store["rows"];
            for (int i = 0; i < rows.size(); ++i) {
                if (rows[i].get_type() != Variant::DICTIONARY) continue;
                auto value = entry(rows[i], i);
                include(catalog, items, value.item.id);
                sources.push_back(std::move(value));
            }
            state.rows = sources;
        }
        auto view = game::Warehouse::screen(state, {}, {}, catalog);
        Dictionary result;
        result["owner"] = view.owner;
        result["open"] = view.open;
        result["can_move"] = view.can_move;
        result["money"] = view.money;
        result["silver"] = view.silver;
        result["hand_label"] = text(view.hand_label);
        result["store_label"] = text(view.store_label);
        if (view.reload) {
            result["reload"] = *view.reload;
            result["slots"] = slots(view.store, rows);
        }
        return result;
    }

    Dictionary exchange(const Dictionary& trade, int64_t money, const Dictionary& items) const {
        game::ExchangeState state;
        state.open = trade["open"];
        if (!state.open) return {};
        state.offer = trade["offer"];
        state.receive = trade["receive"];
        game::BagCatalog catalog;
        state.mine = offer(trade["mine"], items, catalog);
        state.theirs = offer(trade["theirs"], items, catalog);
        auto view = game::Exchange::screen(state, money, {}, catalog);
        Dictionary result;
        result["full"] = view->full;
        result["mine"] = slots(view->mine, trade["mine"]);
        result["theirs"] = slots(view->theirs, trade["theirs"]);
        result["available"] = view->available;
        result["tax"] = view->tax;
        Array labels;
        for (const auto& label : view->labels) labels.append(text(label));
        result["labels"] = labels;
        return result;
    }

    Array stock(const Array& rows, const Dictionary& items, bool recover) const {
        game::Shop shop;
        game::Stock goods;
        for (int i = 0; i < rows.size(); ++i) {
            if (rows[i].get_type() != Variant::DICTIONARY) continue;
            auto value = entry(rows[i], i);
            auto id = value.item.id;
            goods.push_back(std::move(value));
            if (shop.items.contains(id)) continue;
            Dictionary item = items.get(String::num_int64(id), Dictionary());
            if (item.is_empty()) continue;
            auto& def = shop.items[id];
            def.item.record.name = ktmbridge::utf8(item.get("Name", ""));
            def.item.record.equipment = item.get("IsEquip", false);
            def.item.bind_type = item.get("BindType", 0);
            def.price = item.get("Price", 0);
        }
        Array result;
        for (const auto& line : shop.stock(goods, recover)) {
            Dictionary row = rows[line.id], cell;
            cell["source"] = row;
            cell["id"] = row[1];
            cell["name"] = text(line.name);
            cell["amount"] = line.source.item.count;
            cell["locked"] = line.source.item.binding == 1;
            cell["price"] = line.price;
            cell["allowed"] = line.allowed;
            result.append(cell);
        }
        return result;
    }

    Array listings(const Array& rows, const Dictionary& prices) const {
        game::StallEntries input;
        std::map<game::ItemId, int64_t> amounts;
        for (int i = 0; i < rows.size(); ++i) {
            Dictionary row = rows[i];
            auto& line = input.emplace_back();
            line.id = row["id"];
            line.source.item.index = i;
            if (prices.has(line.id)) amounts[line.id] = prices[line.id];
        }
        auto output = game::StallItems::listings(input, amounts);
        // Update every priced stack, including earlier duplicates.
        for (const auto& line : input) {
            if (!amounts.contains(line.id)) continue;
            Dictionary target = rows[line.source.item.index];
            target["price"] = line.price;
        }
        Array result;
        for (const auto& line : output) result.append(rows[line.source.item.index]);
        return result;
    }
};
} // namespace

void register_commerce() { ClassDB::register_class<KtmCommerce>(); }
