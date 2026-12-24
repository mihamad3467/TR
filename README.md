# MAJOR TERMINAL — iOS Monochrome AI Coding & Linux Workspace

Real SwiftUI iOS project (iOS 16+, Swift 5, XcodeGen, Codemagic) with a **single autonomous AI engineer (`MAJOR`)** powered by Google Gemini API + real Function Calling.

## What Runs 100% Locally on iOS (Honest Capability Report)
- Real Project & File Workspace (`FileManager`)
- Multi-tab Code Editor with line numbers, find/replace, auto-save
- Real JavaScript Execution (`JavaScriptCore` with `console.log`/`error`)
- Real HTML/CSS/JS Live Preview (`WKWebView` with JS Console)
- Real Workspace Terminal (`ls`, `cat`, `touch`, `mkdir`, `rm`, `mv`, `grep`, `js`, `run`, `pwd`, `uname`)
- Real GitHub REST API file browser & importer
- Keychain storage for Gemini API Key, GitHub PAT, and Remote Linux Token

## Full Real Linux (`python3`, `node`, `pip`, `npm`, `apt`, `git`, `bash`)
Because iOS sandbox blocks native Linux ELF execution without jailbreak, connect the included **`backend/major_linux_bridge.py`** running on any Linux VPS/container you own. Set the URL & Bearer Token inside **الإعدادات → إدارة خوادم Linux وGitHub**.

## Build Unsigned IPA on Codemagic
Upload this folder to a GitHub repo and trigger **`codemagic.yaml`**.
