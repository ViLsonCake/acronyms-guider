# Acronyms Guider

Look up IT well-known and custom acronyms offline directly from the macOS Spotlight Search or via CLI. That could be really useful for aspiring engineers to check well-known acronyms while the crucial feature for mature engineers is company-scoped acronyms that you should memorize while onboarding into a new project. 

## Usage Examples

### Get an acronym in Spotlight

![Get Acronym in Spotlight](docs/get-acronym-demo.gif)

### Add a custom acronym through App UI

![Add a custom acronym through App UI](docs/custom-acronyms-demo.gif)

### Get an acronym in Terminal through CLI

![Get an acronym in Terminal through CLI](docs/get-acronym-cli.png)


## Features

- Spotlight: type an acronym in Spotlight to see its meaning without opening an app. Pressing Enter opens a Google search for built-in acronyms.
- CLI (`acr`): shows every meaning of an acronym. Case and punctuation don't matter (acr cicd finds CI/CD), and similar acronyms are suggested when nothing matches.
- Your own acronyms: add, edit, remove, or bulk-import them from a JSON file, in the app or with the CLI (`--add`, `--import`, `--list`, `--remove`). They're listed before built-in meanings in the CLI.
- Built-in data: about 1,600 meanings merged from three open-source IT acronym lists, compiled into the binaries.
- Works offline: no accounts or servers, and no network access.

## Installation

### Requirements

- macOS 13 or later
- Swift 6 or later, which comes with Xcode 16 or later. Apple's Command Line Tools (xcode-select --install) may be enough, but that setup hasn't been tested.

To check your Swift version:
`swift --version`

1. Get the code

```sh
git clone https://github.com/ViLsonCake/acronyms-guider.git
cd acronyms-guider
```

2. Install the CLI

```zsh
swift build -c release --product acr
sudo mkdir -p /usr/local/bin
sudo cp .build/release/acr /usr/local/bin/
```

Check that it works:
```sh
acr SLA
```

If you get command not found, add `/usr/local/bin` to your PATH, or copy acr to another folder that's already on it (for example `/opt/homebrew/bin` if you use Homebrew).

3. Install the Spotlight app

```sh
scripts/build-app.sh
```

This builds Acronyms.app and installs it to `/Applications`, replacing any older copy.

Open Acronyms once from Applications or Launchpad. On first launch the app adds all acronyms to Spotlight, which can take a few seconds. After that, type an acronym such as SLA in Spotlight (Cmd+Space). The app doesn't need to stay open.

The CLI and the app work independently, so you can install just one. If both are installed, acronyms you add with acr --add also show up in Spotlight.

Updating

```sh
git pull
swift build -c release --product acr && sudo cp .build/release/acr /usr/local/bin/
scripts/build-app.sh
```

Then open the app once so Spotlight picks up the new data.

Uninstalling

```sh
sudo rm /usr/local/bin/acr
rm -rf /Applications/Acronyms.app
rm -rf ~/Library/Application\ Support/acr   # deletes your own acronyms too
```

Spotlight removes the app's results once the app is deleted, which can take a moment.


## Privacy and Security

All data stays on your Mac. Neither the app nor the CLI connects to the internet.

- Storage: your acronyms are saved as plain, unencrypted JSON in `~/Library/Application Support/acr/acronyms.json`. Any program running under your user account can read that file, and it's included in Time Machine backups. Turn on FileVault if your entries are sensitive, such as internal company terms.
- No Google searches for your entries: your acronyms are assumed to be private. They never get a Google link in the CLI, and Enter in Spotlight opens them in the app instead of the browser. Built-in acronyms still open Google.
- Spotlight index: your acronyms are added to the local Spotlight index on your Mac, so anyone who can use your logged-in account can find them in Spotlight. The indexed entries aren't uploaded anywhere, but what you type into Spotlight may be sent to Apple if Spotlight's search suggestions are on (System Settings → Spotlight).
- Not in the repo: your entries are stored outside the repository, so they can't be committed by accident. Treat any JSON file you import or share with colleagues as confidential.
