import PlacesPresentation
import SwiftUI

private struct PresentationAlertModifier: ViewModifier {
    let alert: PresentationAlert?
    let onDismiss: () -> Void

    private var isPresented: Binding<Bool> {
        Binding(
            get: { alert != nil },
            set: { presented in
                if !presented {
                    onDismiss()
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content.alert(
            alert?.title ?? "",
            isPresented: isPresented,
            presenting: alert
        ) { presentationAlert in
            Button(presentationAlert.dismissButtonTitle, role: .cancel) {
                onDismiss()
            }
        } message: { presentationAlert in
            Text(presentationAlert.message)
        }
    }
}

extension View {
    func presentationAlert(
        _ alert: PresentationAlert?,
        onDismiss: @escaping () -> Void
    ) -> some View {
        modifier(PresentationAlertModifier(alert: alert, onDismiss: onDismiss))
    }
}
