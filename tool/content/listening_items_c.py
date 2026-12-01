"""Original listening items, part C (SMW, HIW, WFD). Written for this
project; not copied or adapted from any commercial question bank.
SMW: the final [words] are replaced by a beep in the audio.
HIW: `spoken` is the audio; `display` differs in some words (same length)."""

SMW = [
    dict(
        id="smw-0001", topic="biology", difficulty=0.45, speed=1.0, speaker=15,
        text=(
            "Plants cannot move away from danger, so they have developed other defences. Some "
            "produce bitter chemicals that make their leaves unpleasant to eat. Others grow "
            "thorns or tough, waxy surfaces. Remarkably, when certain plants are attacked by "
            "insects, they release scents into the air that attract the predators of those "
            "insects. In effect, the plant is calling for [help]"
        ),
        options={"A": "help", "B": "water", "C": "sunlight", "D": "rain"},
        correct="A",
    ),
    dict(
        id="smw-0002", topic="history", difficulty=0.5, speed=1.05, speaker=80,
        text=(
            "The printing press did not spread knowledge overnight. Early printed books were "
            "expensive, and most people could not read. Over the following century, however, "
            "the cost of books fell, schools multiplied and literacy slowly rose. The real "
            "revolution was therefore not a single invention but a long process in which "
            "technology, education and economics developed [together]"
        ),
        options={"A": "separately", "B": "together", "C": "overnight", "D": "backwards"},
        correct="B",
    ),
    dict(
        id="smw-0003", topic="psychology", difficulty=0.55, speed=0.95, speaker=160,
        text=(
            "When people are offered too many options, such as dozens of flavours of jam, they "
            "sometimes find it harder to choose and feel less satisfied with their decision. "
            "Later studies found that this effect is not universal; it depends on how well "
            "people know what they want. Still, for shoppers who are unsure, a smaller range "
            "can make choosing [easier]"
        ),
        options={"A": "slower", "B": "impossible", "C": "easier", "D": "more expensive"},
        correct="C",
    ),
    dict(
        id="smw-0004", topic="engineering", difficulty=0.5, speed=1.0, speaker=240,
        text=(
            "Bridges expand on hot days and contract on cold ones. If this movement were "
            "prevented, the forces involved could crack the concrete or bend the steel. "
            "Engineers therefore build in small gaps, called expansion joints, which you can "
            "often feel as a bump when you drive across. Those bumps are not a defect; they "
            "allow the bridge to [move safely]"
        ),
        options={"A": "carry more traffic", "B": "move safely", "C": "stay warm", "D": "be repaired"},
        correct="B",
    ),
    dict(
        id="smw-0005", topic="economics", difficulty=0.6, speed=1.05, speaker=330,
        text=(
            "Economists distinguish between goods that one person's use reduces for others, "
            "like a sandwich, and goods that many people can enjoy at once, like a public "
            "fireworks display or a lighthouse that guides every passing ship. With the second kind, people can benefit without paying, so "
            "private sellers struggle to make a profit. This is one reason why such goods are "
            "often provided by [governments]"
        ),
        options={"A": "governments", "B": "restaurants", "C": "children", "D": "competitors"},
        correct="A",
    ),
]

HIW = [
    dict(
        id="hiw-0001", topic="geography", difficulty=0.45, speed=1.0, speaker=28,
        spoken=(
            "Deserts are defined by low rainfall, not by heat. Antarctica, for example, receives "
            "so little precipitation that it is classed as the largest desert on Earth, even "
            "though it is extremely cold."
            " Many deserts also experience large temperature changes between day and night, because dry air and clear skies allow heat to escape quickly after sunset."
        ),
        display=(
            "Deserts are defined by low rainfall, not by sand. Antarctica, for example, receives "
            "so little precipitation that it is classed as the smallest desert on Earth, even "
            "though it is extremely cold."
            " Many deserts also experience large temperature changes between day and night, because dry air and clear skies allow heat to escape quickly after sunset."
        ),
    ),
    dict(
        id="hiw-0002", topic="medicine", difficulty=0.5, speed=1.05, speaker=95,
        spoken=(
            "Vaccines train the immune system to recognise a particular threat. Most contain a "
            "weakened or harmless part of a virus, which prompts the body to produce antibodies "
            "without causing serious illness."
            " After vaccination, memory cells remain in the body for months or years, so the immune system can respond quickly if it meets the real infection later."
        ),
        display=(
            "Vaccines train the immune system to remember a particular threat. Most contain a "
            "weakened or harmless part of a virus, which prompts the body to produce hormones "
            "without causing mild illness."
            " After vaccination, memory cells remain in the body for months or years, so the immune system can respond quickly if it meets the real infection later."
        ),
    ),
    dict(
        id="hiw-0003", topic="sociology", difficulty=0.5, speed=0.95, speaker=170,
        spoken=(
            "Cities have grown rapidly over the past century. More than half of the world's "
            "population now lives in urban areas, and that share is expected to rise further, "
            "especially in Africa and Asia."
            " This growth creates opportunities for jobs and education, but it also puts pressure on housing, transport and clean water, particularly where planning has not kept pace."
        ),
        display=(
            "Cities have grown slowly over the past century. More than half of the world's "
            "population now lives in urban areas, and that share is expected to fall further, "
            "especially in Africa and Asia."
            " This growth creates opportunities for jobs and education, but it also puts pressure on housing, transport and clean water, particularly where planning has not kept pace."
        ),
    ),
    dict(
        id="hiw-0004", topic="physics", difficulty=0.55, speed=1.0, speaker=250,
        spoken=(
            "Sound travels faster in water than in air, because the molecules are closer "
            "together and pass vibrations along more quickly. Whales use this property to "
            "communicate across very large distances."
            " Scientists also use underwater sound to map the sea floor, sending pulses downward and measuring how long the echoes take to return to the ship."
        ),
        display=(
            "Sound travels slower in water than in air, because the molecules are closer "
            "together and pass vibrations along more quickly. Dolphins use this property to "
            "communicate across very short distances."
            " Scientists also use underwater sound to map the sea floor, sending pulses downward and measuring how long the echoes take to return to the ship."
        ),
    ),
    dict(
        id="hiw-0005", topic="business", difficulty=0.5, speed=1.05, speaker=360,
        spoken=(
            "Many start-ups fail within their first five years. Common reasons include running "
            "out of money, misjudging demand and building a product before checking whether "
            "customers actually want it."
            " Founders are often advised to test a simple version of their idea with real users first, and to keep costs low until there is clear evidence that people will pay."
        ),
        display=(
            "Many start-ups fail within their first ten years. Common reasons include running "
            "out of staff, misjudging demand and building a product before checking whether "
            "customers actually want it."
            " Founders are often advised to test a simple version of their idea with real users first, and to keep costs low until there is clear evidence that people will pay."
        ),
    ),
]

WFD = [
    dict(id="wfd-0001", topic="campus", difficulty=0.4, speed=1.0, speaker=45,
         sentence="The library will extend its opening hours during the examination period."),
    dict(id="wfd-0002", topic="science", difficulty=0.5, speed=1.05, speaker=110,
         sentence="Researchers compared the results of several independent studies."),
    dict(id="wfd-0003", topic="economics", difficulty=0.5, speed=0.95, speaker=190,
         sentence="Rising interest rates usually reduce demand for new housing."),
    dict(id="wfd-0004", topic="campus", difficulty=0.45, speed=0.9, speaker=290,
         sentence="Students must submit their assignments through the online portal."),
    dict(id="wfd-0005", topic="environment", difficulty=0.55, speed=0.9, speaker=380,
         sentence="Renewable energy has become cheaper than many traditional sources."),
]
