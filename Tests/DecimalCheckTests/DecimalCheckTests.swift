import Foundation
import Testing
@testable import DecimalCheck

func check(
  _ suite: String,
  _ files: [String: String]
) throws -> (failed: Bool, report: [String]) {
  let root = FileManager.default.temporaryDirectory
    .appending(path: UUID().uuidString)
  let directory = root.appending(path: suite)
  try FileManager.default.createDirectory(
    at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: root) }
  for (name, text) in files {
    try Data(text.utf8).write(to: directory.appending(path: name))
  }
  let command = try DecimalCheck.parse([root.path, "--suite", suite])
  var report: [String] = []
  let failed = try command.check { report.append($0) }
  return (failed, report)
}

@Test func `IBM file missing`() throws {
  let error = try #require(throws: CocoaError.self) {
    try check("ibm", [
      "decQuad.decTest": "dectest: present\ndectest: missing",
      "present.decTest": """
        precision: 34
        maxexponent: 6144
        minexponent: -6143
        clamp: 1
        a add 1 1 -> 2
        """,
    ])
  }
  #expect(error.code == .fileReadNoSuchFile)
  #expect(error.url?.lastPathComponent == "missing.decTest")
}

@Test func `IBM directives are scoped to each file`() throws {
  let context = """
    precision: 34
    maxexponent: 6144
    minexponent: -6143
    clamp: 1
    """
  let result = try check("ibm", [
    "decQuad.decTest": "dectest: first\ndectest: second",
    "first.decTest": """
      \(context)
      a tointegralx 1.5 -> 2 Inexact Rounded
      rounding: floor
      b tointegralx 1.5 -> 1 Inexact Rounded
      """,
    "second.decTest": """
      \(context)
      c tointegralx 1.5 -> 2 Inexact Rounded
      """,
  ])
  #expect(!result.failed)
  #expect(result.report == ["ibm: 3 passed, 0 skipped, 0 source errors, 0 mismatches"])
}

@Test func `empty suite`() {
  #expect(throws: (any Error).self) {
    try check("cairo", [:])
  }
  #expect(throws: (any Error).self) {
    try check("intel", ["readtest.in": "-- empty"])
  }
}

@Test func `Cairo arithmetic rows`() throws {
  let rows = [
    "\u{feff}d128* =0 -0E-2 +1E0 -> -0E-2",
    "d128* =0 -0E-2 +1E0 -> +0E-2",
    "d128* =0 -0E-2 +1E0 -> -0E0",
    "d128*- =0 +2E0 +3E0 +7E0 -> -1E0",
    "d128V =0 S -> Q i",
    "d128V =0 S -> Q",
    "d128+ =0 Q +1E0 -> NaN",
    "d128+ =0 NaN42 +1E0 -> NaN42",
  ].joined(separator: "\r\n")
  let result = try check("cairo", ["sample_d128_rows.txt": rows])
  #expect(result.failed)
  #expect(result.report.dropLast().map {
    $0.split(separator: ":").dropFirst().first
  } == ["2", "3", "6", "7", "8"])
  #expect(result.report.last == "cairo: 3 passed, 0 skipped, 1 source errors, 4 mismatches")
}

@Test func `Intel results and flags`() throws {
  let result = try check("intel", ["readtest.in": """
    bid128_to_string 0 -0.00 -0.00 00
    bid128_to_string 0 -0.00 -0.0 00
    bid128_to_string 0 -sNaN +sNaN 00
    bid128_quantexp 0 +Inf -2147483648 01
    bid128_to_binary32 0 1 [00000000] 01
    bid128_add 0 1 2 3 20
    """])
  #expect(result.failed)
  #expect(result.report.count == 5)
  #expect(result.report.contains { $0.hasPrefix("readtest.in:2:") })
  #expect(result.report.contains { $0.hasPrefix("readtest.in:3:") })
  #expect(result.report.contains {
    $0.hasPrefix("readtest.in:5:") && $0.hasSuffix("flags not checked")
  })
  #expect(result.report.contains {
    $0.hasPrefix("readtest.in:6:") && $0.contains("flags 0 (expected ")
  })
  #expect(result.report.last == "intel: 1 passed, 1 skipped, 0 source errors, 4 mismatches")
}

@Test func `Intel integer representations`() throws {
  let result = try check("intel", ["readtest.in": """
    bid128_to_int32_int 0 -1 [ffffffff] 00
    bid128_to_uint8_int 0 255 [ff] 00
    bid128_to_uint8_int 0 255 -1 00
    bid128_scalbln 0 1 [ffffffff] 0.1 00 ulp=0 longintsize=32
    bid128_scalbln 0 1 [ffffffffffffffff] 0.1 00 longintsize=64
    """])
  #expect(!result.failed)
  #expect(result.report == ["intel: 5 passed, 0 skipped, 0 source errors, 0 mismatches"])
}

@Test func `IBM operand precision`() throws {
  let result = try check("ibm", [
    "decQuad.decTest": "dectest: precision",
    "precision.decTest": """
      precision: 34
      maxexponent: 6144
      minexponent: -6143
      clamp: 1
      a add 1.0000000000000000000000000000000001 -1 -> 1E-34
      b add 1.000000000000000000000000000000001 -1 -> 1E-33
      d add 1.0000000000000000000000000000000000 -1 -> 0E-34
      e scaleB 1 1.0000000000000000000000000000000001 -> NaN Invalid_operation
      f add 9E+6144 -9E+6144 -> 0E+6111
      c apply 1.0000000000000000000000000000000001 -> 1.000000000000000000000000000000000 Inexact Rounded
      """,
  ])
  #expect(!result.failed)
  #expect(result.report == ["ibm: 3 passed, 3 skipped, 0 source errors, 0 mismatches"])
}
