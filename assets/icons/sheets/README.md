# Ícones em folhas limpas

Uma folha por escopo, para usar em outros apps: PNG com transparência, sem texto, **todas
com 1024 x 1024**, numa grade de 8 x 8 células de **128 x 128** (o dobro do tamanho do jogo).
As células são preenchidas da esquerda para a direita e de cima para baixo; as que sobram
ficam vazias. Cada ícone ocupa a célula com 4 px de margem.

Geradas por `python -I tools/export_assets.py temp`, a partir das folhas-fonte em
`temp/arte/` (fora do git). A grade com nomes e números está em [../icons.png](../icons.png).

## [Rastreamento, minimapa e addons](01-rastreamento-minimapa-e-addons.png)

Menu de rastreamento do minimapa, botões do minimapa, ícones dos addons e a seta do jogador.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | auctioneer | `Map/Media/Tracking/auctioneer.tga` |
| 2 | 1, 2 | banker | `Map/Media/Tracking/banker.tga` |
| 3 | 1, 3 | battlemaster | `Map/Media/Tracking/battlemaster.tga` |
| 4 | 1, 4 | flightmaster | `Map/Media/Tracking/flightmaster.tga` |
| 5 | 1, 5 | food | `Map/Media/Tracking/food.tga` |
| 6 | 1, 6 | innkeeper | `Map/Media/Tracking/innkeeper.tga` |
| 7 | 1, 7 | mailbox | `Map/Media/Tracking/mailbox.tga` |
| 8 | 1, 8 | classtrainer | `Map/Media/Tracking/classtrainer.tga` |
| 9 | 2, 1 | professiontrainer | `Map/Media/Tracking/professiontrainer.tga` |
| 10 | 2, 2 | reagents | `Map/Media/Tracking/reagents.tga` |
| 11 | 2, 3 | repair | `Map/Media/Tracking/repair.tga` |
| 12 | 2, 4 | stablemaster | `Map/Media/Tracking/stablemaster.tga` |
| 13 | 2, 5 | transmog | `Map/Media/Tracking/transmog.tga` |
| 14 | 2, 6 | poi | `Map/Media/Tracking/poi.tga` |
| 15 | 2, 7 | target | `Map/Media/Tracking/target.tga` |
| 16 | 2, 8 | focus | `Map/Media/Tracking/focus.tga` |
| 17 | 3, 1 | questpoi | `Map/Media/Tracking/questpoi.tga` |
| 18 | 3, 2 | tracking | `Map/Media/Minimap/tracking.tga` |
| 19 | 3, 3 | calendar | `Map/Media/Minimap/calendar.tga` |
| 20 | 3, 4 | addons | `Map/Media/Minimap/addons.tga` |
| 21 | 3, 5 | icon | `Hub/Media/icon.tga` |
| 22 | 3, 6 | icon | `Map/Media/icon.tga` |
| 23 | 3, 7 | icon | `Groups/Media/icon.tga` |
| 24 | 3, 8 | bug | `Hub/Media/bug.tga` |
| 25 | 4, 1 | player_arrow | `Map/Media/Pins/player_arrow.tga` |

## [Mapa 3D](02-mapa-3d.png)

Botão "Mapa 3D" na coluna de botões do mapa-múndi (as imagens do minimapa em qualquer zoom).

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | map3d | `Map/Media/map3d.tga` |

## [Marcadores do mapa](03-marcadores-do-mapa.png)

Marcadores que o jogador põe no mapa (Markers.lua guarda pelo número: a ordem é fixa).

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | star | `Map/Media/Markers/star.tga` |
| 2 | 1, 2 | circle | `Map/Media/Markers/circle.tga` |
| 3 | 1, 3 | diamond | `Map/Media/Markers/diamond.tga` |
| 4 | 1, 4 | triangle | `Map/Media/Markers/triangle.tga` |
| 5 | 1, 5 | moon | `Map/Media/Markers/moon.tga` |
| 6 | 1, 6 | square | `Map/Media/Markers/square.tga` |
| 7 | 1, 7 | cross | `Map/Media/Markers/cross.tga` |
| 8 | 1, 8 | skull | `Map/Media/Markers/skull.tga` |
| 9 | 2, 1 | chest | `Map/Media/Markers/chest.tga` |
| 10 | 2, 2 | herb | `Map/Media/Markers/herb.tga` |
| 11 | 2, 3 | ore | `Map/Media/Markers/ore.tga` |
| 12 | 2, 4 | fish | `Map/Media/Markers/fish.tga` |
| 13 | 2, 5 | map | `Map/Media/Markers/map.tga` |
| 14 | 2, 6 | sword | `Map/Media/Markers/sword.tga` |
| 15 | 2, 7 | note | `Map/Media/Markers/note.tga` |
| 16 | 2, 8 | question | `Map/Media/Markers/question.tga` |

## [Pinos do mapa](04-pinos-do-mapa.png)

Pinos do mapa-múndi e do minimapa: voos, masmorras, transportes, raros, convergências.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | quest_progress | `Map/Media/Pins/quest_progress.tga` |
| 2 | 1, 2 | selection_ring | `Map/Media/Pins/selection_ring.tga` |
| 3 | 1, 3 | capital | `Map/Media/Pins/capital.tga` |
| 4 | 1, 4 | flight_alliance | `Map/Media/Pins/flight_alliance.tga` |
| 5 | 1, 5 | flight_horde | `Map/Media/Pins/flight_horde.tga` |
| 6 | 1, 6 | flight_neutral | `Map/Media/Pins/flight_neutral.tga` |
| 7 | 1, 7 | flight_unknown | `Map/Media/Pins/flight_unknown.tga` |
| 8 | 1, 8 | dungeon | `Map/Media/Pins/dungeon.tga` |
| 9 | 2, 1 | raid | `Map/Media/Pins/raid.tga` |
| 10 | 2, 2 | dungeon_raid | `Map/Media/Pins/dungeon_raid.tga` |
| 11 | 2, 3 | dungeon_path | `Map/Media/Pins/dungeon_path.tga` |
| 12 | 2, 4 | boat | `Map/Media/Pins/boat.tga` |
| 13 | 2, 5 | zeppelin | `Map/Media/Pins/zeppelin.tga` |
| 14 | 2, 6 | tram | `Map/Media/Pins/tram.tga` |
| 15 | 2, 7 | rare | `Map/Media/Pins/rare.tga` |
| 16 | 2, 8 | rare_elite | `Map/Media/Pins/rare_elite.tga` |
| 17 | 3, 1 | rare_dead | `Map/Media/Pins/rare_dead.tga` |
| 18 | 3, 2 | convergence_elemental | `Map/Media/Pins/convergence_elemental.tga` |
| 19 | 3, 3 | convergence_leyline | `Map/Media/Pins/convergence_leyline.tga` |

## [Missões](05-missoes.png)

Pinos de missão no mapa e no minimapa (disponível, entregar, diária, objetivos).

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | quest_available | `Map/Media/Pins/quest_available.tga` |
| 2 | 1, 2 | quest_turnin | `Map/Media/Pins/quest_turnin.tga` |
| 3 | 1, 3 | quest_daily_available | `Map/Media/Pins/quest_daily_available.tga` |
| 4 | 1, 4 | quest_daily_turnin | `Map/Media/Pins/quest_daily_turnin.tga` |
| 5 | 1, 5 | quest_poi_complete | `Map/Media/Pins/quest_poi_complete.tga` |
| 6 | 1, 6 | quest_poi_complete_selected | `Map/Media/Pins/quest_poi_complete_selected.tga` |
| 7 | 1, 7 | quest_poi_progress | `Map/Media/Pins/quest_poi_progress.tga` |
| 8 | 1, 8 | quest_poi_progress_selected | `Map/Media/Pins/quest_poi_progress_selected.tga` |
| 9 | 2, 1 | quest_turnin_incomplete | `Map/Media/Pins/quest_turnin_incomplete.tga` |
| 10 | 2, 2 | lowquest | `Map/Media/Tracking/lowquest.tga` |

## [Morte](06-morte.png)

Cemitério (curandeiro espiritual) e lápide do corpo no mapa.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | graveyard | `Map/Media/Pins/graveyard.tga` |
| 2 | 1, 2 | corpse | `Map/Media/Pins/corpse.tga` |

## [HUD](07-hud.png)

Botões das bolsas e do banco (ordenar, comprar espaço, banco) e o de sair do voo.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | sort | `Hub/Media/sort.tga` |
| 2 | 1, 2 | buyslot | `Hub/Media/buyslot.tga` |
| 3 | 1, 3 | bank | `Hub/Media/bank.tga` |
| 4 | 1, 4 | leave | `Hub/Media/leave.tga` |

## [Brilho de objetos](08-brilho-de-objetos.png)

Categorias do Hub Glow (minério, erva, missão, baú, boia, saque, outro).

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | cat_ore | `Hub/Glow/Media/cat_ore.tga` |
| 2 | 1, 2 | cat_herb | `Hub/Glow/Media/cat_herb.tga` |
| 3 | 1, 3 | cat_quest | `Hub/Glow/Media/cat_quest.tga` |
| 4 | 1, 4 | cat_chest | `Hub/Glow/Media/cat_chest.tga` |
| 5 | 1, 5 | cat_bobber | `Hub/Glow/Media/cat_bobber.tga` |
| 6 | 1, 6 | cat_loot | `Hub/Glow/Media/cat_loot.tga` |
| 7 | 1, 7 | cat_other | `Hub/Glow/Media/cat_other.tga` |

## [Janela do personagem](09-janela-do-personagem.png)

Sub-abas da janela do personagem.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | tab_stats | `Media/Character/tab_stats.tga` |
| 2 | 1, 2 | tab_titles | `Media/Character/tab_titles.tga` |
| 3 | 1, 3 | tab_equipment | `Media/Character/tab_equipment.tga` |

## [Abas laterais das janelas](10-abas-laterais-das-janelas.png)

Abas do personagem, mapa, grupo, correio, legado, guilda, coleções e profissões.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | char_reputation | `Media/Tabs/char_reputation.tga` |
| 2 | 1, 2 | char_skills | `Media/Tabs/char_skills.tga` |
| 3 | 1, 3 | char_pvp | `Media/Tabs/char_pvp.tga` |
| 4 | 1, 4 | char_currency | `Media/Tabs/char_currency.tga` |
| 5 | 1, 5 | char_statistics | `Media/Tabs/char_statistics.tga` |
| 6 | 1, 6 | map_quests | `Media/Tabs/map_quests.tga` |
| 7 | 1, 7 | map_events | `Media/Tabs/map_events.tga` |
| 8 | 1, 8 | map_legend | `Media/Tabs/map_legend.tga` |
| 9 | 2, 1 | lfg_listing | `Media/Tabs/lfg_listing.tga` |
| 10 | 2, 2 | lfg_browse | `Media/Tabs/lfg_browse.tga` |
| 11 | 2, 3 | lfg_who | `Media/Tabs/lfg_who.tga` |
| 12 | 2, 4 | lfg_groups | `Media/Tabs/lfg_groups.tga` |
| 13 | 2, 5 | mail_inbox | `Media/Tabs/mail_inbox.tga` |
| 14 | 2, 6 | mail_send | `Media/Tabs/mail_send.tga` |
| 15 | 2, 7 | legacy_track | `Media/Tabs/legacy_track.tga` |
| 16 | 2, 8 | legacy_challenges | `Media/Tabs/legacy_challenges.tga` |
| 17 | 3, 1 | legacy_tree | `Media/Tabs/legacy_tree.tga` |
| 18 | 3, 2 | guild_chat | `Media/Tabs/guild_chat.tga` |
| 19 | 3, 3 | guild_roster | `Media/Tabs/guild_roster.tga` |
| 20 | 3, 4 | guild_benefits | `Media/Tabs/guild_benefits.tga` |
| 21 | 3, 5 | guild_info | `Media/Tabs/guild_info.tga` |
| 22 | 3, 6 | guild_playstyle | `Media/Tabs/guild_playstyle.tga` |
| 23 | 3, 7 | coll_mounts | `Media/Tabs/coll_mounts.tga` |
| 24 | 3, 8 | coll_pets | `Media/Tabs/coll_pets.tga` |
| 25 | 4, 1 | coll_toys | `Media/Tabs/coll_toys.tga` |
| 26 | 4, 2 | coll_heirlooms | `Media/Tabs/coll_heirlooms.tga` |
| 27 | 4, 3 | coll_appearances | `Media/Tabs/coll_appearances.tga` |
| 28 | 4, 4 | prof_overview | `Media/Tabs/prof_overview.tga` |
| 29 | 4, 5 | prof_alchemy | `Media/Tabs/prof_alchemy.tga` |
| 30 | 4, 6 | prof_blacksmithing | `Media/Tabs/prof_blacksmithing.tga` |
| 31 | 4, 7 | prof_enchanting | `Media/Tabs/prof_enchanting.tga` |
| 32 | 4, 8 | prof_engineering | `Media/Tabs/prof_engineering.tga` |
| 33 | 5, 1 | prof_herbalism | `Media/Tabs/prof_herbalism.tga` |
| 34 | 5, 2 | prof_leatherworking | `Media/Tabs/prof_leatherworking.tga` |
| 35 | 5, 3 | prof_mining | `Media/Tabs/prof_mining.tga` |
| 36 | 5, 4 | prof_skinning | `Media/Tabs/prof_skinning.tga` |
| 37 | 5, 5 | prof_tailoring | `Media/Tabs/prof_tailoring.tga` |
| 38 | 5, 6 | prof_cooking | `Media/Tabs/prof_cooking.tga` |
| 39 | 5, 7 | prof_firstaid | `Media/Tabs/prof_firstaid.tga` |
| 40 | 5, 8 | prof_fishing | `Media/Tabs/prof_fishing.tga` |

## [Micromenu](11-micromenu.png)

Botões do micromenu.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | micro_professions | `Media/Micro/micro_professions.tga` |
| 2 | 1, 2 | micro_spellbook | `Media/Micro/micro_spellbook.tga` |
| 3 | 1, 3 | micro_talents | `Media/Micro/micro_talents.tga` |
| 4 | 1, 4 | micro_achievements | `Media/Micro/micro_achievements.tga` |
| 5 | 1, 5 | micro_legacy | `Media/Micro/micro_legacy.tga` |
| 6 | 1, 6 | micro_questlog | `Media/Micro/micro_questlog.tga` |
| 7 | 1, 7 | micro_guild | `Media/Micro/micro_guild.tga` |
| 8 | 1, 8 | micro_groupfinder | `Media/Micro/micro_groupfinder.tga` |
| 9 | 2, 1 | micro_collections | `Media/Micro/micro_collections.tga` |
| 10 | 2, 2 | micro_journal | `Media/Micro/micro_journal.tga` |
| 11 | 2, 3 | micro_help | `Media/Micro/micro_help.tga` |
| 12 | 2, 4 | micro_store | `Media/Micro/micro_store.tga` |
| 13 | 2, 5 | micro_menu | `Media/Micro/micro_menu.tga` |
| 14 | 2, 6 | micro_housing | `Media/Micro/micro_housing.tga` |

## [Feitiços de profissão](12-feiticos-de-profissao.png)

Feitiços secundários das profissões (desencantar, fundir, rastrear...).

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | sec_disenchant | `Media/Tabs/sec_disenchant.tga` |
| 2 | 1, 2 | sec_smelting | `Media/Tabs/sec_smelting.tga` |
| 3 | 1, 3 | sec_findminerals | `Media/Tabs/sec_findminerals.tga` |
| 4 | 1, 4 | sec_findherbs | `Media/Tabs/sec_findherbs.tga` |
| 5 | 1, 5 | sec_tanning | `Media/Tabs/sec_tanning.tga` |
| 6 | 1, 6 | sec_baittackle | `Media/Tabs/sec_baittackle.tga` |
| 7 | 1, 7 | sec_campfire | `Media/Tabs/sec_campfire.tga` |
| 8 | 1, 8 | sec_lockpicking | `Media/Tabs/sec_lockpicking.tga` |
| 9 | 2, 1 | sec_survey | `Media/Tabs/sec_survey.tga` |
| 10 | 2, 2 | sec_other | `Media/Tabs/sec_other.tga` |

## [Espaços de equipamento](13-espacos-de-equipamento.png)

Espaços vazios da janela do personagem.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | slot_head | `Media/Slots/slot_head.tga` |
| 2 | 1, 2 | slot_shoulder | `Media/Slots/slot_shoulder.tga` |
| 3 | 1, 3 | slot_back | `Media/Slots/slot_back.tga` |
| 4 | 1, 4 | slot_chest | `Media/Slots/slot_chest.tga` |
| 5 | 1, 5 | slot_shirt | `Media/Slots/slot_shirt.tga` |
| 6 | 1, 6 | slot_tabard | `Media/Slots/slot_tabard.tga` |
| 7 | 1, 7 | slot_wrist | `Media/Slots/slot_wrist.tga` |
| 8 | 1, 8 | slot_hands | `Media/Slots/slot_hands.tga` |
| 9 | 2, 1 | slot_waist | `Media/Slots/slot_waist.tga` |
| 10 | 2, 2 | slot_legs | `Media/Slots/slot_legs.tga` |
| 11 | 2, 3 | slot_feet | `Media/Slots/slot_feet.tga` |
| 12 | 2, 4 | slot_mainhand | `Media/Slots/slot_mainhand.tga` |
| 13 | 2, 5 | slot_offhand | `Media/Slots/slot_offhand.tga` |
| 14 | 2, 6 | slot_ranged | `Media/Slots/slot_ranged.tga` |
| 15 | 2, 7 | slot_neck | `Media/Slots/slot_neck.tga` |
| 16 | 2, 8 | slot_finger | `Media/Slots/slot_finger.tga` |
| 17 | 3, 1 | slot_trinket | `Media/Slots/slot_trinket.tga` |
| 18 | 3, 2 | slot_ammo | `Media/Slots/slot_ammo.tga` |

## [Classes e papéis](14-classes-e-papeis.png)

Ícones de classe e de papel (tanque, cura, dano) nas listas e quadros.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | class_warrior | `Media/Classes/class_warrior.tga` |
| 2 | 1, 2 | class_paladin | `Media/Classes/class_paladin.tga` |
| 3 | 1, 3 | class_hunter | `Media/Classes/class_hunter.tga` |
| 4 | 1, 4 | class_rogue | `Media/Classes/class_rogue.tga` |
| 5 | 1, 5 | class_priest | `Media/Classes/class_priest.tga` |
| 6 | 1, 6 | class_shaman | `Media/Classes/class_shaman.tga` |
| 7 | 1, 7 | class_mage | `Media/Classes/class_mage.tga` |
| 8 | 1, 8 | class_warlock | `Media/Classes/class_warlock.tga` |
| 9 | 2, 1 | class_druid | `Media/Classes/class_druid.tga` |
| 10 | 2, 2 | role_tank | `Media/Classes/role_tank.tga` |
| 11 | 2, 3 | role_healer | `Media/Classes/role_healer.tga` |
| 12 | 2, 4 | role_damage | `Media/Classes/role_damage.tga` |

## [Bolsas](15-bolsas.png)

Barra de bolsas: mochila, chaveiro, reagentes, banco.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | bag_backpack | `Media/Bags/bag_backpack.tga` |
| 2 | 1, 2 | bag_keyring | `Media/Bags/bag_keyring.tga` |
| 3 | 1, 3 | bag_reagent | `Media/Bags/bag_reagent.tga` |
| 4 | 1, 4 | bag_bank | `Media/Bags/bag_bank.tga` |

## [Vendedor](16-vendedor.png)

Abas e botões da janela do vendedor.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | merchant_buy | `Media/Tabs/merchant_buy.tga` |
| 2 | 1, 2 | merchant_buyback | `Media/Tabs/merchant_buyback.tga` |
| 3 | 1, 3 | merchant_repair | `Media/Tabs/merchant_repair.tga` |
| 4 | 1, 4 | merchant_repair_one | `Media/Tabs/merchant_repair_one.tga` |
| 5 | 1, 5 | merchant_repair_guild | `Media/Tabs/merchant_repair_guild.tga` |
| 6 | 1, 6 | merchant_junk | `Media/Tabs/merchant_junk.tga` |

## [Casa de leilões](17-casa-de-leiloes.png)

Abas da casa de leilões.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | auction_buy | `Media/Tabs/auction_buy.tga` |
| 2 | 1, 2 | auction_sell | `Media/Tabs/auction_sell.tga` |
| 3 | 1, 3 | auction_auctions | `Media/Tabs/auction_auctions.tga` |

## [Treinamento](18-treinamento.png)

Aba "O que treinar" do grimório.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | spell_training | `Media/Tabs/spell_training.tga` |

## [Diálogo](19-dialogo.png)

Janela de diálogo: etiquetas de missão, conversa, livro, carta, placa.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | tag_new | `Media/Dialogue/tag_new.tga` |
| 2 | 1, 2 | tag_elite | `Media/Dialogue/tag_elite.tga` |
| 3 | 1, 3 | tag_group | `Media/Dialogue/tag_group.tga` |
| 4 | 1, 4 | tag_pvp | `Media/Dialogue/tag_pvp.tga` |
| 5 | 1, 5 | tag_daily | `Media/Dialogue/tag_daily.tga` |
| 6 | 1, 6 | tag_weekly | `Media/Dialogue/tag_weekly.tga` |
| 7 | 1, 7 | tag_legendary | `Media/Dialogue/tag_legendary.tga` |
| 8 | 1, 8 | gossip_talk | `Media/Dialogue/gossip_talk.tga` |
| 9 | 2, 1 | gossip_tabard | `Media/Dialogue/gossip_tabard.tga` |
| 10 | 2, 2 | book | `Media/Dialogue/book.tga` |
| 11 | 2, 3 | letter | `Media/Dialogue/letter.tga` |
| 12 | 2, 4 | plaque | `Media/Dialogue/plaque.tga` |

## [Procurando grupo](20-procurando-grupo.png)

Papéis (tanque, cura, dano) e "aceita novatos" no topo do Procurando grupo.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | role_tank | `Media/GroupFinder/role_tank.tga` |
| 2 | 1, 2 | role_healer | `Media/GroupFinder/role_healer.tga` |
| 3 | 1, 3 | role_dps | `Media/GroupFinder/role_dps.tga` |
| 4 | 1, 4 | new_players | `Media/GroupFinder/new_players.tga` |

## [Especializações](21-especializacoes.png)

Cabeçalho de cada árvore na janela de talentos.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | warrior_arms | `Media/Specs/warrior_arms.tga` |
| 2 | 1, 2 | warrior_fury | `Media/Specs/warrior_fury.tga` |
| 3 | 1, 3 | warrior_protection | `Media/Specs/warrior_protection.tga` |
| 4 | 1, 4 | paladin_holy | `Media/Specs/paladin_holy.tga` |
| 5 | 1, 5 | paladin_protection | `Media/Specs/paladin_protection.tga` |
| 6 | 1, 6 | paladin_retribution | `Media/Specs/paladin_retribution.tga` |
| 7 | 1, 7 | hunter_beastmastery | `Media/Specs/hunter_beastmastery.tga` |
| 8 | 1, 8 | hunter_marksmanship | `Media/Specs/hunter_marksmanship.tga` |
| 9 | 2, 1 | hunter_survival | `Media/Specs/hunter_survival.tga` |
| 10 | 2, 2 | rogue_assassination | `Media/Specs/rogue_assassination.tga` |
| 11 | 2, 3 | rogue_combat | `Media/Specs/rogue_combat.tga` |
| 12 | 2, 4 | rogue_subtlety | `Media/Specs/rogue_subtlety.tga` |
| 13 | 2, 5 | priest_discipline | `Media/Specs/priest_discipline.tga` |
| 14 | 2, 6 | priest_holy | `Media/Specs/priest_holy.tga` |
| 15 | 2, 7 | priest_shadow | `Media/Specs/priest_shadow.tga` |
| 16 | 2, 8 | shaman_elemental | `Media/Specs/shaman_elemental.tga` |
| 17 | 3, 1 | shaman_enhancement | `Media/Specs/shaman_enhancement.tga` |
| 18 | 3, 2 | shaman_restoration | `Media/Specs/shaman_restoration.tga` |
| 19 | 3, 3 | mage_arcane | `Media/Specs/mage_arcane.tga` |
| 20 | 3, 4 | mage_fire | `Media/Specs/mage_fire.tga` |
| 21 | 3, 5 | mage_frost | `Media/Specs/mage_frost.tga` |
| 22 | 3, 6 | warlock_affliction | `Media/Specs/warlock_affliction.tga` |
| 23 | 3, 7 | warlock_demonology | `Media/Specs/warlock_demonology.tga` |
| 24 | 3, 8 | warlock_destruction | `Media/Specs/warlock_destruction.tga` |
| 25 | 4, 1 | druid_balance | `Media/Specs/druid_balance.tga` |
| 26 | 4, 2 | druid_feral | `Media/Specs/druid_feral.tga` |
| 27 | 4, 3 | druid_restoration | `Media/Specs/druid_restoration.tga` |

## [Páginas da janela do personagem](22-paginas-da-janela-do-personagem.png)

Abas nossas abaixo das do jogo: livro-caixa, Personagens, Runs de masmorra e Coleta.

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | char_ledger | `Media/Tabs/char_ledger.tga` |
| 2 | 1, 2 | char_alts | `Media/Tabs/char_alts.tga` |
| 3 | 1, 3 | char_dungeons | `Media/Tabs/char_dungeons.tga` |
| 4 | 1, 4 | char_gathering | `Media/Tabs/char_gathering.tga` |

## [Item travado](23-item-travado.png)

Cadeado no canto de um item travado nas bolsas (Alt+clique direito).

| Célula | Linha, coluna | Ícone | Arquivo do jogo |
|---|---|---|---|
| 1 | 1, 1 | lock | `Hub/Media/lock.tga` |
