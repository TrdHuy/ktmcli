#include "message.hpp"
#include <ktmcore/protocol/family.hpp>
#include <ktmcore/protocol/guild.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using namespace ktmcore::protocol;
using namespace ktmbridge;
using Op = GuildOp;

std::optional<wire::Object> object(const Variant& row) {
    auto value = from_variant(row);
    if (!value) return {};
    if (auto fields = std::get_if<wire::Object>(&value->data)) return std::move(*fields);
    return {};
}

Array rows(std::vector<wire::Object>& source) {
    Array result;
    for (auto& row : source) result.append(to_variant(wire::Value{std::move(row)}));
    return result;
}

class KtmFamily : public RefCounted {
    GDCLASS(KtmFamily,RefCounted)
    Family family;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("receive","code","payload"),&KtmFamily::receive);
        ClassDB::bind_method(D_METHOD("join","role","member","id"),&KtmFamily::join);
        ClassDB::bind_method(D_METHOD("clear"),&KtmFamily::clear);
    }
public:
    void clear() { family.clear(); }

    Array join(int64_t role,int64_t member,int64_t id) {
        auto reply = family.join(role,member,id);
        if (reply.body) return Array::make(50083,String(reply.body->c_str()));
        return Array::make(static_cast<int>(reply.error));
    }

    Dictionary receive(int code,const Variant& payload) {
        using Update = FamilyUpdate;
        switch (code) {
        case 50082: family.created(); break;
        case 50085: {
            const Array list = payload;
            std::vector<wire::Object> data;
            for (int i=0; i<list.size(); ++i) {
                auto entry = object(list[i]);
                if (!entry) return {};
                data.push_back(std::move(*entry));
            }
            family.list(std::move(data));
            break;
        }
        case 50092:
            if (auto data = object(payload)) family.load(std::move(*data));
            break;
        case 50087:
            if (auto text = from_variant(payload)) family.notice(std::move(*text));
            break;
        case 50084: case 50089: case 50090:
            if (!family.update(code==50084 ? Update::kick : code==50089 ? Update::rank : Update::application,
                               utf8(payload))) return {};
            break;
        default: return {};
        }
        auto view = family.snapshot();
        if (!view) return {};
        Dictionary result;
        switch (view->mode) {
        case FamilyView::Mode::close:
            result["mode"] = "close";
            break;
        case FamilyView::Mode::list:
            result["mode"] = "list";
            result["rows"] = rows(view->choices);
            break;
        case FamilyView::Mode::roster: {
            Dictionary data = to_variant(wire::Value{std::move(view->data)});
            data[7] = rows(view->members);
            data[9] = rows(view->applicants);
            result["mode"] = "roster";
            result["data"] = data;
            if (view->update != Update::none) result["update"] = code;
            break;
        }
        }
        return result;
    }
};

GuildRole actor(const Dictionary& role) {
    return {role.get(1,0),role.get(6,0),role.get(8,0),role.get(38,0),role.get(39,0),role.get(7,0)};
}

Array packet(const GuildRequest& reply) {
    if (!reply.body) return {};
    int code;
    switch (reply.op) {
    case Op::open: code=50101; break;
    case Op::members: code=50102; break;
    case Op::vote: code=50105; break;
    case Op::land: code=50109; break;
    default: return {};
    }
    return Array::make(code,String(reply.body->c_str()));
}

Dictionary snapshot(GuildView view) {
    using Kind = GuildView::Kind;
    Dictionary result;
    switch (view.kind) {
    case Kind::info:
        result["info"] = to_variant(wire::Value{std::move(view.data)});
        if (view.update) result["update"] = true;
        break;
    case Kind::members:
        result["members"] = to_variant(wire::Value{std::move(view.data)});
        result["rank"] = view.rank;
        result["me"] = view.actor;
        break;
    case Kind::board: {
        Dictionary board;
        board["mode"] = view.operation==Op::vote ? "vote" : view.operation==Op::shares ? "shares" : "offices";
        board["data"] = to_variant(wire::Value{std::move(view.data)});
        board["rows"] = to_variant(wire::Value{std::move(view.rows)});
        board["page"] = view.page;
        board["total"] = view.total;
        result["board"] = board;
        break;
    }
    case Kind::land: {
        Dictionary land;
        land["rows"] = to_variant(wire::Value{std::move(view.rows)});
        land["total"] = view.total;
        land["edit"] = view.edit;
        result["land"] = land;
        break;
    }
    case Kind::donated: result["donated"] = view.donated; break;
    case Kind::hide_members: result["hide_members"] = true; break;
    case Kind::close: result["close"] = true; break;
    }
    return result;
}

class KtmGuild : public RefCounted {
    GDCLASS(KtmGuild,RefCounted)
    Guild guild;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("receive","code","payload","role"),&KtmGuild::receive);
        ClassDB::bind_method(D_METHOD("window","action","role"),&KtmGuild::window);
        ClassDB::bind_method(D_METHOD("clear"),&KtmGuild::clear);
    }
public:
    void clear() { guild.clear(); }

    Array window(const String& action,const Dictionary& role) {
        Op op;
        if (action=="land") op=Op::land;
        else if (action=="leave_list") op=Op::leave_members;
        else if (action=="leave_land") op=Op::leave_land;
        else if (action=="leave_board") op=Op::leave_board;
        else return {};
        return packet(guild.request(actor(role),{op}));
    }

    Array receive(int code,const Variant& payload,const Dictionary& role) {
        auto player = actor(role);
        GuildRequest follow;
        if (payload.get_type()==Variant::DICTIONARY) {
            Op op;
            switch (code) {
            case 50101: op=Op::open; break;
            case 50102: op=Op::members; break;
            case 50105: op=Op::vote; break;
            case 50106: op=Op::offices; break;
            case 50109: op=Op::land; break;
            case 50114: op=Op::slogan; break;
            case 50115: op=Op::shares; break;
            default: return {};
            }
            if (auto data = object(payload)) guild.receive(player,op,std::move(*data));
        } else {
            Op op;
            switch (code) {
            case 50100: op=Op::create; break;
            case 50103: op=Op::rank; break;
            case 50104: op=Op::kick; break;
            case 50107: op=Op::ballot; break;
            case 50108: op=Op::donate; break;
            case 50110: op=Op::castle; break;
            case 50111: op=Op::tax; break;
            case 50113: op=Op::profit; break;
            case 50120: op=Op::withdraw; break;
            default: return {};
            }
            follow = guild.reply(player,op,utf8(payload));
        }
        auto view = guild.snapshot();
        return Array::make(view ? snapshot(std::move(*view)) : Dictionary{},packet(follow),player.guild,player.rank);
    }
};
} // namespace

void register_groups() {
    GDREGISTER_CLASS(KtmFamily);
    GDREGISTER_CLASS(KtmGuild);
}
