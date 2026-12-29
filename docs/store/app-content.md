# App content answers

Answers for Play Console > Policy > App content. Each answer lists its basis in the game. Re-check them if the game ever adds ads, analytics, accounts or online features. Sources for the rules are in [README.md](README.md#play-rules-checked).

## Privacy policy

https://nikhil914.github.io/tide-wars/privacy/

The page is served from the public `nikhil914.github.io` repository, so it stays up if this repository becomes private. Play also wants the policy inside the app: from 1.14.3 it is under Settings > Credits and privacy, as text and as a link to the page.

## Ads

No, my app does not contain ads.

Basis: no ad SDK in the project and no internet permission in the bundle.

## App access

All functionality is available without special access (no login).

Basis: the game has no accounts or sign-in. Later beaches open by playing, which is not an access restriction.

## Content rating (IARC questionnaire)

- Email for the rating certificate: redbrickdev914@gmail.com
- Category: Game
- Violence: cartoon sea animals shove each other off a beach and are swept away by the tide. No weapons, no blood, no injuries. If a question covers cartoon or fantasy violence, answer Yes and pick the mildest, non-realistic option. Answer No to realistic violence, blood and gore.
- Fear / horror: No
- Sexuality / nudity: No
- Language: No
- Controlled substances (drugs, alcohol, tobacco): No
- Gambling or simulated gambling: No. Shells are earned by playing and spent on power levels, with no chance-based rewards or purchases.
- Users can interact or exchange content: No
- Shares user location: No
- Allows purchases of digital goods: No
- Web browser or search engine: No

Expected result (a guess, the questionnaire decides): PEGI 3 or 7, ESRB Everyone.

Basis: `view/tide_view.gd` and `view/critters.gd` for what is shown, `rules/tide_powers.gd` for Shells.

## Target audience and content

- Target age groups: 13-15, 16-17, 18 and over.
- If asked whether the store listing could unintentionally appeal to children: answer **Yes**. Play may then show a "Not designed for children" label on the listing.

Basis: the units are round clay animals in straw hats and crowns, and they are in the screenshots. Google names youthful animation in store graphics as something that can appeal to children, reviews the declared audience, and can reject an app whose listing does not match it. "No" is hard to defend here.

Why 13 and over: the game is about planning several turns ahead, with points budgets, ranks and powers, and nothing in it is made for young children in particular.

The other honest choice is to include under-13 groups. The game has no ads, purchases, data collection or chat, so it is a good fit for the [Families policy](https://support.google.com/googleplay/android-developer/answer/9893335), but it brings extra review. Use it if Google rejects the 13+ answer, or if you want children to play.

## Data safety

- Does your app collect or share any of the required user data types? **No**
- Is all user data encrypted in transit? Not applicable (the game sends nothing).
- Do you provide a way for users to request that their data is deleted? Not applicable. Progress is local only and is deleted by uninstalling or clearing storage.

Basis: the manifest inside the released bundle has no internet permission (`tools/build_release.sh` fails if one appears), Android backup of app data is off, and there is no analytics, ads or crash reporting SDK. Progress and settings are saved in `user://save.json` on the device.

From 1.15.0 the bundle includes Google's in-app updates library, which asks the Play Store app whether a newer version is out. Google [lists](https://developer.android.com/guide/playcore/in-app-updates) what the library collects when used: device metadata, the app version, and the installed modules and asset packs. It is encrypted, not shared with third parties, and deleted after a fixed period. None of it is progress, contact details or an advertising ID. Read that list against the form's data types before sending 1.15.0; if you judge that device metadata counts, declare it as collected, not shared, for app functionality.

Result on the listing: "No data collected" and "No data shared with third parties".

## Government apps

No. The game is not made by or for a government body.

## Financial features

Select "My app doesn't provide any financial features". Every app has to complete this one. Basis: no payments, and Shells cannot be bought or cashed out.

## Health apps

Select "My app doesn't provide any health features". Every app has to complete this one. Basis: no health features and no health or sensor permissions.

## News apps

No, if the console asks. Only news and magazine apps are in scope.

## Advertising ID

No, the app does not use an advertising ID.

Basis: no ads SDK and no `AD_ID` permission in the bundle. The in-app updates library uses only the Play services base and tasks libraries.
