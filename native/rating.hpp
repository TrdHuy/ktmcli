#pragma once
#include <ktmcore/gameplay/rating.hpp>
#include <godot_cpp/variant/dictionary.hpp>

// An item table row as the rating reads it.
ktmcore::gameplay::ItemSpec ktm_item_spec(const godot::Dictionary& item);

// The rating a KtmRating holds, or null when the value is not one.
const ktmcore::gameplay::Rating* rating_from(const godot::Variant& value);
