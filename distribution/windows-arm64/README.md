# Herdr Remote for Windows ARM64

This unofficial build uses a compatible Herdr core on one SSH host as its primary machine. The app labels that machine as local. Terminals you create there run on the SSH host. Other machines added inside Herdr are reached from that host. Your Windows PC runs the desktop app and an SSH forwarding helper only.

## Set up the connection

1. On a Linux or macOS host, install a compatible `hc` and make it available on the PATH of non-interactive SSH sessions. The oldest supported core version is in `distribution/core-version` in the source tree.
2. On Windows, configure Windows OpenSSH Client and an SSH key. Use an alias in `%USERPROFILE%\.ssh\config` for custom ports or identities. Verify the server's host key against a trusted fingerprint on first connection. Ensure both of these PowerShell commands print a single `hc` version line, replacing `my-server` with your alias or `user@host`.

   ```powershell
   ssh my-server hc --version
   ssh -T -oBatchMode=yes -oStrictHostKeyChecking=yes my-server hc --version
   ```

3. Run the unsigned `Herdr-Remote-Windows-ARM64-Setup.exe`. Enter that same destination. No key or password goes into the installer or the GitHub build.
4. Open **Herdr Remote** from Start. To change the destination, quit the app and run the installer again. Update the core on the SSH machine if needed. Leave the app's custom core path and WSL settings unset.

The shortcut starts a private `hc.exe` helper that checks connectivity, launches Herdr with separate settings in `%LOCALAPPDATA%\Herdr Remote`, and forwards core requests using Windows OpenSSH. Launching `herdr-app.exe` directly bypasses this configuration. No system PATH change is needed. The installer includes no local core. Install new builds manually. Uninstall via Windows Settings to remove the app and shortcut while keeping your settings.

## Build

Push the files to the `windows-arm64-remote` branch with GitHub Actions enabled. Download **Herdr-Remote-Windows-ARM64** from the Windows ARM64 remote installer workflow. The build cross-compiles the app and helper for ARM64 with MSVC. A second job installs the artifact on Windows on Arm, checks the architecture, shortcut, and CLI, then uninstalls it. This smoke test never connects to your SSH server.

On macOS or Linux, run `bash distribution/windows-arm64/test-remote.sh` to test the helper with local stand-ins for SSH and the app.
