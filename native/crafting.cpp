#include "message.hpp"
#include <ktmcore/gameplay/crafting.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

String text(const std::string& value) {
    return String::utf8(value.data(), value.size());
}

Dictionary labels(const game::CraftChoices::Labels& rows) {
    Dictionary result;
    for (auto& [id, label] : rows) result[id] = text(label);
    return result;
}

Dictionary card(const game::CraftCard& value) {
    Dictionary output, source;
    auto& item = value.source.item;
    source[1] = item.db;
    source[2] = item.id;
    source[3] = item.slot;
    source[4] = item.forge;
    source[7] = item.site;
    source[9] = item.count;
    source[10] = item.binding;
    source[11] = item.index;
    source[12] = value.source.strong;
    source[13] = value.source.series;
    output["source"] = source;
    output["id"] = item.id;
    output["count"] = item.count;
    output["icon"] = Array();
    output["name"] = text(value.name);
    output["color"] = Color(1,1,1);
    output["element"] = text(value.element);
    output["hue"] = Color::html(text(value.hue));
    output["unbound"] = value.unbound;
    return output;
}

class KtmCrafting : public RefCounted {
    GDCLASS(KtmCrafting, RefCounted)
    game::Crafting craft;
    std::map<int, Dictionary> recipes;

    void include(game::ItemId id, const Dictionary& items) {
        if (craft.items.contains(id)) return;
        Dictionary row = items.get(String::num_int64(id), Dictionary());
        if (row.is_empty()) return;
        auto& part = craft.items[id];
        part.item.name = ktmbridge::utf8(row["Name"]);
        part.item.equipment = row.get("IsEquip",false);
        part.series = row.get("Series",0);
        part.detail = row.get("DetailType",0);
    }

    // Session snapshots can mutate in place. Consume the current category on
    // demand and only scan the inventory for material-dependent operations.
    void skill(const Dictionary& skills, int category) {
        Dictionary row = skills.get(category, Dictionary());
        craft.skills[category] = {row.get(2,-1), row.get(3,-1)};
    }
    void stock(const Array& goods) {
        craft.goods.clear();
        craft.goods.reserve(goods.size());
        for (int i = 0; i < goods.size(); ++i) {
            Dictionary row = goods[i];
            auto& entry = craft.goods.emplace_back();
            entry.item.id = row[2];
            entry.item.count = row[9];
        }
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure","tables","items"), &KtmCrafting::configure);
        ClassDB::bind_method(D_METHOD("reset","tab"), &KtmCrafting::reset);
        ClassDB::bind_method(D_METHOD("choose","group","type","level"), &KtmCrafting::choose);
        ClassDB::bind_method(D_METHOD("rank","skills"), &KtmCrafting::rank);
        ClassDB::bind_method(D_METHOD("preview","id","count","items"), &KtmCrafting::preview);
        ClassDB::bind_method(D_METHOD("choices","skills"), &KtmCrafting::choices);
        ClassDB::bind_method(D_METHOD("select","id","skills","energy"), &KtmCrafting::select);
        ClassDB::bind_method(D_METHOD("components"), &KtmCrafting::components);
        ClassDB::bind_method(D_METHOD("quantity","id","goods"), &KtmCrafting::quantity);
        ClassDB::bind_method(D_METHOD("request","automatic","goods"), &KtmCrafting::request);
        ClassDB::bind_method(D_METHOD("begin"), &KtmCrafting::begin);
        ClassDB::bind_method(D_METHOD("advance","delta"), &KtmCrafting::advance);
        ClassDB::bind_method(D_METHOD("finish"), &KtmCrafting::finish);
        ClassDB::bind_method(D_METHOD("details","goods"), &KtmCrafting::details);
        ClassDB::bind_method(D_METHOD("status","skills","energy","automatic"), &KtmCrafting::status);
        ClassDB::bind_method(D_METHOD("selection"), &KtmCrafting::selection);
    }
public:
    void configure(const Dictionary& data, const Dictionary& items) {
        craft = {};
        recipes.clear();
        Array categories = data.get("TotalSkill", Array());
        for (int i = 0; i < categories.size(); ++i) {
            Dictionary row = categories[i];
            craft.categories.push_back({row["Gene"],row["Belong"],ktmbridge::utf8(row["Name"])});
        }
        Array names = data.get("TotalRecipeDesc", Array());
        for (int i = 0; i < names.size(); ++i) {
            Dictionary row = names[i];
            craft.descriptions.emplace_back(int(row["KindId"]),ktmbridge::utf8(row["Name"]));
        }
        Array thresholds = data.get("TotalExp", Array());
        for (int i = 0; i < thresholds.size(); ++i) {
            Dictionary row = thresholds[i];
            craft.thresholds.try_emplace(int(row["Level"]),int(row["Exp"]));
        }
        Array rows = data.get("TotalRecipe", Array());
        craft.recipes.reserve(rows.size());
        for (int i = 0; i < rows.size(); ++i) {
            Dictionary row = rows[i];
            auto& recipe = craft.recipes.emplace_back();
            recipe.id = row["ID"];
            recipe.category = row["Belong"];
            recipe.kind = row["Kind"];
            recipe.level = row["SkillLevel"];
            recipe.cost = row["Cost"];
            recipe.gain = row["ExpGain"];
            recipe.frames = row["MakeTime"];
            Array products = row["ListProduceOut"];
            for (int j = 0; j < products.size(); ++j) {
                Dictionary part = products[j];
                recipe.products.push_back({part["ItemTemplateID"],part["Rate"]});
                include(recipe.products.back().item,items);
            }
            Array materials = row["ListStuffRequest"];
            for (int j = 0; j < materials.size(); ++j) {
                Dictionary part = materials[j];
                recipe.materials.push_back({part["ItemTemplateID"],part["Number"]});
                include(recipe.materials.back().item,items);
            }
            recipes.try_emplace(recipe.id,row);
        }
    }
    void reset(int tab) { craft.reset(tab); }
    void choose(int group, int type, int level) { craft.choose(group,type,level); }
    int rank(const Dictionary& skills) {
        skill(skills,craft.category);
        return craft.rank();
    }
    Dictionary preview(int id, int count, const Dictionary& items) {
        include(id,items);
        auto result = craft.preview(id,count);
        return result ? card(*result) : Dictionary();
    }
    Dictionary choices(const Dictionary& skills) {
        skill(skills,craft.category);
        auto view = craft.choices();
        Dictionary result;
        result["gene"] = view.gene;
        result["categories"] = labels(view.categories);
        result["kinds"] = labels(view.kinds);
        result["levels"] = labels(view.levels);
        result["recipes"] = labels(view.recipes);
        result["can_choose_kind"] = view.can_choose_kind;
        result["can_choose_level"] = view.can_choose_level;
        Array cards;
        for (const auto& item : view.cards) {
            auto row = card(item);
            row["recipe"] = item.recipe;
            cards.append(row);
        }
        result["cards"] = cards;
        return result;
    }
    void select(int id, const Dictionary& skills, const Array& points) {
        skill(skills,craft.category);
        craft.energy = {points[0],points[1]};
        craft.select(id);
    }
    Dictionary selection() const {
        Dictionary result;
        result["gene"] = craft.gene;
        result["category"] = craft.category;
        result["kind"] = craft.kind;
        result["level"] = craft.level;
        result["displayed_skill"] = craft.displayed_skill;
        result["recipe"] = craft.recipe ? recipes.at(craft.recipe->id) : Dictionary();
        result["pending"] = craft.pending;
        result["ready"] = craft.ready;
        result["selected"] = craft.selected;
        result["sufficient"] = craft.sufficient;
        return result;
    }
    Dictionary components() const {
        auto parts = craft.components();
        Array products, materials;
        for (const auto& value : parts.products) {
            auto row = card(value);
            row["rate"] = value.rate;
            products.append(row);
        }
        for (const auto& value : parts.materials) materials.append(card(value));
        Dictionary result;
        result["products"] = products;
        result["materials"] = materials;
        return result;
    }
    std::int64_t quantity(std::int64_t id, const Array& goods) {
        stock(goods);
        return craft.quantity(id);
    }
    Dictionary request(bool automatic, const Array& goods) {
        craft.automatic = automatic;
        if (!craft.pending && craft.ready) stock(goods);
        auto next = craft.request();
        Dictionary order;
        if (next.id) {
            order["op"] = "craft";
            order["id"] = *next.id;
        } else if (!next.warning.empty()) order["warning"] = text(next.warning);
        Dictionary result;
        result["automatic"] = craft.automatic;
        result["order"] = order;
        return result;
    }
    double begin() {
        craft.begin();
        return craft.duration;
    }
    Array advance(double delta) {
        craft.advance(delta);
        return Array::make(craft.elapsed,craft.duration,craft.percent);
    }
    void finish() { craft.finish(); }
    String details(const Array& goods) {
        stock(goods);
        return text(craft.details());
    }
    Dictionary status(const Dictionary& skills, const Array& points, bool automatic) {
        skill(skills,craft.displayed_skill);
        craft.energy = {points[0],points[1]};
        craft.automatic = automatic;
        auto view = craft.status();
        Dictionary result;
        result["summary"] = text(view.summary);
        result["text"] = text(view.text);
        result["percent"] = view.percent;
        result["experience"] = view.experience;
        result["threshold"] = view.threshold;
        result["cost"] = view.cost;
        result["gain"] = view.gain;
        result["selected"] = view.selected;
        result["sufficient"] = view.sufficient;
        result["pending"] = view.pending;
        result["ready"] = view.ready;
        result["automatic"] = view.automatic;
        return result;
    }
};
} // namespace

void register_crafting() { ClassDB::register_class<KtmCrafting>(); }
