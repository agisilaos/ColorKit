@testable import ColorKit
import SwiftUI
import Testing

@MainActor
struct PaletteSerializationTests {
    @Test
    func paletteNamesProduceOneUsableFilename() {
        let season = AccessiblePaletteExport.Snapshot(entries: [], name: "Spring:Summer", format: .svg)
        #expect(season.filename == "Spring-Summer.svg")
        let empty = AccessiblePaletteExport.Snapshot(entries: [], name: "  ", format: .ase)
        #expect(empty.filename == "Palette.ase")
    }

    @Test
    func rejectsNestedShareFilesWithoutLeavingFiles() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let files = AccessiblePaletteExportFiles(root: root)
        #expect(throws: CocoaError.self) { try files.write(Data(), filename: "spring/summer.svg") }
        #expect(FileManager.default.subpaths(atPath: root.path)?.count == 1)
    }

    @Test
    func aseBlockLengthIncludesSurrogatePairsAndTerminator() throws {
        let entries = [PaletteExporter.PaletteEntry(name: "🌊", color: .blue)]
        let data = try #require(PaletteExporter.export(palette: entries, to: .ase, paletteName: "Sea"))
        #expect(Array(data[14..<20]) == [0, 0, 0, 26, 0, 3])
        #expect(data.count == 44)
    }
}
