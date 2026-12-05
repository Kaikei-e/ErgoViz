///|
fn assert_sorted_disjoint(table : FixedArray[(Int32, Int32)]) -> Unit raise {
  assert_true(table.length() > 0)
  for i = 0; i < table.length(); i = i + 1 {
    let (lo, hi) = table[i]
    assert_true(lo <= hi)
    if i > 0 {
      let (_, prev_hi) = table[i - 1]
      assert_true(prev_hi < lo)
    }
  }
}

///|
test "uax11 lookup tables are strictly sorted and disjoint" {
  assert_sorted_disjoint(zero_width_ranges)
  assert_sorted_disjoint(wide_ranges)
  assert_sorted_disjoint(ambiguous_ranges)
}

///|
test "in_ranges handles boundaries cleanly" {
  let table : FixedArray[(Int32, Int32)] = [(10, 20), (30, 30), (40, 50)]
  assert_false(in_ranges(9, table))
  assert_true(in_ranges(10, table))
  assert_true(in_ranges(15, table))
  assert_true(in_ranges(20, table))
  assert_false(in_ranges(21, table))
  assert_false(in_ranges(29, table))
  assert_true(in_ranges(30, table))
  assert_false(in_ranges(31, table))
  assert_true(in_ranges(40, table))
  assert_true(in_ranges(50, table))
  assert_false(in_ranges(51, table))
}
