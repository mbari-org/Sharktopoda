//
//  ClientLocalizationTests.swift
//  Created for Sharktopoda.
//
//  Apache License 2.0 — See project LICENSE file
//

import AVFoundation
import XCTest
@testable import Sharktopoda

final class ClientLocalizationTests: XCTestCase {

  func testWholePixelRegionIsUnchanged() {
    assertPixels(CGRect(x: 15, y: 20, width: 30, height: 40), 15, 20, 30, 40)
  }

  func testFloatingPointNoiseDoesNotShiftBox() {
    assertPixels(CGRect(x: 14.999999999999998, y: 19.999999999999996,
                        width: 29.999999999999996, height: 39.99999999999999), 15, 20, 30, 40)
  }

  /// Far edges are 25.9 and 20.8, so the box must end at 26 and 21
  func testRoundsEdgesAndDerivesSize() {
    assertPixels(CGRect(x: 15.9, y: 10.4, width: 10.0, height: 10.4), 16, 10, 10, 11)
  }

  func testBoxAtFarEdgeStaysInsideVideo() {
    assertPixels(CGRect(x: 1909.5, y: 1069.5, width: 10.5, height: 10.5), 1910, 1070, 10, 10)
  }

  /// A box scaled to the screen and back, as happens on a drag, keeps its pixels at any window size
  func testScreenRoundTripPreservesPixels() {
    let fullSize = CGSize(width: 1920, height: 1080)
    let box = CGRect(x: 15, y: 13, width: 623, height: 475)
    for viewWidth in 600...1900 {
      let scale = CGFloat(viewWidth) / fullSize.width
      let onScreen = CGRect(x: box.minX * scale, y: box.minY * scale,
                            width: box.width * scale, height: box.height * scale)
      let back = fullSize.width / CGFloat(viewWidth)
      assertPixels(CGRect(x: onScreen.minX * back, y: onScreen.minY * back,
                          width: onScreen.width * back, height: onScreen.height * back), 15, 13, 623, 475)
    }
  }

  private func assertPixels(_ region: CGRect, _ x: Int, _ y: Int, _ width: Int, _ height: Int,
                            file: StaticString = #filePath, line: UInt = #line) {
    let localization = Localization(at: .zero, with: region, layer: CAShapeLayer(),
                                    fullSize: CGSize(width: 1920, height: 1080))
    let sent = ClientLocalization(for: localization)
    XCTAssertEqual([sent.x, sent.y, sent.width, sent.height], [x, y, width, height], file: file, line: line)
  }
}
