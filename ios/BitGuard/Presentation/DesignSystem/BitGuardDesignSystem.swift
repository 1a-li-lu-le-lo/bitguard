//
//  BitGuardDesignSystem.swift
//  BitGuard
//
//  Apple HIG-compliant design system for BitGuard wallet.
//

import SwiftUI

// MARK: - Typography System

public struct BitGuardTypography {

    // MARK: - Font Styles (SF Pro optimized)

    /// Large Title - 34pt, used for welcome screens and primary headers
    public static let largeTitle = Font.system(.largeTitle, design: .default, weight: .bold)

    /// Title 1 - 28pt, used for screen titles and important headings
    public static let title1 = Font.system(.title, design: .default, weight: .bold)

    /// Title 2 - 22pt, used for section headers and card titles
    public static let title2 = Font.system(.title2, design: .default, weight: .semibold)

    /// Title 3 - 20pt, used for subsection headers
    public static let title3 = Font.system(.title3, design: .default, weight: .semibold)

    /// Headline - 17pt semibold, used for emphasized body text
    public static let headline = Font.system(.headline, design: .default, weight: .semibold)

    /// Body - 17pt regular, primary body text
    public static let body = Font.system(.body, design: .default, weight: .regular)

    /// Callout - 16pt regular, secondary body text
    public static let callout = Font.system(.callout, design: .default, weight: .regular)

    /// Subheadline - 15pt regular, supporting text
    public static let subheadline = Font.system(.subheadline, design: .default, weight: .regular)

    /// Footnote - 13pt regular, metadata and captions
    public static let footnote = Font.system(.footnote, design: .default, weight: .regular)

    /// Caption 1 - 12pt regular, small labels
    public static let caption1 = Font.system(.caption, design: .default, weight: .regular)

    /// Caption 2 - 11pt regular, micro text
    public static let caption2 = Font.system(.caption2, design: .default, weight: .regular)

    // MARK: - Financial Display Fonts (Monospaced for Bitcoin amounts)

    /// Large financial display - 28pt monospaced for balance displays
    public static let financialLarge = Font.system(.title, design: .monospaced, weight: .semibold)

    /// Medium financial display - 20pt monospaced for transaction amounts
    public static let financialMedium = Font.system(.title3, design: .monospaced, weight: .medium)

    /// Small financial display - 15pt monospaced for small amounts
    public static let financialSmall = Font.system(.subheadline, design: .monospaced, weight: .regular)

    /// Tiny financial display - 13pt monospaced for fees and micro amounts
    public static let financialTiny = Font.system(.footnote, design: .monospaced, weight: .regular)
}

// MARK: - Color System

public struct BitGuardColors {

    // MARK: - Primary Brand Colors

    /// Primary blue - main brand color for CTAs and highlights
    public static let primaryBlue = Color("PrimaryBlue") ?? Color.blue

    /// Secondary blue - lighter variant for backgrounds and secondary actions
    public static let secondaryBlue = Color("SecondaryBlue") ?? Color.blue.opacity(0.7)

    /// Accent orange - used for security elements and warnings
    public static let accentOrange = Color("AccentOrange") ?? Color.orange

    /// Success green - for positive states and confirmations
    public static let successGreen = Color("SuccessGreen") ?? Color.green

    // MARK: - Semantic System Colors (iOS adaptive)

    /// Primary label - highest hierarchy text, adapts to light/dark mode
    public static let labelPrimary = Color.primary

    /// Secondary label - secondary hierarchy text
    public static let labelSecondary = Color.secondary

    /// Tertiary label - tertiary hierarchy text
    public static let labelTertiary = Color(UIColor.tertiaryLabel)

    /// Quaternary label - lowest hierarchy text
    public static let labelQuaternary = Color(UIColor.quaternaryLabel)

    // MARK: - Background Colors (iOS adaptive)

    /// Primary background - main interface background
    public static let backgroundPrimary = Color(UIColor.systemBackground)

    /// Secondary background - grouped table cells and input fields
    public static let backgroundSecondary = Color(UIColor.secondarySystemBackground)

    /// Tertiary background - header/footer areas in grouped content
    public static let backgroundTertiary = Color(UIColor.tertiarySystemBackground)

    /// Grouped background - table view grouped style background
    public static let backgroundGrouped = Color(UIColor.systemGroupedBackground)

    /// Secondary grouped background - cell backgrounds in grouped table views
    public static let backgroundSecondaryGrouped = Color(UIColor.secondarySystemGroupedBackground)

    /// Tertiary grouped background - header/footer in grouped table views
    public static let backgroundTertiaryGrouped = Color(UIColor.tertiarySystemGroupedBackground)

    // MARK: - Financial Status Colors

    /// Bitcoin orange - official Bitcoin brand color
    public static let bitcoinOrange = Color(red: 247/255, green: 147/255, blue: 26/255)

    /// Positive amount - green for incoming/positive values
    public static let amountPositive = Color.green

    /// Negative amount - red for outgoing/negative values
    public static let amountNegative = Color.red

    /// Neutral amount - gray for zero or unknown values
    public static let amountNeutral = Color.secondary

    // MARK: - Security Status Colors

    /// Secure status - green for verified and secure states
    public static let statusSecure = Color.green

    /// Warning status - orange for caution states
    public static let statusWarning = Color.orange

    /// Error status - red for error and insecure states
    public static let statusError = Color.red

    /// Pending status - blue for processing states
    public static let statusPending = Color.blue

    /// Inactive status - gray for inactive/disabled states
    public static let statusInactive = Color.secondary

    // MARK: - Separator and Fill Colors

    /// Separator - standard separator lines
    public static let separator = Color(UIColor.separator)

    /// Opaque separator - for separators on opaque backgrounds
    public static let separatorOpaque = Color(UIColor.opaqueSeparator)

    /// Fill primary - for filled areas and buttons
    public static let fillPrimary = Color(UIColor.systemFill)

    /// Fill secondary - for secondary filled areas
    public static let fillSecondary = Color(UIColor.secondarySystemFill)

    /// Fill tertiary - for tertiary filled areas
    public static let fillTertiary = Color(UIColor.tertiarySystemFill)

    /// Fill quaternary - for quaternary filled areas
    public static let fillQuaternary = Color(UIColor.quaternarySystemFill)
}

// MARK: - Spacing System

public struct BitGuardSpacing {

    // MARK: - Base Spacing (8pt grid system)

    /// Extra small spacing - 4pt
    public static let xs: CGFloat = 4

    /// Small spacing - 8pt
    public static let sm: CGFloat = 8

    /// Medium spacing - 12pt
    public static let md: CGFloat = 12

    /// Large spacing - 16pt
    public static let lg: CGFloat = 16

    /// Extra large spacing - 20pt
    public static let xl: CGFloat = 20

    /// Extra extra large spacing - 24pt
    public static let xxl: CGFloat = 24

    /// Large section spacing - 32pt
    public static let sectionLarge: CGFloat = 32

    /// Extra large section spacing - 40pt
    public static let sectionXL: CGFloat = 40

    // MARK: - Component Specific Spacing

    /// Standard button height
    public static let buttonHeight: CGFloat = 50

    /// Compact button height
    public static let buttonHeightCompact: CGFloat = 36

    /// Large button height
    public static let buttonHeightLarge: CGFloat = 56

    /// Standard cell height
    public static let cellHeight: CGFloat = 60

    /// Compact cell height
    public static let cellHeightCompact: CGFloat = 44

    /// Large cell height
    public static let cellHeightLarge: CGFloat = 80

    /// Standard corner radius
    public static let cornerRadius: CGFloat = 12

    /// Small corner radius
    public static let cornerRadiusSmall: CGFloat = 8

    /// Large corner radius
    public static let cornerRadiusLarge: CGFloat = 16

    /// Standard padding for screen edges
    public static let screenPadding: CGFloat = 20

    /// Standard padding for cards and containers
    public static let containerPadding: CGFloat = 16

    /// Minimum touch target size (44pt per HIG)
    public static let minTouchTarget: CGFloat = 44
}

// MARK: - Component Styles

public struct BitGuardComponentStyles {

    // MARK: - Button Styles

    public struct PrimaryButton: ButtonStyle {
        public func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(BitGuardTypography.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: BitGuardSpacing.buttonHeight)
                .background(
                    LinearGradient(
                        colors: [BitGuardColors.primaryBlue, BitGuardColors.secondaryBlue],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(BitGuardSpacing.cornerRadius)
                .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    public struct SecondaryButton: ButtonStyle {
        public func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(BitGuardTypography.headline)
                .foregroundColor(BitGuardColors.primaryBlue)
                .frame(maxWidth: .infinity)
                .frame(height: BitGuardSpacing.buttonHeight)
                .background(BitGuardColors.backgroundSecondary)
                .overlay(
                    RoundedRectangle(cornerRadius: BitGuardSpacing.cornerRadius)
                        .stroke(BitGuardColors.primaryBlue.opacity(0.5), lineWidth: 1)
                )
                .cornerRadius(BitGuardSpacing.cornerRadius)
                .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    public struct DestructiveButton: ButtonStyle {
        public func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(BitGuardTypography.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: BitGuardSpacing.buttonHeight)
                .background(BitGuardColors.statusError)
                .cornerRadius(BitGuardSpacing.cornerRadius)
                .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    public struct CompactButton: ButtonStyle {
        public func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .font(BitGuardTypography.footnote)
                .fontWeight(.medium)
                .foregroundColor(BitGuardColors.primaryBlue)
                .padding(.horizontal, BitGuardSpacing.md)
                .padding(.vertical, BitGuardSpacing.xs)
                .background(BitGuardColors.fillSecondary)
                .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
                .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
        }
    }

    // MARK: - Card Styles

    public struct StandardCard: ViewModifier {
        public func body(content: Content) -> some View {
            content
                .padding(BitGuardSpacing.containerPadding)
                .background(BitGuardColors.backgroundSecondary)
                .cornerRadius(BitGuardSpacing.cornerRadius)
                .shadow(color: Color.black.opacity(0.05), radius: 1, x: 0, y: 1)
        }
    }

    public struct ElevatedCard: ViewModifier {
        public func body(content: Content) -> some View {
            content
                .padding(BitGuardSpacing.lg)
                .background(BitGuardColors.backgroundPrimary)
                .cornerRadius(BitGuardSpacing.cornerRadiusLarge)
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
        }
    }

    // MARK: - Input Field Styles

    public struct StandardTextField: ViewModifier {
        public func body(content: Content) -> some View {
            content
                .font(BitGuardTypography.body)
                .padding(BitGuardSpacing.md)
                .background(BitGuardColors.backgroundTertiary)
                .cornerRadius(BitGuardSpacing.cornerRadiusSmall)
                .overlay(
                    RoundedRectangle(cornerRadius: BitGuardSpacing.cornerRadiusSmall)
                        .stroke(BitGuardColors.separator, lineWidth: 0.5)
                )
        }
    }
}

// MARK: - SF Symbol Extensions

public struct BitGuardSymbols {

    // MARK: - Financial Symbols
    public static let bitcoin = "bitcoinsign.circle"
    public static let bitcoinFill = "bitcoinsign.circle.fill"
    public static let send = "arrow.up.circle"
    public static let sendFill = "arrow.up.circle.fill"
    public static let receive = "arrow.down.circle"
    public static let receiveFill = "arrow.down.circle.fill"
    public static let exchange = "arrow.2.squarepath"
    public static let wallet = "wallet.pass"
    public static let walletFill = "wallet.pass.fill"

    // MARK: - Security Symbols
    public static let security = "lock.shield"
    public static let securityFill = "lock.shield.fill"
    public static let faceID = "faceid"
    public static let touchID = "touchid"
    public static let key = "key"
    public static let keyFill = "key.fill"
    public static let shield = "shield"
    public static let shieldFill = "shield.fill"
    public static let checkmarkShield = "checkmark.shield"
    public static let checkmarkShieldFill = "checkmark.shield.fill"

    // MARK: - Hardware Symbols
    public static let hardware = "externaldrive"
    public static let hardwareFill = "externaldrive.fill"
    public static let usb = "cable.connector"
    public static let bluetooth = "bluetooth"
    public static let qrCode = "qrcode"
    public static let qrCodeScanner = "qrcode.viewfinder"

    // MARK: - Status Symbols
    public static let success = "checkmark.circle.fill"
    public static let warning = "exclamationmark.triangle.fill"
    public static let error = "xmark.circle.fill"
    public static let pending = "clock.circle.fill"
    public static let sync = "arrow.clockwise"
    public static let offline = "wifi.slash"

    // MARK: - Navigation Symbols
    public static let back = "chevron.left"
    public static let forward = "chevron.right"
    public static let up = "chevron.up"
    public static let down = "chevron.down"
    public static let close = "xmark"
    public static let menu = "ellipsis.circle"
    public static let settings = "gear"
    public static let add = "plus"
    public static let remove = "minus"

    // MARK: - Content Symbols
    public static let copy = "doc.on.doc"
    public static let share = "square.and.arrow.up"
    public static let edit = "pencil"
    public static let delete = "trash"
    public static let info = "info.circle"
    public static let help = "questionmark.circle"
}

// MARK: - View Modifiers Extensions

extension View {

    /// Apply standard card styling
    public func standardCard() -> some View {
        self.modifier(BitGuardComponentStyles.StandardCard())
    }

    /// Apply elevated card styling
    public func elevatedCard() -> some View {
        self.modifier(BitGuardComponentStyles.ElevatedCard())
    }

    /// Apply standard text field styling
    public func standardTextField() -> some View {
        self.modifier(BitGuardComponentStyles.StandardTextField())
    }

    /// Apply screen edge padding
    public func screenPadding() -> some View {
        self.padding(.horizontal, BitGuardSpacing.screenPadding)
    }

    /// Apply container padding
    public func containerPadding() -> some View {
        self.padding(BitGuardSpacing.containerPadding)
    }
}

// MARK: - Accessibility Helpers

public struct BitGuardAccessibility {

    /// Standard minimum touch target size
    public static let minTouchTarget = CGSize(width: 44, height: 44)

    /// Creates accessible button with proper sizing
    public static func accessibleButton<Content: View>(
        _ content: Content,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            content
                .frame(minWidth: minTouchTarget.width, minHeight: minTouchTarget.height)
        }
    }

    /// Creates accessible tap gesture with proper sizing
    public static func accessibleTapGesture<Content: View>(
        _ content: Content,
        action: @escaping () -> Void
    ) -> some View {
        content
            .frame(minWidth: minTouchTarget.width, minHeight: minTouchTarget.height)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
    }
}

// MARK: - Layout Helpers

public struct BitGuardLayout {

    /// Standard list row with consistent spacing
    public static func listRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: BitGuardSpacing.md) {
            content()
        }
        .padding(.vertical, BitGuardSpacing.sm)
        .padding(.horizontal, BitGuardSpacing.lg)
        .frame(minHeight: BitGuardSpacing.cellHeight)
    }

    /// Standard section header with consistent styling
    public static func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(BitGuardTypography.headline)
            .foregroundColor(BitGuardColors.labelPrimary)
            .padding(.horizontal, BitGuardSpacing.lg)
            .padding(.top, BitGuardSpacing.xl)
            .padding(.bottom, BitGuardSpacing.sm)
    }

    /// Standard form section with proper spacing
    public static func formSection<Content: View>(
        title: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: BitGuardSpacing.sm) {
            if let title = title {
                Text(title)
                    .font(BitGuardTypography.headline)
                    .foregroundColor(BitGuardColors.labelPrimary)
            }

            content()
        }
    }
}