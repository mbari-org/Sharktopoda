# UDP Remote Protocol

## <a name="overview">Overview

### <a name="control_commands"></a> Control Commands

`Sharktopoda 2` will support a remote protocol that will allow other applications to send commands
to it via UDP. The protocol will support the following control commands:

- [Connect](#connect)
- [Open](#open)
- [Close](#close)
- [Show](#show)
- [Request information](#req_info)
- [Request all information](#req_info_all)
- [Play](#play)
- [Pause](#pause)
- [Request elapsed time](#elapsed)
- [Request player state](#player_state)
- [Seek elapsed time](#seek)
- [Frame advance](#frame_advance)
- [Frame capture](#frame_capture)
- [Ping](#ping)


##### <a name="localization_commands"></a> Localization Commands

In addition to the control commands, the remote protocol will also support commands for managing information about localizations, aka rectangular regions of interest, displayed over video during playback.

[Localizations](#localizations)

- [Add localizations](#add_localizations)
- [Remove localizations](#remove_localizations)
- [Update localizations](#update_localizations)
- [Clear localizations](#clear_localizations)
- [Select localizations](#select_localizations)

##### Command-Response Pattern

```mermaid
sequenceDiagram
    autonumber
    participant R as Remote App
    participant S as Sharktopoda
    
    R->>+S: {"command": "some command", ...}
    S-->>-R: {"response": "some command" ...}
```

##### Command Message Failures

All commands are expected to be valid JSON messages as per the individual command descriptions herein. 

NOTE: JSON examples in this document are illustrative. `//` comments and `<placeholders>` are not valid JSON and must not be sent.

A message whose JSON is valid but whose field *values* are invalid (e.g. a malformed URL) is reported using that command's normal `failed` response with a descriptive `cause`.

A message that cannot be parsed, or whose structure is wrong (missing or mistyped fields), is reported as:

```json
{
  "response": "<request command>",
  "status": "failed",
  "cause": "Invalid message"
}
```

If the `command` itself cannot be determined, `<request command>` is `"unknown"`. A well-formed message with an unrecognized `command` is also reported with `"response": "unknown"` and `"status": "failed"`; its `cause` is `"unknown command: <command>"`.

NOTE: Sharktopoda does not determine or report why the message structure was invalid. It is expected the developer of the control messaging app will consult these requirements to determine the actual cause.

##### Failure Causes

| Cause | Used by |
|---|---|
| `No video for uuid` | all commands addressed by `uuid`, except `close` (which always responds `ok`) |
| `No open videos` | `request information` |
| `Malformed URL` | `open` |
| `elapsedTimeMillis before start` / `elapsedTimeMillis past end` | `seek elapsed time` |
| `Cannot advance video in that direction` | `frame advance` |
| `Image exists at location` / `Image location not writable` | `frame capture` |
| `Invalid message` | any unparseable or mis-structured message |


### Client Commands

Sharktopoda can also send certain commands to the Remote App. These commands are explicitly sent to the **host/port** established by a preceding [connect](#connect) control command. The amount of time to wait for a response (i.e. timeout) will be set in the preferences UI. These commands are:

- [Add localizations](#add_localizations) — remote replies `{"response":"add localizations",...}`
- [Remove localizations](#remove_localizations)
- [Update localizations](#update_localizations)
- [Select localizations](#select_localizations)
- [Ping](#ping)
- [Open done](#open) — no reply required
- [Frame capture done](#frame_capture) — remote replies `{"response":"frame capture done","status":"ok"}`

```mermaid
sequenceDiagram
    autonumber
    participant R as Remote App
    participant S as Sharktopoda
    
    S->>+R: {"command": "some command", ...}
    R-->>S: {"response": "some command" ...}
```

## Commands Accepted via the UDP port

Sharktopoda will receive JSON messages and respond with JSON via the UDP port configured under Preferences. __NOTE__: The messages below are pretty formatted for clarity, they do not need to be in the application. It's recommended that the messages are minified. The order of the JSON fields is not important. The maximum message size is 4096 bytes and should be encoded as UTF-8.

The application should support the following commands and corresponding functions:

[Back](#control_commands)

### <a name="connect"></a> Connect

 Establishes a remote host and port number that Sharktopoda (the video player) can send outgoing UDP messages to another application. When a `connect` command is received, Sharktopoda should send a [ping](#ping) command to verify that the port is reachable.

 ```mermaid
sequenceDiagram 
    participant R as Remote App
    participant S as Sharktopoda

    Note over R,S: connect sent to Sharktopoda's UDP port
    R->>+S: {"command": "connect", "port": <port number>}
    S-->>-R: {"response": "connect", "status": "ok"}

    Note over R,S: ping sent to <port number> to verify it is open.
    S->>+R: {"command": "ping"}
    alt Ping timed out
      S->>S: Display error dialog
    else Ping succeeded
      R-->>-S: {"response": "ping"}
      S->>S: Set port/host in memory for later use
      Note over R,S: Use port/host for outgoing commands, e.g.:
      S->>+R: {"command": "add localizations", ...}
      R-->>-S: {"response": "add localizations", ...}
    end
 ```

 There are 2 forms of this message. The first form omits the `host` field; Sharktopoda assumes that the host is **localhost**.

```json
{
  "command": "connect",
  "port": 8095
}
```

The second form explicitly specifies the `host`:

```json
{
  "command": "connect",
  "port": 8095,
  "host": "some.server.org"
}
```

For both message formats, it should always respond with an `ok` message:

```json
{
  "response": "connect",
  "status": "ok"
}
```

[Back](#control_commands)

### <a name="open"></a> Open

Opens the specified video in a new window. The application should associate the `url` and `uuid` with the window. (More on that later). If a new window is opened, the video should be immediately paused. (We don't want the video to autoplay when it is first opened)

If a window with the `uuid` already exits, treat the open command as `show` command below, and a success response returned.

```mermaid
sequenceDiagram
    participant R as Remote App
    participant S as Sharktopoda
    participant V as Open Videos

    R->>S: {"command": "open", ...}
    alt URL malformed
      S-->>R: {"response": "open", "status": "failed", "cause": "Malformed URL"}
    else UUID already open
      S->>V: Bring window to front/focus
      S-->>R: {"response": "open", "status": "ok"}
      S-)R: {"command": "open done", "status": "ok", ...}
    else UUID not open
      S-->>R: {"response": "open", "status": "ok"}
      S-)V: Open video and associate UUID with window (background thread)
      S-)R: {"command": "open done", "status": "ok" or "failed", ...}
    end
```

#### Open URL

```json
{
  "command": "open",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "url": "http://someurl/at/moviefile.mov"
}
```

#### Open File (using file URL)

```json
{
  "command": "open",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "url": "file:/somefile/at/moviefile.mp4"
}
```

Sharktopoda validates the request synchronously and responds immediately. An `ok` response means the request was accepted; the video may still fail to load (see `open done`). The only immediate `failed` response is cause `Malformed URL`, when the `url` cannot be parsed.

```json
{
  "response": "open",
  "status": "ok"
}
```

While a video is loading (after the `open` response, before `open done`), Sharktopoda accepts fire-and-forget commands targeting that video's `uuid` (e.g. `add localizations`, `clear localizations`, `play`, `seek`, `close`) and queues them, responding with an immediate `ok`. Queued commands are applied in arrival order once the window has opened. If the video fails to open, queued commands are dropped and an `open done` with `status: failed` is sent. Query commands whose response carries data (`request elapsed time`, `request player state`) are not queued and still respond `failed` with cause `No video for uuid` until the video has loaded.

Sharktopoda will proceed with processing the command on a background thread. Upon completion of background processing, Sharktopoda shall send an `open done` message to the **host/port** established via a `connect` command. This is a Sharktopoda-initiated message, so (like `frame capture done`) it uses the `command` key. The remote app is not required to reply.

##### Successfully opened video

```json
{
  "command": "open done",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "status": "ok"
}
```

##### Failed to open video

```json
{
  "cause": "<cause>",
  "command": "open done",
  "status": "failed",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

If an `open` command names a `uuid` that is already open, Sharktopoda brings that window to the front, responds `ok`, and also sends `open done` with `status: ok`.

[Back](#control_commands)

### <a name="close"></a> Close

It should close the window with the corresponding `uuid`:

```json
{
  "command": "close",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

Close is idempotent and always responds with `ok`, including when no window with a matching `uuid` exists (the video is already closed, which is the state the caller wanted):

```json
{
  "response": "close",
  "status": "ok"
}
```

[Back](#control_commands)

### <a name="show"></a> Show

Focuses the window containing the video with the given `uuid` and brings it to the front of all open Sharktopoda windows. Some UI toolkits do not grab focus if the app is not already focused. In that case, simply bring the window to the front of the other open Sharktopoda windows.

```json
{
  "command": "show",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

Show should respond with an ack:

```json
{
  "response": "show",
  "status": "ok"
}
```

If the window with `uuid` does not exist it should respond with

```json
{
  "response": "show",
  "status": "failed",
  "cause": "No video for uuid"
}
```

[Back](#control_commands)

### <a name="req_info"></a> Request Video Information for the focused or top most (in Z- order) Window

```json
{"command": "request information"}
```

It should return the `uuid` and `url` of the current or last focused window as well as the length of the video in milliseconds (named as `durationMillis`), the `frameRate` of the video file, and the `width` and `height` of the video in pixels. The `isKey` field indicates if the window is currently handling user keyboard input.

`width` and `height` are integers giving the size of the full encoded video frame, regardless of the current window size. Any rotation stored in the video file is applied. A clean aperture (the `clap` atom) and a non-square pixel aspect ratio are _not_ applied. This is the same size as the video Sharktopoda displays (before scaling to the window) and the images saved by [frame capture](#frame_capture), and the same coordinate space used by [localizations](#localizations).

```json
{
  "response": "request information",
  "status": "ok",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "url": "http://someurl/and/moviefile.mov",
  "durationMillis": 150000,
  "frameRate": 29.97,
  "width": 1920,
  "height": 1080,
  "isKey": true
}
```

If no video windows are currently available (i.e., either no successful `open` commands or all previously opened videos have been closed), it should respond with

```json
{
  "response": "request information",
  "status": "failed",
  "cause": "No open videos"
}
```

[Back](#control_commands)

### <a name="req_info_all"></a> Request information for all open videos

```json
{"command": "request all information"}
```

It should return info for all open videos. The fields of each video, including `width` and `height`, are the same as in [`request information`](#req_info):

```json
{
  "response": "request all information",
  "status": "ok",
  "videos": [
    {
      "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
      "url": "http://someurl/and/moviefile.mov",
      "durationMillis": 150000,
      "frameRate": 29.97,
      "width": 1920,
      "height": 1080,
      "isKey": false
    },
    {
      "uuid": "c63df8a2-f20d-41cb-b287-b8f580b4c281",
      "url": "file://someotherurl/and/moviefile.mp4",
      "durationMillis": 250300,
      "frameRate": 59.97,
      "width": 3840,
      "height": 2160,
      "isKey": true
    }
  ]
}
```

If there are no open video windows, it responds `ok` with an empty `videos` array (unlike `request information`, which responds `failed` with cause `No open videos`):

```json
{
  "response": "request all information",
  "status": "ok",
  "videos": []
}
```

[Back](#control_commands)

### <a name="play"></a> Play

Play the video associated with the `uuid`. The `play` rate will be **1.0** which is normal playback speed.

```json
{
  "command": "play",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

Optionally the `play` command can contain a `rate` for the playback. A positive rate is forward,
negative is reverse. 1.0 is normal speed, 2.0 is twice normal speed. -0.5 is half speed in reverse.

```json
{
  "command": "play",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "rate": -2.4
}
```

It should respond with:

```json
{
  "response": "play",
  "status":"ok"
}
```

or

```json
{
  "response": "play",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#control_commands)

### <a name="pause"></a> Pause

Pauses the playback for the video specified by the `uuid`:

```json
{
  "command": "pause",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

It should respond with:

```json
{
  "response": "pause",
  "status":"ok"
}
```

or, in the case of failure, such as the requested video `uuid` does not exist:

```json
{
  "response": "pause",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#control_commands)

### <a name="elapsed"></a> Request elapsed time

Return the `elapsedTimeMillis` of the currently displayed frame (see [`REQUIREMENTS.md` special note on `elapsedTimeMillis`](REQUIREMENTS.md#elapsedTimeMillis)).

```json
{
  "command": "request elapsed time",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

It should respond with:

```json
{
  "response": "request elapsed time",
  "elapsedTimeMillis": 12345,
  "status": "ok"
}
```

or the following in the `uuid` does not exist:

```json
{
  "response": "request elapsed time",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#control_commands)

### <a name="player_state"></a> Request Player State

Return the current playback state of the video (by `uuid`) and the actual rate that the video is playing. Possible states are: `shuttling forward`, `shuttling reverse`, `paused`, `playing`.

- _playing_ is when the video is playing at a rate of 1.0
- _shuttling forward_ is when the video is playing with a positive rate that is not equal to 1.0
- _shuttling reverse_ is when the video is playing with a negative rate.
- _paused_ is obvious. (Not playing)

```json
{
  "command": "request player state", 
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

An example response is shown below. `status` is always `ok` or `failed`, as with every other response; the play state is in `state`:

```json
{
  "response": "request player state",
  "status": "ok",
  "state": "playing",
  "rate": 1.0,
  "elapsedTimeMillis": 12345
}
```

or a failed response if the `uuid` does not exist:

```json
{
  "response": "request player state", 
  "status": "failed",
  "cause": <cause>
}
```

[Back](#control_commands)

### <a name="seek"></a> Seek Elapsed Time

Seek to the frame identified by `elapsedTimeMillis` (see [`REQUIREMENTS.md` special note on `elapsedTimeMillis`](REQUIREMENTS.md#elapsedTimeMillis)).

```json
{
  "command": "seek elapsed time",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "elapsedTimeMillis": 12345
}
```

Seek should respond with an `ok` message:

```json
{
  "response": "seek elapsed time",
  "status": "ok"
}
```

or the following in the `uuid` does not exist or the `elapsedTimeMillis` is before/after the videos start/end:

```json
{
  "response": "seek elapsed time",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#control_commands)

### <a name="frame_advance"></a> Frame advance

Advance or regress one frame for the given video. If the `direction` field is positive (i.e. 1) the the video should be advance one frame. If the `direction` is negative (-1), then the video should go back one frame. The command is:

```json
{
  "command": "frame advance",
  "uuid": "cb5cf7f1-e19c-40ba-b176-a7e479a3cdef",
  "direction": 1
}
```

Frame advance should respond with an `ok` message:

```json
{
  "response": "frame advance",
  "status": "ok"
}
```

or the following in the `uuid` does not exist:

```json
{
  "response": "frame advance",
  "status": "failed",
  "cause": "No video for uuid"
}
```

[Back](#control_commands)

### <a name="frame_capture"></a> Frame capture

The frame capture command specifies the local image file path as well as a reference id for the image (used by the calling controller, not Sharktopoda). 

```json
{
  "command": "frame capture",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170",
  "imageLocation": "/Some/path/to/save/image.png",
  "imageReferenceUuid": "aa4cf7f1-e19c-40ba-b176-a7e479a3cdef"
}
```

Capture the currently displayed frame for the specified **uuid** and respond immediately. On success, `frame capture done` includes that frame’s `elapsedTimeMillis` (see [`REQUIREMENTS.md` special note on `elapsedTimeMillis`](REQUIREMENTS.md#elapsedTimeMillis)). 

```json
{
  "response": "frame capture",
  "status": "ok"
}
```

A frame capture request shall report errors as:

```json
{
  "response": "frame capture",
  "status": "failed",
  "cause": <cause>
}
```

Errors include:

- Video for **uuid** not open
- Cannot write image to specified location
- Image at specified location exists
- Specified image location is a malformed file path
- Process fails to create a PNG image from capture

Upon sending an `ok` response message, Sharktopoda will proceed with frame capture processing on a background thread.

Upon completion of background frame capture processing, Sharktopoda shall use the **host/port** established with a prior `connect` command to send the message:

```json
{
  "command": "frame capture done",
  "elapsedTimeMillis": 12345,
  "imageReferenceUuid": "aa4cf7f1-e19c-40ba-b176-a7e479a3cdef",
  "imageLocation": "/Some/path/to/save/image.png",
  "status": "ok",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

If an error occurres in frame capture processing, Sharktopoda shall send a `frame capture done` response:

```json
{
  "cause": <error message>,
  "command": "frame capture done",
  "imageReferenceUuid": "aa4cf7f1-e19c-40ba-b176-a7e479a3cdef",
  "imageLocation": "/Some/path/to/save/image.png",
  "status": "failed",
  "uuid": "b52cf7f1-e19c-40ba-b176-a7e479a3b170"
}
```

The `frame capture` processing flow is as follows:

```mermaid
sequenceDiagram 
    participant R as Remote App
    participant S as Sharktopoda
    participant V as Open Videos
    participant disk as Local Disk

    Note over R,S: Set up. This happens when remote app starts
    R->>+S: {"command": "connect", "port": 8899}
    S-->>-R: {"response": "connect", "status": "ok" }

    S->>S: Ready to send messages to Remote App via port 8899

    Note over R,S: Frame capture sequence
    R->>+S: {"command": "frame capture", ... }
    S->>V: find video by UUID
    alt video UUID does not exist
      S-->>R: {"response": "frame capture", "status": "failed", "cause": "<cause>" }
    else video UUID exists
      S-->>-R: {"response": "frame capture", "status": "ok" }
      Note over S,disk: On a separate thread. Don't block incoming UDP commands
      S->>V: Capture image and elapsed time into video
      S->>disk: write lossless PNG to disk at imageLocation
      alt Unable to write PNG to imageLocation
        S->>+R: {"command": "frame capture done", "status": "failed", ...}
      else write PNG was successful
        S->>R: {"command": "frame capture done", "status": "ok", ...}
      end
      R-->>-S: {"response": "frame capture done", "status": "ok"}
    end
```

[Back](#control_commands)

### <a name="ping"></a> Ping

This command checks the Sharktopoda server is responding on the Preferences specfied **port**:

```json
{
  "command": "ping"
}
```

```json
{
  "response": "ping",
  "status": "ok"
}
```

## <a name="localizations"></a> Localizations

A localization defines a rectangular region of interest on the video. Users should be able to draw these regions directly on a video window of the Sharktopoda app. Sharktopoda will, in turn, notify the remote app that a new localization has been created. Sharktopoda needs to be able to handle 10,000s of localizations in a video and have them drawn on the correct frames as the video is playing, shuttling, etc. A Localization is also called an `Annotation` and has the following properties:

- `uuid` - The unique identifier for an annotation. UUID v4 (random) is recommended.
- `concept` - The label associated with a localization that identifies the object in the region of interest. In theory, the concept can be up to 256 characters long, but in practice it is much shorter.
- `elapsedTimeMillis` - Frame anchor for display (see [`REQUIREMENTS.md` special note on `elapsedTimeMillis`](REQUIREMENTS.md#elapsedTimeMillis)).
- `durationMillis` - How long the localization remains valid from that anchor (`elapsedTimeMillis` … `elapsedTimeMillis` + `durationMillis`). Default `0` means a single frame. This field may be present but can be ignored for now.
- `x` - The x coordinate of the localization in pixels.
- `y` - The y coordinate of the localization in pixels.
- `width` - The width of the localization in pixels.
- `height` - The height of the localization in pixels.
- `color` - The color used to draw the localization.

`x`, `y`, `width`, and `height` are in the same coordinates as the unscaled video. Localizations use an "ocean" coordinate system where origin is the upper-left, +X is right, +Y is down:

![Image Coordinate System](assets/ImageCoordinateSystem.png)

##### Whole pixels and normalized coordinates

In this protocol, a localization's `x`, `y`, `width`, and `height` are always **pixel** values, never normalized ones. This section uses these names to keep the two apart:

| Name | Meaning | Type |
|---|---|---|
| `x`, `y`, `width`, `height` | The localization fields in this protocol, in pixels | integer |
| `xNorm`, `yNorm`, `widthNorm`, `heightNorm` | The same box normalized to `[0,1]`, as stored by other applications. Never sent to Sharktopoda | decimal |
| `videoWidth`, `videoHeight` | The size of the video in pixels: the `width` and `height` returned by [`request information`](#req_info) | integer |

`x`, `y`, `width`, and `height` must be JSON integers. A message containing a fractional value, such as `10.5`, is rejected with cause `Invalid message`.

An integer pixel coordinate names the edge _before_ that pixel, so a box covers the pixels from `x` up to, but not including, `x + width`. The right edge of a 1920 pixel wide video is 1920.

When a box has fractional pixel values, round its _edges_ to the nearest integer and derive the size from them. Do not round or truncate the width and height directly, as that can move the far edge by a pixel. Sharktopoda follows this rule for the localizations it sends.

To convert a normalized box to the pixel values used in this protocol:

```
left   = round(xNorm * videoWidth)
top    = round(yNorm * videoHeight)
right  = round((xNorm + widthNorm) * videoWidth)
bottom = round((yNorm + heightNorm) * videoHeight)

x      = left
y      = top
width  = right - left
height = bottom - top
```

To convert pixel values from this protocol to a normalized box, divide as decimals (not integer division) and do not round:

```
xNorm      = x / videoWidth
yNorm      = y / videoHeight
widthNorm  = width / videoWidth
heightNorm = height / videoHeight
```

For example, in a 1920 x 1080 video:

| | x | y | width | height |
|---|---|---|---|---|
| Normalized | `xNorm` = 0.25 | `yNorm` = 0.5 | `widthNorm` = 0.1 | `heightNorm` = 0.2 |
| Pixels | `x` = 480 | `y` = 540 | `width` = 192 | `height` = 216 |

NOTE: `videoWidth` and `videoHeight` are the size of the full encoded frame. Other software may report a different size for videos with a clean aperture (the `clap` atom) or non-square pixels, so use the values from `request information` for localizations exchanged with Sharktopoda.

Localizations can be added, selected, deleted, or modified from either a remote app __or__ from Sharktopoda. If a localization is created/mutated in Sharktopoda, it will notify the remote app using UDP via the port defined by the `connect` command.

Incoming messages will be no larger than 4096 bytes. In practice, the remote application will not send more than 10 localizations to Sharktopoda in a single Add or Update message.

[Back](#localization_commands)

### <a name="add_localizations"></a> Add Localizations

The initiating app (both sharktopoda and the remote app can create localizations) will send a notification of a new localizations to the other app.

```json
{
  "command": "add localizations",
  "uuid": "<the video's uuid>",
  "localizations": [
    {
      "uuid": "<uuid unique to this localization>",
      "concept": "Bathybembix bairdii",
      "elapsedTimeMillis": 49211,
      "durationMillis": 25, // optional, default is 0;
      "x": 1076,
      "y": 13,
      "width": 623,
      "height": 475,
      "color": "#FFDDDD" // optional field. if unspecified, the default is from the Annotation preferences pane
    }
  ]
}
```

The receiving app should respond with an `ok` message:

```json
{
  "response": "add localizations",
  "status": "ok"
}
```

or a failure if the video with `uuid` does not exist:

```json
{
  "response": "add localizations",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#localization_commands)

### <a name="remove_localizations"></a> Remove Localizatons

The initiating app will send a notification of localizations to be deleted.

```json
{
  "command": "remove localizations",
  "uuid": "<the video's uuid>",
  "localizations": [
    "<uuid for localization A>",
    "<uuid for localization B>"
  ]
}
```

The receiving app will respond with an `ok` message:

```json
{
  "response": "remove localizations",
  "status": "ok"
}
```

or a failure if the video with `uuid` does not exist:

```json
{
  "response": "remove localizations",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#localization_commands)

### <a name="update_localizations"></a> Update Localizations

Update existing localizations in Sharktopoda. If a matching localization's `uuid` does not already exist in Sharktopoda, ignore that localization. (i.e. do not add, do not update).

NOTE: The Sharktopoda app provides for modification to localization `x`, `y`, `width`, and `height` values via mouse dragging of a localization region (to either move or resize the region). All other fields may be updated from the Remote App with the exception of the localization `uuid` value, which is used to identify the localization itself and is therefore immutable.

```json
{
  "command": "update localizations",
  "uuid": "<the video's uuid>",
  "localizations": [
    {
      "uuid": "<uuid unique to this localization>",
      "concept": "Bathybembix bairdii",
      "elapsedTimeMillis": 49211,
      "durationMillis": 25, // optional, default is 0;
      "x": 1076,
      "y": 13,
      "width": 623,
      "height": 475,
      "color": "#FFDDDD" // optional field. if unspecified, the default is from the Annotation preferences pane
    }
  ]
}
```

The receiving app will respond with an `ok` message:

```json
{
  "response": "update localizations",
  "status": "ok"
}
```

or a failure if the video with `uuid` does not exist:

```json
{
  "response": "update localizations",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#localization_commands)

### <a name="clear_localizations"></a> Clear Localizations

This will only be sent from the remote app to Sharktopoda (not vice versa). Sharktopoda should remove all cached information about the localizations for a given video.

```json
{
  "command": "clear localizations",
  "uuid": "<the video's uuid>"
}
```

Sharktopoda will respond with an `ok` message:

```json
{
  "response": "clear localizations",
  "status": "ok"
}
```

or a failure if the video with `uuid` does not exist:

```json
{
  "response": "clear localizations",
  "status": "failed",
  "cause": <cause>
}
```

[Back](#localization_commands)

### <a name="select_localizations"></a> Select Localizations

This indicates which localizations are _selected_. Selected localizations should be drawn in the selected color specified in app Preferences and display the corresponding `concept` field of the localiztion.  If only a single localization is selected, that localization should become editable and be able to be moved and resized. When a `select` command is received, all previously selected annotations should no longer be selected and should be drawn using their original or default color. Any localization `uuid`s that do not exist in Sharktopoda should be ignored.

```json
{
  "command": "select localizations",
  "uuid": "<the video's uuid>",
  "localizations": [
    "<uuid for localization A>",
    "<uuid for localization B>"
  ]
}
```

```json
{
  "response": "select localizations",
  "status": "ok"
}
```

or a failure if the video with `uuid` does not exist:

```json
{
  "response": "select localizations",
  "status": "failed",
  "cause": "No video for uuid"
}
```
