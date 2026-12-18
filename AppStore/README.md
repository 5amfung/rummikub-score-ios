# Tile Score 1.0 for the US App Store

Start with the [screenshot overview](overview.png) and [listing copy](en-US/listing.md). Paste the text under each heading into the matching field. Use **English (U.S.)**. I recommend **Utilities** as the primary category because the app keeps score for a physical game. Apple omits What's New for a [first release](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/).

## Media

Upload each folder's numbered PNGs in order. The [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) list the accepted sizes for each display. Apple scales the 13-inch iPad screenshots for smaller iPads.

| Asset | Destination | Format |
| --- | --- | --- |
| [iPhone](en-US/iPhone/) | iPhone with Dynamic Island, large display | Five 1320 × 2868 PNGs |
| [iPhone Duo](en-US/iPhone-Duo/) | iPhone Duo, inner display | Five 2007 × 2853 PNGs |
| [iPad](en-US/iPad/) | iPad, 13-inch display | Five 2064 × 2752 PNGs |
| [iPad preview](en-US/iPad/preview.mp4) | iPad portrait, 13-inch display | 1200 × 1600, H.264, 30 fps, stereo AAC |
| [iPhone preview](en-US/preview.mp4) | iPhone portrait | 886 × 1920, H.264, 30 fps, stereo AAC |
| [Product page header](en-US/header.png) | Header | 3840 × 1646 PNG |
| [Search results](en-US/search-results.png) | Search Results | 3840 × 2560 PNG |

In App Store Connect, open **Header and Search Results** under **Product Page Information**. Upload each PNG to its [matching slot](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-your-app-store-assets/). Preview both placements in portrait and landscape to check the [art safe areas](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications/).

For both videos, set the [preview](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications/) poster frame to **2 seconds** for the live scoreboard. Each video uses a screen recording from its own device with captions and original music. The [icon](https://developer.apple.com/help/app-store-connect/manage-app-information/add-an-app-icon/) ships in the Xcode build. The archive includes the original 1024 × 1024 PNG for reference.

## Before submission

- Confirm that **Tile Score** is available in App Store Connect. The build uses **co.sfng.tilescore**. Review the descriptive Rummikub reference before publishing. The listing makes no affiliation claim.
- Publish the [support draft](en-US/support.md) at a public page with a way to reach support. Supply that page as the [Support URL](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/). The draft intentionally omits contact details.
- Publish the [privacy policy](en-US/privacy.md) and enter its public URL in App Store Connect. On the launch screen, tap **Privacy Policy** below **New Game**. Check that the offline copy matches the published text. See [App Review Guideline 5.1.1](https://developer.apple.com/app-store/review/guidelines/#privacy).
- Based on the current code, **Data Not Collected** fits the [App Privacy questions](https://developer.apple.com/app-store/app-privacy-details/). Confirm the release build still stores game data locally and includes no third-party collection. The privacy policy distinguishes app storage from [device backups](https://support.apple.com/en-us/108770).
- Paste [review notes](en-US/review-notes.txt) into App Review Information. Complete the account-specific review contact, age rating, pricing, and availability in App Store Connect.

## Rebuild in the repository

Run these commands from the repository root on macOS with Xcode, Python 3, and FFmpeg with libx264. The first command renders the screenshots, header, search results image, and both previews. The second verifies them and writes an upload archive to the path you choose.

```sh
bash AppStore/preview.sh
python3 AppStore/package.py /private/tmp/Tile-Score-en-US.zip
```

Edit the headlines and video captions in `render.swift`. The third screenshot and the Game History scene share a headline. The original captures in `source` use a separate simulator bundle ID and fictional names. Both previews show Game History at 13 seconds. The iPad recordings are in `source/iPad/`. Keep source media out of the upload slots.
