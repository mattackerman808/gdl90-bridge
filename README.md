# GDL90 Bridge

A simple iOS app that bridges GDL90 UDP data from aviation devices (Stratus, Sentry, Stratux) to a localhost WebSocket server, enabling web apps and PWAs to access ADS-B traffic, GPS, and AHRS data.

## Why

Aviation ADS-B receivers (Stratus, Sentry, etc.) broadcast data using the GDL90 protocol over UDP port 4000 on their WiFi network. Web browsers cannot access raw UDP sockets — there is no Web API for it. This app bridges the gap by listening for GDL90 UDP packets and re-serving them over a WebSocket on `localhost:8765`, which any web app running in Safari can connect to.

## What it does

```
Stratus/Sentry ──UDP:4000──→ GDL90 Bridge ──WS:localhost:8765──→ Safari/PWA
```

- Listens on **UDP port 4000** for GDL90 data from the aviation device's WiFi network
- Serves a **WebSocket server on localhost:8765** (only accepts connections from the device itself)
- Forwards raw GDL90 binary frames as WebSocket binary messages
- Uses only Apple's `Network.framework` — zero third-party dependencies

## Data available via the bridge

The GDL90 protocol carries:
- **ADS-B Traffic** — nearby aircraft positions, altitudes, speeds, callsigns
- **GPS Position** — WAAS-capable lat/lon/altitude from the device
- **AHRS** — attitude (pitch, roll, heading) at ~5Hz
- **FIS-B Weather** — NEXRAD radar, METARs, TAFs, TFRs, AIRMETs, SIGMETs

## Setup

### Build (requires Xcode 15+ and a developer account)

```bash
# Option A: Using xcodegen
brew install xcodegen
xcodegen generate
open GDL90Bridge.xcodeproj

# Option B: Manual
# 1. Create a new iOS App project in Xcode (SwiftUI, iOS 16+)
# 2. Replace the generated files with the contents of GDL90Bridge/GDL90Bridge/
# 3. Add the entitlements file
# 4. Enable Background Modes > Audio (keeps the bridge alive)
```

### Install via TestFlight

If someone has built and distributed this via TestFlight, just install it from the TestFlight app.

### Usage

1. Connect your iPad to your Stratus/Sentry WiFi network
2. Open GDL90 Bridge and tap **Start Bridge**
3. Open your web app in Safari — connect to `ws://localhost:8765`
4. Use Split View to keep both apps active

## Web app integration

Connect from JavaScript:

```javascript
const ws = new WebSocket('ws://localhost:8765');
ws.binaryType = 'arraybuffer';

ws.onmessage = function(event) {
  const bytes = new Uint8Array(event.data);
  // Parse GDL90 frames from bytes
  // See: FAA GDL90 Data Interface Specification
  //      ForeFlight GDL90 Extended Specification
};
```

## Background execution

iOS will suspend background apps. To keep the bridge running while using Safari:

- **Recommended:** Use iPad Split View (bridge + Safari side by side)
- The app requests the `audio` background mode as a keepalive mechanism

## License

MIT
