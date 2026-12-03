# Gez: painting prompts (Phase 20)

Paintings the owner makes in the free Gemini app. One prompt per picture.
Written 22 Nov 2026 for Phase 20 (main menu, loading screen, the 70 events
of Phase 14, and 29 painted portraits); 86 more event prompts added
2 Dec 2026 for the ruling-system and regional events; 124 mission
pictures added 3 Dec 2026 for Phase 21 (at the end of this file).

## How to make one

1. In the Gemini app, paste **the style line** and then the picture's
   prompt, as one message.
2. Download the picture (PNG or JPG are both fine) and rename it to the
   **file name** given (lower case, exactly as written).
3. Drop it in the folder below. That is all: the game shows it the next
   time it starts. Until then it shows a plain parchment placeholder.

**Folder:** `godot/assets/paintings/` in the game folder on your Mac
(`~/Developer/Gez/godot/assets/paintings/`), in the sub-folder given
(`menu/`, `events/`, `portraits/` or `missions/`). You can also just attach the
pictures in a chat with Claude, and Claude will put them in the repo so
everyone's copy gets them.

**Sizes:** the game only cares about the shape, not the exact pixels.
- **Wide** = landscape 16:9 (for example 1344 × 768 or larger).
- **Tall** = portrait 3:4 (for example 896 × 1152 or larger).

If Gemini makes a square picture, add "wide 16:9 landscape" or "tall 3:4
portrait" at the end of the message and ask again.

## The style line (paste before every prompt)

```
Oil painting in the style of a 15th-century master (Flemish and Italian
panel painting, Persian and Indian court painting where the subject is
from there), rich glazes, warm natural light, historically accurate
costume, armour and buildings of the 1450s–1520s. No text, no letters,
no signatures, no frames, no borders, no modern objects.
```

---

## Main menu and loading screen (folder `menu/`)

| File | Shape | Prompt |
|---|---|---|
| `main_menu.png` | Wide | Constantinople in 1453 seen from the hills of Galata at golden dawn: the Golden Horn in front, crowded with Ottoman galleys and merchant ships; across the water the domes of Hagia Sophia and the city's churches, the sea walls and the long Theodosian land walls on the left, smoke still rising from a few towers. Calm sea, soft mist, a great sky. Keep the left third of the picture quiet (sky and water) so menu buttons can sit there. |
| `loading.png` | Wide | The Theodosian land walls of Constantinople during the siege of 1453, seen from the Ottoman camp: rows of tents and banners, Janissaries, a great bronze bombard on a wooden cradle firing with a cloud of white smoke, the triple walls and towers of the city beyond, evening light. |

---

## Event pictures (folder `events/`, all **Wide**)

The file name is the event's name. Four events share a picture with
another (marked "uses …"), so there are 66 pictures for 70 events in the
first list, and 86 more (one each) in "Added since Phase 20" below. Keep
the main subject in the middle: the top and bottom may be trimmed to fit
the pop-up.

### Iberia and Western Europe

| File | Prompt |
|---|---|
| `hist_end_hundred_years_war_fra.png` | The Battle of Castillon, 1453: French cannon in earthwork trenches firing on charging English knights under the banners of John Talbot, smoke over a river meadow in Gascony, French men-at-arms with fleur-de-lis banners. |
| `hist_end_hundred_years_war_eng.png` | King Henry VI of England, young and pale in dark robes, sitting downcast at Westminster as a weary messenger kneels with news from Gascony; worried lords whisper behind him in a stone hall. |
| `hist_wars_of_the_roses.png` | Two armies of English knights in plate armour clashing in a misty field, one side under red-rose banners, the other under white-rose banners, longbowmen behind them. |
| `hist_louis_xi_pragmatic.png` | King Louis XI of France, a shrewd man in a plain dark coat and felt hat with small lead pilgrim badges, at a table with clerks sealing royal ordinances by candlelight. |
| `hist_league_public_weal.png` | French dukes and lords in rich armour and furs gathering in a war camp, the Burgundian red saltire banner among theirs, swearing an oath together over a sword. |
| `hist_nancy_charles_bold.png` | Duke Charles the Bold of Burgundy in gilded armour on a warhorse leading his army through snow before the walls of Nancy, Swiss pikemen waiting at the edge of a frozen wood. |
| `hist_burgundian_inheritance.png` | A young Burgundian duchess, Mary of Burgundy, in a rich gown standing between French envoys and Habsburg envoys in a Flemish council chamber with tall windows and tapestries. |
| `hist_henry_navigator_guinea.png` | Two Portuguese caravels with lateen sails and red crosses sailing past the cliffs of the West African coast, Prince Henry the Navigator in a dark hat watching from a headland at Sagres. |
| `hist_union_of_crowns_iberia.png` | The secret wedding of young Isabella of Castile and Ferdinand of Aragon in a candlelit palace chapel in Valladolid, a priest joining their hands, a few nobles as witnesses. |
| `hist_castilian_succession_war.png` | Castilian and Portuguese knights fighting on the dry plains of the meseta near Toro, banners of castles and lions against Portuguese shields, a stone town on a hill. |
| `hist_spanish_inquisition.png` | A solemn tribunal of Dominican friars in black and white habits seated at a long table under a crucifix in a dim Spanish hall, a royal envoy presenting a sealed papal letter. |
| `hist_fall_of_granada_war.png` | A Castilian army camp below the red walls of the Alhambra and the snowy Sierra Nevada, knights, crossbowmen and bombards, the green banner of Granada on the towers. |
| `hist_fall_of_granada_conquered.png` | The last Nasrid emir handing the keys of the Alhambra to the Castilian king and queen on horseback, Moorish courtiers in white robes, Castilian knights with banners, the red palace behind. |
| `hist_columbus_portugal.png` | A Genoese mariner, Christopher Columbus, unrolling a sea chart before the King of Portugal and sceptical learned advisers in a Lisbon palace hall, a globe and astrolabe on the table. |
| `hist_columbus_castile.png` | Christopher Columbus pleading his case before Queen Isabella and King Ferdinand at a Castilian court, pointing at a chart of the western ocean, friars and courtiers listening. (Also used by `hist_columbus_fallback`.) |
| `hist_treaty_of_tordesillas.png` | Castilian and Portuguese envoys at a long table signing a treaty, a large map of the Atlantic with a single line drawn down the ocean, a papal legate in red blessing it. |
| `hist_vasco_da_gama_calicut.png` | Portuguese carracks anchored off the palm-lined shore of Calicut in India, Vasco da Gama stepping from a rowing boat to meet the Zamorin's officials in white cotton, merchants and elephants on the beach. |

### Central Europe, Italy and the North

| File | Prompt |
|---|---|
| `hist_peace_of_lodi.png` | Envoys of Milan, Venice and Florence in rich Italian Renaissance dress clasping hands around a table in a frescoed hall, a treaty with wax seals before them. |
| `hist_printing_press_mainz.png` | A German print shop in the 1460s: craftsmen working a wooden screw press, setting metal type and hanging freshly printed pages to dry, a burning town glimpsed through the window. |
| `hist_ladislaus_death_1457.png` | The deathbed of the young King Ladislaus V, a pale seventeen-year-old in a canopied bed in a Prague palace, physicians and grieving nobles around him, a wedding gown laid aside on a chest. |
| `hist_matthias_corvinus_black_army.png` | King Matthias Corvinus of Hungary reviewing his Black Army of mercenaries in dark armour, handgunners, pikemen and hussars, black banners with a raven, on a plain near Buda. |
| `hist_podebrady_bohemia.png` | George of Poděbrady being acclaimed king by Bohemian lords in the Old Town Hall of Prague, Utraquist priests holding a chalice, townsmen cheering. |
| `hist_alfonso_magnanimous_death.png` | The funeral of King Alfonso V of Aragon in Naples, a catafalque draped in red and gold under a vaulted cathedral, his brother and his son Ferrante standing on opposite sides. |
| `hist_medici_golden_age.png` | Lorenzo de' Medici among artists, scholars and bankers in a Florentine palace courtyard, an unfinished marble statue, painters at work, the dome of Florence cathedral against a blue sky. |
| `hist_pazzi_conspiracy.png` | Conspirators with daggers attacking the Medici brothers during High Mass in Florence cathedral, worshippers fleeing, candles and incense smoke under the great dome. |
| `hist_savonarola_bonfire.png` | The friar Savonarola in a black Dominican habit preaching beside a huge bonfire in the Piazza della Signoria of Florence, citizens throwing books, mirrors and paintings into the flames. |
| `hist_thirteen_years_war_thorn.png` | Burghers and knights of the Prussian towns before the brick walls of Thorn on the Vistula, offering homage to the King of Poland, the black cross of the Teutonic Order on a toppled banner. |
| `hist_venetian_ottoman_negroponte.png` | Venetian war galleys with the lion of Saint Mark fighting Ottoman galleys off the walled island town of Negroponte, cannon smoke over the Aegean, a bridge to the mainland. |
| `hist_italian_wars_charles8.png` | A French royal army crossing an Alpine pass with heavy bronze cannon on carriages, knights with fleur-de-lis banners, Swiss pikemen, snowy peaks above Italy. |
| `hist_stockholm_bloodbath.png` | A grim winter square in Stockholm before a castle, Danish soldiers holding back crowds while Swedish nobles and bishops are led out under guard, dark sky, snow. |
| `hist_luther_95_theses.png` | A young Augustinian friar, Martin Luther, nailing a sheet of paper to the wooden door of the castle church in Wittenberg, townsfolk and students gathering to read it. (Also used by `hist_luther_95_theses_alt`.) |
| `hist_diet_of_worms.png` | Martin Luther standing before the young Emperor Charles V and the princes of the Empire in a crowded hall at Worms, a table piled with his books, churchmen in red. |

### The Balkans, the East and Russia

| File | Prompt |
|---|---|
| `hist_belgrade_1456_hun.png` | The siege of Belgrade, 1456: the fortress on its hill above the meeting of the Danube and Sava, Hungarian defenders and crusaders with crosses led by John Hunyadi and a friar holding a cross aloft, Ottoman river galleys burning below. |
| `hist_belgrade_1456_alt.png` | Ottoman engineers and soldiers rebuilding the walls of Belgrade above the Danube and Sava under crescent banners, river boats unloading timber and stone. |
| `hist_skanderbeg_lezhe.png` | Skanderbeg, a bearded Albanian lord in armour with a goat-horned helmet, leading mountain warriors in an ambush from rocky heights above a narrow pass, a stone castle on a crag behind. |
| `hist_trebizond_1461.png` | The Ottoman army and fleet arriving before Trebizond, a walled Greek city between green mountains and the Black Sea, the last Komnenian emperor watching from the citadel. (Also used by `hist_trebizond_legacy_alt`.) |
| `hist_otranto_1480_nap.png` | Ottoman soldiers storming ashore from galleys at Otranto in southern Italy, the walled coastal town and castle under attack, smoke over the white houses and the blue Adriatic. (Also used by `hist_otranto_1480_alt`.) |
| `hist_mehmed_kanunname.png` | Sultan Mehmed II enthroned in a newly built palace pavilion at Constantinople, viziers and scholars presenting books of law, the domes of the city and the Bosphorus beyond. |
| `hist_cem_sultan_crisis.png` | Prince Cem, a young Ottoman prince in a turban, stepping aboard a ship of the Knights of Rhodes at night, loyal followers on the shore with torches, the island fortress ahead. |
| `hist_vlad_targoviste_1462.png` | A night attack: Wallachian horsemen with torches charging through the Ottoman camp, tents on fire, Janissaries scrambling for arms, Voivode Vlad III in a fur hat at their head. |
| `hist_stephen_vaslui_1475.png` | Stephen the Great of Moldavia on horseback directing his soldiers in a foggy marsh by a wooden bridge, an Ottoman army trapped in the mist, horns blowing from the woods. |
| `hist_knights_rhodes_1480.png` | The great siege of Rhodes: Ottoman sails filling the sea before the harbour fortress, the Knights Hospitaller in red surcoats with white crosses defending the walls, the Grand Master directing them. |
| `hist_fall_of_kaffa_1475.png` | Ottoman war galleys arriving before the Genoese walled port of Kaffa in Crimea, Genoese merchants on the walls, Tatar horsemen watching from the steppe hills. |
| `hist_novgorod_annexation.png` | The great bell of Novgorod being lowered from its tower by Muscovite soldiers, merchants and boyars of the city watching in sorrow, the Saint Sophia cathedral and the Volkhov river behind. |
| `hist_stand_on_the_ugra.png` | Two armies facing each other across the Ugra river in autumn: Muscovite soldiers with cannon and handguns on one bank, Tatar horse archers of the Great Horde on the other, Grand Prince Ivan III on a hill. |
| `hist_ottoman_mamluk_marj_dabiq.png` | Ottoman Janissaries with muskets and cannon behind chained wagons facing a charge of Mamluk cavalry in shining mail on a plain in northern Syria, banners of both sides. |

### Persia, India and Africa

| File | Prompt |
|---|---|
| `hist_uzun_hasan_otlukbeli.png` | Uzun Hasan, a tall Turkmen ruler in a tall cap, receiving Venetian envoys who bring cannon in his tent camp in the highlands of eastern Anatolia, white sheep banners, horsemen behind. Persian court painting style. |
| `hist_safaviyya_ardabil.png` | Sufi warriors in red twelve-gored caps gathered around their shaykh in the courtyard of the shrine of Ardabil, a domed tomb tower with blue tiles, swords and prayer beads. Persian court painting style. |
| `hist_safavid_rise_1501.png` | Young Shah Ismail, about fourteen, entering Tabriz on horseback with Qizilbash warriors in red caps, crowds and blue-tiled mosques of the city. Persian court painting style. |
| `hist_chaldiran_1514.png` | The battle of Chaldiran: Ottoman cannon and Janissaries behind chained carts firing on charging Safavid cavalry in red caps across a high plain, mountains behind. |
| `hist_uzbek_transoxiana.png` | Uzbek horsemen under Muhammad Shaybani Khan riding toward Samarkand, the turquoise domes of the city on the horizon across the Zarafshan valley. Persian court painting style. |
| `hist_babur_kabul_1504.png` | Young Babur and his small band of horsemen crossing a snowy pass of the Hindu Kush and looking down on the walled town of Kabul in a green valley. Mughal miniature style. |
| `hist_babur_panipat_1526.png` | The First Battle of Panipat: Babur's cannon and matchlockmen behind lashed carts firing on the war elephants and cavalry of the Delhi sultan on a dusty plain. Mughal miniature style. |
| `hist_mamluk_qaitbay_monopoly.png` | Sultan Qaitbay in Cairo inspecting bales of pepper and spices brought by Red Sea merchants in a busy caravanserai, a tall stone minaret and dome behind. |
| `hist_chaul_diu_1509.png` | A sea battle off the Indian coast: Mamluk and Gujarati galleys fighting Portuguese carracks, cannon smoke, the walled port of Diu on the shore. |
| `hist_bahlul_lodi_delhi.png` | Sultan Bahlul Lodi with Afghan horsemen in steel helmets riding out of the gates of Delhi, domed tombs and the old Qutb minaret behind. Indian court painting style. |
| `hist_rana_kumbha_chittor.png` | Rana Kumbha of Mewar before the newly built tower of victory at Chittor, a tall carved stone tower on a fortress hill, musicians and Rajput warriors around him. Rajput painting style. |
| `hist_mahmud_begada_gujarat.png` | Sultan Mahmud Begada, with a long beard and moustache, leading his army up to the hill fortress of Champaner, war elephants and banners, the Gulf of Cambay in the distance. Indian court painting style. |
| `hist_krishnadevaraya_vijayanagara.png` | Emperor Krishnadevaraya enthroned in the stone halls of Vijayanagara among poets and musicians, carved temple towers and boulder hills behind, Arabian horses being presented. South Indian painting style. |
| `hist_husain_shahi_bengal.png` | Sultan Husain Shah of Bengal in a terracotta brick mosque courtyard among scholars, river boats on the Ganges delta, weavers with fine muslin. Indian court painting style. |
| `hist_zara_yaqob_debre_berhan.png` | Emperor Zara Yaqob of Ethiopia seated under a canopy among bishops and monks in white with processional crosses, a church on a green highland. Ethiopian church painting style. |
| `hist_ahmad_gragn_adal.png` | Imam Ahmad ibn Ibrahim raising a banner before Somali and Harari warriors with matchlocks and spears in a dry highland, the walled town of Harar behind. |

### Chronicle pop-ups (any country, any year)

These four appear for every country, so keep them general (no flags or
famous faces).

| File | Prompt |
|---|---|
| `chronicle_rebel_rising.png` | Peasants and townsmen with pitchforks, scythes, spears and crude banners marching out of a burning village at dusk, an angry crowd under a stormy sky. |
| `chronicle_vassal_plot_success.png` | A great noble slumped over a banquet table after drinking from a gold cup, guests rising in horror, a shadowy figure slipping out of a door in a candlelit hall. |
| `chronicle_vassal_plot_uncovered.png` | A spymaster in dark robes laying intercepted letters with broken wax seals and a small glass phial on a table before a stern ruler, by candlelight. |
| `chronicle_ruler_death.png` | A new ruler being crowned in a dim cathedral, the old ruler's funeral bier with candles in the background, nobles, clergy and burghers kneeling. |

### Added since Phase 20 (ruling systems and regional flavour, 2 Dec 2026)

Written in the screen check before "Kayser" for the 86 events added after
the first list. Same style line, all **Wide**.

#### Iberia (earlier events still missing a picture)

| File | Prompt |
|---|---|
| `hist_aragon_cortes_ferdinand.png` | The Cortes of Aragon in a vaulted Gothic hall in Zaragoza: a young prince in a dark velvet doublet standing before rows of nobles, prelates and Catalan city deputies, red-and-gold striped banners on the walls, clerks with charters. |
| `hist_spain_union_1479.png` | A queen and a king seated side by side under one canopy in a Castilian palace hall, banners of castles and lions beside red-and-gold stripes, nobles of both kingdoms bowing, sunlight through Moorish arches. |

#### Holy Roman Empire

| File | Prompt |
|---|---|
| `hre_diet_of_worms_1495.png` | The Imperial Diet at Worms: an emperor enthroned under a black-eagle-on-gold canopy, electors and princes in fur-trimmed robes on benches, scribes at a long table with sealed charters, Romanesque cathedral arches. |
| `hre_ewiger_landfriede_diet.png` | A herald in a tabard reading a sealed proclamation in a crowded German market square, knights laying their swords on a table, townsfolk and monks listening, half-timbered houses. |
| `hre_swabian_war_1499.png` | Swiss pikemen with halberds and pikes crashing into German landsknechte in a narrow alpine valley, a river, pine forest and snowy peaks, banners and smoke. |
| `hre_free_city_roemermonate.png` | Merchant envoys of a free imperial city opening a chest of silver coins before imperial officials, a parchment charter with hanging seals on the table, steep gabled townhouses and a cathedral spire through the window. |
| `hre_schmalkaldic_league.png` | Protestant princes and armoured knights signing a league at a heavy oak table in a wood-panelled hall, plain-robed preachers with Bibles behind them, winter light. |
| `hre_peace_of_augsburg.png` | Catholic bishops and Lutheran princes facing each other across a long table in a Renaissance town hall, exchanging a sealed treaty, a crucifix and an open Bible on the table. |

#### Japan (the Bakufu)

| File | Prompt |
|---|---|
| `shogunate_kyotoku_incident_1454.png` | A torchlit night attack on a samurai mansion in Kamakura: warriors in lacquered armour with naginata and swords breaking through sliding doors, a fallen lord, snow on the garden. |
| `shogunate_hatakeyama_crisis_1454.png` | Two rival young lords facing each other across a tatami hall in Kyoto, armed retainers kneeling behind each with hands on their swords, a folding screen with pines. |
| `shogunate_onin_war_1467.png` | Kyoto burning: temple roofs and mansions in flames, samurai armies fighting in narrow streets under clan banners, smoke drifting over the hills. |
| `shogunate_ikko_ikki_1488.png` | Armed peasants and shaven-headed monks with spears, bows and long banners storming a provincial castle in Kaga, snowy mountains behind. |
| `shogunate_gekokujo.png` | A tough retainer captain in plain armour directing ashigaru with long spears building wooden palisades on a mountain fortress, his old lord in court robes watching uneasily below. |
| `shogunate_tenka_toitsu.png` | A victorious warlord on the balcony of a white castle keep looking over Kyoto and its temples, rows of lords kneeling in the courtyard below, banners lowered in submission. |

#### Ming China (the Tributary Court)

| File | Prompt |
|---|---|
| `mandate_tumu_aftermath_1453.png` | Ming officials in red robes and black winged hats on the walls of Beijing looking north at an empty, wind-swept steppe, torn imperial banners on the ground, soldiers repairing the battlements. |
| `mandate_duomen_restoration_1457.png` | A night palace coup in the Forbidden City: guards with lanterns forcing open a red gate, a pale former emperor led out in yellow robes, officials kneeling in the courtyard. |
| `mandate_great_wall_reconstruction.png` | Thousands of labourers laying grey bricks on the Great Wall along steep mountain ridges, new watchtowers, officials with plans under parasols, autumn hills. |
| `mandate_haijin_maritime_ban.png` | Ming officials burning a seized merchant junk on a southern beach, soldiers holding back fishermen, a coastal fort and junks at anchor offshore. |
| `mandate_prince_of_ning.png` | An imperial prince in a dragon-embroidered robe reviewing his private guards in a palace courtyard in Nanchang, river boats with rough-looking men at the quay beyond the walls. |
| `mandate_southwest_tusi.png` | A Ming magistrate in red robes meeting mountain chieftains in embroidered tribal dress in a wooden fortress hall, terraced hills and mist outside. |
| `mandate_ningbo_incident.png` | Two rival delegations of Japanese envoys quarrelling at the Ningbo harbour customs house, torn tally papers, Ming officials stepping back, a warehouse burning by the junks. |
| `mandate_yellow_river_flood.png` | The Yellow River bursting through broken dikes, villagers on rooftops and boats, officials directing labourers with straw bundles and baskets of earth under a grey sky. |

#### Poland and Lithuania (the Sejm)

| File | Prompt |
|---|---|
| `sejm_nieszawa_1454.png` | A king in a field camp of tents granting a sealed charter to armoured Polish nobles kneeling on the grass, banners with the white eagle, horses waiting. |
| `sejm_nihil_novi_1505.png` | The Sejm meeting in a castle hall in Radom: a king on a dais, senators in fur-trimmed robes and bishops on benches, deputies of the nobility standing, a charter read aloud. |
| `sejm_mazovia_incorporation_1526.png` | Mazovian nobles kneeling to swear homage to a Polish king in a brick castle hall in Warsaw, a herald holding the old ducal banner being furled. |
| `sejm_union_of_lublin_1569.png` | Polish and Lithuanian lords raising their hands to swear an oath before a king, a crucifix on a table with the joined charter, white eagle and white knight banners side by side. |
| `sejm_warsaw_confederation_1573.png` | Nobles of different faiths, a Catholic bishop, a Calvinist in black, an Orthodox lord, signing one act at a long table in a Warsaw hall, candles and sealing wax. |
| `sejm_liberum_veto_deadlock.png` | A single deputy standing on a bench with his hand raised and shouting, the crowded chamber in uproar, the marshal's staff raised in vain, a king looking on in despair. |
| `sejm_constitutional_reform.png` | Reformers presenting a bound law book to a king and a calm, attentive assembly in a bright classical hall, quills and seals on the table. |

#### The Steppe (the Kurultai)

| File | Prompt |
|---|---|
| `kurultai_esen_khagan_1453.png` | An Oirat warlord in fur and lamellar armour raised on a white felt by tribal chiefs on the open steppe, horse-tail standards, rows of yurts and herds behind. |
| `kurultai_alag_rebellion_1454.png` | Mounted Mongol warriors bursting into a khan's camp at dawn, yurts overturned, arrows in the air, a fallen golden standard. |
| `kurultai_dayan_khan_1480.png` | A young khan and a fierce queen in fur hats reviewing six great banners of mounted warriors on a grassy plain under a huge sky. |
| `kurultai_kazakh_secession_1465.png` | Two sultans leading a long column of families, camels, carts and herds through a green river valley under snowy mountains, riders guarding the flanks. |
| `kurultai_yasa_vs_sharia.png` | Inside a great felt tent, weathered steppe elders and turbaned judges with books arguing before a khan on a low throne, a brazier smoking between them. |
| `kurultai_great_stand_ugra_1480.png` | Two armies facing each other across a cold river in late autumn: Muscovite infantry with banners and cannon on one bank, Tatar horsemen on the other, bare birch trees. |
| `kurultai_succession_crisis.png` | A tense assembly on the steppe: a young ruler standing on a white felt that no one will lift, rival princes turning away with their warriors, a grey sky. |

#### Southeast Asia (the Mandala)

| File | Prompt |
|---|---|
| `mandala_trailok_sakdina_1454.png` | A king of Ayutthaya in a gilded hall with tiered roofs, scribes writing ranks on palm-leaf books, officials prostrate on the floor in rows by rank. |
| `mandala_malacca_undang_1456.png` | Malacca harbour crowded with Chinese junks, Arab dhows and Javanese ships, a minister in silk reading laws from a scroll to merchants on a wooden pier. |
| `mandala_shin_sawbu_shwedagon_1455.png` | A queen and her attendants climbing scaffolding to lay gold leaf on the great bell-shaped Shwedagon stupa, monks in saffron below, morning light. |
| `mandala_demak_rise_1475.png` | A Javanese port with a mosque of stacked tiered roofs, armed war boats putting out to sea, merchants and soldiers on the shore, volcanoes behind. |
| `mandala_toungoo_ascendancy_1530.png` | A Burmese king on a war elephant leading his army past gilded pagodas, foot soldiers with spears and parasols, dust and banners. |
| `mandala_bunga_mas_embassy.png` | Envoys kneeling before a Siamese king and offering small trees of gold and silver flowers on trays, courtiers prostrate, gilded columns. |
| `mandala_water_of_allegiance_crisis.png` | Provincial lords drinking sacred water from silver bowls before chanting monks in a temple hall, several mats left empty, a messenger whispering to the king. |

#### Ottoman Empire

| File | Prompt |
|---|---|
| `ott_gennadios_millet_1454.png` | A young sultan in a white turban handing a decree and a crozier to an Orthodox patriarch in black robes, Ottoman officials and Greek clergy watching in a palace hall in Constantinople. |
| `ott_devshirme_expansion_1460.png` | Ottoman officials registering Christian village boys in a Balkan square, a scribe writing in a ledger, mothers watching, red caps being handed out. |
| `ott_timar_tahrir_survey_1465.png` | Ottoman scribes and surveyors with registers and measuring cords counting houses and fields in an Anatolian village, a cavalryman and villagers watching. |
| `ott_sephardic_millets_1492.png` | Sephardic families with bundles and books stepping off ships onto an Ottoman quay, officials and merchants welcoming them, minarets over the harbour. |
| `ott_janissary_timariot_rivalry.png` | Janissaries in tall white felt caps facing provincial cavalrymen in mail and turbans in a palace courtyard, viziers trying to calm them, tense crowd. |

#### Mamluk Sultanate

| File | Prompt |
|---|---|
| `mam_inal_accession_1453.png` | An elderly sultan enthroned in the Cairo Citadel, Circassian emirs in fine robes and plumed helmets bowing, domes and minarets through the arches. |
| `mam_iqta_rotation_crisis.png` | Scribes of the army office handing out land-grant documents to emirs in a crowded hall, some emirs angry, ledgers and seals on low tables. |
| `mam_julban_riots_cairo.png` | Young Mamluk recruits rioting in a narrow Cairo street, merchants pulling shutters closed, overturned stalls, a mosque gate in the background. |
| `mam_qaitbay_citadel_works.png` | Masons building a stone fortress and domed madrasa, a patron sultan inspecting the works, scaffolding, camels with stone blocks, blue sea or desert light. |
| `mam_gunpowder_furusiyya_debate.png` | Mamluk lancers on fine horses watching with contempt as foot soldiers drill with matchlock guns in a dusty parade ground below the Citadel. |

#### Persia and Central Asia

| File | Prompt |
|---|---|
| `per_men_of_pen_and_sword.png` | In a Timurid garden pavilion, Persian scribes with pens and books on one side and Turkic emirs with swords on the other, a prince seated between them, tiled arches. |
| `per_naqshbandi_herat_samarkand.png` | A white-bearded Sufi master seated with disciples in a Samarkand garden, a richly dressed prince bowing to him, turquoise domes beyond the trees. |
| `per_safaviyya_ardabil_shrine.png` | Sufi disciples in tall red caps gathering at a domed shrine in Ardabil, drums and banners, pilgrims in the courtyard. |
| `per_soyurghal_fiscal_reform.png` | A judge in a turban with officials reviewing tall stacks of tax registers in a Tabriz palace, nobles frowning, a map of fields on the table. |
| `per_kubrawiyya_shrines.png` | A caravan of camels arriving at a domed Sufi hospice beside a dusty road, dervishes welcoming travellers, a library of books visible through the door. |

#### Vijayanagara

| File | Prompt |
|---|---|
| `vij_mahanavami_festival.png` | The great Mahanavami festival at Hampi: a king on a carved stone platform, decorated elephants, dancers and rows of soldiers, boulders and temple towers behind. |
| `vij_saluva_narasimha_nayakas.png` | A general on horseback with an army of foot soldiers and elephants marching past a towering temple gateway on the eastern frontier. |
| `vij_tirupati_temple_endowment.png` | A king presenting gold and jewels to temple priests before a carved gopuram, workers digging a stone-stepped irrigation tank nearby. |
| `vij_arabian_horse_trade.png` | Arab traders leading fine horses down gangplanks from ships at a palm-lined Malabar port, royal buyers inspecting them. |
| `vij_nayaka_hereditary_claims.png` | Provincial governors with their young sons kneeling before a king in a pillared hall, presenting petitions, courtiers whispering. |

#### Italy

| File | Prompt |
|---|---|
| `ita_peace_of_lodi_1454.png` | Envoys of Milan, Venice and Florence signing a peace at a table in a Renaissance hall, banners with the serpent, the winged lion and the lily. |
| `ita_condottiere_demands_fief.png` | A mercenary captain in polished armour standing before a city council in an Italian palazzo, his soldiers at the door, councillors uneasy. |
| `ita_medici_signoria_balance.png` | Wealthy bankers in dark robes meeting in a small panelled room of a Florentine palace, ledgers and gold coins on the table, a larger council hall seen through a door. |
| `ita_scholar_captains_signorie.png` | A prince-condottiere in a study lined with books and inlaid wood, armour on a stand, painters and an engineer with a fortress plan at his side. |
| `ita_citizen_militia_debate.png` | Citizens and a scholar in red robes arguing with mercenary captains in a city hall, a drilled citizen militia with pikes visible in the square outside. |

#### Muscovy and the Russian lands

| File | Prompt |
|---|---|
| `rus_sudebnik_1497.png` | A grand prince seated in a Kremlin chamber with painted vaults, boyars in tall fur hats and clerks presenting a bound law code. |
| `rus_novgorod_pomestie_confiscation.png` | Clerks with long scrolls assigning estates to mounted servicemen in a snowy village, a wooden church and log houses behind. |
| `rus_mestnichestvo_dispute.png` | Boyars in rich kaftans quarrelling over seats at a long feasting table in a palace hall, the grand prince frowning at the head. |
| `rus_veche_bell_tradition.png` | Merchants and townsmen gathering beneath a great bell on a wooden tower by a river, Hanseatic cogs at the quay, onion domes of Novgorod. |
| `rus_zasechnaya_cherta.png` | Lines of felled trees and earth ramparts with small wooden forts along a forest edge facing the open steppe, a patrol of horsemen. |

#### Iberia (the Cortes)

| File | Prompt |
|---|---|
| `ibe_mesta_grazing_dispute.png` | Shepherds driving a huge flock of merino sheep along a drove road through ploughed fields on the Castilian plateau, farmers with hoes shouting at them. |
| `ibe_santa_hermandad_1476.png` | Mounted men of an armed brotherhood with crossbows and green crosses gathering in a Castilian town square, townsfolk cheering. |
| `ibe_cortes_of_aragon_fueros.png` | A judge in black robes holding a book of laws before a king in a Gothic hall in Zaragoza, nobles and deputies watching closely. |
| `ibe_sagres_casa_da_india.png` | Caravels with red-cross sails in a Portuguese harbour, clerks weighing gold dust and ivory on a quay, a royal warehouse behind. |
| `ibe_corregidores_in_towns.png` | A royal official with a staff of office presiding over a town council in a Castilian hall, councillors in dark cloaks reluctant. |

#### Ethiopia

| File | Prompt |
|---|---|
| `eth_chewa_frontier_settlement.png` | Soldiers with spears and shields settling with their families in a new highland village, round thatched houses being built, a frontier valley below. |
| `eth_gult_tribute_reassessment.png` | Highland nobles in white cloaks receiving grants from royal officials, tribute of grain and cattle, flat-topped mountains behind. |
| `eth_ketema_roving_capital.png` | The royal camp spread across a highland plain: hundreds of white and red tents, the emperor's great tent in the centre, soldiers, priests and mules. |
| `eth_council_of_debre_mitmaq.png` | Monks with processional crosses and illuminated manuscripts debating before an emperor seated under a canopy, priests with prayer staffs. |
| `eth_amba_geshen_succession.png` | A flat-topped mountain fortress with sheer cliffs, guards on the summit, royal princes held in the stone buildings at the top, clouds. |

#### West Africa

| File | Prompt |
|---|---|
| `waf_wangara_gold_weights.png` | Merchants weighing gold dust on small scales with brass weights shaped like animals and symbols, a market under shade trees in a forest town. |
| `waf_timbuktu_sankore_scholars.png` | Scholars in white robes and turbans reading manuscripts in the shade of a mud-brick mosque with wooden beams sticking out, students around them. |
| `waf_benin_ewuare_guilds.png` | A king in coral beads in a palace courtyard watching bronze casters and ivory carvers at work, guards with shields. |
| `waf_kano_trans_saharan_gate.png` | A busy market at the gate of a walled Hausa city, camels unloading salt, traders with cloth and leather, red earth walls. |
| `waf_salt_gold_monopoly_crisis.png` | A camel caravan carrying slabs of salt across the Sahara, armed escorts on horseback scanning the dunes, a distant mud fort. |


---

## Painted portraits (folder `portraits/`, all **Tall**)

Head-and-shoulders portraits, three-quarter view, plain dark background,
as a court painter of 1453 would have made them. The file name is the
person's name in the game. Everyone else gets a portrait from our own
generator (part 3), so these 29 are all that is needed.

| File | Who | Prompt |
|---|---|---|
| `mehmed2.png` | Ottoman sultan, 21 | Sultan Mehmed II at 21: a young man with a thin beard, a strong hooked nose, a large white turban with a red cap, a fur-lined kaftan of gold brocade, holding a rose. |
| `ladislaus5.png` | King of Hungary and Bohemia, Duke of Austria, 13 | King Ladislaus V at 13: a slim fair-haired boy with a pale face, a gold crown on long hair, red and gold robes trimmed with ermine. |
| `hunyadi.png` | Hungarian captain-general, 47 | John Hunyadi at 47: a weathered Hungarian warlord with a long moustache, plate armour under a fur-lined cloak, a raven badge. |
| `frederick3.png` | Holy Roman Emperor, 37 | Emperor Frederick III at 37: a long face, shoulder-length hair, an imperial mitre-crown, a rich brocade mantle, a calm patient look. |
| `charles7.png` | King of France, 50 | King Charles VII of France at 50: a long melancholy face, a heavy nose, a tall dark felt hat, a red velvet coat with fur, as in Jean Fouquet's style. |
| `henry6.png` | King of England, 31 | King Henry VI of England at 31: a gentle, pale, beardless face, a simple black hat, a dark robe with a gold collar, hands joined as in prayer. |
| `philip_good.png` | Duke of Burgundy, 56 | Duke Philip the Good of Burgundy at 56: a long face, short cropped hair, dressed all in black with the gold Order of the Golden Fleece collar, in the style of Rogier van der Weyden. |
| `alfonso5.png` | King of Aragon and Naples, 57 | King Alfonso V the Magnanimous at 57: clean-shaven with short grey hair, a scholar-king in dark armour with a red mantle, a book beside him. |
| `john2_c2.png` | King of Castile, 48 | King John II of Castile at 48: a tall fair man with a short beard, a gold crown, a rich red and gold Castilian robe with castles and lions. |
| `afonso5_p.png` | King of Portugal, 21 | King Afonso V of Portugal at 21: a young man with a dark beard and long dark hair, plate armour, a red mantle, a gold chain. |
| `f_sforza.png` | Duke of Milan, 52 | Duke Francesco Sforza at 52: a broad strong face, short hair, a soldier's neck, a red cap and a dark brocade doublet, in profile as in Italian portraits. |
| `foscari.png` | Doge of Venice, 80 | Doge Francesco Foscari at 80: an old man with a hooked nose in the gold doge's horned cap (corno) and a gold brocade mantle. |
| `cosimo.png` | Ruler of Florence, 64 | Cosimo de' Medici at 64: a shrewd elderly banker with a long nose, a red cap and a red robe, in profile. |
| `nicholas5.png` | Pope, 55 | Pope Nicholas V at 55: a clean-shaven scholarly churchman in a white and gold papal tiara and a red cope, holding a book. |
| `casimir4.png` | King of Poland, Grand Duke of Lithuania, 25 | King Casimir IV Jagiellon at 25: a young man with long brown hair, a gold crown, a fur cloak over a red robe, a serious face. |
| `christian1.png` | King of Denmark and Norway, 27 | King Christian I of Denmark at 27: a tall young man with a short beard, a gold crown, a blue and red robe trimmed with fur. |
| `vasily2.png` | Grand Prince of Moscow, 38 | Grand Prince Vasily II the Blind of Moscow at 38: a bearded Russian prince with closed, blinded eyes, a fur-trimmed Monomakh cap, a rich brocade robe, painted like a Russian icon. |
| `skanderbeg.png` | Lord of Albania, 48 | Skanderbeg at 48: a long grey-black beard, a stern face, a steel helmet topped with a goat's head and horns, armour under a red cloak. |
| `durad.png` | Despot of Serbia, 76 | Despot Đurađ Branković at 76: an old Serbian ruler with a long white beard, a Byzantine-style crown, a heavy brocade robe, painted like a Serbian fresco. |
| `james2_s.png` | King of Scots, 22 | King James II of Scotland at 22: a young man with a bright red birthmark across one side of his face, a gold crown, a red and gold robe. |
| `karl8.png` | King of Sweden, 44 | King Charles VIII Knutsson of Sweden at 44: a fair-bearded Scandinavian king with a gold crown, a blue robe with fur, a sword. |
| `inal.png` | Mamluk sultan of Egypt, 72 | Sultan Inal at 72: an old Mamluk sultan with a white beard, a large white turban with horn-like folds, a silk robe, in the style of Cairo court painting. |
| `uzun_hasan.png` | Lord of the Aq Qoyunlu, 30 | Uzun Hasan at 30: a tall Turkmen chief with a black beard and moustache, a tall red Turkmen cap, a patterned silk kaftan. Persian court painting style. |
| `jahan_shah.png` | Lord of the Qara Qoyunlu, 56 | Jahan Shah at 56: a Turkmen ruler with a greying beard, a jewelled turban, a rich blue silk robe, holding a book of poetry. Persian court painting style. |
| `abu_said.png` | Timurid sultan at Samarkand, 29 | Abu Sa'id Mirza at 29: a Timurid prince with a dark beard, a white turban, a fur-collared robe, a bow at his side. Persian court painting style. |
| `bahlul.png` | Sultan of Delhi, 52 | Sultan Bahlul Lodi at 52: an Afghan ruler with a full black beard, a white turban, a plain white robe and a sword. Indian court painting style. |
| `mahmud_kh.png` | Sultan of Malwa, 49 | Sultan Mahmud Khalji of Malwa at 49: a strong-faced ruler with a short beard, a jewelled turban, a gold-embroidered robe. Indian court painting style. |
| `kumbha.png` | Rana of Mewar, 36 | Rana Kumbha of Mewar at 36: a Rajput king with a curled moustache, a jewelled turban, pearl necklaces, a white jama. Rajput painting style. |
| `zara_yaqob.png` | Emperor of Ethiopia, 54 | Emperor Zara Yaqob of Ethiopia at 54: a dignified ruler with a short beard, a gold crown, white robes, holding a hand cross. Ethiopian painting style. |

---

## Ruling-system medallions (Phase 20.8, drawn in code, no painting)

The five ruling-system windows and the "Crowns to claim" list (owner's
picks, 29 Nov 2026; `docs/DESIGN.md`, "Ruling-system screens") need **no
new paintings**: they use shields, the Phase 20 Theme and pictures drawn
in code. The only new pictures are six left-column medallions. They are
line drawings on the 24 × 24 grid like the others: Gemini adds each path
to `ICONS` and each key to `MEDALLIONS` in `tools/uiart/ui_art_concept.py`
(new entries last, so older art never changes), re-runs `--kit`, and
commits the new PNGs in `godot/assets/ui/medallions/`.

| Medallion key | Window | Picture | Suggested path (24 × 24) |
|---|---|---|---|
| `shogunate` | The Bakufu | `torii`: a torii gate | `M3 6c4 1 14 1 18 0M5 9h14M7 6v15M17 6v15M12 6v3` |
| `mandate` | The Tributary Court | `sun`: a sun with rays (Heaven) | `M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2` |
| `sejm` | The Sejm | `chamber`: a half-circle hall of seats | `M3 18a9 9 0 0 1 18 0zM7 18a5 5 0 0 1 10 0M3 21h18` |
| `kurultai` | The Kurultai | `tug`: a horsetail standard | `M12 3v18M10 3l2-1 2 1M12 6c-4 3-5 7-4 11M12 6c4 3 5 7 4 11M12 6v10` |
| `mandala` | The Mandala | `lotus`: a lotus flower | `M12 20c-3-2-4-6 0-12c4 6 3 10 0 12zM12 20c-5 0-8-3-9-7c4 0 7 2 9 7zM12 20c5 0 8-3 9-7c-4 0-7 2-9 7zM5 21h14` |
| `crowns` | Crowns to claim | `claim`: a crown under a star | `M4 10l4 3 4-6 4 6 4-3-2 9H6zM12 2l1 2h2l-1.5 1.5.5 2-2-1-2 1 .5-2L9 4h2z` |

If a path looks wrong in the medallion, adjust it freely; only the
subject matters. The Imperial Diet keeps its `capital` (star) medallion.

---

## Mission pictures (Phase 21, folder `missions/`, all **Wide**)

The mission tree screen (owner's pick B, 3 Dec 2026; `docs/DESIGN.md`,
"Mission tree screen") shows each mission's picture small in the tree
and big on the mission's page, both **Wide** 16:9. Keep the main subject
in the middle and fairly large: the tree shows it at about the size of a
playing card. The file name is the mission's key.

Not every mission needs its own painting. A full tree has 60–80
missions; the **headline missions** below (the big turning points,
forks and crowns) get one each, a mission may share an event painting,
and the rest show the plain parchment placeholder until painted. When
Gemini writes the trees (G19) it uses these keys for these missions and
adds a prompt here for any other mission it thinks deserves a painting.

**124 pictures**: 64 for the 11 first full trees and 60 for the other
major powers (Portugal, Austria, Hungary, Venice, Delhi, Vijayanagara,
Ming, Joseon, Ashikaga, Ayutthaya, Mali, Songhai).

#### Ottoman Empire (the missions in the mock-up)

| File | Prompt |
|---|---|
| `ott_the_city_is_ours.png` | Sultan Mehmed II riding through a breached gate of Constantinople at dawn, Janissaries and banners around him, the dome of Hagia Sophia ahead, smoke over the walls. |
| `ott_rebuild_the_city.png` | Builders and masons rebuilding Constantinople at sunset: scaffolding on a new mosque, a covered bazaar going up, Turkish, Greek, Armenian and Jewish settlers arriving with carts by the Golden Horn. |
| `ott_claims_on_albania.png` | An Ottoman envoy and a scribe at a table spread with old charters and a map of the Albanian coast, a wax seal being pressed, a window showing mountains. |
| `ott_skanderbegs_mountains.png` | The castle of Krujë on its crag in the Albanian mountains, an Ottoman army with a great bombard camped below, smoke drifting across the cliffs. |
| `ott_the_danube_line.png` | The fortress of Belgrade where the Sava meets the Danube, Ottoman tents and river galleys around it, cannon smoke, evening light. |
| `ott_janissary_corps.png` | Ranks of Janissaries in tall white felt caps and red and blue coats drilling with matchlocks in a palace courtyard, an officer with a staff watching. |
| `ott_kayser_i_rum.png` | A young sultan seated beneath Byzantine arches with a gold Roman crown on a red cushion before him, Greek and Turkish dignitaries bowing. |
| `ott_two_sanctuaries.png` | An Ottoman sultan receiving the keys of Mecca and Medina from a sharif in a green-hung pavilion, the Kaaba's black cloth visible in the distance, pilgrims. |
| `ott_crimean_protectorate.png` | A Crimean Tatar khan in a fur-trimmed cap and his horsemen meeting Ottoman envoys on the steppe near white felt tents, horse-tail standards in the wind. |
| `ott_lake_ottoman.png` | An Ottoman galley fleet with lateen sails crossing the Black Sea, a coastal fortress with a minaret on the shore, calm water and wide sky. |
| `ott_humble_karaman.png` | Ottoman cavalry with lances and red banners riding across the Anatolian plateau towards the walled town of Konya, mountains behind. |

#### Mamluk Sultanate

| File | Prompt |
|---|---|
| `mam_guard_the_holy_cities.png` | Mamluk emirs escorting the pilgrim caravan and the richly covered mahmal litter out of Cairo towards Mecca, camels, banners and crowds. |
| `mam_cilician_frontier.png` | Mamluk lancers in plumed helmets defending a mountain pass in Cilicia against Ottoman troops, a castle on a ridge, dust and arrows. |
| `mam_red_sea_fleet.png` | Mamluk galleys and carracks being fitted out at Suez to sail against the Portuguese, shipwrights, timber, Venetian advisers. |
| `mam_cairo_renewed.png` | The domes and minarets of Cairo seen from the Citadel at golden hour, the Nile beyond, markets busy below. |
| `mam_hold_aleppo.png` | The great citadel of Aleppo on its mound, a Mamluk governor's procession crossing the bridge to its gate. |

#### Aq Qoyunlu

| File | Prompt |
|---|---|
| `akk_fall_of_jahan_shah.png` | Turkmen horsemen of the White Sheep overrunning the camp of the Black Sheep in the snowy mountains, banners and fallen tents. |
| `akk_court_at_tabriz.png` | Uzun Hasan holding court in a tiled palace hall in Tabriz, Turkmen chiefs, Persian scholars and Venetian envoys in red robes before him. |
| `akk_venetian_guns.png` | Venetian envoys unloading bronze cannon and handguns at a Levantine port for a Turkmen army, camels waiting. |
| `akk_otlukbeli.png` | Turkmen cavalry charging an Ottoman line of cannon and wagons in the hills of eastern Anatolia, smoke and dust. |
| `akk_master_of_iran.png` | A Turkmen ruler riding into Isfahan through a tiled gate, citizens bowing, the dome of the Friday Mosque behind. |

#### Qara Qoyunlu

| File | Prompt |
|---|---|
| `qar_blue_mosque.png` | The Blue Mosque of Tabriz being finished, its turquoise and cobalt tiles shining, a Turkmen princess inspecting the work. |
| `qar_herat_campaign.png` | Black Sheep Turkmen horsemen riding up to the walls of Herat under a winter sky, the city's minarets behind. |
| `qar_baghdad.png` | The walls of Baghdad on the Tigris, round boats on the river, a Turkmen governor's banner over the gate. |
| `qar_poet_king.png` | Jahan Shah reading poetry in a garden pavilion in Tabriz, courtiers, musicians and a pool with roses. |
| `qar_unite_the_turkmen.png` | Turkmen chiefs of rival clans swearing an oath over a sword before a domed tent, horses and banners around them. |

#### Iran (the Persia crown) — the faith fork

| File | Prompt |
|---|---|
| `per_proclaim_iran.png` | A shah crowned in a tiled hall in Tabriz, a jewelled crown and a sword laid before him, emirs and scholars bowing. |
| `per_path_shia.png` | Qizilbash warriors in red caps with twelve folds gathered before a young shah in Tabriz, banners with the names of the Imams. |
| `per_path_sunni.png` | Sunni scholars in white turbans debating in a madrasa courtyard in Herat, books open, a ruler listening. |
| `per_path_zoroastrian.png` | Priests in white tending a sacred fire in a domed fire temple in Yazd, a Persian prince watching in awe. |
| `per_isfahan.png` | Isfahan as a capital: a great square with a tiled mosque and a palace balcony, polo players, merchants. |
| `per_gulf_trade.png` | The island port of Hormuz, Persian and Indian ships, bales of silk and spices on the quay. |

#### Timurids

| File | Prompt |
|---|---|
| `tim_reunite_the_house.png` | A Timurid prince receiving the submission of rival princes in a garden camp near Samarkand, banners and fine tents. |
| `tim_herat_renaissance.png` | Poets, painters and calligraphers at the court of Herat in a blossoming garden, a prince listening, manuscripts open. |
| `tim_observatory.png` | The great observatory of Samarkand with its huge curved stone sextant, astronomers with instruments under the stars. |
| `tim_against_the_uzbeks.png` | Timurid horse archers clashing with Uzbek riders on the steppe by the Syr Darya, dust and arrows. |
| `tim_registan.png` | The Registan of Samarkand with its tiled madrasas, a crowd and a royal procession at midday. |

#### Spain (Castile and Aragon)

| File | Prompt |
|---|---|
| `cas_union_of_crowns.png` | The secret wedding of Isabella of Castile and Ferdinand of Aragon in Valladolid, 1469, candlelight, a few nobles and a priest. |
| `cas_fall_of_granada.png` | The last emir of Granada handing the keys of the Alhambra to the Catholic Monarchs on horseback, the red palace behind, 1492. |
| `cas_canaries.png` | Castilian soldiers landing on a beach of the Canary Islands, volcanic mountains, island warriors watching from the rocks. |
| `cas_african_presidios.png` | Spanish troops building a fortress at Melilla on the North African coast, ships at anchor, 1497. |
| `cas_italian_wars.png` | Spanish infantry with pikes and arquebuses behind a ditch at Cerignola, French cavalry charging, smoke. |
| `spa_proclaim_spain.png` | The crowns of Castile and Aragon side by side on a cushion before a throne, the castles-and-lions and red-and-gold banners hung together. |

#### England

| File | Prompt |
|---|---|
| `eng_hold_calais.png` | The walls and harbour of Calais with English banners, a garrison on the ramparts and ships in the Channel. |
| `eng_wars_of_the_roses.png` | After the battle of Bosworth: a crown found in a hawthorn bush handed up to a mounted nobleman, soldiers cheering. |
| `eng_tudor_navy.png` | A great carrack with many guns being launched at Portsmouth, crowds and a king watching from a stand. |
| `eng_wales_and_marches.png` | The council of Wales and the Marches meeting in the great hall of Ludlow Castle, clerks, lords and Welsh gentry. |
| `eng_scotland.png` | English and Scottish armies clashing on the hillside at Flodden, pikes and bills, banners in the rain. |
| `eng_ireland.png` | An English deputy's castle on the edge of the Pale near Dublin, an earthwork ditch, Irish horsemen watching from the hills. |

#### France

| File | Prompt |
|---|---|
| `fra_castillon.png` | French cannon firing from a fortified camp at Castillon, 1453, English men-at-arms charging into the smoke. |
| `fra_burgundy_inheritance.png` | King Louis XI receiving the homage of Burgundian lords in a stone hall, a map of the Low Countries on the table. |
| `fra_brittany_marriage.png` | The marriage of the young Anne of Brittany and King Charles VIII in a castle chapel, ermine banners of Brittany. |
| `fra_italian_wars.png` | The French army with bronze cannon entering Naples in triumph, 1495, crowds on balconies. |
| `fra_royal_army.png` | French gendarmes in full plate and lances reviewing before the king, royal fleur-de-lis banners, a parade field. |

#### Muscovy and Russia

| File | Prompt |
|---|---|
| `mos_novgorod.png` | The veche bell of Novgorod being taken down from its tower by Muscovite soldiers, townspeople watching in silence, 1478. |
| `mos_ugra.png` | Muscovite and Tatar armies facing each other across the frozen Ugra river, 1480, banners and smoke from campfires. |
| `mos_third_rome.png` | Italian and Russian builders raising the white Dormition Cathedral in the Moscow Kremlin, onion domes, priests blessing the work. |
| `mos_kazan.png` | Russian troops storming the walls of Kazan, siege towers and cannon, the city's mosques behind, 1552. |
| `rus_proclaim_tsardom.png` | The crowning of a tsar in a candlelit cathedral, the Cap of Monomakh, golden icons and bearded boyars. |

#### Granada and Al-Andalus

| File | Prompt |
|---|---|
| `gra_alhambra_court.png` | The emir of Granada in the Court of the Lions of the Alhambra, courtiers, fountains and fine plaster arches. |
| `gra_maghreb_allies.png` | Envoys from Granada received by a North African sultan in Fez, gifts of silk and horses, Andalusi refugees in the crowd. |
| `gra_hold_the_frontier.png` | Nasrid horsemen with leather shields guarding a white hill town on the frontier, Castilian riders in the distance. |
| `als_proclaim_al_andalus.png` | A ruler of Granada riding into Córdoba, Andalusi banners, the great mosque's arches behind, citizens lining the streets. |
| `als_cordoba_restored.png` | The forest of red-and-white striped arches inside the Great Mosque of Córdoba, worshippers and lamps. |

### The other major powers (added 3 Dec 2026)

#### Portugal

| File | Prompt |
|---|---|
| `por_african_strongholds.png` | Portuguese knights storming the sea gate of Ksar es-Seghir on the Moroccan coast, galleys and carracks offshore, 1458. |
| `por_sagres_navigators.png` | Navigators and mapmakers bent over charts, an astrolabe and a globe in a stone room above the sea at Sagres, caravels at anchor below. |
| `por_elmina.png` | Portuguese builders raising the white castle of São Jorge da Mina on the Gold Coast, local chiefs and traders watching, 1482. |
| `por_cape_of_good_hope.png` | Two caravels battling huge waves under storm clouds off a rocky southern cape, sailors hauling ropes. |
| `por_india_route.png` | Portuguese ships arriving at Calicut, a crowd on the beach, a Hindu ruler's envoys in white with parasols, coconut palms. |

#### Austria

| File | Prompt |
|---|---|
| `aus_aeiou.png` | Emperor Frederick III in a Gothic chamber marking his motto on a stone tablet, a scribe and courtiers beside him, the Habsburg arms on the wall. |
| `aus_burgundian_marriage.png` | The wedding of Maximilian of Austria and Mary of Burgundy in Ghent, 1477, rich Flemish costume, candles and tapestries. |
| `aus_vienna_regained.png` | Habsburg troops entering Vienna through a gate below St Stephen's Cathedral, citizens cheering, 1490. |
| `aus_bohemia_hungary.png` | Two crowns, of Bohemia and of Hungary, carried in procession into a cathedral towards a Habsburg prince. |
| `aus_imperial_crown.png` | The Imperial Crown of the Holy Roman Empire on a velvet cushion before the seven electors in their red robes. |

#### Hungary

| File | Prompt |
|---|---|
| `hun_belgrade_relief.png` | Hungarian and crusader river boats breaking the Ottoman blockade of Belgrade on the Danube, smoke and fire, 1456. |
| `hun_black_army.png` | The mercenary Black Army of King Matthias in dark armour and black banners drawn up on a plain, guns and war wagons. |
| `hun_corvina_library.png` | King Matthias Corvinus in his library at Buda among scholars, illuminated manuscripts open on lecterns. |
| `hun_vienna_taken.png` | King Matthias riding into Vienna in triumph, Hungarian hussars, the spire of St Stephen's, 1485. |
| `hun_hold_the_border.png` | A chain of Hungarian border castles along a river valley, a garrison watching Ottoman raiders in the distance. |

#### Venice

| File | Prompt |
|---|---|
| `ven_marriage_of_the_sea.png` | The Doge on the golden state barge casting a ring into the lagoon, gondolas and galleys all around, Venice behind. |
| `ven_stato_da_mar.png` | Venetian galleys in the harbour of Candia on Crete, the winged lion on the fortress gate, merchants unloading wine and spices. |
| `ven_cyprus.png` | Queen Caterina Cornaro handing over the crown of Cyprus to Venetian officials in Famagusta, 1489. |
| `ven_terraferma.png` | Venetian condottieri and infantry on a road in the Po plain, walled towns and poplars, the lion banner. |
| `ven_arsenal.png` | Shipwrights in the Arsenal of Venice building galleys in a long row of covered docks, timber and pitch. |

#### Delhi

| File | Prompt |
|---|---|
| `del_lodi_restoration.png` | An Afghan sultan holding court in a red sandstone hall in Delhi, Afghan nobles in turbans seated on carpets. |
| `del_jaunpur_war.png` | Delhi's war elephants and Afghan horsemen clashing with Jaunpur's army on a plain by the Ganges. |
| `del_agra.png` | Builders founding a new capital at Agra on the Yamuna, a sultan inspecting the walls, boats on the river. |
| `del_afghan_nobles.png` | Afghan chiefs swearing loyalty to a sultan, hands on a Qur'an, tents and horses in a camp. |
| `del_gangetic_plain.png` | A Delhi army on the march across the Gangetic plain at dawn, elephants, banners and villages in the mist. |

#### Vijayanagara

| File | Prompt |
|---|---|
| `vij_hampi.png` | The city of Vijayanagara among giant boulders, the tall gopuram of a temple, crowds in the bazaar street, the Tungabhadra river. |
| `vij_raichur_doab.png` | Vijayanagara's army with war elephants and cannon facing a Bahmani fortress across the Raichur plain. |
| `vij_horse_trade.png` | Arab and Persian horse traders unloading fine horses at a Malabar port for Vijayanagara's buyers. |
| `vij_mahanavami.png` | The Mahanavami festival: the king on a great stone platform watching dancers, elephants and soldiers parade. |
| `vij_nayakas.png` | Nayaka governors kneeling before the Vijayanagara king to receive their lands, gold and silk gifts. |

#### Ming

| File | Prompt |
|---|---|
| `mng_northern_walls.png` | Ming workers and soldiers building brick watchtowers of the Great Wall along a mountain ridge, steppe beyond. |
| `mng_restore_the_emperor.png` | An emperor returning to the Forbidden City from Mongol captivity, officials kneeling in the snow before the gate. |
| `mng_grand_canal.png` | Grain barges on the Grand Canal passing a lock and a city gate, boatmen and officials with registers. |
| `mng_tributary_embassies.png` | Foreign envoys from many lands bringing gifts before the Ming emperor in a red-pillared hall, giraffes and horses among the tribute. |
| `mng_coastal_defence.png` | Ming soldiers and war junks guarding a fortified harbour against pirate ships, cannon smoke on the water. |

#### Joseon

| File | Prompt |
|---|---|
| `jos_hangul.png` | Scholars presenting a new written alphabet to a Korean king in a palace hall, brushes and paper, early morning light. |
| `jos_northern_frontier.png` | Joseon soldiers in padded armour building forts along the Yalu River, Jurchen horsemen watching from the hills. |
| `jos_turtle_ships.png` | Korean warships with armoured, spiked roofs rowing out of a harbour, cannon ports open. |
| `jos_civil_service.png` | Young scholars writing exam essays in rows at the palace courtyard, officials watching from a pavilion. |
| `jos_tsushima.png` | Joseon and Japanese envoys exchanging seals and trade permits on a dock at Tsushima, small ships. |

#### Ashikaga Shogunate

| File | Prompt |
|---|---|
| `ash_silver_pavilion.png` | The Silver Pavilion in its moss garden at Kyoto, the shogun at a tea gathering with monks and artists. |
| `ash_onin_war.png` | Samurai armies fighting in the burning streets of Kyoto, temple roofs aflame, 1467. |
| `ash_tally_trade.png` | Japanese trading ships with tally permits arriving at Ningbo, Ming officials checking documents. |
| `ash_reunite_the_realm.png` | A warlord's army with banners and matchlocks marching into Kyoto, townspeople bowing at the gate. |
| `ash_castle_towns.png` | A new hilltop castle with white walls and curved roofs above a busy castle town and rice fields. |

#### Ayutthaya

| File | Prompt |
|---|---|
| `ayu_ayutthaya_capital.png` | The island city of Ayutthaya with its tall white prangs and golden spires, boats crowding the rivers around it. |
| `ayu_lan_na_war.png` | Siamese and Lan Na war elephants duelling in a forest clearing, armoured riders with long-handled blades. |
| `ayu_angkor.png` | Siamese soldiers among the stone towers of Angkor, a monk and a captain looking at the great temple. |
| `ayu_maritime_trade.png` | Chinese junks, Persian ships and Siamese boats at Ayutthaya's foreign quarter, warehouses and merchants. |
| `ayu_sakdina.png` | Siamese officials recording ranks of land and people on palm-leaf registers before a king on a raised throne. |

#### Mali

| File | Prompt |
|---|---|
| `mal_timbuktu.png` | The mud-brick Sankore mosque of Timbuktu, scholars and students with manuscripts in its courtyard. |
| `mal_hold_the_niger.png` | Mali's horsemen in quilted armour defending a river crossing on the Niger against Songhai canoes. |
| `mal_gold_fields.png` | Miners panning gold from riverbanks in the Bambuk hills, a royal official weighing the gold dust. |
| `mal_mansa_court.png` | A mansa enthroned under a silk parasol in a palace yard, a griot speaking, courtiers bowing with dust on their heads. |
| `mal_atlantic_coast.png` | Mali's officials meeting Portuguese traders on the Gambia river, canoes and a caravel at anchor. |

#### Songhai

| File | Prompt |
|---|---|
| `son_sonni_ali.png` | Sonni Ali's cavalry charging along the Niger with a fleet of war canoes beside them, Timbuktu in the distance. |
| `son_jenne.png` | The siege of Jenne, its great mud-brick mosque and walls on an island in the floodplain, Songhai camp around it. |
| `son_askia_pilgrimage.png` | Askia Muhammad's caravan setting out for Mecca, camels loaded with gold, horsemen and scholars. |
| `son_gao.png` | The market and mosque of Gao on the Niger, salt slabs, cloth and kola nuts, boats on the river. |
| `son_hausa_campaign.png` | Songhai horsemen riding up to the walls of a Hausa city on the savannah, archers on the battlements. |
