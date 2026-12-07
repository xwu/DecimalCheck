import Foundation
import ArgumentParser
import DecimalCore

enum Outcome {
  case passed
  case skipped
  case sourceError(String)
  case mismatch(
    actual: Any?,
    actualFlags: DecimalFloatingPointStatusFlags,
    expectedFlags: DecimalFloatingPointStatusFlags?)
}

@main
struct DecimalCheck: ParsableCommand {
  @Argument
  var corpus = "Corpus"

  @Option(help: "Suite to check ('cairo', 'ibm', 'intel', or 'all')")
  var suite = "all"

  func check(_ report: (String) -> Void) throws -> Bool {
    let corpus = URL(filePath: corpus)
    var failed = false
    for suite in suite == "all" ? ["cairo", "ibm", "intel"] : [suite] {
      var passed = 0
      var skipped = 0
      var errors = 0
      var mismatches = 0

      func read(_ file: URL, visit: (String) -> Outcome?) throws {
        let data = try Data(contentsOf: file, options: .mappedIfSafe)
        var start = data.startIndex
        var line = 1
        while start < data.endIndex {
          let lf = UInt8(ascii: "\n")
          let end = data[start...].firstIndex(of: lf) ?? data.endIndex
          var bytes = data[start..<end]
          if line == 1 && bytes.starts(with: [0xef, 0xbb, 0xbf] /* BOM */) {
            bytes = bytes.dropFirst(3)
          }
          if bytes.last == UInt8(ascii: "\r") { bytes = bytes.dropLast() }

          let text = String(decoding: bytes, as: UTF8.self)
          switch visit(text) {
          case nil:
            break
          case .passed:
            passed += 1
          case .skipped:
            skipped += 1
          case .sourceError(let reason):
            errors += 1
            report("\(file.lastPathComponent):\(line): \(reason)")
          case .mismatch(let actual, let flags, let expectedFlags):
            mismatches += 1
            let result = actual.map { String(reflecting: $0) } ?? "nil"
            let status = expectedFlags.map {
              "flags \(flags.rawValue) (expected \($0.rawValue))"
            } ?? "flags not checked"
            report("\(file.lastPathComponent):\(line): \(text) | actual \(result), \(status)")
          }
          start = end + 1
          line += 1
        }
      }

      switch suite {
      case "cairo":
        let directory = corpus.appending(path: "cairo")
        let paths =
          try FileManager.default.subpathsOfDirectory(atPath: directory.path)
        for path in paths.sorted()
          where path.hasSuffix(".txt") && path.contains("_d128_")
        {
          var cairo = Cairo()
          try read(directory.appending(path: path)) { cairo.visit($0) }
        }
      case "ibm":
        let directory = corpus.appending(path: "ibm")
        let index = try String(
          contentsOf: directory.appending(path: "decQuad.decTest"),
          encoding: .utf8)
        for match in index.matches(
          of: /(?m)^dectest:[ \t]+(\w+)/.ignoresCase()
        ) {
          var ibm = IBM()
          try read(directory.appending(path: "\(match.1).decTest")) {
            ibm.visit($0)
          }
        }
      case "intel":
        var intel = Intel()
        try read(corpus.appending(path: "intel/readtest.in")) { intel.visit($0) }
      default:
        throw ValidationError("Suite must be 'cairo', 'ibm', 'intel', or 'all'")
      }

      guard passed + mismatches + errors + skipped > 0 else {
        throw ValidationError("No '\(suite)' test cases in \(corpus.path)")
      }
      report("\(suite): \(passed) passed, \(mismatches) mismatches, \(errors) source errors, \(skipped) skipped")
      failed = failed || mismatches != 0 || errors != 0
    }
    return failed
  }

  func run() throws {
    if try check({ print($0) }) {
      throw ExitCode.failure
    }
  }
}

extension Intel {
  mutating func visit(_ text: String) -> Outcome? {
    let words = text.utf8
      .split { $0 == UInt8(ascii: " ") || (9...13).contains($0) }
      .map { String(decoding: $0, as: UTF8.self) }

    guard let first = words.first else { return nil }
    let mode = words.dropFirst().first ?? ""
    var integerType: Self.IntegerType?
    let operation: StandardOperation
    if first.hasPrefix("--")
        || first.hasPrefix("//")
        || first.hasPrefix("#")
    { return nil }

    if let op = Self.operations[first] {
      operation = op
    } else if first == "bid128_lrint" || first == "bid128_llrint" {
      guard let op = Self.exactIntegerOperations[mode] else {
        return .sourceError("Missing or unexpected rounding mode")
      }
      operation = op
    } else if let (op, type) = Self.integerConversions[first] {
      operation = op
      integerType = type
    } else {
      return .skipped
    }
    guard let rounding = Self.rounding[mode] else {
      return .sourceError("Missing or unexpected rounding mode")
    }

    let arity = arity(operation)
    // Intel omits the arrow between operands and the expected result.
    let resultIdx = arity + 2
    guard words.count > resultIdx else {
      return .sourceError("Unexpected operand count or missing result")
    }

    let arguments = [String](words[2..<(arity + 2)])
    let conditions = words.dropFirst(resultIdx + 1)
    switch first {
    case "bid128_lrint", "bid128_lround", "bid128_scalbln":
      let size = conditions.dropFirst()
        .prefix { !$0.hasPrefix("--") }
        .first { $0.hasPrefix("longintsize=") }
      switch size {
      case "longintsize=32":
        integerType = Int32.self
      case "longintsize=64":
        integerType = Int64.self
      case nil where first == "bid128_scalbln":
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

    let decimalArgumentCount: Int =
      switch operation {
      case .convertFromInt,
           .convertFromDecimalCharacter,
           .decodeDecimal:
        0
      case .convertFormat:
        first.hasPrefix("binary") ? 0 : 1
      case .scaleB:
        1
      default:
        arity
      }
    let decimalArguments = arguments.prefix(decimalArgumentCount)
    let operands = decimalArguments.compactMap { token -> Decimal128? in
      if token.utf8.first == UInt8(ascii: "[") {
        return Self.bitPattern(token).map { Decimal128(binaryEncoding: $0) }
      }
      // Intel always expects inputs rounded to nearest or even.
      return Decimal128(token, rounding: .toNearestOrEven) ?? decimalNaN(token)
    }
    guard operands.count == decimalArgumentCount else {
      return .sourceError("An operand was rejected")
    }

    var x: Decimal128 = operands.first ?? 0
    var y: Decimal128? = operands.count >= 2 ? operands[1] : nil
    let z: Decimal128? = operands.count == 3 ? operands[2] : nil
    switch operation {
    case .scaleB:
      let type = integerType ?? Int32.self
      guard
        let n = Self.integer(arguments[1], width: type.bitWidth),
        let exponent = type.init(exactly: n)
      else {
        return .skipped
      }
      y = Decimal128(exponent)
    case .decodeDecimal:
      guard let pattern = Self.bitPattern(arguments[0]) else {
        return .sourceError("Invalid bit pattern")
      }
      x.bitPattern = pattern
    default:
      break
    }
    var checkFlags = checkFlags(operation)
    var flags: DecimalFloatingPointStatusFlags = []
    let expected = words[resultIdx]

    func integer(
      rounding rule: FloatingPointRoundingRule,
      exact: Bool = false
    ) -> Int128 {
      guard let type = integerType else {
        preconditionFailure("Missing integer destination.")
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

    let actual: Any?
    switch operation {
    case .convertFromInt:
      let type: any FixedWidthInteger.Type =
        switch first {
        case "bid128_from_int32": Int32.self
        case "bid128_from_int64": Int64.self
        case "bid128_from_uint32": UInt32.self
        case "bid128_from_uint64": UInt64.self
        default: preconditionFailure("Unreachable.")
        }
      guard
        let n = Self.integer(
          arguments[0], width: type.bitWidth, isSigned: type.isSigned),
        let value = type.init(exactly: n)
      else {
        return .sourceError("Invalid integer operand")
      }
      actual = Decimal128(value, rounding: rounding, &flags)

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

    case .convertFromDecimalCharacter:
      let token = arguments[0]
      actual = Decimal128(token, rounding: rounding, &flags)

    case .convertToDecimalCharacter:
      // Intel reparses the formatted result before comparing it.
      actual =
        Decimal128(x.debugDescription, rounding: rounding, &flags)

    case .convertFormat where first.hasPrefix("binary"):
      let token = arguments[0]
      let isPattern = token.unicodeScalars.first == "["
      let source: (any BinaryFloatingPoint)?
      switch first {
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

    case .convertFormat:
      guard rounding == .toNearestOrEven else {
        return .skipped
      }
      checkFlags = false
      switch first {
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
      actual =
        evaluate(operation, (x, y, z), rounding: rounding, &flags)
    }
    if actual == nil && [
      .quantumExponent,
      .logB,
      .compareQuiet,
      .compareSignaling,
      .scaleB
    ].contains(operation) {
      return .skipped
    }

    let match: Bool
    switch actual {
    case nil where operation == .convertFromDecimalCharacter
        || operation == .convertToDecimalCharacter:
      match = false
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
        match = bits == pattern
          || (value.isNaN && !exactNaN && (bits ^ (1 << 127)) == pattern)
      } else {
        match = matchesDecimalText(
          value, expected, operands: operands, exactNaN: exactNaN)
      }
    case let value as UInt32:
      match = value == Self.bitPattern(expected, as: UInt32.self)
    case let value as UInt64:
      match = value == Self.bitPattern(expected, as: UInt64.self)
    case let value as UInt128 where
        operation == .convertFormat || operation == .encodeDecimal:
      match =
        value == (first == "bid128_to_binary80"
          ? Self.binary80BitPattern(expected)
          : Self.bitPattern(expected))
    case let value as FloatingPointClassification:
      match = value == Int(expected).flatMap { Self.classifications[$0] }
    case let value as Bool:
      match = expected == (value ? "1" : "0")
    case let value as Int128:
      guard
        let type = integerType,
        let n = Self.integer(
          expected, width: type.bitWidth, isSigned: type.isSigned)
      else {
        match = false
        break
      }
      if !type.isSigned && n < 0 {
        // Sign-extend the result from the destination's width.
        let shift = Int128.bitWidth - type.bitWidth
        let signedValue = (value << shift) >> shift
        match = n == signedValue
      } else {
        match = n == value
      }
    case let value as Int8:
      var parseFlags: DecimalFloatingPointStatusFlags = []
      let decimal: Decimal128? =
        if expected.utf8.first == UInt8(ascii: "[") {
          Self.bitPattern(expected)
            .map { Decimal128(binaryEncoding: $0) }
        } else {
          Decimal128(expected, &parseFlags)
        }
      match = parseFlags.isEmpty
        && decimal.flatMap(Int8.init(exactly:)) == value
    case let value as Int:
      if operation == .logB && first == "bid128_logb" {
        var parseFlags: DecimalFloatingPointStatusFlags = []
        let decimal: Decimal128? =
          if expected.utf8.first == UInt8(ascii: "[") {
            Self.bitPattern(expected)
              .map { Decimal128(binaryEncoding: $0) }
          } else {
            Decimal128(expected, &parseFlags)
          }
        match = parseFlags.isEmpty
          && decimal.flatMap(Int.init(exactly:)) == value
      } else {
        let width = first == "bid128_llquantexp" ? 64 : 32
        match = Int128(value) == Self.integer(expected, width: width)
      }
    default:
      fatalError("Not implemented")
    }

    if match && (!checkFlags || flags == expectedFlags) { return .passed }
    return .mismatch(
      actual: actual,
      actualFlags: flags,
      expectedFlags: checkFlags ? expectedFlags : nil)
  }
}
