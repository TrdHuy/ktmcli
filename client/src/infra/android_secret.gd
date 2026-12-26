extends RefCounted

# AES-256-GCM with a key that Android Keystore generates and never exports.
# A copied application folder or a backup therefore stays unreadable.
const PROVIDER := "AndroidKeyStore"
const ALIAS := "ktm_account"
const CIPHER := "AES/GCM/NoPadding"
const ENCRYPT := 1
const DECRYPT := 2
const PURPOSES := 3
const TAG_BITS := 128
const IV_LENGTH := 12

static func available() -> bool:
	return OS.get_name()=="Android" and Engine.has_singleton("JavaClassWrapper")

static func java(name:String):
	return Engine.get_singleton("JavaClassWrapper").wrap(name)

static func key(create:bool):
	var store = java("java.security.KeyStore").getInstance(PROVIDER)
	if not store:
		return null
	store.load(null)
	if store.containsAlias(ALIAS):
		# The bridge returns null for getKey(String, char[]), so read the entry.
		var entry = store.getEntry(ALIAS,null)
		return entry.getSecretKey() if entry else null
	if not create:
		return null
	var builder := "KeyGenParameterSpec$Builder"
	var spec = java("android.security.keystore."+builder).call(builder,ALIAS,PURPOSES)
	if not spec:
		return null
	spec = spec.setBlockModes(PackedStringArray(["GCM"])).setEncryptionPaddings(PackedStringArray(["NoPadding"])).setKeySize(256).build()
	var generator = java("javax.crypto.KeyGenerator").getInstance("AES",PROVIDER)
	if not spec or not generator:
		return null
	generator.init(spec)
	return generator.generateKey()

static func seal(plain:PackedByteArray) -> PackedByteArray:
	var secret = key(true)
	var cipher = java("javax.crypto.Cipher").getInstance(CIPHER)
	if not secret or not cipher:
		return []
	cipher.init(ENCRYPT,secret)
	var iv = cipher.getIV()
	var body = cipher.doFinal(plain)
	if not iv is PackedByteArray or iv.size()!=IV_LENGTH or not body is PackedByteArray or body.size()!=plain.size()+TAG_BITS/8:
		return []
	return iv+body

static func open(sealed:PackedByteArray) -> PackedByteArray:
	if sealed.size()<=IV_LENGTH+TAG_BITS/8:
		return []
	var secret = key(false)
	var cipher = java("javax.crypto.Cipher").getInstance(CIPHER)
	if not secret or not cipher:
		return []
	var spec = java("javax.crypto.spec.GCMParameterSpec").GCMParameterSpec(TAG_BITS,sealed.slice(0,IV_LENGTH))
	cipher.init(DECRYPT,secret,spec)
	var plain = cipher.doFinal(sealed.slice(IV_LENGTH))
	return plain if plain is PackedByteArray else PackedByteArray()

static func forget():
	var store = java("java.security.KeyStore").getInstance(PROVIDER)
	if store:
		store.load(null)
		store.deleteEntry(ALIAS)
