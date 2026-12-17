#include "message.hpp"
#include <ktmcore/gameplay/tracker.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;

String text(const std::string& value) {
    return String::utf8(value.data(), value.size());
}

std::string field(const Dictionary& row, const char* key) {
    return ktmbridge::utf8(row.get(key, ""));
}

game::Task definition(int id, const Dictionary& row) {
    game::Task task;
    task.id = id;
    task.category = row.get("TaskClass", 0);
    task.prev = row.get("PrevTask", -1);
    task.next = row.get("NextTask", -1);
    task.kind = row.get("TargetType", 0);
    task.count = row.get("TargetNum", 0);
    task.source = row.get("SourceNPC", 0);
    task.destination = row.get("DestNPC", 0);
    task.target = row.get("TargetNPC", 0);
    task.source_map = row.get("SourceMapCode", 0);
    task.destination_map = row.get("DestMapCode", 0);
    task.target_map = row.get("TargetMapCode", 0);
    task.minimum = row.get("MinLevel", 0);
    task.maximum = row.get("MaxLevel", 0);
    task.title = field(row, "Title");
    task.description = field(row, "DoingTalk");
    task.rewards = field(row, "Taskaward");
    task.props = field(row, "PropsName");
    task.target_position = field(row, "TargetPos");
    task.has_locations = row.has("DestMapCode") && row.has("DestNPC") &&
                         row.has("TargetMapCode") && row.has("TargetNPC");
    task.experience = row.get("Experienceaward", 0);
    task.silver = row.get("Bac", 0);
    task.bound_silver = row.get("BacKhoa", 0);
    task.bound_coins = row.get("DongKhoa", 0);
    return task;
}

game::ActiveTask progress(const Dictionary& row) {
    return {row.get(1, -1), row.get(2, 0), row.get(3, 0), row.get(4, 0), row.get(5, 0)};
}

// Only materialize names, props and positions referenced by visible quests.
// The full item catalog and map resources stay on the Godot side.
struct QuestContext {
    Dictionary items, names, maps, groups, npcs;
    game::Tracker tracker;
    game::MapPoints points;
    int current;

    explicit QuestContext(const Dictionary& context)
        : items(context["items"]), names(context["names"]), maps(context["maps"]),
          groups(context["groups"]), npcs(context["npcs"]), current(context["current"]) {}

    void include(const game::Task* task) {
        if (!task) return;
        for (auto actor : {task->source, task->destination, task->target})
            tracker.names.try_emplace(actor, ktmbridge::utf8(names.get(String::num_int64(actor), "")));
        for (auto id : {task->source_map, task->destination_map, task->target_map}) {
            if (id >= 0) {
                Dictionary map = maps.get(String::num_int64(id), Dictionary());
                tracker.maps.try_emplace(id, field(map, "Name"));
            } else if (!tracker.groups.contains(id)) {
                Dictionary group = groups.get(String::num_int64(id), Dictionary());
                auto& area = tracker.groups[id];
                area.name = field(group, "name");
                Array ids = group.get("maps", Array());
                for (int i = 0; i < ids.size(); ++i) area.maps.push_back(int(ids[i]));
            }
        }
        auto props = text(task->props).split(",", false);
        for (int i = 0; i < props.size(); ++i) {
            auto token = props[i].strip_edges();
            if (!token.is_valid_int()) continue;
            auto id = token.to_int();
            Dictionary item = items.get(String::num_int64(id), Dictionary());
            if (!item.is_empty()) tracker.items[id].name = field(item, "Name");
        }
        if (task->kind == 4 && npcs.has(task->destination)) {
            Vector2 point = npcs[task->destination];
            points.add(game::LandmarkKind::npc, {task->destination, {}, {point.x, point.y}});
        }
    }
};

// Keep the raw protobuf dictionaries next to the native rows. Scene code
// can retain a reference to a quest or access fields unknown to the core.
class KtmTasks : public RefCounted {
    GDCLASS(KtmTasks, RefCounted)
    game::Tasks tasks;
    Array rows;
    Dictionary history, latest;

    Dictionary original(const game::ActiveTask* value) const {
        if (!value) return {};
        return rows[value - tasks.active.data()];
    }
    // The client fills these dictionaries in history order and updates them
    // in place, so their key order follows first appearance. The core keeps
    // unordered sets; existing keys keep their place here.
    void sync_history() {
        for (auto id : tasks.completed) if (!history.has(id)) history[id] = true;
        for (auto [category, id] : tasks.latest) latest[category] = id;
    }
    void restart_history(const std::vector<std::pair<int,int>>& entries) {
        history.clear();
        latest.clear();
        for (auto [category, id] : entries)
            if (!latest.has(category) && tasks.latest.contains(category)) latest[category] = tasks.latest.at(category);
        sync_history();
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("start", "definitions", "active", "history"), &KtmTasks::start);
        ClassDB::bind_method(D_METHOD("active"), &KtmTasks::active);
        ClassDB::bind_method(D_METHOD("completed"), &KtmTasks::completed);
        ClassDB::bind_method(D_METHOD("recent"), &KtmTasks::recent);
        ClassDB::bind_method(D_METHOD("receive", "event"), &KtmTasks::receive);
        ClassDB::bind_method(D_METHOD("next_id", "category"), &KtmTasks::next_id);
        ClassDB::bind_method(D_METHOD("by_db", "db"), &KtmTasks::by_db);
        ClassDB::bind_method(D_METHOD("by_id", "id", "db"), &KtmTasks::by_id);
        ClassDB::bind_method(D_METHOD("ready", "row"), &KtmTasks::ready);
        ClassDB::bind_method(D_METHOD("goal", "id", "level"), &KtmTasks::goal);
        ClassDB::bind_method(D_METHOD("chain", "category"), &KtmTasks::chain);
        ClassDB::bind_method(D_METHOD("task_color", "id"), &KtmTasks::task_color);
        ClassDB::bind_method(D_METHOD("title", "row"), &KtmTasks::title);
        ClassDB::bind_method(D_METHOD("tracked", "level", "context"), &KtmTasks::tracked);
        ClassDB::bind_method(D_METHOD("objective", "id", "done", "context"), &KtmTasks::objective);
        ClassDB::bind_method(D_METHOD("detail", "id", "level", "items", "icons"), &KtmTasks::detail);
    }
public:
    void start(const Dictionary& definitions, const Array& active, const Array& entries) {
        std::vector<game::Task> data;
        std::vector<game::ActiveTask> current;
        std::vector<std::pair<int,int>> previous;
        Array keys = definitions.keys();
        data.reserve(keys.size());
        for (int i = 0; i < keys.size(); ++i) {
            String key = keys[i];
            data.push_back(definition(key.to_int(), definitions[key]));
        }
        rows = active.duplicate(true);
        for (int i = 0; i < rows.size(); ++i) current.push_back(progress(rows[i]));
        for (int i = 0; i < entries.size(); ++i) {
            Dictionary row = entries[i];
            previous.emplace_back(int(row[1]), int(row[2]));
        }
        tasks.start(data, current, previous);
        restart_history(previous);
    }
    Array active() const { return rows; }
    Dictionary completed() const { return history; }
    Dictionary recent() const { return latest; }
    Dictionary by_db(std::int64_t db) const { return original(tasks.by_db(db)); }
    Dictionary by_id(int id, std::int64_t db) const { return original(tasks.by_id(id, db)); }
    bool ready(const Dictionary& row) const { return tasks.ready(progress(row)); }

    String receive(const Dictionary& event) {
        int command = event["command"];
        game::ActiveTask change;
        const game::ActiveTask* affected = nullptr;
        if (command == 139) {
            Array args = event["data"];
            if (args.size() != 5) return {};
            change = {args[0], args[1], args[2], args[3], args[4]};
            affected = tasks.by_db(change.db);
        } else if (command == 125 || command == 156) {
            change = progress(event["data"]);
            if (command == 156) affected = tasks.by_id(change.id);
        } else return {};

        // Capture the index before receive can erase the row. Even a completed
        // quest must publish its final counters to holders of the old row.
        int index = affected ? int(affected - tasks.active.data()) : -1;
        bool update = command == 139 && affected && tasks.definition(affected->id);
        String message = text(tasks.receive(command, change));
        if (update) {
            Dictionary raw = rows[index];
            raw[3] = change.progress;
            raw[4] = change.fourth;
            raw[5] = change.fifth;
        }
        if (rows.size() < int(tasks.active.size())) rows.append(event["data"]);
        else if (rows.size() > int(tasks.active.size())) {
            rows.remove_at(index);
            if (update && change.progress == -2) sync_history();
        }
        return message;
    }

    int next_id(int category) const {
        auto row = tasks.next(category);
        return row ? row->id : -1;
    }
    Color task_color(int id) const { return Color::hex(tasks.task_color(id)); }
    String title(const Dictionary& row) const {
        game::Task task;
        task.category = row.get("TaskClass", 0);
        task.title = field(row, "Title");
        return text(game::Tasks::title(task));
    }
    Dictionary goal(int id, int level) const {
        return destination(tasks.goal(id, level));
    }
    static Dictionary destination(const game::Goal& value) {
        if (value.type == game::Goal::none) return {};
        constexpr const char* types[] = {"", "npc", "monster", "gather", "use", "map"};
        Dictionary result;
        result["map"] = value.region;
        result["type"] = types[value.type];
        result["id"] = value.id;
        if (value.type != game::Goal::map) result["pickup"] = value.pickup;
        if (value.point) result["point"] = Vector2(value.point->x, value.point->y);
        if (value.local_only) result["local_only"] = true;
        return result;
    }
    Array chain(int category) const {
        Array result;
        for (auto& link : tasks.chain(category)) {
            Dictionary row;
            row["id"] = link.id;
            row["name"] = text(link.name);
            row["done"] = link.done;
            result.append(row);
        }
        return result;
    }
    Array tracked(int level, const Dictionary& context) const {
        QuestContext data(context);
        for (auto& row : tasks.active) data.include(tasks.definition(row.id));
        data.include(tasks.next(0));
        Array list;
        for (auto& entry : data.tracker.build(tasks, level, data.current, data.points)) {
            Dictionary row;
            row["id"] = entry.id;
            row["db"] = entry.db;
            row["done"] = entry.done;
            row["title"] = text(entry.title);
            row["progress"] = text(entry.progress);
            row["detail"] = text(entry.hint.text);
            row["goal"] = destination(entry.hint.goal);
            list.append(row);
        }
        return list;
    }
    Dictionary objective(int id, bool done, const Dictionary& context) const {
        auto row = tasks.definition(id);
        if (!row) return {};
        QuestContext data(context);
        data.include(row);
        auto hint = data.tracker.describe(*row, done, data.current, data.points);
        if (hint.text.empty()) return {};
        Dictionary result;
        result["text"] = text(hint.text);
        result["goal"] = destination(hint.goal);
        return result;
    }
    Dictionary detail(int id, int level, const Dictionary& items, const Dictionary& icons) const {
        auto task = tasks.definition(id);
        if (!task) return {};
        // Resolve only the item names and icons mentioned by this quest.
        game::QuestItems catalog;
        auto groups = text(task->rewards).split("#", false);
        for (int i = 0; i < groups.size(); ++i) {
            auto token = groups[i].get_slice(",", 0);
            if (!token.is_valid_int()) continue;
            auto key = token.to_int();
            Dictionary item = items.get(String::num_int64(key), Dictionary());
            if (!item.is_empty())
                catalog[key] = {field(item, "Name"), field(item, "IconBundleDir") + "/" + field(item, "Icon"),
                                int(item.get("Series", 0))};
        }
        auto view = tasks.detail(id, level, catalog);
        if (!view) return {};
        Dictionary result;
        result["id"] = view->id;
        result["title"] = text(view->title);
        result["text"] = text(view->text);
        result["done"] = view->done;
        result["range"] = text(view->range);
        result["eligible"] = view->eligible;
        result["rewards"] = text(view->rewards);
        result["progress"] = text(view->progress);
        result["db"] = view->db;
        Array rewards;
        for (auto& reward : view->items) {
            auto& item = reward.source;
            Dictionary row, source;
            source[1] = item.db;
            source[2] = item.id;
            source[3] = item.slot;
            source[4] = item.forge;
            source[7] = item.site;
            source[9] = item.count;
            source[10] = item.binding;
            source[11] = item.index;
            source[12] = reward.strong;
            source[13] = reward.series;
            row["source"] = source;
            row["name"] = text(reward.name);
            row["quantity"] = item.count;
            row["icon"] = icons.get(text(reward.icon), Array());
            rewards.append(row);
        }
        result["items"] = rewards;
        return result;
    }
};
} // namespace

void register_tasks() { ClassDB::register_class<KtmTasks>(); }
