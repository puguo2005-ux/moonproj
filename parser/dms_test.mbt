///|
test "format_dms and parse_dms round-trip across formats" {
  let s_lat = @parser.format_dms(39.9093, true, precision=2)
  assert_eq(s_lat, "39°54'33.48\"N")
  let s_lon = @parser.format_dms(-73.9857, false, precision=2)
  assert_eq(s_lon, "73°59'08.52\"W")

  let p1 = @parser.parse_dms(s_lat)
  assert_true((p1 - 39.9093).abs() < 1.0e-5)
  let p2 = @parser.parse_dms(s_lon)
  assert_true((p2 - -73.9857).abs() < 1.0e-5)

  // Alternative notations: d/m/s, colons, South hemisphere, plain decimal
  let p3 = @parser.parse_dms("116d 23m 50.64s E")
  assert_true((p3 - 116.3974).abs() < 1.0e-5)
  let p4 = @parser.parse_dms("33°52'07.68\"S")
  assert_true((p4 - -33.8688).abs() < 1.0e-5)
  let p5 = @parser.parse_dms("-122.4194")
  assert_true((p5 - -122.4194).abs() < 1.0e-9)

  // Rounding carry near 60 seconds
  let carry = @parser.format_dms(40.0 - 1.0e-7, true, precision=2)
  assert_eq(carry, "40°00'00.00\"N")
}
