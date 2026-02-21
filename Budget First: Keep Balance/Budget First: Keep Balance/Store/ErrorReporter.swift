//
//  ErrorReporter.swift
//  BudgetFirst
//
//  Central error reporting service. Logs errors, shows user-friendly toasts,
//  and provides a hook for production monitoring (e.g. Crashlytics).
//

import SwiftUI
import Combine
import os

// MARK: - Error Reporter (Singleton)

/// Central service for error handling across the app.
/// - Logs errors for debugging
/// - Publishes user-facing toast messages
/// - Ready for Crashlytics/Firebase integration
final class ErrorReporter: ObservableObject {
    
    static let shared = ErrorReporter()
    
    private let logger = Logger(subsystem: "com.budgetfirst", category: "ErrorReporter")
    
    /// User-facing toast message. Set to nil to dismiss.
    @Published var toastMessage: String? = nil
    
    /// Toast severity for styling
    @Published var toastSeverity: ToastSeverity = .error
    
    private init() {}
    
    // MARK: - Report Error
    
    /// Report an error: log it and optionally show a toast.
    /// - Parameters:
    ///   - error: The error to report
    ///   - context: Optional context (e.g. "sealExpense", "fetchEpoch")
    ///   - showToast: If true, displays a user-friendly message
    func report(
        _ error: Error,
        context: String = "",
        showToast: Bool = true
    ) {
        let message = error.localizedDescription
        let fullContext = context.isEmpty ? "" : "[\(context)] "
        
        #if DEBUG
        logger.error("\(fullContext)\(message)")
        print("⚠️ ErrorReporter \(fullContext): \(error)")
        #endif
        
        // TODO: Production — send to Crashlytics/Firebase
        // Crashlytics.crashlytics().record(error: error)
        
        if showToast {
            DispatchQueue.main.async { [weak self] in
                self?.toastMessage = NSLocalizedString("common.error", comment: "")
                self?.toastSeverity = .error
                self?.scheduleToastDismiss()
            }
        }
    }
    
    /// Report a Core Data save failure with a specific user message.
    func reportSaveFailure(context: String, customMessage: String? = nil) {
        #if DEBUG
        logger.error("Save failed in \(context)")
        #endif
        
        DispatchQueue.main.async { [weak self] in
            self?.toastMessage = customMessage ?? NSLocalizedString("common.error", comment: "")
            self?.toastSeverity = .error
            self?.scheduleToastDismiss()
        }
    }
    
    /// Show a success toast (e.g. "Saved successfully").
    func showSuccess(_ message: String) {
        DispatchQueue.main.async { [weak self] in
            self?.toastMessage = message
            self?.toastSeverity = .success
            self?.scheduleToastDismiss()
        }
    }
    
    /// Dismiss the current toast.
    func dismissToast() {
        DispatchQueue.main.async { [weak self] in
            self?.toastMessage = nil
        }
    }
    
    private func scheduleToastDismiss() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.toastMessage = nil
        }
    }
}

// MARK: - Toast Severity

enum ToastSeverity {
    case error
    case warning
    case success
}
