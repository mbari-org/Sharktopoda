//
//  VideoInfo.swift
//  Created for Sharktopoda on 12/1/22.
//
//  Apache License 2.0 — See project LICENSE file
//

struct VideoInfo: Codable {
  var uuid: String
  var url: String
  var durationMillis: Int
  var frameRate: Float
  var width: Int
  var height: Int
  var isKey: Bool
  
  init(using videoWindow: VideoWindow) {
    let videoAsset = videoWindow.windowData.videoAsset
    self.uuid = videoAsset.id
    self.url = videoAsset.url.absoluteString
    self.durationMillis = videoAsset.duration.millis
    self.frameRate = videoAsset.frameRate
    self.width = Int(videoAsset.fullSize.width.rounded())
    self.height = Int(videoAsset.fullSize.height.rounded())
    self.isKey = videoWindow.windowData.windowKeyInfo.isKey
  }
}
