#include "message.hpp"
#include <ktmcore/gameplay/buffs.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/callable.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using ktmbridge::utf8;
using std::int64_t;

String text(const std::string& value) { return String::utf8(value.data(),int(value.size())); }

// {2: id, 3: visual, 4: start, 5: duration, 6: level, 7: op, 8: attributes}
game::BuffEvent event(const Dictionary& row) {
    game::BuffEvent value;
    value.id = int(int64_t(row.get(2,0)));
    value.visual = int(int64_t(row.get(3,0)));
    value.start = row.get(4,0);
    value.duration = row.get(5,0);
    value.level = int(int64_t(row.get(6,0)));
    value.op = int(int64_t(row.get(7,-1)));
    value.attributes = utf8(String(row.get(8,"")));
    return value;
}

bool same(const game::BuffEvent& a, const game::BuffEvent& b) {
    return a.id == b.id && a.visual == b.visual && a.start == b.start && a.duration == b.duration &&
        a.level == b.level && a.op == b.op && a.attributes == b.attributes;
}

// The skill rows the events name, from the host's skill table keyed by id text.
game::BuffCatalog catalog(const Dictionary& skills, const std::vector<int>& ids) {
    game::BuffCatalog result;
    for (int id : ids) {
        const String key = String::num_int64(id);
        if (result.contains(id) || !skills.has(key) || skills[key].get_type() != Variant::DICTIONARY) continue;
        const Dictionary row = skills[key];
        result[id] = {utf8(String(row.get("Name",""))),utf8(String(row.get("FullDesc",""))),
                      utf8(String(row.get("ShortDesc",""))),utf8(String(row.get("Icon",""))),
                      bool(row.get("IsArua",false)),0};
    }
    return result;
}

// [id, level, name, description, icon, timer, attributes, timed, end]
Array slot(const game::BuffSlot& value) {
    Array result;
    result.append(value.id);
    result.append(value.level);
    result.append(text(value.name));
    result.append(text(value.description));
    result.append(text(value.icon));
    result.append(text(value.timer));
    result.append(text(value.attributes));
    result.append(value.timed);
    result.append(value.end);
    return result;
}

// The timed buff strip. The host formats attribute text with `describe`.
class KtmBuffs : public RefCounted {
    GDCLASS(KtmBuffs,RefCounted)
    game::Buffs buffs;
    void use(const Callable& describe) {
        if (describe.is_valid())
            buffs.describe = [describe](std::string_view attributes,std::string_view summary) {
                return utf8(String(describe.call(String::utf8(attributes.data(),int(attributes.size())),
                                                 String::utf8(summary.data(),int(summary.size())))));
            };
        else buffs.describe = nullptr;
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("reset"),&KtmBuffs::reset);
        ClassDB::bind_method(D_METHOD("receive","skills","event","now","describe"),&KtmBuffs::receive);
        ClassDB::bind_method(D_METHOD("start","skills","entries","now","describe"),&KtmBuffs::start);
        ClassDB::bind_method(D_METHOD("visible","now"),&KtmBuffs::visible);
        ClassDB::bind_method(D_METHOD("slots"),&KtmBuffs::slots);
        ClassDB::bind_method(D_METHOD("visuals"),&KtmBuffs::visuals);
        ClassDB::bind_method(D_METHOD("clock","seconds"),&KtmBuffs::clock);
    }
public:
    void reset() { buffs.reset(); }
    // True when a slot now carries this event as its source.
    bool receive(const Dictionary& skills,const Dictionary& row,int64_t now,const Callable& describe) {
        auto value = event(row);
        use(describe);
        buffs.receive(catalog(skills,{value.id}),value,now);
        // The callable refers back to the host; keep no cycle after the call.
        buffs.describe = nullptr;
        for (auto& entry : buffs.slots()) if (entry.id == value.id) return same(entry.source,value);
        return false;
    }
    // entries: [_, id, start, duration, level, _, attributes] rows, or null.
    void start(const Dictionary& skills,const Variant& entries,int64_t now,const Callable& describe) {
        use(describe);
        if (entries.get_type() != Variant::ARRAY) {
            buffs.start({},std::nullopt,now);
            buffs.describe = nullptr;
            return;
        }
        const Array rows = entries;
        std::vector<game::BuffEvent> events;
        std::vector<int> ids;
        for (int i = 0; i < rows.size(); ++i) {
            // Saved rows arrive as dictionaries keyed by field number or as arrays.
            const Variant row = rows[i];
            auto field = [&](int key) -> Variant {
                if (row.get_type() == Variant::DICTIONARY) return Dictionary(row).get(key,Variant());
                const Array values = row;
                return key < values.size() ? values[key] : Variant();
            };
            game::BuffEvent value;
            value.id = int(int64_t(field(1)));
            value.start = field(2);
            value.duration = field(3);
            value.level = int(int64_t(field(4)));
            value.attributes = utf8(String(field(6)));
            events.push_back(value);
            ids.push_back(value.id);
        }
        buffs.start(catalog(skills,ids),std::span<const game::BuffEvent>(events),now);
        buffs.describe = nullptr;
    }
    Array visible(int64_t now) {
        Array result;
        for (auto& entry : buffs.visible(now)) result.append(slot(entry));
        return result;
    }
    Array slots() const {
        Array result;
        for (auto& entry : buffs.slots()) result.append(slot(entry));
        return result;
    }
    Dictionary visuals() const {
        Dictionary result;
        for (auto [key,end] : buffs.visuals) result[key] = end;
        return result;
    }
    String clock(int64_t seconds) const { return text(game::Buffs::clock(seconds)); }
};
} // namespace

void register_effects() { ClassDB::register_class<KtmBuffs>(); }
