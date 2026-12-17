import Foundation
import ServiceManagement

enum LoginState { case on, off, needsApproval }

protocol LoginService {
    var state: LoginState { get }
    func register() throws
    func unregister() throws
}

struct SystemLoginService: LoginService {
    var state: LoginState {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        default: .off
        }
    }
    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
}

/// Launch-at-login switch. Changes nothing until `toggle()` and never opens System Settings.
@MainActor
final class LoginItem: ObservableObject {
    @Published private(set) var label = ""
    private let service: LoginService

    init(service: LoginService = SystemLoginService()) {
        self.service = service
        reload()
    }

    func reload() {
        label = switch service.state {
        case .on: "켜짐"
        case .off: "꺼짐"
        case .needsApproval: "시스템 설정에서 허용 필요"
        }
    }

    func toggle() {
        do {
            switch service.state {
            case .on: try service.unregister()
            case .off: try service.register()
            case .needsApproval: break
            }
            reload()
        } catch {
            label = "변경 실패"
        }
    }
}
