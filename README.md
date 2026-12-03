# Dinner Match

Swipe through viral TikTok dinner recipes, Tinder-style. Each card plays a short muted clip through TikTok's official embed player; swipe right to save, left to skip, up for tonight.

## iOS app

`ios/DinnerMatch/DinnerMatch.xcodeproj` is a native SwiftUI app: a swipe deck of TikTok recipe clips (played through TikTok's official embed player), a shortlist with a Tonight section, recipe pages with the creator's caption, onboarding, dark mode, adding your own TikTok links, a dinner decider for when you can’t choose, and a shopping list that gathers the ingredients of the dinners you pick, sorted by aisle. Open it in Xcode, pick a simulator, and press Run.


## Recipes

`recipes.json` lists 78 viral TikTok dinner recipes with their captions and play counts, read from each video's public page. Both the website and the app use it.
