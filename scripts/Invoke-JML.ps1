# 1. load the HR feed
$feed = import-csv c:\jml\data\hr-feed.csv


# 2. characters used to build temporary passwords
$chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%'

# 3. create anyone who does not exist yet
$DryRun = $true
$logfile = "c:\JML\logs\jml-$(Get-Date -Format 'yyyy-MM-dd').log"
function write-log($message) {
    $stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line ="$stamp $message"
    Write-Host $line
    add-content -Path $logfile -value $line
}
write-log "JML run started (dryrun=$dryrun)"
foreach ($row in $feed) {
    $existing = get-aduser -filter "employeeid -eq '$($row.employeeid)'" -Properties department,title
    if ($existing) { 
        if ($row.status -ne 'active') {
            write-log "$($row.firstname) $($row.lastname) is a leaver"
            Disable-ADAccount -Identity $existing -WhatIf:$dryrun
            $groups = Get-ADPrincipalGroupMembership $existing
            foreach ($g in $groups) {
                if ($g.Name -ne 'Domain Users') {
                    Remove-ADGroupMember -identity $g -Members $existing -Confirm:$false -Whatif:$dryrun
                }
            }
            $leaverou = "OU=Disabled Users,OU=EliTech Employees,DC=Elidsi,DC=Local"
            Move-ADObject -Identity $existing -TargetPath $leaverou -WhatIf:$DryRun
       } elseif ($existing.department -ne $row.department) {
            write-log "$($row.firstname) $($row.lastname) is a mover $($existing.department) -> $($row.department)" 
            Set-ADUser -Identity $existing -Department $row.Department -Title $row.JobTitle -WhatIf:$DryRun
            Remove-ADGroupMember -Identity "GG_$($existing.department)" -Members $existing -Confirm:$false -WhatIf:$DryRun
            Add-ADGroupMember -Identity "GG_$($row.department)" -Members $existing -WhatIf:$DryRun
            $newou = "OU=$($row.department),OU=EliTech Employees,DC=Elidsi,DC=local"
            Move-ADObject -Identity $existing -TargetPath $newou -WhatIf:$DryRun
       } else { 

            Write-log "$($row.firstname) $($row.lastname) already exists"
        }
    } else {
        $sam =($row.firstname.substring(0,1) + $row.lastname).tolower()
	$ou = "OU=$($row.department),OU=EliTech Employees,DC=Elidsi,DC=local"
    $pass = -join (1..16 | foreach-object { $chars[(get-random -Maximum $chars.length)] })
    $secure = ConvertTo-SecureString $pass -AsPlainText -Force
     New-ADUser -name "$($row.firstname) $($row.lastname)" -SamAccountName $sam -Path $ou -EmployeeID $row.EmployeeID -GivenName $row.firstname -Surname $row.LastName`
     -Title $row.JobTitle -department $row.Department -AccountPassword $secure -Enabled $true -ChangePasswordAtLogon $true -WhatIf:$DryRun
    if (-not $DryRun) {
       add-ADGroupMember -Identity "GG_$($row.department)" -Members $sam
    }
    if ($dryrun) { write-log "$($row.firstname) $($row.lastname) not found - would create $sam in $ou" } else { write-log "$($row.firstname) $($row.lastname) created $sam in $ou" }
}
}