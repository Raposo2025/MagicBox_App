import SwiftUI
import UIKit

struct NavigationSwipeBackDisabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.setSwipeBackEnabled(false)
    }

    static func dismantleUIViewController(_ uiViewController: Controller, coordinator: ()) {
        uiViewController.setSwipeBackEnabled(true)
    }

    final class Controller: UIViewController {
        private var disabledSwipeBack = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            setSwipeBackEnabled(false)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if isMovingFromParent || isBeingDismissed || navigationController?.topViewController !== parent {
                setSwipeBackEnabled(true)
            }
        }

        func setSwipeBackEnabled(_ enabled: Bool) {
            guard let navigationController = findNavigationController() else { return }

            if enabled {
                guard disabledSwipeBack else { return }
                navigationController.interactivePopGestureRecognizer?.isEnabled = true
                disabledSwipeBack = false
            } else {
                guard !disabledSwipeBack else { return }
                navigationController.interactivePopGestureRecognizer?.isEnabled = false
                disabledSwipeBack = true
            }
        }

        private func findNavigationController() -> UINavigationController? {
            var current: UIViewController? = self
            while let controller = current {
                if let navigationController = controller as? UINavigationController {
                    return navigationController
                }
                if let navigationController = controller.navigationController {
                    return navigationController
                }
                current = controller.parent
            }
            return nil
        }
    }
}
