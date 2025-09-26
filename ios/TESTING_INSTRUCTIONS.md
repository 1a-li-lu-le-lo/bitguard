# BitGuard iOS Simulator Testing Instructions

## Overview

This guide provides step-by-step instructions for testing the BitGuard iOS Bitcoin wallet application using Xcode and the iOS Simulator. The app is currently set up for demo purposes with mock services.

## Prerequisites

1. **macOS** with Xcode 15.0 or later
2. **iOS Simulator** supporting iOS 17.0+
3. **Xcode Command Line Tools** installed

## 🚀 Quick Start Testing

### 1. Open the Project

```bash
# Navigate to the project directory
cd /Users/holocep/bitguard/ios

# Open in Xcode
open BitGuard.xcodeproj
```

### 2. Configure Build Settings

1. In Xcode, select the **BitGuard** project in the navigator
2. Under **TARGETS**, select **BitGuard**
3. Go to **General** tab:
   - **Deployment Target**: iOS 17.0
   - **Supported Destinations**: iPhone
   - **Bundle Identifier**: `com.bitguard.wallet`

### 3. Select Target Device

1. In Xcode toolbar, click the device selector (next to the scheme)
2. Choose an iPhone simulator (e.g., **iPhone 15 Pro**)
3. If no simulators are available, go to **Window → Devices and Simulators** to add one

### 4. Build and Run

1. Click the **Play** button (▶️) in Xcode toolbar, or press `Cmd+R`
2. Xcode will compile the project and launch the iOS Simulator
3. The BitGuard app should automatically open

## 📱 Testing the App Features

### App Launch & Biometric Authentication

1. **Initial Launch**: App opens with a lock screen showing BitGuard branding
2. **Biometric Prompt**: Tap "Unlock BitGuard" button
3. **Mock Authentication**: After 1.5 seconds, the app unlocks (simulates Face ID)

**Expected Result**: App successfully unlocks and proceeds to the next screen

### Onboarding Flow Testing

If this is the first launch or onboarding hasn't been completed:

1. **Welcome Screen**: Should display BitGuard introduction
2. **Security Features**: Overview of multisig and hardware wallet support
3. **Apple Passkeys**: Information about Passkey integration
4. **Recovery Options**: Guardian services and backup methods
5. **Progress Indicators**: Check that progress dots update correctly
6. **Navigation**: Test "Next" and "Back" buttons
7. **Completion**: Final screen should mark onboarding as complete

**Expected Result**: Smooth progression through all onboarding steps

### Main Wallet Interface Testing

Once unlocked and onboarded:

#### Wallet Dashboard
1. **Balance Display**: Should show mock balance (0.12345678 BTC)
2. **Balance Breakdown**:
   - Total: 0.12345678 BTC
   - Available: 0.12000000 BTC
   - Pending: 0.00345678 BTC
3. **Wallet Info**: "My Secure Wallet" with 2-of-3 multisig configuration
4. **Status Indicators**: Should show "Active" status

#### Transaction History
1. **Empty State**: Should display "No transactions yet" message
2. **Add Transaction Button**: Should be visible and tappable

#### Navigation Tabs
Test all bottom tab navigation:
1. **Wallet Tab**: Default view with balance and transactions
2. **Send Tab**: Transaction creation interface
3. **Receive Tab**: Address generation for receiving Bitcoin
4. **Settings Tab**: Wallet configuration and preferences

### Send Transaction Flow Testing

1. **Navigate to Send Tab**
2. **Recipient Address**:
   - Enter a valid Bitcoin address or tap QR code scanner
   - Test address validation (should show green border for valid address)
3. **Amount Entry**:
   - Enter amount in BTC
   - Verify conversion to satoshis
   - Test maximum amount button
4. **Fee Selection**:
   - Test different priority levels (Low, Normal, High)
   - Verify fee estimates update
5. **Transaction Review**:
   - Check all details are correct
   - Verify total amount including fees
6. **Mock Signing**: Transaction should be created with pending status

**Expected Result**: Transaction created successfully with proper validation

### Receive Address Testing

1. **Navigate to Receive Tab**
2. **Address Generation**: Should display a mock Bitcoin address
3. **QR Code**: Should generate QR code for the address
4. **Copy Address**: Test copy functionality
5. **Address Details**: Should show derivation path and address type

### Settings & Configuration Testing

1. **Navigate to Settings Tab**
2. **Wallet Settings**:
   - Wallet name editing
   - Network selection (Mainnet/Testnet)
3. **Security Settings**:
   - Biometric preferences
   - Timeout settings
4. **Cosigner Management**:
   - View available cosigners
   - Check availability status
5. **Backup & Recovery**:
   - Export wallet descriptor
   - Recovery phrase display (if implemented)

## 🧪 Advanced Testing Scenarios

### Error Handling

1. **Network Errors**: Test offline scenarios
2. **Invalid Inputs**: Enter invalid addresses, amounts
3. **Authentication Failures**: Test biometric cancellation
4. **Insufficient Balance**: Try sending more than available

### User Interface Testing

1. **Dark Mode**: Toggle system dark mode and verify colors
2. **Dynamic Type**: Change text size in iOS Settings
3. **Accessibility**: Enable VoiceOver and test navigation
4. **Rotation**: Test landscape orientation (if supported)
5. **Multitasking**: Background and foreground the app

### Performance Testing

1. **Launch Time**: App should launch within 2-3 seconds
2. **Animation Smoothness**: All transitions should be smooth (60fps)
3. **Memory Usage**: Monitor in Xcode's Debug Navigator
4. **Battery Impact**: Check Energy Impact in Instruments

## 🐛 Common Issues & Troubleshooting

### Build Failures

**Problem**: "No such module" errors
**Solution**:
1. Clean build folder (`Cmd+Shift+K`)
2. Rebuild project (`Cmd+B`)

**Problem**: Simulator not launching
**Solution**:
1. Reset iOS Simulator: Device → Erase All Content and Settings
2. Restart Xcode and Simulator

### Runtime Issues

**Problem**: App crashes on launch
**Solution**:
1. Check Console output in Xcode
2. Look for missing files or configuration issues
3. Verify all entity definitions are properly linked

**Problem**: Mock data not loading
**Solution**:
1. Check that MockWalletService and MockNetworkService are properly initialized
2. Verify data initialization in BitGuardApp.swift

### UI Issues

**Problem**: Interface elements not displaying correctly
**Solution**:
1. Check that BitGuardDesignSystem.swift is included in build
2. Verify SF Symbols are available on target iOS version
3. Test on different simulator devices

## 📊 Testing Checklist

### Core Functionality
- [ ] App launches successfully
- [ ] Biometric authentication works
- [ ] Onboarding flow completes
- [ ] Wallet balance displays correctly
- [ ] Send transaction flow works
- [ ] Receive address generation works
- [ ] Navigation between tabs works

### User Interface
- [ ] Colors and typography follow Apple HIG
- [ ] Dark mode support works
- [ ] Dynamic Type support works
- [ ] Accessibility labels present
- [ ] Touch targets are 44pt minimum
- [ ] Animations are smooth

### Error Handling
- [ ] Invalid input validation
- [ ] Network error handling
- [ ] Graceful failure scenarios
- [ ] User feedback on errors

### Performance
- [ ] Launch time under 3 seconds
- [ ] Smooth scrolling and animations
- [ ] Memory usage reasonable
- [ ] No memory leaks

## 🔧 Development Testing Commands

```bash
# Clean and rebuild
xcodebuild clean -project BitGuard.xcodeproj
xcodebuild build -project BitGuard.xcodeproj -scheme BitGuard

# Run unit tests (if available)
xcodebuild test -project BitGuard.xcodeproj -scheme BitGuard -destination 'platform=iOS Simulator,name=iPhone 15 Pro'

# Check for warnings and errors
xcodebuild analyze -project BitGuard.xcodeproj -scheme BitGuard
```

## 📝 Reporting Issues

When reporting issues, please include:

1. **Device/Simulator**: Model and iOS version
2. **Xcode Version**: Xcode and Swift version
3. **Steps to Reproduce**: Detailed reproduction steps
4. **Expected vs Actual**: What should happen vs what actually happens
5. **Screenshots/Videos**: Visual evidence of the issue
6. **Console Logs**: Any error messages from Xcode console

## 🎯 Next Steps

After basic testing is complete:

1. **Add Unit Tests**: Create test cases for business logic
2. **Add UI Tests**: Automated UI testing with XCUITest
3. **Performance Testing**: Use Instruments for detailed profiling
4. **Real Hardware Testing**: Test on physical iOS devices
5. **Production Integration**: Replace mock services with real implementations

## 📞 Support

For technical issues or questions about testing:
- Check the project README.md for additional setup information
- Review the HIG_IMPROVEMENTS_SUMMARY.md for design system details
- Consult Apple's iOS App Development documentation

---

**Note**: This is a demo implementation with mock services. Do not use real Bitcoin addresses or attempt actual cryptocurrency transactions during testing.