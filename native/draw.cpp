#include "message.hpp"
#include <ktmcore/gameplay/draw.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::gameplay;

String text(const std::string& s) { return String::utf8(s.data(),s.size()); }

int number(const Variant& v) {
    return v.get_type()==Variant::STRING ? int(String(v).to_int()) : int(v);
}

void catalog_item(game::Calendar::Catalog& catalog, const Dictionary& items, game::ItemId id, int series) {
    Dictionary item = items.get(String::num_int64(id),Dictionary());
    if (item.is_empty()) return;
    auto& entry = catalog[id];
    entry.series = number(item.get("Series",series));
    entry.record.name = utf8(item.get("Name",""));
    entry.record.icon = utf8(item.get("IconBundleDir",""))+"/"+utf8(item.get("Icon",""));
}

Dictionary card(const game::DrawCell& cell) {
    Dictionary row, source;
    if (cell.source) {
        const auto& item = cell.source->item;
        source[1] = item.db;
        source[2] = item.id;
        source[3] = item.slot;
        source[4] = item.forge;
        source[7] = item.site;
        source[9] = item.count;
        source[10] = item.binding;
        source[11] = item.index;
        source[12] = cell.source->strong;
        source[13] = cell.source->series;
    }
    row["source"] = source;
    row["name"] = text(cell.name);
    row["qty"] = cell.quantity;
    row["effect"] = cell.effect;
    row["icon"] = Array();
    row["count"] = 1;
    row["color"] = Color(1,1,1,1);
    return row;
}

class KtmDraw : public RefCounted {
    GDCLASS(KtmDraw, RefCounted)
    game::PrizeDraw draw;
    game::Prayer spin;

    Array wheel() const {
        return Array::make(draw.stop,draw.begin,draw.claim,draw.choices,draw.remaining,
                           draw.index,draw.pause,draw.elapsed,text(draw.warning));
    }
    Array prayer() const {
        return Array::make(spin.start,spin.target,spin.total,spin.walked,spin.speed,spin.life,
                           spin.snap,spin.rolling,spin.selected,spin.angle());
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("receive","data","items","rounds"), &KtmDraw::receive);
        ClassDB::bind_method(D_METHOD("request","action","method"), &KtmDraw::request);
        ClassDB::bind_method(D_METHOD("advance","delta"), &KtmDraw::advance);
        ClassDB::bind_method(D_METHOD("apply_prayer","state","offset"), &KtmDraw::apply_prayer);
        ClassDB::bind_method(D_METHOD("advance_prayer","delta"), &KtmDraw::advance_prayer);
        ClassDB::bind_method(D_METHOD("describe","key","records","skills","items","icons"), &KtmDraw::describe);
    }
public:
    Array receive(const Dictionary& data, const Dictionary& items, int rounds) {
        std::vector<int> fields;
        Array values = data.get(3,Array());
        for (int i=0; i<values.size(); ++i) fields.push_back(values[i]);
        std::vector<game::DrawPrize> prizes;
        game::Calendar::Catalog catalog;
        if (!fields.empty() && fields.front()==0) {
            Array entries = data.get(1,Array());
            for (int i=0; i<entries.size(); ++i) {
                Dictionary entry = entries[i];
                prizes.push_back({entry[1],entry[2],entry[3]});
                catalog_item(catalog,items,entry[1],0);
            }
        }
        const int pos = data.get(2,-1);
        auto before = draw.history.size();
        bool accepted = draw.receive(prizes,pos,fields,catalog,rounds);
        Array rows;
        if (accepted && fields.front()==0)
            for (auto& cell : draw.rows) rows.append(card(cell));
        // Keep references to host-decorated icons and descriptions on claim.
        return Array::make(accepted,wheel(),rows,draw.history.size()>before ? pos : -1);
    }
    Array request(int action, int method) {
        Dictionary order;
        if (auto intent = draw.request(action,method)) {
            order["op"] = "draw";
            order["action"] = intent->action;
            order["method"] = intent->method;
        }
        return Array::make(order,wheel());
    }
    Array advance(double delta) {
        bool moved = draw.step(delta);
        return Array::make(moved,wheel());
    }
    Array apply_prayer(const Dictionary& state, int offset) {
        spin.apply(state["action"],utf8(state.get("key","")),state.get("stop",0),state.get("rounds",0),offset);
        return prayer();
    }
    Array advance_prayer(double delta) {
        spin.step(delta);
        return prayer();
    }
    Dictionary describe(const String& key, const Array& records, const Dictionary& skills,
                        const Dictionary& items, const Dictionary& icons) const {
        std::vector<game::Blessing::Record> prayers;
        std::map<game::ItemId,std::string> names;
        game::Calendar::Catalog catalog;
        for (int i=0; i<records.size(); ++i) {
            Dictionary row = records[i];
            if (String(row["Result"])!=key) continue;
            auto& record = prayers.emplace_back();
            record.result = utf8(key);
            record.word = utf8(row["PrayWord"]);
            record.thing = utf8(row["PrayThing"]);
            Array effects = row["Buffs"], gifts = row["Items"];
            for (int j=0; j<effects.size(); ++j) {
                Dictionary effect = effects[j];
                int id = number(effect["Key"]);
                record.buffs.push_back({id,number(effect["Value"])});
                Dictionary skill = skills.get(String::num_int64(id),Dictionary());
                if (!skill.is_empty()) names[id] = utf8(skill["Name"]);
            }
            for (int j=0; j<gifts.size(); ++j) {
                Dictionary gift = gifts[j];
                int id = number(gift["Key"]);
                record.items.push_back({id,number(gift["Value"])});
                catalog_item(catalog,items,id,-1);
            }
        }
        auto details = game::Blessing::describe(utf8(key),prayers,names,catalog,{});
        Dictionary result;
        result["history"] = text(details.history);
        result["word"] = text(details.word);
        result["thing"] = text(details.thing);
        result["buffs"] = text(details.buffs);
        Array awards;
        for (auto& gift : details.awards) {
            Dictionary award, source;
            source[2] = gift.source.item.id;
            source[9] = gift.source.item.count;
            source[10] = gift.source.item.binding;
            source[12] = gift.source.strong;
            source[13] = gift.source.series;
            award["source"] = source;
            award["id"] = gift.source.item.id;
            award["count"] = gift.source.item.count;
            award["name"] = text(gift.name);
            award["icon"] = icons.get(text(gift.icon),icons.get("Icon/EquipIcon1.unity3d/hoicham",Array()));
            awards.append(award);
        }
        result["awards"] = awards;
        return result;
    }
};
} // namespace

void register_draw() { ClassDB::register_class<KtmDraw>(); }
