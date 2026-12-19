import Foundation
import Security
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum KeychainVault {
    private static let service = "com.vietdung.financeacademy.vault"

    static func save(_ value: String, account: String) {
        let data = Data(value.utf8)
        let delQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(delQuery as CFDictionary)
        guard !value.isEmpty else { return }

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    static func load(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var ref: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &ref)
        guard status == errSecSuccess, let data = ref as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func getOrCreateShortcutToken() -> String {
        let existing = load(account: "local_shortcut_token")
        if existing.count >= 16 { return existing }
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        var generated = ""
        for _ in 0..<20 { generated.append(chars.randomElement() ?? "A") }
        save(generated, account: "local_shortcut_token")
        return generated
    }
}

/// Security-Scoped Folder Bookmark for Automatic Folder Sync (iCloud Drive / Local / SMB).
final class ScopedDriveFolderBookmark {
    static let shared = ScopedDriveFolderBookmark()
    private let key = "vd_scoped_sync_folder_v4"
    private let nameKey = "vd_scoped_sync_folder_name_v4"

    var isAuthorized: Bool { UserDefaults.standard.data(forKey: key) != nil }
    var folderName: String { UserDefaults.standard.string(forKey: nameKey) ?? "Chưa chọn" }

    func saveFolder(_ url: URL) -> Bool {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) else {
            return false
        }
        UserDefaults.standard.set(data, forKey: key)
        UserDefaults.standard.set(url.lastPathComponent, forKey: nameKey)
        return true
    }

    func resolveUrl() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else {
            return nil
        }
        if stale { _ = saveFolder(url) }
        return url
    }

    func readFile(named name: String) -> Data? {
        guard let folder = resolveUrl() else { return nil }
        let ok = folder.startAccessingSecurityScopedResource()
        defer { if ok { folder.stopAccessingSecurityScopedResource() } }
        let fileUrl = folder.appendingPathComponent(name)
        guard let sz = (try? fileUrl.resourceValues(forKeys: [.fileSizeKey]).fileSize),
              sz > 0, sz <= 16 * 1024 * 1024 else { return nil }
        return try? Data(contentsOf: fileUrl)
    }

    func readAllPeerMailboxes(excluding ownFile: String) -> [Data] {
        guard let folder = resolveUrl() else { return [] }
        let ok = folder.startAccessingSecurityScopedResource()
        defer { if ok { folder.stopAccessingSecurityScopedResource() } }
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) else {
            return []
        }
        var out: [Data] = []
        for u in urls {
            let n = u.lastPathComponent
            guard n.hasSuffix("_mailbox.vdupk"), n.lowercased() != ownFile.lowercased() else { continue }
            let sz = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            if sz > 0, sz <= 16 * 1024 * 1024, let d = try? Data(contentsOf: u) { out.append(d) }
        }
        return out
    }

    func writeOwnMailbox(named name: String, data: Data) -> Bool {
        guard let folder = resolveUrl() else { return false }
        let ok = folder.startAccessingSecurityScopedResource()
        defer { if ok { folder.stopAccessingSecurityScopedResource() } }
        do {
            try data.write(to: folder.appendingPathComponent(name), options: .atomic)
            return true
        } catch { return false }
    }
}

/// 1. Folder Picker (Works with iCloud Drive, On My iPhone/iPad, SMB Drives)
struct DriveFolderPickerView: UIViewControllerRepresentable {
    let onSelect: (URL) -> Void
    func makeCoordinator() -> Coord { Coord(onSelect: onSelect) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    final class Coord: NSObject, UIDocumentPickerDelegate {
        let onSelect: (URL) -> Void
        init(onSelect: @escaping (URL) -> Void) { self.onSelect = onSelect }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let u = urls.first { onSelect(u) }
        }
    }
}

/// 2. Google Drive Compatible File Importer ([.data, .item] UNLOCKS grayed-out Google Drive on iOS!)
struct CloudFileImporterView: UIViewControllerRepresentable {
    let onPickFiles: ([URL]) -> Void
    func makeCoordinator() -> Coord { Coord(onPickFiles: onPickFiles) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: [.data, .item], asCopy: true)
        p.allowsMultipleSelection = true
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    final class Coord: NSObject, UIDocumentPickerDelegate {
        let onPickFiles: ([URL]) -> Void
        init(onPickFiles: @escaping ([URL]) -> Void) { self.onPickFiles = onPickFiles }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if !urls.isEmpty { onPickFiles(urls) }
        }
    }
}

/// 3. Google Drive Compatible File Exporter (Lets user save iphone_mailbox.vdupk / ipad_mailbox.vdupk straight into Google Drive!)
struct CloudFileExporterView: UIViewControllerRepresentable {
    let fileUrl: URL
    let onDone: (Bool) -> Void
    func makeCoordinator() -> Coord { Coord(onDone: onDone) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let p = UIDocumentPickerViewController(forExporting: [fileUrl], asCopy: true)
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    final class Coord: NSObject, UIDocumentPickerDelegate {
        let onDone: (Bool) -> Void
        init(onDone: @escaping (Bool) -> Void) { self.onDone = onDone }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onDone(!urls.isEmpty)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onDone(false)
        }
    }
}
