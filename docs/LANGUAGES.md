# Languages and culture groups (design, 1 Dec 2026)

Owner's decisions, sorted by the owner with Claude on 1 December 2026.
Gemini builds this; nothing here needs another design question unless
noted under "Ask before building".

## 1. What was decided

- **Culture and language are separate things** (as in EU5). Every culture
  speaks one language; some languages are shared by several cultures
  (Castilian by Castilians and Andalusians), most are not.
- **Culture groups** replace today's broad families (the third column of
  `data/map/cultures.txt`). The owner sorted them himself.
- **Language does three things:** easier rule over people who speak your
  language; better diplomacy and marriages between courts that share a
  language; and a **court language** for every country.
- **Court language is a law.** Changing it costs time and nobles' loyalty.
  **Prestige languages** (Latin, Classical Arabic, Classical Persian,
  Church Slavonic, Classical Chinese and others) have no speakers but
  carry extra weight.
- **Cultures change over time** through events and conditions (for
  example, Andalusi fading after Granada falls).

## 2. The data (ready, in this pull request)

| File | What it holds |
|---|---|
| `data/map/culture_groups.txt` | `culture \| group` for all 277 cultures. 58 groups. |
| `data/map/languages.txt` | `id \| Name \| language family \| spoken or prestige`: 217 spoken languages, 13 prestige languages, 35 language families. |
| `data/map/culture_languages.txt` | `culture \| language` for all 277 cultures. |

Changes to the groups compared with today's families:
- New **maghrebi**: Algerian, Moroccan, Tunisian, Libyan, Maltese, Andalusi
  (taken out of arab).
- **turkic** split into **oghuz** (Turkish, Turkmen, Azeri), **kipchak**
  (Crimean Tatar, Volga Tatar, Nogai, Bashkir, Kumyk, Chuvash),
  **central_asian_turkic** (Uzbek, Chagatai, Moghul, Kyrgyz, Uyghur; the
  owner wants these kept together) and **siberian_turkic** (Siberian Tatar,
  Yakut).
- Every other group is unchanged.

The language family is used only for the "related language" steps in the
rules below, and for display.

Notes on the data (history, for `docs/HISTORY_NOTES.md`):
- Uzbeks of 1453 are Abu'l-Khayr's steppe nomads and spoke Kipchak; they
  take Chagatai later (a culture-change event, section 5).
- Chuvash is Oghur (old Bulgar) Turkic, kept in the kipchak group for its
  Volga neighbours.
- Ahom is a Tai language, Nivkh an isolate and Kafa Omotic, though their
  culture groups say otherwise; the language families are right.
- Ladino (Sephardi) is Romance and Judeo-Arabic (Mizrahi) Semitic: kept as
  their own languages.

## 3. Rules

Every pop speaks its culture's language. Every country has a **primary
language** (its primary culture's) and a **court language** (a law, below).
"Your languages" means the primary language and, if it is spoken, the
court language.

Numbers are starting values; tune them with the balance games.

**Rule over speakers** (owner's pick "easier rule over speakers")
- Pops speaking one of your languages: satisfaction +0.02, and they count
  as "same family" for the existing non-accepted culture penalties (tax
  0.90 instead of 0.80, manpower 0.80 instead of 0.50).
- Pops speaking a language of the same language family: no change.
- Pops speaking an unrelated language: satisfaction −0.02.
- Assimilation toward your primary culture: ×1.5 for speakers of your
  languages, ×1.0 for the same language family, ×0.6 otherwise.
- Cultural Separatists: strength ×0.75 where they speak one of your
  languages.

**Diplomacy and marriages**
- Same court language: opinion +10, marriage acceptance +10.
- Court languages of the same language family: opinion +5.
- Both courts use the same prestige language (two Latin courts, two
  Persian courts): opinion +10 as above; these are the old "republic of
  letters" ties.

**Court language law**
- Choices: the primary language; any spoken language of at least 15% of
  the realm's pops; or a prestige language the state religion allows:

| Prestige language | Allowed for |
|---|---|
| Latin | Catholic, Hussite |
| Classical Arabic | any Muslim faith |
| Classical Persian | any Muslim faith, Zoroastrian, or 10%+ Iranian-language pops |
| Church Slavonic | Orthodox with a Slavic primary language |
| Byzantine Greek | Orthodox |
| Classical Chinese | Confucian, Mahayana, Daoist, Shinto |
| Sanskrit | Hindu, Jain |
| Pali | Theravada |
| Classical Tibetan | Tibetan Buddhist, or a Mongolic primary language |
| Ge'ez | Ethiopian |
| Syriac | Syriac, Nestorian |
| Coptic | Coptic |
| Hebrew | never a court language (exists for Jewish pops and events) |

- **Changing it:** 24 months of transition, with no court-language
  bonuses during it; nobles' loyalty −10 once; no new change for 20
  years. Events may change it for free.
- **A spoken court language** also counts as one of your languages for
  rule over speakers.
- **A prestige court language** gives prestige +0.5 a month (scale to the
  game's prestige units), clergy loyalty +5, and the diplomacy bonus with
  other courts using it. Its cost: it is nobody's mother tongue, so only
  the primary language counts as yours for rule over speakers.
- **AI:** keeps the historical court language unless another choice
  clearly pays (the same rule as for other laws in G15: only when it
  benefits, never at random).

## 4. Court languages on 30 May 1453

Everyone not listed: their primary language.

| Court language | Countries |
|---|---|
| Latin | Papal States, Poland, Hungary, and Catholic prince-bishoprics and abbeys of the Empire |
| Classical Persian | Timurids, Aq Qoyunlu, Qara Qoyunlu, Delhi, Bahmani, Bengal, Gujarat, Malwa, Jaunpur and the other Indian sultanates |
| Classical Arabic | Mamluks, Granada, Morocco, Tlemcen, Hafsid Tunis, Mali, Songhai, Kilwa and the Swahili sultanates, Yemen and the other Arab states |
| Turkish | Ottoman Empire (Persian and Arabic are its literary languages; a later event may swap) |
| Kipchak | Crimea, Nogai Horde, Kazan, Kasimov, the Great Horde |
| Russian | Muscovy, Tver, Novgorod, the other Russian principalities (Church Slavonic is their church language) |
| Ruthenian | Lithuania (its chancery language) |
| Czech | Bohemia |
| Catalan | Aragon |
| Aragonese | Navarre |
| Greek | Trebizond, Morea |
| Venetian | Venice |
| Classical Chinese | Ming, Joseon, Dai Viet, Ashikaga (kanbun) |
| Classical Tibetan | Tibetan states |
| Sanskrit | Vijayanagara |
| Ge'ez | Ethiopia |
| Javanese | Majapahit |
| Malay | Malacca |
| Mongolian | Northern Yuan |
| Oirat | Oirats |

## 5. Cultures that change

New effects (event words, alongside the Phase 14 vocabulary):
`culture_convert = from:to` (in the event's provinces or the whole
country), `country_culture = to` (a country's primary culture changes),
`court_language = id` (free change).

Historical changes to write as events (each with conditions, as in the
Phase 14 events):
- **Andalusi**: once Granada falls, Andalusi pops under a Christian ruler
  slowly become Castilian (the Moriscos), and those who flee to the Maghreb
  become Moroccan, Algerian or Tunisian.
- **Novgorodian → Russian**: 20 years after Muscovy (or Russia) takes
  Novgorod.
- **Uzbek speaks Chagatai**: once the Uzbeks hold Samarkand or Bukhara
  (their language switches; their culture stays Uzbek).
- **Turkmen → Turkish**: Turkmen in Anatolian provinces held by the
  Ottomans for 50 years.
- **Ottoman court**: an optional event after 1520 that lets the Ottomans
  move between Turkish and Classical Persian.

Ask the owner (multiple choice, one at a time) before adding others.

## 6. Screens

No new window. Show the language as:
- the court language as a law in the Government window (same look as the
  other laws);
- a line in the People tab and the Religion and Culture window ("speaks
  Castilian");
- the court language in the country tooltip in Diplomacy;
- the reasons in the math tooltips (satisfaction, assimilation, opinion).

## 7. Ask before building

- **A "Languages" map mode** would be a 13th mode, but the map-mode grid is
  4 × 3 and full. Stop and ask Claude for mock-ups if you want one.

## 8. Saves and tests

- Court language and its last-change date are stored per country. No
  old-save handling: saves from another version of Gez are refused (owner,
  2 Dec 2026).
- Language and culture-group ids must never be renamed once shipped (as
  for ruling systems).
- Tests: every culture has exactly one group and one language; every
  language exists; every starting court language is allowed; the
  satisfaction, assimilation and opinion numbers above; law change and
  its cooldown; save and load; the culture-change events fire under their
  conditions; then the six balance games.
