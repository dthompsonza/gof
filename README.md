# gof

**Goto Folder** (`gof`) is a small PowerShell utility for quickly changing the
current drive and folder. Save a folder under a short name, then jump back to
it whenever you need it—even if it is on another drive.

Run the commands from the folder containing `gof.ps1`. You can use
`.\gof.ps1` or, after installing, `gof.ps1`.

## Commands

| Command | What it does | Example |
| --- | --- | --- |
| `gof.ps1 add NAME` | Save the current folder under `NAME`. | From `C:\Projects\app`, run `gof.ps1 add app` to save that folder as `app`. |
| `gof.ps1 NAME` | Change to the folder saved under `NAME`. | Run `gof.ps1 app` to return to `C:\Projects\app`, including when currently on another drive. |
| `gof.ps1 list` | Show all saved names and their folder paths. | Run `gof.ps1 list` to see your mappings. |
| `gof.ps1 delete NAME` | Remove a saved folder mapping. | Run `gof.ps1 delete app` to remove the `app` mapping. |
| `gof.ps1 install` | Add the script's folder to your user PATH so you can run `gof.ps1` from any folder. | Run `.\gof.ps1 install` from the script's folder. |

Running `gof.ps1` without a command also lists your mappings and prints a
short usage hint. Folder mappings are stored in `gof-mappings.txt` alongside
the script.
