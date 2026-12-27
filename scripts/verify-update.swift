// Fails unless the update in the appcast is signed with the key that the app checks updates against.
// Usage: swift scripts/verify-update.swift <Lanebar.app> <Lanebar.dmg> <appcast.xml>
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    print("::error::\(message)")
    exit(1)
}

let paths = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }
guard paths.count == 3 else { fail("usage: verify-update.swift <app> <dmg> <appcast>") }

guard let info = NSDictionary(contentsOf: paths[0].appendingPathComponent("Contents/Info.plist")),
      let key = (info["SUPublicEDKey"] as? String).flatMap({ Data(base64Encoded: $0) }),
      let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: key)
else { fail("The app has no valid SUPublicEDKey") }

guard let update = try? Data(contentsOf: paths[1]),
      let appcast = try? XMLDocument(contentsOf: paths[2]),
      let enclosures = try? appcast.nodes(forXPath: "//item/enclosure"), enclosures.count == 1,
      let signature = (enclosures[0] as? XMLElement)?.attribute(forName: "sparkle:edSignature")?.stringValue
      .flatMap({ Data(base64Encoded: $0) })
else { fail("The appcast doesn't have exactly one signed update") }

guard publicKey.isValidSignature(signature, for: update) else { fail("The update isn't signed with the app's key") }
print("Update signature matches the app's key")
