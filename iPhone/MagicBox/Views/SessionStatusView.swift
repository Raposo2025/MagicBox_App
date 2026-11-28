import SwiftUI

struct SessionStatusView: View {
    let status: SessionAuthenticationStatus
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Session")
                .font(.subheadline.weight(.semibold))

            Text(status.title)
                .font(.footnote)
                .foregroundStyle(status.isFailure ? .red : .secondary)

            if let detail = status.detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if status.isFailure {
                Button("Retry", action: onRetry)
                    .font(.caption.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

#Preview {
    VStack {
        SessionStatusView(status: .authenticated(expiresIn: 3600), onRetry: {})
        SessionStatusView(status: .failed("HTTP 401 INVALID_ASSERTION: Assertion signature is invalid"), onRetry: {})
    }
    .padding()
}
