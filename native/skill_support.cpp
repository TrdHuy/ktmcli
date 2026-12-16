#include "message.hpp"
#include <ktmcore/gameplay/spells.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

// Load only support columns. The engine still owns display data and textures.
bool load_curve(const Dictionary& raw, game::Curve& curve, std::vector<int>& order, bool supports) {
    const Array ids = raw.keys();
    for (int i = 0; i < ids.size(); ++i) {
        const int id = String(ids[i]).to_int();
        if (supports && id != 221 && (id < 1793 || id > 1798)) continue;
        if (raw[ids[i]].get_type() != Variant::DICTIONARY) return false;
        const Dictionary fields = raw[ids[i]];
        order.push_back(id);
        auto& columns = curve[id];
        const Array keys = fields.keys();
        for (int j = 0; j < keys.size(); ++j) {
            const int index = String(keys[j]).to_int();
            if (index < 1 || index > 3 || fields[keys[j]].get_type() != Variant::ARRAY) return false;
            const Array raw_col = fields[keys[j]];
            if (raw_col.size()!=3 || raw_col[2].get_type()!=Variant::ARRAY) return false;
            const Array values = raw_col[2];
            if (values.size()!=100) return false;
            auto& column = columns[index-1].emplace();
            column.type = raw_col[0];
            column.first = raw_col[1];
            for (int n = 0; n < 100; ++n) column.values[n] = values[n];
        }
    }
    return true;
}

class KtmSkillSupport : public RefCounted {
    GDCLASS(KtmSkillSupport, RefCounted)
    game::Spells book;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure","skills","curves","enchants"), &KtmSkillSupport::configure);
        ClassDB::bind_method(D_METHOD("resolve","learned","faction","branch"), &KtmSkillSupport::resolve);
    }
public:
    bool configure(const Dictionary& skills, const Dictionary& curves, const Dictionary& enchants) {
        game::Spells staged;
        const Array names = curves.keys();
        for (int i = 0; i < names.size(); ++i) {
            const auto key = ktmbridge::utf8(names[i]);
            game::Curve curve;
            std::vector<int> order;
            if (!load_curve(curves[names[i]],curve,order,true)) return false;
            if (!curve.empty()) staged.curves.emplace(key,std::move(curve));
        }
        const Array ids = skills.keys();
        for (int i = 0; i < ids.size(); ++i) {
            const Dictionary row = skills[ids[i]];
            const auto key = ktmbridge::utf8(row.get("RawPropertiesConfig",""));
            if (!staged.curves.contains(key)) continue;
            const int id = String(ids[i]).to_int();
            auto& skill = staged.skills[id];
            skill.id = id;
            skill.curve = key;
            skill.faction = row.get("FactionID",0);
            skill.route = row.get("SubID",0);
        }
        const Array groups = enchants.keys();
        for (int i = 0; i < groups.size(); ++i) {
            const int group = String(groups[i]).to_int();
            const Dictionary effect = enchants[groups[i]];
            const Dictionary related = effect.get("related",Dictionary());
            const Array targets = related.keys();
            for (int j = 0; j < targets.size(); ++j) {
                const int target = String(targets[j]).to_int();
                if (!load_curve(related[targets[j]], staged.related[group][target],
                                staged.enchant_order[group][target],false)) return false;
            }
        }
        book = std::move(staged);
        return true;
    }
    Dictionary resolve(const Array& rows,int faction,int branch) const {
        std::vector<game::Learned> learned;
        for (int i = 0; i < rows.size(); ++i) {
            const Dictionary row = rows[i];
            learned.push_back({int(row.get(2,0)),int(row.get(3,0)),int(row.get(6,0))});
        }
        Dictionary result;
        for (const auto& [id,bonus] : book.support(learned,faction,branch)) {
            Dictionary entry, props;
            for (auto key : bonus.order) {
                auto found = bonus.props.find(key);
                if (found == bonus.props.end()) continue;
                const auto& attr = found->second;
                Dictionary out;
                out["id"] = key;
                out["values"] = Array::make(attr.values[0],attr.values[1],attr.values[2]);
                out["types"] = Array::make(attr.types[0],attr.types[1],attr.types[2]);
                props[key] = out;
            }
            entry["damage"] = bonus.damage;
            entry["props"] = props;
            result[id] = entry;
        }
        return result;
    }
};
}
void register_skill_support() { GDREGISTER_CLASS(KtmSkillSupport); }
