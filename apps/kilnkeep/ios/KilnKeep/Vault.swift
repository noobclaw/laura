import Foundation
import CryptoKit
import ZIPFoundation

private struct Manifest: Codable {
    let version: Int
    let sha256: String
    let records: String
}
extension Array where Element == Record {
    var hashes: Set<String> { Set(flatMap { $0.photos.map(\.hash) }) }
    func checked() throws -> Self {
        guard allSatisfy(\.valid), Set(map(\.id)).count == count else { throw Vault.Failure.invalid }
        return self
    }
}
struct Vault {
    enum Failure: Error { case invalid }
    let root: URL
    init(root: URL) { self.root = root }
    private let limit = 32 * 1024 * 1024
    private var database: URL { root.appending(path:"studio.json") }
    private var photos: URL { root.appending(path:"photos") }
    private var fm: FileManager { .default }

    static func isHash(_ s: String) -> Bool {
        s.utf8.count == 64 && s.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    private func sha(_ data: Data) -> String {
        SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
    }
    func photo(_ hash: String) -> URL { photos.appending(path:hash) }
    func prepare() throws {
        try fm.createDirectory(at:photos,withIntermediateDirectories:true)
        var url = root
        var settings = URLResourceValues()
        settings.isExcludedFromBackup = true
        try url.setResourceValues(settings)
    }
    func attach(_ data: Data, expected: String? = nil) throws -> String {
        guard !data.isEmpty, data.count <= 512*1024*1024 else { throw Failure.invalid }
        let hash = sha(data)
        guard expected == nil || expected == hash else { throw Failure.invalid }
        try data.write(to:photo(hash),options:[.atomic,.completeFileProtection])
        return hash
    }
    func encode(_ rows: [Record]) throws -> Data {
        let raw = try JSONEncoder().encode(rows.checked())
        let manifest = Manifest(version:1,sha256:sha(raw),records:String(decoding:raw,as:UTF8.self))
        let data = try JSONEncoder().encode(manifest)
        guard data.count <= limit else { throw Failure.invalid }
        return data
    }
    func decode(_ data: Data) throws -> [Record] {
        guard data.count <= limit else { throw Failure.invalid }
        let manifest = try JSONDecoder().decode(Manifest.self,from:data)
        let bytes = Data(manifest.records.utf8)
        guard manifest.version == 1, sha(bytes) == manifest.sha256 else { throw Failure.invalid }
        return try JSONDecoder().decode([Record].self,from:bytes).checked()
    }
    func load() throws -> [Record] {
        try prepare()
        guard fm.fileExists(atPath:database.path) else { return [] }
        let rows = try decode(Data(contentsOf:database))
        guard rows.hashes.allSatisfy({ fm.fileExists(atPath:photo($0).path) }) else { throw Failure.invalid }
        return rows
    }
    func commit(_ rows: [Record]) throws {
        guard rows.hashes.allSatisfy({ fm.fileExists(atPath:photo($0).path) }) else { throw Failure.invalid }
        try encode(rows).write(to:database,options:[.atomic,.completeFileProtection])
    }
    func export(_ rows: [Record], zip: Bool) throws -> URL {
        let directory = fm.temporaryDirectory.appending(path:UUID().uuidString)
        try fm.createDirectory(at:directory,withIntermediateDirectories:true)
        let url = directory.appending(path:zip ? "KilnKeep.zip" : "KilnKeep.json")
        if !zip {
            try encode(rows.map { var copy = $0; copy.photos = []; return copy }).write(to:url,options:.atomic)
            return url
        }
        let manifest = directory.appending(path:"manifest.json")
        try encode(rows).write(to:manifest)
        let archive = try Archive(url:url,accessMode:.create)
        try archive.addEntry(with:"manifest.json",fileURL:manifest)
        for hash in rows.hashes.sorted() {
            let original = photo(hash)
            guard try sha(Data(contentsOf:original,options:.mappedIfSafe)) == hash else { throw Failure.invalid }
            try archive.addEntry(with:"photos/"+hash,fileURL:original)
        }
        return url
    }
    // Extract to a fresh file inside the vault. The archive never supplies a filesystem path.
    private func importOriginal(_ entry: ZIPFoundation.Entry, from archive: Archive, hash: String) throws {
        let temporary = photos.appending(path:UUID().uuidString)
        guard fm.createFile(atPath:temporary.path,contents:nil,attributes:[.protectionKey:FileProtectionType.complete]) else {
            throw Failure.invalid
        }
        defer { try? fm.removeItem(at:temporary) }
        let file = try FileHandle(forWritingTo:temporary)
        defer { try? file.close() }
        var digest = SHA256()
        var bytes: UInt64 = 0
        _ = try archive.extract(entry) { chunk in
            bytes += UInt64(chunk.count)
            guard bytes <= entry.uncompressedSize else { throw Failure.invalid }
            digest.update(data:chunk)
            try file.write(contentsOf:chunk)
        }
        let actual = digest.finalize().map { String(format:"%02x",$0) }.joined()
        guard bytes > 0, bytes == entry.uncompressedSize, actual == hash else { throw Failure.invalid }
        try file.synchronize()
        let dest = photo(hash)
        if fm.fileExists(atPath:dest.path) {
            if try sha(Data(contentsOf:dest,options:.mappedIfSafe)) == hash { return }
            _ = try fm.replaceItemAt(dest,withItemAt:temporary)
        } else { try fm.moveItem(at:temporary,to:dest) }
    }
    func read(_ url: URL, zip: Bool) throws -> [Record] {
        if !zip {
            let rows = try decode(Data(contentsOf:url,options:.mappedIfSafe))
            guard rows.hashes.isEmpty else { throw Failure.invalid }
            return rows
        }
        let archive = try Archive(url:url,accessMode:.read)
        var result: [Record]?
        var needed = Set<String>()
        for entry in archive {
            guard entry.type == .file else { throw Failure.invalid }
            let first = result == nil
            let hash = String(entry.path.dropFirst(7))
            if first {
                guard entry.path == "manifest.json" else { throw Failure.invalid }
            } else {
                guard entry.path == "photos/"+hash, needed.remove(hash) != nil else { throw Failure.invalid }
            }
            let maximum = first ? limit : 512*1024*1024
            guard entry.uncompressedSize <= UInt64(maximum) else { throw Failure.invalid }
            if !first {
                try importOriginal(entry,from:archive,hash:hash)
                continue
            }
            var buffer = Data()
            _ = try archive.extract(entry) { chunk in
                guard buffer.count + chunk.count <= maximum else { throw Failure.invalid }
                buffer.append(chunk)
            }
            let rows = try decode(buffer)
            needed = rows.hashes
            result = rows
        }
        guard let result, needed.isEmpty else { throw Failure.invalid }
        return result
    }
}
