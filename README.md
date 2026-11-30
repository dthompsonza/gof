# gof

**Goto Folder** (`gof`) is a small PowerShell utility for quickly changing the
current drive and folder. Save a folder under a short name, then jump back to
it whenever you need it—even if it is on another drive.

Run the commands from the folder containing `gof.ps1` using `.\gof.ps1`.
After installing, you can invoke it as `gof` from any folder—for example,
`gof add app` and later `gof app`.

## Commands

### 1. Add Folder Mapping

Save the current folder under a short name.

#### Example

From `C:\Projects\app`, run `gof.ps1 add app` to save that folder as `app`.

### 2. Go To a Mapped Folder

Change to the folder saved under the specified name. This can switch the
current drive as well as the folder.

#### Example

Run `gof.ps1 app` to return to `C:\Projects\app`, even if you are currently on
another drive.

### 3. List Mappings

Show all saved names and their folder paths.

#### Example

Run `gof.ps1 list` to see your mappings.

### 4. Delete a Mapping

Remove a saved folder mapping.

#### Example

Run `gof.ps1 delete app` to remove the `app` mapping.

### 5. Install

Add the script's folder to your user PATH so you can run `gof` from any folder.

#### Example

Run `.\gof.ps1 install` from the script's folder. Then use commands such as
`gof add app` and `gof app`.

### 6. Show Mappings and Usage

Run `gof.ps1` without a command to list your mappings and print a short usage
hint. Folder mappings are stored in `gof-mappings.txt` alongside the script.
