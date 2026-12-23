import XCTest

final class StudioTests: XCTestCase {
    @MainActor private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-keepControls"]
        app.launch()
        XCTAssertTrue(app.buttons["studio.lab"].waitForExistence(timeout: 30))
        return app
    }

    @MainActor private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }

    @MainActor func testLaboratory() {
        let app = launch()
        let lab = app.buttons["studio.lab"]
        let firstSlider = app.sliders.firstMatch
        lab.tap()
        if !firstSlider.waitForExistence(timeout: 6) && lab.isHittable {
            lab.tap()
        }
        capture("Laboratory")
        XCTAssertTrue(firstSlider.waitForExistence(timeout: 15))
        XCTAssertEqual(app.sliders.count, 5)
        firstSlider.adjust(toNormalizedSliderPosition: 0.25)
        let done = app.buttons["panel.done"]
        if done.exists { done.tap() }
        else { app.navigationBars.buttons.element(boundBy: 1).tap() }
        XCTAssertTrue(firstSlider.waitForNonExistence(timeout: 12))
    }

    @MainActor func testReverie() {
        let app = launch()
        let button = app.buttons["studio.reverie"]
        button.tap()
        if !button.waitForNonExistence(timeout: 5) && button.isHittable { button.tap() }
        XCTAssertTrue(button.waitForNonExistence(timeout: 10))
        sleep(4)
        capture("Reverie")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
        XCTAssertTrue(app.buttons["studio.lab"].waitForExistence(timeout: 15))
    }

    @MainActor func testMaterials() {
        let app = launch()
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.2, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.35)))
        capture("Crystal")
        for i in 1...3 {
            app.buttons["studio.material"].tap()
            let item = app.buttons["panel.material.\(i)"]
            XCTAssertTrue(item.waitForExistence(timeout: 15))
            item.tap()
            XCTAssertTrue(item.waitForNonExistence(timeout: 15))
            sleep(1)
            capture("Study \(i)")
        }
    }
}
