# gof

**Goto Folder** (`gof`) is a small PowerShell utility for quickly changing the
current drive and folder. Save a folder under a short name, then jump back to
it whenever you need it—even if it is on another drive.

Run the commands from the folder containing `gof.ps1` using `.\gof.ps1`.
After installing, you can invoke it as `gof` from any folder—for example,
`gof add app` and later `gof app`.

## Install

In Powershell, run....

```
$d = Join-Path $env:TEMP ([guid]::NewGuid()); New-Item -ItemType Directory -Path $d -ErrorAction Stop | Out-Null; try { Invoke-WebRequest 'https://raw.githubusercontent.com/dthompsonza/gof/main/gof.ps1' -OutFile "$d\gof.ps1" -ErrorAction Stop; & "$d\gof.ps1" install global } finally { Remove-Item -LiteralPath $d -Recurse -Force }
```

## Commands

### 1. Add Folder Mapping

Save the current folder under a short name.

#### Example

From `C:\Projects\app`, run `.\gof.ps1 add app` to save that folder as `app`.

### 2. Go To a Mapped Folder

Change to the folder saved under the specified name. This can switch the
current drive as well as the folder.

#### Example

Run `.\gof.ps1 app` to return to `C:\Projects\app`, even if you are currently
on another drive.

### 3. List Mappings

Show all saved names and their folder paths.

#### Example

Run `.\gof.ps1 list` to see your mappings.

### 4. Delete a Mapping

Remove a saved folder mapping.

#### Example

Run `.\gof.ps1 delete app` to remove the `app` mapping.

### 5. Install

Run `install` to choose between configuring the script at its current location
or installing it globally. You can also pass `here` or `global` to choose
without a prompt.

#### Example

Run `.\gof.ps1 install` from the script's folder to be prompted. After
installation, use commands such as `gof add app` and `gof app`.

#### Configure Here

Choose `here` to add the script's current folder to your user PATH, preserving
the existing install behavior. It also removes that folder from the machine
PATH if present. If you move or delete the script later, the user PATH entry
may no longer work; the script itself is not removed. Removing a machine PATH
entry may require an elevated PowerShell session.

##### Example

Run `.\gof.ps1 install here` to configure the current location without a
prompt.

#### Install Globally

Choose `global` to copy `gof.ps1` to `%ProgramData%\GotoFolder` and add that
folder to the machine PATH so all users can run `gof`. It removes the script's
current folder from your user PATH, but leaves the original script in place.
This requires an elevated PowerShell session. Each user has their own folder
mappings.

##### Example

Run `.\gof.ps1 install global` from an elevated PowerShell session to install
globally without a prompt.

### 6. Show Mappings and Usage

Run `.\gof.ps1` without a command to list your mappings and print a short usage
hint. For a `here` installation, mappings are stored in `gof.dat`
alongside the script. For a global installation, each user's mappings are
stored in their local application data.

### 7. Versioning

The version is stored in `VERSION` as `MAJOR.MINOR.REVISION`. To enable
automatic version bumps for local commits, configure the repository hook once:

```powershell
git config core.hooksPath .githooks
```

Each commit increments `REVISION` by default. Include `-minor` in the commit
message to increment `MINOR` and reset `REVISION` to zero, or `-major` to
increment `MAJOR` and reset both other parts to zero. A message containing
both flags is rejected. The hook stages the updated `VERSION` file after the
commit has been prepared, so the bump is staged for your next
commit; the working copy reports the new version immediately, while `HEAD`
will be one bump behind until that next commit. Git's `--no-verify` option
bypasses commit hooks.
