import Foundation
#if canImport(CoreMIDI)
import CoreMIDI
#endif

/// Bidirectional CoreMIDI USB service for Yamaha P-45B on iPad & iPhone:
/// - MIDI In: Lock-free pointer-walked receiver filtering Active Sensing (0xFE) & normalizing NoteOn vel=0 -> NoteOff.
/// - MIDI Out: Sends demo songs and virtual iPad touches directly to Yamaha P-45B built-in hardware speakers.
final class CoreMIDIService: ObservableObject {
    @Published private(set) var connectedSources: [String] = []
    @Published private(set) var connectedDestinations: [String] = []
    @Published private(set) var lastEventSummary: String = "Chưa có tín hiệu MIDI."
    @Published private(set) var cableInterrupted: Bool = false

    var onEvent: ((MIDI1Event) -> Void)?
    var onDisconnect: (() -> Void)?

    #if canImport(CoreMIDI)
    private var client = MIDIClientRef()
    private var inputPort = MIDIPortRef()
    private var outputPort = MIDIPortRef()
    private var connectedEndpoints = Set<MIDIEndpointRef>()
    private var destinationEndpoints: [MIDIEndpointRef] = []
    #endif

    init() {
        setupMIDI()
    }

    deinit {
        #if canImport(CoreMIDI)
        if outputPort != 0 { MIDIPortDispose(outputPort) }
        if inputPort != 0 { MIDIPortDispose(inputPort) }
        if client != 0 { MIDIClientDispose(client) }
        #endif
    }

    var hasHardwareDestination: Bool {
        !connectedDestinations.isEmpty
    }

    func refreshSources() {
        #if canImport(CoreMIDI)
        guard client != 0, inputPort != 0 else { return }
        let srcCount = MIDIGetNumberOfSources()
        var currentEndpoints = Set<MIDIEndpointRef>()
        var srcNames: [String] = []
        for idx in 0..<srcCount {
            let src = MIDIGetSource(idx)
            guard src != 0 else { continue }
            currentEndpoints.insert(src)
            var cfName: Unmanaged<CFString>?
            let status = MIDIObjectGetStringProperty(src, kMIDIPropertyDisplayName, &cfName)
            let name = (status == noErr ? cfName?.takeRetainedValue() as String? : nil) ?? "USB MIDI #\(idx + 1)"
            srcNames.append(name)
            if !connectedEndpoints.contains(src) {
                MIDIPortConnectSource(inputPort, src, nil)
            }
        }

        let dstCount = MIDIGetNumberOfDestinations()
        var dstRefs: [MIDIEndpointRef] = []
        var dstNames: [String] = []
        for idx in 0..<dstCount {
            let dst = MIDIGetDestination(idx)
            guard dst != 0 else { continue }
            dstRefs.append(dst)
            var cfName: Unmanaged<CFString>?
            let status = MIDIObjectGetStringProperty(dst, kMIDIPropertyDisplayName, &cfName)
            let name = (status == noErr ? cfName?.takeRetainedValue() as String? : nil) ?? "Loa Đàn MIDI #\(idx + 1)"
            dstNames.append(name)
        }

        let lostCable = !connectedEndpoints.isEmpty && currentEndpoints.isEmpty
        connectedEndpoints = currentEndpoints
        destinationEndpoints = dstRefs
        DispatchQueue.main.async {
            self.connectedSources = srcNames
            self.connectedDestinations = dstNames
            if lostCable {
                self.cableInterrupted = true
                self.lastEventSummary = "Đã ngắt cáp USB MIDI — giữ nguyên phần đã thu."
                self.onDisconnect?()
            } else if !srcNames.isEmpty {
                self.cableInterrupted = false
            }
        }
        #endif
    }

    func sendNoteOn(note: UInt8, velocity: UInt8, channel: UInt8 = 0) {
        sendShortMessage(0x90 | (channel & 0x0F), note & 0x7F, max(1, min(127, velocity)))
    }

    func sendNoteOff(note: UInt8, channel: UInt8 = 0) {
        sendShortMessage(0x80 | (channel & 0x0F), note & 0x7F, 0)
    }

    func sendAllNotesOff(channel: UInt8 = 0) {
        sendShortMessage(0xB0 | (channel & 0x0F), 123, 0)
    }

    func sendSustainPedal(_ down: Bool, channel: UInt8 = 0) {
        sendShortMessage(0xB0 | (channel & 0x0F), 64, down ? 127 : 0)
    }

    private func sendShortMessage(_ b0: UInt8, _ b1: UInt8, _ b2: UInt8) {
        #if canImport(CoreMIDI)
        guard outputPort != 0, !destinationEndpoints.isEmpty else { return }
        var packetList = MIDIPacketList()
        let bytes: [UInt8] = [b0, b1, b2]
        let pkt = MIDIPacketListInit(&packetList)
        _ = bytes.withUnsafeBufferPointer { buf in
            MIDIPacketListAdd(&packetList, MemoryLayout<MIDIPacketList>.size, pkt, 0, 3, buf.baseAddress!)
        }
        for dest in destinationEndpoints {
            MIDISend(outputPort, dest, &packetList)
        }
        #endif
    }

    private func setupMIDI() {
        #if canImport(CoreMIDI)
        let status = MIDIClientCreateWithBlock("com.vietdung.v2.midi" as CFString, &client) { [weak self] _ in
            self?.refreshSources()
        }
        guard status == noErr else { return }
        _ = MIDIOutputPortCreate(client, "com.vietdung.v2.output" as CFString, &outputPort)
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
                runningStatus = 0; pending.removeAll(keepingCapacity: true); continue
            }
            if (byte & 0x80) != 0 {
                runningStatus = byte; pending.removeAll(keepingCapacity: true); continue
            }
            guard runningStatus != 0 else { continue }
            let kind = runningStatus & 0xF0
            let needed = (kind == 0xC0 || kind == 0xD0) ? 1 : 2
            pending.append(byte)
            if pending.count == needed {
                let d1 = pending[0]; let d2 = needed == 2 ? pending[1] : 0
                pending.removeAll(keepingCapacity: true)
                if let event = MIDI1Decoder.decode(status: runningStatus, data1: d1, data2: d2, timestamp: timestamp) {
                    onEvent?(event)
                    DispatchQueue.main.async { self.lastEventSummary = Self.describe(event) }
                }
            }
        }
    }

    private static func describe(_ event: MIDI1Event) -> String {
        switch event.payload {
        case let .pressed(note, vel): return "Đang nhấn \(PitchHelper.bilingual(note)) • Lực \(vel)"
        case let .released(note, _): return "Nhả phím \(PitchHelper.bilingual(note))"
        case let .sustain(val): return val >= 64 ? "Pedal vang: Đang dẫm (\(val))" : "Pedal vang: Nhả"
        }
    }
}
