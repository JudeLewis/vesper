import CryptoKit
import Foundation

/// The Hebrew speech model (SPEC.md 4.14): ivrit.ai's Hebrew Whisper (large-v3 turbo, Apache-2.0),
/// in a WhisperKit copy for Apple's chips (MIT), downloaded only once Hebrew is chosen. Vesper fetches
/// its files itself, from the version that was tested, and checks each one's fingerprint, so a
/// change on Hugging Face never reaches anyone untried.
public enum HebrewModel {
    public static let repository = "eranshir/ivrit-ai-whisper-large-v3-turbo-coreml-int8"
    /// The version measured on 18 Dec 2026 (docs/architecture.md, "Other languages").
    public static let revision = "569118ac51ac2d85cb90f88e6f798058f74b3fa4"
    /// Its folder, in the folder for models.
    public static let folderName = "ivrit-whisper-large-v3-turbo"

    public struct File: Sendable, Equatable {
        public let path: String
        public let size: Int64
        /// SHA-256, in hex.
        public let fingerprint: String
    }

    /// Every file WhisperKit reads: the three models and the tokenizer.
    public static let files: [File] = [
        File(path: "AudioEncoder.mlmodelc/analytics/coremldata.bin", size: 243, fingerprint: "684e6a4fdb71f0b411fa9aa78b52833f2e340ec28092f95bb9cc678401a2deda"),
        File(path: "AudioEncoder.mlmodelc/coremldata.bin", size: 409, fingerprint: "ec06310e297422863a2a76b985d85841cdd8b51a1076232732ff2c9895f054b8"),
        File(path: "AudioEncoder.mlmodelc/metadata.json", size: 2020, fingerprint: "5c7ed731be645c53865c79f0759658e08ab504b3d67c3c2b717a61babb4acb4c"),
        File(path: "AudioEncoder.mlmodelc/model.mil", size: 9_791_975, fingerprint: "652ef0bde5c2495a963d405a4e1579ce78206730c27c56830f7b55419398deda"),
        File(path: "AudioEncoder.mlmodelc/weights/weight.bin", size: 639_533_824, fingerprint: "e3db1ff0d4b2d5679172219001b2379340493aaea99fa82750b495f857711006"),
        File(path: "MelSpectrogram.mlmodelc/analytics/coremldata.bin", size: 243, fingerprint: "05b965a4f02d6d6ba32d2e81f156d3e56a1239d69141e4caafda739cc1e35509"),
        File(path: "MelSpectrogram.mlmodelc/coremldata.bin", size: 390, fingerprint: "dfd8e21ff66dbda6752d7b8b2afe05bb561176449a080dba48f9fb1caa1e7672"),
        File(path: "MelSpectrogram.mlmodelc/metadata.json", size: 1949, fingerprint: "200e78f7588134b27e2317610ad16e42617b6bf21d3849a0c6ea8ec32059d5f5"),
        File(path: "MelSpectrogram.mlmodelc/model.mil", size: 10143, fingerprint: "9b926b119b5a54765a095f42b3f66380543497923483efdaf76502d45e9bd868"),
        File(path: "MelSpectrogram.mlmodelc/weights/weight.bin", size: 373_376, fingerprint: "009d9fb8f6b589accfa08cebf1c712ef07c3405229ce3cfb3a57ee033c9d8a49"),
        File(path: "TextDecoder.mlmodelc/analytics/coremldata.bin", size: 243, fingerprint: "e76c4e0fce220c3e099bb3a190ea43805addd07038b990c938f3f922d68a4c3d"),
        File(path: "TextDecoder.mlmodelc/coremldata.bin", size: 694, fingerprint: "699701cbeb2f5aa0a3c8f75e6890fd0f3127c50f9bd277cab74eee011d978bf0"),
        File(path: "TextDecoder.mlmodelc/metadata.json", size: 4951, fingerprint: "855ac6d350154a94f2cc600157cf9080a1cee56b3e5b5d4040f873d92a9b3862"),
        File(path: "TextDecoder.mlmodelc/model.mil", size: 141_703, fingerprint: "b5fcd6ee065c2ac021f6d802ff0923112bc8d1835dbeeedb6ffff11f6bbc09d8"),
        File(path: "TextDecoder.mlmodelc/weights/weight.bin", size: 245_652_212, fingerprint: "be63baf92d1e21c28da42aad40ac43772855432a74f27b2810b497a053e33468"),
        File(path: "added_tokens.json", size: 34648, fingerprint: "3c51f66c4c21f9e126970078f11ae77a78c74aee8df606ee9daba86e467108e0"),
        File(path: "config.json", size: 1230, fingerprint: "22df89eb892c95148f6beaf3eb6ed2a70cf496953923e8e1667730d06efb3a69"),
        File(path: "generation_config.json", size: 2942, fingerprint: "753fd467b8fe1aa2d728f081d0031fbc68c387543e6f72bfd243640d02d93618"),
        File(path: "merges.txt", size: 493_869, fingerprint: "2df2990a395e35e8dfbc7511e08c12d56018d8d04691e0133e5d63b21e154dc6"),
        File(path: "normalizer.json", size: 52666, fingerprint: "bf1c507dc8724ca9cf9903640dacfb69dae2f00edee4f21ceba106a7392f26dd"),
        File(path: "preprocessor_config.json", size: 357, fingerprint: "654cf18d3e163b948ceaf9766da56ce0b52de265d58673cf61c9376f126bd499"),
        File(path: "special_tokens_map.json", size: 2186, fingerprint: "baea4ea09372eb4fca86b4e4346139fd73cb807d5087e9de0948e971739c3e74"),
        File(path: "tokenizer.json", size: 2_710_337, fingerprint: "297b13372ac43916285644fb9687add3cc62ee2a1adb60da3dc25cc94c1871fd"),
        File(path: "tokenizer_config.json", size: 282_873, fingerprint: "3c75940dfce3a294fca7041a5faff011677f1b68fa85e47511bb8cf6dccaded6"),
        File(path: "vocab.json", size: 1_036_558, fingerprint: "e2aa043ef015641d363d8288e7c241c85e36a5c761fb303598e0710233344387"),
    ]

    /// About 900 MB.
    public static var size: Int64 { files.reduce(0) { $0 + $1.size } }

    /// Where a file comes from: that version, on Hugging Face.
    public static func address(of file: File) -> URL {
        URL(string: "https://huggingface.co/\(repository)/resolve/\(revision)/\(file.path)")!
    }

    /// A file being downloaded, until its fingerprint has been checked.
    public static func partial(_ file: File, in folder: URL) -> URL {
        folder.appending(path: file.path + ".part")
    }

    /// The files still to fetch: those missing or the wrong size. One that's there at its size
    /// had its fingerprint checked before it was put in place.
    public static func missing(in folder: URL) -> [File] {
        files.filter { size(of: folder.appending(path: $0.path)) != $0.size }
    }

    /// How much has downloaded, counting the file under way, for "43%" (SPEC.md 9.1).
    public static func downloaded(in folder: URL) -> Int64 {
        files.reduce(0) { sum, file in
            let whole = size(of: folder.appending(path: file.path))
            return sum + (whole == file.size ? whole : max(0, min(size(of: partial(file, in: folder)), file.size)))
        }
    }

    /// The size of each piece asked for: small enough that the percentage moves and a stopped
    /// download loses little, big enough not to ask thousands of times.
    public static let piece: Int64 = 16 * 1024 * 1024

    /// Where to carry on from, given how much of `file` is already in its partial file. One that's
    /// grown too big can't be trusted, so it starts again.
    public static func carryOn(from have: Int64, of file: File) -> Int64 {
        have > file.size ? 0 : have
    }

    /// The next piece to ask for, as an HTTP Range header: from `have` to at most a piece further,
    /// never past the end.
    public static func range(from have: Int64, of file: File) -> String {
        "bytes=\(have)-\(min(have + piece, file.size) - 1)"
    }

    /// Whether an answer can be added to the partial file: 206 is the piece asked for; 200 is the
    /// whole file, which only fits when nothing is there yet. Nothing at all is never right.
    public static func accepts(status: Int, bytes: Int, from have: Int64, of file: File) -> Bool {
        guard bytes > 0 else { return false }
        if status == 206 { return have + Int64(bytes) <= file.size }
        return status == 200 && have == 0 && Int64(bytes) == file.size
    }

    /// SHA-256 in hex, read 4 MB at a time.
    public static func fingerprint(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hash = SHA256()
        while let data = try handle.read(upToCount: 4 * 1024 * 1024), !data.isEmpty {
            hash.update(data: data)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func size(of url: URL) -> Int64 {
        ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber)?.int64Value ?? -1
    }
}

/// iPhone: when Hebrew's model is loaded beside Parakeet's (SPEC.md 4.14). iOS's memory warnings let go of
/// it, and it used to come back after every dictation, to be let go of again: on a real iPhone it was
/// never once ready (1 Jan 2027). Now it comes back once, for a dictation that needed it; let go of
/// twice, it stays away until Vesper is next opened. Downloading it takes little memory, so that carries on.
public struct HebrewBeside: Equatable, Sendable {
    public static let mostLettingsGo = 2
    public private(set) var lettingsGo = 0

    public init() {}

    public mutating func letGo() { lettingsGo += 1 }

    /// `wanted`: it has just been chosen or Vesper opened, or a dictation had a part for it to hear.
    public func shouldPrepare(downloaded: Bool, wanted: Bool) -> Bool {
        !downloaded || (wanted && lettingsGo < Self.mostLettingsGo)
    }
}
