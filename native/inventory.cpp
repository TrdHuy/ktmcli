#include "message.hpp"
#include <ktmcore/protocol/forge.hpp>
#include <ktmcore/protocol/inventory.hpp>
#include <ktmcore/protocol/storage.hpp>
#include <algorithm>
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

std::optional<proto::ForgeOp> operation(int command) {
    switch (command) {
    case 50047: return proto::ForgeOp::enhance;
    case 50048: return proto::ForgeOp::compose;
    case 50049: return proto::ForgeOp::split;
    case 50075: return proto::ForgeOp::signet;
    case 50137: return proto::ForgeOp::refine;
    case 50138: return proto::ForgeOp::clear;
    default: return {};
    }
}

class KtmInventory : public RefCounted {
    GDCLASS(KtmInventory, RefCounted)
    proto::CraftFeedback job;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("add_item","role","data"), &KtmInventory::add_item);
        ClassDB::bind_method(D_METHOD("change_item","role","packet"), &KtmInventory::change_item);
        ClassDB::bind_method(D_METHOD("remove_item","role","store","text"), &KtmInventory::remove_item);
        ClassDB::bind_method(D_METHOD("sale","order","id","role"), &KtmInventory::sale);
        ClassDB::bind_method(D_METHOD("modify","data","role","id"), &KtmInventory::modify);
        ClassDB::bind_method(D_METHOD("equipment","packet","leader","peers","live","steering","bag"), &KtmInventory::equipment);
        ClassDB::bind_method(D_METHOD("forge_fields","command","order"), &KtmInventory::forge_fields);
        ClassDB::bind_method(D_METHOD("forge_result","command","text"), &KtmInventory::forge_result);
        ClassDB::bind_method(D_METHOD("forge_notice","role","text"), &KtmInventory::forge_notice);
        ClassDB::bind_method(D_METHOD("sent","recipe","profession"), &KtmInventory::sent);
        ClassDB::bind_method(D_METHOD("clear"), &KtmInventory::clear);
        ClassDB::bind_method(D_METHOD("recipe"), &KtmInventory::recipe);
        ClassDB::bind_method(D_METHOD("finish","text","role"), &KtmInventory::finish);
        ClassDB::bind_method(D_METHOD("properties","role","update"), &KtmInventory::properties);
        ClassDB::bind_method(D_METHOD("submission","order"), &KtmInventory::submission);
        ClassDB::bind_method(D_METHOD("open_submission","code","row"), &KtmInventory::open_submission);
        ClassDB::bind_method(D_METHOD("window","row","close"), &KtmInventory::window);
    }
public:
    Dictionary add_item(Dictionary role, const Dictionary& data) const {
        if (!role.has(1) || !data.has(2)) return {};
        const bool duplicate = !find_item(role,data[2]).is_empty();
        auto value = ktmbridge::from_variant(data);
        if (!value) return {};
        auto result = proto::storage_add(std::get<ktmbridge::wire::Object>(value->data),role[1],0,duplicate);
        if (!result) return {};
        if (role.get(27,{}).get_type() == Variant::NIL) role[27] = Array{};
        if (role[27].get_type() != Variant::ARRAY) return {};
        Array rows = role[27];
        Dictionary row = ktmbridge::to_variant(ktmbridge::wire::Value{std::move(result->row)});
        rows.append(row);
        Dictionary event;
        event["row"] = row;
        event["item"] = row[2];
        event["amount"] = result->amount;
        return event;
    }

    Dictionary change_item(Dictionary role, const PackedByteArray& packet) const {
        auto parsed = ktmbridge::wire::decode_direct(ktmbridge::view(packet),8);
        if (!parsed) return {};
        std::array<std::int32_t,8> fields;
        std::copy_n(parsed->begin(),fields.size(),fields.begin());
        if (auto refusal = proto::storage_refusal(fields[0]); refusal != proto::StorageRefusal::none) {
            Dictionary event;
            event["refusal"] = static_cast<int>(refusal);
            return event;
        }
        Dictionary row = find_item(role,fields[2]);
        if (row.is_empty()) return {};
        const proto::Item current{row[1],row[2],row[3],row.get(4,0),row.get(7,0),row[9],
                                  row.get(10,0),row.get(11,0)};
        auto result = proto::storage_delta(current,fields);
        if (!result) return {};
        // Keep the original row alive for pending UI events and transfers.
        const auto& next = result->item;
        if (next.count > 0) {
            row[3] = next.slot;
            row[7] = next.site;
            row[11] = next.index;
        } else {
            Array rows = role[27];
            rows.erase(row);
        }
        row[9] = next.count;
        if (result->notice == 1) row[10] = next.binding;
        Dictionary event;
        event["row"] = row;
        event["item"] = row[2];
        event["amount"] = result->increase;
        event["notice"] = result->notice;
        if (result->slot) event["body_slot"] = *result->slot;
        return event;
    }

    // Command 174 "role:item": the row leaves the bag, or else the warehouse.
    Dictionary remove_item(const Dictionary& role,Array store,const String& text) const {
        const auto id = proto::storage_value(ktmbridge::utf8(text));
        if (!id) return {};
        Dictionary row = find_item(role,*id);
        const bool bag = !row.is_empty();
        if (!bag) {
            Dictionary other;
            other[27] = store;
            row = find_item(other,*id);
            if (row.is_empty()) return {};
        }
        Array rows = bag ? Array(role[27]) : store;
        rows.erase(row);
        row[9] = 0;
        Dictionary event;
        event["row"] = row;
        event["item"] = row[2];
        event["amount"] = 0;
        event["bag"] = bag;
        return event;
    }

    bool properties(const Dictionary& role, const Dictionary& update) const {
        if (!update.has(1)) return false;
        auto row = find_item(role,update[1]);
        if (row.is_empty()) return false;
        auto values = ktmbridge::from_variant(update);
        if (!values) return false;
        const auto& fields = std::get<ktmbridge::wire::Object>(values->data);
        for (const auto& [index,value] : proto::property_delta(fields))
            row[index] = ktmbridge::to_variant(value);
        return true;
    }

    Dictionary submission(const Dictionary& order) const {
        auto item = ktmbridge::from_variant(order.get("gear",{}));
        auto list = ktmbridge::from_variant(order["rows"]);
        auto tag = ktmbridge::from_variant(order["tag"]);
        if (!item || !list || !tag) return {};
        auto fields = proto::submission(static_cast<int>(order["command"]) == 50079,
                                        std::move(*item),std::move(*list),std::move(*tag));
        return ktmbridge::to_variant(ktmbridge::wire::Value{std::move(fields)});
    }

    Dictionary open_submission(int code, const Dictionary& row) const {
        if (row.is_empty()) return {};
        Dictionary value;
        value["name"] = "submission";
        value["open"] = true;
        value["command"] = code;
        value["title"] = row[1];
        value["message"] = row[2];
        value["detail"] = row[3];
        value["required"] = code == 50079 ? row[4] : Variant(true);
        value["tag"] = row[code == 50079 ? 5 : 4];
        return value;
    }

    bool window(const Dictionary& row, bool close) const {
        static const proto::WindowRule rules[] = {
            {"UIEnhance",true,0}, {"UICrystalStoneSynthesis",true,0},
            {"UISplitEquipCrystalStones",true,2}, {"UISplitCrystalStone",true,2},
            {"UISignetEnhance",false,0}, {"UICreateGuild",false,0}, {"UICreateFamily",false,0},
            {"UIFamilyList",false,0}, {"UIGiftCode",false,0}, {"UIEquipLevelUp",false,0},
            {"UIEquipRefineToFS",false,0}
        };
        if (!row.has(1)) return false;
        auto args = row.get(2,{});
        const int count = args.get_type() == Variant::ARRAY ? Array(args).size() : 0;
        return proto::accepts_window(rules,ktmbridge::utf8(row[1]),count,close);
    }

    Array forge_fields(int command, const Dictionary& order) const {
        const auto op = operation(command);
        if (!op) return {};
        if (*op == proto::ForgeOp::clear) return Array::make(String::num_int64(order["item"]));
        proto::ForgeOrder values{order.get("item",0),order.get("currency",0),order.get("kind",0),
                                 order.get("recipe",0),order.get("product",0),{}};
        const Array stones = order.get("stones",Array());
        for (int i = 0; i < stones.size(); ++i) values.stones.push_back(stones[i]);
        auto fields = proto::forge_fields(*op,values);
        const char* name = nullptr;
        switch (*op) {
        case proto::ForgeOp::enhance: name = "equip_enhance"; break;
        case proto::ForgeOp::compose: name = "crystal_stone_compose"; break;
        case proto::ForgeOp::split: name = "crystal_stone_split"; break;
        case proto::ForgeOp::signet: name = "signet_enhance"; break;
        case proto::ForgeOp::refine: name = "g2_c_equip_refine"; break;
        default: return {};
        }
        return Array::make(String(name),ktmbridge::to_variant(ktmbridge::wire::Value{std::move(fields)}));
    }

    Dictionary forge_result(int command, const String& text) const {
        const auto op = operation(command);
        if (!op) return {};
        const auto result = proto::forge_result(*op,ktmbridge::utf8(text));
        if (!result) return {};
        Dictionary value;
        value["command"] = command;
        if (result->clear) value["clear"] = true;
        if (result->close) value["close"] = true;
        if (*op != proto::ForgeOp::clear && *op != proto::ForgeOp::refine) {
            value["effect"] = result->effect;
            value["refresh"] = result->refresh;
            value["remove_source"] = result->remove_source;
        }
        return value;
    }

    bool forge_notice(const Dictionary& role, const String& text) const {
        if (!role.has(1)) return false;
        const auto notice = proto::forge_notice(ktmbridge::utf8(text),role[1]);
        if (!notice) return false;
        auto row = find_item(role,notice->db);
        if (row.is_empty()) return false;
        row[4] = notice->forge;
        row[10] = notice->binding;
        return notice->positive;
    }

    void sent(int64_t recipe, int64_t profession) { job.sent(recipe,profession); }
    int64_t recipe() const { return job.recipe(); }
    void clear() { job.clear(); }

    bool finish(const String& text, const Dictionary& role) {
        const auto result = job.finish(ktmbridge::utf8(text));
        if (result.progress && role.get(56,{}).get_type() == Variant::DICTIONARY) {
            const Dictionary entries = role[56];
            const auto& progress = *result.progress;
            if (entries.has(progress.id)) {
                Dictionary row = entries[progress.id];
                row[2] = progress.level;
                row[3] = progress.experience;
            }
        }
        return result.accepted;
    }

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
