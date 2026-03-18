//
//  NgrokUITestsLaunchTests.swift
//  NgrokUITests
//
//  Created by DeepFreeze on 2026-03-10.
//

import XCTest

final class NgrokUITestsLaunchTests: XCTestCase {

    // Formats a compact timestamp for filenames (e.g., 2026-03-11_14-05-22)
    private static func timestampString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return formatter.string(from: Date())
    }
    
    // Attempts to derive a stable device name for screenshots in simulators and on devices
    private static func currentDeviceName() -> String {
        let env = ProcessInfo.processInfo.environment
        // Prefer Simulator-provided names
        if let simName = env["SIMULATOR_DEVICE_NAME"], !simName.isEmpty {
            return simName
        }
        if let simModel = env["SIMULATOR_MODEL_IDENTIFIER"], !simModel.isEmpty {
            return simModel
        }
        // Xcode sometimes exposes DEVICE_NAME in CI contexts
        if let deviceName = env["DEVICE_NAME"], !deviceName.isEmpty {
            return deviceName
        }
        return "UnknownDevice"
    }

    override class var runsForEachTargetApplicationUIConfiguration: Bool {
        true
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Launches the app with deterministic settings and captures a labeled screenshot.
    /// Update `possibleLaunchElement` identifier to wait for a specific element on your launch screen.
    func testLaunch() {
        let app = XCUIApplication()

        // Configure launch to be more deterministic in CI
        app.launchArguments += [
            "-UITests",
            "-UITestsLaunch",
            "-ApplePersistenceIgnoreState", "YES"
        ]
        app.launchEnvironment["UITESTS"] = "1"
        app.launchEnvironment["UITESTS_LAUNCH_SCENARIO"] = "default"

        XCTContext.runActivity(named: "Launch App") { _ in
            app.launch()
        }

        // Optionally wait for a known element on the launch screen
        XCTContext.runActivity(named: "Stabilize Launch Screen") { _ in
            let possibleLaunchElement = app.staticTexts["launchTitle"]
            _ = possibleLaunchElement.waitForExistence(timeout: 3)
        }

        XCTContext.runActivity(named: "Capture Launch Screenshot") { _ in
            let deviceName = Self.currentDeviceName().replacingOccurrences(of: " ", with: "_")
            let dateStamp = Self.timestampString()
            let screenshotName = "Launch_\(deviceName)_\(dateStamp)"

            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = screenshotName
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}

