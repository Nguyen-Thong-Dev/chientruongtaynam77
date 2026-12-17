# Audio License & Real-World Recording Provenance Ledger (v3.10.0)

All 109 Base IPA WAV assets (`assets/audio/*.wav`) and all `pack_audio_hq` `v2.0.0`
assets (`assets/packs/pack_audio_hq/`) are mastered exclusively from verified
**CC0 1.0 Universal (Public Domain Dedication)** or **Public Domain** real-world
recordings. Zero synthetic toy weapons and zero robotic TTS voiceovers are shipped.

## Mastering Pipeline
- Acquisition & License Gate: `tools/audio/fetch_real_cc0_audio.py` (hard-rejects any Freesound page missing `creativecommons.org/publicdomain/zero/1.0`).
- Studio Mastering & Slicing: `tools/audio/master_aaa_audio.py` (causal RBJ biquad EQ, anti-aliased resampling, onset slicing, equal-power stereo loop crossfading, true-peak ceiling `<= -0.8 dBFS`).

## Verified CC0 / Public Domain Source Registry

| Source Key | Platform | Source ID | Author | License | Mapped Game Audio Keys | Source URL |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `fs_ak47_far_block` | Freesound | `201669` | Franki-01234 | CC0 1.0 Universal | sfx_akm_shot_far | https://freesound.org/people/Franki-01234/sounds/201669/ |
| `fs_ak47_firing` | Freesound | `395572` | dwightsabeast | CC0 1.0 Universal | sfx_akm_shot | https://freesound.org/people/dwightsabeast/sounds/395572/ |
| `fs_ak47_indoor_range` | Freesound | `402791` | acidsnowflake | CC0 1.0 Universal | sfx_tail_rifle_indoor | https://freesound.org/people/acidsnowflake/sounds/402791/ |
| `fs_ak47_metallic` | Freesound | `855841` | serøutōnin--deprivəd | CC0 1.0 Universal | sfx_akm_shot | https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/855841/ |
| `fs_ak47_punchy_tail` | Freesound | `855843` | serøutōnin--deprivəd | CC0 1.0 Universal | sfx_akm_shot | https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/855843/ |
| `fs_ak47_range_close` | Freesound | `136399` | felix.blume | CC0 1.0 Universal | sfx_akm_shot | https://freesound.org/people/felix.blume/sounds/136399/ |
| `fs_artillery_k55` | Freesound | `184365` | qubodup | CC0 1.0 Universal | sfx_dshk_shot | https://freesound.org/people/qubodup/sounds/184365/ |
| `fs_bamboo_creak` | Freesound | `667575` | Yoyodaman234 | CC0 1.0 Universal | sfx_bamboo_creak | https://freesound.org/people/Yoyodaman234/sounds/667575/ |
| `fs_bandage_rip` | Freesound | `800275` | SecureSubset | CC0 1.0 Universal | sfx_bandage | https://freesound.org/people/SecureSubset/sounds/800275/ |
| `fs_battlefield_1` | Freesound | `125931` | alienistcog | CC0 1.0 Universal | amb_distant_war | https://freesound.org/people/alienistcog/sounds/125931/ |
| `fs_battlefield_2` | Freesound | `125933` | alienistcog | CC0 1.0 Universal | sfx_distant_rifle_skirmish | https://freesound.org/people/alienistcog/sounds/125933/ |
| `fs_bolt_mosin_cycle` | Freesound | `370345` | Zott820 | CC0 1.0 Universal | sfx_akm_mech | https://freesound.org/people/Zott820/sounds/370345/ |
| `fs_bolt_mosin_fast` | Freesound | `267895` | rammbostein | CC0 1.0 Universal | sfx_akm_mech | https://freesound.org/people/rammbostein/sounds/267895/ |
| `fs_bolt_rifle_reload` | Freesound | `508747` | AugustSandberg | CC0 1.0 Universal | sfx_reload | https://freesound.org/people/AugustSandberg/sounds/508747/ |
| `fs_boots_gravel` | Freesound | `556002` | Nox_Sound | CC0 1.0 Universal | sfx_footstep_stone | https://freesound.org/people/Nox_Sound/sounds/556002/ |
| `fs_boots_mud` | Freesound | `548384` | Nox_Sound | CC0 1.0 Universal | sfx_footstep | https://freesound.org/people/Nox_Sound/sounds/548384/ |
| `fs_breath_exhale` | Freesound | `569568` | ValentinPetiteau | CC0 1.0 Universal | sfx_breath_exhale | https://freesound.org/people/ValentinPetiteau/sounds/569568/ |
| `fs_breath_heavy_1` | Freesound | `386573` | ShaneF91 | CC0 1.0 Universal | sfx_breath_heavy | https://freesound.org/people/ShaneF91/sounds/386573/ |
| `fs_bullet_flyby` | Freesound | `855248` | qubodup | CC0 1.0 Universal | sfx_bullet_whiz | https://freesound.org/people/qubodup/sounds/855248/ |
| `fs_bullet_flyby_rico` | Freesound | `886465` | harrisonlace | CC0 1.0 Universal | sfx_bullet_whiz_crack | https://freesound.org/people/harrisonlace/sounds/886465/ |
| `fs_cannon_exp_4` | Freesound | `621003` | SamsterBirdies | CC0 1.0 Universal | sfx_tank_cannon | https://freesound.org/people/SamsterBirdies/sounds/621003/ |
| `fs_cannon_fire` | Freesound | `553240` | t-man95 | CC0 1.0 Universal | sfx_tank_cannon | https://freesound.org/people/t-man95/sounds/553240/ |
| `fs_chime_notify` | Freesound | `879787` | Qvantor | CC0 1.0 Universal | sfx_revive_done | https://freesound.org/people/Qvantor/sounds/879787/ |
| `fs_cicadas_1` | Freesound | `320113` | laughatlantic | CC0 1.0 Universal | amb_jungle_insects | https://freesound.org/people/laughatlantic/sounds/320113/ |
| `fs_cloth_1` | Freesound | `435293` | zazz.sound.design | CC0 1.0 Universal | sfx_gear_rattle_step | https://freesound.org/people/zazz.sound.design/sounds/435293/ |
| `fs_cloth_2` | Freesound | `435289` | zazz.sound.design | CC0 1.0 Universal | sfx_gear_rattle_sprint | https://freesound.org/people/zazz.sound.design/sounds/435289/ |
| `fs_cloth_3` | Freesound | `435296` | zazz.sound.design | CC0 1.0 Universal | sfx_gear_stance_change | https://freesound.org/people/zazz.sound.design/sounds/435296/ |
| `fs_cloth_4` | Freesound | `435290` | zazz.sound.design | CC0 1.0 Universal | sfx_gear_vault | https://freesound.org/people/zazz.sound.design/sounds/435290/ |
| `fs_cloth_rip` | Freesound | `591195` | Rudmer_Rotteveel | CC0 1.0 Universal | sfx_bandage | https://freesound.org/people/Rudmer_Rotteveel/sounds/591195/ |
| `fs_debris_stones` | Freesound | `550342` | Nox_Sound | CC0 1.0 Universal | sfx_debris_fall_dirt | https://freesound.org/people/Nox_Sound/sounds/550342/ |
| `fs_distant_exp_1` | Freesound | `320788` | Kostrava | CC0 1.0 Universal | sfx_tail_heavy_valley | https://freesound.org/people/Kostrava/sounds/320788/ |
| `fs_distant_exp_2` | Freesound | `879283` | Qvantor | CC0 1.0 Universal | sfx_tail_heavy_valley | https://freesound.org/people/Qvantor/sounds/879283/ |
| `fs_distant_gunshot_1` | Freesound | `384714` | morganpurkis | CC0 1.0 Universal | sfx_akm_shot_far | https://freesound.org/people/morganpurkis/sounds/384714/ |
| `fs_distant_gunshot_2` | Freesound | `384715` | morganpurkis | CC0 1.0 Universal | sfx_rpd_shot_far | https://freesound.org/people/morganpurkis/sounds/384715/ |
| `fs_distant_gunshot_3` | Freesound | `384716` | morganpurkis | CC0 1.0 Universal | sfx_k54_shot_far | https://freesound.org/people/morganpurkis/sounds/384716/ |
| `fs_distant_gunshot_4` | Freesound | `384717` | morganpurkis | CC0 1.0 Universal | sfx_dshk_shot_far | https://freesound.org/people/morganpurkis/sounds/384717/ |
| `fs_explosion_medium` | Freesound | `516914` | Kinoton | CC0 1.0 Universal | sfx_explosion_frag | https://freesound.org/people/Kinoton/sounds/516914/ |
| `fs_explosion_wav` | Freesound | `232398` | cejordi84 | CC0 1.0 Universal | sfx_explosion_frag | https://freesound.org/people/cejordi84/sounds/232398/ |
| `fs_explosive_dod` | Freesound | `182431` | qubodup | CC0 1.0 Universal | sfx_explosion_heavy | https://freesound.org/people/qubodup/sounds/182431/ |
| `fs_gear_metal` | Freesound | `617023` | dynamique | CC0 1.0 Universal | sfx_gear_rattle_step | https://freesound.org/people/dynamique/sounds/617023/ |
| `fs_grenade_fire_exp` | Freesound | `520053` | xFromarge1 | CC0 1.0 Universal | sfx_m79_shot | https://freesound.org/people/xFromarge1/sounds/520053/ |
| `fs_grenade_launcher` | Freesound | `163458` | LeMudCrab | CC0 1.0 Universal | sfx_m79_shot | https://freesound.org/people/LeMudCrab/sounds/163458/ |
| `fs_grenade_pin` | Freesound | `876008` | loganzsound | CC0 1.0 Universal | sfx_grenade_pin | https://freesound.org/people/loganzsound/sounds/876008/ |
| `fs_gunshot_indoor_stairs` | Freesound | `767904` | mahecic | CC0 1.0 Universal | sfx_tail_rifle_indoor | https://freesound.org/people/mahecic/sounds/767904/ |
| `fs_heartbeat_1` | Freesound | `332819` | loudernoises | CC0 1.0 Universal | amb_heartbeat_loop | https://freesound.org/people/loudernoises/sounds/332819/ |
| `fs_heavy_mg` | Freesound | `165394` | ShawnyBoy | CC0 1.0 Universal | sfx_rpd_shot | https://freesound.org/people/ShawnyBoy/sounds/165394/ |
| `fs_impact_dirt_1` | Freesound | `319229` | worthahep88 | CC0 1.0 Universal | sfx_impact_dirt, sfx_shell_casing_dirt | https://freesound.org/people/worthahep88/sounds/319229/ |
| `fs_impact_dirt_2` | Freesound | `319222` | worthahep88 | CC0 1.0 Universal | sfx_impact_dirt, sfx_impact_sandbag | https://freesound.org/people/worthahep88/sounds/319222/ |
| `fs_impact_flesh_1` | Freesound | `144015` | satanicupsman | CC0 1.0 Universal | sfx_impact_flesh | https://freesound.org/people/satanicupsman/sounds/144015/ |
| `fs_impact_flesh_2` | Freesound | `241950` | DSPena | CC0 1.0 Universal | sfx_impact_flesh | https://freesound.org/people/DSPena/sounds/241950/ |
| `fs_impact_foliage_1` | Freesound | `475425` | o_ciz | CC0 1.0 Universal | sfx_impact_foliage | https://freesound.org/people/o_ciz/sounds/475425/ |
| `fs_impact_foliage_2` | Freesound | `538152` | Fupicat | CC0 1.0 Universal | sfx_foliage_rustle, sfx_impact_foliage | https://freesound.org/people/Fupicat/sounds/538152/ |
| `fs_impact_ground` | Freesound | `789388` | modusmogulus | CC0 1.0 Universal | sfx_impact_dirt | https://freesound.org/people/modusmogulus/sounds/789388/ |
| `fs_impact_metal_1` | Freesound | `406562` | Anthousai | CC0 1.0 Universal | sfx_hitmarker_armor, sfx_impact_metal | https://freesound.org/people/Anthousai/sounds/406562/ |
| `fs_impact_metal_2` | Freesound | `585258` | lesaucisson | CC0 1.0 Universal | sfx_impact_metal | https://freesound.org/people/lesaucisson/sounds/585258/ |
| `fs_impact_sandbag` | Freesound | `392008` | burbujafilms | CC0 1.0 Universal | sfx_impact_sandbag | https://freesound.org/people/burbujafilms/sounds/392008/ |
| `fs_impact_stone_brick` | Freesound | `858891` | xtra1 | CC0 1.0 Universal | sfx_impact_brick, sfx_impact_rock | https://freesound.org/people/xtra1/sounds/858891/ |
| `fs_impact_water_1` | Freesound | `50623` | vibe_crc | CC0 1.0 Universal | sfx_impact_water, sfx_shell_casing_water | https://freesound.org/people/vibe_crc/sounds/50623/ |
| `fs_impact_water_2` | Freesound | `867458` | qubodup | CC0 1.0 Universal | sfx_impact_water | https://freesound.org/people/qubodup/sounds/867458/ |
| `fs_impact_wood_1` | Freesound | `319213` | worthahep88 | CC0 1.0 Universal | sfx_impact_wood | https://freesound.org/people/worthahep88/sounds/319213/ |
| `fs_impact_wood_2` | Freesound | `654177` | CorneRoose | CC0 1.0 Universal | sfx_impact_wood | https://freesound.org/people/CorneRoose/sounds/654177/ |
| `fs_jungle_amazon_night` | Freesound | `450536` | kyles | CC0 1.0 Universal | sfx_bird_call_02 | https://freesound.org/people/kyles/sounds/450536/ |
| `fs_jungle_birds` | Freesound | `135930` | mlsprovideos | CC0 1.0 Universal | sfx_bird_call_01 | https://freesound.org/people/mlsprovideos/sounds/135930/ |
| `fs_jungle_borneo` | Freesound | `333225` | gladkiy | CC0 1.0 Universal | amb_jungle_border | https://freesound.org/people/gladkiy/sounds/333225/ |
| `fs_jungle_thailand_night` | Freesound | `177684` | kyles | CC0 1.0 Universal | amb_jungle_insects | https://freesound.org/people/kyles/sounds/177684/ |
| `fs_karabiner_click` | Freesound | `457461` | Rudmer_Rotteveel | CC0 1.0 Universal | sfx_akm_mech | https://freesound.org/people/Rudmer_Rotteveel/sounds/457461/ |
| `fs_lmg_1` | Freesound | `417688` | SuperPhat | CC0 1.0 Universal | sfx_rpd_shot | https://freesound.org/people/SuperPhat/sounds/417688/ |
| `fs_metal_flick_reload` | Freesound | `323373` | WasabiWielder | CC0 1.0 Universal | sfx_akm_mech | https://freesound.org/people/WasabiWielder/sounds/323373/ |
| `fs_mg_001` | Freesound | `212602` | pgi | CC0 1.0 Universal | sfx_rpd_shot | https://freesound.org/people/pgi/sounds/212602/ |
| `fs_mg_002` | Freesound | `212608` | pgi | CC0 1.0 Universal | sfx_rpd_shot | https://freesound.org/people/pgi/sounds/212608/ |
| `fs_mg_reload` | Freesound | `386777` | ken788 | CC0 1.0 Universal | sfx_rpd_mech | https://freesound.org/people/ken788/sounds/386777/ |
| `fs_mortar_in_1` | Freesound | `241840` | Zagge28 | CC0 1.0 Universal | sfx_mortar_whistle | https://freesound.org/people/Zagge28/sounds/241840/ |
| `fs_mortar_in_2` | Freesound | `241839` | Zagge28 | CC0 1.0 Universal | sfx_mortar_whistle | https://freesound.org/people/Zagge28/sounds/241839/ |
| `fs_mortar_in_3` | Freesound | `241838` | Zagge28 | CC0 1.0 Universal | sfx_mortar_whistle | https://freesound.org/people/Zagge28/sounds/241838/ |
| `fs_music_action_drone` | Freesound | `155139` | burning-mir | CC0 1.0 Universal | mus_combat_loop | https://freesound.org/people/burning-mir/sounds/155139/ |
| `fs_music_dark_ambient` | Freesound | `371277` | goulven | CC0 1.0 Universal | mus_stealth_loop | https://freesound.org/people/goulven/sounds/371277/ |
| `fs_music_war_drums` | Freesound | `632099` | nicovize | CC0 1.0 Universal | mus_combat_loop | https://freesound.org/people/nicovize/sounds/632099/ |
| `fs_pain_grunt_1` | Freesound | `547209` | MrFossy | CC0 1.0 Universal | sfx_player_hurt_light | https://freesound.org/people/MrFossy/sounds/547209/ |
| `fs_pain_grunt_2` | Freesound | `464486` | elynch0901 | CC0 1.0 Universal | sfx_player_hurt_heavy | https://freesound.org/people/elynch0901/sounds/464486/ |
| `fs_pistol_9mm` | Freesound | `427592` | michorvath | CC0 1.0 Universal | sfx_k54_shot | https://freesound.org/people/michorvath/sounds/427592/ |
| `fs_pistol_night` | Freesound | `703342` | AnthonyChan0 | CC0 1.0 Universal | sfx_k54_shot | https://freesound.org/people/AnthonyChan0/sounds/703342/ |
| `fs_radio_end_tx` | Freesound | `760245` | LukaCafuka | CC0 1.0 Universal | sfx_radio_open | https://freesound.org/people/LukaCafuka/sounds/760245/ |
| `fs_radio_roger` | Freesound | `321906` | bruce965 | CC0 1.0 Universal | sfx_radio_beep | https://freesound.org/people/bruce965/sounds/321906/ |
| `fs_radio_signoff` | Freesound | `524205` | JovianSounds | CC0 1.0 Universal | sfx_radio_close | https://freesound.org/people/JovianSounds/sounds/524205/ |
| `fs_radio_static` | Freesound | `154654` | crcavol | CC0 1.0 Universal | sfx_radio_static | https://freesound.org/people/crcavol/sounds/154654/ |
| `fs_rain_thunder_long` | Freesound | `376810` | Alex_hears_things | CC0 1.0 Universal | amb_weather_rain_heavy, amb_weather_rain_light | https://freesound.org/people/Alex_hears_things/sounds/376810/ |
| `fs_ricochet_1` | Freesound | `478345` | Joao_Janz | CC0 1.0 Universal | sfx_bullet_whiz, sfx_impact_metal, sfx_impact_rock | https://freesound.org/people/Joao_Janz/sounds/478345/ |
| `fs_ricochet_2` | Freesound | `30932` | aust_paul | CC0 1.0 Universal | sfx_bullet_whiz_crack, sfx_impact_rock | https://freesound.org/people/aust_paul/sounds/30932/ |
| `fs_rifle_dry_fire` | Freesound | `725402` | serøutōnin--deprivəd | CC0 1.0 Universal | sfx_weapon_dry_fire | https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/725402/ |
| `fs_rocket_launch_1` | Freesound | `857959` | gracenew | CC0 1.0 Universal | sfx_b41_launch | https://freesound.org/people/gracenew/sounds/857959/ |
| `fs_rocket_launch_2` | Freesound | `521377` | Jarusca | CC0 1.0 Universal | sfx_b41_launch | https://freesound.org/people/Jarusca/sounds/521377/ |
| `fs_rpg7_insert` | Freesound | `725401` | serøutōnin--deprivəd | CC0 1.0 Universal | sfx_b41_mech | https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/725401/ |
| `fs_shell_ak47_tiles` | Freesound | `507048` | kaniaplania | CC0 1.0 Universal | sfx_shell_casing | https://freesound.org/people/kaniaplania/sounds/507048/ |
| `fs_shell_bouncing` | Freesound | `318964` | GryffDavid | CC0 1.0 Universal | sfx_shell_casing | https://freesound.org/people/GryffDavid/sounds/318964/ |
| `fs_shell_brass_concrete` | Freesound | `210102` | GrayJoy | CC0 1.0 Universal | sfx_shell_casing | https://freesound.org/people/GrayJoy/sounds/210102/ |
| `fs_shell_casing_7` | Freesound | `347603` | NicJonesAudio | CC0 1.0 Universal | sfx_shell_casing | https://freesound.org/people/NicJonesAudio/sounds/347603/ |
| `fs_steps_metal_1` | Freesound | `463811` | nate_asdfg | CC0 1.0 Universal | sfx_footstep_metal | https://freesound.org/people/nate_asdfg/sounds/463811/ |
| `fs_steps_metal_2` | Freesound | `50723` | RutgerMuller | CC0 1.0 Universal | sfx_footstep_metal | https://freesound.org/people/RutgerMuller/sounds/50723/ |
| `fs_steps_water_1` | Freesound | `611278` | xkeril | CC0 1.0 Universal | sfx_footstep_water | https://freesound.org/people/xkeril/sounds/611278/ |
| `fs_steps_water_2` | Freesound | `563549` | ValentinPetiteau | CC0 1.0 Universal | sfx_footstep_water | https://freesound.org/people/ValentinPetiteau/sounds/563549/ |
| `fs_steps_wood_1` | Freesound | `421153` | GiocoSound | CC0 1.0 Universal | sfx_footstep_wood | https://freesound.org/people/GiocoSound/sounds/421153/ |
| `fs_steps_wood_2` | Freesound | `340983` | SoundsAreGr8 | CC0 1.0 Universal | sfx_footstep_wood | https://freesound.org/people/SoundsAreGr8/sounds/340983/ |
| `fs_throw_whip` | Freesound | `346373` | denao270 | CC0 1.0 Universal | sfx_grenade_throw | https://freesound.org/people/denao270/sounds/346373/ |
| `fs_thunderbolts_10` | Freesound | `593714` | freezound5 | CC0 1.0 Universal | sfx_thunder_close | https://freesound.org/people/freezound5/sounds/593714/ |
| `fs_trigger_click` | Freesound | `589848` | NoonerBear | CC0 1.0 Universal | sfx_k54_mech | https://freesound.org/people/NoonerBear/sounds/589848/ |
| `fs_ui_click_warm` | Freesound | `883407` | SignatureSoundsOrg | CC0 1.0 Universal | sfx_ui_click | https://freesound.org/people/SignatureSoundsOrg/sounds/883407/ |
| `fs_visceral_impacts` | Freesound | `423301` | u1769092 | CC0 1.0 Universal | sfx_hitmarker_kill, sfx_impact_brick, sfx_impact_flesh, sfx_impact_wood | https://freesound.org/people/u1769092/sounds/423301/ |
| `oga_ak47` | OpenGameArt | `oga_ak47` | OpenGameArt CC0 contributor | CC0 1.0 Universal | sfx_akm_shot | https://opengameart.org/content/ak47-sound-effect |
| `oga_espionage` | OpenGameArt | `oga_espionage` | OpenGameArt CC0 contributor | CC0 1.0 Universal | mus_stealth_loop | https://opengameart.org/content/espionage |
| `oga_handgun_reload` | OpenGameArt | `oga_handgun_reload` | OpenGameArt CC0 contributor | CC0 1.0 Universal | sfx_reload_k54 | https://opengameart.org/content/handgun-reload-sound-effect |
| `oga_steps_zip` | OpenGameArt | `oga_steps_zip` | kdd (OpenGameArt) | CC0 1.0 Universal | sfx_footstep, sfx_footstep_foliage, sfx_footstep_stone, sfx_footstep_wood | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud |
| `wiki_radio_static` | Wikimedia Commons | `wiki_radio_static` | Wikimedia Commons Public Domain | Public Domain / CC0 | sfx_radio_static | https://commons.wikimedia.org/wiki/File:Radiostatictstorm.wav |

Total verified CC0/PD source recordings referenced: **112**.
