"""Original listening items, part B (FIB, HCS, MCSA). Written for this
project; not copied or adapted from any commercial question bank.
In FIB scripts, [word] marks a gap; the spoken audio contains the word."""

LFIB = [
    dict(
        id="lfib-0001", topic="agriculture", difficulty=0.45, speed=1.0, speaker=19,
        text=(
            "Farmers have rotated crops for centuries, but the practice is receiving new "
            "[attention] from scientists. Growing beans or peas in one season adds nitrogen to "
            "the soil, which [reduces] the need for artificial fertiliser the following year. "
            "Rotation also interrupts the life cycle of pests that [specialise] in a single crop. "
            "The main obstacle is economic, because the most [profitable] crop is often the one "
            "farmers would prefer to grow every year. Prices for beans are often lower, and "
            "switching crops can require different machinery and new buyers. Some governments "
            "now offer payments to farmers who adopt longer rotations, arguing that healthier "
            "soil benefits everyone, not only the farmer who owns the field."
        ),
    ),
    dict(
        id="lfib-0002", topic="neuroscience", difficulty=0.55, speed=1.05, speaker=73,
        text=(
            "Sleep is not simply a period of rest for the brain. During deep sleep, the brain "
            "[replays] patterns of activity from the day, and this appears to help "
            "[consolidate] new memories. Sleep also seems to support the removal of waste "
            "[products] that build up while we are awake. Even a single night of poor sleep can "
            "affect [concentration], although the long-term effects of mild sleep loss are "
            "still being investigated. Researchers also note large differences between "
            "individuals. Some people function well on six hours, while others need nine, and "
            "the amount we need changes as we age. Teenagers, for example, tend to fall asleep "
            "later in the evening, which is one reason some schools have experimented with "
            "starting lessons later in the morning."
        ),
    ),
    dict(
        id="lfib-0003", topic="business", difficulty=0.5, speed=0.95, speaker=120,
        text=(
            "Small businesses often fail not because their products are poor, but because they "
            "run out of cash. A company can be [profitable] on paper while still lacking the "
            "money to pay its suppliers this month. Customers may take sixty days to pay their "
            "[invoices], while rent and wages are due immediately. For this reason, advisers "
            "recommend a detailed cash flow [forecast], updated every week, and a "
            "[reserve] that would cover at least three months of essential costs. Some owners "
            "also negotiate shorter payment terms with their customers, or offer a small "
            "discount for early payment. These measures may slightly reduce income, but they "
            "make it far less likely that a temporary shortage of cash will close an otherwise "
            "healthy business."
        ),
    ),
    dict(
        id="lfib-0004", topic="art history", difficulty=0.6, speed=1.0, speaker=205,
        text=(
            "Many famous paintings looked very different when they were first completed. Over "
            "time, varnish turns yellow and dirt [accumulates] on the surface. Some pigments "
            "also change colour, so that a sky painted in bright blue may now appear almost "
            "[grey]. Conservators use chemical analysis to identify the original "
            "[materials], but restoration remains [controversial], because removing later layers "
            "can never be fully reversed. Experts therefore disagree about how far to go. "
            "Some argue that a painting should be returned as closely as possible to the "
            "artist's intention, while others believe that the marks of time are part of its "
            "history and should be respected. Most museums now prefer cautious treatment and "
            "detailed records of every intervention."
        ),
    ),
    dict(
        id="lfib-0005", topic="transport", difficulty=0.5, speed=1.05, speaker=280,
        text=(
            "Electric buses are spreading quickly in cities around the world. They produce no "
            "exhaust on the street, which [improves] local air quality, and they are much quieter "
            "than diesel vehicles. Their purchase price is higher, but [maintenance] costs tend "
            "to be lower because electric motors have fewer moving parts. The greatest "
            "[challenge] is charging, since a large fleet needs a reliable [supply] of power at "
            "the depot overnight. Transport authorities must work closely with electricity "
            "companies to upgrade local networks, and some cities install fast chargers at the "
            "end of busy routes so that buses can top up during short breaks. Planning these "
            "systems carefully is essential, because a bus that runs out of power in traffic "
            "causes far more disruption than a late diesel vehicle."
        ),
    ),
]

HCS = [
    dict(
        id="hcs-0001", topic="anthropology", difficulty=0.5, speed=1.0, speaker=33,
        script=(
            "For much of human history, people did not tell time by clocks but by tasks. A "
            "farmer might say that something took as long as boiling a pot of rice, or that work "
            "began when the cows were milked. Historians call this task orientation. With the "
            "spread of factories in the eighteenth and nineteenth centuries, employers needed "
            "large numbers of workers to start and stop together, so time became measured in "
            "hours and paid by the hour. Workers who were used to task time often resisted this "
            "change, and factories used bells, fines and clocks to enforce punctuality. Some "
            "researchers argue that our modern anxiety about wasting time is partly a legacy of "
            "this transition."
        ),
        options={
            "A": "Factories adopted task-based time because workers preferred it, and clocks were introduced only much later.",
            "B": "People once measured time by tasks, but factories required synchronised hourly work, enforced against resistance, a shift that may underlie modern concern about wasting time.",
            "C": "Historians have shown that farmers worked longer hours than factory workers, which explains modern anxiety about time.",
            "D": "Clocks were invented to help farmers cook and milk cows more efficiently.",
        },
        correct="B",
        distractors={
            "A": "Reverses the history: factories replaced task time with clock time.",
            "C": "The lecture does not compare working hours.",
            "D": "Clocks are not said to have been invented for farm tasks.",
        },
    ),
    dict(
        id="hcs-0002", topic="environmental science", difficulty=0.55, speed=1.05, speaker=90,
        script=(
            "Planting trees is often promoted as a simple solution to climate change, and "
            "forests do store large amounts of carbon. But where and how trees are planted "
            "matters a great deal. Planting a single fast-growing species over a large area can "
            "reduce biodiversity and may use up scarce water. In grasslands and peat bogs, which "
            "already store carbon in their soils, planting trees can even release carbon. "
            "Researchers therefore recommend protecting existing forests first, restoring "
            "degraded land with a mix of native species, and involving local communities, who "
            "are more likely to look after trees that benefit them."
        ),
        options={
            "A": "Tree planting is ineffective against climate change and should be abandoned in favour of protecting grasslands.",
            "B": "Fast-growing single species are the most efficient way to store carbon on any land.",
            "C": "Tree planting can help, but poorly chosen sites and species can harm biodiversity, water or soil carbon, so protecting existing forests and restoring land with native species and local involvement is recommended.",
            "D": "Local communities often damage newly planted forests, so planting should be managed by governments.",
        },
        correct="C",
        distractors={
            "A": "The speaker says forests do store carbon; planting is not dismissed.",
            "B": "Single-species planting is criticised.",
            "D": "Communities are presented as helpful, not harmful.",
        },
    ),
    dict(
        id="hcs-0003", topic="education", difficulty=0.45, speed=0.95, speaker=144,
        script=(
            "When students receive both a grade and written comments on their work, many of them "
            "look only at the grade. Several classroom studies have found that comments alone "
            "lead to more improvement on the next task than a grade alone or a grade combined "
            "with comments. The explanation seems to be that a grade invites comparison with "
            "classmates, while comments direct attention to the work itself. Some schools now "
            "return comments first and reveal grades a few days later, after students have "
            "responded to the feedback."
        ),
        options={
            "A": "Grades motivate students more than comments, so teachers should give grades first.",
            "B": "Studies suggest comments without grades produce more improvement because grades encourage comparison, so some schools delay grades until students have used the feedback.",
            "C": "Students prefer written comments, but grades are needed for comparison between classmates.",
            "D": "Combining grades with comments is the most effective approach in every study.",
        },
        correct="B",
        distractors={
            "A": "The studies found the opposite.",
            "C": "Student preferences are not discussed.",
            "D": "Grade plus comments did not outperform comments alone.",
        },
    ),
    dict(
        id="hcs-0004", topic="materials science", difficulty=0.6, speed=1.0, speaker=260,
        script=(
            "Concrete is the most widely used building material on Earth, and making cement, its "
            "key ingredient, releases a large share of global carbon dioxide emissions. Much of "
            "this comes not from fuel but from the chemistry itself: heating limestone releases "
            "carbon dioxide. Engineers are pursuing several approaches. Some replace part of the "
            "cement with industrial by-products or certain clays. Others inject captured carbon "
            "dioxide into fresh concrete, where it becomes mineral. None of these methods is yet "
            "cheap enough to be used everywhere, and building codes are slow to accept new "
            "mixtures."
        ),
        options={
            "A": "Cement emissions come mainly from burning fuel, which electric kilns will soon eliminate.",
            "B": "Concrete production will decline because building codes now ban traditional cement.",
            "C": "Captured carbon dioxide makes concrete weaker, so it cannot be used in buildings.",
            "D": "Cement causes large emissions, partly from the chemistry of heating limestone; engineers are testing substitute materials and carbon injection, but cost and slow-changing building codes limit adoption.",
        },
        correct="D",
        distractors={
            "A": "Much of the emission comes from chemistry, not fuel; electric kilns are not mentioned.",
            "B": "Codes are said to be slow to accept new mixtures, not to ban cement.",
            "C": "Strength is not discussed.",
        },
    ),
    dict(
        id="hcs-0005", topic="media studies", difficulty=0.55, speed=1.05, speaker=350,
        script=(
            "People often assume that misinformation spreads mainly because of automated "
            "accounts. Studies of social media sharing paint a more complicated picture. False "
            "stories frequently travel further and faster than accurate ones, and much of this "
            "spread is driven by ordinary users. One reason appears to be novelty: false stories "
            "are often more surprising, and surprising content is more likely to be shared. "
            "Researchers have found that simply asking people to consider whether a headline is "
            "accurate, before they share it, can reduce the sharing of false content. This "
            "kind of prompt is cheap to introduce and does not require anyone to decide what "
            "is true, which makes it attractive to platforms. However, its effects in "
            "experiments are modest, so researchers see it as one tool among several rather "
            "than a complete solution."
        ),
        options={
            "A": "Automated accounts are responsible for nearly all misinformation, so removing them would solve the problem.",
            "B": "Accurate stories spread faster because people value reliable information.",
            "C": "False stories often spread further, largely through ordinary users attracted by novelty, and prompting people to think about accuracy before sharing can reduce this.",
            "D": "Researchers recommend banning surprising headlines on social media.",
        },
        correct="C",
        distractors={
            "A": "The speaker says ordinary users drive much of the spread.",
            "B": "False stories are said to travel further and faster.",
            "D": "No ban is recommended; accuracy prompts are.",
        },
    ),
]

MCSA = [
    dict(
        id="lmcs-0001", topic="zoology", difficulty=0.45, speed=1.0, speaker=24,
        script=(
            "Octopuses are remarkable problem solvers. In laboratories they have opened jars, "
            "escaped from tanks and learned to recognise individual keepers. What makes this "
            "surprising is their biology. Most of an octopus's neurons are located not in its "
            "brain but in its arms, which can respond to touch and taste with considerable "
            "independence. Octopuses also live only a year or two and receive no care from their "
            "parents, so almost everything they know must be learned quickly by themselves. "
            "In most animals, complex intelligence is associated with long lives and social "
            "learning, which makes the octopus a puzzle for biologists."
        ),
        question="What does the speaker find surprising about octopus intelligence?",
        options={
            "A": "It develops despite a short life, no parental teaching and neurons spread through the arms.",
            "B": "It depends on learning from older octopuses.",
            "C": "It is limited to recognising keepers.",
            "D": "It comes from an unusually large central brain.",
        },
        correct="A",
        distractors={
            "B": "They receive no care from parents and learn by themselves.",
            "C": "They also open jars and escape tanks.",
            "D": "Most neurons are in the arms, not the brain.",
        },
    ),
    dict(
        id="lmcs-0002", topic="economics", difficulty=0.5, speed=1.05, speaker=66,
        script=(
            "A minimum wage sets the lowest hourly pay that employers may legally offer. Basic "
            "economic theory predicts that raising it will reduce employment, because labour "
            "becomes more expensive. Yet many studies of moderate increases have found small or "
            "no effects on the number of jobs. One explanation is that, in many local labour "
            "markets, employers have some power to set wages below what workers would earn in a "
            "fully competitive market. In that situation, a modest minimum wage can raise pay "
            "without reducing employment."
        ),
        question="Why, according to the speaker, might a moderate minimum wage increase not reduce employment?",
        options={
            "A": "Employers usually pay more than the minimum anyway.",
            "B": "Governments subsidise the extra cost for employers.",
            "C": "Employers may have power to keep wages below competitive levels.",
            "D": "Basic economic theory predicts higher employment.",
        },
        correct="C",
        distractors={
            "A": "Not stated.",
            "B": "Subsidies are not mentioned.",
            "D": "Basic theory predicts lower employment.",
        },
    ),
    dict(
        id="lmcs-0003", topic="geology", difficulty=0.55, speed=0.95, speaker=133,
        script=(
            "Earthquake prediction, in the sense of naming the day and place of a future "
            "earthquake, is not currently possible. What seismologists can do is estimate "
            "probabilities: the chance that a region will experience strong shaking over the "
            "next few decades. Some countries also operate early warning systems. These detect "
            "the first, faster waves from an earthquake that has already started and send alerts "
            "seconds before the stronger shaking arrives, which can be enough to stop trains or "
            "allow people to take cover."
        ),
        question="What do early warning systems do, according to the speaker?",
        options={
            "A": "They predict the exact day of a future earthquake.",
            "B": "They detect the first waves of a quake already under way and give a few seconds' warning.",
            "C": "They calculate long-term probabilities for each region.",
            "D": "They prevent strong shaking from reaching cities.",
        },
        correct="B",
        distractors={
            "A": "The speaker says this is not currently possible.",
            "C": "That describes probability estimates, a different activity.",
            "D": "They warn; they do not prevent shaking.",
        },
    ),
    dict(
        id="lmcs-0004", topic="music", difficulty=0.5, speed=1.0, speaker=199,
        script=(
            "Why does some music give listeners a feeling of chills? Researchers who scanned the "
            "brains of volunteers listening to their favourite pieces found activity in reward "
            "areas that also respond to food. Interestingly, some of this activity occurred "
            "before the most moving moment, as listeners anticipated a change they expected. "
            "This suggests that part of the pleasure of music comes from predictions about what "
            "will happen next, and from the moment those predictions are confirmed or "
            "pleasantly surprised. Composers seem to understand this intuitively. They "
            "establish a pattern, delay its expected resolution, and then deliver it at the "
            "right moment. Listeners who know a style of music well are especially sensitive "
            "to these patterns, which may explain why the same piece can move one person deeply "
            "and leave another unaffected."
        ),
        question="What does the research suggest about the pleasure of music?",
        options={
            "A": "It is unrelated to the brain's reward system.",
            "B": "It occurs only after the loudest part of a piece.",
            "C": "It is strongest with unfamiliar music.",
            "D": "It partly comes from anticipating what will happen next.",
        },
        correct="D",
        distractors={
            "A": "Reward areas were active.",
            "B": "Activity occurred before the most moving moment.",
            "C": "Volunteers listened to favourite pieces.",
        },
    ),
    dict(
        id="lmcs-0005", topic="nutrition", difficulty=0.5, speed=1.05, speaker=275,
        script=(
            "Food labels in many countries now show the amount of sugar, fat and salt per "
            "serving. The difficulty is that serving sizes are chosen by manufacturers and are "
            "often smaller than the amount people actually eat. A packet of biscuits may list a "
            "serving as two biscuits, while most people eat four or five. For this reason, "
            "nutrition experts recommend comparing products using the values per hundred grams, "
            "which are standard across brands. This makes it easy to see, for example, that "
            "one breakfast cereal contains twice as much sugar as another, even if their "
            "packets suggest very different portions. Some countries also add simple colour "
            "codes to the front of packages, so that shoppers can make quick comparisons "
            "without reading the detailed table."
        ),
        question="Why do experts recommend comparing values per hundred grams?",
        options={
            "A": "Because they are standard across brands, unlike serving sizes.",
            "B": "Because manufacturers are required to use realistic serving sizes.",
            "C": "Because per-serving values exclude sugar.",
            "D": "Because most people eat exactly one serving.",
        },
        correct="A",
        distractors={
            "B": "Serving sizes are chosen by manufacturers and are often unrealistic.",
            "C": "Per-serving values include sugar.",
            "D": "The speaker says people eat more than a serving.",
        },
    ),
]
