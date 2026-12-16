#include <ktmcore/serialization/digest.hpp>
#include <ktmcore/version.hpp>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

void register_framing();
void register_protobuf();

namespace {
class KtmCoreBridge : public godot::RefCounted {
    GDCLASS(KtmCoreBridge, godot::RefCounted)

protected:
    static void _bind_methods() {
        godot::ClassDB::bind_method(godot::D_METHOD("legacy_md5", "text"), &KtmCoreBridge::legacy_md5);
        godot::ClassDB::bind_method(godot::D_METHOD("api_version"), &KtmCoreBridge::api_version);
    }

public:
    godot::String legacy_md5(const godot::String& text) const {
        const auto bytes = text.utf8();
        return ktmcore::serialization::legacy_md5(
            {bytes.get_data(), static_cast<std::size_t>(bytes.length())}).c_str();
    }

    std::int64_t api_version() const {
        return ktmcore::api_version();
    }
};

void initialize(godot::ModuleInitializationLevel level) {
    if (level == godot::MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(KtmCoreBridge);
        register_framing();
        register_protobuf();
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
