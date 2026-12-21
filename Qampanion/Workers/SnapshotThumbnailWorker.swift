//
//  SnapshotThumbnailWorker.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import QampanionCore

protocol SnapshotThumbnailWorking: Sendable {
    func cachedThumbnail(for node: FlowNode) -> CGImage?
    @concurrent
    func loadThumbnail(for node: FlowNode) async -> CGImage?
    func thumbnail(from image: CGImage, cacheKey: String) -> CGImage
}

final class SnapshotThumbnailWorker: SnapshotThumbnailWorking, @unchecked Sendable {
    // MARK: Properties

    private let portraitMaxPixelSize: Int = 480
    /// Wide Flow Map cards are up to 480 pt wide, 960 px on Retina.
    private let landscapeMaxPixelSize: Int = 960
    private let stepProvider: StepProviding
    private let cache: NSCache<NSString, CGImage> = NSCache<NSString, CGImage>()

    // MARK: Lifecycle

    init(stepProvider: StepProviding) {
        self.stepProvider = stepProvider
        cache.countLimit = 300
        cache.totalCostLimit = 64 * 1024 * 1024
    }

    // MARK: Functions

    func cachedThumbnail(for node: FlowNode) -> CGImage? {
        guard let cacheKey = cacheKey(for: node) else { return nil }
        return cache.object(forKey: cacheKey)
    }

    @concurrent
    func loadThumbnail(for node: FlowNode) async -> CGImage? {
        guard let metadata = node.snapshot, let cacheKey = cacheKey(for: node) else { return nil }

        if let cachedImage = cache.object(forKey: cacheKey) {
            return cachedImage
        }

        guard
            let data = try? await stepProvider.loadSnapshotData(
                metadata, stepID: node.stepID, testCaseID: node.testCaseID,
            ),
            let image = CGImage.thumbnail(from: data, maxPixelSize: maxPixelSize(for: metadata.size))
        else {
            return nil
        }

        cache.setObject(image, forKey: cacheKey, cost: image.bytesPerRow * image.height)
        return image
    }

    func thumbnail(from image: CGImage, cacheKey: String) -> CGImage {
        let key = cacheKey as NSString
        if let cachedImage = cache.object(forKey: key) {
            return cachedImage
        }

        let size = CGSize(width: image.width, height: image.height)
        let thumbnail = CGImage.thumbnail(from: image, maxPixelSize: maxPixelSize(for: size))
        cache.setObject(thumbnail, forKey: key, cost: thumbnail.bytesPerRow * thumbnail.height)
        return thumbnail
    }
}

// MARK: - Private Methods

private extension SnapshotThumbnailWorker {
    func maxPixelSize(for size: CGSize) -> Int {
        size.width > size.height ? landscapeMaxPixelSize : portraitMaxPixelSize
    }

    func cacheKey(for node: FlowNode) -> NSString? {
        guard let metadata = node.snapshot else { return nil }
        return "\(node.testCaseID)/\(node.stepID)/\(metadata.createdDate.timeIntervalSince1970)" as NSString
    }
}
