import CommonCrypto
import Foundation
import Security

/// Salted PBKDF2 hashing for the app-lock PIN.
///
/// A PIN is never stored in plaintext. We derive a key with PBKDF2-HMAC-SHA256
/// using a per-PIN random salt and compare derived keys in constant time. The
/// stored blob is `salt || derivedKey`.
///
/// Note: a 4-digit PIN only has 10,000 combinations, so the KDF alone cannot
/// stop an offline brute force — the Keychain-backed lockout is what bounds
/// online attempts. Hashing still removes the plaintext from disk and raises
/// the cost of any offline guessing.
enum PINHasher {
    static let saltByteCount = 16
    static let derivedKeyByteCount = 32
    static let rounds: UInt32 = 120_000

    /// Produces a fresh cryptographically random salt.
    static func makeSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: saltByteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess, "Unable to generate random salt for PIN hashing")
        return Data(bytes)
    }

    /// Derives a key from `pin` and `salt` using PBKDF2-HMAC-SHA256.
    static func derive(pin: String, salt: Data) -> Data {
        let pinBytes = Array(pin.utf8)
        var derived = [UInt8](repeating: 0, count: derivedKeyByteCount)

        let status = salt.withUnsafeBytes { saltBuffer in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                pin,
                pinBytes.count,
                saltBuffer.bindMemory(to: UInt8.self).baseAddress,
                salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                rounds,
                &derived,
                derived.count
            )
        }
        precondition(status == kCCSuccess, "PBKDF2 key derivation failed (\(status))")
        return Data(derived)
    }

    /// Packs `salt || derivedKey` for storage.
    static func makeStoredBlob(pin: String) -> Data {
        let salt = makeSalt()
        return salt + derive(pin: pin, salt: salt)
    }

    /// Verifies `pin` against a previously stored `salt || derivedKey` blob.
    static func verify(pin: String, against blob: Data) -> Bool {
        guard blob.count == saltByteCount + derivedKeyByteCount else { return false }
        let salt = blob.prefix(saltByteCount)
        let storedKey = blob.suffix(derivedKeyByteCount)
        let candidate = derive(pin: pin, salt: Data(salt))
        return constantTimeEquals(candidate, Data(storedKey))
    }

    /// Length-checked, constant-time byte comparison.
    private static func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        var difference: UInt8 = 0
        for (left, right) in zip(lhs, rhs) {
            difference |= left ^ right
        }
        return difference == 0
    }
}
