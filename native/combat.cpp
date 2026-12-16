#include "message.hpp"
#include <ktmcore/protocol/combat.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using namespace ktmcore::protocol;

std::vector<Cooldown> read_skills(const Array& rows) {
    std::vector<Cooldown> list;
    for (int i = 0; i < rows.size(); ++i) {
        const Dictionary row = rows[i];
        list.push_back({row[2],row[4],row[5]});
    }
    return list;
}

void write_skills(const Array& rows, const std::vector<Cooldown>& list) {
    for (int i = 0; i < rows.size(); ++i) {
        Dictionary row = rows[i];
        row[4] = list[i].start;
        row[5] = list[i].duration;
    }
}

class KtmCombat : public RefCounted {
    GDCLASS(KtmCombat, RefCounted)
    Duel duel;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("receive","code","text","local","playing"), &KtmCombat::receive);
        ClassDB::bind_method(D_METHOD("duel_state"), &KtmCombat::duel_state);
        ClassDB::bind_method(D_METHOD("take_result"), &KtmCombat::take_result);
        ClassDB::bind_method(D_METHOD("take_attackers"), &KtmCombat::take_attackers);
        ClassDB::bind_method(D_METHOD("request","role","accepted","nearby"), &KtmCombat::request);
        ClassDB::bind_method(D_METHOD("hit","row","role","monsters","peers","bots"), &KtmCombat::hit);
        ClassDB::bind_method(D_METHOD("buff","row","leader","role","peers","bots","monsters","residents","resident_base"), &KtmCombat::buff);
        ClassDB::bind_method(D_METHOD("cooldown","role","row"), &KtmCombat::cooldown);
        ClassDB::bind_method(D_METHOD("reset","role","excluded"), &KtmCombat::reset);
    }
public:
    Array receive(int code, const String& text, int64_t local, bool playing) {
        DuelOp op;
        switch (code) {
        case 50034: op = DuelOp::invite; break;
        case 50036: op = DuelOp::start; break;
        case 50037: op = DuelOp::finish; break;
        case 50053: op = DuelOp::mark; break;
        case 50054: op = DuelOp::unmark; break;
        case 50139: op = DuelOp::attack; break;
        default: return {};
        }
        const auto notice = duel.receive(op, ktmbridge::utf8(text), local, playing);
        if (!notice) return {};
        return Array::make(notice->id, String::utf8(notice->name.data(),notice->name.size()));
    }

    Array duel_state() const {
        Dictionary hostile;
        for (auto id : duel.hostile()) hostile[id] = true;
        return Array::make(duel.opponent(),hostile);
    }

    Dictionary take_result() {
        Dictionary result;
        if (auto value = duel.take_result()) {
            result["winner"] = value->winner;
            result["opponent"] = value->opponent;
        }
        return result;
    }

    Array take_attackers() {
        Array result;
        for (auto id : duel.take_attackers()) result.append(id);
        return result;
    }

    Array request(int64_t id, const Variant& accepted, bool nearby) const {
        std::optional<bool> reply;
        if (accepted.get_type() != Variant::NIL) reply = static_cast<bool>(accepted);
        auto body = Duel::request(id,reply,nearby);
        if (!body) return {};
        return Array::make(reply ? 50035 : 50034,String(body->c_str()));
    }
    Dictionary hit(const Dictionary& row, Dictionary role, Dictionary monsters,
                   Dictionary peers, const Dictionary& bots) const {
        if (role.is_empty()) return {};
        Hit input{row[1],row[2],row[3],row[4],row[5]};
        const auto id = input.target;
        const Presence presence{monsters.has(id),peers.has(id),bots.has(id)};
        const auto update = resolve_hit(input,role[1],presence);
        if (!update) return {};
        switch (update->write) {
        case Target::local: role[16] = input.hp; break;
        case Target::monster: Dictionary{monsters[id]}[9] = input.hp; break;
        case Target::peer: Dictionary{peers[id]}[16] = input.hp; break;
        case Target::none: break;
        }
        Dictionary result;
        result["target"] = id;
        result["show"] = update->show;
        result["monster"] = presence.monster;
        result["leader"] = update->local;
        result["taken"] = update->taken;
        result["kind"] = input.kind;
        result["amount"] = input.amount;
        result["hp"] = input.hp;
        return result;
    }

    Dictionary buff(const Dictionary& row, int64_t leader, Dictionary role,
                    Dictionary peers, const Dictionary& bots, Dictionary monsters,
                    const Dictionary& residents, int32_t resident_base) const {
        if (role.is_empty() || row.is_empty()) return {};
        const int64_t active = row[7];
        if (active != 0 && active != 1) return {};
        const int64_t id = row[1];
        const auto key = static_cast<int64_t>(static_cast<int32_t>(id)) - resident_base;
        auto target = buff_target(id,leader,{monsters.has(id),peers.has(id),bots.has(id),residents.has(key)});
        if (!target) return {};
        if (*target == Target::none) {
            // Newer scene directories use a base offset and require the original instance.
            if (!resident_base || !residents.has(key)) return row;
            Dictionary event = row.duplicate();
            event["resident"] = residents[key];
            return event;
        }
        Dictionary owner = role;
        if (*target == Target::peer) owner = peers[id];
        if (*target == Target::monster) owner = monsters[id];
        int tag = *target == Target::monster ? 14 : 36;
        if (owner.get(tag,{}).get_type() != Variant::ARRAY) owner[tag] = Array();
        Array entries = owner[tag];
        // Keep existing dictionaries (and unknown tags) by their original position.
        std::vector<Buff> buffs;
        for (int i = 0; i < entries.size(); ++i) {
            const Dictionary entry = entries[i];
            buffs.push_back({entry[1],i,0,0,{}});
        }
        Buff change{row[2],row[4],row[5],row[6],{}};
        if (row[8].get_type() == Variant::STRING) change.text = ktmbridge::utf8(row[8]);
        apply_buff(buffs,change,active == 1,*target == Target::local);
        int kept = 0;
        for (auto& item : buffs) {
            if (item.id == change.id) break;
            entries[kept++] = entries[item.start];
        }
        entries.resize(kept);
        if (active) {
            const auto& added = buffs.back();
            Dictionary entry;
            entry[1] = added.id;
            entry[2] = added.start;
            entry[3] = added.duration;
            entry[4] = added.level;
            entry[5] = 0;
            entry[6] = added.text ? Variant(String::utf8(added.text->data(),added.text->size())) : Variant();
            entries.append(entry);
        }
        return row;
    }

    bool cooldown(const Dictionary& role, const Dictionary& row) const {
        if (row.is_empty() || role.get(28,{}).get_type() != Variant::ARRAY) return false;
        const Array rows = role[28];
        auto list = read_skills(rows);
        if (!update_cooldown(list,{row[1],row[2],row[3]})) return false;
        write_skills(rows,list);
        return true;
    }

    bool reset(const Dictionary& role, const String& excluded) const {
        if (role.get(28,{}).get_type() != Variant::ARRAY) return false;
        const Array rows = role[28];
        auto list = read_skills(rows);
        reset_cooldowns(list,ktmbridge::utf8(excluded));
        write_skills(rows,list);
        return true;
    }
};
} // namespace

void register_combat() {
    GDREGISTER_CLASS(KtmCombat);
}
