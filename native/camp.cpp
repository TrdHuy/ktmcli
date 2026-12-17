#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <ktmcore/state/camp.hpp>

// Auto camp (team invites, wine, wood gathering) and the walk to a drop.
// Gathering points are passed as [id, token, resource, x, y]; the host gives a
// new token when a point is replaced under the same id, so the core can tell
// a new lifetime from the one it already tried.
namespace {
using namespace godot;
namespace state = ktmcore::state;

state::Position position(const Vector2& point) { return {float(point.x),float(point.y)}; }

class KtmCamp : public RefCounted {
    GDCLASS(KtmCamp,RefCounted)
    state::Camp camp;
    std::map<int64_t,state::Record> lifetimes;
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("reset","fight"),&KtmCamp::reset);
        ClassDB::bind_method(D_METHOD("stop"),&KtmCamp::stop);
        ClassDB::bind_method(D_METHOD("busy"),&KtmCamp::busy);
        ClassDB::bind_method(D_METHOD("target"),&KtmCamp::target);
        ClassDB::bind_method(D_METHOD("showing"),&KtmCamp::showing);
        ClassDB::bind_method(D_METHOD("support","now","context"),&KtmCamp::support);
        ClassDB::bind_method(D_METHOD("choose","now","hero","points"),&KtmCamp::choose);
        ClassDB::bind_method(D_METHOD("tick","now","enabled","idle","progress","hero","points","approaching"),&KtmCamp::tick);
    }
    state::FieldObjects objects(const Array& rows) {
        state::FieldObjects points;
        std::map<int64_t,state::Record> seen;
        for (int i=0; i<rows.size(); ++i) {
            const Array row=rows[i];
            const int64_t id=row[0],token=row[1];
            auto& record=seen[token];
            if (auto it=lifetimes.find(token); it!=lifetimes.end()) record=it->second;
            if (!record) record=std::make_shared<state::Entity>();
            record->set(2,int64_t(row[2]));
            record->set(4,int64_t(row[3]));
            record->set(5,int64_t(row[4]));
            if (points.live.emplace(id,record).second) points.order.push_back(id);
        }
        lifetimes.swap(seen);
        return points;
    }
public:
    void reset(int64_t fight) { camp.reset(fight); }
    void stop() { camp.stop(); }
    bool busy() const { return camp.busy(); }
    int64_t target() const { return camp.target; }
    bool showing() const { return camp.showing(); }
    // context: {invite, wine, buffed, zone, group, group_size, nearby: [[id, team]],
    //  goods: [[id, count, detail, kind]] or null}. {invites, wine (id or -1), missing}
    Dictionary support(int64_t now,const Dictionary& ctx) {
        state::CampContext info;
        info.invite=ctx.get("invite",false);
        info.wine=ctx.get("wine",false);
        info.buffed=ctx.get("buffed",false);
        info.zone=ctx.get("zone",false);
        info.group=int64_t(ctx.get("group",-1));
        info.group_size=int64_t(ctx.get("group_size",0));
        const Array nearby=ctx.get("nearby",Array());
        for (int i=0; i<nearby.size(); ++i) {
            const Array row=nearby[i];
            info.nearby.emplace_back(int64_t(row[0]),int64_t(row[1]));
        }
        const Variant goods=ctx.get("goods",Variant());
        if (goods.get_type()==Variant::ARRAY) {
            info.goods.emplace();
            const Array rows=goods;
            for (int i=0; i<rows.size(); ++i) {
                const Array row=rows[i];
                info.goods->push_back({int64_t(row[0]),int64_t(row[1]),int64_t(row[2]),int64_t(row[3])});
            }
        }
        auto out=camp.support(now,info);
        Array invites;
        for (auto id:out.invites) invites.append(id);
        Dictionary result;
        result["invites"]=invites;
        result["wine"]=out.wine ? *out.wine : int64_t(-1);
        result["missing"]=out.missing;
        return result;
    }
    int64_t choose(int64_t now,const Vector2& hero,const Array& rows) {
        return camp.choose(now,position(hero),objects(rows));
    }
    // 0 none, 1 start, 2 approach, 3 restart
    int64_t tick(int64_t now,bool enabled,bool idle,bool progress,const Vector2& hero,const Array& rows,bool approaching) {
        return int64_t(camp.tick(now,enabled,idle,progress,position(hero),objects(rows),approaching));
    }
};

class KtmLoot : public RefCounted {
    GDCLASS(KtmLoot,RefCounted)
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("blocked_until","selected","now"),&KtmLoot::blocked_until);
        ClassDB::bind_method(D_METHOD("order","row","hero","walkable"),&KtmLoot::order);
    }
public:
    // The pause after choosing a drop, or -1 when nothing was chosen.
    int64_t blocked_until(int64_t selected,int64_t now) const {
        state::Loot loot;
        loot.selected(selected,now);
        return selected>=0 ? loot.blocked_until : int64_t(-1);
    }
    // row: [drop id, goods id, x, y]. {take, goods} | {walk} | {warning: true} | {}
    Dictionary order(const Array& row,const Vector2& hero,const Callable& walkable) const {
        state::Loot loot;
        state::Record drop;
        if (!row.is_empty()) {
            drop=std::make_shared<state::Entity>();
            drop->set(2,int64_t(row[0]));
            drop->set(5,int64_t(row[1]));
            drop->set(3,int64_t(row[2]));
            drop->set(4,int64_t(row[3]));
        }
        auto plan=loot.order(drop,position(hero),[&](state::Position goal) {
            // No terrain: a take needs none, and nothing is reachable.
            return walkable.is_valid() && bool(walkable.call(Vector2(goal.x,goal.y)));
        });
        Dictionary result;
        if (plan.take) { result["take"]=*plan.take; result["goods"]=*plan.goods; }
        if (plan.walk) result["walk"]=Vector2(plan.walk->x,plan.walk->y);
        if (plan.warning) result["warning"]=true;
        return result;
    }
};
} // namespace

void register_camp() {
    ClassDB::register_class<KtmCamp>();
    ClassDB::register_class<KtmLoot>();
}
