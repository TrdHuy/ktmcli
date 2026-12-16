#include "message.hpp"
#include <ktmcore/gameplay/rating.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

std::vector<game::MagicProperty> properties(const Array& rows) {
    std::vector<game::MagicProperty> result;
    result.reserve(rows.size());
    for (int i = 0; i < rows.size(); ++i) {
        const Dictionary row = rows[i];
        result.push_back({ktmbridge::utf8(row.get("MagicName","")),int(row.get("MagicLevel",0)),int(row.get("Index",0))});
    }
    return result;
}

game::ItemSpec item_spec(const Dictionary& data) {
    game::ItemSpec item;
    item.record.name = ktmbridge::utf8(data.get("Name",""));
    item.record.equipment = data.get("IsEquip",false);
    item.detail = data.get("DetailType",0);
    item.level = data.get("Level",0);
    item.value = data.get("ItemValue",0);
    item.green = properties(data.get("GreenProp",Array()));
    item.hidden = properties(data.get("HiddenProp",Array()));
    return item;
}

void rates(const Array& rows, const char* key, std::map<int,double>& target) {
    for (int i = 0; i < rows.size(); ++i) {
        const Dictionary row = rows[i];
        target.try_emplace(int(row[key]),double(row["Value"]));
    }
}

class KtmRating : public RefCounted {
    GDCLASS(KtmRating, RefCounted)
    game::Rating rating;
    std::map<int,Dictionary> stars;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure","tables"), &KtmRating::configure);
        ClassDB::bind_method(D_METHOD("label","item","forge","enhance"), &KtmRating::label);
        ClassDB::bind_method(D_METHOD("adjusted","item","forge"), &KtmRating::adjusted);
        ClassDB::bind_method(D_METHOD("calculate","item","forge","parameters"), &KtmRating::calculate);
        ClassDB::bind_static_method("KtmRating",D_METHOD("wealth_text","points"), &KtmRating::wealth_text);
    }
public:
    void configure(const Dictionary& tables) {
        rating = {};
        stars.clear();
        const Array modifiers = tables["modifiers"];
        for (int i = 0; i < modifiers.size(); ++i) {
            const Dictionary row = modifiers[i];
            game::GearRule entry;
            entry.suffix = ktmbridge::utf8(row.get("Suffix",""));
            entry.value = row.get("ItemValue",0);
            rating.modifiers.try_emplace(std::make_pair(ktmbridge::utf8(row["MagicName"]),int(row["Level"])),entry);
        }
        const Dictionary levels = tables["levels"];
        const Array keys = levels.keys();
        for (int i = 0; i < keys.size(); ++i) {
            const Dictionary row = levels[keys[i]];
            rating.signet_levels.try_emplace(String(keys[i]).to_int(),double(row.get("Value",0)));
        }
        const Dictionary values = tables["values"];
        const Dictionary combine = values["Magic_Combine_Def"];
        const Array sources = combine["MagicSourceDef"];
        for (int i = 0; i < sources.size(); ++i) {
            const Dictionary row = sources[i];
            rating.sources.try_emplace(ktmbridge::utf8(row["MagicName"]),int(row["Index"]));
        }
        const Array targets = combine["MagicDescDef"];
        for (int i = 0; i < targets.size(); ++i) {
            const Dictionary row = targets[i];
            const Array amounts = row["ListValue"];
            std::vector<double> list;
            for (int j = 0; j < amounts.size(); ++j) list.push_back(double(amounts[j]));
            rating.destinations.try_emplace(ktmbridge::utf8(row["MagicName"]),std::move(list));
        }
        rates(values["List_Equip_Random_Pos"],"MAGIC_POS",rating.positions);
        rates(values["List_Equip_Type_Rate"],"EquipType",rating.types);
        rates(values["List_Equip_Level"],"Level",rating.levels);
        rates(values["List_Enhance_Value"],"EnhanceTimes",rating.enhancements);
        const Array scores = values["List_StarLevelStruct"];
        for (int i = 0; i < scores.size(); ++i) {
            const Dictionary row = scores[i];
            const int units = row["StarLevel"];
            // Preserve the host's original numeric types and all sprite fields.
            stars.try_emplace(units,row);
            rating.stars.try_emplace(units,game::StarScore{ktmbridge::utf8(row.get("NameColor","")),units});
        }
        const Array thresholds = values["List_Equip_StarLevel"];
        for (int i = 0; i < thresholds.size(); ++i) {
            const Dictionary row = thresholds[i];
            auto& entry = rating.thresholds.emplace_back();
            entry.detail = row["EQUIP_DETAIL_TYPE"];
            entry.units = row["STAR_LEVEL"];
            const Array fields = row.keys();
            for (int j = 0; j < fields.size(); ++j) {
                const String key = fields[j];
                if (key.begins_with("EQUIP_LEVEL_")) entry.minimum[key.substr(12).to_int()] = double(row[key]);
            }
        }
    }
    String label(const Dictionary& item, int forge, bool enhance) const {
        auto result = rating.label(item_spec(item),forge,enhance);
        return String::utf8(result.data(),result.size());
    }
    double adjusted(const Dictionary& item, int forge) const {
        return rating.adjusted(item_spec(item),forge);
    }
    Dictionary calculate(const Dictionary& item, int forge, const Dictionary& params) const {
        game::ItemParams fields;
        for (int key : {0,1})
            if (params.has(key) && params[key].get_type()==Variant::STRING)
                fields[key] = ktmbridge::utf8(params[key]);
        auto score = rating.calculate(item_spec(item),forge,fields);
        if (!score) return {};
        Dictionary result = stars.at(score->units).duplicate();
        result["Value"] = score->value;
        return result;
    }
    static String wealth_text(std::int64_t points) {
        return String::utf8(game::Rating::wealth_text(points).c_str());
    }
};
}
void register_rating() { GDREGISTER_CLASS(KtmRating); }
