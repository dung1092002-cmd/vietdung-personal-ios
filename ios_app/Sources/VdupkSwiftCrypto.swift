import CommonCrypto
import CryptoKit
import Foundation
import Security

/// Military-Grade Encrypt-then-MAC (.vdupk = "VDUPK001" + 16B Salt + 16B IV + AES-256-CBC + 32B HMAC-SHA256)
/// Byte-for-byte compatible with PC C# VdupkCryptoEngine.cs.
enum VdupkSwiftCrypto {
    private static let magic = Array("VDUPK001".utf8)
    private static let saltLen = 16
    private static let ivLen = 16
    private static let macLen = 32
    private static let kdfRounds = 20000

    static func deriveDomainKey(secret: String, salt: Data, domain: String) -> Data {
        let sBytes = Array(secret.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        let dBytes = Array(domain.utf8)
        let saltArr = Array(salt)

        var seed = Data(capacity: dBytes.count + 1 + saltArr.count + 1 + sBytes.count)
        seed.append(contentsOf: dBytes)
        seed.append(0)
        seed.append(contentsOf: saltArr)
        seed.append(0)
        seed.append(contentsOf: sBytes)

        var h = Data(SHA256.hash(data: seed))
        var buf = Data(count: 32 + saltArr.count)
        buf.replaceSubrange(32..<(32 + saltArr.count), with: saltArr)

        for _ in 1..<kdfRounds {
            buf.replaceSubrange(0..<32, with: h)
            h = Data(SHA256.hash(data: buf))
        }
        return h
    }

    static func decryptVdupkJson<T: Decodable>(_ type: T.Type, data: Data, secret: String) throws -> T {
        let minLen = 8 + saltLen + ivLen + 16 + macLen
        guard !secret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw NSError(domain: "VDCrypto", code: 1, userInfo: [NSLocalizedDescriptionKey: "Chưa có Khóa Đồng Bộ 24 ký tự."])
        }
        guard data.count >= minLen, Array(data.prefix(8)) == magic else {
            throw NSError(domain: "VDCrypto", code: 2, userInfo: [NSLocalizedDescriptionKey: "Định dạng tệp không phải hộp thư bảo mật VDUPK001."])
        }

        let salt = data.subdata(in: 8..<24)
        let iv = data.subdata(in: 24..<40)
        let preMacLen = data.count - macLen
        let cipher = data.subdata(in: 40..<preMacLen)
        let tag = data.subdata(in: preMacLen..<data.count)

        let kEnc = deriveDomainKey(secret: secret, salt: salt, domain: "VIETDUNG-AES256-CBC-ENC-V1")
        let kMac = deriveDomainKey(secret: secret, salt: salt, domain: "VIETDUNG-HMAC-SHA256-MAC-V1")

        let macKey = SymmetricKey(data: kMac)
        guard HMAC<SHA256>.isValidAuthenticationCode(tag, authenticating: data.prefix(preMacLen), using: macKey) else {
            throw NSError(domain: "VDCrypto", code: 401, userInfo: [NSLocalizedDescriptionKey: "Chữ ký HMAC-SHA256 KHÔNG HỢP LỆ! Khóa sai hoặc tệp đã bị chỉnh sửa."])
        }

        var outLen = 0
        var outBuf = [UInt8](repeating: 0, count: cipher.count + kCCBlockSizeAES128)
        let st = kEnc.withUnsafeBytes { kp in
            iv.withUnsafeBytes { ivp in
                cipher.withUnsafeBytes { cp in
                    CCCrypt(CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
                            kp.baseAddress, kCCKeySizeAES256, ivp.baseAddress,
                            cp.baseAddress, cipher.count, &outBuf, outBuf.count, &outLen)
                }
            }
        }
        guard st == kCCSuccess else {
            throw NSError(domain: "VDCrypto", code: Int(st), userInfo: [NSLocalizedDescriptionKey: "Giải mã AES-256 thất bại."])
        }
        return try JSONDecoder().decode(T.self, from: Data(bytes: outBuf, count: outLen))
    }

    static func encryptVdupkJson<T: Encodable>(_ payload: T, secret: String) throws -> Data {
        let plain = try JSONEncoder().encode(payload)
        var saltBytes = [UInt8](repeating: 0, count: saltLen)
        var ivBytes = [UInt8](repeating: 0, count: ivLen)
        _ = SecRandomCopyBytes(kSecRandomDefault, saltLen, &saltBytes)
        _ = SecRandomCopyBytes(kSecRandomDefault, ivLen, &ivBytes)
        let salt = Data(saltBytes), iv = Data(ivBytes)

        let kEnc = deriveDomainKey(secret: secret, salt: salt, domain: "VIETDUNG-AES256-CBC-ENC-V1")
        let kMac = deriveDomainKey(secret: secret, salt: salt, domain: "VIETDUNG-HMAC-SHA256-MAC-V1")

        var outLen = 0
        var outBuf = [UInt8](repeating: 0, count: plain.count + kCCBlockSizeAES128)
        let st = kEnc.withUnsafeBytes { kp in
            iv.withUnsafeBytes { ivp in
                plain.withUnsafeBytes { pp in
                    CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
                            kp.baseAddress, kCCKeySizeAES256, ivp.baseAddress,
                            pp.baseAddress, plain.count, &outBuf, outBuf.count, &outLen)
                }
            }
        }
        guard st == kCCSuccess else {
            throw NSError(domain: "VDCrypto", code: Int(st), userInfo: [NSLocalizedDescriptionKey: "Mã hóa AES-256 thất bại."])
        }
        var output = Data(magic)
        output.append(salt)
        output.append(iv)
        output.append(Data(bytes: outBuf, count: outLen))

        let tag = HMAC<SHA256>.authenticationCode(for: output, using: SymmetricKey(data: kMac))
        output.append(contentsOf: tag)
        return output
    }

    static func verifyOtaHmacHex(secret: String, html: String, expectedHex: String) -> Bool {
        guard expectedHex.count == 64 else { return false }
        let tag = HMAC<SHA256>.authenticationCode(for: Data(html.utf8), using: SymmetricKey(data: Data(secret.utf8)))
        let actualHex = tag.map { String(format: "%02x", $0) }.joined()
        return actualHex.caseInsensitiveCompare(expectedHex) == .orderedSame
    }
}
