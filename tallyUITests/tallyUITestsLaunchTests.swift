//
//  tallyUITestsLaunchTests.swift
//  tallyUITests
//
//  Created by Ngonidzashe  Mangudya on 2026/04/21.
//

import XCTest

final class tallyUITestsLaunchTests: XCTestCase {

    override class var runsForEachTargetApplicationUIConfiguration: Bool {
        false
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertNotEqual(app.state, .notRunning)
    }
}
