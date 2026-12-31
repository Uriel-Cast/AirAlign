// The JSON export as something the share sheet can ask for.

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct SettingsExportFile: Transferable {
    /// Called only when the user picks where to send it.
    let data: @Sendable () async throws -> Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { file in
            try await file.data()
        }
        .suggestedFileName("AirAlign-data.json")
    }
}
