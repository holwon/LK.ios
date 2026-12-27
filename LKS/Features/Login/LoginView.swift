import SwiftUI

struct LoginView: View {
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var password = ""
    @FocusState private var focusedField: Field?

    private enum Field {
        case username
        case password
    }

    var body: some View {
        NavigationStack {
            Form {
                if let notice = sessionManager.notice {
                    Section {
                        Text(notice)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .accessibilityIdentifier("login.notice")
                    }
                }

                Section {
                    TextField("用户名或邮箱", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .username)
                        .disabled(sessionManager.isLoggingIn)
                        .accessibilityIdentifier("login.username")

                    SecureField("密码", text: $password)
                        .textContentType(.password)
                        .focused($focusedField, equals: .password)
                        .disabled(sessionManager.isLoggingIn)
                        .accessibilityIdentifier("login.password")
                }

                if let loginError = sessionManager.loginError {
                    Section {
                        Text(loginError)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .accessibilityIdentifier("login.error")
                    }
                }

                Section {
                    Button {
                        focusedField = nil
                        Task {
                            await sessionManager.login(username: username, password: password)
                            if sessionManager.isAuthenticated {
                                dismiss()
                            }
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if sessionManager.isLoggingIn {
                                ProgressView()
                            } else {
                                Text("登录")
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(!canSubmit || sessionManager.isLoggingIn)
                    .accessibilityIdentifier("login.submit")
                }

                Section {
                    Link("注册账号", destination: Self.siteURL)
                    Link("修改密码", destination: Self.siteURL)
                } footer: {
                    Text("注册与找回密码请在站点网页完成。")
                }
            }
            .navigationTitle("登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .accessibilityIdentifier("login.cancel")
                }
            }
            .onAppear {
                sessionManager.clearLoginError()
                focusedField = .username
            }
        }
    }

    private var canSubmit: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !password.isEmpty
    }

    private static let siteURL = URL(string: "https://www.lightnovel.fun")!
}
