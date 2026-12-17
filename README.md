# Pare

Pare is an iPhone app for clearing out your photo library one photo at a time. Swipe through your photos and decide what stays, what goes and what belongs in an album.

## Features

- **Swipe to sort:** swipe right to keep a photo, left to mark it for deletion, or up to add it to an album. There are buttons for each action, and an undo button.
- **Nothing is deleted by accident:** photos you swipe left go into a queue. Review them in a grid, tap any photo to keep it after all, then delete the rest at once. iOS asks you to confirm, and deleted photos stay in Recently Deleted for 30 days.
- **Albums:** choose an existing album or create a new one for swipe up. The photo also stays in your main library.
- **Sort from an album:** sort your whole library, or just Favorites or one of your albums. Overall progress still counts the whole library.
- **Progress:** a home page in the style of the Photos app shows how much of your library you've sorted, with counts for kept, added to albums and deleted.
- **Picks up where you left off:** decisions are saved on the device, so photos you've already sorted don't come back.
- **Sort order:** newest first, oldest first or random.

## Requirements

- iOS 17 or later
- Xcode 16 or later

## Running it

1. Open `Pare.xcodeproj` in Xcode.
2. Select the **Pare** target, open **Signing & Capabilities** and choose your team. If Xcode says the bundle ID is taken, change `com.placeholder.pare` to something unique.
3. Pick your iPhone as the run destination and press **⌘R**.

The simulator works too, but it only has a few sample photos.

## Privacy

Pare works entirely on your device. It reads your photo library through Apple's Photos framework (PhotoKit) and doesn't upload, share or collect anything. Your sorting progress is stored on the device only.

## Contributing

Branch, commit, pull request and version naming rules are in [CONTRIBUTING.md](CONTRIBUTING.md).

## Project structure

```
Pare/
├── PareApp.swift             App entry point
├── ContentView.swift         Photo access screens, then the home page
├── HomeView.swift            Home page: photo grid, progress and counts
├── SortView.swift            The swiping screen
├── SwipeCard.swift           The draggable photo card and swipe feedback
├── ReviewView.swift          Grid of photos marked for deletion
├── AlbumPickerView.swift     Choose or create the album a swipe up adds to
├── SortFromPickerView.swift  Choose the whole library or an album to sort
├── PhotoLibrary.swift        Photo loading, decisions, undo and saved progress
├── AssetImage.swift          Loads one photo from the library
└── Theme.swift               Colors, type styles and button styles
```
