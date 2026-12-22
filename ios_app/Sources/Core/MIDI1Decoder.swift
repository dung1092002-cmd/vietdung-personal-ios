import Foundation

/// Converts normalized MIDI 1.0 channel messages into strongly-typed events for Yamaha P-45B.
struct MIDI1Event: Equatable {
    enum Payload: Equatable {
        case pressed(note: UInt8, velocity: UInt8)
        case released(note: UInt8, velocity: UInt8)
        case sustain(value: UInt8)
    }

    let timestamp: UInt64
    let channel: UInt8
    let payload: Payload
}

enum MIDI1Decoder {
    static func decode(status: UInt8, data1: UInt8, data2: UInt8, timestamp: UInt64) -> MIDI1Event? {
        guard data1 < 128, data2 < 128 else { return nil }

        let payload: MIDI1Event.Payload
        switch status & 0xF0 {
        case 0x80:
            payload = .released(note: data1, velocity: data2)
        case 0x90 where data2 == 0:
            payload = .released(note: data1, velocity: 0)
        case 0x90:
            payload = .pressed(note: data1, velocity: data2)
        case 0xB0 where data1 == 64:
            payload = .sustain(value: data2)
        default:
            return nil
        }

        return MIDI1Event(timestamp: timestamp, channel: status & 0x0F, payload: payload)
    }
}
