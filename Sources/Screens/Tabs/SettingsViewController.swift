import DesignSystem
import UIKit

final class SettingsViewController: GDSScreen {
    private let settingsViewModel: SettingsTabViewModel
    
    init(viewModel: SettingsTabViewModel) {
        self.settingsViewModel = viewModel
        super.init(viewModel: viewModel)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        title = settingsViewModel.navigationTitle.value
    }
    
    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationController?.navigationBar.sizeToFit()
    }
}
