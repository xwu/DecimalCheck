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
        files =
          try FileManager.default.subpathsOfDirectory(atPath: cairo.path)
            .sorted()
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
      guard !files.isEmpty else {
        throw ValidationError("No \(suite) files found")
      }

      var passed = 0
      var differences = 0
      var errors = 0
      var skipped = 0

      for file in files {
        var context = [ // IBM file-level directives (default).
          "extended:": "1",
          "rounding:": "half_up",
        ]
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
            var operation: StandardOperation = .abs // Placeholder.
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
                mode != "abs", // IBS 'abs' signals on sNaN
                IBM.context.allSatisfy({ context[$0.key] == $0.value }),
                !["half_down", "05up"].contains(context["rounding:"])
                  else {
                skipped += 1
                return
              }
              guard let op = IBM.operations[mode] else {
                error("Unknown 'ibm' suite operation")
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

              let crossFormat: Set<String> = [
                "binary32_to_bid128",
                "binary64_to_bid128",
                "bid_to_dpd128",
                "bid_dpd_to_bid128",
              ]
              if first.hasPrefix("bid128_")
                  || crossFormat.contains(first) {
                guard let op = Intel.operations[first] else {
                  skipped += 1
                  return
                }
                operation = op
                rounding = Intel.rounding[mode]
              } else {
                skipped += 1
                return
              }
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
            if (operation == .remainder || operation == .truncatingRemainder)
                && conditions.contains("Division_impossible")
            {
              skipped += 1
              return
            }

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
                guard let flag = IBM.flags[condition.lowercased()] else {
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

            switch operation {
            case .convertFromInt: fallthrough
            case .convertFromDecimalCharacter: fallthrough
            case .convertFormat:
              fatalError("Not implemented")
            default:
              break
            }
            let operands = arguments
              .prefix(operation == .scaleB ? 1 : arity)
              .compactMap { (token: String) -> Decimal128? in
                if token.hasPrefix("#") {
                  let hexDigits = Array(token.utf8.dropFirst())
                  guard hexDigits.count == 32 else { return nil }
                  let pattern = UInt128(
                    String(decoding: hexDigits, as: UTF8.self),
                    radix: 16)
                  return pattern.map { Decimal128(decimalEncoding: $0) }
                }
                if token.hasPrefix("[") {
                  guard token.hasSuffix("]") else { return nil }
                  let hexDigits = Array(token.utf8
                    .dropFirst()
                    .dropLast()
                    .filter { $0 != UInt8(ascii: ",") })
                  guard hexDigits.count == 32 else { return nil }
                  let pattern = UInt128(
                    String(decoding: hexDigits, as: UTF8.self),
                    radix: 16)
                  return pattern.map { Decimal128(binaryEncoding: $0) }
                }
                if token == "Q" { return Decimal128.nan }
                if token == "S" { return Decimal128.signalingNaN }
                // Intel always expects *inputs* rounded to nearest or even.
                let rounding_ = suite == "intel" ? .toNearestOrEven : rounding
                if let value = Decimal128(token, rounding: rounding_) {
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
            guard operands.count == (operation == .scaleB ? 1 : arity) else {
              error("An operand was rejected")
              return
            }

            let x: Decimal128 = operands.first ?? 0
            var y: Decimal128? = operands.count >= 2 ? operands[1] : nil
            var z: Decimal128? = operands.count == 3 ? operands[2] : nil
            var flags: DecimalFloatingPointStatusFlags = []
            let actual =
              evaluate(operation, (x, y, z), rounding: rounding, &flags)
            if operation == .logB && actual == nil {
              skipped += 1
              return
            }
          }

          visit(line, String(decoding: bytes, as: UTF8.self))
          start = end + 1
          line += 1
        }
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
