///|
test "dedup_sort_strings uses Unicode scalar lexicographical order instead of shortlex" {
  // Shortlex String::compare would put "2" before "10"; scalar lex puts "10" before "2".
  // UTF-16 code unit order would put U+1F680 (0xD83D 0xDE80) before U+FF01 (0xFF01);
  // Unicode scalar order puts U+FF01 ("！") before U+1F680 ("🚀").
  let sorted = dedup_sort_strings([
    "🚀", "2", "10", "！", "10", "2", "000001",
  ])
  assert_eq(sorted, ["000001", "10", "2", "！", "🚀"])
}
