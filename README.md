# Mic Defender

[![Test status](https://github.com/otjaime/mic-defender/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/otjaime/mic-defender/actions/workflows/test.yml?query=branch%3Amain)

**English** | [Español](README.es.md)

Keeps macOS from using your Bluetooth headphones' microphone as the default input, so they don't drop to call quality when an app records. It switches the input back to the microphone you were using before, or to your Mac's, and never touches the output. It doesn't block microphones, and it has nothing to do with Microsoft Defender.

Use it as a [menu bar app](#the-app) or from the [command line](#the-command-line). There is also a short section on [how it's built](#how-its-built).

**[Download for Mac](https://github.com/otjaime/mic-defender/releases/latest)** (Apple silicon, macOS 13 or later)

<img src="docs/panel.png" width="384" alt="The app's panel: it says “Protection is on” and has the controls “Protect sound quality”, “Microphone”, “Open at Login” and “Quit”.">

**Status: experimental.** With real headphones it has only been tested on one setup, a MacBook Pro with macOS 26.6.2 and a pair of WF-1000XM6, and it worked. Real meetings and other setups are still untested: see [What is verified](#what-is-verified).

## Why it happens

Over Bluetooth Classic, headphones have two modes: one for listening in high quality, without a microphone, and another for listening and talking at the same time, in mono and with lower quality. When an app opens the headphones' microphone, the second mode stays on until the app releases it ([Apple](https://support.apple.com/en-us/102217), [Microsoft](https://techcommunity.microsoft.com/blog/windowsosplatform/cutting-the-wire-without-cutting-the-audio-quality/4447942)).

With Bluetooth Classic, most headphones can't do both at once. With a pair of WF-1000XM6, the macOS 26.6.2 log only offers the CVSD and mSBC codecs in call mode, with no stereo. What you can do is have the app use another microphone, and that is what this tool automates.

Recent AirPods are the exception: they have a stereo mode with a microphone. If you have a pair, look at Airband first, under [Alternatives](#alternatives).

Choosing the Mac's microphone once in System Settings isn't enough. On the setup tested, macOS moved the input to the headphones on every reconnection observed, even though the preferred input was the Mac's. That is why the tool watches for changes instead of applying the setting once.

**The cost:** people will hear you through your Mac's microphone, or the one you were using before, not through your headphones'. If you are far from the Mac or somewhere noisy, the headphones' microphone may suit you better: choose it in the app or use `pause`.

## The app

It needs a Mac with Apple silicon and macOS 13 or later. It is shown in English or Spanish, depending on your Mac's language.

1. Download the `.dmg` from the [latest release](https://github.com/otjaime/mic-defender/releases/latest), open it and drag **Mic Defender** to Applications. You can also build it with `make dmg`, which leaves it in `build/`.
2. Open it. If you downloaded it, macOS will block it the first time: see [If macOS blocks it](#if-macos-blocks-it).
3. Look for the headphones icon in the menu bar. The first time, its panel opens by itself.

| In the panel | What it does |
|---|---|
| Protect sound quality | Pauses or resumes the protection. |
| Microphone | Changes the default input. If you choose your headphones', the protection pauses to respect that. If you choose another one, it resumes and goes back to that one whenever the headphones take the input. |
| Open at Login | Off by default. |
| Quit | Closes the app, which stops protecting. |

The icon dims while paused. It turns into a warning when an app uses the headphones' microphone, and the panel says which one.

If you don't see the icon, open the app again from Applications: the panel appears even if the icon is hidden. If you were using it through `make install`, remove that with `make uninstall`, because the app does the same job.

### If macOS blocks it

The app isn't signed with an Apple developer account or notarized, so macOS can't verify it. These steps come from [Apple's guide](https://support.apple.com/guide/mac-help/mh40616/mac), which warns that overriding this block is the most common way a Mac gets infected with malware. Only do it if you trust whoever gave it to you:

1. In the alert, click **Done**, not **Move to Trash**.
2. Open System Settings > Privacy & Security and scroll down to Security.
3. Click **Open Anyway** and confirm with your password. The button is there for about an hour after the attempt.

If you build it on your own Mac, this block doesn't appear.

## The command line

You need the Xcode Command Line Tools, the same as for building the app. There are no other dependencies.

```sh
make                          # builds build/mic-defender
./build/mic-defender status   # read-only: changes nothing
./build/mic-defender run      # watches until you press Ctrl-C
```

| Command | What it does |
|---|---|
| `status` | Shows the devices, which app uses which microphone and what the tool would do. |
| `once` | Applies the rule once and exits. |
| `run` | Applies the rule now and every time the audio devices change. |
| `pause` / `resume` | Stops acting / acts again. It also affects a `run` in progress. |
| `restore` | Pauses and gives the input back to the Bluetooth microphone that was replaced. |

Options:

- `--dry-run`: only reports, never changes the input. `MIC_DEFENDER_DRY_RUN=1` in the environment applies it to every command.
- `--prefer "Name"`: uses that microphone before any other, matching part of its name. Repeat the option to give an order of preference, and also pass it to `once` and `resume` if you use it with `run`.

When it takes the input away from the headphones, it chooses the first one connected of: one from `--prefer`, the last physical microphone you used, or the built-in one. On its own, it never chooses virtual devices, AirPlay or an iPhone's microphone.

## What it changes and how to undo it

The only thing it changes in the system is the default audio input, the same one you choose in System Settings > Sound > Input. It doesn't open any microphone, record, use the network or ask for permissions.

| To… | Do this |
|---|---|
| Stop it | **Quit** in the app, or Ctrl-C in the terminal. The input stays as it is. |
| Use the headphones' microphone for a while | Choose it in the app's panel. In the terminal, `restore`; afterwards, `resume`. |
| Remove the app | Turn off “Open at Login”, choose **Quit** and move the app to the Trash. Also delete the folder below. |
| Remove what `make install` installed | `make uninstall` |
| Undo it by hand | Choose the input you want in System Settings > Sound. |

It keeps up to four files in `~/Library/Application Support/mic-defender/`: `paused`, if it is paused; `previous-input`, with the identifier of the Bluetooth microphone it replaced; `last-mic`, with the identifier of the microphone to go back to; and `welcomed`, if the app has already shown its panel once. `previous-input` may include the headphones' Bluetooth address. None of this leaves your Mac.

## Starting at login without the app (optional)

With the app, “Open at Login” is enough. From the command line:

```sh
make install     # starts the tool now and at every login
make uninstall   # stops it and deletes the agent, the copied binary, the log and the state files
```

macOS may tell you that a background item was added. The log is in `~/Library/Logs/mic-defender.log`. To use `--prefer`, edit `launchd.plist` before installing. To update, run `make install` again.

The installed copy doesn't depend on the repository. To pause, resume or undo it without the repository:

```sh
~/Library/Application\ Support/mic-defender/mic-defender pause    # or resume, restore, status
```

And to remove it without the repository, the same as `make uninstall` does:

```sh
launchctl bootout gui/$(id -u)/local.mic-defender
rm -rf ~/Library/Application\ Support/mic-defender ~/Library/LaunchAgents/local.mic-defender.plist ~/Library/Logs/mic-defender.log
```

## Known limits

- **It only covers apps that follow the default input.** If an app has the headphones selected in its own settings, it will open their microphone anyway. The app's panel and `status` show which one it is.
- **An app that already had the microphone open may keep the previous one.** Restart the recording or the call. In Chrome there are [reports](https://zenn.dev/portalkeyinc/articles/4892e6d57ace70) that sometimes not even that is enough; in that case, choose the Mac's microphone in the app itself.
- **You may hear a 1 to 2 second drop.** If the headphones take the input while music is playing, an open app may ask for call mode before the tool gets the input back. In the tests, WhatsApp did this without recording. It didn't happen in the four real reconnections I checked.
- **It also undoes your choice** if you pick the Bluetooth microphone in System Settings. Choose it in the app's panel, or use `pause` first.
- **With the lid closed it doesn't use the built-in microphone**, because the hardware disconnects it ([Apple](https://support.apple.com/guide/security/hardware-microphone-disconnect-secbbd20b00b/web)). It only acts if there is another one to go back to: one from `--prefer` or the last physical microphone you used. When you open the lid, it waits for the next audio change to check again.
- **A Mac without a built-in microphone**, such as the Mac mini, needs `--prefer` or another physical microphone that you have used before.
- **If another program keeps choosing the headphones**, it makes up to 5 changes in 10 seconds and then waits 60, so that it doesn't switch back and forth forever.
- **It doesn't use LE Audio**, because macOS doesn't offer it. See [What about LE Audio?](#what-about-le-audio).

### By app

| App | Which microphone it uses | What to do |
|---|---|---|
| Granola | On "Auto", the meeting app's if it is open; otherwise, the system's ([official help](https://docs.granola.ai/help-center/troubleshooting/transcription-issues)). | When recording without a meeting, this tool is enough. In a meeting, check that the call app doesn't have the headphones selected. You can also set the Mac's microphone in Granola, which is what its help recommends. |
| WhatsApp | The system's for voice messages (verified). | This tool is enough for voice messages. Calls are untested. |
| Skydive (OpenAI) | The system's (verified). | This tool is enough. In `status` it shows up as `com.apple.replayd`, the macOS service it captures with. |
| Zoom, Meet, Teams | The one you choose in their settings. | Choose the system's or the Mac's. |

## What about LE Audio?

LE Audio is the new version of Bluetooth audio, and it lets you listen in good quality while you use the microphone. It would be the real fix, and the WF-1000XM6 have it, but this tool can't turn it on:

- **macOS has it turned off.** On the Mac tested, with macOS 26.6.2, the system log says `LE Audio is disabled`, and the headphones connect with the classic services only.
- **Apps have no way to use it.** The public audio and Bluetooth APIs in the 26.5 SDK don't mention LE Audio or LC3, its codec. I also found no documented setting to turn it on.
- **macOS 27 doesn't announce it.** Its [release notes](https://developer.apple.com/documentation/macos-release-notes/macos-27-release-notes) mention neither Bluetooth nor LE Audio. I haven't tested that version.
- **The only attempt I found couldn't either.** [auracast-macos](https://github.com/beachedazd/auracast-macos) explains that it still can't use the Mac's radio and needs an external Bluetooth controller. Besides, it only transmits: it doesn't receive a microphone.

Sony only explains how to use it [with Android](https://helpguide.sony.net/mdr/2985/v1/en/contents/F025_Connecting_with_an_Android_smartphone_using_LE_Audio.html).

To see its state on your Mac:

```sh
/usr/bin/log show --last 1h --style compact --predicate 'process == "bluetoothd" AND eventMessage BEGINSWITH "LE Audio is"'
```

If it shows nothing, try `--last 1d`. If it ever answers `enabled`, the rule will need a review: today the tool treats every Bluetooth microphone as if it lowered the quality.

Another route is a USB adapter with its own LE Audio, such as the [Creative BT-W6](https://us.creative.com/p/speakers/creative-bt-w6). I found no tests of how these headphones' microphone sounds through one on a Mac.

## What is verified

On a MacBook Pro (MacBookPro18,1) with macOS 26.6.2, Swift 6.3.3 and a pair of WF-1000XM6, on December 23, 2026, in a single session, except where another date is given.

**The real input change,** with the command line. The app uses the same protection code:

- When a program gave the input to the headphones, it got it back all 9 times, in 4 to 208 ms.
- When the headphones disconnected and connected again, it got it back all 4 times, in 115, 154, 226 and 326 ms. The last two were normal reconnections, with the installed copy.
- `pause`, `resume` and `restore` did what they say, and the output didn't change.
- `make install` left it active, also when updating over a previous version, and it restarted by itself when the process was closed. `make uninstall` left no files or processes behind.

**Quality while recording with music playing.** Each app was tested for a few seconds without the tool and with it:

| App | Without the tool | With the tool |
|---|---|---|
| WhatsApp (voice message) | Call mode; the music became distant | Music unchanged |
| Skydive | Call mode; the music became distant | Music unchanged |
| Granola (no meeting) | Call mode for about 2 seconds; it didn't sound bad | Music unchanged |

With the tool, the headphones didn't enter call mode during those recordings, according to the macOS Bluetooth log. The same log did show it in the tests without the tool.

**The app:**

- With the app installed in Applications and music playing, the headphones were disconnected and connected again. It got the input back in 135 ms, there was no call mode and the music sounded the same.
- From December 23 to 28 it stayed open the whole time, while the Mac went to sleep and woke up. On the 25th, after six wake-ups, it got the input back when the headphones connected.
- “Open at Login” was turned on, off and on again, and macOS registered each change.
- With a simulated audio system, I clicked the other controls and each one did what it says. The panel opened by itself the first time, and also with the icon hidden.
- In 20 seconds in the background it used no measurable CPU. It takes between 12 and 26 MB, depending on whether it has already shown its panel.
- It is shown in English or Spanish depending on the Mac's preferred languages, and every state of the panel fits in both.
- The `.dmg` mounts, contains the same app that was built, and its signature is intact. I simulated a download, and macOS rejects it, as explained [above](#if-macos-blocks-it).

**With `make test`,** which doesn't change the real audio:

- The decision rules, the panel's texts and the whole cycle against a simulated audio system: input taken, recovery, return to the last microphone, pause, undo and back-off.
- That every text of the app has its translation.
- Reading the real devices and receiving change notifications.

GitHub also runs these tests on its own Macs, with macOS 15 and 26, and checks that the app opens and stays open. They are virtual Macs without headphones. On December 28, with macOS 15.8.3 and 26.7.3, the icon appeared in the menu bar and the panel opened by itself, in English and with no text cut off.

Besides, neither program imports audio capture or network functions, and macOS logged no permission requests.

**Still to verify:**

- That the app warns you when another one uses the headphones' microphone. It was only tested with simulated audio.
- That the app really opens at login. It is registered for that, but I haven't logged out to see it.
- That `make install` starts the tool at login, for the same reason.
- Opening the downloaded `.dmg` on another Mac, and the app on macOS 13 and 14. On macOS 15 it has only opened on a virtual Mac, without headphones.
- Using the panel with VoiceOver.
- Real meetings and calls: Granola together with Meet or Zoom, and WhatsApp calls.
- Connecting the headphones while an app is already recording.
- The lid actually closed, and more connections in daily use: there was only one between December 24 and 28.
- Going back to a real USB microphone. It was tested with simulated audio, because none was connected.
- That it keeps protecting after the audio service restarts. It registers again, as Apple indicates, but forcing that restart needs the administrator password and cuts all sound.
- Other Macs, other macOS versions and other headphones.

### Test it with your headphones

1. Connect the headphones, play music and check with `status` that they are the default input. If not, choose them in System Settings > Sound > Input and close that window: Apple warns that having it open also affects the quality.
2. Record a voice message. You should hear the quality drop, and `status` should show `IN USE` next to the headphones. Stop the recording.
3. Run `./build/mic-defender run` in another terminal. It should log `switched input` right away.
4. Put the headphones in their case until they disconnect, then connect them again. The input should go back to the Mac's microphone by itself.
5. Record again. The music should keep its quality, and `status` should show the app using the Mac's microphone.

## Alternatives

**Without installing anything:** choose the Mac's microphone in System Settings > Sound > Input every time you connect the headphones, or set it in each app that lets you choose. Apple mentions no setting that keeps the headphones from taking the input again, and I found no way to turn off their microphone in Sony's guide.

**Other tools.** I haven't installed them. The details come from their code or their documentation:

- [Airband](https://tangled.org/kaeden.codes/airband) (MIT) is a better option if you have AirPods Pro 2 or later, AirPods 4 or AirPods Max 2. It turns on an Apple mode that keeps the sound in stereo while you use the AirPods' own microphone. It is signed and notarized, and needs Apple silicon and macOS 15 or later. In exchange, it uses more of the AirPods' battery, and macOS blocks that mode while a Bluetooth keyboard, mouse or controller is connected.
- [MicKeeper](https://github.com/fratayaydn/mickeeper) (MIT) and [MicLock](https://github.com/WantbeFree/MicLock) (Unlicense in its repository, MIT on its website) do the same as this one, also with a graphical interface, and need Apple silicon and macOS 13 or later. MicKeeper is signed and notarized: if you'd rather not override the macOS block, start with it.
- [Blue Bloom](https://github.com/bluebloom-app/bluebloom) (MIT) takes another route: it handles the headphones instead of macOS and occupies their hands-free channel. According to its documentation, that way they don't switch to call mode even if an app chooses them on its own, and it can also transmit in LDAC. In exchange, it relies on private macOS interfaces, installs an audio device with the administrator password and doesn't let you use the headphones' microphone unless you turn that option on. It mentions tests with the Sony WH-1000XM4 and XM5, not with the WF-1000XM6.
- [MicGuard](https://github.com/milan0x/MicGuard) is similar to MicKeeper and MicLock and has more options, but its license is for personal use only.
- [airpodssoundqualityfixer](https://github.com/milgra/airpodssoundqualityfixer) (Unlicense) and [Urusai](https://github.com/Mnpn/Urusai) (no license stated) apply the same idea. They haven't changed since 2024 and 2022.

Two ideas in this tool come from MicKeeper: going back to the last microphone in use and listening again when the audio service restarts. The code is original.

## How it's built

```mermaid
flowchart TD
    accTitle: How the parts fit together
    accDescr: The app and the command line use Guard.swift, which talks to the macOS audio system and asks Policy.swift what to do. The tests use the same two files with simulated audio.
    App[Menu bar app] --> Guard[Guard.swift<br>watches, acts]
    CLI[Command line] --> Guard
    Tests -.-> Guard
    Guard --> Audio[macOS audio]
    Guard --> Policy[Policy.swift<br>decides]
    Guard -.-> Fake[Simulated audio]
```

- **The rules are separate from the audio system.** `Sources/Policy.swift` gets a list of devices and answers what to do, without touching CoreAudio. `Sources/Guard.swift` is the part that talks to macOS. The app and the command line share both.
- **It can be tested without headphones.** The tests (dotted lines) replace the audio system with a simulated one and go through the whole cycle: the headphones take the input, the tool gets it back, and it stops if another program insists. That's why GitHub can run them on macOS 15 and 26 for every change.
- **Only one function can change your Mac's audio,** and an environment variable blocks it. The tests refuse to run without that variable.
- **It waits for macOS to notify it** instead of checking over and over. In the background it used no measurable CPU.
- **It has no dependencies** beyond Apple's Command Line Tools. It's about 800 lines of Swift, meant to be easy to read and change.
- **The result was checked with the macOS Bluetooth log,** not only by ear, because it shows when the headphones enter call mode.

It was built with [Claude Code](https://claude.com/claude-code). I defined the problem and the limits, such as never recording audio and being able to undo every change, and I did the listening tests with my own headphones.

## Development

The app is in `App/`, and the command line is `Sources/main.swift`. `make app` builds the app for the kind of Mac you run it on, and `make dmg` creates the installer. The version is in `App/Info.plist`.

The app's texts are in English in the code and in Spanish in `App/es.lproj`. `make test` fails if a translation is missing.

## License

[MIT](LICENSE). You can use, change and share it as long as you keep the copyright notice. It comes with no warranty.
