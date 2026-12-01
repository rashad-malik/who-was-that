-- Every piece of text the player can see lives here.
local _, ns = ...

local L = {}
ns.L = L

L.ADDON_TITLE = "Who Was That"
L.CHAT_PREFIX = "Who Was That:"

-- Slash commands
L.HELP_HEADER = "Commands:"
L.HELP_TOGGLE = "/wwt  open or close the window"
L.HELP_CARD = "/wwt card  show or hide the target card"
L.HELP_CHECK = "/wwt check  run a quick check of the game and your saved data"
L.HELP_HELP = "/wwt help  show this list"
L.NOT_YET = "That part isn't ready yet. It's coming in a later update."

-- Main window
L.CLOSE = "Close"
L.TAB_LOG = "Log %s"
L.FILTER_ALL = "Everyone"
L.FILTER_GROUP = "Grouped"
L.FILTER_TARGET = "Targeted"
L.FILTER_WHISPER = "Whispered"
L.FILTER_STARRED = "Starred"
L.PLAYERS_SHOWN = "%s players"
L.EMPTY_LOG = "Nobody here yet. Players you group with will show up here."
L.EMPTY_FILTER = "Nobody matches this filter."
L.SAVE_NOW = "Save now"
L.SAVE_NOW_TIP = "Reloads your interface so the game writes your data to disk now. WoW only saves addon data when you log out or reload, so if the game crashes, anything recorded since then is lost."

-- Players
L.TODAY = "Today"
L.YESTERDAY = "Yesterday"
L.SOURCE_GROUP = "Grouped"
L.SOURCE_RAID = "Raid"
L.SOURCE_TARGET = "Targeted"
L.SOURCE_WHISPER = "Whispered"
L.NO_GUILD = "no guild"
L.LEVEL = "Level %d"
L.AS_OF = "As of %s"
L.PREVIOUSLY = "Previously: %s"
L.SEEN = "Seen"
L.GUID = "GUID"

-- Saved data
L.DATA_FROM_NEWER_VERSION = "Your saved data comes from a newer version of Who Was That. Nothing will be recorded until you update, so your data stays safe."

-- Recording state
L.RECORDING_ACTIVE = "Recording"
L.PAUSED_BATTLEGROUND = "Paused in battlegrounds. The game doesn't let addons see who players are here. Recording starts again when you leave."
L.PAUSED_RESTRICTED = "Paused. The game is limiting what addons can see right now (%s). Recording starts again when it stops."
L.PAUSED_SECRET = "Paused. The game is hiding who players are here. Recording starts again when you move somewhere else."
L.PAUSED_NEWER_DATA = "Paused, because your saved data comes from a newer version of Who Was That."

-- /wwt check
L.CHECK_TITLE = "Check (version %s)"
L.DEV_VERSION = "development copy"
L.CHECK_GAME = "Game: interface %s, build %s (%s)"
L.CHECK_FEATURES = "Game features: %d of %d found"
L.CHECK_FEATURES_ALL = "Everything Who Was That uses is there."
L.CHECK_MISSING = "Missing: %s"
L.CHECK_EVENTS_UNKNOWN = "Events can't be checked on this game version."
L.CHECK_UI_PARTS = "Optional parts: %s"
L.CHECK_RECORDING = "Recording: %s"
L.CHECK_BATTLEGROUND = "In a battleground: %s"
L.CHECK_RESTRICTIONS = "Game limits: %s"
L.CHECK_RESTRICTIONS_NONE = "Game limits: can't be checked on this game version"
L.CHECK_NAMES = "Name test (surnames shown: %s)"
L.CHECK_NAMES_UNIT = "  %s:"
L.CHECK_NO_UNIT = "  %s: nobody there"
L.CHECK_WOULD_STORE = "    We'd save: %s"
L.CHECK_LINK_FORM = "    Link form: %s"
L.CHECK_GUIDS = "GUID test"
L.CHECK_GUID_LINE = "  %s: %s"
L.CHECK_GUID_SECRET = "hidden by the game"
L.CHECK_DATA = "Saved data: %d players, %d starred, oldest %s, about %s"
L.CHECK_NOTHING = "none"
L.CHECK_HIDDEN = "(hidden by the game)"
L.CHECK_EMPTY = "(empty)"
L.CHECK_NOT_FOUND = "not found"
L.YES = "yes"
L.NO = "no"
L.ON = "on"
L.OFF = "off"
L.UNKNOWN = "unknown"
