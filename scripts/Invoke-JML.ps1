# 1. load the HR feed
$feed = import-csv c:\jml\data\hr-feed.csv


# 2. characters used to build temporary passwords
$chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%'

# 3. create anyone who does not exist yet
$DryRun = $false
foreach ($row in $feed) {
    $existing = get-aduser -filter "employeeid -eq '$($row.employeeid)'"
    if ($existing) { 
         write-host "$($row.firstname) $($row.lastname) already exists"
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
    if ($dryrun) { write-host "$($row.firstname) $($row.lastname) not found - would create $sam in $ou" } else { write-host "$($row.firstname) $($row.lastname) created $sam in $ou" }
    
}
}