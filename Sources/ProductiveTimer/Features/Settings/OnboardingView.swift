import SwiftUI

struct OnboardingView: View {
    @Environment(AppState.self) private var state

    @State private var token: String = ""
    @State private var organizationId: String = ""
    @State private var email: String = ""
    @State private var submitting: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Connect to Productive")
                    .font(.headline)
                Text("Generate a token in Productive → Settings → API integrations.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            field(title: "API token", binding: $token, isSecure: true)
            field(title: "Organisation ID", binding: $organizationId)
            field(title: "Email", binding: $email)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button {
                    Task { await submit() }
                } label: {
                    if submitting {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Sign in")
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSubmit || submitting)
            }
        }
        .padding(16)
    }

    private var canSubmit: Bool {
        !token.trimmingCharacters(in: .whitespaces).isEmpty
            && !organizationId.trimmingCharacters(in: .whitespaces).isEmpty
            && email.contains("@")
    }

    private func submit() async {
        submitting = true
        defer { submitting = false }
        errorMessage = nil
        do {
            try await state.signIn(
                token: token.trimmingCharacters(in: .whitespaces),
                organizationId: organizationId.trimmingCharacters(in: .whitespaces),
                email: email.trimmingCharacters(in: .whitespaces)
            )
        } catch {
            errorMessage = (error as? ApiError)?.description ?? "\(error)"
        }
    }

    @ViewBuilder
    private func field(title: String, binding: Binding<String>, isSecure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            if isSecure {
                SecureField(title, text: binding)
                    .textFieldStyle(.roundedBorder)
            } else {
                TextField(title, text: binding)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
            }
        }
    }
}
