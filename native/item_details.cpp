#include "message.hpp"
#include "rating.hpp"
#include "spellbook.hpp"
#include <ktmcore/gameplay/item_details.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

// Item tooltips from ktmcore gameplay/item_details ItemDetails. The host keeps
// its tables; each call converts only the items the tooltip can name.
namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using ktmbridge::utf8;
using std::int64_t;

String text(const std::string& value) { return String::utf8(value.data(),int(value.size())); }
int number(const Variant& value) { return int(int64_t(double(value))); }
int field(const Dictionary& row,const char* key,int fallback = 0) {
    const Variant value = row.get(key,Variant());
    return value.get_type() == Variant::NIL ? fallback : number(value);
}
std::array<int,3> triple(const Dictionary& row,const char* prefix,const char* suffix) {
    std::array<int,3> values{};
    for (int k = 0; k < 3; ++k) values[std::size_t(k)] = field(row,(String(prefix)+String::num_int64(k+1)+suffix).utf8().get_data());
    return values;
}

// One row of a stack: {1 db, 2 id, 3 slot, 4 forge, 6 expires, 8 bag, 10 binding,
// 12 durability, 13 series, 14 params}.
game::BagItem bag_item(const Dictionary& row,int64_t slot) {
    game::BagItem value;
    value.item.db = row.get(1,-1);
    value.item.id = row.get(2,-1);
    value.item.slot = row.get(3,slot);
    value.item.forge = row.get(4,0);
    value.item.binding = row.get(10,0);
    value.strong = row.get(12,0);
    value.series = row.get(13,0);
    const Variant expires = row.get(6,Variant());
    if (expires.get_type() != Variant::NIL && expires.booleanize()) value.expires = utf8(String(expires));
    const Variant bag = row.get(8,Variant());
    if (bag.get_type() != Variant::NIL) value.bag_name = utf8(String(bag));
    const Variant params = row.get(14,Variant());
    if (params.get_type() == Variant::DICTIONARY) {
        value.has_params = true;
        const Dictionary source = params;
        const Array keys = source.keys();
        for (int i = 0; i < keys.size(); ++i)
            if (source[keys[i]].get_type() != Variant::NIL) value.params[int(int64_t(keys[i]))] = utf8(String(source[keys[i]]));
    }
    return value;
}

std::vector<game::DetailProperty> properties(const Array& rows,const char* name,const char* index,const char* prefix,
                                             const char* suffix) {
    std::vector<game::DetailProperty> result;
    for (int i = 0; i < rows.size(); ++i) {
        const Dictionary row = rows[i];
        result.push_back({utf8(String(row.get(name,""))),index ? field(row,index) : 0,triple(row,prefix,suffix)});
    }
    return result;
}

// An item table row as the tooltip reads it.
game::DetailItem detail_item(const Dictionary& row) {
    game::DetailItem item;
    item.spec = ktm_item_spec(row);
    item.spec.record.icon = utf8(String(row.get("IconBundleDir",""))+"/"+String(row.get("Icon","")));
    item.price = int64_t(double(row.get("Price",0)));
    item.make_cost = int64_t(double(row.get("MakeCost",0)));
    item.intro = utf8(String(row.get("Intro","")));
    const Array requirements = row.get("ListReqProp",Array());
    for (int i = 0; i < requirements.size(); ++i) {
        const Dictionary entry = requirements[i];
        item.requirements.emplace_back(field(entry,"ReqPropType"),field(entry,"ReqPropValue"));
    }
    item.basic = properties(row.get("ListBasicProp",Array()),"BasicPropType","Index","BasicPropPA","Min");
    item.enhancement = properties(row.get("ListEnhance",Array()),"EnhMAName","EnhTimes","EnhMAPA","Min");
    item.rider = properties(row.get("RiderProp",Array()),"RidePropType",nullptr,"RidePropPA","Min");
    const Variant book = row.get("BookProperty",Variant());
    if (book.get_type() == Variant::DICTIONARY && !Dictionary(book).is_empty()) {
        const Dictionary stats = book;
        game::BookProperties value;
        constexpr std::array keys{"Str","Dex","Vit","Eng"};
        for (std::size_t i = 0; i < 4; ++i) {
            value.low[i] = int(double(stats.get(String(keys[i])+"InitMin",0)));
            value.high[i] = int(double(stats.get(String(keys[i])+"InitMax",0)));
            value.skills[i] = field(stats,("SkillID"+std::to_string(i+1)).c_str(),-1);
        }
        value.power = field(row,"FightPower");
        item.book = value;
    }
    item.nearby = field(row,"NearbyZhenSkill",-1);
    item.formation = field(row,"ZhenSkillID",-1);
    item.suite = field(row,"SuiteID");
    return item;
}

// symbols.json: ids {id: {SymbolName, Description}}, names {name: {Description}},
// rules {id: [symbol id, [ops]]} and states {id: text}. Names format by their own
// table, so each takes an id below every catalog id.
game::SymbolText symbol_text(const Dictionary& symbols) {
    game::SymbolText result;
    const Dictionary ids = symbols.get("ids",Dictionary());
    Array keys = ids.keys();
    for (int i = 0; i < keys.size(); ++i) {
        const int id = String(keys[i]).to_int();
        const Dictionary row = ids[keys[i]];
        result.names[id] = utf8(String(row.get("SymbolName","")));
        result.descriptions[id] = utf8(String(row.get("Description","")));
    }
    const Dictionary names = symbols.get("names",Dictionary());
    keys = names.keys();
    for (int i = 0; i < keys.size(); ++i) {
        const int id = -1-i;
        result.ids[utf8(String(keys[i]))] = id;
        result.descriptions[id] = utf8(String(Dictionary(names[keys[i]]).get("Description","")));
    }
    const Dictionary rules = symbols.get("rules",Dictionary());
    keys = rules.keys();
    for (int i = 0; i < keys.size(); ++i) {
        const Array rule = rules[keys[i]];
        if (rule.size() < 2) continue;
        game::TextRule value;
        value.symbol = String(rule[0]).to_int();
        const Array ops = rule[1];
        for (int j = 0; j < ops.size(); ++j) value.arguments.push_back(utf8(String(ops[j])));
        result.rules[String(keys[i]).to_int()] = value;
    }
    const Dictionary states = symbols.get("states",Dictionary());
    keys = states.keys();
    for (int i = 0; i < keys.size(); ++i) result.states[String(keys[i]).to_int()] = utf8(String(states[keys[i]]));
    return result;
}

std::map<int,game::Faction> factions(const Dictionary& source) {
    std::map<int,game::Faction> result;
    const Array keys = source.keys();
    for (int i = 0; i < keys.size(); ++i) {
        const Dictionary row = source[keys[i]];
        auto& faction = result[String(keys[i]).to_int()];
        faction.name = utf8(String(row.get("Name","")));
        faction.element = field(row,"Elemental");
        const Dictionary subs = row.get("Subs",Dictionary());
        const Array ids = subs.keys();
        for (int j = 0; j < ids.size(); ++j) {
            const Dictionary sub = subs[ids[j]];
            faction.branches.push_back({int(String(ids[j]).to_int()),utf8(String(sub.get("Name",""))),{}});
        }
    }
    return result;
}

game::DetailContext detail_context(const Dictionary& c,const Dictionary& worn,int64_t now,const Dictionary& expiries) {
    game::DetailContext result;
    result.factions = factions(c.get("factions",Dictionary()));
    const Array reputation = c.get("reputation",Array());
    for (int i = 0; i < reputation.size(); ++i) {
        const Dictionary group = reputation[i];
        const Array classes = group.get("Class",Array());
        for (int j = 0; j < classes.size(); ++j) {
            const Dictionary category = classes[j];
            const int id = field(group,"Id")*100+field(category,"Id");
            if (result.reputation.contains(id)) continue;
            auto& standing = result.reputation[id];
            standing.name = utf8(String(category.get("Name","")));
            const Array tiers = category.get("Level",Array());
            for (int k = 0; k < tiers.size(); ++k) {
                const Dictionary tier = tiers[k];
                standing.ranks.try_emplace(field(tier,"Id"),utf8(String(tier.get("Name",""))));
            }
        }
    }
    const Variant entries = c.get("standing",Variant());
    if (entries.get_type() == Variant::ARRAY) {
        const Array rows = entries;
        for (int i = 0; i < rows.size(); ++i) {
            const Variant row = rows[i];
            if (row.get_type() == Variant::ARRAY) result.standing.try_emplace(number(Array(row)[1]),number(Array(row)[2]));
            else if (row.get_type() == Variant::DICTIONARY) result.standing.try_emplace(number(Dictionary(row)[1]),number(Dictionary(row)[2]));
        }
    }
    const Array mantles = c.get("mantles",Array());
    for (int i = 0; i < mantles.size(); ++i) result.mantles.push_back(double(Dictionary(mantles[i]).get("RoleValue",0)));
    const Dictionary generated = c.get("generated",Dictionary());
    const Array dbs = generated.keys();
    for (int i = 0; i < dbs.size(); ++i) {
        if (generated[dbs[i]].get_type() != Variant::DICTIONARY) continue;
        const Dictionary groups = generated[dbs[i]];
        auto& rolls = result.generated[int64_t(dbs[i])];
        for (int group : {1,3,5,7}) {
            auto& value = rolls[group];
            const Variant count = groups.get(group,0);
            value.count = count.get_type() == Variant::BOOL ? int(bool(count)) : number(count);
            const Variant offsets = groups.get(group+1,Variant());
            if (offsets.get_type() == Variant::ARRAY) {
                const Array list = offsets;
                for (int k = 0; k < list.size(); ++k) value.offsets.push_back(number(list[k]));
            }
        }
    }
    result.level = field(c,"level");
    result.faction = field(c,"faction",-1);
    result.route = field(c,"route",-1);
    result.sex = field(c,"sex",-1);
    result.wealth = int64_t(double(c.get("wealth",0)));
    result.now = now;
    // Each expiry text the host read, with its time in milliseconds.
    result.milliseconds = [expiries](std::string_view value) {
        return int64_t(expiries.get(String::utf8(value.data(),int(value.size())),0));
    };
    const Array learned = c.get("learned",Array());
    for (int i = 0; i < learned.size(); ++i) {
        const Dictionary row = learned[i];
        result.learned.push_back({number(row.get(2,0)),number(row.get(3,0)),number(row.get(6,0))});
    }
    if (c.has("owned")) {
        game::Stock owned;
        const Array rows = c["owned"];
        for (int i = 0; i < rows.size(); ++i) owned.push_back(bag_item(rows[i],0));
        result.owned = std::move(owned);
    } else {
        const Array slots = worn.keys();
        for (int i = 0; i < slots.size(); ++i) result.worn[int(int64_t(slots[i]))] = bag_item(worn[slots[i]],0);
    }
    return result;
}

Array lines(const std::vector<game::DetailLine>& rows) {
    Array result;
    for (auto& row : rows) {
        Array line = Array::make(text(row.text),text(row.tint));
        if (!row.rich.empty()) line.append(text(row.rich));
        result.append(line);
    }
    return result;
}

// Names of DetailKind in the order of the enum, as the item card contract lists them.
constexpr std::array kinds{"wealth","require","suited","basic","attributes","compare","hidden","set","enhance","mount","book",
                           "skill","formation","signet","refine","expiry","intro"};
static_assert(kinds.size() == std::size_t(game::DetailKind::intro)+1);

Array sections(const std::vector<game::DetailSection>& list) {
    Array result;
    for (auto& section : list) {
        Array rows;
        for (auto& row : section.rows) {
            Dictionary line;
            line["text"] = text(row.text);
            line["value"] = text(row.value);
            line["tint"] = text(row.tint);
            line["change"] = row.change;
            rows.append(line);
        }
        Dictionary entry;
        entry["kind"] = kinds[std::size_t(section.kind)];
        entry["title"] = text(section.title);
        entry["value"] = text(section.value);
        entry["rows"] = rows;
        result.append(entry);
    }
    return result;
}

Dictionary card(const game::ItemCard& value) {
    Dictionary result;
    Array tags;
    for (auto& tag : value.tags) {
        Dictionary entry;
        entry["text"] = text(tag.text);
        entry["is_type"] = tag.type;
        tags.append(entry);
    }
    result["title"] = text(value.title);
    result["forge"] = value.forge;
    result["coin"] = value.coin;
    result["tags"] = tags;
    result["sections"] = sections(value.sections);
    result["name"] = text(value.name);
    result["quality"] = text(value.quality);
    result["units"] = value.units;
    result["icon"] = text(value.icon);
    result["price"] = text(value.price);
    result["author"] = text(value.author);
    result["unmet"] = value.unmet;
    result["lines"] = lines(value.lines);
    return result;
}

void add(game::ItemDetails& details,const Dictionary& items,const Variant& id) {
    if (id.get_type() == Variant::NIL) return;
    const int64_t key = int64_t(double(id));
    const String name = String::num_int64(key);
    if (details.items.contains(key) || !items.has(name) || items[name].get_type() != Variant::DICTIONARY) return;
    details.items.emplace(key,detail_item(items[name]));
}

class KtmItemDetails : public RefCounted {
    GDCLASS(KtmItemDetails,RefCounted)
    std::map<int,game::DetailSet> sets;
    std::map<int,int> experience;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure","sets","levels"),&KtmItemDetails::configure);
        ClassDB::bind_method(D_METHOD("details","row","worn","items","symbols","context","shop","rating","spells","now",
                                      "expiries"),&KtmItemDetails::details);
    }
public:
    // sets: [{SuiteID, Name, Head..Pendant, ListActive}], levels: {rank: {UpgardeExp}}
    void configure(const Array& rows,const Dictionary& levels) {
        sets.clear();
        experience.clear();
        constexpr std::array slots{"Head","Body","Belt","Weapon","Foot","Cuff","Amulet","Ring","Necklace","Pendant"};
        for (int i = 0; i < rows.size(); ++i) {
            const Dictionary row = rows[i];
            const int id = field(row,"SuiteID");
            if (sets.contains(id)) continue;
            auto& set = sets[id];
            set.name = utf8(String(row.get("Name","")));
            for (std::size_t k = 0; k < slots.size(); ++k) set.pieces[k] = utf8(String(row.get(slots[k],"")));
            const Array effects = row.get("ListActive",Array());
            for (int k = 0; k < effects.size(); ++k) {
                const Dictionary effect = effects[k];
                set.effects.push_back({utf8(String(effect.get("SuiteName",""))),0,
                                       {field(effect,"SuiteMAPA1"),field(effect,"SuiteMAPA2"),field(effect,"SuiteMAPA3")}});
            }
        }
        const Array ranks = levels.keys();
        for (int i = 0; i < ranks.size(); ++i)
            if (levels[ranks[i]].get_type() == Variant::DICTIONARY)
                experience[String(ranks[i]).to_int()] = field(levels[ranks[i]],"UpgardeExp");
    }
    // {} for an unknown item, else {main: card, other: card or {}}.
    Dictionary details(const Dictionary& row,const Dictionary& worn,const Dictionary& items,const Dictionary& symbols,
                       const Dictionary& context,const Dictionary& shop,const Variant& rating_object,
                       const Variant& spell_object,int64_t now,const Dictionary& expiries) {
        Dictionary result;
        const auto* rating = rating_from(rating_object);
        if (!rating) return result;
        const auto text_table = symbol_text(symbols);
        game::ItemDetails details(*rating,text_table);
        details.sets = sets;
        details.signet_experience = experience;
        const auto* spells = spells_from(spell_object);
        std::optional<game::SkillText> skill_text;
        if (spells) {
            skill_text.emplace(*spells,text_table);
            if (const auto* triggers = triggers_from(spell_object)) skill_text->triggers = *triggers;
            details.spells = spells;
            details.skill_text = &*skill_text;
        }
        add(details,items,row.get(2,Variant()));
        const Variant owned = context.get("owned",Variant());
        if (owned.get_type() == Variant::ARRAY) {
            const Array rows = owned;
            for (int i = 0; i < rows.size(); ++i) add(details,items,Dictionary(rows[i]).get(2,Variant()));
        } else {
            const Array slots = worn.keys();
            for (int i = 0; i < slots.size(); ++i) add(details,items,Dictionary(worn[slots[i]]).get(2,Variant()));
        }
        std::optional<game::DetailOffer> offer;
        if (!shop.is_empty()) {
            const Dictionary listing = shop.get("listing",Dictionary());
            game::DetailOffer value;
            value.currency = field(shop,"currency");
            value.guild = int64_t(double(listing.get(10,0)));
            value.payment = int64_t(double(listing.get(11,0)));
            value.price = int64_t(double(listing.get(12,0)));
            value.reputation = number(listing.get(5,0));
            value.rank = number(listing.get(6,0));
            value.honor = number(listing.get(8,0));
            add(details,items,value.payment);
            offer = value;
        }
        auto selected = bag_item(row,-1);
        const auto c = detail_context(context,worn,now,expiries);
        auto pair = details.details(selected,c,offer ? &*offer : nullptr);
        if (!pair) return result;
        result["main"] = card(pair->main);
        result["other"] = pair->other ? card(*pair->other) : Dictionary();
        return result;
    }
};
} // namespace

void register_item_details() { ClassDB::register_class<KtmItemDetails>(); }
