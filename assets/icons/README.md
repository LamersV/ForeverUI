# Ícones do ForeverUI

Todos os ícones pintados que o addon usa, numa grade só: [icons.png](icons.png). O número de
cada célula (`#n`) é o da tabela abaixo. Este catálogo é só referência: o jogo não lê nada de
`assets/`.

- Os arquivos que o jogo carrega são os `.tga` (64 x 64, 32 bits) nos caminhos da tabela.
- Eles vêm de folhas PNG geradas por IA (em `temp/arte/`, fora do git), cortadas por
  `tools/import_icon_sheets.py`; os prompts ficam em `temp/prompts/icons/`.
- Para trocar um ícone: gere a folha de novo, salve em `temp/arte/` com o mesmo nome, rode
  `python -I tools/import_icon_sheets.py temp` e depois `python -I tools/make_catalog.py`
  para atualizar este catálogo.
- Arquivo novo de mídia pede reiniciar o jogo; arquivo trocado, só `/reload`.

Total: 243 ícones.

Versão limpa para outros apps (uma folha por escopo, 1024 x 1024, células de 128 px, sem
texto): [sheets/](sheets/README.md), gerada por `python -I tools/export_assets.py temp`.

## Rastreamento, minimapa e addons

Menu de rastreamento do minimapa, botões do minimapa, ícones dos addons e a seta do jogador. Prompt: `42-ui-icons`.

| # | Arquivo |
|---|---|
| 1 | `Map/Media/Tracking/auctioneer.tga` |
| 2 | `Map/Media/Tracking/banker.tga` |
| 3 | `Map/Media/Tracking/battlemaster.tga` |
| 4 | `Map/Media/Tracking/flightmaster.tga` |
| 5 | `Map/Media/Tracking/food.tga` |
| 6 | `Map/Media/Tracking/innkeeper.tga` |
| 7 | `Map/Media/Tracking/mailbox.tga` |
| 8 | `Map/Media/Tracking/classtrainer.tga` |
| 9 | `Map/Media/Tracking/professiontrainer.tga` |
| 10 | `Map/Media/Tracking/reagents.tga` |
| 11 | `Map/Media/Tracking/repair.tga` |
| 12 | `Map/Media/Tracking/stablemaster.tga` |
| 13 | `Map/Media/Tracking/transmog.tga` |
| 14 | `Map/Media/Tracking/poi.tga` |
| 15 | `Map/Media/Tracking/target.tga` |
| 16 | `Map/Media/Tracking/focus.tga` |
| 17 | `Map/Media/Tracking/questpoi.tga` |
| 18 | `Map/Media/Minimap/tracking.tga` |
| 19 | `Map/Media/Minimap/calendar.tga` |
| 20 | `Map/Media/Minimap/addons.tga` |
| 21 | `Hub/Media/icon.tga` |
| 22 | `Map/Media/icon.tga` |
| 23 | `Groups/Media/icon.tga` |
| 24 | `Hub/Media/bug.tga` |
| 25 | `Map/Media/Pins/player_arrow.tga` |

## Mapa 3D

Botão "Mapa 3D" na coluna de botões do mapa-múndi (as imagens do minimapa em qualquer zoom). Prompt: `66-map3d`.

| # | Arquivo |
|---|---|
| 26 | `Map/Media/map3d.tga` |

## Marcadores do mapa

Marcadores que o jogador põe no mapa (Markers.lua guarda pelo número: a ordem é fixa). Prompt: `42-ui-icons`.

| # | Arquivo |
|---|---|
| 27 | `Map/Media/Markers/star.tga` |
| 28 | `Map/Media/Markers/circle.tga` |
| 29 | `Map/Media/Markers/diamond.tga` |
| 30 | `Map/Media/Markers/triangle.tga` |
| 31 | `Map/Media/Markers/moon.tga` |
| 32 | `Map/Media/Markers/square.tga` |
| 33 | `Map/Media/Markers/cross.tga` |
| 34 | `Map/Media/Markers/skull.tga` |
| 35 | `Map/Media/Markers/chest.tga` |
| 36 | `Map/Media/Markers/herb.tga` |
| 37 | `Map/Media/Markers/ore.tga` |
| 38 | `Map/Media/Markers/fish.tga` |
| 39 | `Map/Media/Markers/map.tga` |
| 40 | `Map/Media/Markers/sword.tga` |
| 41 | `Map/Media/Markers/note.tga` |
| 42 | `Map/Media/Markers/question.tga` |

## Pinos do mapa

Pinos do mapa-múndi e do minimapa: voos, masmorras, transportes, raros, convergências. Prompt: `24-original-icons`.

| # | Arquivo |
|---|---|
| 43 | `Map/Media/Pins/quest_progress.tga` |
| 44 | `Map/Media/Pins/selection_ring.tga` |
| 45 | `Map/Media/Pins/capital.tga` |
| 46 | `Map/Media/Pins/flight_alliance.tga` |
| 47 | `Map/Media/Pins/flight_horde.tga` |
| 48 | `Map/Media/Pins/flight_neutral.tga` |
| 49 | `Map/Media/Pins/flight_unknown.tga` |
| 50 | `Map/Media/Pins/dungeon.tga` |
| 51 | `Map/Media/Pins/raid.tga` |
| 52 | `Map/Media/Pins/dungeon_raid.tga` |
| 53 | `Map/Media/Pins/dungeon_path.tga` |
| 54 | `Map/Media/Pins/boat.tga` |
| 55 | `Map/Media/Pins/zeppelin.tga` |
| 56 | `Map/Media/Pins/tram.tga` |
| 57 | `Map/Media/Pins/rare.tga` |
| 58 | `Map/Media/Pins/rare_elite.tga` |
| 59 | `Map/Media/Pins/rare_dead.tga` |
| 60 | `Map/Media/Pins/convergence_elemental.tga` |
| 61 | `Map/Media/Pins/convergence_leyline.tga` |

## Missões

Pinos de missão no mapa e no minimapa (disponível, entregar, diária, objetivos). Prompt: `53-quest-icons`.

| # | Arquivo |
|---|---|
| 62 | `Map/Media/Pins/quest_available.tga` |
| 63 | `Map/Media/Pins/quest_turnin.tga` |
| 64 | `Map/Media/Pins/quest_daily_available.tga` |
| 65 | `Map/Media/Pins/quest_daily_turnin.tga` |
| 66 | `Map/Media/Pins/quest_poi_complete.tga` |
| 67 | `Map/Media/Pins/quest_poi_complete_selected.tga` |
| 68 | `Map/Media/Pins/quest_poi_progress.tga` |
| 69 | `Map/Media/Pins/quest_poi_progress_selected.tga` |
| 70 | `Map/Media/Pins/quest_turnin_incomplete.tga` |
| 71 | `Map/Media/Tracking/lowquest.tga` |

## Morte

Cemitério (curandeiro espiritual) e lápide do corpo no mapa. Prompt: `51-death-pin-icons`.

| # | Arquivo |
|---|---|
| 72 | `Map/Media/Pins/graveyard.tga` |
| 73 | `Map/Media/Pins/corpse.tga` |

## HUD

Botões das bolsas e do banco (ordenar, comprar espaço, banco) e o de sair do voo. Prompt: `04-hud-icons`.

| # | Arquivo |
|---|---|
| 74 | `Hub/Media/sort.tga` |
| 75 | `Hub/Media/buyslot.tga` |
| 76 | `Hub/Media/bank.tga` |
| 77 | `Hub/Media/leave.tga` |

## Brilho de objetos

Categorias do Hub Glow (minério, erva, missão, baú, boia, saque, outro). Prompt: `43-glow-category-icons`.

| # | Arquivo |
|---|---|
| 78 | `Hub/Glow/Media/cat_ore.tga` |
| 79 | `Hub/Glow/Media/cat_herb.tga` |
| 80 | `Hub/Glow/Media/cat_quest.tga` |
| 81 | `Hub/Glow/Media/cat_chest.tga` |
| 82 | `Hub/Glow/Media/cat_bobber.tga` |
| 83 | `Hub/Glow/Media/cat_loot.tga` |
| 84 | `Hub/Glow/Media/cat_other.tga` |

## Janela do personagem

Sub-abas da janela do personagem. Prompt: `44-character-tab-icons`.

| # | Arquivo |
|---|---|
| 85 | `Media/Character/tab_stats.tga` |
| 86 | `Media/Character/tab_titles.tga` |
| 87 | `Media/Character/tab_equipment.tga` |

## Abas laterais das janelas

Abas do personagem, mapa, grupo, correio, legado, guilda, coleções e profissões. Prompt: `45-window-tab-icons`.

| # | Arquivo |
|---|---|
| 88 | `Media/Tabs/char_reputation.tga` |
| 89 | `Media/Tabs/char_skills.tga` |
| 90 | `Media/Tabs/char_pvp.tga` |
| 91 | `Media/Tabs/char_currency.tga` |
| 92 | `Media/Tabs/char_statistics.tga` |
| 93 | `Media/Tabs/map_quests.tga` |
| 94 | `Media/Tabs/map_events.tga` |
| 95 | `Media/Tabs/map_legend.tga` |
| 96 | `Media/Tabs/lfg_listing.tga` |
| 97 | `Media/Tabs/lfg_browse.tga` |
| 98 | `Media/Tabs/lfg_who.tga` |
| 99 | `Media/Tabs/lfg_groups.tga` |
| 100 | `Media/Tabs/mail_inbox.tga` |
| 101 | `Media/Tabs/mail_send.tga` |
| 102 | `Media/Tabs/legacy_track.tga` |
| 103 | `Media/Tabs/legacy_challenges.tga` |
| 104 | `Media/Tabs/legacy_tree.tga` |
| 105 | `Media/Tabs/guild_chat.tga` |
| 106 | `Media/Tabs/guild_roster.tga` |
| 107 | `Media/Tabs/guild_benefits.tga` |
| 108 | `Media/Tabs/guild_info.tga` |
| 109 | `Media/Tabs/guild_playstyle.tga` |
| 110 | `Media/Tabs/coll_mounts.tga` |
| 111 | `Media/Tabs/coll_pets.tga` |
| 112 | `Media/Tabs/coll_toys.tga` |
| 113 | `Media/Tabs/coll_heirlooms.tga` |
| 114 | `Media/Tabs/coll_appearances.tga` |
| 115 | `Media/Tabs/prof_overview.tga` |
| 116 | `Media/Tabs/prof_alchemy.tga` |
| 117 | `Media/Tabs/prof_blacksmithing.tga` |
| 118 | `Media/Tabs/prof_enchanting.tga` |
| 119 | `Media/Tabs/prof_engineering.tga` |
| 120 | `Media/Tabs/prof_herbalism.tga` |
| 121 | `Media/Tabs/prof_leatherworking.tga` |
| 122 | `Media/Tabs/prof_mining.tga` |
| 123 | `Media/Tabs/prof_skinning.tga` |
| 124 | `Media/Tabs/prof_tailoring.tga` |
| 125 | `Media/Tabs/prof_cooking.tga` |
| 126 | `Media/Tabs/prof_firstaid.tga` |
| 127 | `Media/Tabs/prof_fishing.tga` |

## Micromenu

Botões do micromenu. Prompt: `46-micro-menu-icons`.

| # | Arquivo |
|---|---|
| 128 | `Media/Micro/micro_professions.tga` |
| 129 | `Media/Micro/micro_spellbook.tga` |
| 130 | `Media/Micro/micro_talents.tga` |
| 131 | `Media/Micro/micro_achievements.tga` |
| 132 | `Media/Micro/micro_legacy.tga` |
| 133 | `Media/Micro/micro_questlog.tga` |
| 134 | `Media/Micro/micro_guild.tga` |
| 135 | `Media/Micro/micro_groupfinder.tga` |
| 136 | `Media/Micro/micro_collections.tga` |
| 137 | `Media/Micro/micro_journal.tga` |
| 138 | `Media/Micro/micro_help.tga` |
| 139 | `Media/Micro/micro_store.tga` |
| 140 | `Media/Micro/micro_menu.tga` |
| 141 | `Media/Micro/micro_housing.tga` |

## Feitiços de profissão

Feitiços secundários das profissões (desencantar, fundir, rastrear...). Prompt: `47-profession-spell-icons`.

| # | Arquivo |
|---|---|
| 142 | `Media/Tabs/sec_disenchant.tga` |
| 143 | `Media/Tabs/sec_smelting.tga` |
| 144 | `Media/Tabs/sec_findminerals.tga` |
| 145 | `Media/Tabs/sec_findherbs.tga` |
| 146 | `Media/Tabs/sec_tanning.tga` |
| 147 | `Media/Tabs/sec_baittackle.tga` |
| 148 | `Media/Tabs/sec_campfire.tga` |
| 149 | `Media/Tabs/sec_lockpicking.tga` |
| 150 | `Media/Tabs/sec_survey.tga` |
| 151 | `Media/Tabs/sec_other.tga` |

## Espaços de equipamento

Espaços vazios da janela do personagem. Prompt: `48 e 55-equipment-slot-icons`.

| # | Arquivo |
|---|---|
| 152 | `Media/Slots/slot_head.tga` |
| 153 | `Media/Slots/slot_shoulder.tga` |
| 154 | `Media/Slots/slot_back.tga` |
| 155 | `Media/Slots/slot_chest.tga` |
| 156 | `Media/Slots/slot_shirt.tga` |
| 157 | `Media/Slots/slot_tabard.tga` |
| 158 | `Media/Slots/slot_wrist.tga` |
| 159 | `Media/Slots/slot_hands.tga` |
| 160 | `Media/Slots/slot_waist.tga` |
| 161 | `Media/Slots/slot_legs.tga` |
| 162 | `Media/Slots/slot_feet.tga` |
| 163 | `Media/Slots/slot_mainhand.tga` |
| 164 | `Media/Slots/slot_offhand.tga` |
| 165 | `Media/Slots/slot_ranged.tga` |
| 166 | `Media/Slots/slot_neck.tga` |
| 167 | `Media/Slots/slot_finger.tga` |
| 168 | `Media/Slots/slot_trinket.tga` |
| 169 | `Media/Slots/slot_ammo.tga` |

## Classes e papéis

Ícones de classe e de papel (tanque, cura, dano) nas listas e quadros. Prompt: `49-class-icons`.

| # | Arquivo |
|---|---|
| 170 | `Media/Classes/class_warrior.tga` |
| 171 | `Media/Classes/class_paladin.tga` |
| 172 | `Media/Classes/class_hunter.tga` |
| 173 | `Media/Classes/class_rogue.tga` |
| 174 | `Media/Classes/class_priest.tga` |
| 175 | `Media/Classes/class_shaman.tga` |
| 176 | `Media/Classes/class_mage.tga` |
| 177 | `Media/Classes/class_warlock.tga` |
| 178 | `Media/Classes/class_druid.tga` |
| 179 | `Media/Classes/role_tank.tga` |
| 180 | `Media/Classes/role_healer.tga` |
| 181 | `Media/Classes/role_damage.tga` |

## Bolsas

Barra de bolsas: mochila, chaveiro, reagentes, banco. Prompt: `50-bag-bar-icons`.

| # | Arquivo |
|---|---|
| 182 | `Media/Bags/bag_backpack.tga` |
| 183 | `Media/Bags/bag_keyring.tga` |
| 184 | `Media/Bags/bag_reagent.tga` |
| 185 | `Media/Bags/bag_bank.tga` |

## Vendedor

Abas e botões da janela do vendedor. Prompt: `52-merchant-icons`.

| # | Arquivo |
|---|---|
| 186 | `Media/Tabs/merchant_buy.tga` |
| 187 | `Media/Tabs/merchant_buyback.tga` |
| 188 | `Media/Tabs/merchant_repair.tga` |
| 189 | `Media/Tabs/merchant_repair_one.tga` |
| 190 | `Media/Tabs/merchant_repair_guild.tga` |
| 191 | `Media/Tabs/merchant_junk.tga` |

## Casa de leilões

Abas da casa de leilões. Prompt: `54-auction-icons`.

| # | Arquivo |
|---|---|
| 192 | `Media/Tabs/auction_buy.tga` |
| 193 | `Media/Tabs/auction_sell.tga` |
| 194 | `Media/Tabs/auction_auctions.tga` |

## Treinamento

Aba "O que treinar" do grimório. Prompt: `56-training-icon`.

| # | Arquivo |
|---|---|
| 195 | `Media/Tabs/spell_training.tga` |

## Diálogo

Janela de diálogo: etiquetas de missão, conversa, livro, carta, placa. Prompt: `57-dialogue-icons`.

| # | Arquivo |
|---|---|
| 196 | `Media/Dialogue/tag_new.tga` |
| 197 | `Media/Dialogue/tag_elite.tga` |
| 198 | `Media/Dialogue/tag_group.tga` |
| 199 | `Media/Dialogue/tag_pvp.tga` |
| 200 | `Media/Dialogue/tag_daily.tga` |
| 201 | `Media/Dialogue/tag_weekly.tga` |
| 202 | `Media/Dialogue/tag_legendary.tga` |
| 203 | `Media/Dialogue/gossip_talk.tga` |
| 204 | `Media/Dialogue/gossip_tabard.tga` |
| 205 | `Media/Dialogue/book.tga` |
| 206 | `Media/Dialogue/letter.tga` |
| 207 | `Media/Dialogue/plaque.tga` |

## Procurando grupo

Papéis (tanque, cura, dano) e "aceita novatos" no topo do Procurando grupo. Prompt: `62-groupfinder-roles`.

| # | Arquivo |
|---|---|
| 208 | `Media/GroupFinder/role_tank.tga` |
| 209 | `Media/GroupFinder/role_healer.tga` |
| 210 | `Media/GroupFinder/role_dps.tga` |
| 211 | `Media/GroupFinder/new_players.tga` |

## Especializações

Cabeçalho de cada árvore na janela de talentos. Prompt: `59-spec-icons`.

| # | Arquivo |
|---|---|
| 212 | `Media/Specs/warrior_arms.tga` |
| 213 | `Media/Specs/warrior_fury.tga` |
| 214 | `Media/Specs/warrior_protection.tga` |
| 215 | `Media/Specs/paladin_holy.tga` |
| 216 | `Media/Specs/paladin_protection.tga` |
| 217 | `Media/Specs/paladin_retribution.tga` |
| 218 | `Media/Specs/hunter_beastmastery.tga` |
| 219 | `Media/Specs/hunter_marksmanship.tga` |
| 220 | `Media/Specs/hunter_survival.tga` |
| 221 | `Media/Specs/rogue_assassination.tga` |
| 222 | `Media/Specs/rogue_combat.tga` |
| 223 | `Media/Specs/rogue_subtlety.tga` |
| 224 | `Media/Specs/priest_discipline.tga` |
| 225 | `Media/Specs/priest_holy.tga` |
| 226 | `Media/Specs/priest_shadow.tga` |
| 227 | `Media/Specs/shaman_elemental.tga` |
| 228 | `Media/Specs/shaman_enhancement.tga` |
| 229 | `Media/Specs/shaman_restoration.tga` |
| 230 | `Media/Specs/mage_arcane.tga` |
| 231 | `Media/Specs/mage_fire.tga` |
| 232 | `Media/Specs/mage_frost.tga` |
| 233 | `Media/Specs/warlock_affliction.tga` |
| 234 | `Media/Specs/warlock_demonology.tga` |
| 235 | `Media/Specs/warlock_destruction.tga` |
| 236 | `Media/Specs/druid_balance.tga` |
| 237 | `Media/Specs/druid_feral.tga` |
| 238 | `Media/Specs/druid_restoration.tga` |

## Páginas da janela do personagem

Abas nossas abaixo das do jogo: livro-caixa, Personagens, Runs de masmorra e Coleta. Prompt: `69-ledger-tab e 72-character-pages`.

| # | Arquivo |
|---|---|
| 239 | `Media/Tabs/char_ledger.tga` |
| 240 | `Media/Tabs/char_alts.tga` |
| 241 | `Media/Tabs/char_dungeons.tga` |
| 242 | `Media/Tabs/char_gathering.tga` |

## Item travado

Cadeado no canto de um item travado nas bolsas (Alt+clique direito). Prompt: `71-lock`.

| # | Arquivo |
|---|---|
| 243 | `Hub/Media/lock.tga` |
