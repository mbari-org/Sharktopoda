# Sharktopoda 2 Requirements

_Sharktopoda 2_ will be a video player that supports MBARI's video annotation and machine learning efforts. It is a native desktop application that will support remote control from other applications via UDP. In addition, it will display rectangular regions of interest (ROIs, aka _localizations_, aka _bounding boxes_) and allow the user to interact (e.g. create, edit, delete) with them. A brief example is illustrated at <https://youtu.be/FKeuG8-UYC0>/

## Overview

_Sharktopoda 2_ will be a Max OS X video playback application based on AVFoundation/AVKit. It supports a UDP connection allowing other local applications to connect to it. This connection allows:

1. Other applications to remotely control and query Sharktopoda.
2. Other applications to send localizations, which are named rectangular regions of interest, to Sharktopoda as well as commands that update, remove, clear, and select localizations in Sharktopoda.
3. Sharktopoda to send commands that add, update, remove, and select localizations in the remote app, and to notify it when an `open` or `frame capture` has finished.

Sharktopoda will display videos (either local files or remote URL's) in windows just like Apples' QuickTime app does. Each window will have a unique UUID associated to the window (more about that below). Sharktopoda can route control/query commands to the appropriate video window with this UUID.

Sharktopoda will support the creating, editing, deletion, and display of bounding boxes over top of the video. The video player will display prexisting bounding boxes over the video at the correct frame.

**Special note — <a name="elapsedTimeMillis"></a>`elapsedTimeMillis`:**
MBARI annotation and ML tooling address video frame presentation using ffmpeg's presentation timestamp (PTS) rules. For compatibility purposes, an `elapsedTimeMillis` value in Sharktopoda will identify the first video frame whose PTS is greater than or equal to that time — the same rule ffmpeg uses for accurate seek (`-ss` before `-i`). Outbound `elapsedTimeMillis` values will be that frame's PTS truncated to whole milliseconds. Seek, capture, elapsed-time query, and localization anchors will all use this contract so Sharktopoda and ffmpeg-based services resolve the same frame for the same millisecond value.

## UI

The UI can be based on the stock AVKit toolkit. Do not use floating controls in the video player as this will interfere with the ability to draw bounding bxoes on top of the video. If using AVKit, use inline controls (i.e. `AVPlayerViewControlsStyle.inline`) The window should be able to be resized. The ability to make a video window full-screen is nice-to-have, but not required.

## Configuring the UDP Port

- Under _Preferences_, a user should be able to specify the UDP port that can be used by a remote application to connect to, and control, Sharktopoda.
- This UDP port should be saved as a preference so it is preserved and restored if an application is shut down and restarted.

## UDP Remote Protocol

The commands, responses, and message formats that Sharktopoda must support are specified in [UDP_Remote_Protocol.md](UDP_Remote_Protocol.md):

- [Control commands](UDP_Remote_Protocol.md#control_commands), which remote applications use to control and query Sharktopoda
- [Localization commands](UDP_Remote_Protocol.md#localization_commands), which add, remove, update, clear, and select localizations
- [Client commands](UDP_Remote_Protocol.md#client-commands), which Sharktopoda sends to the remote application

In addition to the protocol, [frame capture](UDP_Remote_Protocol.md#frame_capture) should not interfere with video playback.
