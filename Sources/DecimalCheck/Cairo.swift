import DecimalCore

struct Cairo {
  static let operations: [String: StandardOperation] = [
    "d128+": .addition,
    "d128-": .subtraction,
    "d128*": .multiplication,
    "d128/": .division,
    "d128*+": .fusedMultiplyAdd,
    "d128*-": .fusedMultiplySubtract,
    "d128V": .squareRoot,
  ]

  static let rounding: [String: FloatingPointRoundingRule] = [
    "=0": .toNearestOrEven,
    "h>": .toNearestOrAwayFromZero,
    "0": .towardZero,
    "<": .down,
    ">": .up,
  ]

  static let flags: [UInt8: DecimalFloatingPointStatusFlags] = [
    UInt8(ascii: "i"): .invalid,
    UInt8(ascii: "z"): .divisionByZero,
    UInt8(ascii: "o"): .overflow,
    UInt8(ascii: "u"): .underflow,
    UInt8(ascii: "x"): .inexact,
  ]

  mutating func visit(_ text: String) -> Outcome? {
    let words = text.utf8
      .split { $0 == UInt8(ascii: " ") || (9...13).contains($0) }
      .map { String(decoding: $0, as: UTF8.self) }
    guard let first = words.first else { return nil }
    guard let operation = Self.operations[first] else {
      return .sourceError("Unknown 'cairo' suite operation")
    }
    guard let mode =
      words.dropFirst().first, let rounding = Self.rounding[mode] else
    {
      return .sourceError("Missing or unexpected rounding mode")
    }

    let count = arity(operation)
    let arrow = count + 2
    guard words.count > arrow + 1, words[arrow] == "->" else {
      return .sourceError("Unexpected operand count or missing result")
    }
    guard words.count <= arrow + 3 else {
      return .sourceError("Unexpected extra fields")
    }
    var expectedFlags: DecimalFloatingPointStatusFlags = []
    if words.count == arrow + 3 {
      for byte in words[arrow + 2].utf8 {
        guard let flag = Self.flags[byte] else {
          return .sourceError("Unknown status flag")
        }
        expectedFlags.insert(flag)
      }
    }

    let operands = words[2..<arrow].compactMap {
      decimal($0, rounding: rounding)
    }
    guard operands.count == count else {
      return .sourceError("An operand was rejected")
    }
    let x = operands[0]
    let y = count < 2 ? nil : operands[1]
    let z = count < 3 ? nil : operands[2]
    var flags: DecimalFloatingPointStatusFlags = []
    guard let value =
      evaluate(operation, (x, y, z), rounding: rounding, &flags) as? Decimal128
    else {
      preconditionFailure("Cairo arithmetic must produce a Decimal128")
    }
    guard matches(value, words[arrow + 1]), flags == expectedFlags else {
      return .mismatch(
        actual: value, actualFlags: flags, expectedFlags: expectedFlags)
    }
    return .passed
  }

  // Cairo writes a finite decimal as a signed coefficient and a power of ten.
  private func finiteParts(
    _ token: String
  ) -> (sign: FloatingPointSign, coefficient: Substring, exponent: Substring)? {
    let codeUnits = token.utf8
    let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
    guard
      let sign = codeUnits.first,
      sign == UInt8(ascii: "+") || sign == UInt8(ascii: "-"),
      let e = codeUnits.firstIndex(of: UInt8(ascii: "E"))
    else { return nil }
    let coefficient = codeUnits[..<e].dropFirst()
    let exponent = codeUnits[e...].dropFirst()
    let hasSign =
      exponent.first == UInt8(ascii: "+") || exponent.first == UInt8(ascii: "-")
    let magnitude = exponent.dropFirst(hasSign ? 1 : 0)
    guard
      !coefficient.isEmpty && coefficient.allSatisfy(digits.contains) &&
      !magnitude.isEmpty && magnitude.allSatisfy(digits.contains)
    else { return nil }
    return (
      sign == UInt8(ascii: "-") ? .minus : .plus,
      token[coefficient.startIndex..<e], token[exponent.startIndex...])
  }

  private func decimal(
    _ token: String,
    rounding rule: FloatingPointRoundingRule
  ) -> Decimal128? {
    switch token {
    case "Q": return .nan
    case "S": return .signalingNaN
    case "+Inf": return .infinity
    case "-Inf": return -.infinity
    default:
      guard finiteParts(token) != nil else { return nil }
      return Decimal128(token, rounding: rule)
    }
  }

  private func matches(_ value: Decimal128, _ expected: String) -> Bool {
    guard value.isCanonical else { return false }
    if value.isNaN {
      return expected == "Q" && !value.isSignalingNaN
    }
    if value.isInfinite {
      return expected == (value.sign == .minus ? "-Inf" : "+Inf")
    }
    guard
      let parts = finiteParts(expected),
      let exponent = Int(parts.exponent),
      let coefficient = UInt128(parts.coefficient)
    else { return false }
    return value.sign == parts.sign
      && Int(value.exponentBitPattern) - 6176 == exponent
      && value.significandBitPattern == coefficient
  }
}
