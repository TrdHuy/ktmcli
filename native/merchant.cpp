#include "message.hpp"
#include "rating.hpp"
#include <unordered_map>
#include <ktmcore/gameplay/merchant.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <vector>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using std::int64_t;

String text(const std::string& value) { return String::utf8(value.data(),int(value.size())); }
game::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }

// A bag row. `series` carries the hash of the whole dictionary, so a sale
// snapshot matches only an identical row, as the script's `in` test does.
// Parameters keep the text values the rating reads.
game::BagItem bag_item(const Dictionary& row) {
    game::BagItem entry;
    entry.item = {row.get(1,0), row.get(2,0), row.get(3,0), row.get(4,0), row.get(7,0),
                  row.get(9,0), row.get(10,0), row.get(11,-1)};
    entry.series = int64_t(row.hash());
    if (row.get(14,Variant()).get_type() == Variant::DICTIONARY) {
        const Dictionary values = row[14];
        const Array keys = values.keys();
        for (int i = 0; i < keys.size(); ++i)
            if (values[keys[i]].get_type() == Variant::STRING)
                entry.params[int(int64_t(keys[i]))] = ktmbridge::utf8(values[keys[i]]);
    }
    return entry;
}

std::vector<game::BagItem> bag(const Variant& goods) {
    std::vector<game::BagItem> rows;
    if (goods.get_type() != Variant::ARRAY) return rows;
    const Array source = goods;
    for (int i = 0; i < source.size(); ++i)
        if (source[i].get_type() == Variant::DICTIONARY) rows.push_back(bag_item(source[i]));
    return rows;
}

std::vector<ktmcore::protocol::Item> items(const std::vector<game::BagItem>& rows) {
    std::vector<ktmcore::protocol::Item> result;
    for (auto& row : rows) result.push_back(row.item);
    return result;
}

// The selling trip when the bag fills up: start, announcements, the queue
// of low rated equipment and the return home.
class KtmMerchant : public RefCounted {
    GDCLASS(KtmMerchant,RefCounted)
    game::Merchant merchant;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("track","now","mode"),&KtmMerchant::track);
        ClassDB::bind_method(D_METHOD("start","now","enabled","goods","map","point","role"),&KtmMerchant::start);
        ClassDB::bind_method(D_METHOD("announce","now"),&KtmMerchant::announce);
        ClassDB::bind_method(D_METHOD("eligible","row","item"),&KtmMerchant::eligible);
        ClassDB::bind_method(D_METHOD("below","units","threshold"),&KtmMerchant::below);
        ClassDB::bind_method(D_METHOD("collect","goods","items","rating","threshold","now"),&KtmMerchant::collect);
        ClassDB::bind_method(D_METHOD("ready","now"),&KtmMerchant::ready);
        ClassDB::bind_method(D_METHOD("tick","now","sort","enabled","goods"),&KtmMerchant::tick);
        ClassDB::bind_method(D_METHOD("stop"),&KtmMerchant::stop);
        ClassDB::bind_method(D_METHOD("aim","point"),&KtmMerchant::aim);
        ClassDB::bind_method(D_METHOD("state"),&KtmMerchant::state);
    }
public:
    void track(int64_t now,int64_t mode) { merchant.track(now,int(mode)); }
    bool start(int64_t now,bool enabled,const Variant& goods,int64_t map,const Vector2& point,int64_t role) {
        auto rows = items(bag(goods));
        return merchant.start(now,enabled,rows,int(map),position(point),role);
    }
    bool announce(int64_t now) { return merchant.announce(now); }
    bool eligible(const Dictionary& row,const Dictionary& item) const {
        return game::Merchant::eligible(bag_item(row),ktm_item_spec(item));
    }
    // units: the score's StarLevel, or null without a score.
    bool below(const Variant& units,int64_t threshold) const {
        std::optional<game::StarScore> score;
        if (units.get_type() != Variant::NIL) score = game::StarScore{{},int(int64_t(units))};
        return game::Merchant::below(score,int(threshold));
    }
    // rating: the host object with calculate(item, forge, params) and
    // label(item, forge). Returns [[db, label]] for the queued sales.
    Array collect(const Variant& goods,const Dictionary& table,const Variant& rating,int64_t threshold,int64_t now) {
        auto rows = bag(goods);
        Object* rater = rating.get_type() == Variant::OBJECT ? static_cast<Object*>(rating) : nullptr;
        // Source dictionaries by row hash, for the host calls.
        std::unordered_map<int64_t,Dictionary> sources;
        if (goods.get_type() == Variant::ARRAY) {
            const Array source = goods;
            for (int i = 0; i < source.size(); ++i)
                if (source[i].get_type() == Variant::DICTIONARY) {
                    const Dictionary row = source[i];
                    sources.try_emplace(int64_t(row.hash()),row);
                }
        }
        game::ItemSpecs specs;
        for (auto& row : rows) {
            const String key = String::num_int64(row.item.id);
            if (!specs.contains(row.item.id) && table.has(key) && table[key].get_type() == Variant::DICTIONARY)
                specs[row.item.id] = ktm_item_spec(table[key]);
        }
        auto item = [&](const game::BagItem& row) { return Dictionary(table[String::num_int64(row.item.id)]); };
        auto score = [&](const game::BagItem& row,const game::ItemSpec&) -> std::optional<game::StarScore> {
            if (!rater) return {};
            const Dictionary source = sources[row.series];
            const Variant params = source.get(14,Variant());
            const Dictionary value = rater->call("calculate",item(row),row.item.forge,
                                                 params.get_type() == Variant::NIL ? Variant(Dictionary()) : params);
            if (value.is_empty()) return {};
            return game::StarScore{{},int(int64_t(value.get("StarLevel",0)))};
        };
        auto label = [&](const game::BagItem& row,const game::ItemSpec&) {
            return rater ? ktmbridge::utf8(String(rater->call("label",item(row),row.item.forge))) : std::string();
        };
        merchant.collect(rows,specs,score,label,int(threshold),now);
        Array queued;
        for (auto& order : merchant.pending) {
            Array entry;
            entry.append(order.sell);
            entry.append(text(order.label));
            queued.append(entry);
        }
        return queued;
    }
    void ready(int64_t now) { merchant.ready(now); }
    // {} | {sell, owner, label} | {back: {map, point}, sort, disable}
    Dictionary tick(int64_t now,bool sort,bool enabled,const Variant& goods) {
        auto rows = bag(goods);
        bool still = enabled;
        auto intent = merchant.tick(now,sort,still,rows);
        Dictionary result;
        if (auto order = std::get_if<game::SaleOrder>(&intent)) {
            result["sell"] = order->sell;
            result["owner"] = order->owner;
            result["label"] = text(order->label);
        } else if (auto trip = std::get_if<game::ReturnTrip>(&intent)) {
            Dictionary home;
            home["map"] = trip->map;
            home["point"] = Vector2(trip->point.x,trip->point.y);
            result["back"] = home;
            result["sort"] = trip->sort;
            result["disable"] = enabled && !still;
        }
        return result;
    }
    void stop() { merchant.stop(); }
    // The NPC the host found on the map, or null when there is none.
    void aim(const Variant& point) {
        if (point.get_type() == Variant::VECTOR2 && Vector2(point) != Vector2(INFINITY,INFINITY))
            merchant.target = position(point);
        else merchant.target.reset();
    }
    Dictionary state() const {
        Dictionary result;
        result["next"] = merchant.next;
        result["due"] = merchant.due;
        result["active"] = merchant.active;
        result["selling"] = merchant.selling;
        result["had_items"] = merchant.had_items;
        result["returning"] = merchant.returning;
        result["target"] = merchant.target ? Vector2(merchant.target->x,merchant.target->y) : Vector2(INFINITY,INFINITY);
        result["fight"] = merchant.fight;
        result["owner"] = merchant.owner;
        result["next_message"] = merchant.next_message;
        result["intro"] = merchant.intro;
        result["pending"] = int64_t(merchant.pending.size());
        return result;
    }
};
} // namespace

void register_merchant() { ClassDB::register_class<KtmMerchant>(); }
