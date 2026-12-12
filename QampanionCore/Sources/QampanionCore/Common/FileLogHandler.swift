//
//  FileLogHandler.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging
import OSLog

struct FileLogHandler: LogHandler {
    // MARK: Static Properties

    private static let writeQueue = AsyncSerialQueue()

    // MARK: Properties

    var metadata: Logging.Logger.Metadata = [:]
    var logLevel: Logging.Logger.Level = {
        .debug
    }()

    private let label: String
    private let directoryProvider: DirectoryProviding
    private let fileStorageService: FileStorageServicing

    private let osLog: OSLog

    // MARK: Lifecycle

    init(
        label: String,
        directoryProvider: DirectoryProviding,
        fileStorageService: FileStorageServicing,
    ) {
        self.label = label
        self.directoryProvider = directoryProvider
        self.fileStorageService = fileStorageService
        self.osLog = OSLog(subsystem: "qampanion", category: label)
    }

    // MARK: Functions

    subscript(metadataKey key: String) -> Logging.Logger.Metadata.Value? {
        get {
            return self.metadata[key]
        }
        set {
            self.metadata[key] = newValue
        }
    }

    func log(
        level: Logging.Logger.Level,
        message: Logging.Logger.Message,
        metadata: Logging.Logger.Metadata?,
        source: String,
        file: String,
        function: String,
        line: UInt,
    ) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let levelString = level.rawValue.uppercased()
        var combinedMetadata = mergedMetadata(metadata)

        combinedMetadata["label"] = "\(label)"
        combinedMetadata["source"] = "\(function):\(line)"

        let metadataString =
            combinedMetadata
                .sorted { $0.key < $1.key }
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: ",")

        let logMessage = """
        \(levelString) \(timestamp)
        \(message)
        [\(metadataString)]
        """

        Self.writeQueue.addOperation {
            await writeToFile(logMessage: logMessage, timestamp: timestamp)
        }

        os_log("%{public}@", log: osLog, type: mapLevelToType(level), logMessage)
    }
}

// MARK: - Private Methods

extension FileLogHandler {
    func mergedMetadata(_ metadata: Logging.Logger.Metadata?) -> Logging.Logger.Metadata {
        var mergedMetadata: Logging.Logger.Metadata

        if let metadata = metadata {
            mergedMetadata = self.metadata.merging(metadata, uniquingKeysWith: { _, new in new })
        } else {
            mergedMetadata = self.metadata
        }

        return mergedMetadata
    }

    func writeToFile(logMessage: String, timestamp: String) async {
        let fileURL = directoryProvider.currentLogFileURL
        let logMessage = logMessage + "\n\n"

        do {
            try await fileStorageService.saveTextAtEnd(logMessage, to: fileURL)
        } catch {
            print("Failed to write log to file: \(error)")
        }
    }

    func mapLevelToType(_ level: Logging.Logger.Level) -> OSLogType {
        switch level {
        case .trace:
            .debug
        case .debug:
            .debug
        case .info:
            .info
        case .notice:
            .info
        case .warning:
            .default
        case .error:
            .error
        case .critical:
            .fault
        }
    }
}
