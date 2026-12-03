"""Adds a shopping-ready ingredient list to every recipe in recipes.json.
"caption" means the list comes from the creator's caption; "typical" means the
caption had none, so these are the usual ingredients for that dish."""
import json, sys

C, T = "caption", "typical"
G = "garlic"
L = {
 0: (T, ["200g|block of feta", "400g|cherry tomatoes", "300g|pasta", "200g|prawns", "|fresh basil", G, "|chilli flakes", "|olive oil"]),
 1: (C, ["1|ribeye steak", "|steak seasoning", "20g|butter", "7 cloves|" + G, "400g|pasta", "1|onion", "|chilli flakes", "400ml|double cream", "|Italian herbs", "2 tsp|paprika", "|cheddar"]),
 2: (C, ["1|onion", "2 tbsp|tomato purée", "400g|chicken breast", "140g|chorizo", "500ml|chicken stock", "260g|rice", "3 cloves|" + G, "|smoked paprika", "|garlic granules", "|onion granules", "80g|cheddar"]),
 3: (C, ["550g|chicken mince", "1|onion", "1|red pepper", "|fresh parsley", "4 cloves|" + G, "1 tbsp|sour cream", "|mozzarella", "|flour tortillas", "30g|butter", "1 tsp|paprika", "1 tsp|tomato purée", "|chilli flakes", "100g|Greek yoghurt", "1 tbsp|mayonnaise"]),
 4: (C, ["2|onion", G, "1 lb|beef mince", "|paprika", "|chilli powder", "|garlic powder", "|onion powder", "1 tbsp|tomato purée", "|Worcestershire sauce", "2 tbsp|butter", "3 tbsp|mayonnaise", "2 tbsp|ketchup", "1 tbsp|yellow mustard", "|relish", "|flour tortillas", "|grated cheese", "|fresh parsley"]),
 5: (C, ["4|potatoes", "|olive oil", "|garlic powder", "|onion powder", "|paprika", "|Italian herbs", "1.5 lb|sirloin steak", "|steak seasoning", "2 tbsp|butter", "3 cloves|" + G, "|fresh parsley"]),
 6: (C, ["1 lb|pasta", "1/2 cup|sun-dried tomatoes", "1 lb|chicken breast", "1 tbsp|butter", "1/2|onion", "|chilli flakes", "|smoked paprika", "|oregano", "8 cloves|" + G, "2 cups|double cream", "1 head|broccoli", "2 handfuls|spinach", "170g|parmesan", "225g|mozzarella", "1/2 cup|pesto", "|fresh parsley"]),
 7: (C, ["1|beef brisket", "1|onion", "2|bay leaves", "|fresh rosemary", "1/3 cup|red wine", "1/2 cup|gravy granules", "5|potatoes", "50g|butter", "30ml|milk", "4|carrots", "30ml|honey", "|giant Yorkshire puddings"]),
 8: (C, ["|chicken breast", "|olive oil", "2|lemons", G, "|onion powder", "|garlic powder", "|paprika", "|lemon pepper seasoning", "1 stick|butter", "|wooden skewers"]),
 9: (C, ["1/2|onion", "8 cloves|" + G, "1/2 lb|beef mince", "1/2 lb|Italian sausage", "2 tbsp|tomato purée", "1 carton|beef stock", "1 jar|marinara sauce", "1/2 box|lasagne sheets", "3/4 cup|double cream", "|parmesan", "|mozzarella", "|ricotta", "|fresh parsley", "|Italian herbs"]),
 10: (T, ["1 bag|frozen dumplings", "|soy sauce", "|chilli crisp", "|sesame oil", "|spring onions", "|mozzarella", "|sesame seeds"]),
 11: (C, ["1 lb|salmon fillets", "|garlic butter seasoning", "|smoked paprika", "|fresh parsley", "|olive oil", "|fettuccine", "1|shallot", G, "1 cup|double cream", "|onion powder", "|parmesan", "1|lemon", "1 tbsp|butter", "|chilli flakes"]),
 12: (T, ["500g|beef mince", "1|onion", "1|egg", "|breadcrumbs", "250g|mushrooms", "200ml|double cream", "|beef stock", "6|potatoes", "|butter", G, "|fresh parsley"]),
 13: (C, ["2|chicken breast", "1|pepper", "|peri-peri salt", "|garlic powder", "|peri-peri seasoning", "|peri-peri sauce", "1|garlic baguette", "|parmesan", "|mozzarella", "|dried parsley"]),
 14: (C, ["|chicken tenders", "|onion powder", "|garlic powder", "|paprika", "|cayenne", "|ranch seasoning", "|buttermilk", "2|eggs", "|plain flour", "|cornflour", "|macaroni", "|butter", "|double cream", "1 tin|evaporated milk", "|Monterey Jack", "|cheddar", "|mozzarella", "|hot sauce", "|hot honey"]),
 15: (T, ["500g|beef mince", "8|small tortillas", "|cheese slices", "|burger sauce", "|gherkins", "|lettuce", "1|onion"]),
 16: (C, ["4|chicken breast", "150ml|double cream", "|spinach", "|sun-dried tomatoes", "150ml|chicken stock", "|smoked paprika", G, "|garlic granules", "|onion powder", "1|onion", "1|pepper", "|fresh parsley", "|Italian herbs", "|parmesan", "|chorizo", "1 tbsp|tomato purée", "|potatoes", "|butter", "|milk"]),
 17: (C, ["|mini taco shells", "|beef mince", "|cheese slices", "|gherkins", "|lettuce", "|mayonnaise", "|white vinegar", "|yellow mustard", "|ketchup", "1|onion", "|paprika", "|garlic powder"]),
 18: (C, ["|chicken tenders", "1|red pepper", "1|red onion", "|fajita seasoning", "|BBQ sauce", "|honey", "|cheddar", "|flour tortillas", "|butter", "|fresh parsley", "|olive oil"]),
 19: (C, ["400g|rigatoni", "1|onion", "500g|beef mince", "4 cloves|" + G, "1 tbsp|smoked paprika", "1 tbsp|tomato purée", "1 tin|chopped tomatoes", "150ml|beef stock", "150g|mascarpone", "40g|parmesan", "|fresh parsley"]),
 20: (C, ["300g|beef mince", "2|brioche buns", "1|onion", "2 tsp|honey", "2|potatoes", "4 tbsp|burger sauce", "4|cheese slices", "1 tbsp|butter", "|fresh parsley", "|garlic granules"]),
 21: (C, ["680g|baby potatoes", "1/3 cup|butter", "1 cup|parmesan", "8 cloves|" + G, "|paprika", "|oregano", "|garlic powder", "|olive oil", "8|chicken thighs", "|seasoning salt", "|onion powder", "|Italian herbs", "|cumin", "1|lemon", "2 tbsp|mayonnaise"]),
 22: (T, ["400g|pasta", "500g|beef mince", "6 rashers|bacon", "1|onion", "2 tbsp|tomato purée", "|beef stock", "|milk", "|cheddar", "|gherkins", "|burger sauce"]),
 23: (T, ["300g|beef steak", "1 head|broccoli", "3 packs|ramen noodles", "|soy sauce", "|oyster sauce", "|brown sugar", G, "|ginger", "|cornflour", "|sesame seeds", "|spring onions"]),
 24: (T, ["200g|sushi-grade salmon", "|sushi rice", "|nori sheets", "|rice vinegar", "|mayonnaise", "|sriracha", "1|avocado", "|cucumber", "|sesame seeds", "|soy sauce"]),
 25: (C, ["2 tbsp|olive oil", "1|onion", "|curry powder", "|paprika", "|cumin", "1 lb|lamb mince", "3 tbsp|tomato purée", "1 cup|Greek yoghurt", "4 cloves|" + G, "1|lemon", "4 tbsp|butter", "1 lb|pasta", "|cherry tomatoes", "|feta", "|fresh parsley"]),
 26: (T, ["2|chicken breast", "|fajita seasoning", "1|pepper", "1|red onion", "|cream cheese", "|grated cheese", "|flour tortillas", "|sour cream"]),
 27: (C, ["8|pork sausages", "2|red onion", "1|carrot", "1 tsp|" + G, "|dried thyme", "1 tbsp|brown sugar", "1 tbsp|balsamic vinegar", "1 tbsp|Worcestershire sauce", "400ml|beef stock", "2 tsp|gravy granules", "|potatoes", "|butter", "|milk", "|cheddar"]),
 28: (C, ["|chicken breast", "|butter", "1|shallot", G, "|double cream", "|parmesan", "|fresh parsley", "|chives", "|oregano", "|paprika", "|chilli flakes", "|potatoes", "|milk"]),
 29: (T, ["2|chicken breast", "|cream cheese", "|grated cheese", "|taco seasoning", "|corn tortillas", "|salsa", "|sour cream"]),
 30: (C, ["6|potatoes", "3 tbsp|butter", "|olive oil", "5 cloves|" + G, "|paprika", "|onion granules", "|garlic granules", "|dried parsley", "|all-purpose seasoning", "|chicken breast", "|Cajun seasoning", "|double cream", "|parmesan", "|tenderstem broccoli"]),
 31: (T, ["2|chicken breast", "6 rashers|bacon", "|baby potatoes", "|grated cheese", "|BBQ sauce", "|paprika", "|garlic powder", "|spring onions"]),
 32: (C, ["2|chicken breast", "1|egg", "|breadcrumbs", "|smoked paprika", "|oregano", "|garlic powder", "|spray oil", "2|potatoes", "|Greek yoghurt", "|hot sauce"]),
 33: (C, ["400g|rigatoni", "|tomato purée", "|double cream", "|chilli flakes", "1|shallot", G, "2|chicken breast", "|breadcrumbs", "2|eggs", "|parmesan", "|tenderstem broccoli", "|focaccia"]),
 34: (T, ["350g|spaghetti", "500g|passata", "3 tbsp|tomato purée", "4 cloves|" + G, "|chilli flakes", "|olive oil", "|vegetable stock"]),
 35: (C, ["2|chicken breast", "|garlic granules", "|smoked paprika", "|onion granules", "1|egg", "30g|cornflakes", "2|flour tortillas", "|lettuce", "2|cheese slices", "|light mayonnaise", "|ketchup", "|gherkins"]),
 36: (T, ["200g|rice noodles", "2 tbsp|red curry paste", "1 tin|coconut milk", "|chicken breast", "1|pepper", "|soy sauce", "|fish sauce", "1|lime", "|fresh coriander"]),
 37: (C, ["500g|beef mince", "1|onion", "1|red pepper", "1|yellow pepper", "2 cloves|" + G, "2 tbsp|tomato purée", "2 cups|mozzarella", "|smoked paprika", "|garlic powder", "|oregano", "|cayenne", "|dried thyme", "3 cups|plain flour", "1 tbsp|baking powder", "1 tbsp|sugar", "1 cup|milk"]),
 38: (C, ["5 rashers|bacon", "2 cloves|" + G, "2 cups|rigatoni", "2 cups|double cream", "1.5 cups|chicken stock", "|chilli flakes", "2 cups|broccoli", "1/4 cup|parmesan"]),
 39: (T, ["2|chicken breast", "4 cloves|" + G, "|double cream", "|parmesan", "|flour tortillas", "|lettuce", "|grated cheese"]),
 40: (T, ["300g|rigatoni", "1|shallot", "2 cloves|" + G, "2 tbsp|tomato purée", "|chilli flakes", "150ml|double cream", "|parmesan", "|butter", "|fresh basil"]),
 41: (C, ["30ml|olive oil", "2 tsp|" + G, "|chicken seasoning", "|mixed herbs", "|paprika", "|soy sauce", "4|chicken thighs", "300g|potatoes", "200g|green beans"]),
 42: (C, ["|chicken tenders", "1/2 cup|buttermilk", "1/4 cup|hot sauce", "|garlic powder", "|onion powder", "|paprika", "1 cup|plain flour", "|cornflour", "|macaroni", "|butter", G, "1 cup|double cream", "115g|cream cheese", "1 tin|evaporated milk", "225g|cheddar", "225g|Colby Jack", "|BBQ sauce", "|honey"]),
 43: (C, ["250g|chicken breast", "|smoked paprika", "|garlic granules", "1|red onion", G, "200ml|chicken stock", "60g|BBQ sauce", "|Worcestershire sauce", "500g|potatoes", "|butter", "80ml|milk", "2 rashers|bacon", "|cheddar"]),
 44: (C, ["3 lb|chicken thighs", "|garlic salt", "1/4 cup|cornflour", "|vegetable oil", "1/2 cup|honey", "1/4 cup|soy sauce", "1 tbsp|ginger", G, "|sesame seeds", "|spring onions", "|rice"]),
 45: (C, ["1 lb|chicken breast", "|olive oil", "1 tbsp|butter", "1|onion", "3 cloves|" + G, "1 cup|double cream", "1 cup|chicken stock", "|Italian herbs", "50g|parmesan", "450g|gnocchi", "60g|spinach", "|chilli flakes", "1|lemon"]),
 46: (C, ["500g|beef mince", "|flour tortillas", "|mozzarella", "|Maggi seasoning", "|paprika", "|garlic granules", "|all-purpose seasoning", "|fajita seasoning", "|chilli flakes", "|passata", "|fresh parsley", "|oregano", "|tomato purée", "|ketchup", "|sriracha"]),
 47: (C, ["1 lb|beef mince", "1|onion", "4 cloves|" + G, "|chilli powder", "|cumin", "|chipotle powder", "|garlic powder", "|onion powder", "|paprika", "1 tbsp|tomato purée", "1 tin|chipotles in adobo", "|flour tortillas", "|mozzarella", "2 tbsp|mayonnaise", "2 tbsp|sour cream", "2|lime", "|fresh coriander"]),
 48: (T, ["2 tins|butter beans", "1/2 jar|sun-dried tomatoes", "1|onion", "3 cloves|" + G, "150ml|double cream", "|spinach", "|parmesan", "|crusty bread"]),
 49: (C, ["225g|pasta", "2 tbsp|olive oil", "2 cloves|" + G, "|fresh basil", "2 tbsp|tomato purée", "|chilli flakes", "1/4 cup|double cream", "1 tbsp|butter"]),
 50: (C, ["5|chicken thighs", "2cm|ginger", "5 cloves|" + G, "|chilli flakes", "|Italian herbs", "|onion powder", "1 tbsp|honey", "|olive oil", "2|lemons", "300g|green beans", "40g|butter", "600g|sweet potatoes", "3 tbsp|milk"]),
 51: (C, ["|olive oil", "1|onion", "2 tsp|" + G, "500g|beef mince", "750g|pasta sauce", "2 cups|chicken stock", "1 cup|ricotta", "100g|cottage cheese", "|Italian herbs", "170g|lasagne sheets", "1 cup|mozzarella", "|fresh basil", "|parmesan"]),
 52: (T, ["500g|beef mince", "|taco seasoning", "|corn tortillas", "|grated cheese", "3|tomatoes", "1|red onion", "|fresh coriander", "2|lime", "|sour cream", G]),
 53: (C, ["1 pack|chicken strips", "5|potatoes", "40g|cream cheese", "50g|parmesan", "|mozzarella", "120ml|milk", "|olive oil", "|paprika", "|mixed herbs", "|garlic powder", G, "|onion powder"]),
 54: (C, ["|chicken breast", "1|pepper", "1|onion", "3 cloves|" + G, "|BBQ sauce", "|onion powder", "|garlic powder", "|smoked paprika", "|oregano", "|chicken stock", "|cream cheese", "|cheddar", "|baby potatoes", "|olive oil"]),
 55: (C, ["600g|chicken thighs", "2 tbsp|taco seasoning", "1/2|red onion", "3 cloves|" + G, "115g|chorizo", "70g|sun-dried tomatoes", "60g|spinach", "|fresh basil", "200ml|cooking cream", "80ml|chicken stock", "700g|potatoes", "|Italian herbs", "|olive oil"]),
 56: (C, ["1 lb|beef mince", "1/2|onion", "|garlic powder", "|onion powder", "|chilli powder", "|oregano", "|cumin", "|ground coriander", "|paprika", "|chipotle powder", "|beef stock", "2 tbsp|tomato purée", "1/2 cup|mozzarella", "1/2 cup|Monterey Jack", "|flour tortillas", "1|avocado", "2 tbsp|mayonnaise", "4 cloves|" + G, "|fresh coriander", "1|lime"]),
 57: (C, ["500g|beef mince", "1|onion", "|paprika", "|garlic powder", "1 tbsp|tomato purée", "|fresh parsley", "|flour tortillas", "|mozzarella", "|wooden skewers", "30g|butter", "|chilli flakes", "3 tbsp|Greek yoghurt"]),
 58: (T, ["500g|chicken thighs", "|Greek yoghurt", "|paprika", "|cumin", G, "1|lemon", "|flatbreads", "|lettuce", "|tomatoes", "1|red onion", "|garlic sauce"]),
 59: (T, ["1|ribeye steak", "300g|pasta", "3 cloves|" + G, "200ml|double cream", "|parmesan", "|butter", "|spinach", "|chilli flakes"]),
 60: (T, ["4|chicken thighs", "|peri-peri sauce", "4|brioche buns", "|lettuce", "|cheese slices", "|mayonnaise", "|halloumi"]),
 61: (C, ["|olive oil", "1|onion", "1|green pepper", "1.5 lb|beef mince", "|sazón seasoning", "|cumin", "|oregano", "|paprika", "1|bay leaves", "2 tbsp|tomato purée", "3 cloves|" + G, "1 cup|green olives", "|vegetable stock", "|rice"]),
 62: (T, ["2|chicken breast", "1 head|broccoli", "8|lasagne sheets", "300ml|double cream", "500ml|chicken stock", "|parmesan", "|mozzarella", G, "1|onion"]),
 63: (T, ["500g|beef mince", "|rice", "|lettuce", "|cheddar", "|gherkins", "|tomatoes", "1|onion", "|burger sauce"]),
 64: (C, ["450g|potatoes", "|vegetable oil", "1|onion", "1/2|courgette", "1|carrot", "500g|beef mince", G, "1 tin|chopped tomatoes", "2 tbsp|tomato purée", "|beef stock", "|Worcestershire sauce", "|mixed herbs", "|cheddar", "|mozzarella"]),
 65: (T, ["200g|noodles", "3 tbsp|peanut butter", "|soy sauce", "1|lime", "|honey", "|sriracha", G, "|spring onions", "|peanuts", "|sesame oil"]),
 66: (C, ["4|potatoes", "20 oz|strip steak", "3 tbsp|avocado oil", "12 tbsp|butter", "1|shallot", "6 cloves|" + G, "|smoked paprika", "|onion powder", "|garlic powder", "1|lemon", "1 tbsp|Dijon mustard", "|fresh parsley", "|chives", "|chilli flakes", "|dried thyme", "1/2 cup|cheddar"]),
 67: (C, ["1|baking potato", "|butter", "|mozzarella", "|pork sausages", "1 tin|baked beans"]),
 68: (C, ["1|flour tortillas", "3 tbsp|passata", "50g|mozzarella", "|pepperoni", "2 tsp|honey", "|chilli flakes", "|oregano", "1 tsp|butter"]),
 69: (C, ["4|chicken thighs", "|olive oil", "|garam masala", "|turmeric", "|garlic powder", "|cumin", "|paprika", "|ground coriander", "1 cup|plain yoghurt", "1|lemon", "2 cloves|" + G, "2 tsp|ginger", "1/2|onion", "2 tbsp|butter", "1 tin|chopped tomatoes", "1 cup|double cream", "|rice"]),
 70: (C, ["|beef strips", G, "|soy sauce", "|cornflour", "4 tbsp|ketchup", "3 tbsp|sweet chilli sauce", "1.5 tbsp|honey", "1 tbsp|rice vinegar", "1 tbsp|dark soy sauce", "|ginger", "1|pepper", "1|onion", "|sesame seeds", "|spring onions"]),
 71: (T, ["250g|egg noodles", "2|chicken breast", "1|pepper", "1|carrot", "|beansprouts", "|soy sauce", "|oyster sauce", "|sesame oil", G, "|ginger", "|spring onions"]),
 72: (C, ["500g|orzo", "300g|chorizo", "1|onion", "4 cloves|" + G, "2 tbsp|tomato purée", "2 tsp|smoked paprika", "|garlic powder", "|Italian herbs", "800ml|chicken stock", "150ml|double cream", "50g|parmesan", "3 tbsp|hot honey", "|chilli flakes"]),
 73: (C, ["1|chuck roast", "1/4 cup|pepperoncini juice", "1 packet|au jus mix", "1 packet|ranch seasoning", "1 stick|butter", "|rice"]),
 74: (T, ["|giant Yorkshire puddings", "|potatoes", "|butter", "|milk", "1 box|stuffing mix", "|pigs in blankets", "|honey", "|gravy granules"]),
 75: (C, ["2|chicken breast", "3/4 cup|orzo", "1 tbsp|tomato purée", "115ml|double cream", "|spinach", "1/4|onion", "1/2 cup|chicken stock", "|paprika", "|parmesan"]),
 76: (C, ["1 bag|frozen dumplings", "|soy sauce", "|sour cream", "|sweet chilli sauce"]),
 77: (C, ["6|chicken thighs", "|smoked paprika", "|garlic powder", "|Italian herbs", "|olive oil", "3 cloves|" + G, "1 tbsp|tomato purée", "300ml|chicken stock", "100g|crème fraîche", "2 handfuls|kale", "|fresh parsley", "40g|parmesan"]),
}

AISLES = [
 ("Meat & fish", ["chicken", "beef", "steak", "brisket", "lamb", "sausage", "chorizo", "bacon", "prawn", "salmon", "pepperoni", "roast", "pigs in blankets", "mince"]),
 ("Bakery", ["bun", "baguette", "bread", "tortilla", "taco shell", "flatbread", "focaccia", "yorkshire", "wrap"]),
 ("Fridge", ["butter", "cream", "milk", "cheese", "cheddar", "mozzarella", "parmesan", "feta", "ricotta", "mascarpone", "yoghurt", "egg", "jack", "halloumi", "crème", "buttermilk", "pesto", "gnocchi"]),
 ("Fruit & veg", ["onion", "garlic", "shallot", "pepper", "tomato", "potato", "carrot", "broccoli", "spinach", "kale", "lettuce", "mushroom", "lemon", "lime", "avocado", "cucumber", "courgette", "green beans", "beansprouts", "ginger", "fresh", "chives", "spring onions", "rosemary"]),
 ("Pasta, rice & noodles", ["pasta", "rigatoni", "spaghetti", "fettuccine", "macaroni", "lasagne", "orzo", "rice", "noodles", "ramen"]),
 ("Frozen", ["frozen"]),
 ("Tins, jars & sauces", ["tin", "passata", "purée", "sauce", "mayonnaise", "ketchup", "mustard", "relish", "gherkin", "olives", "sun-dried", "chipotles", "stock", "gravy", "vinegar", "honey", "soy", "curry paste", "coconut", "peanut butter", "sriracha", "salsa", "maggi", "juice", "wine", "beans", "chilli crisp", "oil", "nori"]),
 ("Herbs, spices & baking", ["powder", "paprika", "seasoning", "salt", "herbs", "oregano", "thyme", "cumin", "cayenne", "turmeric", "garam", "coriander", "flakes", "granules", "bay", "parsley", "flour", "cornflour", "sugar", "breadcrumbs", "cornflakes", "sesame", "mix", "sazón", "peanuts", "baking"]),
]
ORDER = [a for a, _ in AISLES] + ["Other"]

RENAME = {"egg": "eggs", "lemon": "lemons", "carrot": "carrots", "lime": "limes", "block of feta": "feta",
          "light mayonnaise": "mayonnaise", "pepper": "peppers", "red pepper": "red peppers", "yellow pepper": "yellow peppers",
          "green pepper": "green peppers", "red onion": "red onions", "onion": "onions", "shallot": "shallots",
          "avocado": "avocados", "tomatoes": "tomatoes", "bay leaves": "bay leaves"}

def aisle(item):
    s = item.lower()
    # A few names that would otherwise land in the wrong aisle.
    special = {"peppercorn": "Herbs, spices & baking", "bell pepper": "Fruit & veg", "sweet potatoes": "Fruit & veg",
               "garlic butter seasoning": "Herbs, spices & baking", "lemon pepper seasoning": "Herbs, spices & baking",
               "dried parsley": "Herbs, spices & baking", "fresh parsley": "Fruit & veg", "chilli powder": "Herbs, spices & baking",
               "chipotle powder": "Herbs, spices & baking", "garlic powder": "Herbs, spices & baking", "onion powder": "Herbs, spices & baking",
               "garlic granules": "Herbs, spices & baking", "onion granules": "Herbs, spices & baking", "garlic salt": "Herbs, spices & baking",
               "peri-peri salt": "Herbs, spices & baking", "ground coriander": "Herbs, spices & baking", "fresh coriander": "Fruit & veg",
               "butter beans": "Tins, jars & sauces", "peanut butter": "Tins, jars & sauces", "garlic sauce": "Tins, jars & sauces",
               "cream cheese": "Fridge", "olive oil": "Tins, jars & sauces", "giant yorkshire puddings": "Frozen",
               "chicken stock": "Tins, jars & sauces", "beef stock": "Tins, jars & sauces", "vegetable stock": "Tins, jars & sauces",
               "chicken seasoning": "Herbs, spices & baking", "steak seasoning": "Herbs, spices & baking", "stuffing mix": "Herbs, spices & baking",
               "au jus mix": "Herbs, spices & baking", "ranch seasoning": "Herbs, spices & baking", "wooden skewers": "Other",
               "sushi-grade salmon": "Meat & fish", "tomato purée": "Tins, jars & sauces", "sun-dried tomatoes": "Tins, jars & sauces",
               "chopped tomatoes": "Tins, jars & sauces", "pepperoncini juice": "Tins, jars & sauces", "spray oil": "Tins, jars & sauces",
               "gnocchi": "Pasta, rice & noodles", "garlic baguette": "Bakery", "egg noodles": "Pasta, rice & noodles",
               "sweet chilli sauce": "Tins, jars & sauces", "chilli flakes": "Herbs, spices & baking", "hot honey": "Tins, jars & sauces",
               "baked beans": "Tins, jars & sauces", "green peppers": "Fruit & veg", "red peppers": "Fruit & veg", "yellow peppers": "Fruit & veg", "peppers": "Fruit & veg",
               "breadcrumbs": "Herbs, spices & baking", "coconut milk": "Tins, jars & sauces", "avocado oil": "Tins, jars & sauces",
               "pasta sauce": "Tins, jars & sauces", "rice vinegar": "Tins, jars & sauces"}
    if s in special: return special[s]
    for name, words in AISLES:
        if any(w in s for w in words): return name
    return "Other"

path = sys.argv[1]
recipes = json.load(open(path))
assert len(recipes) == len(L) == 78, (len(recipes), len(L))
for i, r in enumerate(recipes):
    src, items = L[i]
    out = []
    for entry in items:
        qty, item = entry.split("|", 1) if "|" in entry else ("", entry)
        item = RENAME.get(item, item)
        out.append({"qty": qty, "item": item, "aisle": aisle(item)})
    r["ingredients"] = out
    r["ingredientsFrom"] = src
json.dump(recipes, open(path, "w"), ensure_ascii=False, indent=1)

from collections import Counter
print(Counter(x["aisle"] for r in recipes for x in r["ingredients"]))
print("Other:", sorted({x["item"] for r in recipes for x in r["ingredients"] if x["aisle"] == "Other"}))
for a in ORDER:
    print(a, ":", ", ".join(sorted({x["item"] for r in recipes for x in r["ingredients"] if x["aisle"] == a})))
print("check names:", [(i, recipes[i]["name"]) for i in (0, 10, 29, 48, 63, 77)])
