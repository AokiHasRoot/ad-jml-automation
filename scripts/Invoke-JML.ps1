# 1. load the HR feed
$feed = Import-Csv C:\JML\data\hr-feed.csv
 
# 2. characters used to build temporary passwords
$chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%'
 
# 3. process each person: leaver, mover, or new hire
$DryRun = $true
$logfile = "C:\JML\logs\jml-$(Get-Date -Format 'yyyy-MM-dd').log"
 
function Write-Log($message) {
    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "$stamp $message"
    Write-Host $line
    Add-Content -Path $logfile -Value $line
}
 
Write-Log "JML run started (DryRun=$DryRun)"
 
foreach ($row in $feed) {
    $existing = Get-ADUser -Filter "employeeid -eq '$($row.employeeid)'" -Properties department,title
 
    if ($existing) {
 
        # LEAVER - status is not Active
        if ($row.status -ne 'active') {
            Write-Log "$($row.firstname) $($row.lastname) is a leaver"
            Disable-ADAccount -Identity $existing -WhatIf:$DryRun
 
            $groups = Get-ADPrincipalGroupMembership $existing
            foreach ($g in $groups) {
                if ($g.Name -ne 'Domain Users') {
                    Remove-ADGroupMember -Identity $g -Members $existing -Confirm:$false -WhatIf:$DryRun
                }
            }
 
            $leaverou = "OU=Disabled Users,OU=EliTech Employees,DC=Elidsi,DC=local"
            Move-ADObject -Identity $existing -TargetPath $leaverou -WhatIf:$DryRun
 
        # MOVER - HR department differs from AD
        } elseif ($existing.department -ne $row.department) {
            Write-Log "$($row.firstname) $($row.lastname) is a mover $($existing.department) -> $($row.department)"
            Set-ADUser -Identity $existing -Department $row.Department -Title $row.JobTitle -WhatIf:$DryRun
            Remove-ADGroupMember -Identity "GG_$($existing.department)" -Members $existing -Confirm:$false -WhatIf:$DryRun
            Add-ADGroupMember -Identity "GG_$($row.department)" -Members $existing -WhatIf:$DryRun
 
            $newou = "OU=$($row.department),OU=EliTech Employees,DC=Elidsi,DC=local"
            Move-ADObject -Identity $existing -TargetPath $newou -WhatIf:$DryRun
 
        # NO CHANGE - AD already matches the HR feed
        } else {
            Write-Log "$($row.firstname) $($row.lastname) already exists"
        }
 
    # JOINER - no account exists yet
    } else {
        $sam = ($row.firstname.substring(0,1) + $row.lastname).tolower()
        $ou = "OU=$($row.department),OU=EliTech Employees,DC=Elidsi,DC=local"
        $pass = -join (1..16 | ForEach-Object { $chars[(Get-Random -Maximum $chars.length)] })
        $secure = ConvertTo-SecureString $pass -AsPlainText -Force
 
        New-ADUser -Name "$($row.firstname) $($row.lastname)" -SamAccountName $sam -Path $ou -EmployeeID $row.EmployeeID -GivenName $row.firstname -Surname $row.LastName -Title $row.JobTitle -Department $row.Department -AccountPassword $secure -Enabled $true -ChangePasswordAtLogon $true -WhatIf:$DryRun
 
        if (-not $DryRun) {
            Add-ADGroupMember -Identity "GG_$($row.department)" -Members $sam
        }
 
        if ($DryRun) {
            Write-Log "$($row.firstname) $($row.lastname) not found - would create $sam in $ou"
        } else {
            Write-Log "$($row.firstname) $($row.lastname) created $sam in $ou"
        }
    }
}
 
