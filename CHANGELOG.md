# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Fixed
- When your list cannot be saved, for example because the disk is full, the panel now says so
- Opening a new version while the old one still runs quits the old one first. Before, both saved over each other's list
- History shows the year for items from another year

## [0.4.1]

### Fixed
- Checking off a row while you rename another row saves the rename
- Adding an item to a long list scrolls all the way to the new text field, and a blank row you never typed in is dropped when you switch away
- Closing the panel while Clear all? is showing now makes Clear ask again the next time
- Closing the panel with the shortcut or Escape gives the keyboard back to the app you were typing in

## [0.4.0]

### Added
- Press Control-Option-D to open or close the panel from any app

### Changed
- README explains that pressing Escape while renaming saves the item, the same as Return

### Fixed
- Open at login now opens Login Items in System Settings when the system needs you to approve it
- Clear in History also removes an item you checked a moment ago
- Double clicking Clear in History no longer deletes everything, it only asks
- Clicking between the plus and the word Add now adds an item
- Command-comma no longer opens an empty Settings window
- A checked item still moves to History if the Mac clock is set back while the app is running
- Checking an item after the Mac clock is set back still gives the undo time, and finished items stay in History
- Double clicking the arrow in History puts back only that item, not the next one too
- An items file that cannot be read is kept as items.json.bak instead of being overwritten
- If items.json is a link to a file that does not exist yet, saving creates that file instead of replacing the link
- Open at login no longer switches itself off while waiting for approval, and shows its real state when the panel opens
- A rename in progress is saved when you switch rows, add an item, or open History
- Pasting several lines into an item keeps it on one line, so History no longer hides all but the first
- An item checked off right before quitting still moves to History when you reopen the app
- An item checked off right before quitting only waits out the rest of its undo time after you reopen the app
- Adding an item to a long list scrolls the new row into view
- Turning on Open at login takes you to Login Items when the system needs your approval, even if the first attempt reports an error
- A rename in progress is also saved when you check off that row or quit the app
- A new item you are still typing is saved when the panel closes, instead of being removed
- An item checked off before the Mac's clock was set back still moves to History after its undo time
- Items saved by an older version with pasted lines are joined into one line when the list loads, and blank names are removed
- If items.json is a link to a file in another folder, saving updates that file instead of replacing the link
- If items.json is a link to a damaged file, its contents are kept as items.json.bak and the link stays in place
- The release build now includes Intel Macs that run macOS 26, not only Macs with Apple silicon
- VoiceOver can rename an item from its Actions menu, which only a double click could do before

## [0.3.0]

### Added
- An app icon
- Command-N adds a new item

### Changed
- Clear in History asks for a second click before deleting everything
- New README with a 60fps demo animation and screenshots of the list and History

## [0.2.0]

### Added
- The menu bar icon shows how many items are left to do
- An Open at login switch in the panel

## [0.1.0]

### Added
- Menu bar checklist panel with Liquid Glass rows
- Check and uncheck items
- Double click to rename, empty names remove the item
- Drag to reorder, right click to delete
- Checked items stay for 5 seconds so you can undo, then move to History
- History view with the finish date, restore, and clear
- Panel height follows the list and rows animate
- Automatic saving to a JSON file
- Unit tests for the store
- CI, CodeQL, and release workflows

[Unreleased]: https://github.com/zuromu/dropdone/compare/v0.4.1...HEAD
[0.4.1]: https://github.com/zuromu/dropdone/releases/tag/v0.4.1
[0.4.0]: https://github.com/zuromu/dropdone/releases/tag/v0.4.0
[0.3.0]: https://github.com/zuromu/dropdone/releases/tag/v0.3.0
[0.2.0]: https://github.com/zuromu/dropdone/releases/tag/v0.2.0
[0.1.0]: https://github.com/zuromu/dropdone/releases/tag/v0.1.0
