param (
    [string]$CSV
)

# Create log files with timestamp
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile = ".\log$timestamp.txt"
$errorLogFile = ".\errors$timestamp.txt"

function Log-Message {
    param (
        [string]$Message
    )
    $timeStampedMessage = "$(Get-Date -Format "yyyy-MM-dd HH:mm:ss") - $Message"
    Write-Host $timeStampedMessage
    Add-Content -Path $logFile -Value $timeStampedMessage
}

function Log-Error {
    param (
        [string]$Message
    )
    $timeStampedMessage = "$(Get-Date -Format "yyyy-MM-dd HH:mm:ss") - ERROR: $Message"
    Write-Host $timeStampedMessage -ForegroundColor Red
    Add-Content -Path $logFile -Value $timeStampedMessage
    Add-Content -Path $errorLogFile -Value $timeStampedMessage
}

function Invoke-WithRetry {
    param (
        [scriptblock]$Script,
        [int]$MaxRetries = 3,
        [int]$DelaySeconds = 2
    )

    for ($i = 0; $i -lt $MaxRetries; $i++) {
        try {
            return & $Script
        } catch {
            Log-Error "Attempt $($i + 1) failed: $_"
            if ($i -eq ($MaxRetries - 1)) {
                throw $_
            }
            $wait = $DelaySeconds * [math]::Pow(2, $i)
            Log-Message "Retrying in $wait seconds..."
            Start-Sleep -Seconds $wait
        }
    }
}

# Check and install required modules
$modules = @("Microsoft.Graph", "WindowsAutoPilotIntune", "Microsoft.Graph.Users")
foreach ($module in $modules) {
    if (-not (Get-Module -Name $module -ListAvailable)) {
        try {
            Install-Module -Name $module -Force -Scope CurrentUser -ErrorAction Stop
            Log-Message "Installed module: $module"
        } catch {
            Log-Error "Failed to install module: $module. Error: $_"
        }
    } else {
        Log-Message "Module already installed: $module"
    }
}

# Connect to Microsoft Graph
try {
    Connect-MgGraph -Scopes "Group.ReadWrite.All, Device.ReadWrite.All, DeviceManagementManagedDevices.ReadWrite.All, DeviceManagementServiceConfig.ReadWrite.All, GroupMember.ReadWrite.All, User.Read.All"
    Log-Message "Connected to Microsoft Graph."
} catch {
    Log-Error "Failed to connect to Microsoft Graph. Error: $_"
    exit
}

# Import CSV
try {
    $DeviceList = Import-Csv -Path $CSV
    Log-Message "Imported CSV: $CSV"
} catch {
    Log-Error "Failed to import CSV: $CSV. Error: $_"
    exit
}

foreach ($Device in $DeviceList) {
    try {
        Log-Message "Processing device with Serial: $($Device.Serial)"

        $DisplayName = $null
        $UserEmail = $Device.UserEmail

        if (-not [string]::IsNullOrWhiteSpace($UserEmail)) {
            try {
                $User = Invoke-WithRetry { Get-MgUser -UserId $UserEmail }
                $DisplayName = $User.DisplayName
            } catch {
                Log-Error "Failed to retrieve user for email $UserEmail. Proceeding without user info."
            }
        } else {
            Log-Message "No UserEmail provided for device with serial $($Device.Serial). Proceeding without user info."
        }

        $APDevice = Invoke-WithRetry { Get-AutopilotDevice -serial $Device.Serial }

        if ($null -eq $APDevice) {
            Log-Error "Device with serial $($Device.Serial) not found in Autopilot after retries. Skipping."
            continue
        }

        $params = @{
            id               = $APDevice.id
            displayName      = $Device.DeviceName
            groupTag         = $Device.GroupTag
        }

        if ($UserEmail) {
            $params.userPrincipalName   = $UserEmail
            $params.addressableUserName = $DisplayName
        }

        Invoke-WithRetry {
            Set-AutopilotDevice @params
        }

        Log-Message "Updated device $($Device.Serial) with GroupTag: $($Device.GroupTag), DeviceName: $($Device.DeviceName), User: $UserEmail, DisplayName: $DisplayName"
    } catch {
        Log-Error "Error processing device $($Device.Serial) ($($Device.DeviceName)) for user $($Device.UserEmail): $_"
    }

    Start-Sleep -Seconds 3
}


Log-Message "All device updates completed."
