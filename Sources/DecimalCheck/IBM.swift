import DecimalCore

struct IBM {
  var directives: [String: String] = [
    "extended:": "1",
    "rounding:": "half_up",
  ]

  // IBM keywords are case-insensitive.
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
    "tosci": .convertFromDecimalCharacter, // Exercises input conversion.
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
    "up": .roundToIntegralAwayFromZero,
    "floor": .roundToIntegralTowardNegative,
    "ceiling": .roundToIntegralTowardPositive,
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

  static let requiredContext = [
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

  private func decimal(
    _ token: String,
    rounding rule: FloatingPointRoundingRule,
    _ flags: inout DecimalFloatingPointStatusFlags
  ) -> Decimal128? {
    if token.utf8.first == UInt8(ascii: "#") {
      return Self.bitPattern(token).map { Decimal128(decimalEncoding: $0) }
    }
    return Decimal128(token, rounding: rule, &flags) ?? nan(token)
  }

  mutating func visit(_ text: String) -> Outcome? {
    let words = text
      .matches(of: /'((?:[^']|'')*)'|"((?:[^"]|"")*)"|[^ \t]+/
        .matchingSemantics(.unicodeScalar))
      .prefix { !$0.0.hasPrefix("--") }
      .map { match in
        if let single = match.1 {
          return String(single.replacing(
            /''/.matchingSemantics(.unicodeScalar), with: "'"))
        }
        if let double = match.2 {
          return String(double.replacing(
            /""/.matchingSemantics(.unicodeScalar), with: "\""))
        }
        return String(match.0)
      }

    guard let first = words.first else { return nil }
    let name = words.dropFirst().first?.lowercased() ?? ""
    if first.hasSuffix(":") {
      directives[first.lowercased()] = name
      return nil
    }
    let mode = directives["rounding:"] ?? ""
    guard
      (Self.requiredContext.allSatisfy { directives[$0.key] == $0.value }) &&
      name != "abs" && // IBM 'abs' signals on sNaN.
      mode != "half_down" && mode != "05up"
    else {
      return .skipped
    }
    let operation = name == "tointegral"
      ? Self.toIntegralOperations[mode]
      : Self.operations[name]
    guard let operation else {
      return Self.unsupported.contains(name)
        ? .skipped
        : .sourceError("Unknown 'ibm' suite operation")
    }
    guard let rounding = Self.rounding[mode] else {
      return .sourceError("Missing or unexpected rounding mode")
    }

    let count = arity(operation)
    let arrow = 2 + count
    guard words.count > arrow + 1, words[arrow] == "->" else {
      return .sourceError("Unexpected operand count or missing result")
    }
    let arguments = words[2..<arrow]
    if arguments.contains("#") { return .skipped }
    let expected = words[arrow + 1]
    let conditions = words.dropFirst(arrow + 2).map { $0.lowercased() }
    if (operation == .remainder || operation == .truncatingRemainder)
      && conditions.contains("division_impossible")
    {
      return .skipped
    }
    var expectedSyntaxError = false
    var expectedFlags: DecimalFloatingPointStatusFlags = []
    for condition in conditions {
      if operation == .convertFromDecimalCharacter
        && condition == "conversion_syntax"
      {
        expectedSyntaxError = true
        continue
      }
      guard let flag = Self.flags[condition] else {
        return .sourceError("Unknown status flag")
      }
      expectedFlags.insert(flag)
    }

    var flags: DecimalFloatingPointStatusFlags = []
    var operands: [Decimal128] = []
    let actual: Any?
    if operation == .convertFromDecimalCharacter {
      let token = arguments[arguments.startIndex]
      if token.utf8.first == UInt8(ascii: "#") {
        guard let pattern = Self.bitPattern(token) else {
          return .sourceError("Invalid bit pattern")
        }
        actual = Decimal128(decimalEncoding: pattern)
      } else {
        actual = Decimal128(token, rounding: rounding, &flags)
      }
    } else {
      if [.copy, .abs, .negate, .copySign].contains(operation) {
        let noncanonical = arguments.contains { token in
          guard
            token.utf8.first == UInt8(ascii: "#"),
            let pattern = Self.bitPattern(token)
          else { return false }
          return Decimal128(decimalEncoding: pattern).decimalEncoding != pattern
        }
        if noncanonical { return .skipped }
      }

      var inputFlags: DecimalFloatingPointStatusFlags = []
      var exceedsPrecision = false
      for token in arguments {
        guard let value = decimal(token, rounding: rounding, &inputFlags) else {
          return .sourceError("An operand was rejected")
        }
        if value.isFinite, token.utf8.count > 34 {
          // Discarding trailing zeros can change the quantum without
          // raising inexact.
          let digits = token.unicodeScalars
            .prefix { $0 != "e" && $0 != "E" }
            .lazy.filter { ("0"..."9").contains($0) }
            .drop { $0 == "0" }
          if !digits.dropFirst(34).isEmpty { exceedsPrecision = true }
        }
        operands.append(value)
      }
      if inputFlags.contains(.inexact) || exceedsPrecision { return .skipped }
      let x = operands[0]
      let y = count < 2 ? nil : operands[1]
      let z = count < 3 ? nil : operands[2]
      if operation == .scaleB {
        guard let y, y.hasSameQuantum(as: 1), y.magnitude <= 12356 else {
          return .skipped
        }
      }
      guard let value =
        evaluate(operation, (x, y, z), rounding: rounding, &flags)
      else {
        switch operation {
        case .logB, .compareQuiet, .compareSignaling:
          return .skipped
        default:
          preconditionFailure("Unexpected nil result for an IBM operation")
        }
      }
      actual = value
    }

    let match_: Bool
    switch actual {
    case nil:
      match_ = expectedSyntaxError

    case _ where expectedSyntaxError:
      match_ = false

    case let value as Decimal128:
      let exactNaN = [
        .copy, .abs, .negate, .copySign, .convertFromDecimalCharacter,
      ].contains(operation)
      if expected.utf8.first == UInt8(ascii: "#") {
        guard value.isCanonical else {
          match_ = false
          break
        }
        let pattern = Self.bitPattern(expected)
        let bits = value.decimalEncoding
        match_ = bits == pattern
          || (value.isNaN && !exactNaN && (bits ^ (1 << 127)) == pattern)
      } else {
        match_ = match(
          value, expected, operands: operands, exactNaN: exactNaN)
      }

    case let value as UInt128 where operation == .encodeDecimal:
      match_ = operands[0].isCanonical && value == Self.bitPattern(expected)

    case let value as Int8:
      var parseFlags: DecimalFloatingPointStatusFlags = []
      let d = decimal(expected, rounding: .toNearestOrEven, &parseFlags)
      match_ = parseFlags.isEmpty && d.flatMap(Int8.init(exactly:)) == value

    case let value as Int:
      var parseFlags: DecimalFloatingPointStatusFlags = []
      let d = decimal(expected, rounding: .toNearestOrEven, &parseFlags)
      match_ = parseFlags.isEmpty && d.flatMap(Int.init(exactly:)) == value

    case let value as FloatingPointClassification:
      match_ = value == Self.classifications[expected]

    case let value as Bool:
      match_ = expected == (value ? "1" : "0")

    default:
      preconditionFailure("Unexpected result for an IBM operation")
    }

    let checksFlags = checkFlags(operation)
    guard match_ && (!checksFlags || flags == expectedFlags) else {
      return .mismatch(
        actual: actual,
        actualFlags: flags,
        expectedFlags: checksFlags ? expectedFlags : nil)
    }
    return .passed
  }
}
