// Check an update's EdDSA signature the way the app will: against the public
// key in the app's own Info.plist. Catches a signing secret that doesn't match
// SUPublicEDKey before every install refuses the update.
// Usage: swift scripts/verify-signature.swift <public key base64> <signature base64> <file>
import CryptoKit
import Foundation

let args = CommandLine.arguments
guard args.count == 4 else {
    FileHandle.standardError.write(Data("usage: verify-signature.swift <public key> <signature> <file>\n".utf8))
    exit(2)
}
guard let keyData = Data(base64Encoded: args[1]),
      let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
      let signature = Data(base64Encoded: args[2]),
      let file = FileManager.default.contents(atPath: args[3])
else {
    FileHandle.standardError.write(Data("verify-signature: unreadable key, signature or file\n".utf8))
    exit(2)
}
exit(key.isValidSignature(signature, for: file) ? 0 : 1)
