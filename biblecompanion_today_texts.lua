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
    streak = { { "{streak} days in the Word. Keep walking with Him!", mood = "love" }, { "{streak} days in a row! Little by little, His Word takes root.", mood = "cheer" } },
    done = { { "All done today. Thank God for His Word!", mood = "cheer" }, { "Done! Now let the Word dwell in you richly.", mood = "love" } },
    morning = { { "Good morning! His mercies are new today.", mood = "happy" }, { "This is the day the Lord has made!", mood = "cheer" } },
    afternoon = { { "Pause a moment. Be still and know He is God.", mood = "neutral" }, { "Cast your cares on Him. He cares for you.", mood = "love" } },
    evening = { { "Good evening! Count His blessings today.", mood = "happy" }, { "In peace I will lie down; You alone keep me safe.", mood = "sleepy" } },
    night = { { "Rest now. He gives His beloved sleep.", mood = "sleepy" }, { "He who keeps you does not slumber.", mood = "sleepy" } },

    -- what a tap on the bubble does for a line of that moment: review (your cards),
    -- reflection (opens the one it speaks of), sing (a favourite song, or the songbook);
    -- other lines: the next line
    actions = { due = "review", due_one = "review", reflected = "reflection", on_this_day = "reflection", sunday = "sing" },

    -- Tap suey to talk. An exchange: when (any, morning, afternoon, evening, night,
    -- sunday, due, done, streak, back), opener (one is picked), and answers:
    -- { "your answer", delta = mood change, reply = { "suey's reply", mood = … } }.
    talk = {
        { when = "any", opener = { "How was your day with Him?", "How is your heart today?" },
          options = {
            { "Good, He was close", delta = 2, reply = { "Then let's thank Him for it!", mood = "love" } },
            { "Busy, I forgot Him a bit", delta = 1, reply = { "He didn't forget you. Come sit a while.", mood = "shy" } },
            { "Hard, honestly", delta = 1, reply = { "Cast it on Him. He cares for you.", mood = "love" } } } },
        { when = "any", opener = { "What are you thankful for today?" },
          options = {
            { "My family", delta = 2, reply = { "Every good gift is from above!", mood = "happy" } },
            { "His Word", delta = 2, reply = { "Me too. I nap on it every day.", mood = "playful" } },
            { "Can't think of one", delta = 0, reply = { "You woke up, and He loves you. That's two!", mood = "cheer" } } } },
        { when = "any", opener = { "Do you have a favourite verse?" },
          options = {
            { "John 3:16", delta = 2, reply = { "The whole gospel in one verse!", mood = "love" } },
            { "Something in Psalms", delta = 2, reply = { "David wrote songs. I just purr.", mood = "playful" } },
            { "Too many to choose", delta = 1, reply = { "Best answer there is!", mood = "cheer" } } } },
        { when = "any", opener = { "Who are you praying for?" },
          options = {
            { "My family", delta = 2, reply = { "Name them to Him, one by one.", mood = "love" } },
            { "My friends", delta = 2, reply = { "A friend who prays is a gift.", mood = "happy" } },
            { "I should pray more", delta = 1, reply = { "Start small. He loves to hear you.", mood = "shy" } } } },
        { when = "any", opener = { "Did you know I sleep on the Psalms?" },
          options = {
            { "Comfy?", delta = 1, reply = { "Very. Psalm 4:8 is my pillow.", mood = "sleepy" } },
            { "Which one?", delta = 1, reply = { "The 23rd. Green pastures!", mood = "happy" } },
            { "Off the Bible!", delta = -1, reply = { "Fine. I'll sit on Leviticus.", mood = "grumpy" } } } },
        { when = "morning", opener = { "Morning! Have you talked to Him yet?" },
          options = {
            { "Yes, first thing", delta = 2, reply = { "Best start there is. Mercies new!", mood = "cheer" } },
            { "Not yet", delta = 1, reply = { "I'll wait right here while you do.", mood = "shy" } },
            { "Later", delta = 0, reply = { "He'll be there. He always is.", mood = "neutral" } } } },
        { when = "evening", opener = { "What did God show you today?" },
          options = {
            { "Something good", delta = 2, reply = { "Write it down before it slips away!", mood = "curious" } },
            { "Nothing much", delta = 0, reply = { "Look again. He's in the small things.", mood = "curious" } } } },
        { when = "night", opener = { "Sleepy? Me too.", "Long day?" },
          options = {
            { "Time to rest", delta = 1, reply = { "In peace you'll lie down. Good night!", mood = "sleepy" } },
            { "One more chapter", delta = 2, reply = { "His Word makes the best pillow.", mood = "happy" } },
            { "Can't sleep", delta = 1, reply = { "He who keeps you never sleeps. Rest in that.", mood = "love" } } } },
        { when = "sunday", opener = { "Going to church today?" },
          options = {
            { "Yes!", delta = 2, reply = { "Sing loud for me. I can't hold a tune.", mood = "party" } },
            { "Watching online", delta = 1, reply = { "Worship at home is still worship!", mood = "happy" } },
            { "Not today", delta = 0, reply = { "Then let's worship here, you and me.", mood = "shy" } } } },
        { when = "due", opener = { "Your verses miss you." },
          options = {
            { "Why memorise?", delta = 1, reply = { "Hidden in the heart, ready when needed.", mood = "curious" } },
            { "Is it hard for you?", delta = 0, reply = { "Cats forget fast. I practise daily!", mood = "playful" } } } },
        { when = "streak", opener = { "{streak} days in a row! How does it feel?" },
          options = {
            { "Good!", delta = 2, reply = { "Little by little, the Word takes root!", mood = "cheer" } },
            { "Hard to keep up", delta = 1, reply = { "It's no race. Just walk with Him today.", mood = "love" } } } },
        { when = "back", opener = { "There you are! I kept your place." },
          options = {
            { "Sorry I was away", delta = 1, reply = { "No need. His door is always open. Mine too.", mood = "love" } },
            { "Missed you too", delta = 2, reply = { "Purr. Let's open the Word together.", mood = "happy" } } } },
    },

    -- the last row of the talk, and what it offers
    answers = {
        more = "Let's do something",
        another = "Another word",
        review = "Review my verses",
        sing = "Sing with me",
        reflect = "Write a reflection",
        game = "Play a Bible game",
        question = "Ask me a question",
    },

    -- the games
    -- Finish the verse: the wrong endings change one word for another of its set
    finish_swaps = {
        { "called", "chosen" }, { "love", "fear" }, { "loved", "blessed" }, { "heart", "soul", "mind" },
        { "world", "earth" }, { "life", "light" }, { "good", "well" }, { "strength", "power" },
        { "peace", "rest" }, { "faith", "hope" }, { "grace", "mercy" }, { "shepherd", "keeper" },
        { "believes", "trusts" }, { "believeth", "trusteth" }, { "perish", "die" }, { "eternal", "everlasting" },
        { "truth", "way" }, { "lamp", "light" }, { "word", "law" }, { "understanding", "wisdom" },
        { "righteousness", "holiness" }, { "joy", "gladness" }, { "children", "sons" }, { "purpose", "plan" },
        { "thoughts", "ways" }, { "saved", "healed" }, { "strengthens", "helps" }, { "renew", "restore" },
        { "wings", "arms" }, { "eagles", "doves" }, { "weary", "faint" }, { "rest", "comfort" },
        { "kindness", "goodness" }, { "forever", "always" }, { "glory", "praise" }, { "pastures", "fields" },
        { "waters", "streams" }, { "paths", "ways" }, { "evil", "harm" }, { "rod", "staff" },
        { "should", "shall", "will" }, { "whoever", "whosoever" }, { "all", "every" }, { "through", "by" },
        { "my", "the" }, { "not", "never" }, { "his", "the" }, { "your", "thine" }, { "gave", "sent" },
        { "together", "always" }, { "lack", "want" }, { "lean", "rely" }, { "own", "mere" },
        { "தேவன்", "கர்த்தர்" }, { "தேவனுடைய", "கர்த்தருடைய" }, { "அன்பு", "கிருபை" },
        { "உலகத்தை", "பூமியை" }, { "ஜீவனை", "சமாதானத்தை" }, { "விசுவாசம்", "நம்பிக்கை" },
        { "இருதயத்தோடும்", "ஆத்துமாவோடும்" }, { "வெளிச்சம்", "தீபம்" }, { "நித்திய", "பரிசுத்த" },
        { "உலகத்தில்", "பூமியில்" }, { "உலகத்துக்குத்", "ஜனங்களுக்குத்" }, { "கர்த்தர்", "ஆண்டவர்" },
    },

    -- now and then suey starts a game: one of these on her bubble; a tap on it asks
    quiz = {
        { "Quick question for you! Tap here.", mood = "playful" },
        { "I have a Bible riddle. Ready? Tap!", mood = "curious" },
        { "Bet you can't get this one… tap me!", mood = "playful" },
        { "Time for a little quiz? Tap here.", mood = "happy" },
    },

    game = {
        which_book = "Which book is this from?",
        who_said = "Who said: “{quote}”?",
        finish = "Finish the verse: “{start} …”",
        right = { { "Right! {answer}.", mood = "cheer" }, { "Yes! You know your Bible.", mood = "party" } },
        wrong = { { "Not quite: it's {answer}.", mood = "surprised" }, { "So close! It's {answer}.", mood = "shy" } },
        again = "Another one",
        enough = "That's enough",
        done = { { "Thanks for playing! Keep the Word close.", mood = "love" } },
    },
    -- answering opens a reflection on the verse of the day
    questions = {
        "What are you thankful for today?", "Where did you see God this week?",
        "What worry can you give Him today?", "Who could you encourage today?",
        "What is God teaching you lately?", "What does today's verse ask of you?",
    },
    -- Which book? (the verse's words come from your Bible)
    which_book = {
        "Genesis 1:1", "Exodus 20:3", "Joshua 1:9", "Ruth 1:16", "1 Samuel 16:7", "Psalm 23:1",
        "Psalm 119:105", "Proverbs 3:5", "Ecclesiastes 3:1", "Isaiah 40:31", "Isaiah 53:5",
        "Jeremiah 29:11", "Lamentations 3:22", "Micah 6:8", "Habakkuk 3:17", "Matthew 5:9",
        "Matthew 6:33", "Matthew 11:28", "Mark 10:45", "Luke 2:11", "Luke 15:7", "John 3:16",
        "John 11:35", "John 14:6", "Acts 1:8", "Romans 5:8", "Romans 8:28", "1 Corinthians 13:4",
        "2 Corinthians 5:17", "Galatians 5:22", "Ephesians 2:8", "Philippians 4:13", "Hebrews 11:1",
        "James 1:22", "1 John 4:8", "Revelation 21:4",
    },
    -- Who said it? { saying, the one who said it, two others }
    who_said = { -- the wrong answers: people of the same story, or who said much the same
        { "Here am I; send me.", "Isaiah", "Samuel", "Abraham" },
        { "Speak; for thy servant heareth.", "Samuel", "Hannah", "Elkanah" },
        { "As for me and my house, we will serve the LORD.", "Joshua", "Caleb", "Eleazar" },
        { "Whither thou goest, I will go.", "Ruth", "Orpah", "Naomi" },
        { "If I perish, I perish.", "Esther", "Mordecai", "Vashti" },
        { "The LORD is my shepherd; I shall not want.", "David", "Asaph", "Solomon" },
        { "I know that my redeemer liveth.", "Job", "Elihu", "Eliphaz" },
        { "Thou art the Christ, the Son of the living God.", "Peter", "Martha", "Nathanael" },
        { "My Lord and my God.", "Thomas", "Nathanael", "Mary Magdalene" },
        { "Lord, remember me when thou comest into thy kingdom.", "The thief on the cross", "The centurion", "Joseph of Arimathea" },
        { "Truly this was the Son of God.", "The centurion", "The thief on the cross", "Joseph of Arimathea" },
        { "What is truth?", "Pilate", "Festus", "Herod" },
        { "Behold the Lamb of God.", "John the Baptist", "Andrew", "Philip" },
        { "Be it unto me according to thy word.", "Mary", "Elizabeth", "Hannah" },
        { "Whereas I was blind, now I see.", "The man born blind", "Bartimaeus", "Saul of Tarsus" },
        { "Lord, I believe; help thou mine unbelief.", "A father in need", "Jairus", "Thomas" },
        { "I can do all things through Christ.", "Paul", "Timothy", "Silas" },
        { "Am I my brother's keeper?", "Cain", "Esau", "Lamech" },
        { "Ye thought evil against me; but God meant it unto good.", "Joseph", "Judah", "Reuben" },
        { "The LORD gave, and the LORD hath taken away.", "Job", "Naomi", "Eli" },
        { "Let my people go.", "Moses", "Joshua", "Miriam" },
        { "How long halt ye between two opinions?", "Elijah", "Elisha", "Micaiah" },
        { "Lord, to whom shall we go? thou hast the words of eternal life.", "Peter", "John", "Andrew" },
        { "He must increase, but I must decrease.", "John the Baptist", "Paul", "Apollos" },
        { "Silver and gold have I none.", "Peter", "John", "Barnabas" },
    },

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
