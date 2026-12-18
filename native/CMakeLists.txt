cmake_minimum_required(VERSION 3.22)
project(ktmbridge LANGUAGES CXX)

set(GODOTCPP_API_VERSION "4.7" CACHE STRING "")
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_SOURCE_DIR}/build_profile.json" CACHE FILEPATH "")
set(GODOTCPP_TARGET template_release CACHE STRING "")
add_subdirectory(../external/ktmcore ktmcore)
add_subdirectory(../external/godot-cpp godot-cpp)

if(IOS)
    set(bridge_type STATIC)
else()
    set(bridge_type SHARED)
endif()
add_library(ktmbridge ${bridge_type}
    extension.cpp roles.cpp session.cpp queues.cpp headers.cpp relations.cpp scene_events.cpp character.cpp bag.cpp scene_objects.cpp crowd.cpp camp.cpp effect_state.cpp hits.cpp supplies.cpp spellbook.cpp combat_run.cpp interactions.cpp quest_trace.cpp submission.cpp bag_grid.cpp conversions.cpp merchant.cpp effects.cpp shells.cpp item_details.cpp protocol.cpp trade.cpp storage.cpp stalls.cpp shop.cpp orders.cpp entry.cpp world_login.cpp server_switch.cpp skill_support.cpp skill_tree.cpp rating.cpp inspection.cpp travel.cpp spatial.cpp tasks.cpp commerce.cpp crafting.cpp forge.cpp battle.cpp draw.cpp calendar.cpp navigation.cpp framing.cpp protobuf.cpp message.cpp envelope.cpp
    transport.cpp timing.cpp requests.cpp activity.cpp combat.cpp inventory.cpp welfare.cpp dialog.cpp population.cpp actor_turns.cpp mail.cpp social.cpp team.cpp groups.cpp)
target_link_libraries(ktmbridge PRIVATE ktmcore::ktmcore godot-cpp)
set_target_properties(ktmbridge PROPERTIES CXX_VISIBILITY_PRESET hidden)

if(IOS)
    # A static bridge archive alone does not carry its transitive dependencies.
    add_custom_command(TARGET ktmbridge POST_BUILD
        COMMAND xcrun libtool -static -o "${CMAKE_CURRENT_BINARY_DIR}/libktmios.a"
            "$<TARGET_FILE:ktmbridge>" "$<TARGET_FILE:ktmcore>" "$<TARGET_FILE:godot-cpp>"
        VERBATIM)
elseif(EMSCRIPTEN)
    set_target_properties(ktmbridge PROPERTIES SUFFIX ".wasm")
    target_link_options(ktmbridge PRIVATE -sSIDE_MODULE=1)
endif()
