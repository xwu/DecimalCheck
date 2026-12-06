struct MockFloat80: BinaryFloatingPoint {
  typealias Exponent = Int
  typealias RawExponent = UInt
  typealias RawSignificand = UInt64
  typealias Stride = Self

  static let exponentBitCount = 15
  static let significandBitCount = 63

  private var signAndExponent: UInt16
  private var explicitSignificand: UInt64

  init(bitPattern: UInt128) {
    signAndExponent = UInt16(bitPattern >> 64)
    explicitSignificand = UInt64(truncatingIfNeeded: bitPattern)
  }

  var bitPattern: UInt128 {
    UInt128(signAndExponent) << 64 | UInt128(explicitSignificand)
  }

  init(
    sign: FloatingPointSign,
    exponentBitPattern: UInt,
    significandBitPattern: UInt64
  ) {
    signAndExponent = UInt16(exponentBitPattern) | (sign == .minus ? 0x8000 : 0)
    explicitSignificand = significandBitPattern
    if exponentBitPattern != 0 { explicitSignificand |= 1 << 63 }
  }

  var sign: FloatingPointSign { signAndExponent >> 15 == 0 ? .plus : .minus }

  var exponentBitPattern: UInt {
    let e = UInt(signAndExponent & 0x7fff)
    if e == 0 { return UInt(explicitSignificand >> 63) }
    return explicitSignificand >> 63 == 0 ? 0x7fff : e
  }

  var significandBitPattern: UInt64 {
    if signAndExponent & 0x7fff != 0 && explicitSignificand >> 63 == 0 {
      return explicitSignificand | (1 << 62)
    }
    return explicitSignificand & 0x7fff_ffff_ffff_ffff
  }

  static let infinity = Self(bitPattern: 0x7fff_8000_0000_0000_0000)
  static let nan = Self(bitPattern: 0x7fff_c000_0000_0000_0000)
  static let signalingNaN = Self(bitPattern: 0x7fff_a000_0000_0000_0000)
  static let leastNonzeroMagnitude = Self(bitPattern: 1)
  static let leastNormalMagnitude = Self(bitPattern: 0x0001_8000_0000_0000_0000)
  static let greatestFiniteMagnitude = Self(bitPattern: 0x7ffe_ffff_ffff_ffff_ffff)

  init(integerLiteral value: Int) {
    precondition(value == 0)
    self.init(bitPattern: 0)
  }

  var isCanonical: Bool {
    signAndExponent & 0x7fff == 0 || explicitSignificand >> 63 != 0
  }

  var isFinite: Bool { exponentBitPattern != 0x7fff }
  var isZero: Bool { exponentBitPattern == 0 && significandBitPattern == 0 }
  var isInfinite: Bool { !isFinite && significandBitPattern == 0 }
  var isNaN: Bool { !isFinite && significandBitPattern != 0 }
  var isSignalingNaN: Bool { isNaN && significandBitPattern & (1 << 62) == 0 }

  var exponent: Int {
    if !isFinite { return .max }
    if isZero { return .min }
    if exponentBitPattern == 0 {
      return -16382 - explicitSignificand.leadingZeroBitCount
    }
    return Int(exponentBitPattern) - 16383
  }

  var significand: Self {
    if isNaN { return self }
    if isZero || isInfinite {
      return Self(
        sign: .plus,
        exponentBitPattern: exponentBitPattern,
        significandBitPattern: 0)
    }
    let m = exponentBitPattern == 0
      ? explicitSignificand << explicitSignificand.leadingZeroBitCount
      : significandBitPattern
    return Self(
      sign: .plus,
      exponentBitPattern: 16383,
      significandBitPattern: m)
  }

  mutating func negate() { signAndExponent ^= 0x8000 }
}

extension MockFloat80 {
  init(floatLiteral value: Double) {
    fatalError("Not implemented.")
  }
  init(_ value: Int) {
    fatalError("Not implemented.")
  }
  init(_ value: Float) {
    fatalError("Not implemented.")
  }
  init(_ value: Double) {
    fatalError("Not implemented.")
  }
  init<T: BinaryInteger>(_ value: T) {
    fatalError("Not implemented.")
  }
  init?<T: BinaryInteger>(exactly value: T) {
    fatalError("Not implemented.")
  }
  init<T: BinaryFloatingPoint>(_ value: T) {
    fatalError("Not implemented.")
  }
  init?<T: BinaryFloatingPoint>(exactly value: T) {
    fatalError("Not implemented.")
  }
  init(sign: FloatingPointSign, exponent: Int, significand: Self) {
    fatalError("Not implemented.")
  }

  static var pi: Self { fatalError("Not implemented.") }
  var ulp: Self { fatalError("Not implemented.") }
  var nextUp: Self { fatalError("Not implemented.") }
  var magnitude: Self { fatalError("Not implemented.") }
  var binade: Self { fatalError("Not implemented.") }
  var significandWidth: Int { fatalError("Not implemented.") }
  var isNormal: Bool { fatalError("Not implemented.") }
  var isSubnormal: Bool { fatalError("Not implemented.") }

  static func + (lhs: Self, rhs: Self) -> Self {
    fatalError("Not implemented.")
  }
  static func - (lhs: Self, rhs: Self) -> Self {
    fatalError("Not implemented.")
  }
  static func * (lhs: Self, rhs: Self) -> Self {
    fatalError("Not implemented.")
  }
  static func / (lhs: Self, rhs: Self) -> Self {
    fatalError("Not implemented.")
  }
  static func *= (lhs: inout Self, rhs: Self) {
    fatalError("Not implemented.")
  }
  static func /= (lhs: inout Self, rhs: Self) {
    fatalError("Not implemented.")
  }
  mutating func formRemainder(dividingBy other: Self) {
    fatalError("Not implemented.")
  }
  mutating func formTruncatingRemainder(dividingBy other: Self) {
    fatalError("Not implemented.")
  }
  mutating func formSquareRoot() {
    fatalError("Not implemented.")
  }
  mutating func addProduct(_ lhs: Self, _ rhs: Self) {
    fatalError("Not implemented.")
  }
  mutating func round(_ rule: FloatingPointRoundingRule) {
    fatalError("Not implemented.")
  }

  func isEqual(to other: Self) -> Bool {
    fatalError("Not implemented.")
  }
  func isLess(than other: Self) -> Bool {
    fatalError("Not implemented.")
  }
  func isLessThanOrEqualTo(_ other: Self) -> Bool {
    fatalError("Not implemented.")
  }
  func hash(into hasher: inout Hasher) {
    fatalError("Not implemented.")
  }
  func distance(to other: Self) -> Self {
    fatalError("Not implemented.")
  }
  func advanced(by distance: Self) -> Self {
    fatalError("Not implemented.")
  }
}
