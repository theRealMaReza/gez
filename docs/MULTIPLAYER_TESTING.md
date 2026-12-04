# Testing multiplayer with one Mac

Three ways to check multiplayer without a second person. CI already runs
the first one on every pull request; the other two are for the owner.

## 1. CI does it by itself (nothing to do)

On every pull request, the job **"Multiplayer through Epic"** starts a Mac
copy (host) and a Windows copy (guest) on GitHub's computers. They meet
through Epic with a join code, play a few game years with bot players,
and **"Multiplayer through Epic (compare)"** checks both worlds stayed the
same, month by month. **"Lockstep across platforms"** does the same
without the network on Mac, Windows and Linux. Green means it works.

## 2. Two copies on this Mac, over the home network (easiest)

No Epic needed.

1. Open the pull request on GitHub → **Checks** → any finished run →
   **Summary** → download **gez-godot-macos** at the bottom. Unzip it
   twice, into two folders (for example `Gez A` and `Gez B`).
2. Open each copy (the first time: right-click `Gez.app` → **Open**,
   because the build is not signed).
3. Copy A: **Play with Friends** → **Host on This Network**. Note the code.
4. Copy B: **Play with Friends**. Under **On this network** the game
   appears; click it (or type the code under **Join by code**).
5. Each picks a country on the map; A presses **Start Game**.
6. Play a few minutes, giving orders in both. The **Players** window (the
   globe medallion) would say **"Out of sync"** if the copies ever
   disagreed.

## 3. Two copies on this Mac, through Epic (the real online path)

Each copy must sign in as a different Epic account, so Epic's **Dev Auth
Tool** stands in for the sign-in. You need two Epic accounts that are
members of the Gez organisation in the Epic Developer Portal (Portal →
Organization → Team members → Invite).

1. In the EOS SDK folder in Downloads, open **SDK › Tools**, unzip the
   **EOS_DevAuthTool** file for Mac (`darwin`) and open it.
2. Port: **6547** → **Start**.
3. **Log in** with the first Epic account and name the credential
   `Host`. Log in again with the second account and name it `Guest`.
   Leave the tool open.
4. Download and unzip the Mac build twice, as in step 1 of section 2.
5. Open Terminal and start the first copy (drag `Gez.app` from the
   folder into Terminal to fill in the path, then add the rest):

   ```
   "/path/to/Gez A/Gez.app/Contents/MacOS/Gez" --eos-devauth localhost:6547 Host
   ```

6. In a second Terminal window start the other copy with `Guest`:

   ```
   "/path/to/Gez B/Gez.app/Contents/MacOS/Gez" --eos-devauth localhost:6547 Guest
   ```

7. Host copy: **Play with Friends** → **Host online**. It shows a code
   like `KZ7-QM4`.
8. Guest copy: **Play with Friends** → type the code → **Join**.
9. Pick countries, **Start Game**, play, and watch the **Players** window
   as in section 2.

If the host never shows a code, the Terminal window says why (look for
lines starting with `EOS`). Without `--eos-devauth`, a copy signs in
anonymously with this Mac's device ID, which is what players use; two
copies on one Mac would then be the same player, which is why the test
uses Dev Auth.
