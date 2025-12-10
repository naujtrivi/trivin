
# Blueprint: TrivinLin

## Overview

TrivinLin is a cross-platform Flutter application designed to facilitate seamless file and clipboard sharing between a mobile device (phone) and a desktop (laptop). The connection is established by scanning a QR code, and the data transfer is unidirectional, from the phone to the laptop.

## Features

*   **QR Code Pairing:** The desktop application displays a QR code containing its local network address. The mobile app scans this QR code to establish a connection.
*   **File Sharing:** Users can select files on their mobile device and send them to the connected laptop.
*   **Clipboard Sharing:** Users can send the content of their mobile clipboard to the laptop.
*   **Platform-Specific UI:** The application presents a different user interface depending on whether it is running on a desktop or a mobile platform.
*   **State Management:** The application state (e.g., connection status) is managed using the `provider` package.

## Project Outline & Design

### Style and Design

*   **Theme:** The app will use the Material 3 design system (`useMaterial3: true`).
*   **Color Scheme:** A color scheme will be generated from a seed color (`Colors.deepPurple`).
*   **Typography:** The `google_fonts` package will be used for custom fonts to enhance the visual appeal.
*   **Layout:**
    *   **Desktop:** The desktop UI will feature a prominent QR code for pairing and a display area for received files and clipboard content.
    *   **Mobile:** The mobile UI will be simple, with clear buttons for scanning the QR code, sending files, and sending clipboard content.

### Implemented Features

*   **Initial Setup:**
    *   Project created with Flutter.
    *   Dependencies for QR code generation/scanning, network communication, file picking, and state management will be added.
*   **Desktop (Receiver) Functionality:**
    *   A local HTTP server will be implemented using the `shelf` package.
    *   The server will have endpoints to handle file uploads and clipboard data.
    *   The local IP address will be obtained using `network_info_plus`.
    *   A QR code representing the server address will be generated and displayed using `qr_flutter`.
*   **Mobile (Sender) Functionality:**
    *   A QR code scanner will be implemented using `mobile_scanner`.
    *   The `file_picker` package will be used to select files for transfer.
    *   The `http` package will be used to send file and clipboard data to the desktop server.
    *   Clipboard access will be managed using `package:flutter/services.dart`.

## Current Plan

1.  **Project Setup:**
    *   Create the `blueprint.md` file.
    *   Add all the necessary dependencies to the `pubspec.yaml` file (`qr_flutter`, `mobile_scanner`, `shelf`, `shelf_router`, `provider`, `file_picker`, `permission_handler`, `network_info_plus`, `http`, `google_fonts`).
2.  **Create the main application structure:**
    *   Modify `lib/main.dart` to set up the main app structure, `ChangeNotifierProvider` for state management, and the theme.
3.  **Build the UI and logic for both mobile and desktop:**
    *   Create a `home_screen.dart` to differentiate between mobile and desktop platforms.
    *   Implement `desktop_screen.dart` for the laptop UI, including the QR code display and server logic.
    *   Implement `mobile_screen.dart` for the phone UI, including the QR scanner and buttons for sending data.
4.  **Finalize and Test:**
    *   Ensure all features are working correctly.
    *   Verify that the app can be built into an APK.
