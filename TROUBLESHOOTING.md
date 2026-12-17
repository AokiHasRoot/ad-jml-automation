# Troubleshooting log
 
Everything that broke while I was building this, and what fixed it. The worst one, where a dry run created real accounts, is written up in the [README](README.md).
 
## Mistakes that actually changed the directory
 
**`New-ADUser` created accounts during what I thought was a dry run.** I'd typed an apostrophe instead of a backtick for the line continuation, so the command ended early and `-WhatIf` became its own statement. Fix: keep the command on one line, or make absolutely sure the backtick is the last character. Either way, check with `Get-ADUser` afterward instead of assuming.
 
**I removed a user from a group by accident.** Ran `Remove-ADGroupMember` and forgot `-WhatIf` on the end. Now I look at the end of the line before hitting Enter.
 
**Accounts went into the wrong place.** My OU path said `Employee` instead of `Employees`. `Get-ADOrganizationalUnit` will tell you whether a path exists before you use it.
 
## Syntax and parameter errors
 
| Error | What caused it | Fix |
|---|---|---|
| `The term 'RemoveADGroupMember' is not recognized` | Missing hyphen in the command name | Commands are always Verb-Noun. The error quotes your typo back at you, which is handy. |
| `Cannot convert System.String to SwitchParameter` | I wrote `-Confirm:false` without the `$` | Booleans are `$true` and `$false` |
| `Cannot convert System.Object[] to System.String` | Unquoted OU path, so the commas turned it into a list | Quote the whole distinguished name |
| `Parameter cannot be processed because of ambiguity` | `-Member` matches both `-Members` and `-MemberTimeToLive` | Spell parameters out in full |
| Script just sat there doing nothing | `Remove-ADGroupMember` asks for confirmation by default and was waiting on input | `-Confirm:$false` |
| `ParseException` and no output at all | Unclosed quote or brace somewhere | Fix the first red squiggle. The rest are usually knock-on effects of that one. |
 
## Environment and file problems
 
**The log file "didn't exist".** `Get-Content` couldn't find it, but the log was writing fine. I'd used `'yyyy-mm-dd'` in the filename, and lowercase `mm` means minutes, not month. So at 10:26 in the morning my file was called `jml-2026-26-17.log`. `MM` is month, `mm` is minutes, `HH` is 24-hour time.
 
**Saved the script as `invoke-jml.psi`.** Notepad's Save As dialog. Switch "Save as type" to All Files and type the extension yourself.
 
**`$feed` kept coming back empty.** I'd opened a new PowerShell window. Variables don't survive between sessions.
 
**Lost a chunk of work.** I made a pile of edits in ISE and never saved them, then the file reloaded. Watch the `*` on the tab and hit Ctrl+S after every step that works.
 
## What I do differently now
 
- `-WhatIf` first on anything destructive, then Up arrow to recall the same command and delete the `-WhatIf`. That way the real run is identical to the one I previewed.
- Check the directory after a dry run instead of trusting the flag went through.
- Snapshot the VM before the first live run of anything new.
- Keep commands on one line. Line continuations fail quietly.
- Test both halves of every `if`/`else`. A typo in a branch you haven't run yet will sit there until the day it runs.
 
