# Walkthrough
 
Every stage of the script, in the order I built and tested it. The [README](README.md) covers why it works the way it does.
 
## Setup
 
The HR feed imported into PowerShell.
 
![HR feed loaded](screenshots/01-setup/01-csv-loaded.png)
 
Looping the feed one row at a time.
 
![Looping the feed](screenshots/01-setup/02-feed-loop.png)
 
First run of the script file.
 
![First script run](screenshots/01-setup/03-script-runs.png)
 
Querying AD for a user I knew existed, to confirm the lookup worked before relying on it.
 
![AD lookup](screenshots/01-setup/04-ad-lookup.png)
 
Deciding whether an account already exists, keyed on EmployeeID.
 
![Existence check](screenshots/01-setup/05-existence-check.png)
 
## Joiner
 
`-WhatIf` previewing an action without performing it.
 
![WhatIf demonstration](screenshots/02-joiner/06-whatif-demo.png)
 
Usernames built from the feed: first initial plus last name, lowercase.
 
![Username build](screenshots/02-joiner/07-username-build.png)
 
The target account resolved, then the OU path built from the Department column.
 
![Would create](screenshots/02-joiner/08-would-create.png)
 
![Would create with OU](screenshots/02-joiner/09-would-create-with-ou.png)
 
Full dry run of the account creation, and a lookup afterward confirming nothing was created.
 
![Create dry run](screenshots/02-joiner/10-create-whatif.png)
 
![Nothing created](screenshots/02-joiner/11-whatif-nothing-created.png)
 
One `$DryRun` switch driving every destructive command in the run.
 
![Dry run switch](screenshots/02-joiner/12-dryrun-switch.png)
 
The real run. Three accounts created.
 
![Real run](screenshots/02-joiner/13-real-run.png)
 
Checking the results: departments, titles, OUs and group memberships all correct.
 
![Verify accounts](screenshots/02-joiner/14-verify-accounts.png)
 
Ran it again. No duplicates.
 
![Idempotent re-run](screenshots/02-joiner/15-idempotent-rerun.png)
 
## Mover
 
Changed Alex Rivera's HR row from IT to Sales.
 
![HR feed updated](screenshots/03-mover/16-csv-alex-moved.png)
 
The script notices AD and the feed disagree.
 
![Mover detected](screenshots/03-mover/17-mover-detected.png)
 
All four changes previewed: attribute update, group removal, group addition, OU move.
 
![Mover dry run](screenshots/03-mover/18-mover-whatif.png)
 
The move for real.
 
![Mover real run](screenshots/03-mover/19-mover-real-run.png)
 
Checked afterward: new department, title and OU, added to `GG_Sales`, gone from `GG_IT`.
 
![Verify move](screenshots/03-mover/20-verify-move.png)
 
Second run reports no change.
 
![Mover idempotent](screenshots/03-mover/21-mover-idempotent.png)
 
## Leaver
 
Set Morgan Ellis's status to Terminated.
 
Here's the OU leavers get parked in.
 
![Disabled Users OU](screenshots/04-leaver/22-disabled-users-ou.png)
 
The feed updated.
 
![Leaver in the feed](screenshots/04-leaver/23-csv-leaver.png)
 
The script catches the status change. This check runs before the mover check.
 
![Leaver detected](screenshots/04-leaver/24-leaver-detected.png)
 
Disable, group removal and OU move, previewed.
 
![Leaver dry run](screenshots/04-leaver/25-leaver-whatif.png)
 
The offboarding for real.
 
![Leaver real run](screenshots/04-leaver/26-leaver-real-run.png)
 
Checked after: account disabled, only `Domain Users` left, sitting in `Disabled Users`.
 
![Verify leaver](screenshots/04-leaver/27-verify-leaver.png)
 
Ran it again to be sure. Safe.
 
![Leaver idempotent](screenshots/04-leaver/28-leaver-idempotent.png)
 
## Logging
 
The audit log. The marker lines make it easy to tell where one run ends and the next begins, and which ones were rehearsals.
 
![Log output](screenshots/05-logging/29-log-output.png)
 
