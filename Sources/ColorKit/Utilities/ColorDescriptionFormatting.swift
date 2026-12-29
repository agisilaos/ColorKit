import Foundation
import os.lock

// Each description type has its own single entry. Only access the entry under
// the lock. A miss can be formatted independently of other readers.
final class ColorDescriptionCache<Value: Sendable>: @unchecked Sendable {
    // The unfair lock needs a stable address, including on iOS 15 and macOS 12.
    private let lock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)
    private var entry: (value: Value, text: String)?

    init() {
        lock.initialize(to: os_unfair_lock())
    }

    deinit {
        lock.deinitialize(count: 1)
        lock.deallocate()
    }

    func lookup(matching matches: (Value) -> Bool) -> String? {
        os_unfair_lock_lock(lock)
        defer { os_unfair_lock_unlock(lock) }
        guard let entry, matches(entry.value) else { return nil }
        return entry.text
    }

    func store(_ text: String, for value: Value) {
        os_unfair_lock_lock(lock)
        entry = (value, text)
        os_unfair_lock_unlock(lock)
    }
}

protocol ComponentWriter {
    mutating func append(_ string: String)
    mutating func field(_ prefix: StaticString, _ value: Double)
}

struct FoundationText: ComponentWriter {
    var text = ""

    mutating func append(_ string: String) {
        text += string
    }

    mutating func field(_ prefix: StaticString, _ value: Double) {
        text += prefix.description
        text += String(format: "%.2f", value)
    }
}

struct ComponentBuffer: ComponentWriter {
    let buffer: UnsafeMutableBufferPointer<UInt8>
    private(set) var offset = 0
    private(set) var failed = false

    // Resolve the shared tables once per description.
    private let whole = ComponentBuffer.wholeDigits
    private let fraction = ComponentBuffer.fractionDigits

    init(buffer: UnsafeMutableBufferPointer<UInt8>) {
        self.buffer = buffer
    }

    // Pack the unsigned length in byte 0, right-align "-123." in bytes 1...5
    // and leave bytes 6...7 for the fraction. A shorter shift includes the sign.
    private static let wholeDigits: [UInt64] = (0..<1_000).map { number in
        let width = number < 10 ? 1 : (number < 100 ? 2 : 3)
        var word = UInt64(width + 3) | (UInt64(UInt8(ascii: ".")) << 40)
        var remaining = number
        for index in 0..<width {
            word |= UInt64(48 + remaining % 10) << (32 - index * 8)
            remaining /= 10
        }
        return word | (UInt64(UInt8(ascii: "-")) << (32 - width * 8))
    }

    private static let fractionDigits: [UInt64] = (0..<100).map { number in
        let tenths = UInt64(48 + number / 10)
        let hundredths = UInt64(48 + number % 10)
        return (tenths << 48) | (hundredths << 56)
    }

    mutating func append(_ string: String) {
        var string = string
        string.withUTF8 { bytes in
            guard bytes.count <= buffer.count - offset else {
                failed = true
                return
            }
            guard let source = bytes.baseAddress, !bytes.isEmpty else { return }
            (buffer.baseAddress! + offset).initialize(from: source, count: bytes.count)
            offset += bytes.count
        }
    }

    @inline(__always)
    mutating func field(_ prefix: StaticString, _ value: Double) {
        let count = prefix.utf8CodeUnitCount
        guard offset + count + 8 <= buffer.count, abs(value) < 999.99 else {
            failed = true
            return
        }
        let start = buffer.baseAddress! + offset
        start.initialize(from: prefix.utf8Start, count: count)
        offset += count

        let scaled = abs(value) * 100
        let rounded = scaled.rounded(.toNearestOrEven)
        // The largest ULP below 100,000 is under 1.5e-11. Near a tie,
        // let Foundation round the original Double before scaling can affect it.
        guard abs(scaled - rounded) < 0.5 - 1e-10 else {
            writeBoundary(value)
            return
        }

        let hundredths = Int(rounded)
        let integer = whole[hundredths / 100]
        let length = Int(integer & 0xff) + Int(value.bitPattern >> 63)
        let packed = integer | fraction[hundredths % 100]
        let digits = packed &>> ((8 - length) * 8)
        // The next prefix replaces any padding. Only the logical length is returned.
        withUnsafeBytes(of: digits.littleEndian) { bytes in
            UnsafeMutableRawPointer(start + count).copyMemory(from: bytes.baseAddress!, byteCount: 8)
        }
        offset += length
    }

    @inline(never)
    private mutating func writeBoundary(_ value: Double) {
        let text = String(format: "%.2f", value)
        guard text.utf8.count <= 8 else {
            failed = true
            return
        }
        for byte in text.utf8 {
            buffer[offset] = byte
            offset += 1
        }
    }
}
