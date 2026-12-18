#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/session/access.hpp>
#include <ktmcore/session/accounts.hpp>
#include <ktmcore/session/flow.hpp>
#include <ktmcore/session/ingest.hpp>
#include <ktmcore/session/lifecycle.hpp>
#include <ktmcore/session/recovery.hpp>

namespace {
using namespace godot;
using ktmbridge::utf8;
namespace game = ktmcore::session;
namespace wire = ktmcore::serialization;

String text(const std::string& value) { return String::utf8(value.data(),value.size()); }
String text(std::u32string_view value) {
    String result;
    result.resize(int64_t(value.size())+1);
    char32_t* out=result.ptrw();
    for (std::size_t i=0;i<value.size();++i) out[i]=value[i];
    out[value.size()]=0;
    return result;
}
std::u32string_view view(const String& value) { return {value.ptr(),std::size_t(value.length())}; }

std::optional<wire::Object> object(const Dictionary& fields) {
    auto value=ktmbridge::from_variant(fields);
    if (!value) return std::nullopt;
    auto result=std::get_if<wire::Object>(&value->data);
    return result ? std::optional(*result) : std::nullopt;
}
Variant optional(const std::optional<std::string>& value) { return value ? Variant(text(*value)) : Variant(); }

// Keys follow the GDScript models in account.gd, in wire order.
Dictionary account(game::AccountKind kind,const game::Account& a) {
    Dictionary result;
    using enum game::AccountKind;
    if (kind==reply) {
        result["uid"]=text(a.uid);
        result["account"]=text(a.user);
        result["timestamp"]=a.stamp;
        result["mode"]=text(a.mode);
        result["ticket"]=optional(a.ticket);
        return result;
    }
    result["code"]=a.code;
    result["message"]=optional(a.message);
    if (kind==login) {
        result["access"]=text(a.access);
        result["last_time"]=text(a.last_time);
        result["last_ip"]=text(a.last_ip);
        result["role"]=a.role;
    } else if (kind==change) {
        result["ticket"]=optional(a.ticket);
        result["expiry"]=a.expiry;
        result["captcha"]=optional(a.captcha);
    }
    return result;
}
std::optional<game::AccountKind> kind(const String& name) {
    using enum game::AccountKind;
    if (name=="login") return login;
    if (name=="reply") return reply;
    if (name=="register") return registration;
    if (name=="change") return change;
    return std::nullopt;
}

class KtmSession : public RefCounted {
    GDCLASS(KtmSession, RefCounted)
    game::Flow flow;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("accepts","text","empty","numbers","spaces","marks"),&KtmSession::accepts);
        ClassDB::bind_method(D_METHOD("trimmed","text"),&KtmSession::trimmed);
        ClassDB::bind_method(D_METHOD("standardize","text","remove","collapse"),&KtmSession::standardize);
        ClassDB::bind_method(D_METHOD("number","text"),&KtmSession::number);
        ClassDB::bind_method(D_METHOD("email","text"),&KtmSession::email);
        ClassDB::bind_method(D_METHOD("name_issue","text"),&KtmSession::name_issue);
        ClassDB::bind_method(D_METHOD("observe","phase","role","waiting_roles"),&KtmSession::observe);
        ClassDB::bind_method(D_METHOD("decide","intent"),&KtmSession::decide);
        ClassDB::bind_method(D_METHOD("phase"),&KtmSession::phase);
        ClassDB::bind_method(D_METHOD("decode_account","kind","fields"),&KtmSession::decode_account);
        ClassDB::bind_method(D_METHOD("login","fields","unavailable"),&KtmSession::login);
        ClassDB::bind_method(D_METHOD("verify","fields"),&KtmSession::verify);
        ClassDB::bind_method(D_METHOD("ticket","fields","expected"),&KtmSession::ticket);
        ClassDB::bind_method(D_METHOD("game_request","uid","state","nonce","protocol","suffix"),&KtmSession::game_request);
        ClassDB::bind_method(D_METHOD("device_fields","platform","model"),&KtmSession::device_fields);
    }
public:
    bool accepts(const String& value,bool empty,bool numbers,bool spaces,bool marks) const {
        return game::accepts(view(value),empty,numbers,spaces,marks);
    }
    String trimmed(const String& value) const { return text(game::trimmed(view(value))); }
    String standardize(const String& value,bool remove,bool collapse) const {
        return text(game::standardize(view(value),remove,collapse));
    }
    bool number(const String& value) const { return game::number(view(value)); }
    bool email(const String& value) const { return game::email(view(value)); }
    int name_issue(const String& value) const { return int(game::name_issue(view(value))); }

    void observe(const String& current,int64_t role,bool waiting_roles) {
        flow.observe(utf8(current),role);
        flow.waiting_roles=waiting_roles;
    }
    // Returns [decision, input issue]. Non-boolean answers are ignored like the GDScript flow.
    Array decide(const Dictionary& intent) {
        const auto op=utf8(intent.get("op",""));
        const String name=intent.get("nickname","");
        const Variant village=intent.get("village",-1);
        const Variant role=intent.get("role",Variant());
        const Variant serial=intent.get("serial",Variant());
        game::Intent request{op,view(name)};
        request.village=village.get_type()==Variant::INT ? int64_t(village) : 0;
        request.role=role.get_type()==Variant::INT ? int64_t(role) : 0;
        request.serial=serial.get_type()==Variant::INT ? int64_t(serial) : 0;
        request.has_boolean_answer=intent.get("accepted",Variant()).get_type()==Variant::BOOL;
        auto decision=flow.decide(request);
        return Array::make(text(decision),int(flow.issue));
    }
    String phase() const { return text(flow.phase); }

    Dictionary decode_account(const String& name,const Dictionary& fields) const {
        auto k=kind(name);
        auto data=object(fields);
        if (!k || !data) return {};
        auto a=game::decode_account(*k,*data);
        return a ? account(*k,*a) : Dictionary();
    }
    // [AccessError, server message, access token]
    Array login(const Dictionary& fields,bool unavailable) const {
        auto data=object(fields);
        auto reply=data ? game::login(*data,unavailable) : game::LoginReply{
            unavailable ? game::AccessError::connection : game::AccessError::failed,{},{}};
        return Array::make(int(reply.error),text(reply.message),text(reply.access));
    }
    Dictionary verify(const Dictionary& fields) const {
        Dictionary result;
        auto data=object(fields);
        auto reply=data ? game::verify(*data) : game::Verification{game::AccessError::maintenance};
        result["error"]=int(reply.error);
        result["wait"]=reply.wait;
        if (reply.identity) {
            Dictionary identity;
            identity["uid"]=text(reply.identity->uid);
            identity["account"]=text(reply.identity->user);
            identity["timestamp"]=reply.identity->stamp;
            identity["mode"]=text(reply.identity->mode);
            identity["ticket"]=text(reply.identity->ticket);
            result["identity"]=identity;
        }
        return result;
    }
    Dictionary ticket(const PackedStringArray& fields,const String& expected) const {
        std::vector<std::string> values;
        for (int64_t i=0;i<fields.size();++i) values.push_back(utf8(fields[i]));
        auto reply=game::ticket(values,utf8(expected));
        Dictionary result;
        result["error"]=int(reply.error);
        if (reply.identity) {
            result["user"]=text(reply.identity->user);
            result["ticket"]=text(reply.identity->ticket);
            result["adult"]=text(reply.identity->adult);
        }
        return result;
    }
    String game_request(const String& uid,const Dictionary& state,int64_t nonce,int64_t protocol,
                        const String& suffix,const String& device) const {
        for (auto key:{"user","ticket","adult"})
            if (!state.has(key) || state[key].get_type()!=Variant::STRING) return "";
        game::SessionTicket ticket{utf8(state["user"]),utf8(state["ticket"]),utf8(state["adult"])};
        return text(game::game_request(utf8(uid),ticket,nonce,protocol,utf8(device),utf8(suffix)));
    }
    Array device_fields(const String& platform,const String& model) const {
        auto fields=game::device_fields(utf8(platform),utf8(model));
        return Array::make(text(fields.first),text(fields.second));
    }
};

// Registration and password recovery. The host keeps the form and supplies
// the challenge letters and digests; the core decides pages and errors.
class KtmRecovery : public RefCounted {
    GDCLASS(KtmRecovery, RefCounted)
    game::Recovery recovery;
    static Array step(game::Step value) { return Array::make(int(value.page),int(value.error)); }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("contact_email","text"),&KtmRecovery::contact_email);
        ClassDB::bind_method(D_METHOD("phone","text"),&KtmRecovery::phone);
        ClassDB::bind_method(D_METHOD("valid_secret","text"),&KtmRecovery::valid_secret);
        ClassDB::bind_method(D_METHOD("mode"),&KtmRecovery::mode);
        ClassDB::bind_method(D_METHOD("begin","mode","fields"),&KtmRecovery::begin);
        ClassDB::bind_method(D_METHOD("renew","letters","marked"),&KtmRecovery::renew);
        ClassDB::bind_method(D_METHOD("local","answer"),&KtmRecovery::local);
        ClassDB::bind_method(D_METHOD("confirm","answer","digest"),&KtmRecovery::confirm);
        ClassDB::bind_method(D_METHOD("complete","code","captcha"),&KtmRecovery::complete);
        ClassDB::bind_method(D_METHOD("clear"),&KtmRecovery::clear);
    }
public:
    bool contact_email(const String& value) const { return game::contact_email(view(value)); }
    bool phone(const String& value) const { return game::phone(view(value)); }
    bool valid_secret(const String& value) const { return game::valid_secret(view(value)); }
    int mode() const { return int(recovery.mode()); }
    Array begin(int mode,const Dictionary& fields) {
        if (mode<0 || mode>int(game::Mode::replace)) return step({});
        const String user=fields.get("user",""),email=fields.get("email",""),phone=fields.get("phone",""),
            password=fields.get("password",""),repeat=fields.get("repeat_password","");
        return step(recovery.begin(game::Mode(mode),{view(user),view(email),view(phone),view(password),view(repeat)}));
    }
    bool renew(const String& letters,const PackedInt32Array& marked) {
        if (marked.size()!=3) return false;
        std::array<unsigned,3> slots{};
        for (int i=0;i<3;++i) {
            if (marked[i]<0) return false;
            slots[i]=unsigned(marked[i]);
        }
        return recovery.renew(view(letters),slots);
    }
    Array local(const String& answer) { return step(recovery.local(view(answer))); }
    Array confirm(const String& answer,const String& digest) {
        return step(recovery.confirm(view(answer),utf8(digest)));
    }
    Array complete(const Variant& code,const String& captcha) {
        std::optional<int> value;
        if (code.get_type()==Variant::INT && int64_t(code)>=INT32_MIN && int64_t(code)<=INT32_MAX)
            value=int(int64_t(code));
        return step(recovery.complete(value,utf8(captcha)));
    }
    void clear() { recovery.clear(); }
};
// Login, role selection and play phases. The host reports outcomes and the
// role gate flags; the core decides the next phase.
class KtmLifecycle : public RefCounted {
    GDCLASS(KtmLifecycle, RefCounted)
    game::Lifecycle life;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("phase"),&KtmLifecycle::phase);
        ClassDB::bind_method(D_METHOD("set_phase","phase"),&KtmLifecycle::set_phase);
        ClassDB::bind_method(D_METHOD("flags","directory","waiting","rejected","village_error","list_sent"),&KtmLifecycle::flags);
        ClassDB::bind_method(D_METHOD("start","server"),&KtmLifecycle::start);
        ClassDB::bind_method(D_METHOD("authenticated","revision","accepted","gated","roster","directory_error"),&KtmLifecycle::authenticated);
        ClassDB::bind_method(D_METHOD("back","exit"),&KtmLifecycle::back);
        ClassDB::bind_method(D_METHOD("back_login"),&KtmLifecycle::back_login);
        ClassDB::bind_method(D_METHOD("load_villages"),&KtmLifecycle::load_villages);
        ClassDB::bind_method(D_METHOD("villages_loaded","ok"),&KtmLifecycle::villages_loaded);
        ClassDB::bind_method(D_METHOD("select","id"),&KtmLifecycle::select);
        ClassDB::bind_method(D_METHOD("create"),&KtmLifecycle::create);
        ClassDB::bind_method(D_METHOD("created","ok"),&KtmLifecycle::created);
        ClassDB::bind_method(D_METHOD("entered","ok","map","x","y"),&KtmLifecycle::entered);
        ClassDB::bind_method(D_METHOD("snapshot","connected","active","transfer","resumable"),&KtmLifecycle::snapshot);
        ClassDB::bind_method(D_METHOD("pending_map"),&KtmLifecycle::pending_map);
        ClassDB::bind_method(D_METHOD("finish_region","loaded","played","missing","map_error"),&KtmLifecycle::finish_region);
        ClassDB::bind_method(D_METHOD("take_switch","pending"),&KtmLifecycle::take_switch);
        ClassDB::bind_method(D_METHOD("resume","pending"),&KtmLifecycle::resume);
        ClassDB::bind_method(D_METHOD("resumed","success","resumable","fatal"),&KtmLifecycle::resumed,DEFVAL(false));
        ClassDB::bind_method(D_METHOD("leave"),&KtmLifecycle::leave);
        ClassDB::bind_method(D_METHOD("interrupted"),&KtmLifecycle::interrupted);
        ClassDB::bind_method(D_METHOD("resources_failed"),&KtmLifecycle::resources_failed);
    }
public:
    String phase() const { return text(life.phase); }
    // A host restore or test setup that places the session in a phase directly.
    void set_phase(const String& value) { life.phase=utf8(value); }
    void flags(bool directory,bool waiting,bool rejected,bool village_error,bool list_sent) {
        life.directory=directory;
        life.waiting=waiting;
        life.rejected=rejected;
        life.village_error=village_error;
        life.list_sent=list_sent;
    }
    int64_t start(bool server) { return int64_t(life.start(server)); }
    void authenticated(int64_t revision,bool accepted,bool gated,bool roster,bool directory_error) {
        life.authenticated(uint64_t(revision),accepted,gated,roster,directory_error);
    }
    void back(bool exit) { life.back(exit); }
    bool back_login() { return life.back_login(); }
    bool load_villages() { return life.load_villages(); }
    void villages_loaded(bool ok) { life.villages_loaded(ok); }
    int64_t select(int64_t id) { return id>0 && id<=INT32_MAX ? life.select(int(id)) : life.select(0); }
    bool create() { return life.create(); }
    bool created(bool ok) { return life.created(ok); }
    bool entered(bool ok,int64_t map,int64_t x,int64_t y) { return life.entered(ok,map,x,y); }
    void snapshot(bool connected,bool active,bool transfer,bool resumable) {
        life.snapshot(connected,active,transfer,resumable);
    }
    int64_t pending_map() const { return life.pending_map(); }
    void finish_region(bool loaded,bool played,bool missing,bool map_error) {
        life.finish_region(loaded,played,missing,map_error);
    }
    bool take_switch(bool pending) { return life.take_switch(pending); }
    bool resume(bool pending) { return life.resume(pending); }
    void resumed(bool success,bool resumable,bool fatal) { life.resumed(success,resumable,fatal); }
    void leave() { life.leave(); }
    bool interrupted() { return life.interrupted(); }
    bool resources_failed() { return life.resources_failed(); }
};
// Per-read frame routing: stop, server switch, release, awaited reply,
// inventory or gameplay, with heartbeat timing and role gate acknowledgement.
class KtmIngest : public RefCounted {
    GDCLASS(KtmIngest, RefCounted)
    std::optional<game::Ingest> ingest;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("setup","expected","role","switch_command","release_command"),&KtmIngest::setup);
        ClassDB::bind_method(D_METHOD("route","command","body","active","pending","transfer","failed"),&KtmIngest::route);
    }
public:
    void setup(int64_t expected,int64_t role,int64_t switch_command,int64_t release_command) {
        game::Commands commands{104,105,106,130,int32_t(switch_command),23,112,613,int32_t(release_command)};
        ingest.emplace(commands,int32_t(expected),role);
    }
    // [Target, Timing, acknowledge]
    Array route(int64_t command,const PackedByteArray& body,bool active,bool pending,bool transfer,bool failed) {
        if (!ingest) return Array::make(0,0,false);
        const auto data=ktmbridge::view(body);
        auto decision=ingest->route({int32_t(command),wire::Bytes(data.begin(),data.end())},{active,pending,transfer,failed});
        return Array::make(int(decision.target),int(decision.timing),decision.acknowledge);
    }
};
// SDK registration and password-change requests with the recovery token.
class KtmAccounts : public RefCounted {
    GDCLASS(KtmAccounts, RefCounted)
    game::AccountRequests requests;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("prepare","action","data"),&KtmAccounts::prepare);
        ClassDB::bind_method(D_METHOD("complete","revision","fields","unavailable"),&KtmAccounts::complete);
        ClassDB::bind_method(D_METHOD("pending_ticket"),&KtmAccounts::pending_ticket);
    }
public:
    // {"revision", "query" (ordered keys) or null, "immediate" account or null}. Unknown actions return {}.
    Dictionary prepare(const String& action,const Dictionary& data) {
        using enum game::AccountAction;
        std::optional<game::AccountAction> kind;
        if (action=="cancel") kind=cancel;
        else if (action=="register") kind=registration;
        else if (action=="recover") kind=recover;
        else if (action=="email") kind=email;
        else if (action=="replace") kind=replace;
        if (!kind) return {};
        auto value=[&](const char* key) { return utf8(String(data.get(key,""))); };
        auto post=requests.prepare(*kind,{value("user"),value("password"),value("email"),value("phone"),value("answer")});
        Dictionary result;
        result["revision"]=int64_t(post.revision);
        result["query"]=Variant();
        result["immediate"]=Variant();
        if (post.query) {
            Dictionary query;
            for (const auto& [key,item]:*post.query) query[text(key)]=text(item);
            result["query"]=query;
        }
        if (post.immediate.account) result["immediate"]=account(game::AccountKind::change,*post.immediate.account);
        return result;
    }
    // {"account": decoded reply without the token, or null; "network": unavailable on an empty registration reply}
    Dictionary complete(int64_t revision,const Dictionary& fields,bool unavailable) {
        Dictionary result;
        auto data=object(fields);
        auto response=requests.complete(uint64_t(revision),data ? *data : wire::Object{},unavailable);
        result["network"]=response.network;
        result["account"]=Variant();
        if (response.account) result["account"]=account(game::AccountKind::change,*response.account);
        return result;
    }
    bool pending_ticket() const { return requests.pending_ticket(); }
};
} // namespace

void register_session() {
    ClassDB::register_class<KtmAccounts>();
    ClassDB::register_class<KtmIngest>();
    ClassDB::register_class<KtmSession>();
    ClassDB::register_class<KtmRecovery>();
    ClassDB::register_class<KtmLifecycle>();
}
