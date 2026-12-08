# RowerLive

Live indoor rower display for iPad. Connects to the rower over Bluetooth using the
standard Fitness Machine Service (FTMS) and shows pace /500m, stroke rate, distance,
time, power and heart rate. A Bluetooth heart-rate strap can be added too.

## Use it
Open **https://georgeh82.github.io/Rowerlive/** in a browser with Web Bluetooth:
- iPad / iPhone: the free **Bluefy** app (Safari has no Web Bluetooth)
- Computer: Chrome or Edge

## Contents
- `index.html`: the web app (everything in one file)
- `analysis/index.html`: laptop dashboard at https://georgeh82.github.io/Rowerlive/analysis/ (reads the synced copy, read only)
- `ios-app/RowerLive.swiftpm`: native SwiftUI version for Swift Playgrounds / Xcode
  (blocked for now by a Swift Playgrounds bug on iPadOS 27)
