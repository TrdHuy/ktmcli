#include "message.hpp"
#include <ktmcore/protocol/inventory.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;

Dictionary find_item(const Dictionary& role, int64_t db) {
    if (role.get(27,{}).get_type() != Variant::ARRAY) return {};
    const Array rows = role[27];
    for (int i = 0; i < rows.size(); ++i) {
        if (rows[i].get_type() != Variant::DICTIONARY) continue;
        const Dictionary row = rows[i];
        if (row.get(1,-1) == Variant(db)) return row;
    }
    return {};
}

proto::Item item(const Dictionary& row) {
    return {row[1],row[2],row[3],row.get(4,0),row[7],row[9],row[10],row[11]};
}

class KtmInventory : public RefCounted {
    GDCLASS(KtmInventory, RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("sale","order","id","role"), &KtmInventory::sale);
        ClassDB::bind_method(D_METHOD("modify","data","role","id"), &KtmInventory::modify);
        ClassDB::bind_method(D_METHOD("equipment","packet","leader","peers","live","steering","bag"), &KtmInventory::equipment);
    }
public:
    String sale(const Dictionary& order, int64_t id, const Dictionary& role) const {
        const int64_t db = order.get("sell",-1);
        const auto row = find_item(role,db);
        if (row.is_empty()) return {};
        return String(proto::sale(id, order.get("owner",-1), role.get(1,-1), db,
                                  item(row), Variant(row) == order.get("snapshot",{})).c_str());
    }

    String modify(const Dictionary& data, const Dictionary& role, int64_t id) const {
        if (!role.has(1)) return {};
        const Dictionary ref = data["item"];
        const auto row = find_item(role,ref["db"]);
        if (row.is_empty()) return {};
        proto::ItemCheck expected{ref["db"],ref["id"],ref["count"],ref["binding"],ref["index"],{},{}};
        if (ref.has("using")) expected.worn = proto::Worn{ref["role"],ref["using"],ref["site"]};
        if (ref.has("position")) expected.position = static_cast<int64_t>(ref["position"]);
        const String name = data["action"];
        proto::Action action;
        if (name == "equip") action = proto::Action::equip;
        else if (name == "unequip") action = proto::Action::unequip;
        else if (name == "split") action = proto::Action::split;
        else if (name == "discard") action = proto::Action::discard;
        else return {};
        return String(proto::modify(id,role[1],item(row),expected,action,data.get("confirmed",false),
                                    data.get("amount",0)).c_str());
    }

    void equipment(const Dictionary& packet, int64_t leader, const Dictionary& peers,
                   const Dictionary& live, Array steering, Array bag) const {
        const int64_t id = packet[1];
        std::optional<proto::Art> art;
        if (packet[2].get_type() == Variant::DICTIONARY) {
            const Dictionary goods = packet[2];
            art = proto::Art{goods[3],goods[2],goods[4],goods[13]};
        }
        const auto update = proto::appearance(leader,id,packet[3],art);
        if (!update) return;
        art = update->art;
        if (update->local) {
            Dictionary visual;
            if (art) {
                visual[2] = art->item;
                visual[4] = art->forge;
                visual[13] = art->series;
            }
            Dictionary delta;
            delta["amount"] = 0;
            delta["body_slot"] = update->slot;
            delta["appearance"] = visual;
            bag.append(delta);
            return;
        }
        if (!peers.has(id)) return;
        Dictionary row = peers[id];
        if (!row.has("appearance")) return;
        const Array original = row["appearance"];
        if (original.size() != 5) return;
        Array gear = original.duplicate();
        gear[update->index] = art ? art->item : -1;
        row["appearance"] = gear;
        if (update->weapon) {
            row["forge"] = art ? art->forge : 0;
            row["series"] = art ? art->series : 0;
        }
        if (!live.has(id)) return;
        Dictionary snapshot;
        snapshot["peer"] = row[1];
        snapshot["gear"] = gear;
        snapshot["mounted"] = row[54];
        snapshot["forge"] = row["forge"];
        snapshot["series"] = row["series"];
        steering.append(snapshot);
    }
};
} // namespace

void register_inventory() {
    GDREGISTER_CLASS(KtmInventory);
}
