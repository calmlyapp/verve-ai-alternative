import Foundation
import IOKit
import CryptoKit

/// Talks to the Calmly server. The AI, prompts and billing live there;
/// this app only sends what it heard (or a screenshot) and shows the answer.
enum API {
    static let base = URL(string: "https://calmly-server.calmlyapp.workers.dev")!
    static let buyURL = URL(string: "https://www.calmly.website/#pricing")!

    /// One anonymous ID per Mac (a hash, never the raw hardware ID).
    static let deviceHash: String = {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        defer { IOObjectRelease(service) }
        let uuid = (IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String) ?? UUID().uuidString
        return SHA256.hash(data: Data("ghost:\(uuid)".utf8)).map { String(format: "%02x", $0) }.joined()
    }()

    static var licenseKey: String {
        get { UserDefaults.standard.string(forKey: "licenseKey") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "licenseKey") }
    }

    struct Reply { let status: Int; let json: [String: Any] }

    static func post(_ path: String, _ body: [String: Any]) async -> Reply {
        var req = URLRequest(url: base.appendingPathComponent(path))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, resp) = try? await URLSession.shared.data(for: req) else {
            return Reply(status: 0, json: ["error": "Can't reach Calmly. Check your internet."])
        }
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return Reply(status: (resp as? HTTPURLResponse)?.statusCode ?? 0, json: json)
    }

    /// First launch: every Mac gets a free trial key.
    static func ensureKey() async -> Reply {
        if licenseKey.isEmpty {
            let r = await post("/trial", ["deviceHash": deviceHash])
            if let k = r.json["licenseKey"] as? String { licenseKey = k }
            return r
        }
        return await post("/balance", ["licenseKey": licenseKey, "deviceHash": deviceHash])
    }

    /// Paste a key bought at calmly.website; its hours are added to this Mac.
    static func addKey(_ key: String) async -> Reply {
        if licenseKey.isEmpty {
            licenseKey = key
            return await post("/validate", ["licenseKey": key, "deviceHash": deviceHash])
        }
        return await post("/redeem", ["licenseKey": licenseKey, "newKey": key, "deviceHash": deviceHash])
    }

    /// Listening is billed by the second through this heartbeat.
    static func tick() async -> Reply {
        await post("/tick", ["licenseKey": licenseKey, "deviceHash": deviceHash])
    }

    /// Streams an answer. `onText` gets each new piece of text.
    static func ask(_ prompt: String, imageJPEG: Data? = nil, mode: String,
                    onText: @escaping (String) -> Void) async -> String? {
        var body: [String: Any] = ["licenseKey": licenseKey, "deviceHash": deviceHash,
                                   "prompt": prompt, "mode": mode, "length": "short"]
        if let img = imageJPEG {
            body["image"] = img.base64EncodedString()
            body["imageType"] = "image/jpeg"
        }
        var req = URLRequest(url: base.appendingPathComponent("/query"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 120
        do {
            let (bytes, resp) = try await URLSession.shared.bytes(for: req)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if status != 200 {
                var data = Data()
                for try await b in bytes { data.append(b) }
                let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                return (json?["error"] as? String) ?? "Error \(status)"
            }
            for try await line in bytes.lines where line.hasPrefix("data:") {
                guard let d = line.dropFirst(5).trimmingCharacters(in: .whitespaces).data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
                if let t = obj["text"] as? String { await MainActor.run { onText(t) } }
                if let e = obj["error"] as? String { return e }
            }
            return nil
        } catch {
            return "Connection lost. Try again."
        }
    }
}
