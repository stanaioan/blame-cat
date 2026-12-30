<div align="center">

<img src="docs/hero.gif" width="600" alt="A small black pixel cat sits on a Mac's Dock. Someone commits with the message: fix. A fish bone drops next to her. She looks at it, looks at you, and slowly pushes it off the Dock. The next message is a whole sentence, and she jumps for a fat fish.">

# Blame

**A tiny black cat that sits on your Mac's Dock and judges your commit messages.**<br>
Write "fix", and she pushes a fish bone off your Dock while looking you in the eye.

[**Download for Mac**](../../releases) · macOS 14 or newer · free and open source

</div>

My last project has commits called *fix*, *2 fixes*, *final* and *final 2*. I needed someone to be disappointed in me.

## What you get for your message

| | |
|---|---|
| <img src="docs/fat.gif" width="300" alt="The cat jumps for a fat fish and eats it, and a small heart appears"> | **At least four words, at most 72 characters.** A fat fish. *"Purrfect."* |
| <img src="docs/small.gif" width="300" alt="The cat eats a small fish"> | **Anything in between.** A small fish. *"Acceptable."* |
| <img src="docs/bone.gif" width="300" alt="The cat pushes a fish bone off the Dock while looking at you"> | **"fix", "wip", "update", "asdf".** A bone. *"Really?"* |
| <img src="docs/asleep.gif" width="300" alt="The cat sleeps, curled up on the Dock"> | **No commit for 20 minutes.** She sleeps. Taking a break is fine. |

"fix" gets a bone, "fix login" a small fish, and "fix: crash on launch" a fat one. Her rules were tried on 12,085 messages from 11 open source projects, and 0.2% got a bone.

## Where she lives

<img src="docs/panel.png" width="272" align="right" alt="The panel in the menu bar: her yellow eyes, and below them the last message, fix, with the answer: Really? and a fish bone">

She sits on your Dock, right above **GitHub Desktop**. If it is not in your Dock, she takes Finder.

Commits from the terminal or an editor count too.

Her eyes are also in the menu bar, and they close when she sleeps. Click them if you missed what she thought of your last message.

The mouse goes right through her, so she is never in the way.

<br clear="right">

## She only reads

You choose the folder with your projects, and she can only read it. She never runs git: she reads the log that git keeps in each project, `.git/logs/HEAD`. Your messages are never saved.

The app runs in the macOS App Sandbox and cannot go online. It doesn't ask for Accessibility or Screen Recording. To find her place, it reads the settings of the Dock and looks at which apps are running.

## Install

1. Download the DMG from [Releases](../../releases) and drag Blame to Applications.
2. Open it. macOS blocks it the first time: close the warning, go to **System Settings > Privacy & Security** and click **Open Anyway**.
3. Choose the folder with your projects.
4. Commit something. She is watching.

**Open at login** is in the panel, off by default.

**Why "Open Anyway"?** The app is not notarized by Apple, because that needs a paid developer account. You can check the download against the SHA-256 in the release notes, or build it yourself.

## She doesn't react?

- **Click her eyes.** If your message is in the panel, she saw it and you missed the show.
- **Check the folder.** The project has to be somewhere inside the folder you chose.
- **Make a new commit.** Merges, pulls, rebases, cherry-picks and reverts don't count, and neither do commits from before she was opened.
- **Is an app in full screen?** She waits for you, for up to 10 minutes.
- **Look at your Dock.** It has to be at the bottom of the screen and always visible. Otherwise she stays hidden, and the panel says why.

<details>
<summary><b>All her rules</b></summary>

Only the first line of a message counts.

1. **Bone:** there are only lazy words in it, like *fix, wip, update, changes, test, tmp, stuff, oops, asdf*, also together with words that say nothing, like *small, some, more, bug, code*. A message without any letters gets a bone too, and so does a single letter over and over, like *aaa*.
2. **Fat fish:** at least four words and at most 72 characters, unless all of them are lazy.
3. **Small fish:** everything else. A version number like *2.0.6* always gets one.

When in doubt, she is nice. The exact list is in [`Verdict.swift`](Blame/Verdict.swift). It knows only English, so in other languages most lazy messages get a fish.

</details>

<details>
<summary><b>Uninstall</b></summary>

1. Click her eyes in the menu bar, turn off **Open at login** and click **Quit**.
2. Move Blame to the Trash.
3. To remove her settings too, delete `~/Library/Containers/com.stana.Blame`.

</details>

<details>
<summary><b>Build from source</b></summary>

Built with Xcode 27.2; older versions are not tested. No developer account needed.

```sh
./Tools/build.sh
open dist/Blame.app
```

Tests:

```sh
xcodebuild test -project Blame.xcodeproj -scheme Blame -destination 'platform=macOS' -derivedDataPath .build/tests
```

</details>

<details>
<summary><b>Known limitations</b></summary>

- macOS tells an app where a Dock icon is only with the Accessibility permission. Blame calculates the place instead, so she needs no permission. The numbers were measured on macOS 27 and can be a little off on older versions.
- Each minimized window in the Dock moves her half an icon to the side. In System Settings you can minimize windows into their app icon instead.
- With magnification, the icons grow in front of her, and only her tail stays on top.
- Commits in submodules are not noticed.
- Tested only on macOS 27 with Apple silicon. Built for Intel and macOS 14 too, but not tested there.

</details>

---

<div align="center">

Did she judge you unfairly? [Open an issue](../../issues) with the message.<br>
If you had it coming, a ⭐ counts as a fat fish.

[MIT license](LICENSE) · Not affiliated with GitHub

</div>
