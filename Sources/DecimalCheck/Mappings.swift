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

// IBM and Intel write NaN payloads as a decimal suffix.
func decimalNaN(_ token: String) -> Decimal128? {
  guard let nan =
    token.wholeMatch(of: /([+-]?)([sq]?nan)([0-9]*)/
      .ignoresCase()
      .matchingSemantics(.unicodeScalar))
  else {
    return nil
  }
  let payload = UInt128(nan.3) ?? 0
  let abs = Decimal128(
    nan:
      payload < 1_000_000_000_000_000_000_000_000_000_000_000
        ? payload
        : 0,
    signaling: nan.2.lowercased() == "snan")
  return nan.1 == "-" ? -abs : abs
}

func matchesDecimalText(
  _ value: Decimal128,
  _ expected: String,
  operands: [Decimal128],
  exactNaN: Bool
) -> Bool {
  let scalars = expected.unicodeScalars
  let leading = scalars.first
  let sign: FloatingPointSign = leading == "-" ? .minus : .plus
  guard value.isCanonical else { return false }
  if !value.isFinite {
    guard scalars.allSatisfy(\.isASCII) else { return false }
    if value.isInfinite {
      let inf = /[+-]?inf(?:inity)?/.ignoresCase()
        .matchingSemantics(.unicodeScalar)
      return value.sign == sign && expected.wholeMatch(of: inf) != nil
    }
    let nan = /[+-]?(?:(s)|q)?nan([0-9]*)/.ignoresCase()
      .matchingSemantics(.unicodeScalar)
    guard
      let m = expected.wholeMatch(of: nan),
      value.isSignalingNaN == (m.1 != nil),
      let payload = m.2.isEmpty ? 0 : UInt128(m.2)
    else { return false }
    let mask: UInt128 = (1 << 110) - 1
    let actualPayload = value.bitPattern & mask
    if exactNaN {
      return actualPayload == payload && value.sign == sign
    }
    // The corpus may have selected a different NaN operand.
    let payloads = operands.lazy.filter(\.isNaN).map { $0.bitPattern & mask }
    return actualPayload == payload
      || (payloads.contains(actualPayload) && payloads.contains(payload))
  }

  let magnitude = scalars.dropFirst(
    leading == "-" || leading == "+" ? 1 : 0)
  let parts = magnitude.split(maxSplits: 1,omittingEmptySubsequences: false) {
    $0 == "e" || $0 == "E"
  }
  let significand = parts[0].split(
    separator: ".",
    maxSplits: 1,
    omittingEmptySubsequences: false)

  var digits = significand[0]
  if significand.count == 2 { digits.append(contentsOf: significand[1]) }
  guard
    (digits.allSatisfy { ("0"..."9").contains($0) }),
    let c = UInt128(Substring(digits)),
    let e = parts.count == 1 ? 0 : Int(Substring(parts[1]))
  else { return false }
  let (quantum, overflow) = e.subtractingReportingOverflow(
    significand.count == 2 ? significand[1].count : 0)
  return !overflow
    && value.sign == sign
    && Int(value.exponentBitPattern) - 6176 == quantum
    && value.significandBitPattern == c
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
