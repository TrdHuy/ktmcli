#pragma once
#include <godot_cpp/classes/object.hpp>
#include <ktmcore/gameplay/spells.hpp>

// The spell book a KtmSpellBook holds, or null when the value is not one.
const ktmcore::gameplay::Spells* spells_from(const godot::Variant& value);
