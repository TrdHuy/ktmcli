#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <ktmcore/state/scene_objects.hpp>

// Scene object order: slot reuse after removal, the per-frame turn budget
// and family filters. The host keeps the rows; records here carry only ids.
namespace {
using namespace godot;
namespace state = ktmcore::state;
using Group = state::Group;

state::Record marker(int64_t id) {
    auto row=std::make_shared<state::Entity>();
    row->set(1,id);
    return row;
}
Array ids(const std::vector<state::Record>& rows) {
    Array result;
    for (auto& row:rows) result.append(row->number(1));
    return result;
}
state::Keys keys(const Array& list) {
    state::Keys result;
    result.reserve(list.size());
    for (int i=0; i<list.size(); ++i) result.push_back(list[i]);
    return result;
}

// One slot table with its turn cursor. Turn budgets are one for the leader
// and five for the other groups, so the table is kept for both budgets.
class KtmSlots : public RefCounted {
    GDCLASS(KtmSlots,RefCounted)
    state::SceneObjects objects;
    static constexpr Group tables[]={Group::leader,Group::player};
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("add","id"),&KtmSlots::add);
        ClassDB::bind_method(D_METHOD("remove","id"),&KtmSlots::remove);
        ClassDB::bind_method(D_METHOD("clear"),&KtmSlots::clear);
        ClassDB::bind_method(D_METHOD("ordered","rows","sync"),&KtmSlots::ordered);
        ClassDB::bind_method(D_METHOD("frame","limit"),&KtmSlots::frame);
    }
public:
    void add(int64_t id) { for (auto group:tables) objects.add(group,id,marker(id)); }
    void remove(int64_t id) { for (auto group:tables) objects.remove(group,id); }
    // Slots keep their turn snapshot across scene changes, like the host.
    void clear() { objects.clear(); }
    // rows: the owner's ids in table order. sync: the owner changed the
    // table directly since the last call. Returns ids in slot order.
    Array ordered(const Array& rows,bool sync) {
        if (sync) {
            state::Records records;
            for (int i=0; i<rows.size(); ++i) records.emplace(int64_t(rows[i]),marker(rows[i]));
            const auto order=keys(rows);
            for (auto group:tables) objects.sync(group,records,order);
        }
        return ids(objects.entries(Group::player));
    }
    // The ids whose turn falls in this frame.
    Array frame(int64_t limit) { return ids(objects.frame(limit<=1 ? Group::leader : Group::player)); }
};

class KtmSceneObjects : public RefCounted {
    GDCLASS(KtmSceneObjects,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("matches","kind","family","order","empty"),&KtmSceneObjects::matches);
    }
public:
    // order: present ids in scene order. empty: ids whose row is null.
    // Returns the ids a family query yields, in the same order.
    Array matches(int64_t kind,int64_t family,const Array& order,const Array& empty) const {
        if (kind<0 || kind>9 || family<0 || family>4) return {};
        state::Records records;
        for (int i=0; i<order.size(); ++i) records.emplace(int64_t(order[i]),marker(order[i]));
        for (int i=0; i<empty.size(); ++i) records[int64_t(empty[i])]=nullptr;
        state::SceneObjects objects;
        objects.bind(Group(kind),records,keys(order));
        return ids(objects.find_objects(state::Family(family)));
    }
};
} // namespace

void register_scene_objects() {
    ClassDB::register_class<KtmSlots>();
    ClassDB::register_class<KtmSceneObjects>();
}
