#include "message.hpp"
#include <ktmcore/protocol/team.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace proto = ktmcore::protocol;

String label(const std::string& value) {
    return String::utf8(value.data(),value.size());
}

// A missing protobuf string is nil in Godot. A single 0xff cannot be
// produced by UTF-8 conversion, so an explicitly empty name stays distinct.
const std::string absent_name(1,static_cast<char>(0xff));
std::string wire_name(const Variant& field) {
    return field.get_type() == Variant::NIL ? absent_name : ktmbridge::utf8(field);
}

proto::Person person(const Dictionary& row) {
    return {row[2],wire_name(row[3]),row[7],row[24],row[8],row[9],row[11],row[12],
            row[25],row[5],row[4],row[17],row[26],{row[15],row[16],row[18],row[19]}};
}

Dictionary roster(const proto::Roster& members) {
    Dictionary result;
    for (const auto& entry : members.rows) {
        Dictionary row, outfit;
        row["name"] = entry.name == absent_name ? Variant() : Variant(label(entry.name));
        row["level"] = entry.level;
        row["map"] = entry.map;
        row["x"] = entry.x;
        row["y"] = entry.y;
        row["hp"] = entry.hp;
        row["max_hp"] = entry.max_hp;
        row["portrait"] = entry.portrait;
        row["faction"] = entry.faction;
        row["sex"] = entry.sex;
        row["forge"] = entry.forge;
        row["series"] = entry.series;
        constexpr int slots[] = {1,3,0,15};
        for (int i = 0; i < 4; ++i) outfit[slots[i]] = entry.outfit[i];
        row["outfit"] = outfit;
        result[entry.id] = row;
    }
    return result;
}

Dictionary invitation(const std::optional<proto::Invitation>& value) {
    Dictionary result;
    if (!value) return result;
    result["team"] = value->team;
    result["from"] = value->sender;
    result["name"] = label(value->name);
    result["serial"] = value->serial;
    return result;
}

class KtmTeam : public RefCounted {
    GDCLASS(KtmTeam, RefCounted)
    proto::Team team;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("text","code","payload","me","peers"), &KtmTeam::text);
        ClassDB::bind_method(D_METHOD("packet","code","row","me"), &KtmTeam::packet);
        ClassDB::bind_method(D_METHOD("take_invite","sender","serial"), &KtmTeam::take_invite);
        ClassDB::bind_method(D_METHOD("snapshot","include_name"), &KtmTeam::snapshot, DEFVAL(false));
        ClassDB::bind_method(D_METHOD("bind_group","id","leader"), &KtmTeam::bind_group);
        ClassDB::bind_method(D_METHOD("local","id","row"), &KtmTeam::local);
        ClassDB::bind_method(D_METHOD("dismiss"), &KtmTeam::dismiss);
        ClassDB::bind_method(D_METHOD("clear"), &KtmTeam::clear);
    }

public:
    void bind_group(int64_t id, int64_t leader) {
        if (id != team.id() || leader != team.leader()) {
            team.bind(id,leader);
            (void)team.snapshot();
        }
    }

    void local(int64_t id, const Dictionary& row) {
        team.local({id,ktmbridge::utf8(row.get("name","")),row.get("level",0),row.get("map",0),row.get("x",0),row.get("y",0),
                    row.get("hp",0),row.get("max_hp",0),row.get("portrait",0),row.get("faction",0)});
    }

    void text(int code, const String& payload, int64_t me, const Dictionary& peers) {
        using Op = proto::TeamText;
        Op op;
        switch (code) {
        case 50016: op = Op::invite; break;
        case 50017: op = Op::create; break;
        case 50019: op = Op::decline; break;
        case 50022: op = Op::promote; break;
        case 50025: op = Op::leave; break;
        case 50026: op = Op::peer; break;
        default: return;
        }
        auto change = team.text(op,ktmbridge::utf8(payload),me);
        if (change && peers.has(change->id)) {
            Dictionary peer = peers[change->id];
            peer[34] = change->team;
            peer[35] = change->leader;
        }
        if (op == Op::promote && payload.get_slice_count(":") >= 2 && payload.get_slice(":",0).is_valid_int()) {
            for (const auto& member : team.members().rows) {
                if (!peers.has(member.id)) continue;
                Dictionary peer = peers[member.id];
                peer[35] = team.leader();
            }
        }
    }

    void packet(int code, const Dictionary& row, int64_t me) {
        if (row.is_empty()) return;
        if (code == 50027) team.applicant(person(row));
        if (code == 50018 || code == 50020) {
            std::vector<proto::Person> members;
            if (row[3].get_type() == Variant::ARRAY) {
                const Array list = row[3];
                for (int i = 0; i < list.size(); ++i) members.push_back(person(list[i]));
            }
            team.load(row[1],row[2],members,code==50020,me);
        }
        if (code == 50021 || code == 50024) {
            const auto name = wire_name(row[8]);
            team.apply({row[1],name,row[10],row[2],row[3],row[4],row[5],row[6],row[17],row[9],0,row[14],0,
                        {row[12],row[13],row[15],row[16]}},row[7],code==50021,me);
        }
        if (code == 50023) {
            const Array rows = row[1];
            std::vector<std::array<int64_t,8>> values(rows.size());
            for (int i = 0; i < rows.size(); ++i) {
                const Dictionary fields = rows[i];
                for (int j = 0; j < 8; ++j) values[i][j] = fields[j+1];
            }
            team.attributes(values);
        }
    }

    Dictionary take_invite(int64_t sender, uint64_t serial) {
        return invitation(team.take_invite(sender,serial));
    }

    Dictionary snapshot(bool include_name) {
        auto state = team.snapshot();
        if (!state) return {};
        Dictionary result;
        result["id"] = state->id;
        result["leader"] = state->leader;
        result["members"] = roster(state->listing ? *state->listing : state->members);
        result["requests"] = roster(state->applicants);
        result["invite"] = invitation(state->invitation);
        result["tip"] = static_cast<int>(state->tip);
        if (include_name) result["name"] = state->name == absent_name ? Variant() : Variant(label(state->name));
        if (state->listing) result["live"] = roster(state->members);
        if (state->show) result["show_team"] = true;
        return result;
    }

    void dismiss() { team.dismiss(); }
    void clear() { team.clear(); }
};
} // namespace

void register_team() {
    GDREGISTER_CLASS(KtmTeam);
}
