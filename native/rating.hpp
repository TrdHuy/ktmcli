#pragma once
#include <ktmcore/gameplay/rating.hpp>
#include <godot_cpp/variant/dictionary.hpp>

// An item table row as the rating reads it.
ktmcore::gameplay::ItemSpec ktm_item_spec(const godot::Dictionary& item);
