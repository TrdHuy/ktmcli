#include "message.hpp"

#include <ktmcore/gameplay/skill_tree.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

String text(const std::string& value) {
    return String::utf8(value.data(), value.size());
}

Dictionary labels(const game::TreeRow& row) {
    Dictionary result;
    result["id"] = row.id;
    result["name"] = text(row.name);
    result["short"] = text(row.summary);
    result["icon"] = text(row.icon);
    result["level"] = row.level;
    result["bonus"] = row.bonus;
    result["maximum"] = row.maximum;
    return result;
}

class KtmSkillTree : public RefCounted {
    GDCLASS(KtmSkillTree, RefCounted)
    game::SkillTree tree;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("load_groups","faction","route","level","points","learned","skills","basic"),
                             &KtmSkillTree::load_groups);
        ClassDB::bind_method(D_METHOD("choose","index"), &KtmSkillTree::choose);
        ClassDB::bind_method(D_METHOD("adjust","index","delta"), &KtmSkillTree::adjust);
        ClassDB::bind_method(D_METHOD("order"), &KtmSkillTree::order);
        ClassDB::bind_method(D_METHOD("view"), &KtmSkillTree::view);
    }

public:
    Array load_groups(const Dictionary& faction, int route, int level, int points,
                      const Array& learned, const Dictionary& skills, int basic) {
        game::Faction school;
        const Dictionary branches = faction.get("Subs", Dictionary());
        const Array subs = branches.values();
        for (int i = 0; i < subs.size(); ++i) {
            if (subs[i].get_type() != Variant::DICTIONARY) return {};
            const Dictionary row = subs[i];
            if (!row.has("ID") || !row.has("Name") || !row.has("SkillIDs")) return {};
            auto& branch = school.branches.emplace_back();
            branch.id = int(row["ID"]);
            branch.name = ktmbridge::utf8(row["Name"]);
            const Array ids = row["SkillIDs"];
            for (int j = 0; j < ids.size(); ++j) branch.skills.push_back(int(ids[j]));
        }

        // Only copy definitions referenced by this character. Textures and the
        // complete spell catalog remain with the host's tooltip renderer.
        game::Spells book;
        std::vector<game::Learned> entries;
        for (int i = 0; !faction.is_empty() && i < learned.size(); ++i) {
            if (learned[i].get_type() != Variant::DICTIONARY) return {};
            const Dictionary row = learned[i];
            if (!row.has(2)) return {};
            const int id = row[2];
            const Dictionary data = skills.get(String::num_int64(id), Dictionary());
            if (data.is_empty()) continue;
            if (!row.has(3) || !row.has(6) || !row.has(7) || !data.has("RequireLevel") ||
                !data.has("MaxSkillLevel") || !data.has("Name")) return {};
            auto& skill = book.skills[id];
            skill.id = id;
            skill.name = ktmbridge::utf8(data["Name"]);
            skill.short_desc = ktmbridge::utf8(data.get("ShortDesc", ""));
            skill.icon = ktmbridge::utf8(data.get("Icon", ""));
            skill.requirement = int(data["RequireLevel"]);
            skill.maximum = int(data["MaxSkillLevel"]);
            entries.push_back({id,int(row[3]),int(row[6]),0,0,bool(row[7])});
        }

        tree.load_rows(faction.is_empty() ? nullptr : &school,route,level,points,entries,book,basic,0);
        Array result;
        for (std::size_t i = 0; i < tree.groups.size(); ++i) {
            const auto& group = tree.groups[i];
            Dictionary tab;
            tab["id"] = group.id;
            tab["name"] = text(group.name);
            if (i) {
                Array ids;
                for (auto id : school.branches[i-1].skills) ids.push_back(id);
                tab["ids"] = ids;
            }
            Array rows;
            for (const auto& row : group.rows) {
                auto entry = labels(row);
                entry["requirement"] = row.requirement;
                entry["allowed"] = row.allowed;
                rows.push_back(entry);
            }
            tab["rows"] = rows;
            result.push_back(tab);
        }
        return result;
    }

    void choose(int index) {
        if (index >= 0) tree.choose(std::size_t(index));
    }
    int adjust(int index, int delta) {
        if (index >= 0) tree.adjust(std::size_t(index),delta);
        return tree.remaining;
    }
    Dictionary order() const {
        Dictionary result;
        if (const auto allocation = tree.order()) {
            Dictionary changes;
            for (auto [id,points] : allocation->changes) changes[id] = points;
            result["route"] = allocation->route;
            result["changes"] = changes;
        }
        return result;
    }
    Dictionary view() const {
        Array names, rows;
        for (const auto& group : tree.groups) names.push_back(text(group.name));
        for (const auto& button : tree.view()) {
            auto entry = labels(button.row);
            entry["level"] = button.total;
            entry["display"] = text(button.display);
            entry["learned"] = button.learned;
            entry["less"] = button.less;
            entry["buttons"] = button.buttons;
            entry["more"] = button.more;
            rows.push_back(entry);
        }
        Dictionary result;
        result["names"] = names;
        result["rows"] = rows;
        result["selected"] = int(tree.selected);
        result["remaining"] = tree.remaining;
        result["changed"] = tree.order().has_value();
        return result;
    }
};
}
void register_skill_tree() { GDREGISTER_CLASS(KtmSkillTree); }
