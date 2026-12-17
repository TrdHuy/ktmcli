#include "message.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/headers.hpp>

// Wallet captions and the name plate above each role. The host keeps the
// display colours, titles and preferences; the core decides the text,
// samples and anchor points.
namespace {
using namespace godot;
using ktmbridge::utf8;
namespace state = ktmcore::state;

String text(const std::string& value) { return String::utf8(value.c_str()); }
std::optional<state::Gain> gain(int64_t currency) {
    if (currency<0 || currency>3) return {};
    return state::Gain(currency);
}

class KtmHeaders : public RefCounted {
    GDCLASS(KtmHeaders,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("money","value"),&KtmHeaders::money);
        ClassDB::bind_method(D_METHOD("wallet_label","currency","amount"),&KtmHeaders::wallet_label);
        ClassDB::bind_method(D_METHOD("wallet","currency","amount"),&KtmHeaders::wallet);
        ClassDB::bind_method(D_METHOD("percent","current","maximum"),&KtmHeaders::percent);
        ClassDB::bind_method(D_METHOD("mantle","value","levels"),&KtmHeaders::mantle);
        ClassDB::bind_method(D_METHOD("office","rank","levels"),&KtmHeaders::office);
        ClassDB::bind_method(D_METHOD("header","role","point","focus","zoom","flags"),&KtmHeaders::header);
        ClassDB::bind_method(D_METHOD("show_header","leader","record","activation","tracking","sampled"),
                             &KtmHeaders::show_header);
    }
public:
    String money(int64_t value) const { return text(state::money(value)); }
    String wallet_label(int64_t currency,int64_t amount) const {
        auto kind=gain(currency);
        return kind ? text(state::wallet_label(*kind,amount)) : String();
    }
    // [toast text, chat line] or [] for an unknown currency.
    Array wallet(int64_t currency,int64_t amount) const {
        auto kind=gain(currency);
        if (!kind) return {};
        auto notice=state::wallet(*kind,amount);
        return Array::make(text(notice.text),text(notice.chat));
    }
    int64_t percent(int64_t current,int64_t maximum) const { return state::percent(current,maximum); }
    // Index into the host's level table, or -1.
    int64_t mantle(int64_t value,const PackedFloat64Array& levels) const {
        std::vector<double> values(levels.ptr(),levels.ptr()+levels.size());
        auto index=state::mantle(value,values);
        return index ? int64_t(*index) : -1;
    }
    int64_t office(int64_t rank,const PackedInt64Array& levels) const {
        std::vector<int64_t> values(levels.ptr(),levels.ptr()+levels.size());
        auto index=state::office(rank,values);
        return index ? int64_t(*index) : -1;
    }
    // role: the wire row (2 name, 16-19 life and mana, 54 mounted, 57 title,
    // 58 guild). flags: [leader, show name, show hp, show mp].
    Dictionary header(const Dictionary& role,const Vector2& point,const Vector2& focus,double zoom,
                      const Array& flags) const {
        state::Entity row;
        for (int key:{16,17,18,19}) row.set(key,int64_t(role.get(key,0)));
        row.fields.push_back({54,{bool(role.get(54,false))}});
        for (int key:{2,57,58}) {
            const Variant value=role.get(key,Variant());
            if (value.get_type()==Variant::STRING) row.fields.push_back({key,{utf8(value)}});
        }
        auto plate=state::header(row,{float(point.x),float(point.y)},{float(focus.x),float(focus.y)},float(zoom),
                                 {bool(flags[0]),bool(flags[1]),bool(flags[2]),bool(flags[3])});
        Dictionary result;
        result["name"]=text(plate.name);
        result["title"]=text(plate.title);
        result["guild"]=text(plate.guild);
        result["hp_sample"]=plate.hp_sample;
        result["mp_sample"]=plate.mp_sample;
        result["hp"]=plate.hp;
        result["mp"]=plate.mp;
        result["point"]=Vector2(plate.point.x,plate.point.y);
        result["bubble"]=Vector2(plate.bubble.x,plate.bubble.y);
        return result;
    }
    bool show_header(bool leader,bool record,bool activation,bool tracking,bool sampled) const {
        return state::show_header(leader,record,activation,tracking,sampled);
    }
};
} // namespace

void register_headers() { ClassDB::register_class<KtmHeaders>(); }
