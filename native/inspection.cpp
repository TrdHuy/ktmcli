#include "message.hpp"
#include <ktmcore/gameplay/inspection.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
namespace wire = ktmcore::serialization;
using std::int64_t;

String text(const std::string& value) {
    return String::utf8(value.data(),value.size());
}
std::string caption(const Variant& value) {
    return value.get_type() == Variant::STRING ? ktmbridge::utf8(value) : std::string{};
}

// The native projection uses the source array index as a transient handle.
// Returned cells retain the original dictionary and every unknown wire field.
Dictionary project(const game::Outfit& outfit, const Array& goods, const std::vector<int>& slots) {
    Dictionary result;
    // Duplicate rows replace a slot in place, preserving the first insertion order.
    for (int slot : slots) {
        auto it = outfit.find(slot);
        if (it != outfit.end()) result[slot] = goods[int(it->second.item.db)];
    }
    return result;
}

class KtmInspection : public RefCounted {
    GDCLASS(KtmInspection, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_static_method("KtmInspection",D_METHOD("build","code","row","visuals","elements"),
                                    &KtmInspection::build);
        ClassDB::bind_static_method("KtmInspection",D_METHOD("snapshot","session","reserve"),&KtmInspection::snapshot);
    }
public:
    static Dictionary build(int code, const Dictionary& row, const Dictionary& visuals, const Dictionary& elements) {
        if (code != 111 && code != 50099) return {};
        const bool full = code == 111;
        wire::Object input;
        for (int field : {full ? 1 : 2,full ? 3 : 4,full ? 4 : 5,full ? 5 : 7,full ? 24 : 25})
            input.emplace_back(field,wire::Value{int64_t(row.get(field,0))});
        for (int field : {full ? 2 : 3,36,39})
            input.emplace_back(field,wire::Value{caption(row.get(field,""))});
        Array goods;
        std::vector<int> slots;
        if (full && row.get(27,{}).get_type() == Variant::ARRAY) {
            goods = row[27];
            wire::List entries;
            entries.reserve(goods.size());
            for (int i = 0; i < goods.size(); ++i) {
                if (goods[i].get_type() != Variant::DICTIONARY) continue;
                const Dictionary piece = goods[i];
                slots.push_back(int(piece.get(3,-1)));
                entries.push_back({wire::Object{{1,{int64_t(i)}},{2,{int64_t(piece.get(2,-1))}},
                                                {3,{int64_t(piece.get(3,-1))}}}});
            }
            input.emplace_back(27,wire::Value{std::move(entries)});
        }
        const int64_t portrait = row.get(full ? 24 : 25,0);
        const int64_t faction = row.get(full ? 4 : 5,0);
        const Dictionary portraits = visuals.get("portraits",Dictionary());
        const Dictionary schools = visuals.get("factions",Dictionary());
        const Dictionary face = portraits.get(String::num_int64(portrait),Dictionary());
        const Dictionary school = schools.get(String::num_int64(faction),Dictionary());
        game::RoleVisuals art;
        art.portraits[portrait] = caption(face.get("SpriteName",""));
        if (!school.is_empty()) {
            int element = school.get("Elemental",0);
            art.schools[faction] = {caption(school.get("Name","")),element};
            const Dictionary series = elements.get(element,Dictionary());
            if (!series.is_empty()) art.elements[element] = caption(series.get("name","Vô"));
        }
        auto card = game::Inspection::build(code,input,art);
        if (!card) return {};
        Dictionary result;
        result["id"] = card->id;
        result["name"] = text(card->name);
        result["full"] = card->full;
        result["male"] = card->male;
        result["level"] = card->level;
        result["school"] = text(card->school);
        result["portrait"] = text(card->portrait);
        result["guild"] = text(card->guild);
        result["family"] = text(card->family);
        result["color"] = Color::html(text(card->color));
        if (full) result["element"] = text(card->element);
        result["gear"] = project(card->gear,goods,slots);
        result["slots"] = Dictionary();
        result["skin"] = Dictionary();
        return result;
    }
    static Dictionary snapshot(const Dictionary& session, bool reserve) {
        game::ProfileState profile;
        const Dictionary vitals = session.get("vitals",Dictionary());
        profile.id = session["local_id"];
        profile.level = vitals.get("level",0);
        profile.name = caption(session["name"]);
        profile.faction = session["faction"];
        profile.world = session["honor"];
        profile.prestige = session["prestige"];
        profile.wealth = session["wealth"];
        Array goods;
        std::vector<int> slots;
        game::Stock entries;
        if (session.get("goods",{}).get_type() == Variant::ARRAY) {
            goods = session["goods"];
            entries.reserve(17);
            for (int i = 0; i < goods.size(); ++i) {
                if (goods[i].get_type() != Variant::DICTIONARY) continue;
                const Dictionary row = goods[i];
                const int slot = row.get(3,-1);
                if (slot < 0) continue;
                slots.push_back(slot - (reserve ? 100 : 0));
                auto& item = entries.emplace_back().item;
                item.db = i;
                item.slot = slot;
            }
        }
        auto state = game::ProfileState::snapshot(std::move(profile),entries,reserve);
        Dictionary result;
        result["id"] = state.id;
        result["name"] = text(state.name);
        result["level"] = state.level;
        result["faction"] = state.faction;
        result["world"] = state.world;
        result["prestige"] = state.prestige;
        result["wealth"] = state.wealth;
        result["reserve"] = state.reserve;
        result["gear"] = project(state.gear,goods,slots);
        return result;
    }
};
}
void register_inspection() { GDREGISTER_CLASS(KtmInspection); }
