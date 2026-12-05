import Foundation
import OpenCC
import copencc

final class Profile {
    let ref: CCConverterRef
    init?(_ directory: String) {
        var error = CCErrorCode.unknown
        guard let ref = CCConverterCreateWithConfig(directory + "/config.json", directory, &error) else { return nil }
        self.ref = ref
    }
    deinit { CCConverterDestroy(ref) }
    func convert(_ input: String) -> String {
        var error = CCErrorCode.unknown
        let value = input.utf8CString.withUnsafeBufferPointer { bytes in
            CCConverterCreateConvertedStringFromBytes(ref, bytes.baseAddress!, bytes.count - 1, &error)
        }!
        return String(decoding: consumeBytes(value), as: UTF8.self)
    }
}
// Copy the length-delimited bytes before releasing the bridge result (it may contain NUL).
func consumeBytes(_ value: STLString) -> Data {
    defer { STLStringDestroy(value) }
    return Data(bytes: STLStringGetUTF8String(value), count: STLStringGetLength(value))
}

func checkParallelConstruction(_ base: String) {
    // Each worker owns the converter it creates, including destruction on return.
    DispatchQueue.concurrentPerform(iterations: 8) { index in
        let useFirst = index.isMultiple(of: 2)
        let local = Profile(base + (useFirst ? "/v1" : "/v2"))!
        let expected = useFirst ? "專案元件" : "第二版元件"
        precondition(local.convert("硅二极管").utf8.elementsEqual(expected.utf8))
    }
}

func checkVersionLifetime(_ base: String) {
    let initialHandles = CCConverterGetLiveHandleCount()
    var active = Profile(base + "/v1")!
    var error = CCErrorCode.unknown
    let stream = CCConverterCreateStream(active.ref, &error)!
    defer { CCStreamDestroy(stream) }
    func append(_ text: String) -> Data {
        text.utf8CString.withUnsafeBufferPointer { bytes in
            consumeBytes(CCStreamAppend(stream, bytes.baseAddress, bytes.count - 1, &error)!)
        }
    }

    // The old stream must finish a custom term whose prefix arrived before the switch.
    var output = append("软件硅二")
    precondition(Profile(base + "/invalid") == nil)
    precondition(active.convert("硅二极管") == "專案元件")
    active = Profile(base + "/v2")!
    precondition(CCConverterGetLiveHandleCount() == initialHandles + 1)
    let input = "软件硅二极管\0鼠標\r\n"
    let latest = active.convert(input)
    precondition(latest.utf8.elementsEqual("軟體第二版元件\0滑鼠\r\n".utf8))

    checkParallelConstruction(base)
    output += append("极管\0鼠標\r\n")
    output += consumeBytes(CCStreamFinish(stream, &error)!)
    precondition(output.elementsEqual("軟體專案元件\0滑鼠\r\n".utf8))
}

// Small fixed-corpus oracle for final-output rules. A production matcher needs
// separate resource bounds; this scan deliberately favors simple verification.
typealias TermRule = (source: String, replacement: String?)

func compareProtectedSpans(in input: String, rules: [TermRule], converter: ChineseConverter) -> String {
    var cursor = input.startIndex
    var plainStart = cursor
    var result = ""
    while cursor < input.endIndex {
        let match = rules.compactMap { rule -> (Range<String.Index>, String?)? in
            guard !rule.source.isEmpty else { return nil }
            let prefix = input[cursor...].prefix(rule.source.count)
            guard prefix.utf8.elementsEqual(rule.source.utf8) else { return nil }
            return (cursor..<prefix.endIndex, rule.replacement)
        }.max { $0.0.upperBound < $1.0.upperBound }
        if let (span, replacement) = match {
            result += converter.convert(String(input[plainStart..<cursor]))
            result += replacement ?? String(input[span])
            cursor = span.upperBound
            plainStart = cursor
        } else {
            input.formIndex(after: &cursor)
        }
    }
    return result + converter.convert(String(input[plainStart...]))
}

func run(_ base: String) throws {
    let basic = try ChineseConverter(configuration: .s2twp)
    let common: [TermRule] = [("鼠", "短"), ("鼠標", nil), ("硅二极管", "鼠標")]
    let decomposed = "e\u{301}"
    let fixtures: [(String, [TermRule], String)] = [
        ("软件鼠標硅二极管\0打印机\r\n", common, "軟體鼠標鼠標\0印表機\r\n"),
        ("鼠標硅二极管", common + [("標硅二极管", "後起詞")], "鼠標鼠標"),
        ("软件打印机", [("印", nil)], "軟體打印機"),
        (decomposed + "👩🏽‍💻", [("e", "X"), ("👩", "Y")], decomposed + "👩🏽‍💻"),
        ("é/" + decomposed, [(decomposed, "匹配")], "é/匹配"),
        (decomposed + "👩🏽‍💻", [(decomposed, nil), ("👩🏽‍💻", "工程師")], decomposed + "工程師")
    ]
    precondition(basic.convert("软件打印机") == "軟體印表機")
    for (input, rules, expected) in fixtures {
        let output = compareProtectedSpans(in: input, rules: rules, converter: basic)
        precondition(output.utf8.elementsEqual(expected.utf8), "Unexpected bytes for \(input)")
    }
    print("PASS: six protected-span fixtures including phrase boundaries and literal grapheme matching")
    let first = Profile(base + "/v1")!, second = Profile(base + "/v2")!
    let cases = [
        ("台灣高速鐵路股份有限公司", "臺灣高速鐵路股份有限公司", "台灣高速鐵路股份有限公司"),
        ("慈禧太后", "慈禧太后", "慈禧太后"),
        ("硅二极管", "矽二極體", "專案元件"),
        ("鼠標", "滑鼠", "滑鼠"),
        ("磁盘", "磁碟", "磁碟")
    ]
    for (input, baseline, customized) in cases {
        precondition(basic.convert(input).utf8.elementsEqual(baseline.utf8))
        precondition(first.convert(input).utf8.elementsEqual(customized.utf8))
        print(input, baseline, customized, separator: " | ")
    }
    let input = "硅二极管\0鼠標\r\n"
    DispatchQueue.concurrentPerform(iterations: 256) { n in
        let firstVersion = n.isMultiple(of: 2)
        let text = (firstVersion ? first : second).convert(input)
        let expected = (firstVersion ? "專案元件" : "第二版元件") + "\0滑鼠\r\n"
        precondition(text.utf8.elementsEqual(expected.utf8))
    }
    precondition(Profile(base + "/missing") == nil)
    precondition(Profile(base + "/invalid") == nil)
    precondition(first.convert("硅二极管") == "專案元件")
}
let liveStreams = CCStreamGetLiveHandleCount()
let live = CCConverterGetLiveHandleCount()
checkParallelConstruction(CommandLine.arguments[1])
precondition(CCConverterGetLiveHandleCount() == live && STLStringGetLiveHandleCount() == 0)
print("PASS: parallel converter construction from a fresh process with two fixed dictionary versions")
checkVersionLifetime(CommandLine.arguments[1])
precondition(CCStreamGetLiveHandleCount() == liveStreams && CCConverterGetLiveHandleCount() == live && STLStringGetLiveHandleCount() == 0)
print("PASS: in-flight stream retains its dictionary across converter replacement, invalid config and concurrent construction")
try run(CommandLine.arguments[1])
precondition(live == CCConverterGetLiveHandleCount() && STLStringGetLiveHandleCount() == 0)
print("PASS: two isolated profiles, 256 concurrent requests, failure recovery and bridge handle cleanup")
