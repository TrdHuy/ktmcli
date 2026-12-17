#include "message.hpp"
#include <ktmcore/gameplay/bag.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <vector>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using ktmbridge::utf8;
using std::int64_t;

String text(const std::string& value) { return String::utf8(value.data(), value.size()); }

// A goods row as the bag grid reads it. Rows that are not dictionaries are
// skipped, like the script's `not row` test.
std::vector<game::BagItem> goods(const Variant& value) {
    std::vector<game::BagItem> rows;
    if (value.get_type() != Variant::ARRAY) return rows;
    const Array source = value;
    for (int i = 0; i < source.size(); ++i) {
        if (source[i].get_type() != Variant::DICTIONARY) continue;
        const Dictionary row = source[i];
        if (row.is_empty()) continue;
        game::BagItem entry;
        entry.item = {row.get(1,0), row.get(2,0), row.get(3,-1), row.get(4,0), row.get(7,0),
                      row.get(9,0), row.get(10,0), row.get(11,-1)};
        entry.indexed = row.has(11);
        entry.strong = row.get(12,-1);
        rows.push_back(std::move(entry));
    }
    return rows;
}

Dictionary cell(const game::SubmissionCell& value) {
    Dictionary result;
    result["db"] = value.source.item.db;
    result["name"] = text(value.name);
    result["icon"] = text(value.icon);
    result["equip"] = value.gear;
    result["strong"] = value.strong;
    result["unbound"] = value.unbound;
    return result;
}

Dictionary cells(const std::map<int64_t,game::SubmissionCell>& values) {
    Dictionary result;
    for (auto& [index,value] : values) result[index] = cell(value);
    return result;
}

class KtmSubmission : public RefCounted {
    GDCLASS(KtmSubmission, RefCounted)
    game::Submission submission;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("open","form","goods","items"),&KtmSubmission::open);
        ClassDB::bind_method(D_METHOD("sync","goods"),&KtmSubmission::sync);
        ClassDB::bind_method(D_METHOD("put","db"),&KtmSubmission::put);
        ClassDB::bind_method(D_METHOD("remove","key"),&KtmSubmission::remove);
        ClassDB::bind_method(D_METHOD("submit"),&KtmSubmission::submit);
        ClassDB::bind_method(D_METHOD("view","icons","capacity"),&KtmSubmission::view);
    }

public:
    // form: {command, required, tag, title, message, detail}; items: the item
    // table keyed by template id as text.
    void open(const Dictionary& form, const Variant& rows, const Dictionary& items) {
        game::SubmissionForm data;
        data.command = int(int64_t(form.get("command",0)));
        data.required = bool(form.get("required",false));
        data.tag = utf8(String(form.get("tag","")));
        data.title = utf8(String(form.get("title","")));
        data.message = utf8(String(form.get("message","")));
        data.detail = utf8(String(form.get("detail","")));
        game::BagCatalog catalog;
        const Array keys = items.keys();
        for (int i = 0; i < keys.size(); ++i) {
            if (items[keys[i]].get_type() != Variant::DICTIONARY) continue;
            const Dictionary record = items[keys[i]];
            catalog[String(keys[i]).to_int()] = {
                utf8(String(record.get("Name",""))),
                utf8(String(record.get("IconBundleDir","")))+"/"+utf8(String(record.get("Icon",""))),
                bool(record.get("IsEquip",false))};
        }
        auto list = goods(rows);
        submission.open(std::move(data),list,catalog);
    }
    void sync(const Variant& rows) {
        auto list = goods(rows);
        submission.sync(list);
    }
    String put(int64_t db) { return text(submission.put(db)); }
    void remove(int64_t key) { submission.remove(int(key)); }
    // {warning} or {command, gear: db or -1, rows: [db], tag}.
    Dictionary submit() const {
        auto value = submission.submit();
        Dictionary result;
        if (!value.warning.empty()) {
            result["warning"] = text(value.warning);
            return result;
        }
        Array rows;
        for (auto& row : value.rows) rows.append(row.item.db);
        result["command"] = value.command;
        result["gear"] = value.gear ? value.gear->item.db : int64_t(-1);
        result["rows"] = rows;
        result["tag"] = text(value.tag);
        return result;
    }
    // Cells carry the source db and the icon key, or "" when none is loaded.
    Dictionary view(const Array& icons, int64_t capacity) const {
        std::unordered_set<std::string> keys;
        for (int i = 0; i < icons.size(); ++i) keys.insert(utf8(String(icons[i])));
        auto value = submission.view(keys,int(capacity));
        Dictionary result;
        result["bag"] = cells(value.bag);
        result["placed"] = cells(value.placed);
        result["capacity"] = value.capacity;
        result["include_gear"] = value.include_gear;
        return result;
    }
};
} // namespace

void register_submission() { ClassDB::register_class<KtmSubmission>(); }
