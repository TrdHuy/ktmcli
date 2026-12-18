#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <ktmcore/protocol/group_name.hpp>
#include <ktmcore/protocol/result_codes.hpp>
#include <ktmcore/session/transition.hpp>

namespace {
using namespace godot;

// Result names, the guild title rule and the map conversion target.
class KtmProtocol : public RefCounted {
    GDCLASS(KtmProtocol, RefCounted)
    ktmcore::session::Conversion conversion;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("codes"),&KtmProtocol::codes);
        ClassDB::bind_method(D_METHOD("has_word","title"),&KtmProtocol::has_word);
        ClassDB::bind_method(D_METHOD("target","payload","role","has_character"),&KtmProtocol::target);
        ClassDB::bind_static_method("KtmProtocol",D_METHOD("map_reply","body","role"),&KtmProtocol::map_reply);
        ClassDB::bind_method(D_METHOD("waiting"),&KtmProtocol::waiting);
        ClassDB::bind_method(D_METHOD("reset"),&KtmProtocol::reset);
    }
public:
    // {family: {NAME: value}} using the GDScript enum spelling.
    Dictionary codes() const {
        Dictionary result;
        for (const auto& code : ktmcore::protocol::code_names()) {
            const String family = String::utf8(code.family.data(),code.family.size());
            if (!result.has(family)) result[family] = Dictionary{};
            Dictionary names = result[family];
            names[String::utf8(code.name.data(),code.name.size()).to_upper()] = code.value;
        }
        return result;
    }
    bool has_word(const String& title) const {
        const Char32String text = title.utf32();
        return ktmcore::protocol::has_word({reinterpret_cast<const char32_t*>(text.get_data()),
                                            static_cast<size_t>(text.length())});
    }
    Dictionary target(const PackedByteArray& payload,int64_t role,bool has_character) {
        const auto text = payload.get_string_from_utf8();
        const auto bytes = ktmbridge::utf8(text);
        auto destination = conversion.target(bytes,role,has_character);
        Dictionary result;
        if (!destination) return result;
        result["map"] = destination->map;
        result["x"] = destination->x;
        result["y"] = destination->y;
        result["restore"] = destination->restore;
        return result;
    }
    // Decision for one 123 reply. The host clears the scene and its queues.
    static Dictionary map_reply(const PackedByteArray& body,int64_t role) {
        namespace core = ktmcore;
        static const core::serialization::Schema schema{{"scmap_change",{{"int","int","int","int","int","int","int","uint"},{}}}};
        core::session::MapTransition transition;
        core::state::Character actor;
        core::state::Population population;
        core::protocol::Trade trade;
        const auto reply = transition.receive(ktmbridge::view(body),role,actor,population,trade,-1,schema);
        Dictionary result;
        if (reply.malformed) result["malformed"] = true;
        if (reply.malformed || !reply.close_revival) return result;
        result["release"] = !reply.rejection;
        if (reply.rejection) result["rejection"] = Array::make(reply.rejection->first,reply.rejection->second);
        if (reply.error) result["error"] = *reply.error;
        if (reply.transfer) {
            Array scene;
            for (int key=12;key<=15;++key) scene.append(actor.role.number(key));
            result["scene"] = scene;
        }
        return result;
    }
    bool waiting() const { return conversion.waiting(); }
    void reset() { conversion.reset(); }
};
}
void register_protocol() { ClassDB::register_class<KtmProtocol>(); }
