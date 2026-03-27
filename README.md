# LLMNotch

LLMNotch is a small macOS menu bar utility that shows active local Claude Code and Codex sessions in a floating island-style panel.

It is built for people who keep multiple agent sessions open and want a quick answer to two questions:

- what is still working
- what is ready for input

The panel stays lightweight, shows multiple concurrent sessions, and summarizes state with simple counts like `"(1) Working, (2) Ready"`.

## Screenshots

Add screenshots before publishing. A sensible set would be:

- collapsed trigger state
- expanded session list
- Codex `Ready` example
- Claude `Working` example

If you add assets, put them under `docs/` and reference them here.

## What It Shows

- Claude Code top-level sessions
- Codex sessions and agents
- `Working` sessions in orange
- `Ready` sessions in green

The trigger always reflects open active sessions, not just ready ones.

## How Detection Works

LLMNotch reads local session artifacts already written by each tool.

### Claude Code

- Scans recent transcript files under `~/.claude/projects`
- Ignores Claude `subagents/` transcripts by default
- Marks a session as `Ready` when Claude has finished the latest turn
- Marks a session as `Working` when there is a newer user prompt than the latest completed assistant turn

### Codex

- Reads recent threads from `~/.codex/state_5.sqlite`
- Follows each thread's recorded rollout log path
- Marks a thread as `Ready` when the latest rollout includes `task_complete`
- Marks a thread as `Working` when a newer `task_started` exists after the latest completion, or no completion has happened yet

To keep polling cheap, LLMNotch only considers recent sessions.

## Requirements

- macOS
- Swift toolchain with SwiftUI/AppKit support
- Local Claude Code and/or Codex usage history on the machine

## Run

From the repo root:

```bash
swift run LLMNotch
```

You should then see:

- a menu bar item named `LLMNotch`
- a floating panel near the top-right of the screen when active sessions are detected

## Install

### For Developers

If you have the Swift toolchain installed:

```bash
git clone <your-repo-url>
cd llm-notch
swift run LLMNotch
```

### For End Users

This repo does not yet ship a signed `.app` bundle.

The intended install flow is:

1. Download `LLMNotch.app`
2. Move it to `/Applications`
3. Launch it once and allow it through macOS security prompts if needed
4. Optionally add it to Login Items

Until that packaging work is done, `swift run LLMNotch` is the supported launch path.

## Usage

- Click the island trigger to expand or collapse the session list
- Drag the panel to reposition it
- Use the menu bar item to refresh, hide, or show the panel

The panel position is persisted between launches.

## Distribution Notes

Right now this project is a Swift package intended for local development and iteration.

For broader distribution, the next step is to wrap it as a signed `.app` bundle so users can:

- launch it by double-clicking
- place it in `/Applications`
- add it to Login Items
- distribute it without requiring `swift run`

Recommended packaging work before public release:

- create a proper `.app` target
- add code signing and notarization
- add an app icon
- ship a simple release zip or dmg
- include screenshots in the README and release notes

## Privacy

LLMNotch only reads local metadata and transcript/log files needed to determine session state. It does not require a remote service.

Current sources:

- `~/.claude/projects`
- `~/.codex/state_5.sqlite`
- Codex rollout JSONL paths referenced by the Codex state database

## Current Limitations

- Claude subagents are hidden by default
- Detection is heuristic and depends on the current local file formats used by Claude Code and Codex
- This repo does not yet produce a polished signed `.app` bundle out of the box

## Roadmap

- package LLMNotch as a normal macOS `.app`
- add login-on-startup support
- improve Claude/Codex activity detection accuracy
- add a lightweight preferences screen
- support optional filtering by tool or project
- add screenshot assets and a polished release page

## Development

Open the package in Xcode if you want to inspect, sign, archive, or package it as an app:

```bash
open Package.swift
```
# llm-status-widget
# llm-status-widget
