import CryptoKit
import Foundation

enum ChallengeHashing {
    static func sha256UTF8(_ challenge: String) -> Data {
        Data(SHA256.hash(data: Data(challenge.utf8)))
    }
}
