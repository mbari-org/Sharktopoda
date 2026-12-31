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

  /// Checks the encoded JSON of both info responses for a generated 320x240 video.
  private func assertInfoSize(transform: CGAffineTransform, width: Int, height: Int) async throws {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("VideoInfoTests-\(UUID().uuidString).mov")
    defer { try? FileManager.default.removeItem(at: url) }
    try await writeVideo(to: url, transform: transform)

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
  }

  private func json(_ response: ControlResponse) throws -> [String: Any] {
    try XCTUnwrap(JSONSerialization.jsonObject(with: response.data()) as? [String: Any])
  }

  private func writeVideo(to url: URL, transform: CGAffineTransform) async throws {
    let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
      AVVideoCodecKey: AVVideoCodecType.jpeg,
      AVVideoWidthKey: 320,
      AVVideoHeightKey: 240,
    ])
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
