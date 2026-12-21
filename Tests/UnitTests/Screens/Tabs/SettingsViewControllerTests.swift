@testable import DesignSystem
import GDSAnalytics
@testable import OneLogin
import Testing
import UIKit

/// Content, row actions and analytics events are covered in `SettingsTabViewModelTests`.
/// These tests only cover what `SettingsViewController` adds on top of `GDSScreen`.
@MainActor
struct SettingsViewControllerTests {
    private var mockAnalyticsService: MockAnalyticsService!
    private var mockSessionManager: MockSessionManager!
    private var mockUrlOpener: MockURLOpener!
    private var viewModel: SettingsTabViewModel!
    private var sut: SettingsViewController!
    
    init() {
        mockAnalyticsService = MockAnalyticsService()
        mockSessionManager = MockSessionManager()
        mockUrlOpener = MockURLOpener()
        viewModel = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                         userProvider: mockSessionManager,
                                         urlOpener: mockUrlOpener,
                                         openSignOutPage: {},
                                         openDeveloperMenu: {})
        sut = SettingsViewController(viewModel: viewModel)
    }
}

extension SettingsViewControllerTests {
    @Test
    func test_title() {
        sut.loadViewIfNeeded()
        #expect(sut.title == GDSLocalisedString(stringKey: "app_settingsTitle").value)
    }
    
    @Test
    func test_backgroundColour() {
        sut.loadViewIfNeeded()
        #expect(sut.view.backgroundColor == .systemGroupedBackground)
    }
    
    @Test
    func test_rendersViewModelBody() {
        sut.loadViewIfNeeded()
        #expect(sut.scrollViewInnerStackView.arrangedSubviews.count == viewModel.body.count)
    }
    
    @Test
    func test_prefersLargeTitles() {
        let navigationController = UINavigationController(rootViewController: sut)
        navigationController.navigationBar.prefersLargeTitles = false
        sut.loadViewIfNeeded()
        sut.viewIsAppearing(false)
        #expect(navigationController.navigationBar.prefersLargeTitles)
    }
    
    @Test
    func test_viewDidAppear_tracksScreen() {
        // Screen view details are asserted in SettingsTabViewModelTests.test_didAppear
        #expect(mockAnalyticsService.screenViews.isEmpty)
        sut.loadViewIfNeeded()
        sut.viewDidAppear(false)
        #expect(mockAnalyticsService.screenViews.count == 1)
    }
}
