#include <ktmcore/version.hpp>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

void register_world_login();
void register_server_switch();
void register_entry();
void register_framing();
void register_navigation();
void register_travel();
void register_roles();
void register_session();
void register_queues();
void register_headers();
void register_relations();
void register_scene_events();
void register_character();
void register_bag();
void register_scene_objects();
void register_crowd();
void register_camp();
void register_effect_state();
void register_hits();
void register_supplies();
void register_spellbook();
void register_combat_run();
void register_interactions();
void register_quest_trace();
void register_submission();
void register_bag_grid();
void register_conversions();
void register_merchant();
void register_effects();
void register_shells();
void register_item_details();
void register_protocol();
void register_trade();
void register_storage();
void register_stalls();
void register_shop();
void register_orders();
void register_spatial();
void register_tasks();
void register_commerce();
void register_crafting();
void register_forge();
void register_battle();
void register_draw();
void register_calendar();
void register_skill_support();
void register_skill_tree();
void register_rating();
void register_inspection();
void register_protobuf();
void register_envelope();
void register_transport();
void register_timing();
void register_requests();
void register_activity();
void register_combat();
void register_inventory();
void register_welfare();
void register_dialog();
void register_population();
void register_actor_turns();
void register_mail();
void register_social();
void register_team();
void register_groups();

namespace {
class KtmCoreBridge : public godot::RefCounted {
    GDCLASS(KtmCoreBridge, godot::RefCounted)

protected:
    static void _bind_methods() {
        godot::ClassDB::bind_method(godot::D_METHOD("api_version"), &KtmCoreBridge::api_version);
    }

public:
    std::int64_t api_version() const {
        return ktmcore::api_version();
    }
};

void initialize(godot::ModuleInitializationLevel level) {
    if (level == godot::MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(KtmCoreBridge);
        register_world_login();
        register_server_switch();
        register_entry();
        register_framing();
        register_navigation();
        register_travel();
        register_roles();
        register_session();
        register_queues();
        register_headers();
        register_relations();
        register_scene_events();
        register_character();
        register_bag();
        register_scene_objects();
        register_crowd();
        register_camp();
        register_effect_state();
        register_hits();
        register_supplies();
        register_spellbook();
        register_combat_run();
        register_interactions();
        register_quest_trace();
        register_submission();
        register_bag_grid();
        register_conversions();
        register_merchant();
        register_effects();
        register_shells();
        register_item_details();
        register_protocol();
        register_trade();
        register_storage();
        register_stalls();
        register_shop();
        register_orders();
        register_spatial();
        register_tasks();
        register_commerce();
        register_crafting();
        register_forge();
        register_battle();
        register_draw();
        register_calendar();
        register_skill_support();
        register_skill_tree();
        register_rating();
        register_inspection();
        register_protobuf();
        register_envelope();
        register_transport();
        register_timing();
        register_requests();
        register_activity();
        register_combat();
        register_inventory();
        register_welfare();
        register_dialog();
        register_population();
        register_actor_turns();
        register_mail();
        register_social();
        register_team();
        register_groups();
    }
}
} // namespace

extern "C" GDExtensionBool GDE_EXPORT ktmcore_init(
    GDExtensionInterfaceGetProcAddress get_proc_address,
    GDExtensionClassLibraryPtr library,
    GDExtensionInitialization *initialization) {
    godot::GDExtensionBinding::InitObject binding(get_proc_address, library, initialization);
    binding.register_initializer(initialize);
    binding.set_minimum_library_initialization_level(godot::MODULE_INITIALIZATION_LEVEL_SCENE);
    return binding.init();
}
