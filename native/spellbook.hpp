#pragma once
#include <godot_cpp/classes/object.hpp>
#include <ktmcore/gameplay/skill_text.hpp>

// The spell book a KtmSpellBook holds, or null when the value is not one.
const ktmcore::gameplay::Spells* spells_from(const godot::Variant& value);

// The automatic cast conditions loaded with the same book, or null.
const std::unordered_map<int,ktmcore::gameplay::Trigger>* triggers_from(const godot::Variant& value);
