#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/gameplay/spells.hpp>
#include <ktmcore/state/scene.hpp>

// Small scene packets: sit and flight postures, debug marks, people lookups
// and the delayed hotkey upload. The host decodes the wire rows; the core
// decides what each row means.
namespace {
using namespace godot;
using ktmbridge::from_variant;
using ktmbridge::to_variant;
using ktmbridge::utf8;
namespace state = ktmcore::state;
namespace wire = ktmcore::serialization;

// Numeric wire tags only: hosts annotate rows with named keys.
wire::Object object(const Dictionary& row) {
    wire::Object result;
    const Array keys=row.keys();
    for (int i=0; i<keys.size(); ++i) {
        if (keys[i].get_type()!=Variant::INT) continue;
        if (auto value=from_variant(row[keys[i]])) result.emplace_back(int64_t(keys[i]),std::move(*value));
    }
    return result;
}
String text(const std::string& value) { return String::utf8(value.c_str()); }

class KtmSceneEvents : public RefCounted {
    GDCLASS(KtmSceneEvents,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("sit","x","y","direction","now"),&KtmSceneEvents::sit);
        ClassDB::bind_method(D_METHOD("posture","command","packet","leader","peer","monster"),&KtmSceneEvents::posture);
        ClassDB::bind_method(D_METHOD("marks","list"),&KtmSceneEvents::marks);
        ClassDB::bind_method(D_METHOD("lookup","action","role","name","type","page"),&KtmSceneEvents::lookup);
        ClassDB::bind_method(D_METHOD("people","command","row"),&KtmSceneEvents::people);
        ClassDB::bind_method(D_METHOD("positions","name","row"),&KtmSceneEvents::positions);
        ClassDB::bind_method(D_METHOD("reputation","value"),&KtmSceneEvents::reputation);
        ClassDB::bind_method(D_METHOD("members","team"),&KtmSceneEvents::members);
        ClassDB::bind_method(D_METHOD("creator","item"),&KtmSceneEvents::creator);
        ClassDB::bind_method(D_METHOD("skill_level","level","bonus"),&KtmSceneEvents::skill_level);
        ClassDB::bind_method(D_METHOD("skill_cooling","start","cooldown","now"),&KtmSceneEvents::skill_cooling);
    }
public:
    Dictionary sit(int64_t x,int64_t y,int64_t direction,int64_t now) const {
        return to_variant(wire::Value{state::sit(x,y,direction,now)});
    }
    // peer: the packet's sprite is a listed player. monster: it is a monster.
    // {} when ignored, else the posture with the sprite kind.
    Dictionary posture(int64_t command,const Dictionary& packet,int64_t leader,bool peer,bool monster) const {
        const auto row=object(packet);
        state::Character character;
        character.role.set(1,leader);
        state::Population population;
        const int64_t id=packet.get(1,0);
        if (peer && id!=leader) {
            auto record=std::make_shared<state::Entity>();
            record->set(1,id);
            character.peers.emplace(id,record);
        }
        if (monster) population.monsters.emplace(id,std::make_shared<state::Entity>());
        auto value=state::posture(int(command),row,character,population);
        Dictionary result;
        if (!value) return result;
        result["id"]=value->id;
        result["point"]=Vector2(value->x,value->y);
        result["direction"]=value->direction;
        result["action"]=value->action;
        result["flight"]=value->flight;
        result["blink"]=value->blink;
        result["monster"]=value->monster;
        result["duration"]=value->duration;
        return result;
    }
    // [[x, y, size, seconds]] for the marks worth drawing.
    Array marks(const Dictionary& list) const {
        Array result;
        for (auto& mark:state::marks(object(list)))
            result.append(Array::make(mark.x,mark.y,mark.size,mark.seconds));
        return result;
    }
    // [command, text] or [] for an unknown action.
    Array lookup(const String& action,int64_t role,const String& name,int64_t type,int64_t page) const {
        std::u32string units;
        for (int i=0; i<name.length(); ++i) units.push_back(char32_t(name.unicode_at(i)));
        auto query=state::lookup(utf8(action),role,units,type,page);
        return query ? Array::make(query->first,text(query->second)) : Array();
    }
    bool people(int64_t command,const Dictionary& row) const { return state::people(int(command),object(row)); }
    // Map points carried by a decoded packet.
    Array positions(const String& name,const Dictionary& row) const {
        Array result;
        for (auto [x,y]:state::positions(utf8(name),object(row))) result.append(Vector2(x,y));
        return result;
    }
    Vector2i reputation(int64_t value) const {
        auto [level,progress]=state::reputation(value);
        return {level,progress};
    }
    Variant members(const Dictionary& team) const {
        auto count=state::members(object(team));
        return count ? Variant(int64_t(*count)) : Variant();
    }
    String creator(const Dictionary& item) const { return text(state::creator(object(item))); }
    int64_t skill_level(int64_t level,int64_t bonus) const {
        ktmcore::gameplay::Learned row;
        row.level=int(level);
        row.bonus=int(bonus);
        return row.effective();
    }
    bool skill_cooling(int64_t start,int64_t cooldown,int64_t now) const {
        const ktmcore::gameplay::Learned row{1,1,0,start,cooldown,true};
        return ktmcore::gameplay::cooling(std::span(&row,1),1,now);
    }
};

// Shortcut bar (30) and aura (31) uploads wait one second after the last change.
class KtmHotkeys : public RefCounted {
    GDCLASS(KtmHotkeys,RefCounted)
    state::Hotkeys hotkeys;
    state::Entity role;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("clear"),&KtmHotkeys::clear);
        ClassDB::bind_method(D_METHOD("change","keys","aura","now"),&KtmHotkeys::change);
        ClassDB::bind_method(D_METHOD("due","keys","aura","now"),&KtmHotkeys::due);
        ClassDB::bind_method(D_METHOD("toggle","aura"),&KtmHotkeys::toggle);
    }
    static std::optional<std::string> optional(const Variant& value) {
        if (value.get_type()!=Variant::STRING) return {};
        return utf8(value);
    }
    void load(const Variant& keys,const Variant& aura) {
        role=state::Entity{};
        if (auto text=optional(keys)) role.fields.push_back({30,{*text}});
        if (auto text=optional(aura)) role.fields.push_back({31,{*text}});
    }
public:
    void clear() { hotkeys=state::Hotkeys{}; }
    // keys and aura: the changed texts, or null when unchanged.
    void change(const Variant& keys,const Variant& aura,int64_t now) {
        hotkeys.change(role,optional(keys),optional(aura),now);
    }
    // keys and aura: the role's current texts. [[command, text]] now due.
    Array due(const Variant& keys,const Variant& aura,int64_t now) {
        load(keys,aura);
        Array result;
        for (auto& [command,value]:hotkeys.due(role,now)) result.append(Array::make(command,text(value)));
        return result;
    }
    // [45003, new aura text] or [] when the aura is not a valid toggle.
    Array toggle(const Variant& aura) {
        load(Variant(),aura);
        auto value=state::Hotkeys::toggle(role);
        return value ? Array::make(value->first,text(value->second)) : Array();
    }
};
} // namespace

void register_scene_events() {
    ClassDB::register_class<KtmSceneEvents>();
    ClassDB::register_class<KtmHotkeys>();
}
