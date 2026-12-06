# RowerLive (v0.1)

iPad app that connects to an indoor rower over Bluetooth (FTMS, the standard
Fitness Machine Service) and shows live pace /500m, stroke rate, distance, time,
power and heart rate. A Bluetooth heart-rate strap can be connected too.

## Run it on your iPad (no Mac needed)
1. Install **Swift Playgrounds** from the App Store on the iPad.
2. Copy the whole `RowerLive.swiftpm` folder to the iPad (iCloud Drive / Files / AirDrop).
3. Open it in Swift Playgrounds and press Run. Allow Bluetooth when asked.
4. Wake the rower's monitor (row a few strokes) and tap it in the list.

## Or on a Mac
Open `RowerLive.swiftpm` in Xcode 15+, pick your iPad as the run target, set your team under Signing, and Run.

## Files
- `RowerConnection.swift`: Bluetooth scan / connect / auto-reconnect, demo mode
- `RowerData.swift`: FTMS Rower Data (0x2AD1) and Heart Rate (0x2A37) parsers
- `LiveView.swift`: the live workout screen
- `ContentView.swift`: the device picker

## Not yet
Workouts (intervals, targets) and the workout log come next.
Rowers that don't speak FTMS (some use a brand-specific protocol) will need an extra adapter in `RowerConnection`.
