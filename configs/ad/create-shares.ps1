#Requires -Modules ActiveDirectory, SmbShare
<#
.SYNOPSIS
    Creates the Dunder Mifflin department file shares on dc01, with NTFS permissions by department group
    and access-based enumeration, then seeds each share with fictional sample files.

.NOTES
    Run on dc01 as a Domain Admin. Requires the SG- groups from create-ous-users.ps1.
    Share permissions are broad (Authenticated Users: Change); NTFS permissions are the real control.
    Every file is invented sample data. Safe to re-run: existing folders, shares and files are left alone,
    NTFS permissions are reapplied.
    Accepted compromise: shares are hosted on the DC because the lab has no RAM for a separate file server.
#>

$ErrorActionPreference = 'Stop'
$nb   = (Get-ADDomain).NetBIOSName
$root = 'C:\Shares'

# Share name = groups allowed to modify (besides Domain Admins)
$shares = [ordered]@{
    'Company'    = @('Domain Users')
    'Sales'      = @('SG-Sales', 'SG-Management')
    'Accounting' = @('SG-Accounting', 'SG-Management')
    'HR'         = @('SG-HR')
    'Management' = @('SG-Management')
}

New-Item -ItemType Directory -Path $root -Force | Out-Null

foreach ($name in $shares.Keys) {
    $path = Join-Path $root $name
    New-Item -ItemType Directory -Path $path -Force | Out-Null

    # NTFS: remove inherited permissions, then grant only SYSTEM, Domain Admins and the listed groups
    $grants = @('SYSTEM:(OI)(CI)F', "${nb}\Domain Admins:(OI)(CI)F")
    foreach ($g in $shares[$name]) { $grants += "${nb}\${g}:(OI)(CI)M" }
    icacls $path /inheritance:r /grant:r $grants | Out-Null
    Write-Host "NTFS set:      $path ($($shares[$name] -join ', '))" -ForegroundColor Green

    # Share: broad share permissions, access-based enumeration on
    if (-not (Get-SmbShare -Name $name -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $name -Path $path -FullAccess "${nb}\Domain Admins" `
            -ChangeAccess 'NT AUTHORITY\Authenticated Users' -FolderEnumerationMode AccessBased `
            -Description "$name department share" | Out-Null
        Write-Host "Share created: \\$env:COMPUTERNAME\$name" -ForegroundColor Green
    } else {
        Write-Host "Share exists:  \\$env:COMPUTERNAME\$name" -ForegroundColor DarkGray
    }
}

# ---------- Fictional sample files ----------
function Add-SampleFile {
    param([string]$Share, [string]$File, [string]$Content)
    $p = Join-Path (Join-Path $root $Share) $File
    if (-not (Test-Path $p)) { Set-Content -Path $p -Value $Content; Write-Host "File added:    $p" -ForegroundColor Green }
}

Add-SampleFile 'Company' 'Staff-Handbook.txt' @'
Dunder Mifflin Paper Company - Scranton Branch
Staff Handbook (extract)

1. Office hours are 9am to 5pm. The office is closed on public holidays.
2. Report IT problems to Nick in IT. Never share your password with anyone, including IT.
3. Conference room bookings go through Reception.
'@

Add-SampleFile 'Company' 'Holiday-Calendar-2026.csv' @'
Date,Event
2026-12-24,Office party (Party Planning Committee)
2026-12-25,Office closed
2026-12-26,Office closed
'@

Add-SampleFile 'Sales' 'Client-List.csv' @'
Client,Contact,Account Manager,Annual Spend
Lackawanna Legal Partners,Front desk,jim.halpert,18400
Valley Dental Group,Office manager,dwight.schrute,9200
Northside Print Works,Purchasing,phyllis.vance,26750
Keystone Medical Supplies,Procurement,stanley.hudson,31100
'@

Add-SampleFile 'Sales' 'Q4-Targets.csv' @'
Rep,Target,Achieved
jim.halpert,120000,98400
dwight.schrute,150000,161300
phyllis.vance,100000,87600
stanley.hudson,100000,90250
andy.bernard,90000,41800
'@

Add-SampleFile 'Accounting' 'Invoices-2026-Q3.csv' @'
Invoice,Client,Amount,Status
INV-3001,Northside Print Works,6687.50,Paid
INV-3002,Keystone Medical Supplies,7775.00,Overdue
INV-3003,Lackawanna Legal Partners,4600.00,Paid
'@

Add-SampleFile 'Accounting' 'Budget-2027-Draft.csv' @'
Category,Budget,Notes
Paper stock,410000,
Staff costs,1250000,See HR salary bands
Party Planning Committee,2500,Under review
'@

Add-SampleFile 'HR' 'Salary-Bands.csv' @'
Role,Band,Min,Max
Regional Manager,M2,68000,82000
Sales Representative,S1,42000,58000
Accountant,F1,45000,60000
Receptionist,A1,32000,38000
'@

Add-SampleFile 'HR' 'Staff-Records.csv' @'
Employee,Department,Start Year,Notes
michael.scott,Management,1994,
dwight.schrute,Sales,2001,Volunteer sheriff's deputy
creed.bratton,Quality Assurance,1998,Records incomplete
'@

Add-SampleFile 'Management' 'Branch-Performance.txt' @'
Scranton Branch - Quarterly Summary
Revenue is up 4 percent on last quarter. Sales costs are steady.
Corporate review scheduled for next month.
'@

Add-SampleFile 'Management' 'Merger-Notes.txt' @'
CONFIDENTIAL
Possible merger of the Stamford branch into Scranton. Do not discuss with staff.
'@

Write-Host "`nDone. Check with: Get-SmbShare | Where-Object Path -like 'C:\Shares*'"
