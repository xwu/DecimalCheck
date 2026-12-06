import DecimalCore

enum StandardOperation {
  // IEEE 754-2019 §5.3
  case roundToIntegralTiesToEven
  case roundToIntegralTiesToAway
  case roundToIntegralTowardZero
  case roundToIntegralTowardPositive
  case roundToIntegralTowardNegative
  case roundToIntegralAwayFromZero // Non-standard.
  case roundToIntegral // Non-standard.
  case roundToIntegralExact
  case nextUp
  case nextDown
  case remainder
  case truncatingRemainder // Non-standard.
  case quantize
  case quantum
  case quantumExponent // Non-standard.
  case scaleB
  case logB

  // §5.4 Arithmetic and conversions
  case addition
  case subtraction
  case multiplication
  case division
  case squareRoot
  case fusedMultiplyAdd
  case fusedMultiplySubtract // Non-standard.
  case convertFromInt
  case convertToIntegerTiesToEven
  case convertToIntegerTiesToAway
  case convertToIntegerTowardZero
  case convertToIntegerTowardPositive
  case convertToIntegerTowardNegative
  case convertToIntegerExactTiesToEven
  case convertToIntegerExactTiesToAway
  case convertToIntegerExactTowardZero
  case convertToIntegerExactTowardPositive
  case convertToIntegerExactTowardNegative
  case convertFormat
  case convertFromDecimalCharacter
  case convertToDecimalCharacter

  // §5.5 Sign and encoding operations
  case copy
  case negate
  case abs
  case copySign
  case encodeDecimal
  case decodeDecimal
  case encodeBinary
  case decodeBinary

  // §5.6 Comparisons
  case compareQuietEqual
  case compareQuietNotEqual
  case compareQuietGreater
  case compareQuietGreaterEqual
  case compareQuietLess
  case compareQuietLessEqual
  case compareQuietNotGreater
  case compareQuietNotLess
  case compareQuietGreaterUnordered
  case compareQuietLessUnordered
  case compareQuietOrdered
  case compareQuietUnordered
  case compareSignalingEqual
  case compareSignalingNotEqual
  case compareSignalingGreater
  case compareSignalingGreaterEqual
  case compareSignalingLess
  case compareSignalingLessEqual
  case compareSignalingNotGreater
  case compareSignalingNotLess
  case compareSignalingGreaterUnordered
  case compareSignalingLessUnordered

  // Three-way comparisons return an ordering value.
  case compareQuiet // Non-standard.
  case compareSignaling // Non-standard.
  case compareTotal // Non-standard.
  case compareTotalMag // Non-standard.

  // §5.7 Classification and predicates
  case `class`
  case isSignMinus
  case isNormal
  case isFinite
  case isZero
  case isSubnormal
  case isInfinite
  case isNaN
  case isSignaling
  case isCanonical
  case radix
  case totalOrder
  case totalOrderMag
  case sameQuantum
}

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
}

struct IBM {
  // IBM keywords are case-insensitive;
  // `toSci` rows exercise the input conversion.
  static let operations: [String: StandardOperation] = [
    "add": .addition,
    "subtract": .subtraction,
    "multiply": .multiplication,
    "divide": .division,
    "squareroot": .squareRoot,
    "fma": .fusedMultiplyAdd,
    "remainder": .truncatingRemainder,
    "remaindernear": .remainder,
    "nextplus": .nextUp,
    "nextminus": .nextDown,
    "quantize": .quantize,
    "samequantum": .sameQuantum,
    "scaleb": .scaleB,
    "logb": .logB,
    "tointegralx": .roundToIntegralExact,
    "apply": .convertFromDecimalCharacter,
    "tosci": .convertFromDecimalCharacter,
    "copy": .copy,
    "copyabs": .abs,
    "copynegate": .negate,
    "copysign": .copySign,
    "canonical": .encodeDecimal, // The input is actually canonicalized on *decoding*.
    "class": .class,
    "compare": .compareQuiet,
    "comparesig": .compareSignaling,
    "comparetotal": .compareTotal,
    "comparetotmag": .compareTotalMag,
    "comparetotalmag": .compareTotalMag,
  ]

  // IBM's `tointegral` takes rounding direction from the current directive.
  static let toIntegralOperations: [String: StandardOperation] = [
    "half_even": .roundToIntegralTiesToEven,
    "half_up": .roundToIntegralTiesToAway,
    "down": .roundToIntegralTowardZero,
    "ceiling": .roundToIntegralTowardPositive,
    "floor": .roundToIntegralTowardNegative,
    "up": .roundToIntegralAwayFromZero,
  ]

  static let rounding: [String: FloatingPointRoundingRule] = [
    "half_even": .toNearestOrEven,
    "half_up": .toNearestOrAwayFromZero,
    "down": .towardZero,
    "up": .awayFromZero,
    "floor": .down,
    "ceiling": .up,
  ]

  static let flags: [String: DecimalFloatingPointStatusFlags] = [
    "conversion_syntax": .invalid,
    "division_by_zero": .divisionByZero,
    "division_impossible": .invalid,
    "division_undefined": .invalid,
    "invalid_context": .invalid,
    "invalid_operation": .invalid,
    "overflow": .overflow,
    "underflow": .underflow,
    "inexact": .inexact,
    // IBM conditions without a corresponding IEEE status flag.
    "rounded": [],
    "clamped": [],
    "subnormal": [],
  ]

  static let classifications: [String: FloatingPointClassification] = [
    "sNaN": .signalingNaN,
    "NaN": .quietNaN,
    "-Infinity": .negativeInfinity,
    "-Normal": .negativeNormal,
    "-Subnormal": .negativeSubnormal,
    "-Zero": .negativeZero,
    "+Zero": .positiveZero,
    "+Subnormal": .positiveSubnormal,
    "+Normal": .positiveNormal,
    "+Infinity": .positiveInfinity,
  ]

  static let context = [
    "precision:": "34",
    "maxexponent:": "6144",
    "minexponent:": "-6143",
    "clamp:": "1",
    "extended:": "1",
  ]

  static let unsupported: Set<String> = [
    "and", "or", "xor", "invert", "shift", "rotate",
    "min", "max", "minmag", "maxmag",
    "divideint",
    "minus",
    "nexttoward",
    "plus",
    "reduce",
    "toeng",
  ]

  static func bitPattern(_ token: String) -> UInt128? {
    guard let match = token.wholeMatch(
      of: /#([0-9a-fA-F]{32})/.matchingSemantics(.unicodeScalar)
    ) else { return nil }
    return UInt128(match.1, radix: 16)
  }
}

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
    "bid128_from_int32": .convertFromInt,
    "bid128_from_int64": .convertFromInt,
    "bid128_from_uint32": .convertFromInt,
    "bid128_from_uint64": .convertFromInt,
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
    var result: [String: (StandardOperation, IntegerType)] = [:]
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

  static func binary80BitPattern(_ token: String) -> UInt128? {
    // Some operands have six trailing zero bytes of padding.
    guard let match = token.wholeMatch(
      of: /\[([0-9a-fA-F]{20})(?:0{12})?\]/.matchingSemantics(.unicodeScalar)
    ) else { return nil }
    return UInt128(match.1, radix: 16)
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
    if let hex = token.wholeMatch(of: /([+-]?)0x([0-9a-f]+)/.ignoresCase()) {
      return Int128(String(hex.1) + hex.2, radix: 16)
    }
    return Int128(token)
  }
}

func arity(_ operation: StandardOperation) -> Int {
  switch operation {
  case .roundToIntegralTiesToEven,
       .roundToIntegralTiesToAway,
       .roundToIntegralTowardZero,
       .roundToIntegralTowardPositive,
       .roundToIntegralTowardNegative,
       .roundToIntegralAwayFromZero,
       .roundToIntegral,
       .roundToIntegralExact,
       .nextUp,
       .nextDown,
       .quantum,
       .quantumExponent,
       .logB,
       .squareRoot,
       .convertFromInt,
       .convertToIntegerTiesToEven,
       .convertToIntegerTiesToAway,
       .convertToIntegerTowardZero,
       .convertToIntegerTowardPositive,
       .convertToIntegerTowardNegative,
       .convertToIntegerExactTiesToEven,
       .convertToIntegerExactTiesToAway,
       .convertToIntegerExactTowardZero,
       .convertToIntegerExactTowardPositive,
       .convertToIntegerExactTowardNegative,
       .convertFormat,
       .convertFromDecimalCharacter,
       .convertToDecimalCharacter,
       .copy,
       .negate,
       .abs,
       .encodeDecimal,
       .decodeDecimal,
       .encodeBinary,
       .decodeBinary,
       .class,
       .isSignMinus,
       .isNormal,
       .isFinite,
       .isZero,
       .isSubnormal,
       .isInfinite,
       .isNaN,
       .isSignaling,
       .isCanonical,
       .radix:
    return 1
  case .remainder,
       .truncatingRemainder,
       .quantize,
       .scaleB,
       .addition,
       .subtraction,
       .multiplication,
       .division,
       .copySign,
       .compareQuietEqual,
       .compareQuietNotEqual,
       .compareQuietGreater,
       .compareQuietGreaterEqual,
       .compareQuietLess,
       .compareQuietLessEqual,
       .compareQuietNotGreater,
       .compareQuietNotLess,
       .compareQuietGreaterUnordered,
       .compareQuietLessUnordered,
       .compareQuietOrdered,
       .compareQuietUnordered,
       .compareSignalingEqual,
       .compareSignalingNotEqual,
       .compareSignalingGreater,
       .compareSignalingGreaterEqual,
       .compareSignalingLess,
       .compareSignalingLessEqual,
       .compareSignalingNotGreater,
       .compareSignalingNotLess,
       .compareSignalingGreaterUnordered,
       .compareSignalingLessUnordered,
       .compareQuiet,
       .compareSignaling,
       .compareTotal,
       .compareTotalMag,
       .totalOrder,
       .totalOrderMag,
       .sameQuantum:
    return 2
  case .fusedMultiplyAdd,
       .fusedMultiplySubtract:
    return 3
  }
}

func checkFlags(_ operation: StandardOperation) -> Bool {
  switch operation {
  case .roundToIntegralTiesToEven,
       .roundToIntegralTiesToAway,
       .roundToIntegralTowardZero,
       .roundToIntegralTowardPositive,
       .roundToIntegralTowardNegative,
       .roundToIntegralAwayFromZero,
       .roundToIntegral,
       .nextUp,
       .nextDown,
       .logB,
       .compareQuietEqual,
       .compareQuietNotEqual,
       .compareQuietGreater,
       .compareQuietGreaterEqual,
       .compareQuietLess,
       .compareQuietLessEqual,
       .compareQuietNotGreater,
       .compareQuietNotLess,
       .compareQuietGreaterUnordered,
       .compareQuietLessUnordered,
       .compareQuietOrdered,
       .compareQuietUnordered,
       .compareSignalingEqual,
       .compareSignalingNotEqual,
       .compareSignalingGreater,
       .compareSignalingGreaterEqual,
       .compareSignalingLess,
       .compareSignalingLessEqual,
       .compareSignalingNotGreater,
       .compareSignalingNotLess,
       .compareSignalingGreaterUnordered,
       .compareSignalingLessUnordered,
       .compareQuiet,
       .compareSignaling:
    return false
  default:
    return true
  }
}

func compareTotal(_ lhs: Decimal128, _ rhs: Decimal128) -> Int8 {
  let lte = lhs.isTotallyOrdered(belowOrEqualTo: rhs)
  let gte = rhs.isTotallyOrdered(belowOrEqualTo: lhs)
  if lte == gte { return 0 }
  return lte ? -1 : 1
}

func evaluate(
  _ operation: StandardOperation,
  _ operands: (x: Decimal128, y: Decimal128?, z: Decimal128?),
  rounding rule: FloatingPointRoundingRule,
  _ flags: inout DecimalFloatingPointStatusFlags
) -> Any? {
  let (x, y, z) = operands

  switch operation {
  case .roundToIntegralTiesToEven:
    return x.rounded(.toNearestOrEven)
  case .roundToIntegralTiesToAway:
    return x.rounded(.toNearestOrAwayFromZero)
  case .roundToIntegralTowardZero:
    return x.rounded(.towardZero)
  case .roundToIntegralTowardPositive:
    return x.rounded(.up)
  case .roundToIntegralTowardNegative:
    return x.rounded(.down)
  case .roundToIntegralAwayFromZero:
    return x.rounded(.awayFromZero)
  case .roundToIntegral:
    return x.rounded(rule)
  case .roundToIntegralExact:
    return x.rounded(rule, &flags)
  case .nextUp:
    return x.nextUp
  case .nextDown:
    return x.nextDown
  case .remainder:
    guard let y else { return nil }
    return x.remainder(dividingBy: y, &flags)
  case .truncatingRemainder:
    guard let y else { return nil }
    return x.truncatingRemainder(dividingBy: y, &flags)
  case .quantize:
    guard let y else { return nil }
    return x.quantized(by: y, rounding: rule, &flags)
  case .quantum:
    return x.quantum(&flags)
  case .quantumExponent:
    guard x.isFinite else { return nil }
    return x.quantum(&flags).exponent
  case .scaleB:
    guard let y_ = Int(exactly: y ?? .nan)
    else { return nil }
    return Decimal128(
      sign: .plus, exponent: y_, significand: x, rounding: rule, &flags)
  case .logB:
    guard x.isFinite, !x.isZero else { return nil }
    return x.exponent
  case .addition:
    guard let y else { return nil }
    return x.adding(y, rounding: rule, &flags)
  case .subtraction:
    guard let y else { return nil }
    return x.subtracting(y, rounding: rule, &flags)
  case .multiplication:
    guard let y else { return nil }
    return x.multiplied(by: y, rounding: rule, &flags)
  case .division:
    guard let y else { return nil }
    return x.divided(by: y, rounding: rule, &flags)
  case .squareRoot:
    return x.squareRoot(rounding: rule, &flags)
  case .fusedMultiplyAdd:
    guard let y, let z else { return nil }
    return z.addingProduct(x, y, rounding: rule, &flags)
  case .fusedMultiplySubtract:
    guard let y, let z else { return nil }
    return (-z).addingProduct(x, y, rounding: rule, &flags)
  case .convertFromInt,
       .convertFromDecimalCharacter,
       .convertFormat:
    // These conversions need the original input or the destination format.
    return nil
  case .convertToIntegerTiesToEven,
       .convertToIntegerTiesToAway,
       .convertToIntegerTowardZero,
       .convertToIntegerTowardPositive,
       .convertToIntegerTowardNegative,
       .convertToIntegerExactTiesToEven,
       .convertToIntegerExactTiesToAway,
       .convertToIntegerExactTowardZero,
       .convertToIntegerExactTowardPositive,
       .convertToIntegerExactTowardNegative:
    return nil
  case .convertToDecimalCharacter:
    return x.description
  case .copy:
    return x
  case .negate:
    return -x
  case .abs:
    return x.magnitude
  case .copySign:
    guard let y else { return nil }
    return Decimal128(signOf: y, magnitudeOf: x)
  case .encodeDecimal:
    return x.decimalEncoding
  case .decodeDecimal:
    return Decimal128(decimalEncoding: x.bitPattern)
  case .encodeBinary:
    return x.binaryEncoding
  case .decodeBinary:
    return Decimal128(binaryEncoding: x.bitPattern)
  // Swift comparisons expose the predicate value without status flags.
  case .compareQuietEqual, .compareSignalingEqual:
    guard let y else { return nil }
    return x == y
  case .compareQuietNotEqual, .compareSignalingNotEqual:
    guard let y else { return nil }
    return x != y
  case .compareQuietGreater, .compareSignalingGreater:
    guard let y else { return nil }
    return x > y
  case .compareQuietGreaterEqual, .compareSignalingGreaterEqual:
    guard let y else { return nil }
    return x >= y
  case .compareQuietLess, .compareSignalingLess:
    guard let y else { return nil }
    return x < y
  case .compareQuietLessEqual, .compareSignalingLessEqual:
    guard let y else { return nil }
    return x <= y
  case .compareQuietNotGreater, .compareSignalingNotGreater:
    guard let y else { return nil }
    return !(x > y)
  case .compareQuietNotLess, .compareSignalingNotLess:
    guard let y else { return nil }
    return !(x < y)
  case .compareQuietGreaterUnordered, .compareSignalingGreaterUnordered:
    guard let y else { return nil }
    return x > y || x.isNaN || y.isNaN
  case .compareQuietLessUnordered, .compareSignalingLessUnordered:
    guard let y else { return nil }
    return x < y || x.isNaN || y.isNaN
  case .compareQuietOrdered:
    guard let y else { return nil }
    return !x.isNaN && !y.isNaN
  case .compareQuietUnordered:
    guard let y else { return nil }
    return x.isNaN || y.isNaN
  case .compareQuiet, .compareSignaling:
    guard let y, !x.isNaN, !y.isNaN else { return nil }
    return (x == y ? 0 : x < y ? -1 : 1) as Int8
  case .compareTotal:
    guard let y else { return nil }
    return compareTotal(x, y)
  case .compareTotalMag:
    guard let y else { return nil }
    return compareTotal(x.magnitude, y.magnitude)
  case .class:
    return x.floatingPointClass
  case .isSignMinus:
    return x.sign == .minus
  case .isNormal:
    return x.isNormal
  case .isFinite:
    return x.isFinite
  case .isZero:
    return x.isZero
  case .isSubnormal:
    return x.isSubnormal
  case .isInfinite:
    return x.isInfinite
  case .isNaN:
    return x.isNaN
  case .isSignaling:
    return x.isSignalingNaN
  case .isCanonical:
    return x.isCanonical
  case .radix:
    return Decimal128.radix
  case .totalOrder:
    guard let y else { return nil }
    return x.isTotallyOrdered(belowOrEqualTo: y)
  case .totalOrderMag:
    guard let y else { return nil }
    return x.magnitude.isTotallyOrdered(belowOrEqualTo: y.magnitude)
  case .sameQuantum:
    guard let y else { return nil }
    return x.hasSameQuantum(as: y)
  }
}
