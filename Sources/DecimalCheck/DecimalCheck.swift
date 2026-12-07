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

func match(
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

// IBM and Intel write NaN payloads as a decimal suffix.
func nan(_ token: String) -> Decimal128? {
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
            report("\(file.lastPathComponent):\(line): \(text) | actual: \(result), \(status)")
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
        try read(corpus.appending(path: "intel/readtest.in")) {
          intel.visit($0)
        }
      default:
        throw ValidationError("Suite must be 'cairo', 'ibm', 'intel', or 'all'")
      }

      guard passed + mismatches + errors + skipped > 0 else {
        throw ValidationError("No '\(suite)' test cases in \(corpus.path)")
      }
      report("\(suite): \(passed) passed, \(skipped) skipped, \(errors) source errors, \(mismatches) mismatches")
      failed = failed || mismatches != 0
    }
    return failed
  }

  func run() throws {
    if try check({ print($0) }) {
      throw ExitCode.failure
    }
  }
}
