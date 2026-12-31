//
//  VideoInfoTests.swift
//  Created for Sharktopoda.
//
//  Apache License 2.0 — See project LICENSE file
//

import AVFoundation
import XCTest
@testable import Sharktopoda

@MainActor
final class VideoInfoTests: XCTestCase {

  func testInfoResponsesIncludePixelSize() async throws {
    try await assertInfoSize(transform: .identity, width: 320, height: 240)
  }

  func testInfoResponsesApplyRotation() async throws {
    try await assertInfoSize(transform: CGAffineTransform(rotationAngle: .pi / 2), width: 240, height: 320)
  }

  func testCleanApertureIsNotApplied() async throws {
    try await assertInfoSize(settings: cleanAperture, width: 320, height: 240)
  }

  func testCleanApertureIsNotAppliedToRotatedVideo() async throws {
    try await assertInfoSize(transform: CGAffineTransform(rotationAngle: .pi / 2), settings: cleanAperture,
                             width: 240, height: 320)
  }

  func testPixelAspectRatioIsNotApplied() async throws {
    let settings = [AVVideoPixelAspectRatioKey: [
      AVVideoPixelAspectRatioHorizontalSpacingKey: 10,
      AVVideoPixelAspectRatioVerticalSpacingKey: 11,
    ]]
    try await assertInfoSize(settings: settings, width: 320, height: 240)
  }

  /// Crops to a different shape than the 320x240 frame
  private let cleanAperture = [AVVideoCleanApertureKey: [
    AVVideoCleanApertureWidthKey: 240,
    AVVideoCleanApertureHeightKey: 220,
    AVVideoCleanApertureHorizontalOffsetKey: 0,
    AVVideoCleanApertureVerticalOffsetKey: 0,
  ]]

  /// Checks that, for a generated 320x240 video, both info responses, the space used for
  /// localizations, the displayed video, and captured images all have the same size.
  private func assertInfoSize(transform: CGAffineTransform = .identity, settings: [String: Any] = [:],
                              width: Int, height: Int) async throws {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("VideoInfoTests-\(UUID().uuidString).mov")
    defer { try? FileManager.default.removeItem(at: url) }
    try await writeVideo(to: url, transform: transform, settings: settings)

    let asset = try await VideoAsset(id: UUID().uuidString.lowercased(), url: url)
    let window = VideoWindow(for: asset, with: SharktopodaData())
    // Detach the delegate so closing does not touch the app's shared state
    window.delegate = nil
    defer { window.close() }

    let info = try json(ControlResponseInfo(using: window))
    XCTAssertEqual(info["width"] as? Int, width)
    XCTAssertEqual(info["height"] as? Int, height)

    let allInfo = try json(ControlResponseAllInfo(with: [VideoInfo(using: window)]))
    let videos = try XCTUnwrap(allInfo["videos"] as? [[String: Any]])
    XCTAssertEqual(videos.count, 1)
    XCTAssertEqual(videos.first?["width"] as? Int, width)
    XCTAssertEqual(videos.first?["height"] as? Int, height)

    let size = CGSize(width: width, height: height)
    XCTAssertEqual(asset.fullSize, size)

    let playerItem = try XCTUnwrap(window.windowData.player.currentItem)
    let deadline = Date().addingTimeInterval(5)
    while playerItem.presentationSize == .zero, Date() < deadline {
      try await Task.sleep(nanoseconds: 10_000_000)
    }
    XCTAssertEqual(playerItem.presentationSize, size)

    let imageUrl = url.deletingPathExtension().appendingPathExtension("png")
    defer { try? FileManager.default.removeItem(at: imageUrl) }
    _ = try await asset.frameGrab(atFrame: 0, destination: imageUrl.path).get()
    let image = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: imageUrl)))
    XCTAssertEqual(CGSize(width: image.pixelsWide, height: image.pixelsHigh), size)
  }

  private func json(_ response: ControlResponse) throws -> [String: Any] {
    try XCTUnwrap(JSONSerialization.jsonObject(with: response.data()) as? [String: Any])
  }

  private func writeVideo(to url: URL, transform: CGAffineTransform, settings: [String: Any]) async throws {
    let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    let baseSettings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.proRes422,
      AVVideoWidthKey: 320,
      AVVideoHeightKey: 240,
    ]
    let input = AVAssetWriterInput(mediaType: .video,
                                   outputSettings: baseSettings.merging(settings) { $1 })
    input.transform = transform
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
    writer.add(input)
    guard writer.startWriting() else { throw try XCTUnwrap(writer.error) }
    writer.startSession(atSourceTime: .zero)

    var buffer: CVPixelBuffer?
    CVPixelBufferCreate(nil, 320, 240, kCVPixelFormatType_32BGRA, nil, &buffer)
    let pixels = try XCTUnwrap(buffer)

    for frame in 0..<5 {
      let deadline = Date().addingTimeInterval(5)
      while !input.isReadyForMoreMediaData {
        guard Date() < deadline else { return XCTFail("Video writer stalled") }
        try await Task.sleep(nanoseconds: 5_000_000)
      }
      XCTAssertTrue(adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30)))
    }
    input.markAsFinished()
    await writer.finishWriting()
    XCTAssertEqual(writer.status, .completed)
  }
}
