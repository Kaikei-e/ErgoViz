///|
/// Computes the standard Base64-encoded SHA-256 digest of `data`.
pub fn sha256_base64(data : Bytes) -> String {
  base64_encode(sha256_bytes(data))
}

///|
/// Encodes `text` as UTF-8 and returns its standard Base64-encoded SHA-256 digest.
pub fn sha256_utf8_base64(text : String) -> String {
  sha256_base64(@utf8.encode(text))
}
