import DecimalCore

struct Intel {
  // Complete, case-sensitive names from `readtest.in`.
  static let operations: [String: StandardOperation] = [
    "bid128_add": .addition,
    "bid128_sub": .subtraction,
    "bid128_mul": .multiplication,
    "bid128_div": .division,
    "bid128_sqrt": .squareRoot,
    "bid128_fma": .fusedMultiplyAdd,
    "bid128_fmod": .truncatingRemainder,
    "bid128_rem": .remainder,
    "bid128_quantize": .quantize,
    "bid128_quantum": .quantum,
    "bid128_quantexp": .quantumExponent,
    "bid128_llquantexp": .quantumExponent,
    "bid128_nextup": .nextUp,
    "bid128_nextdown": .nextDown,
    "bid128_scalbn": .scaleB,
    "bid128_scalbln": .scaleB,
    "bid128_ldexp": .scaleB,
    "bid128_logb": .logB,
    "bid128_ilogb": .logB,
    "bid128_nearbyint": .roundToIntegral,
    "bid128_round_integral_exact": .roundToIntegralExact,
    "bid128_round_integral_nearest_even": .roundToIntegralTiesToEven,
    "bid128_round_integral_nearest_away": .roundToIntegralTiesToAway,
    "bid128_round_integral_zero": .roundToIntegralTowardZero,
    "bid128_round_integral_positive": .roundToIntegralTowardPositive,
    "bid128_round_integral_negative": .roundToIntegralTowardNegative,
    "bid128_lround": .convertToIntegerTiesToAway,
    "bid128_llround": .convertToIntegerTiesToAway,
    "bid128_from_string": .convertFromDecimalCharacter,
    "bid128_to_string": .convertToDecimalCharacter,
    "binary32_to_bid128": .convertFormat,
    "binary64_to_bid128": .convertFormat,
    "binary80_to_bid128": .convertFormat,
    "binary128_to_bid128": .convertFormat,
    "bid128_to_binary32": .convertFormat,
    "bid128_to_binary64": .convertFormat,
    "bid128_to_binary80": .convertFormat,
    "bid128_to_binary128": .convertFormat,
    "bid_to_dpd128": .encodeDecimal,
    "bid_dpd_to_bid128": .decodeDecimal,
    "bid128_copy": .copy,
    "bid128_abs": .abs,
    "bid128_negate": .negate,
    "bid128_copySign": .copySign,
    "bid128_class": .class,
    "bid128_isSigned": .isSignMinus,
    "bid128_isNormal": .isNormal,
    "bid128_isFinite": .isFinite,
    "bid128_isZero": .isZero,
    "bid128_isSubnormal": .isSubnormal,
    "bid128_isInf": .isInfinite,
    "bid128_isNaN": .isNaN,
    "bid128_isSignaling": .isSignaling,
    "bid128_isCanonical": .isCanonical,
    "bid128_radix": .radix,
    "bid128_sameQuantum": .sameQuantum,
    "bid128_totalOrder": .totalOrder,
    "bid128_totalOrderMag": .totalOrderMag,
    "bid128_quiet_equal": .compareQuietEqual,
    "bid128_quiet_not_equal": .compareQuietNotEqual,
    "bid128_quiet_greater": .compareQuietGreater,
    "bid128_quiet_greater_equal": .compareQuietGreaterEqual,
    "bid128_quiet_less": .compareQuietLess,
    "bid128_quiet_less_equal": .compareQuietLessEqual,
    "bid128_quiet_not_greater": .compareQuietNotGreater,
    "bid128_quiet_not_less": .compareQuietNotLess,
    "bid128_quiet_greater_unordered": .compareQuietGreaterUnordered,
    "bid128_quiet_less_unordered": .compareQuietLessUnordered,
    "bid128_quiet_ordered": .compareQuietOrdered,
    "bid128_quiet_unordered": .compareQuietUnordered,
    "bid128_signaling_greater": .compareSignalingGreater,
    "bid128_signaling_greater_equal": .compareSignalingGreaterEqual,
    "bid128_signaling_less": .compareSignalingLess,
    "bid128_signaling_less_equal": .compareSignalingLessEqual,
    "bid128_signaling_not_greater": .compareSignalingNotGreater,
    "bid128_signaling_not_less": .compareSignalingNotLess,
    "bid128_signaling_greater_unordered": .compareSignalingGreaterUnordered,
    "bid128_signaling_less_unordered": .compareSignalingLessUnordered,
  ]

  typealias IntegerType = any (FixedWidthInteger & Sendable).Type

  static let integerConversions: [String: (StandardOperation, IntegerType)] = {
    let types: [String: IntegerType] = [
      "int8":    Int8.self,
      "int16":   Int16.self,
      "int32":   Int32.self,
      "int64":   Int64.self,
      "uint8":   UInt8.self,
      "uint16":  UInt16.self,
      "uint32":  UInt32.self,
      "uint64":  UInt64.self,
    ]
    let operations: [String: StandardOperation] = [
      "rnint":   .convertToIntegerTiesToEven,
      "rninta":  .convertToIntegerTiesToAway,
      "int":     .convertToIntegerTowardZero,
      "ceil":    .convertToIntegerTowardPositive,
      "floor":   .convertToIntegerTowardNegative,
      "xrnint":  .convertToIntegerExactTiesToEven,
      "xrninta": .convertToIntegerExactTiesToAway,
      "xint":    .convertToIntegerExactTowardZero,
      "xceil":   .convertToIntegerExactTowardPositive,
      "xfloor":  .convertToIntegerExactTowardNegative,
    ]
    var result: [String: (StandardOperation, IntegerType)] = [
      "bid128_from_int32":  (.convertFromInt, Int32.self),
      "bid128_from_int64":  (.convertFromInt, Int64.self),
      "bid128_from_uint32": (.convertFromInt, UInt32.self),
      "bid128_from_uint64": (.convertFromInt, UInt64.self),
    ]
    for (name, type) in types {
      for (suffix, op) in operations {
        result["bid128_to_\(name)_\(suffix)"] = (op, type)
      }
    }
    return result
  }()

  static let exactIntegerOperations: [String: StandardOperation] = [
    "0": .convertToIntegerExactTiesToEven,
    "1": .convertToIntegerExactTowardNegative,
    "2": .convertToIntegerExactTowardPositive,
    "3": .convertToIntegerExactTowardZero,
    "4": .convertToIntegerExactTiesToAway,
  ]

  static let rounding: [String: FloatingPointRoundingRule] = [
    "0": .toNearestOrEven,
    "1": .down,
    "2": .up,
    "3": .towardZero,
    "4": .toNearestOrAwayFromZero,
  ]

  static let flags: [UInt8: DecimalFloatingPointStatusFlags] = [
    0x01: .invalid,
    0x02: [], // Intel's denormal-operand flag.
    0x04: .divisionByZero,
    0x08: .overflow,
    0x10: .underflow,
    0x20: .inexact,
  ]

  static let classifications: [Int: FloatingPointClassification] = [
    0: .signalingNaN,
    1: .quietNaN,
    2: .negativeInfinity,
    3: .negativeNormal,
    4: .negativeSubnormal,
    5: .negativeZero,
    6: .positiveZero,
    7: .positiveSubnormal,
    8: .positiveNormal,
    9: .positiveInfinity,
  ]

  static func binary80BitPattern(_ token: String) -> UInt128? {
    // Some operands have six trailing zero bytes of padding.
    guard let match = token.wholeMatch(
      of: /\[([0-9a-fA-F]{20})(?:0{12})?\]/.matchingSemantics(.unicodeScalar)
    ) else { return nil }
    return UInt128(match.1, radix: 16)
  }

  static func bitPattern<T: FixedWidthInteger & UnsignedInteger>(
    _ token: String,
    as: T.Type = UInt128.self
  ) -> T? {
    guard let match = token.wholeMatch(
      of: /\[([0-9a-fA-F]+)(?:,([0-9a-fA-F]+))?\]/
        .matchingSemantics(.unicodeScalar)
    ) else { return nil }
    if let low = match.2 {
      guard T.bitWidth == 128, match.1.utf8.count == 16, low.utf8.count == 16
      else { return nil }
      return T(match.1 + low, radix: 16)
    }
    guard match.1.utf8.count == T.bitWidth / 4 else { return nil }
    return T(match.1, radix: 16)
  }

  static func integer(
    _ token: String,
    width: Int,
    isSigned: Bool = true
  ) -> Int128? {
    if token.hasPrefix("[") && token.hasSuffix("]") {
      let hex = token.utf8.dropFirst().dropLast()
      guard hex.count <= width / 4 else { return nil }
      let x = Int128(String(decoding: hex, as: UTF8.self), radix: 16) ?? -1
      guard x >= 0 else { return nil }
      return isSigned && x >= (1 << (width - 1))
        ? x - (1 << width)
        : x
    }
    if let hex = token.wholeMatch(
      of: /([+-]?)0x([0-9a-f]+)/.ignoresCase().matchingSemantics(.unicodeScalar)
    ) {
      return Int128(String(hex.1) + hex.2, radix: 16)
    }
    return Int128(token)
  }

  mutating func visit(_ text: String) -> Outcome? {
    let words = text.utf8
      .split { $0 == UInt8(ascii: " ") || (9...13).contains($0) }
      .map { String(decoding: $0, as: UTF8.self) }

    guard
      let name = words.first,
      !name.hasPrefix("--"), !name.hasPrefix("//"), !name.hasPrefix("#")
    else { return nil }

    let mode = words.dropFirst().first ?? ""
    let operation: StandardOperation
    var integerType: Self.IntegerType?
    if let op = Self.operations[name] {
      operation = op
    } else if name == "bid128_lrint" || name == "bid128_llrint" {
      guard let op = Self.exactIntegerOperations[mode] else {
        return .sourceError("Missing or unexpected rounding mode")
      }
      operation = op
    } else if let (op, type) = Self.integerConversions[name] {
      operation = op
      integerType = type
    } else {
      return .skipped
    }
    guard let rounding = Self.rounding[mode] else {
      return .sourceError("Missing or unexpected rounding mode")
    }

    let resultIndex = 2 + arity(operation)
    guard words.count > resultIndex else {
      return .sourceError("Unexpected operand count or missing result")
    }

    let arguments = words[2..<resultIndex]
    let expected = words[resultIndex]
    let conditions = words.dropFirst(resultIndex + 1)
    switch name {
    case "bid128_lrint", "bid128_lround", "bid128_scalbln":
      let size = conditions.dropFirst()
        .prefix { !$0.hasPrefix("--") }
        .first { $0.hasPrefix("longintsize=") }
      switch size {
      case "longintsize=32":
        integerType = Int32.self
      case "longintsize=64":
        integerType = Int64.self
      case nil where name == "bid128_scalbln":
        integerType = CLong.self
      default:
        return .sourceError("Missing or unexpected 'intel' longintsize")
      }
    case "bid128_llrint", "bid128_llround":
      integerType = Int64.self
    default:
      break
    }

    var expectedFlags: DecimalFloatingPointStatusFlags = []
    let raw = conditions.first?.lowercased() ?? ""
    guard let status = UInt8(
      raw.hasPrefix("0x") ? String(raw.dropFirst(2)) : raw,
      radix: 16
    ), (0...63).contains(status) else {
      return .sourceError("Unexpected 'intel' status flags")
    }
    for (mask, flag) in Self.flags where (status & mask) != 0 {
      expectedFlags.insert(flag)
    }

    var flags: DecimalFloatingPointStatusFlags = []
    var checksFlags = checkFlags(operation)
    var operands: [Decimal128] = []
    let actual: Any?
    switch operation {
    case .convertFromInt:
      guard let type = integerType else {
        preconditionFailure("Missing integer source")
      }
      guard
        let n = Self.integer(
          words[2], width: type.bitWidth, isSigned: type.isSigned),
        let value = type.init(exactly: n)
      else {
        return .sourceError("Invalid integer operand")
      }
      actual = Decimal128(value, rounding: rounding, &flags)

    case .convertFromDecimalCharacter:
      actual = Decimal128(words[2], rounding: rounding, &flags)

    case .decodeDecimal:
      guard let pattern = Self.bitPattern(words[2]) else {
        return .sourceError("Invalid bit pattern")
      }
      actual = Decimal128(decimalEncoding: pattern)

    case .convertFormat where name.hasPrefix("binary"):
      let token = words[2]
      let isPattern = token.utf8.first == UInt8(ascii: "[")
      let source: (any BinaryFloatingPoint)?
      switch name {
      case "binary32_to_bid128":
        source = isPattern
          ? Self.bitPattern(token, as: UInt32.self)
              .map(Float.init(bitPattern:))
          : Float(token)
      case "binary64_to_bid128":
        source = isPattern
          ? Self.bitPattern(token, as: UInt64.self)
              .map(Double.init(bitPattern:))
          : Double(token)
      case "binary80_to_bid128":
        source = Self.binary80BitPattern(token)
          .map(MockFloat80.init(bitPattern:))
        // Intel assigns values to unsupported x87 encodings.
        if let source, !source.isCanonical {
          return .skipped
        }
      case "binary128_to_bid128":
        source = Self.bitPattern(token)
          .map(MockFloat128.init(bitPattern:))
      default:
        preconditionFailure("Unexpected binary format")
      }
      guard let source else {
        return .sourceError("Invalid binary operand")
      }
      actual = Decimal128(nearest: source, rounding: rounding, &flags)

    default:
      let hasIntegerExponent = operation == .scaleB
      let decimals = hasIntegerExponent ? arguments.dropLast() : arguments
      for token in decimals {
        let value: Decimal128?
        if token.utf8.first == UInt8(ascii: "[") {
          value = Self.bitPattern(token).map { Decimal128(binaryEncoding: $0) }
        } else {
          // Intel reads decimal operands rounded to nearest or even.
          value =
            Decimal128(token, rounding: .toNearestOrEven) ?? nan(token)
        }
        guard let value else { return .sourceError("An operand was rejected") }
        operands.append(value)
      }
      if hasIntegerExponent {
        let type = integerType ?? Int32.self
        guard
          let n = Self.integer(words[3], width: type.bitWidth),
          let exponent = type.init(exactly: n)
        else { return .skipped }
        operands.append(Decimal128(exponent))
      }
      let x = operands[0]

      func integer(
        rounding rule: FloatingPointRoundingRule,
        exact: Bool = false
      ) -> Int128 {
        guard let type = integerType else {
          preconditionFailure("Missing integer destination")
        }
        var roundingFlags: DecimalFloatingPointStatusFlags = []
        let rounded = exact
          ? x.rounded(rule, &roundingFlags)
          : x.rounded(rule)
        guard let value = type.init(exactly: rounded) else {
          flags.insert(.invalid)
          // Manufacture the failure result expected by Intel.
          let highBit = Int128(1) << (type.bitWidth - 1)
          return type.isSigned ? -highBit : highBit
        }
        flags.formUnion(roundingFlags)
        let result = rule == .towardZero ? type.init(x) : value
        return Int128(result)
      }

      switch operation {
      case .convertToIntegerTiesToEven:
        actual = integer(rounding: .toNearestOrEven)
      case .convertToIntegerTiesToAway:
        actual = integer(rounding: .toNearestOrAwayFromZero)
      case .convertToIntegerTowardZero:
        actual = integer(rounding: .towardZero)
      case .convertToIntegerTowardPositive:
        actual = integer(rounding: .up)
      case .convertToIntegerTowardNegative:
        actual = integer(rounding: .down)
      case .convertToIntegerExactTiesToEven:
        actual = integer(rounding: .toNearestOrEven, exact: true)
      case .convertToIntegerExactTiesToAway:
        actual = integer(rounding: .toNearestOrAwayFromZero, exact: true)
      case .convertToIntegerExactTowardZero:
        actual = integer(rounding: .towardZero, exact: true)
      case .convertToIntegerExactTowardPositive:
        actual = integer(rounding: .up, exact: true)
      case .convertToIntegerExactTowardNegative:
        actual = integer(rounding: .down, exact: true)

      case .convertToDecimalCharacter:
        // Intel reparses the formatted result before comparing it.
        actual =
          Decimal128(x.debugDescription, rounding: rounding, &flags)

      case .convertFormat:
        guard rounding == .toNearestOrEven else {
          return .skipped
        }
        checksFlags = false
        switch name {
        case "bid128_to_binary32":
          actual = Float(nearest: x).bitPattern
        case "bid128_to_binary64":
          actual = Double(nearest: x).bitPattern
        case "bid128_to_binary80":
          actual = MockFloat80(nearest: x).bitPattern
        case "bid128_to_binary128":
          actual = MockFloat128(nearest: x).bitPattern
        default: preconditionFailure("Unexpected binary format")
        }

      default:
        let y = operands.count < 2 ? nil : operands[1]
        let z = operands.count < 3 ? nil : operands[2]
        guard let value =
          evaluate(operation, (x, y, z), rounding: rounding, &flags)
        else {
          switch operation {
          case .logB, .quantumExponent, .scaleB:
            return .skipped
          default:
            preconditionFailure("Unexpected nil result for an Intel operation")
          }
        }
        actual = value
      }
    }

    let match_: Bool
    switch actual {
    case nil:
      match_ = false

    case let value as Decimal128:
      let exactNaN = [
        .copy, .abs, .negate, .copySign,
        .convertFormat,
        .convertFromDecimalCharacter,
        .convertToDecimalCharacter,
        .decodeDecimal,
      ].contains(operation)
      if expected.utf8.first == UInt8(ascii: "[") {
        let pattern = Self.bitPattern(expected)
        let bits = value.binaryEncoding
        match_ = bits == pattern
          || (value.isNaN && !exactNaN && (bits ^ (1 << 127)) == pattern)
      } else {
        match_ = match(
          value, expected, operands: operands, exactNaN: exactNaN)
      }

    case let value as UInt32:
      match_ = value == Self.bitPattern(expected, as: UInt32.self)

    case let value as UInt64:
      match_ = value == Self.bitPattern(expected, as: UInt64.self)

    case let value as UInt128:
      match_ =
        value == (name == "bid128_to_binary80"
          ? Self.binary80BitPattern(expected)
          : Self.bitPattern(expected))

    case let value as Int128:
      guard
        let type = integerType,
        let n = Self.integer(
          expected, width: type.bitWidth, isSigned: type.isSigned)
      else {
        match_ = false
        break
      }
      if !type.isSigned && n < 0 {
        // Sign-extend the result from the destination's width.
        let shift = Int128.bitWidth - type.bitWidth
        let signedValue = (value << shift) >> shift
        match_ = n == signedValue
      } else {
        match_ = n == value
      }

    case let value as Int where name == "bid128_logb":
      var parseFlags: DecimalFloatingPointStatusFlags = []
      let decimal: Decimal128? =
        if expected.utf8.first == UInt8(ascii: "[") {
          Self.bitPattern(expected).map { Decimal128(binaryEncoding: $0) }
        } else {
          Decimal128(expected, &parseFlags)
        }
      match_ =
        parseFlags.isEmpty && decimal.flatMap(Int.init(exactly:)) == value

    case let value as Int:
      let width = name == "bid128_llquantexp" ? 64 : 32
      match_ = Int128(value) == Self.integer(expected, width: width)

    case let value as FloatingPointClassification:
      match_ = value == Int(expected).flatMap { Self.classifications[$0] }

    case let value as Bool:
      match_ = expected == (value ? "1" : "0")

    default:
      preconditionFailure("Unexpected result for an Intel operation")
    }

    guard match_ && (!checksFlags || flags == expectedFlags) else {
      return .mismatch(
        actual: actual,
        actualFlags: flags,
        expectedFlags: checksFlags ? expectedFlags : nil)
    }
    return .passed
  }
}
