import DesignSystem
import GDSAnalytics
import Logging
import UIKit

// DS
// Add ui switch
// change default of row type to .regular - make sure all row update
struct SettingsTabViewModel: GDSScreenViewModel, BaseViewModel {
    let screenStyle: GDSScreenStyle = .centred
    let body: [any ContentViewModel]
    let movableFooter: [any ContentViewModel] = []
    let footer: [any ContentViewModel] = []
    let backgroundColor: UIColor? = .systemGroupedBackground
    // Extend the scroll view under the tab bar so content is visible behind it
    var safeAreaEdgesToIgnore: NSDirectionalRectEdge { .bottom }
    
    let rightBarButtonTitle: GDSLocalisedString? = nil
    let backButtonTitle: GDSLocalisedString? = nil
    let backButtonIsHidden: Bool = true

    let didAppear: DesignSystem.Action?
    let didDismiss: DesignSystem.Action? = nil
    
    let navigationTitle: GDSLocalisedString = "app_settingsTitle"
    let analyticsService: OneLoginAnalyticsService
    private let urlOpener: URLOpener
    private let userProvider: UserProvider
    let openDeveloperMenu: () -> Void
    let openSignOutPage: () -> Void
    
    init(analyticsService: OneLoginAnalyticsService,
         userProvider: UserProvider,
         urlOpener: URLOpener,
         openSignOutPage: @escaping () -> Void,
         openDeveloperMenu: @escaping () -> Void) {
        let analyticsService = analyticsService.addingAdditionalParameters([
            OLTaxonomyKey.level2: OLTaxonomyValue.settings,
            OLTaxonomyKey.level3: OLTaxonomyValue.undefined
        ])
        self.analyticsService = analyticsService
        self.userProvider = userProvider
        self.urlOpener = urlOpener
        self.openDeveloperMenu = openDeveloperMenu
        self.openSignOutPage = openSignOutPage
        
        var body: [any ContentViewModel] =
            Self.manageDetails(
                urlOpener: urlOpener,
                userEmail: userProvider.user.value?.email ?? "",
                analyticsService: analyticsService
            ) + Self.help(
                urlOpener: urlOpener,
                analyticsService: analyticsService
            ) + Self.analyticsToggle()
              + Self.notices(
                urlOpener: urlOpener,
                analyticsService: analyticsService
            ) + Self.signOutSection(
                analyticsService: analyticsService,
                action: openSignOutPage
            )
        #if DEBUG
        body += Self.developer(action: openDeveloperMenu)
        #endif
        self.body = body
        
        let titleKey = navigationTitle.stringKey
        self.didAppear = .action {
            let screen = ScreenView(id: SettingsAnalyticsScreenID.settingsScreen.rawValue,
                                    screen: SettingsAnalyticsScreen.settingsScreen,
                                    titleKey: titleKey)
            analyticsService.trackScreen(screen)
        }
    }
}

extension SettingsTabViewModel {
    static func manageDetails(
        urlOpener: URLOpener,
        userEmail: String,
        analyticsService: OneLoginAnalyticsService
    ) -> [any ContentViewModel] {
        return [
            GDSMultiRowViewModel(
                rows: [
                    // Profile information
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_settingsSignInDetailsTile", "app_nameString").value),
                        subtitleConfig: StyledText(text: userEmail),
                        image: UIImage(named: "userAccountIcon"),
                        type: .tall
                    ),
                    // Manage your sign in details
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_settingsSignInDetailsLink").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.manageAccountURL)
                            let event = LinkEvent(textKey: "app_settingsSignInDetailsTile",
                                                  variableKeys: "app_nameString",
                                                  linkDomain: AppEnvironment.manageAccountURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }
                    )
                ],
                backgroundColor: .secondarySystemGroupedBackground,
                cornerRadius: DesignSystem.CornerRadius.row
            ),
            // Footer
            GDSTextViewModel(
                title: GDSLocalisedString(stringKey: "app_settingsSignInDetailsFootnote", "app_nameString"),
                titleFont: DesignSystem.Font.Base.footnote,
                textColor: DesignSystem.Color.Text.secondary,
                verticalPadding: .top(DesignSystem.Spacing.xSmall),
                horizontalPadding: .horizontal(DesignSystem.Spacing.xLarge)
            )
        ]
    }
    
    // swiftlint:disable:next function_body_length
    static func help(
        urlOpener: URLOpener,
        analyticsService: OneLoginAnalyticsService
    ) -> [any ContentViewModel] {
        return [
            // MARK: Help and feedback
            GDSTextViewModel(
                title: GDSLocalisedString(stringKey: "app_settingsSubtitle1"),
                titleFont: DesignSystem.Font.Base.bodySemiBold,
                verticalPadding: .top(DesignSystem.Spacing.large),
                horizontalPadding: .horizontal(DesignSystem.Spacing.xLarge)
            ),
            GDSMultiRowViewModel(
                rows: [
                    // Proving your identity
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_proveYourIdentityLink").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.appHelpURL)
                            let event = LinkEvent(textKey: "app_addDocumentsLink",
                                                  linkDomain: AppEnvironment.appHelpURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }),
                    // Adding documents to your app
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_addDocumentsLink").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.addingDocumentsURL)
                            let event = LinkEvent(textKey: "app_addDocumentsLink",
                                                  linkDomain: AppEnvironment.addingDocumentsURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }
                    ),
                    // Contact GOV.UK One Login
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_contactLink", "app_nameString").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.contactURL)
                            let event = LinkEvent(textKey: "app_contactLink",
                                                  variableKeys: "app_nameString",
                                                  linkDomain: AppEnvironment.contactURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }
                    )
                ],
                backgroundColor: .secondarySystemGroupedBackground,
                cornerRadius: DesignSystem.CornerRadius.row,
                verticalPadding: .top(DesignSystem.Spacing.small)
            )
        ]
    }
    
    static func analyticsToggle() -> [any ContentViewModel] {
        return [
            // MARK: About the app
            GDSTextViewModel(
                title: GDSLocalisedString(stringKey: "app_settingsSubtitle2"),
                titleFont: DesignSystem.Font.Base.bodySemiBold,
                verticalPadding: .top(DesignSystem.Spacing.large),
                horizontalPadding: .horizontal(DesignSystem.Spacing.xLarge)
            ),
            // Share app analytics
            GDSMultiRowViewModel(
                rows: [
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_settingsAnalyticsToggle").value),
                        type: .regular,
                    )
                ],
                backgroundColor: .secondarySystemGroupedBackground,
                cornerRadius: DesignSystem.CornerRadius.row,
                verticalPadding: .top(DesignSystem.Spacing.small)
            ),
            // Footer
            GDSTextViewModel(
                title: GDSLocalisedString(stringKey: "app_settingsAnalyticsToggleFootnote", "app_nameString", "app_nameString"),
                titleFont: DesignSystem.Font.Base.footnote,
                textColor: DesignSystem.Color.Text.secondary,
                verticalPadding: .top(DesignSystem.Spacing.xSmall),
                horizontalPadding: .horizontal(DesignSystem.Spacing.xLarge)
            )
        ]
    }
    
    static func notices(urlOpener: URLOpener, analyticsService: OneLoginAnalyticsService) -> [any ContentViewModel] {
        return [
            GDSMultiRowViewModel(
                rows: [
                    // GOV.UK One Login privacy notice
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_privacyNoticeLink2", "app_nameString").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.privacyPolicyURL)
                            let event = LinkEvent(textKey: "app_privacyNoticeLink2",
                                                  variableKeys: "app_nameString",
                                                  linkDomain: AppEnvironment.privacyPolicyURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }
                    ),
                    // Accessibility statement
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_accessibilityStatement").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.accessibilityStatementURL)
                            let event = LinkEvent(textKey: "app_accessibilityStatement",
                                                  linkDomain: AppEnvironment.accessibilityStatementURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }
                    ),
                    // Terms and conditions
                    GDSRowViewModel(
                        titleConfig: StyledText(text: GDSLocalisedString(stringKey: "app_termsAndConditionsLink").value),
                        iconStyle: .arrowUpRight,
                        type: .regular,
                        action: .action {
                            urlOpener.open(url: AppEnvironment.termsAndConditionsURL)
                            let event = LinkEvent(textKey: "app_termsAndConditionsLink",
                                                  linkDomain: AppEnvironment.termsAndConditionsURL.absoluteString,
                                                  external: .false)
                            analyticsService.logEvent(event)
                        }
                    )
                ],
                backgroundColor: .secondarySystemGroupedBackground,
                cornerRadius: DesignSystem.CornerRadius.row,
                verticalPadding: .top(DesignSystem.Spacing.medium)
            )
        ]
    }
    
    static func signOutSection(analyticsService: OneLoginAnalyticsService, action: @escaping () -> Void) -> [any ContentViewModel] {
        return [
            GDSMultiRowViewModel(
                rows: [
                    // Sign out
                    GDSRowViewModel(
                        titleConfig: StyledText(
                            text: GDSLocalisedString(stringKey: "app_signOutButton").value,
                            colour: .accent,
                        ),
                        type: .regular,
                        action: .action {
                            action()
                            let event = ButtonEvent(textKey: "app_signOutButton")
                            analyticsService.logEvent(event)
                        }
                    )
                ],
                backgroundColor: .secondarySystemGroupedBackground,
                cornerRadius: DesignSystem.CornerRadius.row,
                verticalPadding: .top(DesignSystem.Spacing.large)
            )
        ]
    }
    
    static func developer(action: @escaping () -> Void) -> [any ContentViewModel] {
        return [
            GDSMultiRowViewModel(
                rows: [
                    // Developer menu
                    GDSRowViewModel(
                        titleConfig: StyledText(text: "Developer Menu"),
                        type: .regular,
                        action: .action {
                            action()
                        }
                    )
                ],
                backgroundColor: .secondarySystemGroupedBackground,
                cornerRadius: DesignSystem.CornerRadius.row,
                verticalPadding: .top(DesignSystem.Spacing.large)
            )
        ]
    }
}
