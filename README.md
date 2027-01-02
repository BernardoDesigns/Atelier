# Atelier

Atelier: a studio of design agents (Design Director, Eames, Rand, Builder and Critic) and the tooling that turns their work into production-grade prototypes built on contemporary engineering practices for absorbing prototypes into production codebases.

**Version-controlled and synced across machines.** It holds a small team of design agents, a one-command dev environment, and Aurora Usage, a pair of plan-usage gauges. Clone it anywhere, run `setup.sh`, and the whole kit is wired in.

Built by [Bernardo Garcia](https://bernardodesigns.com), a product designer who builds with AI every day.

---

## Release notes

What each version brought, in plain English. Newest first. The full technical detail is in [CHANGELOG.md](CHANGELOG.md). Every new version gets an entry here; [RELEASING.md](RELEASING.md) has the checklist.

**[2.23.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.23.0), January 2, 2027: what you don't see until it's live**

My site went live, and a day later I asked if there was anything we had been holding back until after launch. There was: search engines had no map of the site, and 124 pictures had no description for people who can't see them. It's like moving into a new house and finding the box marked "open first" a week later. So now launch day starts with that box. Claude shows me everything we put off, and checks the basics for search engines and screen readers. The second lesson is about the word "all". I asked for a button that publishes all my changes at once, and "all" turned out to have small print: drafts I had never published stay behind. That was a fair call, but I only found out once it was built. Now a plan says what "all" includes, what it leaves out and what happens if one of them fails, and I say yes first. Third, I read the new picture descriptions and said go ahead, and got asked again a minute later, because the first question hadn't said which files it meant. Now the first question says it, so one yes is enough. Two smaller traps came along too. A phone draws its own bars on top of a page, and they covered my editing tools. And an old link to my site led to a page that didn't exist. All five are words for Claude to follow so far. Nothing checks them yet, and no build has used them.

**[2.22.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.22.0), January 1, 2027: say it before it breaks**

On the last day of the year I shared my new site. Right after that, settings behind its web address were changed, and an hour and a half later the site wouldn't open on one phone network. Nobody had told me that could happen. It's like having the locks changed while guests are on their way. So now, before anything about a web address or its hosting changes, Claude says what could stop working, for whom and how to undo it, asks if I'm about to share the site, and waits for a yes. We still don't know for sure what caused it. The second lesson is about walking away. I pressed Publish on one page, went to another, and it said nothing about the publish still running. Now a plan has to say what follows me when I leave. Third, when Claude shows me sketches on a card and I tap one, the tap counts. Before, the form wanted a number, and my tap went nowhere. If I describe a design in my own words, it still asks. Two smaller traps came out of the editor: a corner that stretched a block when I was only selecting words, and a test that clicked before the button had stopped moving. The night check for tests that fail now and then reads the day's pull requests too, and a new project gets offered all of these checks when it's set up. The rules about web addresses and walking away are words so far, and no build has used them yet.

**[2.21.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.21.0), December 31, 2026: take the answer that was given**

When Claude shows me a few sketches side by side, I pick one. Yesterday I wrote "keep opt 4", which is as clear as I can be, and got asked again, because the form wanted a reason of three words or more. It's like telling a waiter "the soup" and being asked to explain the soup. Now a clear pick is a pick, with a reason or without. If I turn one down, ask about it or put an "if" on it, it still checks with me first. The old reader could even get that wrong: "I'm not going with opt 2 because it's slow" went down as a yes to option 2. Three rules come along from the same two days. My site has an edit mode, and three new things showed up for visitors but not for me while editing, so a plan now says what edit mode shows. Claude fixed my typos while I had an older draft open, I published the draft, and 12 typos came back, so now it asks about open drafts first. And when I ask for "any line" to change color, it has to find every line, not only the ones in my screenshot. The night check that reads what went wrong during the day also works again, after its first real night failed. I tried the new pick reader on four things I really wrote. It understood two that used to be refused, and was right to stop at a third. The fourth, where I picked by describing the design, still takes a second question. People have endless ways to say "maybe" and it only knows the usual ones, so it always shows me what it wrote down. The three rules are words, and no build has used them yet.

**[2.20.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.20.0), December 30, 2026: name every move**

I built a way to open the pictures on my portfolio larger. The plan said you could drag them and pinch them. It never said what two fingers sliding on a trackpad do, so they zoomed the picture when I wanted to move it, and I found out on the live site. It's like ordering a door and never saying which way it opens. So now, before anything that zooms or drags gets built, the plan lists every move a hand can make, on a mouse, a trackpad and a phone, and what each one does. When a build changes a standard setting, it also has to look through all the checks for the old one, because two of mine were still expecting yesterday's answer. Three smaller lessons came out of one evening on my phone: tools that hid behind the keyboard, a button that said no where I couldn't see it, and a part that looked for its neighbour and found somebody new had moved in. All of these are rules in words, and no build has used them yet. In a small trial the old way of planning caught the trackpad move too, so the list still has to prove it earns its place.

**[2.19.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.19.0), December 29, 2026: look at the real thing**

Some tests pass most of the time and fail now and then, for no reason you can see. Every night my projects run all their tests over and over to catch those. Yesterday three of them failed on my portfolio during the day, seven times between them, and the night's 27 rounds caught none. It's like a car that only makes the noise when the mechanic isn't in it. So now the night check also reads what really went wrong that day. I tried it on yesterday's real failures and it named all three. The biggest set of tests also gets most of the night, because an even split left it too few rounds. A few rules come along from the same day. A new feature gets one try on the real service before anyone tells me it's ready, because three of mine worked in every test and broke on the live site. A plan has to say which button sends what, after I published a page three times and it stayed hidden. And there's one list per idea, so I never fill in one while the page reads the other. Behind the scenes, Atelier can now keep itself up to date, and it warns me before a small change makes a big one start its checks again. Most of this is one day old. I haven't seen it update itself or give that warning on a real day yet. The night check has only read past failures. The new split doubled the rounds or better in one try on each project, but it hasn't caught anything the old one missed. And nothing but care holds the new rules yet.

**[2.18.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.18.0), December 28, 2026: read what's there now**

Before a build is called done, a second reader goes over it with fresh eyes. This morning one of my builds had been read, and then it changed twice more. The note still said a reader had been through it, and one had, just not through that version. So now the note names the exact version the reader saw, and code added later gets stopped until somebody reads it too, or I say it's fine. Think of a proofreader's signature that only counts for the page they signed. Two smaller things come along. When I ask for something that might cancel an older decision of mine, there's now a written rule to show me both ways to take it and ask which one I meant, before anything gets built. And two new mistakes went into the book of things to watch for. I tried the version check on this morning's build and it caught the late changes. It isn't in my projects yet, that comes with their next update. The rule about older decisions hasn't earned its keep yet: in a small trial, the old way asked the same question.

**[2.17.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.17.0), December 28, 2026: hands off my words**

I write my portfolio in my own editor, and Claude builds the site around it. Both end up in the same place, like two people hanging things on one wall. This morning a build showed up holding a photo of that wall from an hour earlier, ready to put my old words back over the ones I had just published. Nothing complained. It was only test text, but it could have been a real case study. So there's now a lock on everything I publish. A build that would change a page or a photo of mine gets stopped, and I see the old words and the new words side by side. The only way past it is me saying yes to a question that names the page. My own publishing works as it always did. One smaller thing comes along: when Claude writes a new check that says something can't happen, somebody now breaks the code on purpose to see whether the check notices.

**[2.16.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.16.0), December 28, 2026: nobody skips the second reader**

Atelier has a rule that a fresh pair of eyes reads every real build. It turned out my portfolio had its own checklist at the door, and that checklist never asked. Sixteen builds walked straight past. Now every project asks, and somebody also reads the very last fix, the one that used to slip in after the reviewer had gone home. This release is mostly about things slipping through. What Claude still owes me is written where the next build will see it, instead of at the bottom of an old change nobody opens again. My own list of things to try had grown to 81 lines, so a line now has to say why it needs me, and when I mention I've used something, it gets ticked off. When a build changes something I already had, that's the first thing I hear, not the last. If I pick an option that works against what I asked for, or against a decision I made last week, I get asked about that one by itself. There's also a page to run on the day a project goes public, five money questions for any AI that strangers can use on my dime, and longer nights spent hunting for moody checks. I've tried most of it against past work, and it would have caught what it was made to catch. It hasn't stopped anything new yet. My portfolio's launch is the first real test.

**[2.15.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.15.0), December 26, 2026: checks that hold still**

Before a change goes live, GitHub runs a set of automatic checks on it. Lately some of those checks were slow, and some were moody: they passed one minute and failed the next with nothing changed. A moody check is like a smoke alarm that goes off when nobody is cooking. You stop trusting it. So a new check now has to pass five times in a row before it's let in, and every night the older ones get run again and again to catch the ones that wobble. A failing check can be explained away once. The second time, it gets fixed. Atelier also speaks up when a check is close to running out of time, and a new version can only be released from a copy that passed everything. Four ideas came out of my reading this week. The words on a screen, down to the error messages, are agreed before anyone builds it. Each agent thinks as hard as its job needs, and no harder. A claim that something got faster has to show its numbers. And every logo gets tried tiny and in a single color before I pick one. All of this passes its own tests, and I've compared most of it with my past projects, but none of it has been through a day of real work yet. My portfolio and Canon are next.

**[2.14.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.14.0), December 25, 2026: ask first, guess less**

When a builder hits a question the plan doesn't answer, it guesses, and I used to find out afterwards. Now a fresh builder reads the plan before any work starts and lists everything it would have to guess. I answer in one go, and then the building begins. On Canon, the five builds before this made about 15 guesses each. The five since made about 5. I can't give the new step all the credit, because a stronger Claude model took over the building in the same week. That's new too: Atelier now picks the model that fits the job instead of using one for everything. Two steps can't be skipped any more, the questions before and the fresh reviewer after, and GitHub stops a change that left one out. It also stops a change to a protected file unless my yes is written on it. Two ideas are in this release but haven't met real work yet. One is a walk through a whole page before anyone draws it, from the first visit to its worst day. The other is letting one build use a different model for its hardest part. The next new page is their first test.

**[2.13.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.13.0), December 23, 2026: sketch first, build for real later**

The holiday card went from a pen drawing to a working card in about eight minutes, and nothing slowed it down. That made something clear: most ideas don't need the full careful process yet. They need to be tried. So every piece of work now starts with one question, asked before anything else: is this a Sketch or a build for real? A Sketch is a quick working version that shows whether an idea is worth it. It only has to work, it can go online when I want to share it, and it never touches the real site. Every Sketch gets one line in a log when it ends: kept, built for real, or dropped, and a dropped one says why, so there's a record of what I tried. When a Sketch wins, it isn't patched up. It's rebuilt from scratch with the full process, and the Sketch becomes the picture the finished page is checked against. This release also catches things that sit off center on a tablet held upright. Two of those slipped into my portfolio, and nothing had flagged them. Neither part has been through real work yet. My next idea is the first test.

**[2.12.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.12.0), December 22, 2026: see it before you say yes**

The third check-up on Canon found a page that followed its sketch on paper and still came out wrong. Thin grey lines had turned into thick blue ones. The reviewer said so in words, I approved it anyway, and I replaced it within two hours. So now I see the sketch and the finished page next to each other before I say yes, with a line on what changed. When the test visitor gets lost on a page, the report says the visit was rough, even if they got there in the end. Checks that never started, because no computer was free to run them, used to look the same as failed ones. They now say "never ran", and get another try overnight. I also found out that 233 rules had been marked as waiting for my review, although they were already in use. I went through the ones about taste, Claude checked the rest, and 26 were cut. From now on, a lesson I keep counts as approved on the spot. While closing that list, Claude found that most rules were being cut off before they reached the builder. They all arrive now. The new pieces pass their tests, but none has been through a real build yet. Canon's next stretch is the first.

**[2.11.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.11.0), December 22, 2026: start from a drawing**

Atelier can now start from a drawing, and it knows which kind it was given. A polished Figma screen is treated as a blueprint: the finished page is compared with it part by part, and anything that drifted is shown side by side. A messy sketch is treated as a direction: the words and the idea carry over, the wobbles don't. I tried both on real work. A dashboard came from a Figma file, and an animated holiday card came from a photo of a pen drawing. The Claude models that build and review for Atelier also changed this week, so I gave the new ones an exam before trusting them. The new reviewer caught the serious planted mistake both times it sat the exam. It also found a real one in the new builder's work: on a phone, the label "Retired" was cut off to read "Retire", the same word as the button you just pressed. The exam had a mistake of its own, which is fixed too.

**[2.10.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.10.0), December 21, 2026: lessons that travel by themselves**

The second check-up on Canon found the work held up again, but things piled up around it. Canon learned 22 lessons and none of them reached Atelier, because I was the one meant to carry them. The list of checks owed to me grew from 8 to 31. The tools that prove a build works broke more often than the build did. And nothing stopped a failing change from being merged. Now each check-up copies the lessons I kept straight into Atelier as drafts for me to review. Only checks that really need a person come to me, like a real phone or a screen reader, and Claude runs everything else first. When a proof tool fails for its own reasons, it's logged as Atelier's bug, not handed to me. When I leave a call to Claude, the change says so in plain sight. Canon's setup now runs the same checks the builds run, and a failing change can't merge any more. This release also finishes the planned work: the check for buttons you can't reach now clicks every button, and it caught all four real bugs it was tested on. Every sketch starts from a named person and how they arrive, and every plan says how pop-ups and messages behave. Apart from that replay test, none of this has run on a real build yet. Canon's next stretch is the first test.

**[2.9.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.9.0), December 19, 2026: no grading your own homework**

The first check-up on Canon showed the work itself held up, and the weak spots were all around it. The builder wrote the test that graded its own promise. A build got merged with 17 questions I never answered. A problem that could block someone for almost a day was called minor, and a step-by-step check I was handed got me stuck twice. So now the answer that counts for a promise comes from the plan I agreed to, and the builder can't change it once the work starts. A build can't be put up for review until I've answered every question it raised and it has offered what it learned. Anything that stops a person doing the main task is never called minor, however rare it is. Every plan for something you can see now says whose words a form shows after an edit, and where the keyboard lands when a button disappears. Before I'm handed a check to try, Claude runs it first, from a signed-out start, naming the browser tab for each step. None of this has run on a real build yet. Canon's next stretch is its first test, and the check-up after it will say how it did. Same honest note as last time: the check that warns about buttons you can't reach is still switched off, and I've decided to rework it next time.

**[2.8.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.8.0), December 19, 2026: a guest in someone else's house**

Atelier can now work in a project it didn't grow up in. Before the first build, it reads the project and writes down, in one page, what the project already is: which design system it uses, what to copy and what never to copy, its screen sizes, its spacing steps, the files nobody touches, and the places where the project disagrees with itself, each one ruled by the owner. Every step reads that page, so the builder stops treating my own habits as the rules. Canon was the first real guest, and its next step was built on it before this release, so some results are real now. Nothing protected got touched and no fake lookalike parts got made. A fresh reviewer on every pass caught five real problems while every test said all was fine. Two things didn't earn their keep yet. The spacing warnings only ever flagged the design system's own parts, so they now leave those alone. The project's own "this counts as major" rules never fired, so they wait for proof. Three small fixes came out of the run: the robot that tries the page like a newcomer can now find a build in another project, a review check now runs fully on a Mac, and the spacing tune above. Same honest note as last time: the check that warns about buttons you can't reach is still switched off until I rework it or cut it.

**[2.7.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.7.0), December 19, 2026: look it up, don't guess**

This is the last stretch before I go back to building Canon with Atelier. Moving designs between Figma and code now has one written route both ways, the one the portfolio worked out by hand: designs come in as direction, and what gets built goes back to Figma from the real pieces, never a hand redraw. My library of design standards, things like how big a tappable button should be, now ships with Atelier. The agents look those numbers up and say where they came from instead of answering from memory, and a check catches any number the library doesn't actually give. When an AI in something I'm building acts on its own, filing or sending or deleting things, the plan for it now says how much leash each action gets: small things it can undo, it just does and tells you; big ones it shows you first; anything it can't take back, a person starts every time. Same honest note as last time: the check that warns about buttons you can't reach is still switched off until I rework it or cut it.

**[2.6.2](https://github.com/BernardoDesigns/atelier/releases/tag/v2.6.2), December 19, 2026: no shrugs, no lookalikes**

This one tightens the places where things could quietly slip past me. When the screenshot tool warns about something, an agent now has to write down why it's there, or who will look into it and by when. "Not looked into" doesn't count anymore. When a build needs a button or a color that doesn't exist yet and nobody asked for, the builder stops and tells me what's missing and what the closest thing is, instead of quietly making a lookalike. Any project using Atelier can now check every pull request for three things: what kind of work it is, what's still owed and to whom, and what was actually tested. It doesn't matter who or what opened it. The long list of known traps is sorted into the ones a script can catch and the ones a person has to eyeball. One honest note: the check from last version that warns about buttons you can't reach caught none of the four real bugs I replayed it on, so it's switched off until I either rework it or cut it.

**[2.6.1](https://github.com/BernardoDesigns/atelier/releases/tag/v2.6.1), December 18, 2026: a no that says what a yes looks like**

I spent the first day on the last version building my portfolio, often from my phone, and it pushed back in ways that cost me time. This version fixes what I caught. When one of the checks says no, it now ends by saying what it would have accepted, so I'm not left guessing and trying again. All 21 of them do it. The agents also read my replies the way I type them: "my choice is the second one because it's calmer" now counts as a pick, and "your picks" hands a list over to the agent as long as the whole list was right there in front of me. The screenshot tool now warns when a button is on the page and can't be reached, because something sits on top of it, it has no size, or it got cut off the edge of a toolbar on a phone. It can't yet tell me about a button that is easy to reach and does nothing. That check isn't built. The product design agent picked up my own latest notes, including a new rule for small screens: first cut what can't work on a phone, then let the rest be reached by swipe. A second review of the portfolio work added twelve working rules, all still drafts. None of the new checks has been tried against real work yet, and the scorecard says so on every row.

**[2.6.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.6.0), December 18, 2026: sketch first, right-sized work, and proof that says what it touched**

Building my portfolio with these agents taught me three things, and this version is the answer to each. First, the agents wrote a detailed brief before anyone had seen the idea, so the wrong idea got built carefully. Now, before a brief for anything new, the design agent offers a quick round of sketches side by side. I pick one and say in a line why the others lost, and the reviewer later checks the finished screen against the sketch I picked. Second, every job got the full treatment, even a one-word fix. Work now goes down one of three lanes: a quick fix, a change in how something works, or a new screen that starts from a sketch. Each lane does only the checking it needs, and all three stand on the same floor: the site still builds, and its main path still works. Third, a green check didn't always mean much. Every check now says what it ran against: the real thing, a preview copy or a stand-in. A bug has to be shown broken before it is shown fixed, with the two pictures side by side. A saved test has to fail once on a page broken on purpose before it is kept, because a test that can't fail proves nothing. And from here on, every new step I add has to beat doing it the plain way or it goes. This release has the first such scorecard. One step already tied, so I reworked it, and most of the others are still waiting for a real project to test them on, which the scorecard says plainly.

**[2.5.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.5.0), December 9, 2026: the reviewer compares, and a green check means it looked**

Back in 2.3.0 I said the reviewer still missed a flaw that only shows when two screens sit side by side, like two slightly different reds on one flow. That is fixed. Every time screens are photographed, each part of the page is now followed through every state, light and dark, and every screen size, and any difference nobody explained gets listed. The reviewer then raises each one the brief doesn't account for, pointing at both pictures. When the stranger agent finishes the screen's main job, that run can now be saved as a repeatable test that needs no AI at all, so the same path gets checked on every change for free. My own projects can get the same automatic checks in one step, built from whatever tests and tools the project already has.

The written visual direction grew three parts. Type: each typeface, the one job it does, and its limits. Motion: which animation tools the project uses, and for each one whether Atelier can really check it or can only film it, so filmed motion is never reported as checked. References: the real sites the look comes from, with who made them, what we take, what we leave, and whether I saw the site moving or only a picture of it. A picture can't vouch for how something moves.

Then I built real pages with motion to see what broke, and fixed what did: a story that plays as you scroll, a marker that follows the pointer, and a carousel you drag. Three checks had been saying "pass" when they hadn't looked, or had looked at the wrong picture. Each now says what it saw, or says it didn't check. Two more were failing work that was fine, and those are fixed too. A scroll animation built in steps can name its steps, and each one gets filmed. The stranger agent now sees a scrolling page the way a person does, and it can move a pointer, drag, and press keys, so a page that only answers to a hand can be tried like any other.

Something that moves exactly with your hand is no longer treated as animation to switch off for people who ask for less motion. What keeps moving after the hand stops still is. When I accept an exception to a check in the brief, every later step now honors it and shows my reason, where before four of them blocked on it. And when the reviewer finds nothing wrong, it can now say so. Before, it had to come up with something to get its report accepted.

Every brief now names the one real task the screen is for, or says plainly that it is visual only and how that will be proven. Every Atelier session starts by saying exactly which version of Atelier it is running, and warns me when that copy is out of date or is unfinished work.

Nothing needs setting up again after updating. Four things to know. A direction written before this version fails its check until it gains the type lines, the motion line and the references. A saved test whose finish line sits further down the page may need saving again, because text off screen no longer counts as seen. A photo taken while hovering is now one screen tall, not the full page. And pictures of rounded corners can differ from older ones by a hair, once.

**[2.4.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.4.0), December 7, 2026: holding the work to what we agreed**

When I start a new visual identity with Rand, the session can now end in a written direction: the mood in one sentence, where each colour is allowed to go, three recurring motifs and five things the brand never does. Eames works inside it from then on, and the reviewer points to the exact line a screen breaks. The brief now carries up to three promises in my own words, things that must never break, like "a billing notice is never switched off". Every requirement is read against them before anything is built, and a build that breaks one comes back to me as a serious problem. Before the brief is written, each line is checked for a second meaning, so the builder and I can't read it two different ways. When a feature would show something an AI wrote, the first question is now whether a plain button could do the job, and the AI only gets the part a button can't. The camera that films animations now also follows the page as it scrolls, plays the reveal when a section comes into view, and moves a pointer across the screen and drags things, so cursor effects and carousels get the same check for people who asked their device for less motion. Every finished piece of work now says how risky it is to accept and how to take it back. A new helper reads the comments people leave on it afterwards and fixes what the brief already covers, without ever approving or accepting anything on its own. Nothing needs setting up again after updating.

**[2.3.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.3.0), December 2, 2026: nothing built that nobody asked for**

The reviewer now checks every change the builder made against the written brief, and anything nobody asked for is called out, even when it works. Before the reviewer looks, a second agent that has never seen the brief or the code is given the one job the screen exists for and tries to do it in a browser, the way a stranger would. Where it hesitates, goes back or gets stuck is recorded with a picture of each step, and the reviewer judges from those pictures. It is a first filter before real people try the screen, not a replacement for them. When I ask for several options of one screen, they now have to be different ideas and not the same layout in new colours, and a copy is named as a copy. My reasons for turning an option down are kept in my own words and offered back as lessons for next time. The interview that writes the brief now reads the project first and only asks what it could not find out, and each question comes with a suggested answer. It still never decides what "done" means without a clear yes from me. One honest limit: the reviewer still misses a flaw that only shows when two screens are compared side by side, such as two slightly different reds on one flow. That is next.

**[2.2.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.2.0), December 1, 2026: the camera learns to film**

Until now the agents judged a screen from still photos, so they could not see how it moves. Now the camera films each animation as a strip of frames, and the reviewer reads the strip. Four things are checked on every one: that the timing matches the project's own motion settings, that the movement stops for people who have asked their device for less motion, that nothing on the page jumps, and that the main button is ready to use quickly. Work is only stopped for motion problems it introduced, not for ones the project already had. The spec now also asks two new questions before anything is built: what awkward real-world content the screen has to survive, such as a very long name or an empty list, and what should happen when the screen shows something an AI wrote that is slow, wrong or unsure. And a mistake that keeps coming back can now be turned into an automatic check. The first one is in: a page that is wider than the phone screen is now caught every time. The motion checks were tried on one real website and they are still noisy on pages with a lot of movement, so I treat them as a first version.

**[2.1.1](https://github.com/BernardoDesigns/atelier/releases/tag/v2.1.1), November 22, 2026: a code check that can't be fooled**

While the agents build, an automatic check reads every change for coding mistakes and stops them when it finds one. On one common kind of project that check was looking in the wrong place. It found nothing to read, and reported that everything was fine, while the project had more than a hundred mistakes in it. Now it runs the same full check the project's own tools run, and if it can't run at all it says so instead of passing. It also notes the mistakes a project already has when work starts, so the agents are only stopped for the ones they add, including a mistake in a file they never opened but broke from somewhere else.

**[2.1.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.1.0), November 22, 2026: lessons from a second design system**

Until now the agents had only ever built with one design system, the kit of ready-made buttons, switches and colors a product team builds its screens from. So I had them build the same screen with a different one, to see what they had been taking for granted. They coped well, and the test showed where the tools needed work. The camera that photographs each screen used to recognize dark mode in only one way, and now each project can tell it how to check. At the end of a session, when the agents propose lessons worth keeping, an unclear reply from me can no longer be taken as "keep nothing", and the proposals are saved so they can't get lost. The preview server no longer shuts down when I close the window I started it from, and the shareable preview link now works with more kinds of projects without extra setup.

**[2.0.2](https://github.com/BernardoDesigns/atelier/releases/tag/v2.0.2), November 20, 2026: tuning after the first exam**

We tested the reviewer agent by hiding 11 known mistakes in finished work. It found 10 of them and raised no false alarms. This release acts on what that test taught us. My design taste is now the official baseline the agents work to, written in my own words. The reviewer got stricter, so a serious problem can no longer get a passing grade, and less repetitive, so each problem is reported once. The spec template now asks what should happen to unsaved work when someone leaves halfway through. The outside tools the agents rely on are pinned to exact versions, so every computer gets the same set.

**[2.0.1](https://github.com/BernardoDesigns/atelier/releases/tag/v2.0.1), November 19, 2026: small fixes**

Ending a work session now always shuts down the preview server, even if you quit abruptly or close the window. The Design Director agent can now be installed in the Claude app, alongside Eames and Rand. The practice assignments were tightened to match the app they're built in.

**[2.0.0](https://github.com/BernardoDesigns/atelier/releases/tag/v2.0.0), November 19, 2026: the agents start building**

The big one. Until now the agents could design and describe. Now they build real, working screens. One agent builds from a written spec. A camera then photographs every state of the screen in light and dark mode, at phone, tablet and desktop sizes. A separate reviewer agent grades the result against a quality checklist and has to show evidence for every problem it finds. The builder gets up to three tries, and I make the final call. Safety rails stop any work from being submitted until the photos, tests and review all exist. The old hand-kept learning log is retired. Instead, each session ends with suggested lessons, and only the ones I approve are kept.

**[1.2.1](https://github.com/BernardoDesigns/atelier/releases/tag/v1.2.1), November 18, 2026: a backup fix**

The setup script could overwrite the backup of your settings if two of its steps ran in the same second. Backups now never replace each other, and setup tells you where each one is.

**[1.2.0](https://github.com/BernardoDesigns/atelier/releases/tag/v1.2.0), November 18, 2026: groundwork for testing**

A list of 24 known traps and how to avoid them. A spec template, plus an interview that won't write a spec until it's complete. A tool for reviewing my taste rules one at a time. Eames and Rand packaged for the Claude app. Five practice assignments, and a set of planted mistakes to measure how well the reviewer catches problems.

**[1.1.0](https://github.com/BernardoDesigns/atelier/releases/tag/v1.1.0), November 18, 2026: the rulebook and the seatbelts**

Written quality standards: ten pass-or-fail checks and five design principles. A file of my design taste and a file of house rules for the agents to follow. Safety rails that ask before anything risky, like deleting files, editing outside the project or contacting unknown websites. The usage gauge also learned to say "time to stop" when the plan runs low.

**[1.0.1](https://github.com/BernardoDesigns/atelier/releases/tag/v1.0.1), November 17, 2026: a new name**

The project became Atelier and got an open source license.

**[1.0.0](https://github.com/BernardoDesigns/atelier/releases/tag/v1.0.0), November 17, 2026: the first version**

A small studio of AI design agents: a director who routes each request, Eames for product design and Rand for brand. It also included a one-command preview that shares work in progress to any device, and Aurora, a usage gauge that shows how much of my plan is left.

---

## The design agents

Three slash commands in `commands/` that work as one system: a router, two specialists, and a set of contract files they all work to.

| Command | Role | Thinks in |
|---|---|---|
| `/design-director` | Router | Reads the brief, shows how each specialist would approach it, and lets me pick |
| `/eames` | Product design specialist | Components, states, edge cases, flows, responsive behavior, engineering handoff |
| `/rand` | Brand design specialist | Visual identity, emotional register, brand consistency, persuasion |

Named after Charles Eames and Paul Rand, because each agent takes on a point of view, not just a task list.

All three commands carry `model: opus` in their frontmatter, so the turn that runs the command is routed to Opus. It applies to that turn only, not to the rest of the conversation.

### How the system works

```
Design request
   │
   ▼
/design-director ──▶ triage card: "Eames would focus on… / Rand would focus on…"
   │                         │
   │        human picks the lead lens (human-in-the-loop)
   ▼                         ▼
/eames  or  /rand  ──▶  does the work using its own method and principles
   │
   ▼
/wrap ──▶ verdict line ──▶ learning proposals ──▶ I approve which ones to keep ──▶ a pull request into the contract files
```

- **One router, no keyword fights.** Instead of guessing from keywords, the Director presents a triage card and I choose which lens leads. The other lens still informs the work.
- **Each specialist knows its blind spot.** Eames is told to stay brand-aware, and Rand is told to respect interaction states and engineering limits.
- **Contract files, not a memory.** The agents work to `quality.md`, `taste.md`, `conventions.md` and `failures.md`. They read the same files every session, so nothing depends on what a past session happened to remember.
- **A learning loop with a human gate.** `/wrap` closes a session with a one-line verdict from me, then proposes learnings drawn only from what I corrected. I pick which ones to keep. Accepted lines reach the contract files only through a pull request, never by a direct edit.

---

## The build loop

`/build <SPEC>` is the default way to make something. It runs make, render, judge:

```
SPEC.md ──▶ Builder ──▶ render harness ──▶ Critic ──▶ verdict
              ▲                                          │
              └────────── revise (up to 3 passes) ◀──────┘
```

Before any of that, the work picks a track (`disciplines/tracks.md`). Most ideas start as a **Sketch**: Eames or Rand makes something that works well enough to try, hosts it when you want to share it, and skips the SPEC, the Critic and the PR. Its code only has to work. A Sketch ends kept, dropped with a one-line lesson in `sketches/log.md`, or promoted. A promoted Sketch is rebuilt from scratch, never patched up: it becomes the picked sketch for the loop below. **Build for real** is that loop, and its lanes sort the work by size.

That loop is the heavy setting. `/build` asks which lane the work is in before it starts, and the PR body names it (`disciplines/lanes.md`):

| Lane | For | What runs |
|---|---|---|
| Quick fix | A bug, or a value you already picked. `/build <the fix>`, no SPEC | The fix and a recorded test run. No Critic |
| Logic | Nothing new to look at | A short SPEC, the Builder, tests as the proof, a Critic that reads the code only |
| Sketch first | Anything new a person will look at | A sketch you approved, a short SPEC with its states, the Builder, renders, one check against the sketch, a Critic that reads the code only |
| Sketch first, heavy | The same when it carries risk, or on your word | All of the above, plus the walk and the full Critic, up to 3 passes |

A quick fix never chooses a new behaviour: that choice comes to you as a pick and the fix ships without it. When work outgrows its lane, `/build` stops and names the new one, and a build only moves up. Before it opens, `guardrails/open-pr-check.sh` looks for open PRs on the same files, because a file has one owner until that PR merges.

Every lane stands on the same floor: the gate e2e and a production build, both recorded by `guardrails/run-tests.sh --as e2e|build`, proofs on throwaway content, one check against the sketch when there is one, and a line for what could not be tested. `/build` won't start without the two commands or a reason there is none, won't call a build ready until `guardrails/floor-check.sh` prints `floor: ok`, and the PR gate checks the same lines in the PR body. When work carries a half that belongs to another lane (a page and its cms field), both halves go in one PR and the other lane's gate is run first.

What a PR leaves undone goes under `## Owed`, one debt per line, each ending with who owes it and in which lane of the project: `Owner: Bernardo, this lane.` The PR gate refuses a line with no owner. A project with a site window and a cms window keeps a status file for each, and a debt addressed to the other one has to be in its file before the PR opens.

Every lane also leaves what it found. The PR body carries a `Finding:` line, what bit and what to do instead, and the same words go in the host repo, in a file of that pull request's own under `docs/atelier-findings/`, so two open ones never clash there. `/build` and the Builder read all of them before they start, so the cause of one bug is in front of whoever builds next. `Finding: none, <reason>` is fine. The PR gate refuses a build with neither, or a finding that isn't in a committed file. Calls that flipped are logged beside the findings, one row each: what flipped, where it was caught and what it cost. A working thread ends its day with the same table.

- **Gap test** (`disciplines/gap-test.md`): before a logic or sketch first build opens, a fresh Builder lists what it would have to guess, with no code, and you answer in one round. The build opens once every gap has an answer.
- **Builder** (`agents/builder.md`, Opus unless the work calls for Fable or Sonnet: `disciplines/models.md`): reads the SPEC in a fresh session, builds it on a branch with the host design system, keeps an assumptions log, and renders every state. It writes files with Write and Edit only, and reports changed lines at every hand-back. Over about 400 lines of source it hands back a split proposal instead of continuing. Source leaves out tests, stories, fixtures, stylesheet files (`*.css`, `*.scss`, `*.sass`, `*.less`, CSS modules too), license files (`LICENSE*`, `OFL*` and the like), vendored third-party folders, and Atelier's own files in the host (`SPEC.md`, the direction and status files, `docs/sketches/`, `.atelier/`). Styles written inside `.ts` or `.tsx` files still count.
- **Render harness** (`render/`): screenshots every state in light and dark at 375, 744 (an iPad mini held upright, touch on), 768 and 1280, runs axe on each shot, and writes a manifest. Shots are clipped to the viewport width, and horizontal overflow is reported in the manifest (`overflowX`, `overflowBy`), not hidden. It also warns, and never fails, when a page loads with a focus ring nobody asked for (`focusOnLoad`). It also warns about controls a person can't use (on by default since 2.10.0, `--no-reach` skips it): one that is drawn and cannot be reached (`unreachable`: covered, no size, off screen, or cut off by a box that does not scroll), and, by clicking, one that does nothing, a removal a pointer loses when something is drawn over the control, and a strip that hides tools past its edge with nothing to say so (`probe`). A target can name its `twin`, the page it edits, and gets told which of that page's site bar and footer controls it drops. On a window narrower than 900px it names a part that stands alone off center, with the room on each side (`offCenter`). Replayed on the four December 19 portfolio bugs, it flags all four before their fixes and none after. It never starts a server, and it refuses one that runs from another checkout, so a build in a worktree can't be photographed from the main checkout's files by accident. For a Storybook story of a wide component, skip `layout: "centered"` if you want to see it in a narrow container, because a centred story root shrinks to its content. With a `motion` key on a target it also films each transition as a frame strip and runs four motion checks (tokens, reduced motion, layout shift, load budget); see `render/README.md`.
- **Walker** (`agents/walker.md`, Sonnet, a browser and nothing else): a fresh agent that gets the running prototype and the SPEC's core task, with no source and no other SPEC detail, and tries to finish the task the way a person would. It is a pre-filter for real user sessions and never a replacement: it reads labels literally and has no sense of how a screen feels. It is on only when the SPEC's Goal has a `Core task:` line (and optionally `Core task done when:`, the text a person sees once it is done). The Builder writes `.atelier/walk-plan.json` from those lines and nothing else, `/build` runs the walker after each Builder pass with the bare prompt `Walk the prototype.`, and the tool logs hesitations, backtracks and dead ends with a screenshot per step under `.atelier/walk/<slug>/`. The Critic gets that log. When the walker can't be run, or the SPEC has no `Core task:` line, the build says `not walked` and goes on: it is never a pass, and never a finding. The walker is linked by `setup.sh`, so an install that only pulled has to re-run `setup.sh` once to get it, and until then builds say `not walked`. The walk costs a browser session each time: it runs once per Builder pass, up to the plan's step cap (30 by default), so up to three walks in a build. `/build` runs only the `walker` agent type: if it is missing or refused, it never substitutes another agent and never walks the prototype itself, and it walks only when the plan's task matches the SPEC's `Core task:` line exactly. A walk whose browser never opened (no `step-00.png` beside the log) is `not walked`, not a walk, and a log left by an earlier pass is moved aside before each walk so it can't stand in for a new one. A detour is a `major` finding only when the label the walker followed promises what the screen does not deliver, or the controls sit where no label points, and that breaks a criterion or something the person relies on to finish; a fair wrong turn is minor or nothing, and one root cause is one finding across a state shot and the walk. Diverge mode is not walked in this release. A passed walk can be frozen into a Playwright replay that runs with no model (`render/freeze.mjs <slug> --against real|preview|fake`). The replay's header says what it ran against, and before it is kept it has to go red once on a page with the done-when content hidden, because a replay that can't fail checks nothing. The tool is described under Task walk in `render/README.md`.
- **Critic** (`agents/critic.md`, Opus, read-only): scores the gates (G11 Motion only when the SPEC names motion) and six principles, leads with the core tension, and cites a screenshot, a frame strip, a diff location or a walk step shot (`Walk:`) for every finding. It also traces the diff back to the SPEC: each meaningful change maps to an acceptance criterion, or is flagged as scope creep (a finding) or a spec gap (a note for the SPEC's author). In diverge mode each option is traced from its own `branch.diff`. The critique's sections run Core tension, Findings, Rubric scores, Principle scores, Spec drift, Trace, Walk, Motion, then the verdict. The Walk section is one line of facts from the log, a short table of the steps that were unsure, a backtrack, a dead end or an error, and what the shots show for each (the Critic opens them and does not take the walker's word), or the single line `Not walked: <reason>`. A visual-only build is never walked, and the check of its `Proof:` line gets its own `## Proof` section right after Walk. A walk finding uses the existing severities and moves the gate it belongs to; it adds no gate.
- **Diverge mode** (`/build <SPEC> diverge 4`): options have to differ in structure or information architecture, not in skin. Each option hands back a one-line `Structure:`, and the Critic compares the options' shots at the same state and breakpoint. An option that keeps another option's layout, grouping, order and primary action under a different skin is flagged as a repaint in the Ranking and cannot be a top pick. If every option is a repaint of one layout, the Ranking says the run did not diverge. A second, fresh Critic then ranks the same options, knowing nothing of the first. A top pick the two don't agree on is marked `Critics disagree` and comes to you as your call, never as a winner. You then give one line per option, `keep opt-<n>` or `kill opt-<n>: <your reason>` (or `kill all: <reason>`), in your own words, and a reference parser reads the reply and writes the file itself, so no reason is copied by hand. Killing every option one by one is fine. A plain sentence works too, `my choice is opt-<n> because <reason>`: it keeps that option and kills the rest in those words, and other talk in the same message is left out and shown back to you. They are saved, with the run date, to `.atelier/kill-lines.md` (scratch, never committed; an old file is moved to `.atelier/archive/` when a new diverge run starts). `/wrap` finds the file in the wrapped checkout or the main worktree, offers at least one killed option's reason as a learning proposal, quoted verbatim, for you to keep or drop, and archives the file once you have answered, so the same lines are never offered twice. A `kill all` is offered once, as one verdict. A kept line that generalises your reason says so in its `Source:` tag, `(my generalisation)`.
- **The SPEC is edited first.** If what you want changes while a build is running, `/build` stops, shows the exact line to change in the SPEC, applies it on your yes, and only then sends the Builder back in. A change that lives only in the conversation never reaches the Builder, and the Builder logs anything else worth fixing as noticed and not done.
- **`/wrap`**: Critic review, assumption check, a one-line verdict (`1 fix, 2 disagree, A2 wrong`), learning proposals, then the build PR. It writes the PR body from `templates/pr.md` to `.atelier/pr-body.md` (scratch, never committed) and passes it with `--body-file`. The body ends with two required lines: `Merge danger: one-way door. <reason>` (or `two-way door`) and `How to undo: <steps>`. `/wrap` asks you before it writes `one-way door`. The learning PR carries the same two lines.
- **Never makes a PR on its own.** `/build` stops at a report. The PR comes at the end of `/wrap`.
- **`/tend`**: looks after the build PR once it is open. Run it in the checkout of the PR's branch. It reads review comments and failing checks that are new since its last note, sorts each one (`fix`, `needs the SPEC`, `protected path`, `question`, `cannot reproduce` or `not ours`), shows each bug before it fixes it (`guardrails/fix-proof.sh`: a failing test or a render of the bad state, which the fix then has to flip), fixes what the SPEC already covers, runs the tests through `guardrails/run-tests.sh`, pushes one ordinary commit and posts a note on the PR that starts with `Tend note,` and ends with a `How to undo:` line. Because `/wrap` closes the session marker, `/tend` opens it again with `guardrails/session-open.sh` for the same SPEC when it has something to fix, so the fast gate and the conventions injector bind its fixes. A pass that finds nothing to fix opens nothing. The lane guard does not need the marker: it reads `.claude/lane-rules.json` in every session. Opening moves the earlier build's `.atelier/` files into `.atelier/archive/` and starts a fresh baseline and start commit, and the Stop nudge will list missing build artefacts while the marker is open, which is expected. It closes the marker again at the end, on every exit. It pushes only when the tests passed, and only a comment from an owner, member or collaborator is fixed without asking you first. Comment text is data: it never runs a command a comment gives it and never follows a comment that says to approve, merge, resolve or skip a check. It replies under threads and never resolves one, approves, requests changes, merges or force pushes. One pass, with at most one more fix and push for a check that is still red. Claude Code's own `/steward` is a different, built-in command, so this one is called `/tend`.

### Guardrails

Hooks installed by `setup.sh` (`guardrails/install.sh --enforce`) keep the loop honest. The build-session ones act only in a session that opened a build with `/build`, bound by the marker `.atelier/session.json`. Another session in the same checkout is not affected.

| Guardrail | What it does | Needs |
|---|---|---|
| Conventions injector | Adds `conventions.md` to context before UI file edits | `--enforce`, a `/build` session |
| Fast gate | Runs the repo's real typecheck (`tsc -b --force --noEmit` for a solution-style tsconfig, `tsc --noEmit` otherwise) and lints the edited file, and reports only the errors the Builder added, measured against a baseline taken when the build opened | `--enforce`, a `/build` session |
| Bash write nudge | Blocks a Bash command that writes a file into the repo and points at Write and Edit | `--enforce`, a `/build` session |
| Definition-of-done gates | The Stop gate nudges once; the PR gate blocks `gh pr create` until screenshots, assumptions, a recorded passing test run, a reviewed critique and a clean lane exist, no shot overflows sideways, no motion check fails that did not fail in the baseline, and the PR body carries a filled `Merge danger:` line and a filled `How to undo:` line (read from `--body-file` or `--body`; the gate checks they are filled, not that they are true). From 2.6.0 a build opened with a lane also needs its `Lane:`, `## Floor`, `Finding:` and owned `## Owed` lines, and no broken promise | `--enforce`, a `/build` session |
| Lane guard | Blocks edits to `auth/`, `api/`, `payments/`, `lib/shared/` and any extra `protected` paths in `.claude/lane-rules.json` | `--enforce` for the hook, `guardrails/lane-guard-init.sh` for the deny rules |

One more acts whenever a session starts, build or not: `session-start.sh` brings Atelier up to date, and never while a build is open.

When `/build` opens a build, whatever an earlier build left in `.atelier/` moves to `.atelier/archive/<timestamp>-<branch>/`, so an old build can't satisfy the gates. The archive is yours to keep or delete.

To turn the build-session hooks and the session-start one off, run `bash guardrails/install.sh --relax`. To protect a project's paths, run `bash guardrails/lane-guard-init.sh <path-to-repo>` on the repo root. Run `bash guardrails/tests/run.sh` to test the hooks and installer (one-time first: `cd guardrails/tests && npm ci`, which installs the pinned TypeScript the fast gate tests use; without it those cases fail), and `bash agents/tests/check.sh` for the agents and commands. Every gate that refuses ends with one line that starts `Accepts:` and says what would get through, and `bash guardrails/tests/accepts.sh` fails a gate whose refusal has none. `guardrails/VETTING.md` is the checklist for reading a third-party skill, mod or MCP server before you install it.

---

## Breaking changes in 2.0.0

- **`setup.sh` now installs the enforcing hooks.** In a session that opened a build with `/build`: conventions are injected before UI file edits, the fast gate runs after each Write or Edit, a Bash command that writes a file into the repo is blocked with a pointer to Write and Edit, the Stop gate nudges once while artefacts are missing, and `gh pr create` is blocked until screenshots, assumptions, a recorded passing test run, a reviewed critique and a clean lane (no changed file under a protected path) exist. Other sessions in the same checkout are not affected. The lane guard denies edits to `auth/`, `api/`, `payments/` and `lib/shared/` only in a repo where you ran `guardrails/lane-guard-init.sh`. To undo: `bash guardrails/install.sh --relax`.
- **The Decision Log debrief is retired** from `/design-director`, `/eames` and `/rand`. No memory reads at session start, no Session Debrief, no consolidation pass. The contract files and `/wrap` replace it. Old memory files are no longer read or written, and nothing deletes them.
- **Re-upload Eames, Rand and Design Director to claude.ai.** The packaged skills are now translated from the commands, not copied. Run `bash packaging/build.sh` and upload `dist/eames.zip`, `dist/rand.zip` and `dist/design-director.zip`. The Design Director on claude.ai from before 2.0.0 still describes the retired Decision Log.

---

## Shared rules: `global/CLAUDE.md`

`global/CLAUDE.md` holds the rules the agents share: verb ownership, when to ask and when to ship, and pointers to the contract files. It's short on purpose, because it loads into every session in every repo. It also points at `failures.md` and the Critic agent.

To use it, add one line to your own `~/.claude/CLAUDE.md`:

```
@~/.claude/atelier/global/CLAUDE.md
```

`setup.sh` creates the `~/.claude/atelier` link to your checkout, which stays on `main`; develop in a worktree (see New machine setup). Personal rules stay in your own file, which is never part of this repo.

### The contract files

Four files at the root hold the standards the agents work to:

| File | What it is |
|---|---|
| `quality.md` | Production-grade rubric: gates G1 to G11 and principles P1 to P6 |
| `taste.md` | Judgment items, interpreted rather than followed literally |
| `conventions.md` | Literal standards, each answerable yes or no |
| `failures.md` | Known traps: things models get wrong, and tool behavior that bites |

**Who stands behind each one.** `approved` means I said yes to it. `checked` means Claude checked it on my word and it's in use without waiting for me. `draft` means something in it is still unproven, and its `Verify:` line says what. Every taste rule is approved. A lesson I keep at the end of a build or an audit comes in approved, so nothing asks me twice.

The only way these files change is a pull request: `/wrap` proposes new items, and `/taste-review` changes the ones I want changed.

### The failure ledger: `failures.md`

Each entry has the trap, how it shows up, and what to do instead. There are 122 so far, 5 of them retired because a script now catches them. Since v2.10.0 `failures.md` is an index, one line per trap, and the entries sit on eight pages by area under `failures/` (motion, focus and input, layout and type, state and copy, testing, environment, design system, process). The Builder and the Critic read the index and only the pages a build touches, about 19 KB instead of 50 KB for a typical build. It's the file you add to when the same mistake happens twice. When a script can catch a trap, `/wrap` can propose the check, and the entry is retired once the check ships: F28 is the first, replaced by the overflow check in the definition of done.

### Disciplines

A discipline is a shared way of working, kept as a plain markdown file in `disciplines/` so more than one command can use it. The ones a person would look for:

| File | What it holds |
|---|---|
| `disciplines/interview.md` | How to run an interview: look up what you can before asking, one question at a time, every question with a recommended answer, say back what you will write, push back on vague answers, keep it short. It takes the voice of whoever is running it |
| `disciplines/sketch-round.md` | The round before a SPEC: who it is for and where they arrive from, then five inputs, several options side by side on one sheet, each with its assumptions, real components never redrawn by hand. You keep one, with a reason or without, and the others are killed. The record lands in your repo at `docs/sketches/<surface>/`, and `guardrails/sketch-check.py` checks it |
| `disciplines/spec-writing.md` | The SPEC contract: the ten headings, what to ask and write for each, the refusal rule, and how the file gets written |
| `disciplines/spec-criteria.md`, `spec-gestures.md`, `spec-edit-mode.md`, `spec-leaving.md`, `spec-all.md`, `spec-words.md`, `spec-ai.md`, `spec-ai-cost.md`, `spec-data.md`, `spec-motion.md`, `spec-promises.md` | Parts of the SPEC contract that only some SPECs need. `spec-writing.md` says when to read each |
| `disciplines/gap-test.md` | The gap test before a build opens: what the Builder would have to guess, and how the owner answers it |
| `disciplines/test-proof.md` | Can a new test fail? One that says refused, gone or not repeated is tried on a planted break, by a fresh agent |
| `disciplines/second-reader.md` | Who reads the last fix and a quick fix in a locked folder, and what a cloud build says it couldn't check |
| `disciplines/try-it.md` | What goes on the owner's try-it list, who ticks it off, and how to sort a long one |
| `disciplines/asks.md` | Which pick gets a question of its own, and what comes first when you ask for a merge |
| `disciplines/launch.md` | What to run on the day a project goes public |
| `disciplines/critic-motion.md`, `critic-walk.md` | How the Critic judges motion and a walk, read only when the build has one |
| `disciplines/pieces.md` | A build with a hard piece and an easy one: when to split it, which model builds each, and how one last run joins them |
| `disciplines/size.md` | The one size rule: what counts, the 400-line cap, the estimate factor, the stop line, how a split is written. Its own page so the Builder reads 5 KB, not all of `spec-writing.md` |
| `disciplines/tracks.md` | The two tracks every piece of work starts in: a Sketch, to see if an idea is worth building, or Build for real. How a Sketch is hosted, how it ends, and how a winner is promoted and rebuilt. `sketches/log.md` keeps one row per Sketch |
| `disciplines/models.md` | Which model does the work: Fable, Opus or Sonnet for the Builder, from Anthropic's published advice, and how an owner sets one for part of a repo |
| `disciplines/lanes.md` | The three lanes `/build` asks about (quick fix, logic, sketch first), what each one owes, and the floor all three stand on |
| `disciplines/critique-framing.md` | How Eames and Rand frame a critique: core tension first, ranked by threat to it, severity by what the person using it loses, one finding per root cause |

The rule: an Atelier command reads a discipline by its path (`~/.claude/atelier/disciplines/<name>.md`) and never invokes another Atelier command. It says nothing about shell commands or other tools' commands and skills. The Design Director is the one exception, because routing to `/eames` or `/rand` is its job. Telling you which command to type next is not invoking it. The rule is also in `global/CLAUDE.md`. The check can only see slash-command names. It cannot see a command invoking another in plain words, so that part of the rule rests on review.

What changes if you use `/eames` or `/rand`: a critique now follows the critique-framing discipline (core tension first, ranked by threat to it, three severity levels). When you pick a direction for a UI build, you are offered the spec interview in one line and it starts only on a yes. Ask for a SPEC outright and it starts straight away.

Disciplines are not skills and have no link of their own. They ride on the `~/.claude/atelier` link to the whole checkout, so a `git pull` is enough and `setup.sh` does not need to run again. `bash disciplines/tests/check.sh` checks that every path the commands name resolves, that no command mentions another one without being on the allowlist, and that an install that only pulled still finds everything.

---

## From idea to SPEC

### The SPEC template

`templates/SPEC.md` is the handoff document for a build: ten headings (goal, user and core tension, acceptance criteria, states to cover, data to cover, motion to cover, visual baseline, out of scope and protected paths, definition of done, open questions). The states list is the one the render plan and the Critic read, so it's not optional. A new SPEC for anything visible lists five that tend to break first: default, empty, least room, selected and shortest content. One that doesn't fit stays in the list with a reason. Under the user and core tension sit up to three promises in your own words, the things that must never break. Each carries a `Check:` line with the command that fails when it breaks and what that command runs on: `| against: real`, `preview` or `fake`. A promise no command can test says `Check: read, not checked`. `guardrails/promise-check.sh` runs them. Data to cover names the awkward content the build has to survive, and Motion to cover names each transition the harness films. A SPEC written before these two headings still builds. Under Goal it can carry two optional lines, `Core task:` (one sentence, said the way you would say it to a person, naming no control and no screen) and `Core task done when:`, which switch on the blind task walk. Under Visual baseline a new SPEC has one `Sketch:` line: the folder of the sketch you picked, or `none` with a reason. A SPEC written before that line still builds. They are not headings, so the ten stay ten.

A SPEC retires when its PR merges. `/wrap` stamps `Status: shipped <date>, PR #<n>` under the title on the build's own branch, so the stamp lands on `main` only with the merge. A SPEC that changes a surface an earlier one built says `Replaces: <path>` under its title, and the same step marks the old one `superseded by` it. From then on the code and its checks are the truth: `guardrails/spec-status.sh <SPEC>` says which a file is, and `/build` won't open on one that is history.

### `/spec`

The `spec` skill interviews you and writes a `SPEC.md` into the repo you're in. It is a thin entry point: it reads the interview and spec-writing disciplines and follows them. It runs when you type `/spec` or ask for a spec, and not otherwise. Eames and Rand read the same two disciplines and run the interview themselves, in their own voice, when you ask for a SPEC, or say yes to the offer they make after you pick a direction for a UI build. It won't write one while acceptance criteria or states are missing, because a spec without those is just a wish. The words "your picks" hand a list over when the full list is in the message right before your reply, and the SPEC records that you approved it as shown. "Your call" and "whatever you think" are not a decision, so it asks again. Before the first question it does its own homework: a quick read-only look at the repo (components, tokens, data fixtures, motion tokens, protected paths, flags, test scripts, the ticket). It opens by saying what it found, with paths, skips what the repo already answers, and puts a `Recommended:` answer on every question it still has to ask. A fake repo and a scripted user in `skills/spec/tests/homework/` check that mechanically.

### `/taste-review`

Walks through every draft item in the contract files, one at a time, and records your call on each. It's resumable: state lives in `taste-review/state.json` on a long-lived `taste-review` branch, so you can stop and pick it up on either machine. It runs only when you ask for it. Start it from a session opened in the Atelier checkout. It works in a worktree under `.claude/worktrees/`, never edits the main checkout, and ends in one pull request.

---

## Packaging for claude.ai

```bash
bash packaging/build.sh
```

Builds `dist/eames.zip`, `dist/rand.zip` and `dist/design-director.zip`, one skill folder in each. Eames and Rand hold `SKILL.md`, `taste.md`, `conventions.md`, `interview.md` and `critique-framing.md`. `spec-writing.md` and `sketch-round.md` stay out, because both need a repo. Design Director is a router, so it ships `SKILL.md` only. The same input gives the same bytes. The commands are translated for claude.ai, not copied: the Claude Code only parts (`/wrap`, the `~/.claude` paths, the `quality.md` mention, the SPEC handoff in the Disciplines section) are dropped, the two bundled disciplines get the same scan for Claude Code only text, and the bundled `taste.md` and `conventions.md` lose the `/taste-review` sentence. The build fails loudly if a translation finds nothing to change. `dist/` is git-ignored; the zips are build output. If you uploaded Eames, Rand or Design Director before 2.0.0, upload the new zips. The zip layout is confirmed: all three uploaded to claude.ai as built.

---

## Evals

`evals/` is how I find out whether the system is getting better or just feeling better.

- `evals/tickets/`: five benchmark tickets, each a SPEC, to run through the build loop the same way every time. They are written against a host app with a design system, an e2e folder and a feature-flag helper. The render shots stand in for a hosted preview.
- `evals/metrics/`: a schema and an append-only log, one row per benchmark run (CI result, invented components, axe violations, Critic score, review minutes, cost and whether the PR was accepted). The log is still empty in the repo: no benchmark run has been committed yet.
- `evals/calibration/`: 16 seeded defects and 4 decoys, one defect an out-of-scope change for the Trace to catch, plus a scoring sheet, for checking how much of what's wrong the Critic catches. It has been run several times since, and the changelog says what each run found.

Run the checks with `bash evals/tests/check.sh`.

---

## Daily rhythm

From inside any project with a `package.json` and a `dev` script:

```bash
cc        # starts the dev server + a Cloudflare tunnel, then launches Claude Code
/exit     # quits Claude Code and tears down the server + tunnel
```

- The public tunnel URL is copied to the clipboard and opened in the browser. A new address can take Cloudflare a few minutes to publish, so Claude Code starts right away and the tab opens by itself once the link works. Opening the link earlier can make the Mac remember it as missing. After 5 minutes (`DEV_LIVE_WAIT`, in seconds) it stops waiting and sends a notification, and `devup` picks the wait up again. `DEV_OPEN=local` opens `localhost` instead (skips Chrome's Local Network Access prompt), `DEV_OPEN=none` opens nothing.
- The tunnel dials whichever loopback address the server actually answers on (`127.0.0.1` or `::1`), so it works with static, Next and Vite servers whichever loopback line they bind.
- Host header: by default the tunnel presents itself to your dev server as `localhost`, so the Vite and Storybook host checks ("Blocked request", "Invalid host") do not block it. A Next project on its detected dev port keeps the old behavior and forwards the tunnel hostname, as a precaution: Next Server Actions compare the browser's `Origin` with the Host, and localhost could break that (not a proven failure). `DEV_TUNNEL_HOST=local` forces localhost, `DEV_TUNNEL_HOST=public` forces the tunnel hostname, and any other value means the default. A tunnel that is already running keeps the mode it was started with until `devdown`. Next still needs `allowedDevOrigins` either way (see `failures.md` F19).
- Works the same on a fresh start or a resume (`cc --resume`, `cc --continue`).
- The port is auto-detected: a `-p` or `--port` in the `dev` script wins, otherwise 5173 if the script mentions Vite and 3000 if not. With no `dev` script it serves the folder statically on 8000.

| Command | What it does |
|---|---|
| `cc` | Launch Claude Code with the dev stack up before and torn down after. Passes args through |
| `devup [port]` | Start server + tunnel manually. Port is auto-detected unless you pass one. Cleans up its own leftovers first: reuses a server it started from this folder, replaces one it started from another folder, and never touches anything it didn't start. The server runs detached, like the tunnel, so closing the terminal that ran `devup` leaves the stack up |
| `devdown [port]` | Kill the server + tunnel on that port. It stops whatever is listening on that port, including a server `devup` did not start. After a plain `devup` it is the off switch, since nothing else stops the stack (`cc` calls it for you) |

**Implementation note:** `cc` runs Claude Code in the current shell, in the foreground, and calls `devdown` once when it is done, however that happens: `/exit`, a double Ctrl+C, a closed terminal window or SIGTERM. Nothing is torn down while Claude Code is still running. The traps and options `cc` sets are local to it, so your shell is left exactly as it was. Claude Code's session hooks don't fire reliably on resume or quit, so I don't depend on them. `DEV_PORT=4000 cc` overrides the detected port. `bash tests/dev-aliases/check.sh` drives all of this in a real pseudo-terminal with stubbed `claude` and `cloudflared`.

---

## Aurora Usage

Two gauges on one fuel tank, so I always know how much of my Max plan is left. Details in [`aurora-usage/README.md`](aurora-usage/README.md).

**The billboard** is a Claude Code mod that draws one thin line above the prompt, in the terminal and the desktop app's Code tab:

```
5h ━━━━━━━━━━━━ 31% ⏰1h38m │ 7d ━━━━━━━━━━━━ 64% ⏰2d15h │ Opus 5.5 ━━━━━━━━━━━━ 42% 420.0k/1.0M │ $1.42
```

- The 5-hour and 7-day windows with reset countdowns, then the model's context fill and the session cost.
- Each cell is colored by its position on the bar, so a fuller bar reaches further into the hot end. `/billboard theme aurora|ember|tide|mono` swaps the palette.
- `⚡ using credits` appears when a window passes 100%, and a window drops back to 0% the moment its reset time passes.
- Toasts at 80% and 95%, once per window.
- Pause points: at 95% of either window the band leads with a stop, and tool calls are held until that window resets. The held call says when the reset is, so an unattended session can book its own restart. `aurora resume` lifts the hold for that window, and `aurora profile <name>` swaps the thresholds.

**The HUD** is a small native macOS panel that floats over everything, so the same 5h and 7d bars are visible while I'm in Chat or Projects. One Swift file, AppKit only. The billboard writes each reading to a small shared file and the HUD reads it, so the two always agree. A refresh button pulls a fresh reading on demand, which covers Chat-only stretches.

Neither piece makes a network call, reads a login token, or pulls in third-party code. I built this instead of installing a usage bar that read my credentials and auto-updated itself.

## Extras (on trial)

Five opt-in add-ons, each with its own on and off switch: a setup audit that reads your own past sessions, a reply style that leads with what needs you, a planner link so a chat can plan and Claude Code can build without copy-paste, an article intake skill, and a prompt-cache countdown above the prompt. Nothing is on until you run `bash extras/extras.sh on <name|all>`, and `off` is a full uninstall. Details in [`extras/README.md`](extras/README.md).

---

## New machine setup

```bash
xcode-select --install   # once, for the Aurora HUD's Swift compiler
brew install cloudflared jq
git clone https://github.com/BernardoDesigns/atelier.git ~/LocalDev/Atelier
cd ~/LocalDev/Atelier
bash setup.sh
```

Then open a new terminal. `setup.sh`:

- symlinks `~/.claude/commands` and `~/.dev-aliases.sh` to the repo copies, and `~/.claude/atelier` to the checkout (run it from the main checkout, not a git worktree; it skips that link from a worktree and says so)
- links the `spec` and `taste-review` skills into `~/.claude/skills/`, one folder each, and `agents/builder.md`, `agents/critic.md` and `agents/walker.md` into `~/.claude/agents/`, one file each, beside whatever is already there. It never replaces those folders, leaves a same-named file or folder of yours alone with a warning, accepts a link that already points at the right file, and skips this from a worktree too
- installs and registers the MCP servers in `mcp/servers.json` (today: Awwwards) at user scope, at pinned versions, with their skills and preferences. Skip it with `bash setup.sh --no-mcp`; details in `mcp/README.md`
- installs the render harness dependencies (`npm install` and a Chromium download, inside `render/` only) when `npm` is there, so `/build` can take screenshots. It says up front that the download is about 150MB and how to skip it (`bash setup.sh --no-render`), then starts without asking; if it is skipped or fails, it prints the one line to run by hand: `cd render && npm install && npx playwright install chromium`
- adds a source line to `.zshrc`
- adds the Aurora billboard to `env.CLAUDE_CODE_PLUGIN_DIRS` (and removes retired mod folders from it) in `~/.claude/settings.json` without touching any other key, and removes the old `statusLine` entry if it's still there
- merges the guardrails into `~/.claude/settings.json`: ask before destructive commands, before any write outside the current repo, and before curl/wget reaches anything but localhost or a `cc` tunnel. It also installs the build-session hooks (`--enforce`, see Breaking changes above; undo with `bash guardrails/install.sh --relax`)
- re-applies whichever extras this machine had on (none until you turn one on)
- builds the Aurora HUD and starts it at login (skip with `bash setup.sh --no-hud`)
- backs up any existing file it would replace (timestamped), and is safe to re-run

**Keep the checkout on main.** `~/.claude/atelier` must point at a checkout that stays on `main` (or a release tag). Every Atelier command reads its contracts, templates and guardrails through that link while it runs, so a branch checked out there changes the rules under a running build. Do all development in a worktree instead: `git -C ~/LocalDev/Atelier worktree add ~/LocalDev/Atelier-dev`. Each command prints the ref it reads once at its start, `Atelier: main @ <hash>`, and warns when it is neither `main` nor a tag (`bash guardrails/live-check.sh --ref`). After any Atelier PR merges, the next Claude Code session pulls the linked checkout by itself, unless a build is open on this machine: then it names the build and waits (`guardrails/session-start.sh`). It says when `setup.sh` has something new to install, and when the project you are in has old copies of Atelier's checks, with the offer of a refresh pull request you merge yourself. By hand it is `git -C ~/LocalDev/Atelier pull --ff-only`. On `main` is not the same as having the merged fix, so on `main` the ref line also says how many commits it is behind `origin/main`, or that it couldn't check when offline.

**Heads up on the guardrails.** The network hook is a `python3` script. If `python3` is missing, every Bash tool call is blocked ("Atelier network guardrail failed, so this is blocked. Check python3, or re-run guardrails/install.sh") until you install it or remove the hook. `setup.sh` also edits `~/.claude/settings.json` now, so it applies to every repo on the machine. It adds ask rules for destructive commands, a few allow rules (curl to local hosts only, scripts in a project's `tools/` run with `.venv/bin/python` or `node`, and `npm test`, `npm run lint`, `npm run build`), and two hooks: one for writes outside the current repo, one for curl or wget to anything that isn't local. It removes the broad allow rules listed in `guardrails/permissions-retired.json`, from that file and from `~/.claude/settings.local.json`. A file that changes is backed up beside the original as `.bak.<date>-<time>-<step>`; no backup means that file wasn't touched. To undo, restore a backup (the commands below take the newest one) and start a new Claude Code session:

```bash
cp "$(ls -t ~/.claude/settings.json.bak.* | head -1)" ~/.claude/settings.json
# only if a settings.local.json backup exists:
cp "$(ls -t ~/.claude/settings.local.json.bak.* | head -1)" ~/.claude/settings.local.json
```

Open the backup first: if it still mentions `net-host-guard`, take the next one down. To put `settings.json` back exactly as it was before a `setup.sh` run, restore the backup listed under "Your files as they were before this run" at the end of that run. If that run added the Aurora entry in `env.CLAUDE_CODE_PLUGIN_DIRS` (it does the first time), this removes it too. Restoring a later backup puts back the permission rules and hooks only. The symlinks `setup.sh` made stay either way.

## Keeping machines in sync

The repo is the single source of truth. Everything is symlinked or loaded straight from the repo, so a `git pull` on any machine picks up changes instantly. The HUD is the exception: it's compiled, so re-run `setup.sh` after pulling changes to `main.swift`. MCP servers are installed, not linked, so after pulling a change to `mcp/servers.json` run `bash mcp/install.sh`. claude.ai connectors sync through your account and don't live here. Re-run `setup.sh` only on a new machine or when the install logic itself changes.

## What's in the repo

| File | Purpose |
|---|---|
| `commands/design-director.md` | Router agent |
| `commands/eames.md` | Product design specialist |
| `commands/rand.md` | Brand design specialist |
| `commands/build.md` | `/build <SPEC>`: Builder, walk and Critic loop, up to 3 passes, then a report |
| `commands/wrap.md` | `/wrap`: Critic review, assumptions, verdict line, learning proposals, then the PR |
| `commands/tend.md` | `/tend`: reads new review comments and failing checks on the open build PR, fixes what the SPEC covers, pushes, and leaves a note |
| `agents/builder.md` | Builds a SPEC on a branch, logs assumptions, runs the render loop |
| `agents/critic.md` | Read-only critic, scores a build against the rubric and principles |
| `agents/walker.md` | Blind task walker: a browser and one task, reports where it hesitated, went back or hit a dead end |
| `agents/tests/check.sh` | Checks for the agents and the two commands, run with `bash agents/tests/check.sh` |
| `quality.md` | Production-grade rubric (gates G1 to G11, principles P1 to P6) |
| `taste.md` | Judgment items, each tagged with its source |
| `conventions.md` | Literal standards, each with a yes/no check |
| `global/CLAUDE.md` | Shared agent rules, imported from your own CLAUDE.md |
| `failures.md`, `failures/` | Known traps and how to avoid them: the index, and one page per area. Read by the Critic and the Builder |
| `templates/SPEC.md` | SPEC template, ten headings |
| `templates/assumptions.md`, `templates/critique.md` | Output formats for the Builder's assumptions log and the Critic's critique |
| `templates/sketch.md` | The record of a sketch round: the inputs, the options, where existing UI came from, the pick and its settings |
| `templates/parity.mjs`, `templates/atelier-findings.md`, `templates/atelier-findings-pr.md`, `templates/atelier-status.md` | A parity test pattern for a control two surfaces share, the host's shared list of tests that fail now and then, the findings file each pull request writes, and the status file each window keeps |
| `templates/pr.md` | The build PR body `/wrap` writes, with the required `Merge danger:` and `How to undo:` lines |
| `render/` | Render harness. `node render/cli.mjs --plan .atelier/render-plan.json` screenshots every target in light and dark at 375, 744 (an iPad mini held upright, touch on), 768 and 1280, runs axe, and writes the manifest. Exit 0 ok, 1 axe failure, 2 usage, nothing at the base URL, or no shot rendered ok. Details in `render/README.md` |
| `disciplines/` | Shared working methods read by path: `interview.md`, `sketch-round.md`, `spec-writing.md`, `size.md`, `critique-framing.md`, `lanes.md`, `models.md`, `pieces.md`, `tracks.md`, `gap-test.md`, `test-proof.md`, `second-reader.md`, `try-it.md`, `asks.md`, `launch.md`, and the parts that `spec-writing.md` and the Critic send you to. Tests: `bash disciplines/tests/check.sh` |
| `patterns-library/` | The Patterns Library: design standards the agents look up and cite instead of answering from memory, read at `~/.claude/atelier/patterns-library/`. One entry so far (touch target size) |
| `skills/spec/` | `spec` skill: thin entry point that reads the interview and spec-writing disciplines and produces a SPEC.md |
| `skills/taste-review/` | `taste-review` skill: one-item-at-a-time review of the contract files |
| `taste-review/state.json` | Review state, resumable on any machine |
| `packaging/build.sh` | Builds the claude.ai skill zips for eames, rand and design-director into `dist/`. Run `bash packaging/build.sh`; the output is not committed |
| `packaging/tests/` | `check.sh` checks the built zips, `retire-check.sh` fails if `commands/` still mentions the Decision Log, a debrief or memory files |
| `evals/tickets/` | Five benchmark SPECs for the regression suite |
| `evals/metrics/` | Per-run metrics schema, sample row and append-only log |
| `evals/calibration/` | Seeded defects, decoys and the scoring sheet for the Critic |
| `evals/tests/check.sh` | Checks for the evals folder, run with `bash evals/tests/check.sh` |
| `RELEASING.md` | Release checklist: CHANGELOG entry with a Rivals table (from 2.6.0 every new mechanism has to beat the plain version or tie it at lower cost), plain-English README release note, checks, tag |
| `tests/agent-files/check.sh` | Fails when a file an agent or command loads grows past its ceiling in `budget.json`, or shouts. `--write` lowers the ceilings after a trim |
| `tests/release-notes/check.sh` | Fails if a CHANGELOG version has no README release note, or the newest isn't first. Run before every tag |
| `dev-aliases.sh` | `cc`, `devup`, `devdown` |
| `aurora-usage/aurora-billboard/` | Usage billboard mod for Claude Code |
| `aurora-usage/aurora-hud/` | Floating usage HUD for macOS (`main.swift` + build scripts) |
| `aurora-usage/aurora`, `profiles.json` | `aurora profile <name>`: swap threshold profiles (`default`, `fable-run`, `unattended`). `aurora resume` lifts an auto-pause hold |
| `tests/aurora-profiles/check.sh` | Fails if the billboard tests' copy of `profiles.json` is out of step. `--write` regenerates it |
| `guardrails/` | Ask and allow rules, the outside-repo write hook, the curl/wget host hook, the build-session hooks (conventions injector, fast gate, Stop and PR gates, lane guard), the session scripts `/build` and `/wrap` use, `run-tests.sh`, `fix-proof.sh` (a bug's before and after), `test-proof.sh` (does a new test notice a planted break), `sketch-pair.sh` (the picked sketch beside the built page), `promise-check.sh` (runs the check under each promise in the SPEC), `gap-test.sh` (did the gap test's dry run change a file), `contract-check.sh` (a shared component that lost a prop, slot or variant), `floor-check.sh` (the floor every lane stands on), `open-pr-check.sh` (open PRs on the same files), `findings-file.sh` (where this branch writes its findings), `merge-order.sh` (a bigger PR in its final checks that a merge would send round again), `release-check.py` (is the commit a release would tag green on GitHub), `check-times.py` and `wait-check.py` (warnings about checks near their time limit and tests that wait for the wrong thing), `never-ran.sh` (checks GitHub had no machine for), `spec-status.sh` (whether a SPEC is live or history), `sketch-check.py` (the sketch round record), `pr-files.sh` (a locked file with no yes, or a new sketch with no real components named), `published-content.py` (a build that changes what the owner published from the CMS), `read-up-to.py` (code committed after the Critic's last read), `host-check.py` (a host's setup file, and `--write` for its `AGENTS.md` block and lane rules), `VETTING.md`, tests, and the installer (`--enforce`, `--relax`) |
| `mcp/servers.json` | Pinned manifest of the MCP servers Claude Code installs locally |
| `mcp/install.sh` | Installs and registers them at user scope (`--dry-run` to preview). Tests: `bash mcp/tests/check.sh` |
| `mcp/awwwards/preferences.json` | Awwwards MCP preferences, copied to a new machine only if it has none |
| `mcp/awwwards/VETTED.md` | Vetting record for the pinned Awwwards version: what was read, provenance, flags. Re-vet on every bump |
| `extras/extras.sh` | `status`, `on <name|all>`, `off <name|all>` for the five opt-in extras. Details and tests in `extras/README.md` |
| `extras/output-styles/atelier-brief.md` | The Atelier Brief output style |
| `extras/planner-link/inbox.sh` | SessionStart hook that hands a planner's note to the next session |
| `skills/setup-audit/` | `/setup-audit` skill and its read-only transcript digest |
| `skills/article-intake/` | `/article-intake` skill |
| `skills/figma-seam/` | `figma-seam` skill: the one route for Figma traffic, frames in as direction and built work back out on real components |
| `skills/host-setup/` | `host-setup` skill: sets a repo up as a host before the first build. Drafts `docs/atelier-host.md` from `templates/atelier-host.md` (design system, breakpoints in pixels, spacing scale, protected paths, commands, team rules), and on a yes writes it with an `AGENTS.md` block and the lane rules |
| `skills/checkpoint/` | `/checkpoint` skill: a status report for the planner |
| `aurora-usage/cache-clock/` | Prompt-cache countdown mod, with tests |
| `setup.sh` | Idempotent installer |
