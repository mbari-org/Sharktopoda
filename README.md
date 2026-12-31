# Sharktopoda

![MBARI logo](Requirements/assets/logo-mbari-3b.png)

Sharktopoda is a Mac video player application for viewing, creating, and modifying rectangular localizations directly on video. It is designed to interact with annotation and machine learning applications via a [UDP-based API](Requirements/UDP_Remote_Protocol.md).

It has been integrated with a number of MBARI's annotation tools including [vars-annotation](https://github.com/mbari-org/vars-annotation) and [vars-gridview](https://github.com/mbari-org/vars-gridview). To assist with integration with your own apps, there are the following pre-built libraries:

- Java: [vcr4j-remote](https://github.com/mbari-org/vcr4j/tree/master/vcr4j-remote). Available via [Maven](https://mvnrepository.com/artifact/org.mbari.vcr4j/vcr4j-remote)
- Python: [sharktopoda-client-py](https://github.com/kevinsbarnard/sharktopoda-client-py). Available via [PyPI](https://pypi.org/project/sharktopoda-client/) and can be installed with `pip install sharktopoda-client`

![Screen shot](Requirements/assets/SharkShot.png)

## Developers

Sharktopoda is a Swift/SwiftUI app with no third-party dependencies. You need a Mac with [Xcode](https://developer.apple.com/xcode/) installed; the app itself runs on macOS 13 or later. Run the commands below from the root of this repository.

### Build

In Xcode, open `Sharktopoda.xcodeproj` and press Cmd+B. From the command line:

```bash
xcodebuild -project Sharktopoda.xcodeproj -scheme Sharktopoda -derivedDataPath build/DerivedData build
```

This makes a Debug build, which does not need an Apple Developer account.

### Run

In Xcode, press Cmd+R. To open the app built by the command above:

```bash
open build/DerivedData/Build/Products/Debug/Sharktopoda.app
```

### Test

In Xcode, press Cmd+U to run all tests. From the command line:

```bash
# Unit tests
xcodebuild -project Sharktopoda.xcodeproj -scheme Sharktopoda -derivedDataPath build/DerivedData -only-testing:SharktopodaTests test

# Unit and UI tests
xcodebuild -project Sharktopoda.xcodeproj -scheme Sharktopoda -derivedDataPath build/DerivedData test
```

The tests launch Sharktopoda and may briefly open windows. The UI tests control the app, so avoid using the mouse and keyboard while they run.

Unit tests are in `SharktopodaTests/` and UI tests are in `SharktopodaUITests/`. Add new test files to the matching target in Xcode, or they will not run.

### Change the version number

The version is the `MARKETING_VERSION` build setting of the `Sharktopoda` target. To change it in Xcode:

1. Select the `Sharktopoda` project in the Project navigator, then the `Sharktopoda` target.
2. On the **General** tab, under **Identity**, change **Version**.

Or edit `Sharktopoda.xcodeproj/project.pbxproj` directly. The app's version appears twice, once for Debug and once for Release, and both must match. Leave the `MARKETING_VERSION = 1.0` entries alone; they belong to the test targets. For example, to go from 2.2.6 to 2.2.7:

```bash
sed -i '' 's/MARKETING_VERSION = 2\.2\.6;/MARKETING_VERSION = 2.2.7;/' Sharktopoda.xcodeproj/project.pbxproj
```

Check the result with:

```bash
xcodebuild -project Sharktopoda.xcodeproj -scheme Sharktopoda -showBuildSettings | grep MARKETING_VERSION
```

Commit the change, then tag the release commit with the version number, e.g. `git tag 2.2.7`.

### Build a release

`Scripts/release.sh` builds, signs, and notarizes the app for distribution. It requires MBARI's Developer ID certificate and a one-time notarization setup, described at the top of the script. Change the version number before running it. The script deletes and recreates the `build/` directory, and the finished app is `build/export/Sharktopoda.app`.
