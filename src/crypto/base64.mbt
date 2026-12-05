///|
/// RFC 4648 Section 4 standard Base64 alphabet.
let base64_alphabet : FixedArray[Char] = [
  'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P',
  'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z', 'a', 'b', 'c', 'd', 'e', 'f',
  'g', 'h', 'i', 'j', 'k', 'l', 'm', 'n', 'o', 'p', 'q', 'r', 's', 't', 'u', 'v',
  'w', 'x', 'y', 'z', '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '+', '/',
]

///|
/// Encodes `data` using RFC 4648 standard Base64 with `=` padding.
pub fn base64_encode(data : Bytes) -> String {
  let len = data.length()
  if len == 0 {
    return ""
  }
  let out_len = len / 3 * 4 + (if len % 3 == 0 { 0 } else { 4 })
  let sb = StringBuilder(capacity=out_len)
  let mut i = 0
  while len - i >= 3 {
    let b0 = data[i].to_int()
    let b1 = data[i + 1].to_int()
    let b2 = data[i + 2].to_int()
    let triple = (b0 << 16) | (b1 << 8) | b2
    sb.write_char(base64_alphabet[(triple >> 18) & 0x3f])
    sb.write_char(base64_alphabet[(triple >> 12) & 0x3f])
    sb.write_char(base64_alphabet[(triple >> 6) & 0x3f])
    sb.write_char(base64_alphabet[triple & 0x3f])
    i += 3
  }
  let rem = len - i
  if rem == 1 {
    let b0 = data[i].to_int()
    sb.write_char(base64_alphabet[(b0 >> 2) & 0x3f])
    sb.write_char(base64_alphabet[(b0 << 4) & 0x3f])
    sb.write_char('=')
    sb.write_char('=')
  } else if rem == 2 {
    let b0 = data[i].to_int()
    let b1 = data[i + 1].to_int()
    sb.write_char(base64_alphabet[(b0 >> 2) & 0x3f])
    sb.write_char(base64_alphabet[((b0 << 4) | (b1 >> 4)) & 0x3f])
    sb.write_char(base64_alphabet[(b1 << 2) & 0x3f])
    sb.write_char('=')
  }
  sb.to_string()
}
