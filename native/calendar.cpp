#include "message.hpp"
#include <ktmcore/gameplay/calendar.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::gameplay;
using Calendar = game::Calendar;

String text(const std::string& s) { return String::utf8(s.data(),s.size()); }

game::Activity activity(const Dictionary& row) {
    game::Activity a;
    a.id = row.get("ID",0);
    a.minimum = row.get("LevelJoin",0);
    a.tip = utf8(row.get("MsgTips",""));
    a.state = static_cast<game::ActivityState>(int(row.get("State",0)));
    const Variant time = row.get("Time",Variant());
    if (time.get_type()==Variant::ARRAY) {
        Array slots = time;
        a.slots.emplace();
        for (int i=0; i<slots.size(); ++i) {
            Dictionary slot = slots[i];
            a.slots->push_back({slot["Hour"],slot["Minute"]});
        }
    }
    return a;
}

game::RewardInfo info(const Dictionary& item) {
    game::RewardInfo r;
    r.record.name = utf8(item["Name"]);
    r.record.icon = utf8(item.get("IconBundleDir",""))+"/"+utf8(item.get("Icon",""));
    r.record.equipment = item.get("IsEquip",false);
    r.eligible = item.get("eligible",false);
    r.series = item.get("Series",0);
    return r;
}

Dictionary reward(const game::ActivityReward& r, const Dictionary& icons, const Array& fallback) {
    Dictionary row, source;
    auto& p = r.source.item;
    source[1] = p.db;
    source[2] = p.id;
    source[3] = p.slot;
    source[4] = p.forge;
    source[5] = "";
    source[6] = "";
    source[7] = p.site;
    source[8] = "";
    source[9] = p.count;
    source[10] = p.binding;
    source[11] = p.index;
    source[12] = r.source.strong;
    source[13] = r.source.series;
    source[14] = Dictionary();
    row["source"] = source;
    row["name"] = text(r.name);
    row["id"] = p.id;
    row["count"] = p.count;
    row["equip"] = r.equipment;
    row["unbound"] = r.unbound;
    row["strong"] = r.strong;
    row["icon"] = icons.get(text(r.icon),fallback);
    row["blocked"] = r.blocked;
    return row;
}

class KtmCalendar : public RefCounted {
    GDCLASS(KtmCalendar, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("listing","row","now"), &KtmCalendar::listing);
        ClassDB::bind_method(D_METHOD("warning","row","level","moving"), &KtmCalendar::warning);
        ClassDB::bind_method(D_METHOD("preview","id","item","icons","fallback"), &KtmCalendar::preview);
        ClassDB::bind_method(D_METHOD("day","schedule","selected","now","level","items","icons","fallback"),
                             &KtmCalendar::day);
    }
public:
    Dictionary listing(const Dictionary& row, std::int64_t now) const {
        auto timing = Calendar::listing(activity(row),now);
        Dictionary out;
        out["state"] = int(timing.state);
        out["all"] = text(timing.all);
        out["next"] = text(timing.next);
        return out;
    }
    String warning(const Dictionary& row, int level, bool moving) const {
        return text(Calendar::warning(activity(row),level,moving));
    }
    Dictionary preview(std::int64_t id, const Dictionary& item, const Dictionary& icons, const Array& fallback) const {
        return reward(Calendar::preview(id,info(item),{}),icons,fallback);
    }
    Dictionary day(const Array& schedule, int selected, std::int64_t now, int level,
                   const Dictionary& items, const Dictionary& icons, const Array& fallback) const {
        std::vector<game::Activity> entries;
        Calendar::Catalog catalog;
        for (int i=0; i<schedule.size(); ++i) {
            Dictionary row = schedule[i];
            auto& a = entries.emplace_back(activity(row));
            a.name = utf8(row["ActivityName"]);
            a.map = row["MapCode"];
            a.npc = row["NPCID"];
            Array days = row["DayOfWeek"], rewards = row["ItemReward"];
            for (int j=0; j<days.size(); ++j) a.weekdays.push_back(days[j]);
            for (int j=0; j<rewards.size(); ++j) {
                game::ItemId id = rewards[j];
                a.rewards.push_back(id);
                if (items.has(id) && !catalog.contains(id)) catalog[id] = info(items[id]);
            }
        }
        auto result = Calendar::select(entries,selected,now,level,catalog);
        Array rows;
        for (auto& entry : result.entries) {
            Dictionary row;
            row["id"] = entry.id;
            row["name"] = text(entry.name);
            row["level"] = entry.minimum;
            row["time"] = text(entry.next);
            row["map"] = entry.map;
            row["npc"] = entry.npc;
            row["state"] = int(entry.state);
            Array rewards;
            for (auto& value : entry.rewards) rewards.append(reward(value,icons,fallback));
            row["rewards"] = rewards;
            rows.append(row);
        }
        Dictionary out;
        out["level"] = result.level;
        out["day"] = result.day;
        out["entries"] = rows;
        return out;
    }
};
} // namespace

void register_calendar() { ClassDB::register_class<KtmCalendar>(); }
