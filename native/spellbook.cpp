#include "spellbook.hpp"
#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>

// The client's spell data (skills.json and property curves) loaded once into
// a ktmcore spell book, so gameplay bindings can validate skills, read costs
// and pick casts without converting the book on every call.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::gameplay;

int integer(const Dictionary& row,const char* key) { return int(int64_t(row.get(key,0))); }
std::string words(const Dictionary& row,const char* key) { return utf8(row.get(key,"")); }

bool load_curve(const Dictionary& raw,game::Curve& curve,std::vector<int>& order) {
    const Array ids=raw.keys();
    for (int i=0; i<ids.size(); ++i) {
        const int id=String(ids[i]).to_int();
        if (raw[ids[i]].get_type()!=Variant::DICTIONARY) return false;
        const Dictionary fields=raw[ids[i]];
        order.push_back(id);
        auto& columns=curve[id];
        const Array keys=fields.keys();
        for (int j=0; j<keys.size(); ++j) {
            const int index=String(keys[j]).to_int();
            if (index<1 || index>3 || fields[keys[j]].get_type()!=Variant::ARRAY) return false;
            const Array column=fields[keys[j]];
            if (column.size()!=3 || column[2].get_type()!=Variant::ARRAY) return false;
            const Array values=column[2];
            // Game data lists 100 levels. A shorter list covers its first
            // levels only, as the client reads level-1 from the list.
            if (values.is_empty() || values.size()>100) return false;
            auto& target=columns[index-1].emplace();
            target.type=int(int64_t(column[0]));
            target.first=int(int64_t(column[1]));
            for (int n=0; n<values.size(); ++n) target.values[n]=int(int64_t(values[n]));
        }
    }
    return true;
}

class KtmSpellBook : public RefCounted {
    GDCLASS(KtmSpellBook,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure","data"),&KtmSpellBook::configure);
    }
public:
    game::Spells book;
    // data: {skills: {id: row}, curves: {name: {property: {column: [type, first, [100]]}}}}
    bool configure(const Dictionary& data) {
        game::Spells staged;
        const Dictionary curves=data.get("curves",Dictionary());
        const Array names=curves.keys();
        for (int i=0; i<names.size(); ++i) {
            if (curves[names[i]].get_type()!=Variant::DICTIONARY) return false;
            game::Curve curve;
            auto key=utf8(names[i]);
            if (!load_curve(curves[names[i]],curve,staged.curve_order[key])) return false;
            staged.curves.emplace(key,std::move(curve));
        }
        const Dictionary skills=data.get("skills",Dictionary());
        const Array ids=skills.keys();
        for (int i=0; i<ids.size(); ++i) {
            if (skills[ids[i]].get_type()!=Variant::DICTIONARY) return false;
            const Dictionary row=skills[ids[i]];
            const int id=String(ids[i]).to_int();
            auto& skill=staged.skills[id];
            skill.id=row.has("ID") ? integer(row,"ID") : id;
            skill.type=integer(row,"Type");
            skill.faction=integer(row,"FactionID");
            skill.route=integer(row,"SubID");
            skill.weapon=integer(row,"WeaponLimit");
            skill.cost_type=integer(row,"SkillCostType");
            skill.radius=integer(row,"AttackRadius");
            skill.aura=row.get("IsArua",false);
            skill.no_target=row.get("IsSkillNoTarget",false);
            skill.target=words(row,"TargetType");
            skill.name=words(row,"Name");
            skill.icon=words(row,"Icon");
            skill.curve=words(row,"RawPropertiesConfig");
            skill.requirement=integer(row,"RequireLevel");
            skill.maximum=integer(row,"MaxSkillLevel");
            skill.element=integer(row,"ElementalSeries");
            skill.short_desc=words(row,"ShortDesc");
            skill.description=words(row,"FullDesc");
            skill.horse_limit=row.get("HorseLimit",false);
            skill.start_skill=integer(row,"StartSkillID");
            skill.vanish_skill=integer(row,"VanishSkillID");
            skill.finish_skill=integer(row,"FinishSkillID");
        }
        book=std::move(staged);
        return true;
    }
};
} // namespace

const ktmcore::gameplay::Spells* spells_from(const Variant& value) {
    if (value.get_type()!=Variant::OBJECT) return nullptr;
    auto* holder=Object::cast_to<KtmSpellBook>(static_cast<Object*>(value));
    return holder ? &holder->book : nullptr;
}

void register_spellbook() { ClassDB::register_class<KtmSpellBook>(); }
