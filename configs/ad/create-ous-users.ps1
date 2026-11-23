#Requires -Modules ActiveDirectory
<#
.SYNOPSIS
    Creates the Dunder Mifflin OU structure, department groups, staff accounts and the IT admin account.

.NOTES
    Run as a Domain Admin, from dc01 or a domain-joined machine with the RSAT AD tools (ws01).
    No passwords are stored here: they are entered at run time.
    Safe to re-run: OUs, groups and users that already exist are skipped.
    Baseline build only. Deliberately weak accounts are added later as recorded policy exceptions.
#>

$ErrorActionPreference = 'Stop'

$domain    = Get-ADDomain
$domainDN  = $domain.DistinguishedName
$upnSuffix = $domain.DNSRoot
$company   = 'Dunder Mifflin Paper Company'
$office    = 'Scranton'

# ---------- Staff ----------
$staff = @(
    @{ First = 'Michael';  Last = 'Scott';      Dept = 'Management';         Title = 'Regional Manager' }
    @{ First = 'Jim';      Last = 'Halpert';    Dept = 'Sales';              Title = 'Sales Representative' }
    @{ First = 'Dwight';   Last = 'Schrute';    Dept = 'Sales';              Title = 'Assistant to the Regional Manager' }
    @{ First = 'Phyllis';  Last = 'Vance';      Dept = 'Sales';              Title = 'Sales Representative' }
    @{ First = 'Stanley';  Last = 'Hudson';     Dept = 'Sales';              Title = 'Sales Representative' }
    @{ First = 'Andy';     Last = 'Bernard';    Dept = 'Sales';              Title = 'Sales Representative' }
    @{ First = 'Angela';   Last = 'Martin';     Dept = 'Accounting';         Title = 'Head of Accounting' }
    @{ First = 'Oscar';    Last = 'Martinez';   Dept = 'Accounting';         Title = 'Accountant' }
    @{ First = 'Kevin';    Last = 'Malone';     Dept = 'Accounting';         Title = 'Accountant' }
    @{ First = 'Pam';      Last = 'Beesly';     Dept = 'Reception';          Title = 'Receptionist' }
    @{ First = 'Toby';     Last = 'Flenderson'; Dept = 'HR';                 Title = 'Human Resources Representative' }
    @{ First = 'Kelly';    Last = 'Kapoor';     Dept = 'Customer Service';   Title = 'Customer Service Representative' }
    @{ First = 'Meredith'; Last = 'Palmer';     Dept = 'Supplier Relations'; Title = 'Supplier Relations Representative' }
    @{ First = 'Creed';    Last = 'Bratton';    Dept = 'Quality Assurance';  Title = 'Quality Assurance Director' }
    @{ First = 'Darryl';   Last = 'Philbin';    Dept = 'Warehouse';          Title = 'Warehouse Foreman' }
)
$departments = $staff | ForEach-Object { $_.Dept } | Sort-Object -Unique

# ---------- Helpers ----------
function New-OUIfMissing {
    param([string]$Name, [string]$Path)
    $dn = "OU=$Name,$Path"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'")) {
        New-ADOrganizationalUnit -Name $Name -Path $Path -ProtectedFromAccidentalDeletion $true
        Write-Host "OU created:    $dn" -ForegroundColor Green
    } else {
        Write-Host "OU exists:     $dn" -ForegroundColor DarkGray
    }
    $dn
}

function Get-GroupName { param([string]$Dept) 'SG-' + ($Dept -replace ' ', '') }

# ---------- OUs ----------
$rootDN      = New-OUIfMissing 'DunderMifflin'    $domainDN
$usersDN     = New-OUIfMissing 'Users'            $rootDN
$computersDN = New-OUIfMissing 'Computers'        $rootDN
$groupsDN    = New-OUIfMissing 'Groups'           $rootDN
$adminsDN    = New-OUIfMissing 'Admins'           $rootDN
$null        = New-OUIfMissing 'Service Accounts' $rootDN
$wsDN        = New-OUIfMissing 'Workstations'     $computersDN
$null        = New-OUIfMissing 'Servers'          $computersDN
foreach ($d in $departments) { $null = New-OUIfMissing $d $usersDN }

# ---------- Department groups ----------
foreach ($d in $departments) {
    $g = Get-GroupName $d
    if (-not (Get-ADGroup -Filter "SamAccountName -eq '$g'")) {
        New-ADGroup -Name $g -SamAccountName $g -GroupScope Global -GroupCategory Security `
            -Path $groupsDN -Description "$d department staff"
        Write-Host "Group created: $g" -ForegroundColor Green
    }
}

# ---------- Passwords (entered at run time, never stored) ----------
$staffPw = Read-Host -AsSecureString 'Initial password for all staff accounts (must change at first logon)'
$adminPw = Read-Host -AsSecureString 'Password for adm.nick'

# ---------- Staff accounts ----------
foreach ($p in $staff) {
    $sam = ('{0}.{1}' -f $p.First, $p.Last).ToLower()
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
        Write-Host "User exists:   $sam" -ForegroundColor DarkGray
        continue
    }
    New-ADUser -Name "$($p.First) $($p.Last)" -GivenName $p.First -Surname $p.Last `
        -DisplayName "$($p.First) $($p.Last)" -SamAccountName $sam -UserPrincipalName "$sam@$upnSuffix" `
        -Department $p.Dept -Title $p.Title -Company $company -Office $office `
        -Path "OU=$($p.Dept),$usersDN" -AccountPassword $staffPw -Enabled $true -ChangePasswordAtLogon $true
    Add-ADGroupMember -Identity (Get-GroupName $p.Dept) -Members $sam
    Write-Host "User created:  $sam ($($p.Dept))" -ForegroundColor Green
}

# ---------- IT admin account ----------
if (-not (Get-ADUser -Filter "SamAccountName -eq 'adm.nick'")) {
    New-ADUser -Name 'adm.nick' -DisplayName 'Nick (IT admin)' -SamAccountName 'adm.nick' `
        -UserPrincipalName "adm.nick@$upnSuffix" -Description 'IT administrator account, admin tasks only' `
        -Department 'IT' -Company $company -Office $office `
        -Path $adminsDN -AccountPassword $adminPw -Enabled $true
    Add-ADGroupMember -Identity 'Domain Admins' -Members 'adm.nick'
    Write-Host 'Admin created: adm.nick (Domain Admins)' -ForegroundColor Green
}

# ---------- Move ws01 into Workstations ----------
$ws01 = Get-ADComputer -Filter "Name -eq 'WS01'"
if ($ws01 -and $ws01.DistinguishedName -notlike "*$wsDN") {
    $ws01 | Move-ADObject -TargetPath $wsDN
    Write-Host "Moved WS01 to $wsDN" -ForegroundColor Green
}

Write-Host "`nDone. New computers still join the default Computers container until redircmp is run on dc01:"
Write-Host "  redircmp `"$wsDN`"" -ForegroundColor Yellow
