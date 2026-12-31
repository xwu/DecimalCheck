import Benchmark
import DecimalCore
import Foundation

// MARK: - Parameters
//
// The operands follow the description in DecimalAnnex's README, with ranges
// that it leaves open as given in xwu/DecimalCheck#1.

/// The number of operands in a pool, large enough that branch predictors can't
/// learn the sequence of operands.
let poolSize = 65536

/// The number of operations in a benchmark iteration.
///
/// Each iteration processes the next `batchSize` operands of the pool, so the
/// reported wall clock and instruction count of an iteration are for
/// `batchSize` operations. Short iterations keep the median robust against
/// preemption on machines that aren't otherwise idle.
let batchSize = 4096

/// The seeds of the generators for the everyday and wide pools.
let everydaySeed: UInt64 = 0x00DE_C1A1
let wideSeed: UInt64 = 0x0000_1DE5

/// The coefficients of everyday amounts in cents: 0.01 through 10,000.00.
let centsCoefficients = 1...1_000_000

/// Everyday whole numbers in 7/8 of draws.
let wholeNumbers = 1...100

/// Everyday whole numbers in the remaining 1/8 of draws.
let largerWholeNumbers = 101...10_000

/// The decimal places of everyday fractions of magnitude less than one.
let fractionPlaces = 2...8

/// The number of significand digits of wide operands.
let wideDigits = 17...34

/// The adjusted exponents of wide operands in 7/8 of draws.
let wideAdjustedExponents = -6...16

/// The adjusted exponents of wide operands in 7/64 of draws.
let wideOutlyingAdjustedExponents = -24...64

/// The quantum exponents of wide operands in the remaining 1/64 of draws.
let wideQuantumExponents = -6176...6111

// MARK: - Operands

/// A small seeded generator, so that every run with the same toolchain sees the
/// same operands.
struct SplitMix64: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z &>> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z &>> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z &>> 31)
  }
}

@inline(always)
func measure(_ benchmark: Benchmark, _ body: (Int) -> Void) {
  for j in benchmark.scaledIterations {
    // Benchmark closures are called once per iteration, so the batch is chosen
    // by the iteration count.
    let start =
      (benchmark.currentIteration + j) % (poolSize / batchSize) * batchSize
    for i in start..<start + batchSize { body(i) }
  }
}

/// Returns a random sign, negative half of the time.
func sign(_ rng: inout SplitMix64) -> String {
  Bool.random(using: &rng) ? "-" : ""
}

/// Returns an "everyday" operand: an amount in cents (50%), a whole number
/// (25%), or a fraction of magnitude less than one (25%).
func everydayText(_ rng: inout SplitMix64) -> String {
  let coefficient: Int
  let exponent: Int
  switch Int.random(in: 0..<4, using: &rng) {
  case 0, 1:
    coefficient = .random(in: centsCoefficients, using: &rng)
    exponent = -2
  case 2:
    let range =
      Int.random(in: 0..<8, using: &rng) < 7 ? wholeNumbers : largerWholeNumbers
    coefficient = .random(in: range, using: &rng)
    exponent = 0
  default:
    let places = Int.random(in: fractionPlaces, using: &rng)
    var limit = 1
    for _ in 0..<places { limit *= 10 }
    coefficient = .random(in: 1..<limit, using: &rng)
    exponent = -places
  }
  return sign(&rng) + String(coefficient) + "E" + String(exponent)
}

/// Returns a "wide" operand, with nonzero first and last significand digits
/// and an exponent drawn from one of three ranges in 7/8, 7/64, and 1/64 of
/// draws.
func wideText(_ rng: inout SplitMix64) -> String {
  let digits = Int.random(in: wideDigits, using: &rng)
  var coefficient = String(Int.random(in: 1..<10, using: &rng))
  for _ in 1..<digits - 1 {
    coefficient.append(String(Int.random(in: 0..<10, using: &rng)))
  }
  coefficient.append(String(Int.random(in: 1..<10, using: &rng)))
  let exponent: Int
  switch Int.random(in: 0..<64, using: &rng) {
  case 0..<56:
    exponent =
      Int.random(in: wideAdjustedExponents, using: &rng) - (digits - 1)
  case 56..<63:
    exponent =
      Int.random(in: wideOutlyingAdjustedExponents, using: &rng)
      - (digits - 1)
  default:
    exponent = Int.random(in: wideQuantumExponents, using: &rng)
  }
  return sign(&rng) + coefficient + "E" + String(exponent)
}

struct Pool {
  let a: [Decimal128]
  let b: [Decimal128]
  let c: [Decimal128]

  /// Creates a pool of operands made by `make`, keeping only those for which
  /// `isIncluded` is true.
  init(
    seed: UInt64,
    _ make: (inout SplitMix64) -> String,
    where isIncluded: (Decimal128) -> Bool = { _ in true }
  ) {
    var rng = SplitMix64(state: seed)
    var a: [Decimal128] = []
    a.reserveCapacity(poolSize)
    while a.count < poolSize {
      let value = Decimal128(make(&rng))!
      if isIncluded(value) { a.append(value) }
    }
    self.a = a
    b = a.shuffled(using: &rng)
    c = a.shuffled(using: &rng)
  }
}

let benchmarks: @Sendable () -> Void = {
  let configuration = Benchmark.Configuration(
    // Malloc counters are left out because their hooks add to the wall clock;
    // pass `--metric mallocCountTotal` to count allocations in a separate run.
    metrics: [.wallClock, .instructions],
    timeUnits: .nanoseconds,
    units: [.instructions: .count, .mallocCountTotal: .count],
    maxDuration: .seconds(2))

  let everyday = Pool(seed: everydaySeed, everydayText)
  let wide = Pool(seed: wideSeed, wideText)
  let cent = Decimal128("0.01")!

  // The cost of the loop and of passing an operand to `blackHole` alone.
  Benchmark("Loop overhead", configuration: configuration) { benchmark in
    let a = everyday.a
    measure(benchmark) { i in blackHole(a[i]) }
  }

  let pools: [(String, Pool, UInt64, (inout SplitMix64) -> String)] = [
    ("", everyday, everydaySeed, everydayText),
    (" (wide)", wide, wideSeed, wideText),
  ]
  for (suffix, pool, seed, make) in pools {
    // Operands are prepared here, outside the closures, which are measured.
    let magnitudes = pool.a.map(\.magnitude)
    let text = pool.a.map(\.description)
    // The `Foundation.Decimal` rows use a pool drawn the same way but keeping
    // only values that it represents exactly.
    let representable = Pool(seed: seed, make) { Decimal(exactly: $0) != nil }
    let foundationA = representable.a.map { Decimal(exactly: $0)! }
    let foundationB = representable.b.map { Decimal(exactly: $0)! }
    // Keep values whose integer parts fit in Int and, for conversion from
    // Double, values that convert to a finite, nonzero Double.
    let integerOperands = Pool(seed: seed, make) {
      Int(exactly: $0.rounded(.towardZero)) != nil
    }.a
    let doubles = Pool(seed: seed, make) {
      let value = Double(nearest: $0)
      return value.isFinite && !value.isZero
    }.a.map { Double(nearest: $0) }

    // The operations in DecimalAnnex's README tables.
    Benchmark("Add\(suffix)", configuration: configuration) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i] + b[i]) }
    }
    Benchmark("Subtract\(suffix)", configuration: configuration) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i] - b[i]) }
    }
    Benchmark("Multiply\(suffix)", configuration: configuration) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i] * b[i]) }
    }
    Benchmark("Divide\(suffix)", configuration: configuration) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i] / b[i]) }
    }
    Benchmark(
      "Fused multiply-add\(suffix)", configuration: configuration
    ) { benchmark in
      let (a, b, c) = (pool.a, pool.b, pool.c)
      measure(benchmark) { i in blackHole(c[i].addingProduct(a[i], b[i])) }
    }
    // Each iteration sums one batch, so that the total grows as in use.
    Benchmark("Sum\(suffix)", configuration: configuration) { benchmark in
      let a = pool.a
      var sum = Decimal128.zero
      measure(benchmark) { i in sum += a[i] }
      blackHole(sum)
    }
    Benchmark("Sum of products\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (pool.a, pool.b)
      var sum = Decimal128.zero
      measure(benchmark) { i in sum.addProduct(a[i], b[i]) }
      blackHole(sum)
    }
    Benchmark("Square root\(suffix)", configuration: configuration) {
      benchmark in
      measure(benchmark) { i in blackHole(magnitudes[i].squareRoot()) }
    }
    Benchmark("IEEE remainder\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i].remainder(dividingBy: b[i])) }
    }
    Benchmark(
      "Round to integer, ties away\(suffix)", configuration: configuration
    ) { benchmark in
      let a = pool.a
      measure(benchmark) { i in
        blackHole(a[i].rounded(.toNearestOrAwayFromZero))
      }
    }

    // The same operations on `Foundation.Decimal`, where it has them.
    Benchmark("Foundation add\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (foundationA, foundationB)
      measure(benchmark) { i in blackHole(a[i] + b[i]) }
    }
    Benchmark("Foundation subtract\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (foundationA, foundationB)
      measure(benchmark) { i in blackHole(a[i] - b[i]) }
    }
    Benchmark("Foundation sum\(suffix)", configuration: configuration) {
      benchmark in
      let a = foundationA
      var sum = Decimal()
      measure(benchmark) { i in sum += a[i] }
      blackHole(sum)
    }
    Benchmark("Foundation multiply\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (foundationA, foundationB)
      measure(benchmark) { i in blackHole(a[i] * b[i]) }
    }
    Benchmark("Foundation divide\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (foundationA, foundationB)
      measure(benchmark) { i in blackHole(a[i] / b[i]) }
    }
    Benchmark(
      "Foundation round to integer, ties away\(suffix)",
      configuration: configuration
    ) { benchmark in
      measure(benchmark) { i in
        var source = foundationA[i]
        var result = Decimal()
        NSDecimalRound(&result, &source, 0, .plain)
        blackHole(result)
      }
    }

    // Conversion to and from text.
    Benchmark(
      "Convert text to decimal\(suffix)", configuration: configuration
    ) { benchmark in
      measure(benchmark) { i in blackHole(Decimal128(text[i])) }
    }
    Benchmark(
      "Convert decimal to text\(suffix)", configuration: configuration
    ) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].description) }
    }

    // Other arithmetic, comparisons, and properties.
    Benchmark(
      "Truncating remainder\(suffix)", configuration: configuration
    ) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in
        blackHole(a[i].truncatingRemainder(dividingBy: b[i]))
      }
    }
    Benchmark(
      "Round to integer, ties even\(suffix)", configuration: configuration
    ) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].rounded(.toNearestOrEven)) }
    }
    Benchmark(
      "Round to integer, toward zero\(suffix)", configuration: configuration
    ) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].rounded(.towardZero)) }
    }
    Benchmark("Quantize to 0.01\(suffix)", configuration: configuration) {
      benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].quantized(by: cent)) }
    }
    Benchmark("Scale by 10^2\(suffix)", configuration: configuration) {
      benchmark in
      let a = pool.a
      measure(benchmark) { i in
        blackHole(Decimal128(sign: .plus, exponent: 2, significand: a[i]))
      }
    }
    Benchmark("Next up\(suffix)", configuration: configuration) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].nextUp) }
    }
    Benchmark("Equal\(suffix)", configuration: configuration) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i] == b[i]) }
    }
    Benchmark("Less than\(suffix)", configuration: configuration) { benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i] < b[i]) }
    }
    Benchmark("Total order\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in
        blackHole(a[i].isTotallyOrdered(belowOrEqualTo: b[i]))
      }
    }
    Benchmark("Same quantum\(suffix)", configuration: configuration) {
      benchmark in
      let (a, b) = (pool.a, pool.b)
      measure(benchmark) { i in blackHole(a[i].hasSameQuantum(as: b[i])) }
    }
    Benchmark("Classify\(suffix)", configuration: configuration) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].floatingPointClass) }
    }
    Benchmark("Exponent\(suffix)", configuration: configuration) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(a[i].exponent) }
    }
    Benchmark("Hash\(suffix)", configuration: configuration) { benchmark in
      let a = pool.a
      measure(benchmark) { i in
        var hasher = Hasher()
        a[i].hash(into: &hasher)
        blackHole(hasher.finalize())
      }
    }

    // Conversion to and from other numeric types.
    Benchmark("Convert decimal to Int\(suffix)", configuration: configuration) {
      benchmark in
      measure(benchmark) { i in blackHole(Int(integerOperands[i])) }
    }
    Benchmark(
      "Convert decimal to Double\(suffix)", configuration: configuration
    ) { benchmark in
      let a = pool.a
      measure(benchmark) { i in blackHole(Double(nearest: a[i])) }
    }
    Benchmark(
      "Convert Double to decimal, shortest\(suffix)", configuration: configuration
    ) { benchmark in
      measure(benchmark) { i in blackHole(Decimal128(shortest: doubles[i])) }
    }
    Benchmark(
      "Convert Double to decimal, nearest\(suffix)", configuration: configuration
    ) { benchmark in
      measure(benchmark) { i in blackHole(Decimal128(nearest: doubles[i])) }
    }
  }

  // Other operations, over the everyday pool.
  let text = everyday.a.map(\.description)
  let foundation = everyday.a.map(Decimal.init)
  let products = zip(everyday.a, everyday.b).map { $0 * $1 }

  Benchmark(
    "Foundation convert text to decimal", configuration: configuration
  ) { benchmark in
    measure(benchmark) { i in blackHole(Decimal(string: text[i])) }
  }
  Benchmark(
    "Foundation convert decimal to text", configuration: configuration
  ) { benchmark in
    measure(benchmark) { i in blackHole(foundation[i].description) }
  }
  Benchmark(
    "Quantize product to 0.01", configuration: configuration
  ) { benchmark in
    measure(benchmark) { i in blackHole(products[i].quantized(by: cent)) }
  }

  // Same-quantum operands, signed amounts in cents.
  let cents = Pool(
    seed: everydaySeed,
    { rng in
      let coefficient = Int.random(in: centsCoefficients, using: &rng)
      return sign(&rng) + String(coefficient) + "E-2"
    })
  Benchmark("Add (same quantum)", configuration: configuration) { benchmark in
    let (a, b) = (cents.a, cents.b)
    measure(benchmark) { i in blackHole(a[i] + b[i]) }
  }
  Benchmark("Subtract (same quantum)", configuration: configuration) {
    benchmark in
    let (a, b) = (cents.a, cents.b)
    measure(benchmark) { i in blackHole(a[i] - b[i]) }
  }
  Benchmark("Equal (same quantum)", configuration: configuration) { benchmark in
    let (a, b) = (cents.a, cents.b)
    measure(benchmark) { i in blackHole(a[i] == b[i]) }
  }
  Benchmark("Less than (same quantum)", configuration: configuration) {
    benchmark in
    let (a, b) = (cents.a, cents.b)
    measure(benchmark) { i in blackHole(a[i] < b[i]) }
  }
  Benchmark("Total order (same quantum)", configuration: configuration) {
    benchmark in
    let (a, b) = (cents.a, cents.b)
    measure(benchmark) { i in
      blackHole(a[i].isTotallyOrdered(belowOrEqualTo: b[i]))
    }
  }

  // Conversion from integers.
  var integerRNG = SplitMix64(state: everydaySeed)
  let integers = (0..<poolSize).map { _ in
    Int64.random(in: .min ... .max, using: &integerRNG)
  }
  Benchmark(
    "Convert Int64 to decimal (full range)", configuration: configuration
  ) { benchmark in
    measure(benchmark) { i in blackHole(Decimal128(integers[i])) }
  }
  let wideIntegers = wide.a.map(\.significandBitPattern)
  Benchmark(
    "Convert UInt128 to decimal (17–34 digits)", configuration: configuration
  ) { benchmark in
    measure(benchmark) { i in blackHole(Decimal128(wideIntegers[i])) }
  }
  let fullWidthIntegers = (0..<poolSize).map { _ in
    UInt128.random(in: .min ... .max, using: &integerRNG)
  }
  Benchmark(
    "Convert UInt128 to decimal (full range)", configuration: configuration
  ) { benchmark in
    measure(benchmark) { i in blackHole(Decimal128(fullWidthIntegers[i])) }
  }
}
