# Vortex-Data-System

A modular player data system for **Vortex** built around a `Config` / `Server` / `Client` architecture with `DataStoreService` persistence, profile reconciliation, server-side validation and kick guards, and `RemoteEvent` replication for reactive UI.

## Features

* **Runtime-Aware Entry Point:** Uses `RunService:IsServer()` to expose `DataSystem.server` on the server and `DataSystem.client` on the client, plus shared `config`.
* **Defaults & Reconciliation:** Centralizes default profile fields (`Cash`, `StormPoints`, `UnlockedVehicles`, `Settings`), deep-copy helpers, and recursive table reconciliation.
* **Persistent Server Storage:** Loads and saves profiles via `DataStoreService` (`GetAsync` / `UpdateAsync`), with periodic auto-saves, `PlayerRemoving` cleanup, and `BindToClose` shutdown saves.
* **Load-Failure, Validation & Tamper Guards:** Skips saving when initial profile loads fail so temporary store errors don't overwrite data, validates profile shape (`Cash`, `StormPoints`, `UnlockedVehicles`, `Settings`), and kicks players on invalid states, mutator errors, or `flagTampering`.
* **Client Replication & UI Reactivity:** Syncs reconciled profile snapshots over a `RemoteEvent` (`DataSystemProfileSync`) and runs `onProfileChanged` listeners so UI elements like `CoinsLabel` update automatically.

## Repository Layout

```text
Vortex-Data-System/
├── README.md
└── DataSystem/
    ├── init.lua      # Main entry module (config + server or client)
    ├── Config.lua    # StoreName, KeyPrefix, RemoteName, SaveInterval, DefaultProfile, deepCopy, reconcile
    ├── Server.lua    # DataStore persistence, validation, kick/tamper handling, and RemoteEvent sync
    └── Client.lua    # Local cached profile, reconciliation, and onProfileChanged listeners
```

## Setup

1. Place `DataSystem` (with `Config`, `Server`, and `Client` children) in `ReplicatedStorage` so both the server and client can require it.
2. Initialize `DataSystem.server` from a server script in `ServerScriptService`.
3. Initialize `DataSystem.client` from a client script in `StarterPlayerScripts` and bind your UI to `onProfileChanged`.

## Usage

### Server Initialization (`ServerScriptService`)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))

DataSystem.server.init({
	kickOnLoadError = false,
})
```

### Updating Player Data on the Server

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))

local Server = DataSystem.server

local function giveCash(player, amount)
	if type(amount) ~= "number" or amount <= 0 or amount ~= amount or amount == math.huge then
		Server.flagTampering(player, "Invalid cash reward amount")
		return false
	end

	return Server.updateProfile(player, function(profile)
		profile.Cash = profile.Cash + amount
	end)
end
```

### Client Initialization & UI Sync (`StarterPlayerScripts`)

```lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))
local Client = DataSystem.client

Client.init()

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local screenGui = playerGui:WaitForChild("ScreenGui")
local coinsLabel = screenGui:WaitForChild("CoinsLabel")

local function renderCoins(profile)
	if type(profile) == "table" and type(profile.Cash) == "number" then
		coinsLabel.Text = "Coins: " .. tostring(profile.Cash)
	end
end

renderCoins(Client.getProfile())
Client.onProfileChanged(renderCoins)
```

## API Reference

### `DataSystem.server`

* `init(options)` — Creates or finds `DataSystemProfileSync` in `ReplicatedStorage`, loads profiles for current and joining players, starts auto-saves and `PlayerRemoving` / `BindToClose` hooks, and accepts `{ kickOnLoadError = boolean }`.
* `loadProfile(player, kickOnError)` — Loads saved data via `GetAsync`, reconciles with `Config.DefaultProfile`, validates profile shape, caches the profile, and replicates it to the player.
* `saveProfile(player)` — Validates the profile and saves via `UpdateAsync` if the initial load succeeded (`loaded[userId] == true`).
* `getProfile(player)` — Returns the active server profile table for `player`.
* `updateProfile(player, mutator)` — Runs `mutator(profile)`, kicks on mutator errors or invalid profile states, and replicates valid updates.
* `flagTampering(player, reason)` — Sets `loaded[userId] = false` to prevent saving compromised session state and kicks `player`.
* `removeProfile(player)` — Saves the player's profile and clears server-side session entries.
* `setOnProfileUpdated(callback)` — Sets an optional `(player, profile) -> ()` callback run on load and profile updates.

### `DataSystem.client`

* `init()` — Connects to `DataSystemProfileSync.OnClientEvent` and applies incoming profile snapshots via `setProfile`.
* `getProfile()` — Returns the local client's cached profile table.
* `setProfile(newProfile)` — Reconciles `newProfile` against `Config.DefaultProfile`, updates the local cache, and notifies `onProfileChanged` listeners.
* `onProfileChanged(callback)` — Registers a `(profile) -> ()` listener invoked whenever the client profile is set or updated.

## Notes

* **Server Authority:** Always validate currency changes, unlocks, and actions on the server. Local edits to `Client.getProfile()` or `Client.setProfile()` only affect that client's memory and UI.
* **Testing:** Keep test scripts and forced-kick checks separate from production scripts before publishing.
