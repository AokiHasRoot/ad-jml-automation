# Active Directory JML Automation
 
PowerShell automation for the **Joiner / Mover / Leaver** identity lifecycle in Active Directory, driven by an HR CSV feed.
 
An HR system exports a list of employees. This script reads that list and makes Active Directory match it: new hires get accounts, transfers get moved, and departures get disabled. Every run is idempotent, every change can be rehearsed with a dry run first, and every action is written to a timestamped audit log.
 
Built and tested in a self-hosted Windows Server 2022 domain. All names and data are fictional.
 
---
 
## What it does
 
| Stage | Trigger in the HR feed | Actions in Active Directory |
|---|---|---|
| **Joiner** | EmployeeID not found in AD | Create the account in the department OU, set title and department, generate a random temporary password, force a password change at logon, add to the department security group |
| **Mover** | AD department differs from HR department | Update department and title, remove from the old `GG_` group, add to the new one, move the account to the new OU |
| **Leaver** | `Status` is anything other than `Active` | Disable the account, remove every group membership, move the account to the `Disabled Users` OU |
 
A leaver is checked **before** a mover, so an employee who is terminated and reassigned in the same feed is not transferred on the way out.
 
### Decision flow
 
```mermaid
flowchart TD
    A[Read HR feed CSV] --> B[For each employee row]
    B --> C{EmployeeID found in AD?}
 
    C -->|No| D[JOINER]
    D --> D1[Create account in department OU]
    D1 --> D2[Set title and department<br/>Generate random temp password<br/>Force change at logon]
    D2 --> D3[Add to GG_ department group]
 
    C -->|Yes| E{Status is not Active?}
 
    E -->|Yes| F[LEAVER]
    F --> F1[Disable account]
    F1 --> F2[Remove every group membership]
    F2 --> F3[Move to Disabled Users OU]
 
    E -->|No| G{AD department differs<br/>from HR department?}
 
    G -->|Yes| H[MOVER]
    H --> H1[Update department and title]
    H1 --> H2[Remove from old GG_ group]
    H2 --> H3[Add to new GG_ group]
    H3 --> H4[Move to new OU]
 
    G -->|No| I[No change]
 
    D3 --> Z[Write to audit log]
    F3 --> Z
    H4 --> Z
    I --> Z
```
 
---
 
## Lab environment
 
| Component | Detail |
|---|---|
| Domain controller | Windows Server 2022, `WIN-EELKN0OBE6G` |
| Domain | `Elidsi.local` |
| OU structure | `EliTech Employees` → `IT`, `HR`, `Sales`, `Disabled Users` |
| Security groups | `GG_IT`, `GG_HR`, `GG_Sales` (global groups) |
| Group Policy | Drive mapping and Control Panel restriction linked to the Sales OU |
| Tooling | Windows PowerShell ISE, ActiveDirectory module |
 
---
 
## The HR feed
 
`data/hr-feed.csv` stands in for an export from an HRIS. It is the single source of truth; Active Directory follows it.
 
```
EmployeeID,FirstName,LastName,Department,JobTitle,Status
1001,Alex,Rivera,Sales,Sales Associate,Active
1002,Jamie,Cho,HR,HR Coordinator,Active
1003,Morgan,Ellis,Sales,Sales Associate,Terminated
```
 
---
 
## Design decisions
 
**Keyed on EmployeeID, not name.** People change surnames, and two employees can share a name. The EmployeeID is unique and permanent, so it is the only safe key for deciding whether an account already exists. This is what makes the script idempotent: running it ten times produces the same result as running it once.
 
**One dry-run switch for the whole script.** A single `$DryRun` variable at the top is passed to every destructive command as `-WhatIf:$DryRun`. Setting it to `$true` rehearses the entire run without touching the directory. The committed copy ships with `$DryRun = $true` so nobody runs it by accident.
 
**OU paths built from the data.** The OU name matches the CSV `Department` value, so the path is composed at runtime rather than hard-coded per department. Accounts therefore land in the correct OU and inherit that OU's Group Policy automatically.
 
**Usernames are derived, not supplied.** First initial plus last name, lowercase: Alex Rivera becomes `arivera`. One rule, applied consistently.
 
**Temporary passwords are never seen.** Each new account gets a random 16-character password drawn from a set with look-alike characters removed, converted straight to a `SecureString`. It is never printed to the console and never written to the log. `-ChangePasswordAtLogon` is forced, so the password only has to survive first use.
 
**Disable, never delete.** A leaver's account is disabled and parked, not removed. Deleting destroys the audit trail and the account's SID, which breaks file ownership history and makes re-hires painful.
 
**Group membership is enumerated, not assumed.** The leaver branch asks AD which groups the person actually belongs to with `Get-ADPrincipalGroupMembership`, then loops through them. `Domain Users` is skipped, because it is the primary group and AD refuses to remove it.
 
**Everything is logged.** A small `Write-Log` function timestamps each message, prints it, and appends it to a daily log file. Because the formatting lives in one function, changing it changes it everywhere. Each run opens with a marker line recording whether it was a dry run.
 
---
 
## Repository structure
 
```
ad-jml-automation/
├── scripts/
│   └── Invoke-JML.ps1          # the full Joiner/Mover/Leaver script
├── data/
│   └── hr-feed.csv             # sample HR export
├── logs/
│   └── jml-2026-12-17.log      # sample audit log
└── screenshots/
    ├── 01-setup/
    ├── 02-joiner/
    ├── 03-mover/
    ├── 04-leaver/
    ├── 05-logging/
    └── troubleshooting/
```
 
---
 
## Walkthrough
 
### Setup
 
The HR feed imported into PowerShell.
 
![HR feed loaded](screenshots/01-setup/01-csv-loaded.png)
 
Looping the feed one row at a time.
 
![Looping the feed](screenshots/01-setup/02-feed-loop.png)
 
First run of the script file.
 
![First script run](screenshots/01-setup/03-script-runs.png)
 
Querying Active Directory for a known user.
 
![AD lookup](screenshots/01-setup/04-ad-lookup.png)
 
Deciding whether an account already exists, keyed on EmployeeID.
 
![Existence check](screenshots/01-setup/05-existence-check.png)
 
---
 
### Joiner
 
`-WhatIf` previewing an action without performing it.
 
![WhatIf demonstration](screenshots/02-joiner/06-whatif-demo.png)
 
Usernames derived from the feed: first initial plus last name, lowercase.
 
![Username build](screenshots/02-joiner/07-username-build.png)
 
The target account resolved, then the OU path built from the Department column.
 
![Would create](screenshots/02-joiner/08-would-create.png)
 
![Would create with OU](screenshots/02-joiner/09-would-create-with-ou.png)
 
A full dry run of the account creation, and proof that nothing was created.
 
![Create dry run](screenshots/02-joiner/10-create-whatif.png)
 
![Nothing created](screenshots/02-joiner/11-whatif-nothing-created.png)
 
A single `$DryRun` switch controlling every destructive command in the run.
 
![Dry run switch](screenshots/02-joiner/12-dryrun-switch.png)
 
The real run: three accounts created.
 
![Real run](screenshots/02-joiner/13-real-run.png)
 
Verification: departments, titles, OUs and group memberships all correct.
 
![Verify accounts](screenshots/02-joiner/14-verify-accounts.png)
 
Running it again creates no duplicates.
 
![Idempotent re-run](screenshots/02-joiner/15-idempotent-rerun.png)
 
---
 
### Mover
 
Alex Rivera's HR row is changed from IT to Sales.
 
![HR feed updated](screenshots/03-mover/16-csv-alex-moved.png)
 
The script spots that AD and the HR feed disagree.
 
![Mover detected](screenshots/03-mover/17-mover-detected.png)
 
All four changes previewed: attribute update, group removal, group addition, OU move.
 
![Mover dry run](screenshots/03-mover/18-mover-whatif.png)
 
The move executed.
 
![Mover real run](screenshots/03-mover/19-mover-real-run.png)
 
Verification: new department, title and OU; added to `GG_Sales` and removed from `GG_IT`.
 
![Verify move](screenshots/03-mover/20-verify-move.png)
 
Running it again reports no change.
 
![Mover idempotent](screenshots/03-mover/21-mover-idempotent.png)
 
---
 
### Leaver
 
Morgan Ellis's status is changed to Terminated.
 
The OU that leavers are parked in.
 
![Disabled Users OU](screenshots/04-leaver/22-disabled-users-ou.png)
 
The HR feed updated.
 
![Leaver in the feed](screenshots/04-leaver/23-csv-leaver.png)
 
The script spots the status change. The leaver check runs before the mover check.
 
![Leaver detected](screenshots/04-leaver/24-leaver-detected.png)
 
Disable, group removal and OU move previewed.
 
![Leaver dry run](screenshots/04-leaver/25-leaver-whatif.png)
 
The offboarding executed.
 
![Leaver real run](screenshots/04-leaver/26-leaver-real-run.png)
 
Verification: account disabled, only `Domain Users` remaining, parked in `Disabled Users`.
 
![Verify leaver](screenshots/04-leaver/27-verify-leaver.png)
 
Running it again is safe.
 
![Leaver idempotent](screenshots/04-leaver/28-leaver-idempotent.png)
 
---
 
### Logging
 
The audit log, with run markers distinguishing dry runs from real runs.
 
![Log output](screenshots/05-logging/29-log-output.png)
 
---
 
## Problems hit, and how they were fixed
 
Every one of these happened while building the project.
 
| Problem | Cause | Fix |
|---|---|---|
| `New-ADUser` created accounts during a dry run | An apostrophe was typed instead of a backtick, so the line continuation broke and `-WhatIf` became its own statement | Keep commands on one line, or make sure the backtick is the last character. Verify with `Get-ADUser` after every dry run. |
| Script saved as `invoke-jml.psi` | Wrong extension in the Save As dialog | Choose "All files" and type the extension explicitly |
| `$feed` empty in a new window | Variables do not persist between PowerShell sessions | Re-run the import in the new window |
| `ParseException` with no output | Unclosed quote or brace | Fix the first red squiggle; later ones are usually knock-on effects |
| Accounts created in the wrong place | OU path typo (`Employee` instead of `Employees`) | Verify the path with `Get-ADOrganizationalUnit` before using it |
| "Parameter cannot be processed because of ambiguity" | `-Member` matches both `-Members` and `-MemberTimeToLive` | Always spell parameters out in full in scripts |
| Alex removed from a group unintentionally | `Remove-ADGroupMember` run without `-WhatIf` | Check the end of the line for `-WhatIf` before pressing Enter |
| `Cannot convert System.Object[] to System.String` | An unquoted OU path, whose commas made it a list | Quote the whole distinguished name |
| `The term 'RemoveADGroupMember' is not recognized` | Missing hyphen in the command name | PowerShell commands are always Verb-Noun; the error quotes the typo back at you |
| `Cannot convert System.String to SwitchParameter` | `-Confirm:false` written without the `$` | Booleans are `$true` and `$false` |
| Script hung waiting for input | `Remove-ADGroupMember` prompts for confirmation by default | Add `-Confirm:$false` |
| Log file "did not exist" | `'yyyy-mm-dd'` used lowercase `mm`, which means minutes, not month | `MM` is month, `mm` is minutes, `HH` is 24-hour time |
| Working edits lost | Changes made in ISE were never saved before the file reloaded | Save after every working step; watch for the `*` on the tab |
 
### The accidental creation, in detail
 
The worst of these is worth showing. A line continuation was typed as an apostrophe instead of a backtick, which ended the command early and left `-WhatIf` as a statement of its own. What was meant to be a rehearsal created three real accounts, without titles or departments, because the rest of the command never ran.
 
![Accounts created by mistake](screenshots/troubleshooting/accidental-create.png)
 
The cleanup was previewed with `-WhatIf` before anything was removed, confirming it would touch exactly the three test accounts and nothing else.
 
![Cleanup preview](screenshots/troubleshooting/cleanup-whatif.png)
 
The fix was to keep the command on a single line. The habit that came out of it was to verify with `Get-ADUser` after every dry run rather than trusting that `-WhatIf` was applied.
 
---
 
## Running it
 
1. Run on a domain controller, or on a machine with RSAT and the ActiveDirectory module.
2. Place the script in `C:\JML\` with the feed at `C:\JML\data\hr-feed.csv` and a `C:\JML\logs\` folder.
3. Leave `$DryRun = $true` and run it. Review the `What if:` output and the log.
4. Set `$DryRun = $false` and run it again to apply the changes.
 
Take a VM snapshot before the first real run.
 
---
 
## Future work
 
- **Microsoft 365 / Entra licensing.** Extend each stage to assign, change and reclaim licences through Microsoft Graph PowerShell, with a department-to-licence map in `config/`. Requires a tenant and Entra Connect.
- **Parameterise the paths.** Replace the hard-coded `C:\JML` paths with script parameters.
- **Scheduled execution.** Run on a schedule against a live HR export rather than by hand.
- **Splunk integration.** Forward the Security log and build a dashboard on the account lifecycle event IDs: 4720 (created), 4725 (disabled), 4728/4732 (group membership), 4724 (password reset).
 
---
 
## See also
 
- [active-directory-home-lab](https://github.com/AokiHasRoot/active-directory-home-lab) — the domain, OUs, users and Group Policy this project automates against
- [Brute-Force-Detection-Lab-Kali-Windows-10-and-Splunk](https://github.com/AokiHasRoot/Brute-Force-Detection-Lab-Kali-Windows-10-and-Splunk) — log collection, detection and dashboards
 
