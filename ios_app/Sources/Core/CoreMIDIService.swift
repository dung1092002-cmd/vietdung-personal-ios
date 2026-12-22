import Foundation
#if canImport(CoreMIDI)
import CoreMIDI
#endif

/// Non-blocking CoreMIDI USB receiver for Yamaha P-45B on iPad & iPhone.
/// Filters Active Sensing (0xFE) and normalizes NoteOn vel=0 -> NoteOff via MIDI1Decoder.
final class CoreMIDIService: ObservableObject {
    @Published private(set) var connectedSources: [String] = []
    @Published private(set) var lastEventSummary: String = "Chưa có tín hiệu MIDI."
    @Published private(set) var cableInterrupted: Bool = false

    var onEvent: ((MIDI1Event) -> Void)?
    var onDisconnect: (() -> Void)?

    #if canImport(CoreMIDI)
    private var client = MIDIClientRef()
    private var inputPort = MIDIPortRef()
    private var connectedEndpoints = Set<MIDIEndpointRef>()
    #endif

    init() {
        setupMIDI()
    }

    deinit {
        #if canImport(CoreMIDI)
        if inputPort != 0 { MIDIPortDispose(inputPort) }
        if client != 0 { MIDIClientDispose(client) }
        #endif
    }

    func refreshSources() {
        #if canImport(CoreMIDI)
        guard client != 0, inputPort != 0 else { return }
        let count = MIDIGetNumberOfSources()
        var currentEndpoints = Set<MIDIEndpointRef>()
        var names: [String] = []
        for idx in 0..<count {
            let src = MIDIGetSource(idx)
            guard src != 0 else { continue }
            currentEndpoints.insert(src)
            var cfName: Unmanaged<CFString>?
            let status = MIDIObjectGetStringProperty(src, kMIDIPropertyDisplayName, &cfName)
            let name = (status == noErr ? cfName?.takeRetainedValue() as String? : nil) ?? "USB MIDI #\(idx + 1)"
            names.append(name)
            if !connectedEndpoints.contains(src) {
                MIDIPortConnectSource(inputPort, src, nil)
            }
        }
        let lostCable = !connectedEndpoints.isEmpty && currentEndpoints.isEmpty
        connectedEndpoints = currentEndpoints
        DispatchQueue.main.async {
            self.connectedSources = names
            if lostCable {
                self.cableInterrupted = true
                self.lastEventSummary = "Đã ngắt cáp USB MIDI — giữ nguyên phần đã thu."
                self.onDisconnect?()
            } else if !names.isEmpty {
                self.cableInterrupted = false
            }
        }
        #endif
    }

    private func setupMIDI() {
        #if canImport(CoreMIDI)
        let status = MIDIClientCreateWithBlock("com.vietdung.v2.midi" as CFString, &client) { [weak self] _ in
            self?.refreshSources()
        }
        guard status == noErr else { return }

        let portStatus = MIDIInputPortCreateWithBlock(client, "com.vietdung.v2.input" as CFString, &inputPort) { [weak self] packetList, _ in
            self?.consumePacketList(packetList)
        }
        guard portStatus == noErr else { return }
        refreshSources()
        #endif
    }

    #if canImport(CoreMIDI)
    private func consumePacketList(_ packetList: UnsafePointer<MIDIPacketList>) {
        let count = Int(packetList.pointee.numPackets)
        guard count > 0,
              let pktOffset = MemoryLayout<MIDIPacketList>.offset(of: \.packet),
              let dataOffset = MemoryLayout<MIDIPacket>.offset(of: \.data) else { return }
        var ptr = UnsafeRawPointer(packetList).advanced(by: pktOffset).assumingMemoryBound(to: MIDIPacket.self)
        for _ in 0..<count {
            let length = Int(ptr.pointee.length)
            let ts = UInt64(ptr.pointee.timeStamp)
            if length > 0 {
                let buf = UnsafeRawBufferPointer(start: UnsafeRawPointer(ptr).advanced(by: dataOffset), count: length)
                parseRawBytes(buf[0..<length], timestamp: ts)
            }
            ptr = UnsafePointer(MIDIPacketNext(ptr))
        }
    }
    #endif

    func parseRawBytes(_ bytes: Slice<UnsafeRawBufferPointer>, timestamp: UInt64) {
        var runningStatus: UInt8 = 0
        var pending: [UInt8] = []
        pending.reserveCapacity(2)

        for byte in bytes {
            if byte >= 0xF8 { continue }
            if byte >= 0xF0 {
                runningStatus = 0
                pending.removeAll(keepingCapacity: true)
                continue
            }
            if (byte & 0x80) != 0 {
                runningStatus = byte
                pending.removeAll(keepingCapacity: true)
                continue
            }
            guard runningStatus != 0 else { continue }
            let kind = runningStatus & 0xF0
            let needed = (kind == 0xC0 || kind == 0xD0) ? 1 : 2
            pending.append(byte)
            if pending.count == needed {
                let d1 = pending[0]
                let d2 = needed == 2 ? pending[1] : 0
                pending.removeAll(keepingCapacity: true)
                if let event = MIDI1Decoder.decode(status: runningStatus, data1: d1, data2: d2, timestamp: timestamp) {
                    onEvent?(event)
                    DispatchQueue.main.async {
                        self.lastEventSummary = Self.describe(event)
                    }
                }
            }
        }
    }

    private static func describe(_ event: MIDI1Event) -> String {
        switch event.payload {
        case let .pressed(note, vel): return "Nhấn nốt MIDI \(note) • Lực \(vel)"
        case let .released(note, _): return "Nhả nốt MIDI \(note)"
        case let .sustain(val): return val >= 64 ? "Pedal vang: Bật (\(val))" : "Pedal vang: Nhả"
        }
    }
}
