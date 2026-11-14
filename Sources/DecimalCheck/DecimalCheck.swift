import Foundation
import ArgumentParser
import DecimalCore

enum StandardOperation {
  // IEEE 754-2019 §5.3
  case roundToIntegralTiesToEven
  case roundToIntegralTiesToAway
  case roundToIntegralTowardZero
  case roundToIntegralTowardPositive
  case roundToIntegralTowardNegative
  case roundToIntegralAwayFromZero // Non-standard.
  case roundToIntegralExact
  case nextUp
  case nextDown
  case remainder
  case truncatingRemainder // Non-standard.
  case quantize
  case quantum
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

// - MARK: Mappings.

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
    "bid128_nextup": .nextUp,
    "bid128_nextdown": .nextDown,
    "bid128_scalbn": .scaleB,
    "bid128_scalbln": .scaleB,
    "bid128_ldexp": .scaleB,
    "bid128_logb": .logB,
    "bid128_ilogb": .logB,
    "bid128_round_integral_exact": .roundToIntegralExact,
    "bid128_round_integral_nearest_even": .roundToIntegralTiesToEven,
    "bid128_round_integral_nearest_away": .roundToIntegralTiesToAway,
    "bid128_round_integral_zero": .roundToIntegralTowardZero,
    "bid128_round_integral_positive": .roundToIntegralTowardPositive,
    "bid128_round_integral_negative": .roundToIntegralTowardNegative,
    "bid128_from_string": .convertFromDecimalCharacter,
    "bid128_from_int32": .convertFromInt,
    "bid128_from_int64": .convertFromInt,
    "bid128_from_uint32": .convertFromInt,
    "bid128_from_uint64": .convertFromInt,
    "binary32_to_bid128": .convertFormat,
    "binary64_to_bid128": .convertFormat,
    "bid128_to_binary32": .convertFormat,
    "bid128_to_binary64": .convertFormat,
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
              rounding = .toNearestOrEven // Placeholder.
            } else {
              assert(suite == "intel")
              rounding = .toNearestOrEven // Placeholder.
            }

            var flags: DecimalFloatingPointStatusFlags = []
            let x: Decimal128 = 0 // Placeholders.
            let y: Decimal128 = 0
            let z: Decimal128 = 0
            let result: Decimal128
            switch operation {
            case .addition:
              result = x.adding(y, rounding: rounding!, &flags) // FIXME: Guard on `rounding` being non-nil.
            default:
              error("") // Placeholder.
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
