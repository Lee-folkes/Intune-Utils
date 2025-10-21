# Update-Autopilot-Device.ps1

A PowerShell script to update Windows Autopilot device records (display name, group tag, and assigned user) from a CSV file. The script connects to Microsoft Graph, finds Autopilot devices by serial number, and updates their properties. It logs operations, retries transient failures, and can install required modules if missing.

## Features
- Update Autopilot device DisplayName and GroupTag.
- Assign a user to the Autopilot device (by UserPrincipalName).
- Automatic installation check for required PowerShell modules.
- Retry logic for transient failures with exponential backoff.
- Timestamped log and error files in the script directory.

## Prerequisites
- PowerShell 7+ or Windows PowerShell with required modules support.
- An account with the necessary Microsoft Graph permissions (consent required).
- Execution policy that allows running the script: e.g. `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`

Required modules (script will try to install if missing):
- Microsoft.Graph
- WindowsAutoPilotIntune
- Microsoft.Graph.Users

Graph scopes used by the script:
- Group.ReadWrite.All
- Device.ReadWrite.All
- DeviceManagementManagedDevices.ReadWrite.All
- DeviceManagementServiceConfig.ReadWrite.All
- GroupMember.ReadWrite.All
- User.Read.All

Ensure the account used to sign in to Graph has the above permissions (admin consent may be required).

## CSV format
Prepare a CSV with the following columns (header names are case-insensitive):
- Serial — device serial number (required)
- DeviceName — desired DisplayName in Autopilot (optional)
- GroupTag — desired GroupTag in Autopilot (optional)
- UserEmail — user principal name / email to assign (optional)

Example `devices.csv`:
```
Serial,DeviceName,GroupTag,UserEmail
ABC123456,Student-PC-01,Year7,john.doe@school.edu
DEF789012,Teacher-Laptop-02,Staff,alice.smith@school.edu
```

## Usage
Open a PowerShell session in the script folder and run:
```
.\Update-Autopilot-Device.ps1 -CSV .\devices.csv
```

The script will:
1. Ensure required modules are installed (CurrentUser scope).
2. Prompt for interactive Microsoft Graph sign-in (Connect-MgGraph).
3. Import the CSV and process each row.
4. For each device serial, look up the Autopilot device and update properties.
5. Create logs: `.\log<timestamp>.txt` and `.\errors<timestamp>.txt`.

## Logging
- General log: `log<yyyyMMdd_HHmmss>.txt`
- Error log: `errors<yyyyMMdd_HHmmss>.txt`
Both are created in the folder where the script runs.

## Behavior & Notes
- The script uses exponential backoff (retry) for transient Graph/API failures.
- If `UserEmail` is provided, the script attempts to resolve the user display name via Graph and includes it in the update.
- Devices not found in Autopilot are skipped and recorded in the error log.
- A short delay between device updates helps avoid throttling.

## Troubleshooting
- "Install-Module" fails: run PowerShell as admin or install modules manually with `Install-Module -Name <Module> -Scope CurrentUser`.
- Graph connection failures: ensure you have network connectivity and proper permissions. Use an admin account if consent is required.
- Execution blocked: adjust execution policy for the current user.
- If updates fail due to throttling, try re-running later; check logs for detailed errors.

## Security & Privacy
- The script handles user and device identifiers and writes logs locally. Keep logs secure and remove any sensitive information when sharing.
- Admin consent may be required for broad Graph permissions; follow your organization's compliance procedures.

