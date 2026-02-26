import UIKit
import Social

class ShareViewController: RSIShareViewController {
    // Use this method to return false if you don't want to redirect to host app when user
    // shares a file to your app. This method returns true by default.
    override func shouldAutoRedirect() -> Bool {
        return false
    }
}
