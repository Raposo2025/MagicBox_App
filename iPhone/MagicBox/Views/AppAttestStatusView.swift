import SwiftUI

struct AppAttestStatusView: View {
    let status: AppAttestRegistrationStatus
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("App Attest")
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

            if status.isFailure || status == .unsupported {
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
        AppAttestStatusView(status: .challengeReceived, onRetry: {})
        AppAttestStatusView(status: .failed("HTTP 401 INVALID_ATTESTATION: attestation verify failed"), onRetry: {})
    }
    .padding()
}
