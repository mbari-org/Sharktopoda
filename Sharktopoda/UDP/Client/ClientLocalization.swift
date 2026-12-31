//
//  ClientLocalization.swift
//  Created for Sharktopoda on 11/11/22.
//
//  Apache License 2.0 — See project LICENSE file
//

import Foundation

struct ClientLocalization: Codable {
  let uuid: String
  let concept: String
  let durationMillis: Int
  let elapsedTimeMillis: Int
  let x: Int
  let y: Int
  let width: Int
  let height: Int
  let color: String

  init(for localization: Localization) {
    uuid = localization.id
    concept = localization.concept
    durationMillis = localization.duration.millis
    elapsedTimeMillis = localization.time.millis

    // Round the edges and derive the size. Rounding (or truncating) origin and size separately
    // can move the far edge, and truncating turns 14.999999999999998 into 14.
    let region = localization.region
    x = Int(region.minX.rounded())
    y = Int(region.minY.rounded())
    width = Int(region.maxX.rounded()) - x
    height = Int(region.maxY.rounded()) - y

    color = localization.hexColor
  }
}
