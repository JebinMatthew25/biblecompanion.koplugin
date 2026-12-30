--[[ The texts of the "Today" section (SimpleUI's home screen).

To change them, use Bible Companion → Today → Customise texts: it copies this file to
koreader/settings/biblecompanion/today.lua, where you can edit anything. A part you
leave out (or delete) comes from here. The file may hold only data.

suey's lines: a line is "text" or { "text", mood = "happy" }. Moods: neutral, happy,
cheer, love, party, playful, curious, surprised, shy, sleepy, sad, grumpy.
In a text, {due} {streak} {ref} {when} {days} {song} are filled in; a line whose
value is missing is skipped. Tap suey for the next line that fits the moment. ]]

return {
    critter = "suey", -- any critter of SimpleUI (its own, or yours in settings/simpleui/sui_critters)

    -- the moments, the first that fits is shown first
    christmas = { { "Merry Christmas! A Saviour is born to you.", mood = "party" }, { "Emmanuel: God with us. Today and always.", mood = "love" } },
    good_friday = { { "It is finished. He did it for you.", mood = "shy" }, { "By His wounds we are healed.", mood = "love" } },
    easter = { { "He is risen! He is risen indeed!", mood = "party" }, { "The tomb is empty. Death has lost!", mood = "cheer" } },
    new_year = { { "Happy New Year! His mercies are new this year too.", mood = "party" } },
    on_this_day = { { "A year ago today you wrote on {ref}.", mood = "curious" } },
    back = { { "Welcome back! He never left you.", mood = "shy" }, { "{days} days! I missed you. So does His Word.", mood = "happy" } },
    sunday = { { "It's the Lord's day! What will you sing?", mood = "party" }, { "Sunday! A day to rest in Him.", mood = "happy" } },
    due_one = { { "One verse is waiting for you.", mood = "curious" } },
    due = { { "{due} verses are waiting for you.", mood = "curious" }, { "Let's hide His Word in our hearts: {due} to go.", mood = "playful" } },
    reflected = { { "You wrote on {ref} {when}. Still thinking about it?", mood = "curious" } },
    streak = { { "{streak} days in the Word. Keep walking with Him!", mood = "love" }, { "{streak} days in a row! Faithful in little things.", mood = "cheer" } },
    done = { { "All done today. Well done, good and faithful one!", mood = "cheer" }, { "Done! Now let the Word dwell in you richly.", mood = "love" } },
    morning = { { "Good morning! His mercies are new today.", mood = "happy" }, { "This is the day the Lord has made!", mood = "cheer" } },
    afternoon = { { "Pause a moment. Be still and know He is God.", mood = "neutral" }, { "Cast your cares on Him. He cares for you.", mood = "love" } },
    evening = { { "Good evening! Count His blessings today.", mood = "happy" }, { "In peace I will lie down; You alone keep me safe.", mood = "sleepy" } },
    night = { { "Rest now. He gives His beloved sleep.", mood = "sleepy" }, { "He who keeps you does not slumber.", mood = "sleepy" } },

    -- the buttons
    review = "Review {due}",
    reflect = "Reflect",
    sing = "Sing",

    -- the verse of the day: one of these, a verse you are learning, or one you
    -- reflected on this day in an earlier year; shown from one of your Bibles
    verses = {
        "Genesis 1:1", "Genesis 50:20", "Exodus 14:14", "Numbers 6:24-26", "Deuteronomy 31:6",
        "Joshua 1:9", "1 Samuel 16:7", "2 Chronicles 7:14", "Nehemiah 8:10", "Job 19:25",
        "Psalm 1:1-2", "Psalm 16:11", "Psalm 18:2", "Psalm 19:14", "Psalm 23:1", "Psalm 23:4",
        "Psalm 27:1", "Psalm 32:8", "Psalm 34:8", "Psalm 37:4", "Psalm 37:5", "Psalm 46:1",
        "Psalm 46:10", "Psalm 51:10", "Psalm 55:22", "Psalm 56:3", "Psalm 62:1", "Psalm 73:26",
        "Psalm 84:10", "Psalm 90:12", "Psalm 91:1", "Psalm 91:11", "Psalm 100:4", "Psalm 103:2",
        "Psalm 103:12", "Psalm 118:24", "Psalm 119:11", "Psalm 119:105", "Psalm 121:1-2",
        "Psalm 127:1", "Psalm 139:14", "Psalm 145:18", "Psalm 147:3", "Proverbs 3:5-6",
        "Proverbs 4:23", "Proverbs 16:3", "Proverbs 18:10", "Ecclesiastes 3:1", "Isaiah 9:6",
        "Isaiah 26:3", "Isaiah 40:8", "Isaiah 40:31", "Isaiah 41:10", "Isaiah 43:2", "Isaiah 53:5",
        "Isaiah 55:8", "Jeremiah 29:11", "Jeremiah 31:3", "Jeremiah 33:3", "Lamentations 3:22-23",
        "Micah 6:8", "Habakkuk 3:17-18", "Zephaniah 3:17", "Zechariah 4:6", "Matthew 5:14",
        "Matthew 5:16", "Matthew 6:33", "Matthew 6:34", "Matthew 7:7", "Matthew 11:28",
        "Matthew 28:20", "Mark 10:45", "Mark 11:24", "Luke 1:37", "Luke 6:31", "Luke 19:10",
        "John 1:1", "John 1:12", "John 3:16", "John 8:12", "John 8:32", "John 10:10", "John 11:25",
        "John 13:34", "John 14:6", "John 14:27", "John 15:5", "John 16:33", "Acts 1:8",
        "Romans 5:8", "Romans 8:1", "Romans 8:28", "Romans 8:38-39", "Romans 10:9",
        "Romans 12:2", "Romans 12:12", "Romans 15:13", "1 Corinthians 10:13", "1 Corinthians 13:4",
        "1 Corinthians 16:14", "2 Corinthians 4:16", "2 Corinthians 5:17", "2 Corinthians 12:9",
        "Galatians 2:20", "Galatians 5:22-23", "Galatians 6:9", "Ephesians 2:8-9", "Ephesians 3:20",
        "Ephesians 4:32", "Ephesians 6:10", "Philippians 1:6", "Philippians 4:4", "Philippians 4:6-7",
        "Philippians 4:13", "Philippians 4:19", "Colossians 3:2", "Colossians 3:23",
        "1 Thessalonians 5:16-18", "2 Timothy 1:7", "2 Timothy 3:16", "Hebrews 4:12", "Hebrews 11:1",
        "Hebrews 12:2", "Hebrews 13:5", "Hebrews 13:8", "James 1:5", "James 4:8", "1 Peter 5:7",
        "2 Peter 3:9", "1 John 1:9", "1 John 4:8", "1 John 4:19", "Revelation 3:20", "Revelation 21:4",
    },
}
