#include "message.hpp"
#include <ktmcore/gameplay/shells.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
namespace game = ktmcore::gameplay;
using ktmbridge::utf8;
using std::int64_t;

String text(const std::string& value) { return String::utf8(value.data(),int(value.size())); }

Array strings(const auto& values) {
    Array result;
    for (auto& value : values) result.append(text(value));
    return result;
}

// Item names by template id: {id: name}.
game::BagCatalog names(const Dictionary& source) {
    game::BagCatalog result;
    const Array keys = source.keys();
    for (int i = 0; i < keys.size(); ++i) result[int64_t(keys[i])].name = utf8(String(source[keys[i]]));
    return result;
}

std::array<bool,4> flags(const Variant& value) {
    std::array<bool,4> result{};
    if (value.get_type() != Variant::ARRAY) return result;
    const Array source = value;
    for (int i = 0; i < 4 && i < source.size(); ++i) result[std::size_t(i)] = source[i];
    return result;
}

// A wheel result as the special events driver decodes it.
game::ShellResult result(const Dictionary& data) {
    game::ShellResult value;
    value.kind = int(int64_t(data.get("kind",-1)));
    value.stage = int(int64_t(data.get("stage",-1)));
    value.position = int(int64_t(data.get("pos",-1)));
    value.bet = int(int64_t(data.get("bet",0)));
    value.count = int(int64_t(data.get("count",0)));
    value.ms = int(int64_t(data.get("ms",0)));
    value.type = int(int64_t(data.get("type",-1)));
    value.success = data.get("success",false);
    value.first = data.get("first",false);
    value.storage = data.get("storage",0);
    value.number = data.get("number",0);
    value.item = data.get("item",0);
    value.enabled = flags(data.get("enabled",Variant()));
    return value;
}

std::vector<int> numbers(const Variant& value) {
    std::vector<int> result;
    if (value.get_type() != Variant::ARRAY) return result;
    const Array source = value;
    for (int i = 0; i < source.size(); ++i) result.push_back(int(double(source[i])));
    return result;
}

// The wheel table: Cells, ExchangeSeashells, TreasurePosition and BetRates.
game::ShellConfig config(const Dictionary& data) {
    game::ShellConfig value;
    const Array cells = data.get("Cells",Array());
    for (int i = 0; i < cells.size(); ++i) {
        const Dictionary row = cells[i];
        auto& cell = value.cells.emplace_back();
        cell.type = int(double(row.get("Type",-1)));
        cell.name = utf8(String(row.get("Name","")));
        cell.positions = {numbers(row.get("Position_1",Array())),numbers(row.get("Position_2",Array())),
                          numbers(row.get("Position_3",Array()))};
        cell.values = numbers(row.get("ValuesByStage",Array()));
    }
    const Array exchange = data.get("ExchangeSeashells",Array());
    for (int i = 0; i < exchange.size(); ++i) value.exchange.push_back(int(double(Dictionary(exchange[i]).get("Value",0))));
    value.treasure = numbers(data.get("TreasurePosition",Array()));
    const Dictionary rates = data.get("BetRates",Dictionary());
    const Array keys = rates.keys();
    for (int i = 0; i < keys.size(); ++i) {
        const String key = keys[i];
        if (key.begins_with("Bet_")) value.rates[key.substr(4).to_int()] = int(double(rates[keys[i]]));
    }
    return value;
}

// The seashell wheel: bets, turns, the result history and reward labels.
class KtmShells : public RefCounted {
    GDCLASS(KtmShells,RefCounted)
    game::Shells shells;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("item_name","names","id"),&KtmShells::item_name);
        ClassDB::bind_method(D_METHOD("request","action","amount"),&KtmShells::request);
        ClassDB::bind_method(D_METHOD("receive","data","names","already_open"),&KtmShells::receive);
        ClassDB::bind_method(D_METHOD("advance","delta"),&KtmShells::advance);
        ClassDB::bind_method(D_METHOD("reward","config","names"),&KtmShells::reward);
        ClassDB::bind_method(D_METHOD("stages","config","names"),&KtmShells::stages);
        ClassDB::bind_method(D_METHOD("state"),&KtmShells::state);
    }
public:
    String item_name(const Dictionary& source,int64_t id) const { return text(game::Shells::item_name(names(source),id)); }
    // {} or {action, bet}
    Dictionary request(int64_t action,int64_t amount) {
        Dictionary value;
        if (auto intent = shells.request(int(action),int(amount))) {
            value["action"] = intent->action;
            value["bet"] = intent->bet;
        }
        return value;
    }
    void receive(const Dictionary& data,const Dictionary& source,bool already_open) {
        shells.receive(result(data),names(source),already_open);
    }
    bool advance(double delta) { return shells.advance(delta); }
    String reward(const Dictionary& table,const Dictionary& source) const {
        return text(shells.reward(config(table),names(source)));
    }
    Array stages(const Dictionary& table,const Dictionary& source) {
        return strings(shells.stages(config(table),names(source)));
    }
    Dictionary state() const {
        Dictionary value;
        Array enabled;
        for (bool flag : shells.enabled) enabled.append(flag);
        value["enabled"] = enabled;
        value["storage"] = shells.storage;
        value["stage"] = shells.stage;
        value["pos"] = shells.pos;
        value["bet"] = shells.bet;
        value["left"] = shells.left;
        value["cleared"] = shells.cleared;
        value["played"] = shells.played;
        value["interval"] = shells.interval;
        value["elapsed"] = shells.elapsed;
        value["history"] = strings(shells.history);
        value["stage_version"] = shells.stage_version;
        value["shell_name"] = text(shells.shell_name);
        value["stage_labels"] = strings(shells.stage_labels);
        value["warning"] = text(shells.warning);
        return value;
    }
};
} // namespace

void register_shells() { ClassDB::register_class<KtmShells>(); }
