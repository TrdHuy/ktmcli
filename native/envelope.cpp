#include "message.hpp"
#include <ktmcore/serialization/envelope.hpp>
#include <ktmcore/serialization/legacy.hpp>

#include <godot_cpp/classes/aes_context.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/classes/marshalls.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>

namespace {
using namespace godot;
using namespace ktmbridge;

wire::Bytes copy_bytes(const PackedByteArray& bytes) {
    const auto data = view(bytes);
    return {data.begin(), data.end()};
}

struct GodotPrimitives {
    static wire::Bytes sha1(const wire::Bytes& input) {
        Ref<HashingContext> hash;
        hash.instantiate();
        if (hash->start(HashingContext::HASH_SHA1) != OK || hash->update(pack(input)) != OK) return {};
        return copy_bytes(hash->finish());
    }

    static wire::Bytes aes256_cbc(bool encrypt, const wire::Bytes& input, const wire::Bytes& key,
                                  std::string_view vector) {
        Ref<AESContext> aes;
        aes.instantiate();
        auto mode = encrypt ? AESContext::MODE_CBC_ENCRYPT : AESContext::MODE_CBC_DECRYPT;
        auto secret = pack(key);
        auto status = aes->start(mode, secret, pack({vector.begin(), vector.end()}));
        secret.fill(0);
        if (status != OK) return {};
        auto result = aes->update(pack(input));
        aes->finish();
        return copy_bytes(result);
    }

    static wire::Bytes from_base64(std::span<const std::uint8_t> encoded) {
        auto text = String::utf8(reinterpret_cast<const char*>(encoded.data()), encoded.size());
        return copy_bytes(Marshalls::get_singleton()->base64_to_raw(text));
    }

    static wire::Bytes to_base64(const wire::Bytes& bytes) {
        auto text = utf8(Marshalls::get_singleton()->raw_to_base64(pack(bytes)));
        return {text.begin(), text.end()};
    }
};

using Envelope = wire::LegacyEnvelope<GodotPrimitives>;

// Owns the profile text while the spec views it.
struct Profile {
    std::string table, salt, vector;
    explicit Profile(const Dictionary& spec)
        : table(utf8(spec.get("table", ""))), salt(utf8(spec.get("salt", ""))), vector(utf8(spec.get("vector", ""))) {}
    [[nodiscard]] wire::EnvelopeSpec spec() const { return {table, salt, vector}; }
};

class KtmEnvelope : public RefCounted {
    GDCLASS(KtmEnvelope, RefCounted)

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("encrypt", "plain", "prefix", "spec"), &KtmEnvelope::encrypt);
        ClassDB::bind_method(D_METHOD("decrypt", "frame", "spec"), &KtmEnvelope::decrypt);
        ClassDB::bind_method(D_METHOD("login_configured", "spec", "alphabet"), &KtmEnvelope::login_configured);
        ClassDB::bind_method(D_METHOD("login_prefix", "spec", "alphabet", "samples"), &KtmEnvelope::login_prefix);
        ClassDB::bind_method(D_METHOD("login_encrypt", "plain", "prefix", "spec", "alphabet"), &KtmEnvelope::login_encrypt);
        ClassDB::bind_method(D_METHOD("login_decrypt", "frame", "spec", "alphabet"), &KtmEnvelope::login_decrypt);
    }

public:
    Variant encrypt(const PackedByteArray& plain, const PackedByteArray& prefix,
                    const Dictionary& spec) const {
        auto result = Envelope::encrypt(view(plain), view(prefix),
            {utf8(spec.get("table", "")), utf8(spec.get("salt", "")), utf8(spec.get("vector", ""))});
        return result ? Variant(pack(*result)) : Variant{};
    }

    // Login policy: a 65-symbol table holding the alphabet and a 4 to 7 symbol prefix.
    bool login_configured(const Dictionary& spec, const String& alphabet) const {
        const Profile p(spec);
        return wire::configured(p.spec(), utf8(alphabet));
    }
    // samples are alphabet indices drawn by the host.
    Variant login_prefix(const Dictionary& spec, const String& alphabet, const PackedByteArray& samples) const {
        const Profile p(spec);
        const auto symbols = utf8(alphabet);
        auto result = wire::make_prefix(p.spec(), symbols, view(samples));
        return result ? Variant(pack(*result)) : Variant{};
    }
    Variant login_encrypt(const PackedByteArray& plain, const PackedByteArray& prefix, const Dictionary& spec,
                          const String& alphabet) const {
        const Profile p(spec);
        const auto symbols = utf8(alphabet);
        auto result = wire::LoginEnvelope<GodotPrimitives>::encrypt(view(plain), view(prefix), p.spec(), symbols);
        return result ? Variant(pack(*result)) : Variant{};
    }
    Variant login_decrypt(const PackedByteArray& frame, const Dictionary& spec, const String& alphabet) const {
        const Profile p(spec);
        const auto symbols = utf8(alphabet);
        auto result = wire::LoginEnvelope<GodotPrimitives>::decrypt(view(frame), p.spec(), symbols);
        return result ? Variant(pack(*result)) : Variant{};
    }

    Variant decrypt(const PackedByteArray& frame, const Dictionary& spec) const {
        auto result = Envelope::decrypt(view(frame),
            {utf8(spec.get("table", "")), utf8(spec.get("salt", "")), utf8(spec.get("vector", ""))});
        return result ? Variant(pack(*result)) : Variant{};
    }
};

class KtmResourceBlock : public RefCounted {
    GDCLASS(KtmResourceBlock, RefCounted)

    wire::ResourceBlock block;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("open", "bytes", "mask"), &KtmResourceBlock::open);
        ClassDB::bind_method(D_METHOD("encode"), &KtmResourceBlock::encode);
        ClassDB::bind_method(D_METHOD("step", "budget"), &KtmResourceBlock::step);
        ClassDB::bind_method(D_METHOD("operations"), &KtmResourceBlock::operations);
        ClassDB::bind_method(D_METHOD("bytes"), &KtmResourceBlock::bytes);
    }

public:
    bool open(const PackedByteArray& bytes, const PackedByteArray& mask) {
        return block.open(copy_bytes(bytes), view(mask));
    }

    bool encode() { return block.encode(); }

    int step(std::int64_t budget) {
        if (budget <= 0) return ERR_INVALID_PARAMETER;
        switch (block.step(static_cast<std::size_t>(budget))) {
        case wire::BlockStep::complete: return OK;
        case wire::BlockStep::busy: return ERR_BUSY;
        default: return ERR_INVALID_PARAMETER;
        }
    }

    std::int64_t operations() const { return static_cast<std::int64_t>(block.operations()); }
    PackedByteArray bytes() const { return pack(block.bytes()); }
};
} // namespace

void register_envelope() {
    GDREGISTER_CLASS(KtmEnvelope);
    GDREGISTER_CLASS(KtmResourceBlock);
}
