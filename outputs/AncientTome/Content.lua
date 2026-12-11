local _, Tome = ...

Tome.chapters = {
    {
        tab = "Index", numeral = "I", title = "The opening leaf",
        left = {
            eyebrow = "A COMPANION FOR THE ROAD",
            title = "The Wayfarer's\nGrimoire",
            dedication = "Collected observations, small precautions,\nand things best remembered.",
            quote = "Not all treasures glitter.\nSome wait between the leaves.",
        },
        right = { eyebrow = "THE ORDER OF THESE LEAVES", title = "Contents" },
    },
    {
        tab = "Journey", numeral = "II", title = "On the road",
        left = {
            eyebrow = "CHAPTER II  /  WAYFINDING", title = "Before you depart",
            sections = {
                { "Mend what is worn", "Visit a repair vendor before a long journey. Clear room in your bags and carry food, drink, and the supplies your class uses." },
                { "Choose your return", "Set your hearthstone with an innkeeper near your next stretch of adventuring. A useful return point saves a long walk." },
                { "Read the whole errand", "Check your quest text for places, names, and special items. Keep quest items until you are sure their work is finished." },
            },
        },
        right = {
            eyebrow = "FIELD OBSERVATIONS", title = "The longer road",
            sections = {
                { "Speak to the flight master", "When you reach a settlement, look for its flight master. Discovering routes as you travel makes later journeys easier." },
                { "Mark a safe retreat", "Notice roads, clear ground, and nearby patrols before a fight. An escape route is worth finding before you need it." },
                { "Leave yourself a note", "Record a useful vendor, an unfinished errand, or a place to return to in the blank leaves at the back of this book." },
            },
        },
    },
    {
        tab = "Camp", numeral = "III", title = "Hearth & provisions",
        left = {
            eyebrow = "CHAPTER III  /  PROVISIONS", title = "At the hearth",
            sections = {
                { "Rest and replenish", "Use a quiet stop to replace food and drink, repair equipment, and check the reagents or ammunition your character needs." },
                { "Lighten the pack", "Sell unwanted poor-quality items. Check materials and equipment before selling them; a plain-looking object can still be useful." },
                { "Put things in order", "Store supplies you do not need for the next outing. A little free bag space is often worth more than a forgotten spare weapon." },
            },
        },
        right = {
            eyebrow = "A SMALL RITUAL", title = "Ready for morning",
            checklist = {
                "Equipment repaired",
                "Food and drink replenished",
                "Class supplies checked",
                "Bag space made available",
                "Hearthstone destination considered",
                "Next errand chosen",
            },
            quote = "The well-prepared traveller\nhas room for the unexpected.",
        },
    },
    {
        tab = "Company", numeral = "IV", title = "In good company",
        left = {
            eyebrow = "CHAPTER IV  /  FELLOWSHIP", title = "Before the descent",
            sections = {
                { "Agree on the journey", "Confirm the destination, roles, and any quests people need. Decide how loot will be handled before the first pull." },
                { "Let everyone arrive", "Check that the whole party is present and ready. Ask about unfamiliar encounters while there is time to talk." },
                { "Prepare together", "Repair, bring supplies, and leave bag space. A brief pause at the entrance is easier than a return trip halfway through." },
            },
        },
        right = {
            eyebrow = "NOTES FROM BELOW", title = "Within the dark",
            sections = {
                { "Watch your companions", "Keep an eye on the group's position and resources. Give the tank room to gather enemies and the healer time to recover." },
                { "Mind the wandering foe", "Patrols and nearby enemies can turn a small fight into a large one. Choose your ground and keep a retreat in mind." },
                { "Leave a good memory", "Say when you need a break, share what you know, and thank the party. Good company is worth finding again." },
            },
        },
    },
    {
        tab = "Craft", numeral = "V", title = "The working hand",
        left = {
            eyebrow = "CHAPTER V  /  CRAFT", title = "Tools of the trade",
            sections = {
                { "Visit your trainer", "When your progress slows, check your profession trainer for the next rank and new recipes available to you." },
                { "Carry the right tools", "Look over recipe requirements before leaving town. Some crafts need tools, a workstation, or vendor-bought materials." },
                { "Gather with purpose", "Keep materials for recipes you actually plan to make. Use the bank for a reserve so your travelling bags stay useful." },
            },
        },
        right = {
            eyebrow = "THE CRAFTER'S HABIT", title = "A useful record",
            sections = {
                { "Write the missing piece", "Note the recipe you want to finish and the materials still required. A short list keeps the next visit to town focused." },
                { "Remember the place", "Record a helpful vendor, trainer, or gathering route. Your own discoveries make the most useful guide." },
                { "Leave room to learn", "These pages are a starting point. Use the final chapter for the details that belong to your character's journey." },
            },
        },
    },
    {
        tab = "Notes", numeral = "VI", title = "The unwritten leaves",
        left = { eyebrow = "CHAPTER VI  /  YOUR HAND", title = "Things to remember", note = "left" },
        right = { eyebrow = "A LEAF LEFT FOR YOU", title = "Places to return", note = "right" },
    },
}
