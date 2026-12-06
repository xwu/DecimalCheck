import Foundation
import ArgumentParser
import DecimalCore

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
      let files: [URL]
      switch suite {
      case "cairo":
        let cairo = corpus.appending(path: "cairo")
        let paths =
          try FileManager.default.subpathsOfDirectory(atPath: cairo.path)
        files = paths.sorted()
            .filter { $0.hasSuffix(".txt") && $0.contains("_d128_") }
            .map { cairo.appending(path: $0) }
      case "ibm":
        let ibm = corpus.appending(path: "ibm")
        let index = try String(
          contentsOf: ibm.appending(path: "decQuad.decTest"),
          encoding: .utf8)
        files =
          index.matches(of: /(?m)^dectest:[ \t]+(\w+)/.ignoresCase())
          .map { ibm.appending(path: "\($0.1).decTest") }
      case "intel":
        files = [corpus.appending(path: "intel/readtest.in")]
      default:
        throw ValidationError("Suite must be 'cairo', 'ibm', 'intel', or 'all'")
      }

      var passed = 0
      var differences = 0
      var errors = 0
      var skipped = 0

      for file in files {
        let data = try Data(contentsOf: file, options: .mappedIfSafe)
        var context = [ // IBM file-level directives (default).
          "extended:": "1",
          "rounding:": "half_up",
        ]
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

          func visit(_ line: Int, _ text: String) {
            func error(_ reason: String) {
              errors += 1
              report("\(file.lastPathComponent):\(line): \(reason)")
            }

            let words: [String]
            if suite == "ibm" {
              words = text
                .matches(of: /'((?:[^']|'')*)'|"((?:[^"]|"")*)"|[^ \t]+/)
                .prefix { !$0.0.hasPrefix("--") }
                .map { match in
                  if let single = match.1 {
                    return single.replacingOccurrences(of: "''", with: "'")
                  }
                  if let double = match.2 {
                    return double.replacingOccurrences(of: "\"\"", with: "\"")
                  }
                  return String(match.0)
                }
            } else {
              words = text.utf8
                .split { $0 == UInt8(ascii: " ") || (9...13).contains($0) }
                .map { String(decoding: $0, as: UTF8.self) }
            }

            guard let first = words.first else { return }
            let mode = words.dropFirst().first ?? ""
            var integerType: Intel.IntegerType?
            let operation: StandardOperation
            let rounding: FloatingPointRoundingRule?

            if suite == "cairo" {
              guard let op = Cairo.operations[first] else {
                error("Unknown 'cairo' suite operation")
                return
              }
              operation = op
              rounding = Cairo.rounding[mode]
            } else if suite == "ibm" {
              let mode = mode.lowercased()
              if first.hasSuffix(":") {
                context[first.lowercased()] = mode
                return
              }
              guard
                mode != "abs", // IBS 'abs' signals on sNaN.
                IBM.context.allSatisfy({ context[$0.key] == $0.value }),
                !["half_down", "05up"].contains(context["rounding:"])
                  else {
                skipped += 1
                return
              }
              let op = mode == "tointegral"
                ? IBM.toIntegralOperations[context["rounding:"] ?? ""]
                : IBM.operations[mode]
              guard let op else {
                if IBM.unsupported.contains(mode) {
                  skipped += 1
                } else {
                  error("Unknown 'ibm' suite operation")
                }
                return
              }
              operation = op
              rounding = IBM.rounding[context["rounding:"] ?? ""]
            } else {
              assert(suite == "intel")
              if first.hasPrefix("--")
                  || first.hasPrefix("//")
                  || first.hasPrefix("#")
              { return }

              if let op = Intel.operations[first] {
                operation = op
              } else if first == "bid128_lrint" || first == "bid128_llrint" {
                guard let op = Intel.exactIntegerOperations[mode] else {
                  error("Missing or unexpected rounding mode")
                  return
                }
                operation = op
              } else if let (op, type) = Intel.integerConversions[first] {
                operation = op
                integerType = type
              } else {
                skipped += 1
                return
              }
              rounding = Intel.rounding[mode]
            }
            guard let rounding else {
              error("Missing or unexpected rounding mode")
              return
            }

            let arity = arity(operation)
            let resultIdx: Int
            if suite == "intel" {
              // Intel omits the arrow between operands and the expected result.
              resultIdx = arity + 2
              guard words.count > resultIdx else {
                error("Unexpected operand count or missing result")
                return
              }
            } else {
              resultIdx = arity + 3
              guard words.count > resultIdx, words[resultIdx - 1] == "->" else {
                error("Unexpected operand count or missing result")
                return
              }
            }

            let arguments = [String](words[2..<(arity + 2)])
            if suite == "ibm" && arguments.contains("#") {
              skipped += 1
              return
            }
            let conditions = words.dropFirst(resultIdx + 1)
            if suite == "intel" {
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
                  error("Missing or unexpected 'intel' longintsize")
                  return
                }
              case "bid128_llrint", "bid128_llround":
                integerType = Int64.self
              default:
                break
              }
            }
            if (operation == .remainder || operation == .truncatingRemainder)
                && conditions.contains("Division_impossible")
            {
              skipped += 1
              return
            }

            var expectedSyntaxError = false
            var expectedFlags: DecimalFloatingPointStatusFlags
            if suite == "cairo" {
              guard conditions.count <= 1 else {
                error("Unexpected extra 'cairo' fields")
                return
              }
              expectedFlags = []
              if let condition = conditions.first {
                for codeUnit in condition.utf8 {
                  guard let flag = Cairo.flags[codeUnit] else {
                    error("Unknown status flag")
                    return
                  }
                  expectedFlags.insert(flag)
                }
              }
            } else if suite == "ibm" {
              expectedFlags = []
              for condition in conditions {
                let condition = condition.lowercased()
                if operation == .convertFromDecimalCharacter
                  && condition == "conversion_syntax"
                {
                  expectedSyntaxError = true
                  continue
                }
                guard let flag = IBM.flags[condition] else {
                  error("Unknown status flag")
                  return
                }
                expectedFlags.insert(flag)
              }
            } else {
              assert(suite == "intel")
              expectedFlags = []
              let raw = conditions.first?.lowercased() ?? ""
              guard let status = UInt8(
                raw.hasPrefix("0x") ? String(raw.dropFirst(2)) : raw,
                radix: 16
              ), (0...63).contains(status) else {
                error("Unexpected 'intel' status flags")
                return
              }
              for (mask, flag) in Intel.flags where (status & mask) != 0 {
                expectedFlags.insert(flag)
              }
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
                suite == "ibm" ? arity : 1
              default:
                arity
              }
            let decimalArguments = arguments.prefix(decimalArgumentCount)
            if suite == "ibm"
                && [.copy, .abs, .negate, .copySign].contains(operation)
            {
              let skip = decimalArguments.contains { token in
                guard
                  token.unicodeScalars.first == "#",
                  let pattern = IBM.bitPattern(token)
                else { return false }
                return Decimal128(
                  decimalEncoding: pattern).decimalEncoding != pattern
              }
              if skip {
                skipped += 1
                return
              }
            }
            var inputFlags: DecimalFloatingPointStatusFlags = []
            var exceedsPrecision = false
            let operands = decimalArguments.compactMap { token -> Decimal128? in
              switch (suite, token.unicodeScalars.first) {
              case ("ibm", "#"):
                return IBM.bitPattern(token)
                  .map { Decimal128(decimalEncoding: $0) }
              case ("intel", "["):
                return Intel.bitPattern(token)
                  .map { Decimal128(binaryEncoding: $0) }
              default:
                break
              }
              if token == "Q" { return Decimal128.nan }
              if token == "S" { return Decimal128.signalingNaN }
              // Intel always expects *inputs* rounded to nearest or even.
              let rounding_ = suite == "intel" ? .toNearestOrEven : rounding
              if let value =
                Decimal128(token, rounding: rounding_, &inputFlags)
              {
                if suite == "ibm", value.isFinite, token.utf8.count > 34 {
                  // Discarding trailing zeros can change the quantum without
                  // raising inexact.
                  let digits = token.unicodeScalars
                    .prefix { $0 != "e" && $0 != "E" }
                    .lazy.filter { ("0"..."9").contains($0) }
                    .drop { $0 == "0" }
                  if !digits.dropFirst(34).isEmpty { exceedsPrecision = true }
                }
                return value
              }
              // IBM and Intel write the payload as a decimal suffix.
              guard let nan = token.wholeMatch(
                of: /([+-]?)([sq]?nan)([0-9]*)/.ignoresCase()
              ) else {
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
            guard operands.count == decimalArgumentCount else {
              error("An operand was rejected")
              return
            }

            if suite == "ibm"
              && (inputFlags.contains(.inexact) || exceedsPrecision)
            {
              skipped += 1
              return
            }

            var x: Decimal128 = operands.first ?? 0
            var y: Decimal128? = operands.count >= 2 ? operands[1] : nil
            let z: Decimal128? = operands.count == 3 ? operands[2] : nil
            switch operation {
            case .scaleB:
              if suite == "ibm" {
                guard
                  let y,
                  y.hasSameQuantum(as: 1),
                  y.magnitude <= 12356
                else {
                  skipped += 1
                  return
                }
              } else if suite == "intel" {
                let type = integerType ?? Int32.self
                guard
                  let n = Intel.integer(arguments[1], width: type.bitWidth),
                  let exponent = type.init(exactly: n)
                else {
                  skipped += 1
                  return
                }
                y = Decimal128(exponent)
              } else {
                assertionFailure("Unreachable.")
              }
            case .decodeDecimal:
              guard let pattern = Intel.bitPattern(arguments[0]) else {
                error("Invalid bit pattern")
                return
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
                let n = Intel.integer(
                  arguments[0], width: type.bitWidth, isSigned: type.isSigned),
                let value = type.init(exactly: n)
              else {
                error("Invalid integer operand")
                return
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
              if suite == "ibm" && token.unicodeScalars.first == "#" {
                guard let pattern = IBM.bitPattern(token) else {
                  error("Invalid bit pattern")
                  return
                }
                actual = Decimal128(decimalEncoding: pattern)
              } else {
                actual = Decimal128(token, rounding: rounding, &flags)
              }

            case .convertToDecimalCharacter where suite == "intel":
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
                  ? Intel.bitPattern(token, as: UInt32.self)
                      .map(Float.init(bitPattern:))
                  : Float(token)
              case "binary64_to_bid128":
                source = isPattern
                  ? Intel.bitPattern(token, as: UInt64.self)
                      .map(Double.init(bitPattern:))
                  : Double(token)
              case "binary80_to_bid128":
                source = Intel.binary80BitPattern(token)
                  .map(MockFloat80.init(bitPattern:))
                // Intel assigns values to unsupported x87 encodings.
                if let source, !source.isCanonical {
                  skipped += 1
                  return
                }
              case "binary128_to_bid128":
                source = Intel.bitPattern(token)
                  .map(MockFloat128.init(bitPattern:))
              default:
                preconditionFailure("Unexpected binary format")
              }
              guard let source else {
                error("Invalid binary operand")
                return
              }
              actual = Decimal128(nearest: source, rounding: rounding, &flags)

            case .convertFormat:
              guard rounding == .toNearestOrEven else {
                skipped += 1
                return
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
              skipped += 1
              return
            }

            let match: Bool
            switch actual {
            case nil where operation == .convertFromDecimalCharacter:
              match = expectedSyntaxError
            case nil where operation == .convertToDecimalCharacter:
              fallthrough
            case _ where expectedSyntaxError:
              match = false
            case let value as Decimal128:
              let scalars = expected.unicodeScalars
              let leading = scalars.first
              let sign: FloatingPointSign = leading == "-" ? .minus : .plus
              let exactNaN = [
                .copy, .abs, .negate, .copySign,
                .convertFormat,
                .convertFromDecimalCharacter,
                .convertToDecimalCharacter,
                .decodeDecimal,
              ].contains(operation)

              let pattern: UInt128? =
                switch (suite, leading) {
                case ("ibm", "#"): IBM.bitPattern(expected)
                case ("intel", "["): Intel.bitPattern(expected)
                default: nil
                }
              if let pattern {
                let bits = suite == "ibm"
                  ? value.decimalEncoding : value.binaryEncoding
                match = bits == pattern
                  || (value.isNaN && !exactNaN
                    && (bits ^ (1 << 127)) == pattern)
                break
              }
              if !value.isCanonical {
                match = false
              } else if !value.isFinite {
                guard scalars.allSatisfy(\.isASCII) else {
                  match = false
                  break
                }
                if value.isInfinite {
                  let inf = /[+-]?inf(?:inity)?/.ignoresCase()
                    .matchingSemantics(.unicodeScalar)
                  match = value.sign == sign
                    && expected.wholeMatch(of: inf) != nil
                  break
                }
                if scalars.elementsEqual(["Q"]) {
                  match = !value.isSignalingNaN
                  break
                }
                let nan = /[+-]?(?:(s)|q)?nan([0-9]*)/.ignoresCase()
                  .matchingSemantics(.unicodeScalar)
                guard
                  let m = expected.wholeMatch(of: nan),
                  value.isSignalingNaN == (m.1 != nil),
                  let payload = m.2.isEmpty ? 0 : UInt128(m.2)
                else {
                  match = false
                  break
                }
                let mask: UInt128 = (1 << 110) - 1
                let actualPayload = value.bitPattern & mask
                if exactNaN {
                  match = actualPayload == payload && value.sign == sign
                } else {
                  // The corpus may have selected a different NaN operand.
                  let payloads =
                    operands.lazy.filter(\.isNaN)
                      .map { $0.bitPattern & mask }
                  match = actualPayload == payload
                    || (payloads.contains(actualPayload)
                      && payloads.contains(payload))
                }
              } else {
                let magnitude = scalars.dropFirst(
                  leading == "-" || leading == "+" ? 1 : 0)
                let parts = magnitude.split(
                  maxSplits: 1,
                  omittingEmptySubsequences: false
                ) { $0 == "e" || $0 == "E" }
                let significand = parts[0].split(
                  separator: ".",
                  maxSplits: 1,
                  omittingEmptySubsequences: false)

                var digits = significand[0]
                if significand.count == 2 {
                  digits.append(contentsOf: significand[1])
                }
                guard
                  (digits.allSatisfy { ("0"..."9").contains($0) }),
                  let c = UInt128(Substring(digits)),
                  let e = parts.count == 1 ? 0 : Int(Substring(parts[1]))
                else {
                  match = false
                  break
                }
                let (quantum, overflow) =
                  e.subtractingReportingOverflow(
                    significand.count == 2 ? significand[1].count : 0)
                match = !overflow
                  && Int(value.exponentBitPattern) - 6176 == quantum
                  && value.significandBitPattern == c
                  && value.sign == sign
              }
            case let value as UInt32:
              match = value == Intel.bitPattern(expected, as: UInt32.self)
            case let value as UInt64:
              match = value == Intel.bitPattern(expected, as: UInt64.self)
            case let value as UInt128 where
                suite == "ibm" && operation == .encodeDecimal:
              match = x.isCanonical && value == IBM.bitPattern(expected)
            case let value as UInt128 where
                operation == .convertFormat || operation == .encodeDecimal:
              match =
                value == (first == "bid128_to_binary80"
                  ? Intel.binary80BitPattern(expected)
                  : Intel.bitPattern(expected))
            case let value as FloatingPointClassification:
              match = value == (
                suite == "ibm"
                  ? IBM.classifications[expected]
                  : Int(expected).flatMap { Intel.classifications[$0] })
            case let value as Bool:
              match = expected == (value ? "1" : "0")
            case let value as Int128:
              guard
                let type = integerType,
                let n = Intel.integer(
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
                switch (suite, expected.unicodeScalars.first) {
                case ("ibm", "#"):
                  IBM.bitPattern(expected)
                    .map { Decimal128(decimalEncoding: $0) }
                case ("intel", "["):
                  Intel.bitPattern(expected)
                    .map { Decimal128(binaryEncoding: $0) }
                default:
                  Decimal128(expected, &parseFlags)
                }
              match = parseFlags.isEmpty
                && decimal.flatMap(Int8.init(exactly:)) == value
            case let value as Int:
              if operation == .logB
                && (suite == "ibm" || first == "bid128_logb")
              {
                var parseFlags: DecimalFloatingPointStatusFlags = []
                let decimal: Decimal128? =
                  switch (suite, expected.unicodeScalars.first) {
                  case ("ibm", "#"):
                    IBM.bitPattern(expected)
                      .map { Decimal128(decimalEncoding: $0) }
                  case ("intel", "["):
                    Intel.bitPattern(expected)
                      .map { Decimal128(binaryEncoding: $0) }
                  default:
                    Decimal128(expected, &parseFlags)
                  }
                match = parseFlags.isEmpty
                  && decimal.flatMap(Int.init(exactly:)) == value
              } else if suite == "intel" {
                let width = first == "bid128_llquantexp" ? 64 : 32
                match = Int128(value) == Intel.integer(expected, width: width)
              } else {
                match = Int128(value) == Int128(expected)
              }
            default:
              fatalError("Not implemented")
            }

            if match && (!checkFlags || flags == expectedFlags) {
              passed += 1
            } else {
              differences += 1
              let result =
                if let actual {
                  String(reflecting: actual)
                } else {
                  "nil"
                }
              let status = checkFlags
                ? "flags \(flags.rawValue) (expected \(expectedFlags.rawValue))"
                : "flags not checked"
              report(
                "\(file.lastPathComponent):\(line): \(text) | actual \(result), \(status)")
            }
          }

          visit(line, String(decoding: bytes, as: UTF8.self))
          start = end + 1
          line += 1
        }
      }
      guard passed + differences + errors + skipped > 0 else {
        throw ValidationError("No '\(suite)' test cases in \(corpus.path)")
      }
      report("\(suite): \(passed) passed, \(differences) differences, \(errors) source errors, \(skipped) skipped")
      failed = failed || differences != 0 || errors != 0
    }
    return failed
  }

  func run() throws {
    if try check({ print($0) }) {
      throw ExitCode.failure
    }
  }
}
