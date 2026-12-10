import Testing

@testable import PanopticCore

@Test(
  """
  Input: 1023 KiB in binary units, 999,600 bytes in decimal units, and 9,960 bytes in decimal units. \
  Output: "1.0M", "1.0M" and "10K": never more than four characters. \
  Catches: stepping the unit at 1024 so a binary rate prints "1023K", or rounding into "1000K" or "10.0K", \
  either of which overflows the fixed slot the menu bar reserves and clips the figure.
  """
)
func compactBytesNeverExceedFourCharacters() {
  #expect(formatCompactBytes(1023 * 1024, units: .binary) == "1.0M")
  #expect(formatCompactBytes(999_600, units: .decimal) == "1.0M")
  #expect(formatCompactBytes(9_960, units: .decimal) == "10K")
}
