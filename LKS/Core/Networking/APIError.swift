import Foundation

enum APIError: Error, Equatable, Sendable {
    case network(String)
    case timeout
    case unauthorized
    case business(code: Int, message: String)
    case decoding(String)
    case server(status: Int)
    case cancelled

    var userMessage: String {
        switch self {
        case .network:
            return "网络连接失败，请检查网络后重试"
        case .timeout:
            return "请求超时，请稍后重试"
        case .unauthorized:
            return "登录已失效，请重新登录"
        case .business(let code, let message):
            if !message.isEmpty {
                return message
            }
            return Self.businessMessage(for: code)
        case .decoding:
            return "数据解析失败，请稍后重试"
        case .server(let status):
            return "服务暂时不可用（HTTP \(status)）"
        case .cancelled:
            return "请求已取消"
        }
    }

    var isParagraphHashMismatch: Bool {
        guard case .business(_, let message) = self else {
            return false
        }
        let normalized = message
            .lowercased()
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "-", with: "_")
        return normalized.contains("paragraph_hash_mismatch")
    }

    private static func businessMessage(for code: Int) -> String {
        switch code {
        case 3: "参数错误，请检查输入内容"
        case 4: "不支持此操作"
        case 5: "操作受限，请稍后再试"
        case 6: "权限不足，无法执行此操作"
        case 9: "网络错误，请检查网络连接"
        case 20: "数据保存失败，请稍后重试"
        case 21: "数据读取失败，请稍后重试"
        case 30, 31: "缓存操作失败，请稍后重试"
        case 1000: "没有权限访问或者内容已删除"
        case 1001: "用户不存在"
        case 5001: "内容不存在或已删除"
        default: "操作失败（错误码 \(code)）"
        }
    }
}
