# Troubleshooting log
 
Every problem hit while building this project, with its cause and fix. The one worth reading in full, an accidental account creation during what should have been a dry run, is in the [README](README.md).
 
---
 
## Errors that changed the directory
 
| Problem | Cause | Fix |
|---|---|---|
| `New-ADUser` created accounts during a dry run | An apostrophe was typed instead of a backtick, so the line continuation broke and `-WhatIf` became its own statement | Keep commands on one line, or make sure the backtick is the last character. Verify with `Get-ADUser` after every dry run. |
| A user was removed from a group unintentionally | `Remove-ADGroupMember` run without `-WhatIf` | Check the end of the line for `-WhatIf` before pressing Enter |
| Accounts created in the wrong place | OU path typo (`Employee` instead of `Employees`) | Verify the path with `Get-ADOrganizationalUnit` before using it |
 
---
 
## Syntax and parameter errors
 
| Problem | Cause | Fix |
|---|---|---|
| `The term 'RemoveADGroupMember' is not recognized` | Missing hyphen in the command name | PowerShell commands are always Verb-Noun; the error quotes the typo back at you |
| `Cannot convert System.String to SwitchParameter` | `-Confirm:false` written without the `$` | Booleans are `$true` and `$false` |
| `Cannot convert System.Object[] to System.String` | An unquoted OU path, whose commas made it a list | Quote the whole distinguished name |
| `Parameter cannot be processed because of ambiguity` | `-Member` matches both `-Members` and `-MemberTimeToLive` | Always spell parameters out in full in scripts |
| Script hung waiting for input | `Remove-ADGroupMember` prompts for confirmation by default | Add `-Confirm:$false` |
| `ParseException` with no output | Unclosed quote or brace | Fix the first red squiggle; later ones are usually knock-on effects |
 
---
 
## Environment and file errors
 
| Problem | Cause | Fix |
|---|---|---|
| Log file "did not exist" | `'yyyy-mm-dd'` used lowercase `mm`, which means minutes, not month, so the file was created under the wrong name | `MM` is month, `mm` is minutes, `HH` is 24-hour time |
| Script saved as `invoke-jml.psi` | Wrong extension in the Save As dialog | Choose "All files" and type the extension explicitly |
| `$feed` empty in a new window | Variables do not persist between PowerShell sessions | Re-run the import in the new window |
| Working edits lost | Changes made in ISE were never saved before the file reloaded | Save after every working step; watch for the `*` on the tab |
 
---
 
## Habits that came out of this
 
- Run `-WhatIf` first on anything destructive, then re-run the identical command without it by recalling it with the Up arrow, so the real run targets exactly what the preview showed.
- Verify the directory state after a dry run rather than trusting the flag was applied.
- Take a VM snapshot before the first live run of any new stage.
- Keep commands on one line. Line continuations are a silent failure mode.
- Test both branches of every `if`/`else`. A typo in an untested branch stays hidden until the day it runs.
 
