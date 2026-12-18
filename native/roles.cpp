#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/session/roles.hpp>
#include <ktmcore/session/servers.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::session;
String text(const std::string& value) { return String::utf8(value.data(),value.size()); }

std::vector<game::Server> records(const Array& entries) {
    std::vector<game::Server> result;
    result.reserve(entries.size());
    for (int i=0; i<entries.size(); ++i) {
        const Dictionary row = entries[i];
        game::Server entry{row[2],{},row[7],{}};
        const Variant host = row.get(8,{}), port = row.get(9,{});
        if (host.get_type()==Variant::STRING) entry.host = utf8(host);
        if (port.get_type()==Variant::INT) entry.port = port;
        result.push_back(std::move(entry));
    }
    return result;
}

class KtmRoles : public RefCounted {
    GDCLASS(KtmRoles, RefCounted)
    game::Directory directory;
    game::RoleGate gate;
    game::Release release{0,""};
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("load_servers","rows","recommended","recent"),&KtmRoles::load_servers);
        ClassDB::bind_method(D_METHOD("select_server","id","port","direct"),&KtmRoles::select_server);
        ClassDB::bind_method(D_METHOD("history","user","server","previous","sent"),&KtmRoles::history);
        ClassDB::bind_method(D_METHOD("roster","reply"),&KtmRoles::roster);
        ClassDB::bind_method(D_METHOD("villages","reply"),&KtmRoles::villages);
        ClassDB::bind_method(D_METHOD("create_role","identity","sex","nickname","server","village"),&KtmRoles::create_role);
        ClassDB::bind_method(D_METHOD("name_result","reply"),&KtmRoles::name_result);
        ClassDB::bind_method(D_METHOD("list_error","reply"),&KtmRoles::list_error);
        ClassDB::bind_method(D_METHOD("init_error","code","seconds"),&KtmRoles::init_error);
        ClassDB::bind_method(D_METHOD("play_error","decoded","code"),&KtmRoles::play_error);
        ClassDB::bind_method(D_METHOD("start","now"),&KtmRoles::start);
        ClassDB::bind_method(D_METHOD("acknowledge","now"),&KtmRoles::acknowledge);
        ClassDB::bind_method(D_METHOD("check","now"),&KtmRoles::check);
        ClassDB::bind_method(D_METHOD("configure_release","version","revision"),&KtmRoles::configure_release);
        ClassDB::bind_method(D_METHOD("report","role"),&KtmRoles::report);
        ClassDB::bind_method(D_METHOD("outdated","reply"),&KtmRoles::outdated);
    }
public:
    Array load_servers(const Array& rows,const Array& recommended,int64_t recent) {
        directory.load(records(rows),records(recommended),recent);
        Array groups;
        for (const auto& group:directory.groups)
            groups.append(Array::make(int(group.first),int(group.rows.size())));
        return Array::make(directory.last,groups);
    }
    Array select_server(int64_t id,const Variant& port,bool direct) const {
        double forwarded = 0;
        if (port.get_type()==Variant::INT || port.get_type()==Variant::FLOAT)
            forwarded = static_cast<double>(port);
        auto choice = directory.select(id,forwarded,direct);
        return Array::make(static_cast<int>(choice.error),choice.port,text(choice.host));
    }
    Array history(const String& user,int64_t server,const String& previous,bool sent) const {
        auto value = game::visit(utf8(user),server,utf8(previous),0,sent);
        return Array::make(text(value.recent),value.send);
    }
    Array roster(const String& reply) const {
        auto list = game::Roster::parse(utf8(reply));
        Array rows;
        for (const auto& role:list.rows()) {
            Dictionary row;
            row["slot"] = role.slot;
            row["id"] = role.id;
            row["sex"] = role.sex;
            row["faction"] = role.faction;
            row["name"] = text(role.name);
            row["level"] = role.level;
            row["deletion"] = role.deletion;
            Array gear;
            for (auto item : role.gear) gear.append(item);
            row["gear"] = gear;
            rows.append(row);
        }
        return rows;
    }
    Array villages(const String& reply) const {
        Array result;
        for (int id:game::villages(utf8(reply))) result.append(id);
        return result;
    }
    String create_role(const String& id,int sex,const String& name,int server,int village) const {
        return text(game::create_role(utf8(id),sex,utf8(name),server,village));
    }
    Array name_result(const String& reply) const {
        const auto result = game::creation_result(utf8(reply));
        return Array::make(static_cast<int>(result.error),result.seconds);
    }
    int list_error(const String& reply) const { return static_cast<int>(game::list_error(utf8(reply))); }
    // [GateError, minutes]
    Array init_error(int64_t code,int64_t seconds) const {
        auto result=game::init_error(code,seconds);
        return Array::make(static_cast<int>(result.error),result.minutes);
    }
    // [PlayError, fatal]
    Array play_error(bool decoded,int64_t code) const {
        auto error=game::play_error(decoded,code);
        return Array::make(static_cast<int>(error),game::fatal(error));
    }
    void start(int64_t now) { gate.start(now); }
    void acknowledge(int64_t now) { gate.acknowledge(now); }
    int check(int64_t now) { return static_cast<int>(gate.check(now)); }
    void configure_release(int version,const String& revision) { release = game::Release(version,utf8(revision)); }
    String report(int64_t role) const { return text(release.report(role)); }
    bool outdated(const String& reply) {
        release.receive(utf8(reply));
        return release.take_warning();
    }
};
}
void register_roles() { ClassDB::register_class<KtmRoles>(); }
