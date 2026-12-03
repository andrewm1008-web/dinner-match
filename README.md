# Dinner Match

Swipe through viral TikTok dinner recipes, Tinder-style. Each card plays a short muted clip through TikTok's official embed player; swipe right to save, left to skip, up for tonight.

## iOS app

`ios/DinnerMatch/DinnerMatch.xcodeproj` is a native SwiftUI app: a swipe deck of TikTok recipe clips (played through TikTok's official embed player), a shortlist with a Tonight section, recipe pages with the creator's caption, onboarding, dark mode, adding your own TikTok links, and a Together tab: pair with a partner using a six-character code (no account needed) and see the dinners you both saved, plus a shopping list you share. Open it in Xcode, pick a simulator, and press Run.

### Switching on pairing

Pairing syncs through a free [Supabase](https://supabase.com) project:

1. Create a project, open **SQL Editor → New query**, paste in `ios/DinnerMatch/backend/schema.sql`, and run it.
2. From **Project Settings → API**, copy the Project URL and the anon (publishable) key into `Backend.projectURL` and `Backend.anonKey` at the top of `ios/DinnerMatch/DinnerMatch/Partner.swift`.

To test without Supabase, run `python3 ios/DinnerMatch/backend/standin.py` and point a Debug build in the simulator at it:
`xcrun simctl spawn booted defaults write com.andrewm1008.DinnerMatch backendURL http://localhost:8787`

## Recipes

`recipes.json` lists 78 viral TikTok dinner recipes with their captions and play counts, read from each video's public page. Both the website and the app use it.
