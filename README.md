# Vortex-Data-System

A modular player data system for **Vortex** built around a `Config` / `Server` / `Client` / `GuiCreator` architecture with `DataStoreService` persistence, customizable profile templates, server-side validation and kick guards, an admin-only live data inspector UI, and `RemoteEvent` replication for reactive UI.

## Features

- **Runtime-Aware Entry Point:** Uses `RunService:IsServer()` to expose `DataSystem.server` on the server and `DataSystem.client` (plus `DataSystem.Gui_Manager`) on the client, alongside shared `config`.
- **Customizable Templates & Reconciliation:** Define your own `defaultProfile` right inside `DataSystem.server.init({ defaultProfile = ... })`. Centralizes deep-copy helpers, recursive table reconciliation, and dynamic template-driven validation (`validateAgainstTemplate`).
- **Persistent Server Storage:** Loads and saves profiles via `DataStoreService` (`GetAsync` / `UpdateAsync`), with periodic auto-saves, `PlayerRemoving` cleanup, and `BindToClose` shutdown saves.
- **Load-Failure, Validation & Tamper Guards:** Skips saving when initial profile loads fail so temporary store errors don't overwrite data, validates profile shapes against the active template, and kicks players on invalid states, mutator errors, or `flagTampering`.
- **Admin-Only Server Data Inspector (`GuiCreator`):** Pass an `adminIds` list into `DataSystem.server.init({ adminIds = ... })`. Authorized staff automatically receive a toggleable UI (`F4` or top-right button) to inspect every online player's live profile data via a server-verified `RemoteFunction` (`DataSystemAdminInspect`), while unauthorized requests are blocked and kicked.
- **Client Replication & UI Reactivity:** Syncs reconciled profile snapshots over a `RemoteEvent` (`DataSystemProfileSync`) and runs `onProfileChanged` listeners so UI elements like `CoinsLabel` update automatically.

## Repository Layout

```text
Vortex-Data-System/
├── README.md
├── UPDATE.md
└── DataSystem/
    ├── init.lua        # Main entry module (config + server or client / Gui_Manager)
    ├── Config.lua      # StoreName, KeyPrefix, RemoteName, AdminRemoteName, SaveInterval, DefaultProfile, deepCopy, reconcile, validateAgainstTemplate
    ├── Server.lua      # DataStore persistence, template setup, admin allowlist, validation, kick/tamper handling, and remotes
    ├── Client.lua      # Local cached profile, reconciliation, onProfileChanged listeners, and automatic GuiCreator setup
    └── GuiCreator.lua  # Admin-only server data inspector UI (F4 toggle + live player snapshot viewer)
```

## Setup

1. Place `DataSystem` (with `Config`, `Server`, `Client`, and `GuiCreator` children) in `ReplicatedStorage` so both the server and client can require it.
2. Initialize `DataSystem.server` from a server script in `ServerScriptService` with your optional `adminIds` allowlist and custom `defaultProfile` template.
3. Initialize `DataSystem.client` from a client script in `StarterPlayerScripts` (this automatically sets up profile replication and initializes `GuiCreator` for authorized admins).

## Usage

### Server Initialization (`ServerScriptService`)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataSystem = require(ReplicatedStorage:WaitForChild("DataSystem"))

DataSystem.server.init({
	kickOnLoadError = false,

	-- UserIds allowed to open the in-game Server Data Inspector UI
	adminIds = {
		12345678,
	},

	-- Customizable data template applied at server startup
	defaultProfile = {
		Cash = 500,
		StormPoints = 0,
		UnlockedVehicles = { "StarterTruck" },
		Settings = {
			RadarAudio = true,
			CameraShake = true,
		},
	},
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
local screenGui = playerGui:WaitForChild("ScreenGui", 10)
local coinsLabel = screenGui and screenGui:WaitForChild("CoinsLabel", 10)

local function renderCoins(profile)
	if not coinsLabel then
		return
	end
	if type(profile) == "table" and type(profile.Cash) == "number" then
		coinsLabel.Text = "Coins: " .. tostring(profile.Cash)
	end
end

renderCoins(Client.getProfile())
Client.onProfileChanged(renderCoins)
```

## API Reference

### `DataSystem.config`

- `setDefaultProfile(customTemplate)` — Replaces `Config.DefaultProfile` with a deep copy of `customTemplate`.
- `deepCopy(value)` — Recursively copies tables and primitive values.
- `reconcile(template, current)` — Fills missing keys in `current` using `template` defaults without overwriting existing saved values.
- `validateAgainstTemplate(template, data)` — Validates that `data` matches the key structure and value types defined in `template`.

### `DataSystem.server`

- `init(options)` — Creates or finds `DataSystemProfileSync` and `DataSystemAdminInspect` in `ReplicatedStorage`, applies `options.defaultProfile` and `options.adminIds`, loads profiles for current and joining players, and starts auto-save / `PlayerRemoving` / `BindToClose` loops. Accepts `{ kickOnLoadError = boolean, adminIds = { number }, defaultProfile = table }`.
- `loadProfile(player, kickOnError)` — Loads saved data via `GetAsync`, reconciles with `Config.DefaultProfile`, validates profile shape, caches the profile, and replicates it to the player.
- `saveProfile(player)` — Validates the profile and saves via `UpdateAsync` if the initial load succeeded (`loaded[userId] == true`).
- `getProfile(player)` — Returns the active server profile table for `player`.
- `getAllProfilesSnapshot()` — Returns a deep-copied snapshot of all currently connected players and their profile states.
- `updateProfile(player, mutator)` — Runs `mutator(profile)`, kicks on mutator errors or invalid profile states, and replicates valid updates.
- `flagTampering(player, reason)` — Sets `loaded[userId] = false` to prevent saving compromised session state and kicks `player`.
- `removeProfile(player)` — Saves the player's profile and clears server-side session entries.
- `setOnProfileUpdated(callback)` — Sets an optional `(player, profile) -> ()` callback run on load and profile updates.
- `isAdmin(player)` — Returns `true` if `player.UserId` is in the server's `adminIds` allowlist.
- `setAdminIds(idList)` — Replaces the server's authorized admin `UserId` list.
- `addAdminId(userId)` — Adds a single `UserId` to the server's authorized admin allowlist.

### `DataSystem.client`

- `init()` — Connects to `DataSystemProfileSync.OnClientEvent`, applies incoming profile snapshots via `setProfile`, and initializes `GuiCreator` for authorized admins.
- `getProfile()` — Returns the local client's cached profile table.
- `setProfile(newProfile)` — Reconciles `newProfile` against `Config.DefaultProfile`, updates the local cache, and notifies `onProfileChanged` listeners.
- `onProfileChanged(callback)` — Registers a `(profile) -> ()` listener invoked whenever the client profile is set or updated.

### `DataSystem.Gui_Manager` (`GuiCreator`)

- `init()` — Verifies server-side admin access via `DataSystemAdminInspect` (`"CheckAccess"`) and builds the `VortexAdminDataInspector` `ScreenGui` (`F4` or top-right button) if authorized.
- `toggle()` — Toggles visibility of the admin inspector window and refreshes the live player snapshot when opened.

## Notes

- **Server Authority:** Always validate currency changes, unlocks, and actions on the server. Local edits to `Client.getProfile()` or `Client.setProfile()` only affect that client's memory and UI.
- **Admin Inspector Security:** Non-admin clients never build the inspector UI, and any unauthorized calls to `DataSystemAdminInspect` trigger `Server.flagTampering` and kick the requesting player.
- **Testing:** Keep test scripts and forced-kick checks separate from production scripts before publishing.
