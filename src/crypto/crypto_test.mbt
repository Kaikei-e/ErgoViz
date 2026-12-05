///|
test "sha256_hex NIST FIPS 180-4 official vectors" {
  assert_eq(
    @crypto.sha256_hex(b""),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(
    @crypto.sha256_hex(b"abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  assert_eq(
    @crypto.sha256_hex(
      b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
    ),
    "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
  )
  assert_eq(
    @crypto.sha256_hex(
      b"abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
    ),
    "cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1",
  )
  inspect(
    @crypto.sha256_hex(b"abc"),
    content="ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
}

///|
test "sha256_bytes exact 32-byte digest values" {
  let empty_digest = @crypto.sha256_bytes(b"")
  assert_eq(empty_digest.length(), 32)
  assert_eq(
    empty_digest, b"\xe3\xb0\xc4\x42\x98\xfc\x1c\x14\x9a\xfb\xf4\xc8\x99\x6f\xb9\x24\x27\xae\x41\xe4\x64\x9b\x93\x4c\xa4\x95\x99\x1b\x78\x52\xb8\x55",
  )
  let abc_digest = @crypto.sha256_bytes(b"abc")
  assert_eq(abc_digest.length(), 32)
  assert_eq(
    abc_digest, b"\xba\x78\x16\xbf\x8f\x01\xcf\xea\x41\x41\x40\xde\x5d\xae\x22\x23\xb0\x03\x61\xa3\x96\x17\x7a\x9c\xb4\x10\xff\x61\xf2\x00\x15\xad",
  )
}

///|
test "sha256_hex block padding length boundaries" {
  assert_eq(
    @crypto.sha256_hex(Bytes::make(1, b'a')),
    "ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(54, b'a')),
    "a3f01b6939256127582ac8ae9fb47a382a244680806a3f613a118851c1ca1d47",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(55, b'a')),
    "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(56, b'a')),
    "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(57, b'a')),
    "f13b2d724659eb3bf47f2dd6af1accc87b81f09f59f2b75e5c0bed6589dfe8c6",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(63, b'a')),
    "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(64, b'a')),
    "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(65, b'a')),
    "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(119, b'a')),
    "31eba51c313a5c08226adf18d4a359cfdfd8d2e816b13f4af952f7ea6584dcfb",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(120, b'a')),
    "2f3d335432c70b580af0e8e1b3674a7c020d683aa5f73aaaedfdc55af904c21c",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(127, b'a')),
    "c57e9278af78fa3cab38667bef4ce29d783787a2f731d4e12200270f0c32320a",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(128, b'a')),
    "6836cf13bac400e9105071cd6af47084dfacad4e5e302c94bfed24e013afb73e",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(129, b'a')),
    "c12cb024a2e5551cca0e08fce8f1c5e314555cc3fef6329ee994a3db752166ae",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(4096, b'a')),
    "c93eee2d0db02f10acc7460d9576e122dcf8cd53c4bf8dfcae1b3e74ebcfff5a",
  )
}

///|
test "sha256_hex all 256 byte values and large NIST vector" {
  let all_bytes = Bytes::makei(256, fn(i) { i.to_byte() })
  assert_eq(
    @crypto.sha256_hex(all_bytes),
    "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880",
  )
  assert_eq(
    @crypto.sha256_hex(Bytes::make(1000000, b'a')),
    "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0",
  )
}

///|
test "base64_encode RFC 4648 section 10 vectors" {
  assert_eq(@crypto.base64_encode(b""), "")
  assert_eq(@crypto.base64_encode(b"f"), "Zg==")
  assert_eq(@crypto.base64_encode(b"fo"), "Zm8=")
  assert_eq(@crypto.base64_encode(b"foo"), "Zm9v")
  assert_eq(@crypto.base64_encode(b"foob"), "Zm9vYg==")
  assert_eq(@crypto.base64_encode(b"fooba"), "Zm9vYmE=")
  assert_eq(@crypto.base64_encode(b"foobar"), "Zm9vYmFy")
  inspect(@crypto.base64_encode(b"foobar"), content="Zm9vYmFy")
}

///|
test "base64_encode arbitrary binary bytes and full 256-byte range" {
  assert_eq(@crypto.base64_encode(b"\x00"), "AA==")
  assert_eq(@crypto.base64_encode(b"\x00\x00"), "AAA=")
  assert_eq(@crypto.base64_encode(b"\x00\x00\x00"), "AAAA")
  assert_eq(@crypto.base64_encode(b"\xff"), "/w==")
  assert_eq(@crypto.base64_encode(b"\xff\xff"), "//8=")
  assert_eq(@crypto.base64_encode(b"\xff\xff\xff"), "////")
  assert_eq(@crypto.base64_encode(b"\xfb\xef\xbe"), "++++")
  assert_eq(@crypto.base64_encode(b"\x01\x02\x03\x04\x05"), "AQIDBAU=")
  let all_bytes = Bytes::makei(256, fn(i) { i.to_byte() })
  assert_eq(
    @crypto.base64_encode(all_bytes),
    "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8gISIjJCUmJygpKissLS4vMDEyMzQ1Njc4OTo7PD0+P0BBQkNERUZHSElKS0xNTk9QUVJTVFVWV1hZWltcXV5fYGFiY2RlZmdoaWprbG1ub3BxcnN0dXZ3eHl6e3x9fn+AgYKDhIWGh4iJiouMjY6PkJGSk5SVlpeYmZqbnJ2en6ChoqOkpaanqKmqq6ytrq+wsbKztLW2t7i5uru8vb6/wMHCw8TFxsfIycrLzM3Oz9DR0tPU1dbX2Nna29zd3t/g4eLj5OXm5+jp6uvs7e7v8PHy8/T19vf4+fr7/P3+/w==",
  )
}

///|
test "sha256_base64 produces 44-char padded standard base64 digests" {
  let empty_b64 = @crypto.sha256_base64(b"")
  assert_eq(empty_b64.length(), 44)
  assert_true(empty_b64.has_suffix("="))
  assert_eq(empty_b64, "47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=")
  assert_eq(empty_b64, @crypto.base64_encode(@crypto.sha256_bytes(b"")))

  let abc_b64 = @crypto.sha256_base64(b"abc")
  assert_eq(abc_b64.length(), 44)
  assert_true(abc_b64.has_suffix("="))
  assert_eq(abc_b64, "ungWv48Bz+pBQUDeXa4iI7ADYaOWF3qctBD/YfIAFa0=")

  assert_eq(
    @crypto.sha256_base64(Bytes::make(55, b'a')),
    "n0OQ+NMMLdkuyfCVtl4rmumwqSWlJY4kHJ8ekQ9zQxg=",
  )
  assert_eq(
    @crypto.sha256_base64(Bytes::make(56, b'a')),
    "s1Q5pKxvCUi21vnjxq8PX1kM4g8b3nCQ73lwaG7Gc4o=",
  )
  assert_eq(
    @crypto.sha256_base64(Bytes::make(64, b'a')),
    "/+BU/nrgy23GXDr5th1SCfQ5hR20PQulmXM33xVGaOs=",
  )
  assert_eq(
    @crypto.sha256_base64(Bytes::make(65, b'a')),
    "Y1NhxIu56rFBmOduqKt/GkFoXWrWKqkUbTAdTxfrCuA=",
  )
  let all_bytes = Bytes::makei(256, fn(i) { i.to_byte() })
  assert_eq(
    @crypto.sha256_base64(all_bytes),
    "QK/y6dLYki5Hr9RkjmlnSXFYeF+9Hahw5xECZr+USIA=",
  )
}

///|
test "sha256_utf8_base64 uses strict UTF-8 for ASCII, Japanese, emoji, and multi-KB CSS" {
  assert_eq(
    @crypto.sha256_utf8_base64(""),
    "47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=",
  )

  let css_basic = ":root { color-scheme: light dark; }\nbody { margin: 0; font-family: system-ui, sans-serif; }\n"
  let css_basic_hash = @crypto.sha256_utf8_base64(css_basic)
  assert_eq(css_basic_hash, "HXJKp2g52vogB4TAgoyI7Fo/7XKzeW9S1hf4T/dXUHM=")
  assert_eq(css_basic_hash, @crypto.sha256_base64(@utf8.encode(css_basic)))
  assert_not_eq(css_basic_hash, "p44IoecNoRdeTyUrwj0BFVxFfyhGeF2U0p/8VnqKh4Q=")

  let japanese_css = "/* ErgoViz: 認知負荷を低減する静的スタイル */\n.ev-verdict::before { content: \"推奨案\"; }\n"
  let japanese_hash = @crypto.sha256_utf8_base64(japanese_css)
  assert_eq(japanese_hash, "Elz6lnHlLHpkuRgVtIBxi9ZeQbbt4yJhbJPlTvoRzcw=")
  assert_eq(japanese_hash, @crypto.sha256_base64(@utf8.encode(japanese_css)))
  assert_not_eq(japanese_hash, "mOg1XVjdmrGcr6hGyuiIT1UnutkkvRYjaaOpdFkdEnk=")

  let emoji_surrogate = "🧭 ErgoViz 設計判断 ✅ 🚀 𝄞𐐷😀"
  let emoji_hash = @crypto.sha256_utf8_base64(emoji_surrogate)
  assert_eq(emoji_hash, "hZTLDm+obv4wOCgwom6x0yPL/utXemcjy816xE1BbEw=")
  assert_eq(emoji_hash, @crypto.sha256_base64(@utf8.encode(emoji_surrogate)))
  assert_not_eq(emoji_hash, "HlNka9UmnKFhPxWopWej9KcBniTquZ9XsZhRCDOgzms=")

  let mixed_utf8 = "aéΩ日本語→😀𠮟"
  assert_eq(
    @crypto.sha256_utf8_base64(mixed_utf8),
    "IiMgPQ90HJUMKbj/lpCnWDG5fy30yCYEc5WzppVrm1A=",
  )

  let css_chunk = ".ev-card { padding: 1rem; border: 1px solid currentColor; }\n"
  let sb = StringBuilder(capacity=4800)
  for _ in 0..<80 {
    sb.write_string(css_chunk)
  }
  let multi_kb_css = sb.to_string()
  let multi_kb_hash = @crypto.sha256_utf8_base64(multi_kb_css)
  assert_eq(multi_kb_hash.length(), 44)
  assert_eq(multi_kb_hash, "rTrqjI2h2K2mGWsGNfFY7k3BtvVjDuTodoZz79UOhbQ=")
  assert_eq(multi_kb_hash, @crypto.sha256_utf8_base64(multi_kb_css))
  inspect(
    "style-src-elem 'sha256-\{multi_kb_hash}'",
    content="style-src-elem 'sha256-rTrqjI2h2K2mGWsGNfFY7k3BtvVjDuTodoZz79UOhbQ='",
  )
}
