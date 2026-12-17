# Active Directory JML Automation

PowerShell automation for the Joiner / Mover / Leaver identity lifecycle in Active Directory, driven by an HR CSV feed.

I built an AD home lab earlier this year to learn real help desk and identity and access management skills. I got tired of clicking through Active Directory Users and Computers every time something changed, so after digging deeper into how IAM and automation works, this is what I came up with.

A CSV file stands in for an HR system's employee export. The PowerShell script reads that list and makes Active Directory match it: new hires (Joiners) get accounts, Movers get moved, Leavers get disabled.

Everything runs on Windows Server 2022 in my own lab. All the names and data are made up.

## What it does

| Stage | Trigger in the HR feed | Actions in Active Directory |
|---|---|---|
| **Joiner** | EmployeeID not found in AD | Create the account in the department OU, set title and department, generate a random temporary password, force a password change at logon, add to the department security group |
| **Mover** | AD department differs from HR department | Update department and title, remove from the old `GG_` group, add to the new one, move the account to the new OU |
| **Leaver** | `Status` is anything other than `Active` | Disable the account, remove every group membership, move the account to the `Disabled Users` OU |

The leaver check runs before the mover check. If someone is terminated and reassigned in the same feed, you don't want to transfer them into a new department on their way out.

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

## What I tested

Results from my lab, running against a three-row HR feed.

| Scenario | Result |
|---|---|
| Provisioning | 3 accounts created in one run, each in the right departmental OU with the right security group, job title, department and EmployeeID. All enabled with a forced password change at first logon. |
| Transfer | 1 department change detected and applied in one run. Attributes updated, old group removed, new group added, account relocated. |
| Offboarding | 1 termination processed. Account disabled, every group membership removed except the primary group, account moved to the quarantine OU and kept. |
| Idempotence | Re-ran every stage. No further changes, no errors, no duplicate accounts at any point. |
| Dry run | Every destructive command previewed correctly under `-WhatIf`. I checked the directory afterward each time to confirm nothing had actually changed. |
| Auditability | Every run wrote one timestamped line per employee, plus a marker line saying whether the run was a rehearsal or live. |

Screenshots for all of it are in the [walkthrough](WALKTHROUGH.md).

## Lab environment

| Component | Detail |
|---|---|
| Domain controller | Windows Server 2022, `WIN-EELKN0OBE6G` |
| Domain | `Elidsi.local` |
| OU structure | `EliTech Employees` → `IT`, `HR`, `Sales`, `Disabled Users` |
| Security groups | `GG_IT`, `GG_HR`, `GG_Sales` (global groups) |
| Group Policy | Drive mapping and Control Panel restriction linked to the Sales OU |
| Tooling | Windows PowerShell ISE, ActiveDirectory module |

## The HR feed

`data/hr-feed.csv` stands in for an export from an HR system. It's the source of truth, and AD follows it.

```
EmployeeID,FirstName,LastName,Department,JobTitle,Status
1001,Alex,Rivera,Sales,Sales Associate,Active
1002,Jamie,Cho,HR,HR Coordinator,Active
1003,Morgan,Ellis,Sales,Sales Associate,Terminated
```

## Why it works the way it does

The script decides whether an account exists by looking up the **EmployeeID**, not the name. People change surnames and two employees can share a name, but the ID stays put. That's also what makes the script safe to re-run: ten runs produce the same result as one.

There's one `$DryRun` variable at the top, and it feeds every destructive command as `-WhatIf:$DryRun`. Set it to `$true` and the whole thing rehearses without touching anything. The copy in this repo ships with it on.

OU paths get built from the CSV `Department` column rather than hard-coded, since the OU names match the department names. That means accounts land in the right place and pick up that OU's Group Policy without me doing anything extra. Usernames are derived the same way: first initial plus last name, lowercase, so Alex Rivera becomes `arivera`.

New accounts get a random 16-character password with the look-alike characters stripped out of the character set. It goes straight into a `SecureString`, never gets printed, and never reaches the log. `-ChangePasswordAtLogon` is forced, so it only has to survive one login.

Leavers get **disabled, not deleted**. Deleting an account destroys the audit trail and the SID, which breaks file ownership history and makes re-hires a mess. The script also asks AD which groups the person is actually in, with `Get-ADPrincipalGroupMembership`, instead of assuming it knows. `Domain Users` gets skipped because it's the primary group and AD won't remove it.

Logging goes through a small `Write-Log` function that stamps the time, prints the line, and appends it to a daily file. Putting it in one function means the format lives in one place.

## Repository structure

```
ad-jml-automation/
├── README.md
├── WALKTHROUGH.md              # every stage, with screenshots
├── TROUBLESHOOTING.md          # what broke while I was building it
├── scripts/
│   └── Invoke-JML.ps1
├── data/
│   └── hr-feed.csv             # sample HR export
├── logs/
│   └── jml-2026-12-17.log      # sample audit log
└── screenshots/
```

## In action

One shot per stage. The [full walkthrough](WALKTHROUGH.md) has all 29.

Joiner: three accounts created, then checked for department, title, OU and group membership.

![Verify accounts](screenshots/02-joiner/14-verify-accounts.png)

Mover: I changed Alex Rivera's HR row from IT to Sales. One run updates the attributes, swaps the group and relocates the account.

![Verify move](screenshots/03-mover/20-verify-move.png)

Leaver: Morgan Ellis terminated. Account disabled, stripped down to the primary group, parked in `Disabled Users`.

![Verify leaver](screenshots/04-leaver/27-verify-leaver.png)

The audit log, with run markers separating rehearsals from live runs.

![Log output](screenshots/05-logging/29-log-output.png)

## The one that actually bit me

I typed an apostrophe instead of a backtick on a line continuation. That ended the command early and left `-WhatIf` sitting on its own line as a separate statement. So what I thought was a rehearsal created three real accounts, with no titles or departments, because the rest of the command never ran.

![Accounts created by mistake](screenshots/troubleshooting/accidental-create.png)

I previewed the cleanup with `-WhatIf` before removing anything, to confirm it would hit exactly those three test accounts and nothing else.

![Cleanup preview](screenshots/troubleshooting/cleanup-whatif.png)

Two things came out of it. I rewrote the `New-ADUser` call onto one line so it can't break that way again. And I stopped trusting that `-WhatIf` had been applied, and started checking with `Get-ADUser` after every dry run.

The other twelve problems I hit are in [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

## Running it

Run it on a domain controller, or anywhere with RSAT and the ActiveDirectory module. Put the script in `C:\JML\`, the feed at `C:\JML\data\hr-feed.csv`, and make sure `C:\JML\logs\` exists.

Leave `$DryRun = $true` for the first run and read the `What if:` output. When it looks right, set it to `$false` and run it again.

Take a VM snapshot first. I learned that one the hard way.
## What I learned 

I learned the importance of Idempotence if I hadn't checked whether the account already existed, it would just make a new Alex Rivera every single time I ran it, and I would have ended up with a bunch of accounts and sets of permissions for one person, and no way to tell which one is real.   

If the mover branch ran on every pass instead of only on a mismatch, it would keep putting people back into groups that had been taken away on purpose. That's the failure that makes directories unmanageable

I wrote this script to disable accounts instead of deleting them because deleting an account breaks the audit trail for accounts

I was amazed at the power of scripting and automation. It's incredible that you can automate so many monotonous tasks.

I wrote the leaver stage to disable accounts instead of deleting them because deleting one breaks your ability to audit it. The logs and file permissions still point at that account, and the SID is gone for good, so you can't just recreate it and get the access back.

This project was very difficult for me I'm just now learning how to write scripts and it was a headache

This is one of the first real scripts I've written and it was a grind, but I learned a lot.

## What I'd add next

- **Microsoft 365 licensing.** Assign, change and reclaim licences through Microsoft Graph PowerShell as part of each stage, with a department-to-licence map in a config file. Needs a tenant and Entra Connect, so it's a project of its own.
- **Parameters instead of hard-coded paths.** `C:\JML` is baked in right now.
- **Scheduled runs** against a real HR export rather than running it by hand.
- **Splunk.** I have a Splunk lab already, so forwarding the Security log and building a dashboard on the lifecycle event IDs (4720 created, 4725 disabled, 4728/4732 group changes, 4724 password reset) is the obvious next step.

## See also

- [active-directory-home-lab](https://github.com/AokiHasRoot/active-directory-home-lab) — the domain, OUs, users and Group Policy this automates against
- [Brute-Force-Detection-Lab-Kali-Windows-10-and-Splunk](https://github.com/AokiHasRoot/Brute-Force-Detection-Lab-Kali-Windows-10-and-Splunk) — log collection, detection and dashboards
