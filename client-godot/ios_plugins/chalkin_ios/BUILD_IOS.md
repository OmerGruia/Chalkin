# Building `ChalkinIOS` for iOS / iPadOS (Free Apple ID Personal Team)

1. **Prerequisites**
   - macOS with Xcode 15+ installed.
   - Godot 4.3+ with iOS export templates installed (`Editor -> Manage Export Templates`).
   - Free Apple ID signed into **Xcode -> Settings -> Accounts** (Personal Team).

2. **Export Xcode Project from Godot**
   - Open `client-godot/project.godot` in Godot 4.3+.
   - Go to **Project -> Export -> Add -> iOS**.
   - Set **App Store Team ID** to your Personal Team ID (or leave blank and select it in Xcode) and set a unique **Bundle Identifier** (e.g. `com.yourname.chalkin`).
   - Under **Plugins**, enable `ChalkinIOS` (`ios_plugins/chalkin_ios/chalkin_ios.gdip`).
   - Click **Export Project** to generate an Xcode project directory.

3. **Build & Run on iPad**
   - Open the exported `.xcodeproj` in Xcode.
   - Select your target -> **Signing & Capabilities** -> check **Automatically manage signing** -> pick your **Personal Team**.
   - Connect your iPad via USB-C (with Developer Mode enabled in iPadOS Settings -> Privacy & Security) and press **Cmd+R** to build and run.
   - For local StoreKit 2 testing without App Store Connect, attach a `.storekit` configuration file in **Product -> Scheme -> Edit Scheme -> Run -> Options -> StoreKit Configuration**.
