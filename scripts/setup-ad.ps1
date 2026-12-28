# setup-ad.ps1 - LAB: example Active Directory baseline
# Run on the domain controller in an elevated PowerShell: .\setup-ad.ps1
# Repeat execution has not been tested.
# Passwords are asked interactively and never stored in this file.
#
# Untested example script. Review before use. See scripts/README.md.

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
Start-Transcript -Path 'C:\LAB-AD-setup.log' -Append | Out-Null

$domain   = Get-ADDomain
$domainDN = $domain.DistinguishedName   # e.g. DC=ad,DC=example,DC=com
$upn      = $domain.DNSRoot             # e.g. ad.example.com
$root     = "OU=LAB,$domainDN"

function Step($text) { Write-Host "`n=== $text ===" -ForegroundColor Cyan }

function New-OU($name, $path, $desc) {
    $dn = "OU=$name,$path"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'" -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $name -Path $path -Description $desc -ProtectedFromAccidentalDeletion $true
        Write-Host " + OU $dn" -ForegroundColor Green
    } else { Write-Host " = OU $dn" }
    $dn
}

function New-Group($name, $path, $desc) {
    if (-not (Get-ADGroup -Filter "Name -eq '$name'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $name -GroupScope Global -GroupCategory Security -Path $path -Description $desc
        Write-Host " + Group $name" -ForegroundColor Green
    } else { Write-Host " = Group $name" }
}

# ---------------------------------------------------------------- 1. OU structure
Step 'OU structure'

$null      = New-OU 'LAB'             $domainDN 'Example lab - all lab objects'
$ouAdmins  = New-OU 'Admins'          $root     'Privileged admin accounts (Domain Admins via SG-IT-Admins)'
$ouUsers   = New-OU 'Users'           $root     'Example user accounts'
$ouComp    = New-OU 'Computers'       $root     'Domain-joined workstations and laptops'
$ouServers = New-OU 'Servers'         $root     'Member servers (not domain controllers)'
$ouGroups  = New-OU 'Groups'          $root     'Security and distribution groups'
$ouSvc     = New-OU 'Service Accounts' $root    'Accounts used by services/applications'
$ouDisabled = New-OU 'Disabled'       $root     'Disabled users and computers awaiting deletion'

# ---------------------------------------------------------------- 2. Groups
Step 'Security groups'

New-Group 'SG-IT-Admins' $ouGroups 'IT administrators - member of Domain Admins'
New-Group 'SG-Readers'   $ouGroups 'Example read-only access group, for practising permission delegation'

if (-not (Get-ADGroupMember 'Domain Admins' | Where-Object Name -eq 'SG-IT-Admins')) {
    Add-ADGroupMember -Identity 'Domain Admins' -Members 'SG-IT-Admins'
}

# ---------------------------------------------------------------- 3. Existing admin account
Step 'Existing admin account'

$existing = Get-ADUser -Filter "SamAccountName -eq 'itadmin'" -ErrorAction SilentlyContinue
if ($existing) {
    if ($existing.DistinguishedName -notlike "*$ouAdmins") {
        Move-ADObject -Identity $existing -TargetPath $ouAdmins
        Write-Host ' Moved admin account -> LAB\Admins' -ForegroundColor Green
    }
    Add-ADGroupMember -Identity 'SG-IT-Admins' -Members 'itadmin' -ErrorAction SilentlyContinue
    Set-ADUser 'itadmin' -Description 'IT administrator (admin account)'
    Write-Host ' itadmin is in SG-IT-Admins (Domain Admins)'
} else {
    Write-Host ' (no existing account named itadmin)'
}

# ---------------------------------------------------------------- 4. Example test accounts
Step 'Example test accounts'

$testPwd = Read-Host 'Initial password for example test accounts (min. 12 chars; they must change it at first login)' -AsSecureString

$users = @(
    @{ Sam = 'test.user1'; Given = 'Test'; Surname = 'User1'; Groups = 'SG-Readers' },
    @{ Sam = 'test.user2'; Given = 'Test'; Surname = 'User2'; Groups = 'SG-Readers' }
)

foreach ($u in $users) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.Sam)'" -ErrorAction SilentlyContinue)) {
        New-ADUser -SamAccountName $u.Sam -UserPrincipalName "$($u.Sam)@$upn" `
            -Name "$($u.Given) $($u.Surname)" -GivenName $u.Given -Surname $u.Surname `
            -DisplayName "$($u.Given) $($u.Surname)" -Title 'Test account' `
            -Path $ouUsers -AccountPassword $testPwd -ChangePasswordAtLogon $true -Enabled $true
        Write-Host " + User $($u.Sam)" -ForegroundColor Green
    } else {
        Write-Host " = User $($u.Sam)"
    }
    Add-ADGroupMember -Identity $u.Groups -Members $u.Sam -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- 5. Default locations for new objects
Step 'Default containers'

redircmp $ouComp  | Out-Null; Write-Host " New computers -> $ouComp"
redirusr $ouUsers | Out-Null; Write-Host " New users     -> $ouUsers"

# ---------------------------------------------------------------- 6. Password & lockout policy
Step 'Domain password and lockout policy'

Set-ADDefaultDomainPasswordPolicy -Identity $upn `
    -MinPasswordLength 12 -ComplexityEnabled $true -PasswordHistoryCount 24 `
    -MaxPasswordAge (New-TimeSpan -Days 180) -MinPasswordAge (New-TimeSpan -Days 1) `
    -LockoutThreshold 5 -LockoutDuration (New-TimeSpan -Minutes 15) -LockoutObservationWindow (New-TimeSpan -Minutes 15)

Get-ADDefaultDomainPasswordPolicy |
    Select-Object MinPasswordLength, ComplexityEnabled, PasswordHistoryCount, MaxPasswordAge, LockoutThreshold, LockoutDuration |
    Format-List

# ---------------------------------------------------------------- 7. AD Recycle Bin
Step 'AD Recycle Bin'

$rb = Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'"
if (-not $rb.EnabledScopes) {
    Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target $upn -Confirm:$false
    Write-Host ' Enabled (deleted objects can be restored)' -ForegroundColor Green
} else {
    Write-Host ' Already enabled'
}

# ---------------------------------------------------------------- 8. DNS
Step 'DNS'

$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -like '192.168.*' } | Select-Object -First 1).IPAddress
$o  = $ip.Split('.')
$rzone = "$($o[2]).$($o[1]).$($o[0]).in-addr.arpa"

if (-not (Get-DnsServerZone -Name $rzone -ErrorAction SilentlyContinue)) {
    Add-DnsServerPrimaryZone -NetworkId "$($o[0]).$($o[1]).$($o[2]).0/24" -ReplicationScope Forest
    Write-Host " + Reverse zone $rzone" -ForegroundColor Green
} else {
    Write-Host " = Reverse zone $rzone"
}

Set-DnsServerForwarder -IPAddress 1.1.1.1, 8.8.8.8
Write-Host ' Forwarders: 1.1.1.1, 8.8.8.8'

Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00 -ApplyOnAllZones
Write-Host ' Scavenging enabled (7 days)'

ipconfig /registerdns | Out-Null

# ---------------------------------------------------------------- 9. Time (PDC emulator = time source of the domain)
Step 'Time synchronisation'

w32tm /config /manualpeerlist:"0.pool.ntp.org,0x8 1.pool.ntp.org,0x8 time.windows.com,0x8" /syncfromflags:manual /reliable:yes /update | Out-Null
Restart-Service w32time
w32tm /resync /force | Out-Null
w32tm /query /source

# ---------------------------------------------------------------- 10. Summary
Step 'Summary'

Get-ADOrganizationalUnit -SearchBase $root -Filter * |
    Sort-Object DistinguishedName |
    Select-Object Name, DistinguishedName |
    Format-Table -AutoSize

Get-ADUser -SearchBase $root -Filter * -Properties MemberOf |
    Select-Object SamAccountName, Name, Enabled,
        @{ n = 'Groups'; e = { ($_.MemberOf | ForEach-Object { ($_ -split ',')[0] -replace 'CN=' }) -join ', ' } } |
    Format-Table -AutoSize

Write-Host "`nDone. Log: C:\LAB-AD-setup.log" -ForegroundColor Green
Stop-Transcript | Out-Null
