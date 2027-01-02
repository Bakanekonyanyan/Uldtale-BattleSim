# Kannagi: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Barrier Arts = Spirit Barrier, Ancestral Spirits = Ancestral Mending, Kotodama = Wrath of the Ancients. **Spirit Recall** stays a core Kannagi skill.

## Barrier Arts: "Seals and wards of the Ancient Ones."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Spirit Barrier** (skill) | — | Inscribe ancient symbols in the air: a barrier that hardens the body and turns blows back. (30 MP, cooldown 5) |  |
| 1 | Warding [kept] | 3 | +3 spell ward, +2 toughness; Talismans +5% stronger |  |
| 2 | **Sacred Seal** (skill) [kept] | 1 | Press an ofuda seal onto the foe, binding its spirit. (20 MP, cooldown 3) |  |
| 2 | Layered Wards [new] | 2 | Barriers you cast +5% stronger |  |
| 3 | Barrier Mastery [kept] | 3 | Spirit Barrier: +10 power |  |
| 3 | *fork* Binding Circle [kept] | 1 | Sacred Seal: hits every foe, 70% power |  |
| 3 | *fork* Ward Exchange [kept] | 1 | Sacred Seal: after use: self status REFLECT, after use: self turns 2 |  |
| 4 | **Shikigami Ward** (skill) [new] | 1 | A paper spirit guards an ally and fully stops the next blow at them. 20 MP, cooldown 3. | `fx:block_next` |
| 4 | *choice* Inner Shrine [kept] | 2 | −5% damage taken; Faltering talismans fire 5% higher |  |
| 4 | *choice* Spirit Ward [kept] | 2 | regen 1.5% HP/turn; Spite talismans blunt 5% more |  |
| 5 | *fork* Twin Shikigami [new] | 1 | Shikigami Ward stops two blows |  |
| 5 | *fork* Vengeful Shikigami [new] | 1 | The blocked attacker gets Spite | `mech` |
| 5 | Talisman Craft [new] | 2 | Struck talismans heal 8% more | `mech` |
| 6 | **Kekkai** (skill) [new] | 1 | A sacred circle: the party takes 15% less damage and resists statuses for 2 turns. 35 MP, cooldown 4. | `fx:shelter`, `fx:status_resist` |
| 6 | Sacred Ground [new] | 3 | Allies with a barrier regenerate 1% HP a turn | `fx:barrier_cond` |
| 7 | *capstone* Unbreakable Seal [new] | 2 | The first barrier to break on each ally per battle reforms at 50% | `fx:barrier_reform` |
| 7 | *capstone* Seal of Silence [new] | 2 | Whoever breaks a barrier you cast is Sealed for 1 turn | `fx:thorns_status` |
| 7 | *fork* (start) Great Barrier [new] | 1 | Spirit Barrier covers every ally at 50% |  |
| 7 | *fork* (start) Purifying Barrier [new] | 1 | Spirit Barrier also cleanses one status |  |
| 8 | **Torii of the Ancients** (ultimate) [kept] | 1 | Raise a gate of the Ancient Ones over an ally: warded, healing, reflecting. (45 MP, cooldown 8) |  |
| 8 | *fork* Thousand Torii [kept] | 1 | Torii of the Ancients: reaches every ally, 60% power |  |
| 8 | *fork* Eternal Gate [kept] | 1 | Torii of the Ancients: +2 duration |  |

## Ancestral Spirits: "Healing, mana and stamina."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Ancestral Mending** (skill) | — | Call on the Ancient Ones to close wounds and leave a lingering warmth that keeps healing. (25 MP, cooldown 3) |  |
| 1 | Spirit Well [kept] | 3 | regen 3% MP, 2% SP/turn |  |
| 2 | **Stamina Conversion** (skill) [kept] | 1 | Draw stamina from your foe and convert it to magical energy. (15 SP, cooldown 4) |  |
| 2 | Spirit Tide [new] | 2 | +2% MP a turn while one of your talismans is out | `mech` |
| 3 | Ancestral Blessing [kept] | 3 | +6% healing |  |
| 3 | *fork* Spirit Siphon [kept] | 1 | Stamina Conversion: 140% power |  |
| 3 | *fork* Shared Breath [kept] | 1 | Stamina Conversion: after use: heal pct 0.1 |  |
| 4 | **Shared Burden** (skill) [new] | 1 | The ancestors even out the party's wounds: every ally moves to the party's average HP%. 30 MP, cooldown 5. | `fx:hp_balance` |
| 4 | *choice* Mending Mastery [kept] | 2 | Ancestral Mending: +10 power |  |
| 4 | *choice* Ancestors' Watch [kept] | 2 | +7% healing |  |
| 5 | *fork* Unequal Burden [new] | 1 | You end Shared Burden 15% higher than the rest |  |
| 5 | *fork* Kind Burden [new] | 1 | Shared Burden also heals everyone 10% |  |
| 5 | Ancestral Memory [new] | 2 | Spirit Recall +10 power |  |
| 6 | **Offering** (skill) [new] | 1 | Give 15% of your HP: the party restores 20% MP and SP. Cooldown 5. |  |
| 6 | Kinship of Souls [new] | 3 | Healing an ally restores 1% of your MP | `fx:on_heal` |
| 7 | *capstone* Ancestors Answer [new] | 2 | Once per battle, an ally who would fall is left at 20% HP | `fx:save` |
| 7 | *capstone* Spirit Bond [new] | 2 | An ally you heal deals +5% damage for 2 turns | `fx:on_heal` |
| 7 | *fork* (start) Mending Chorus [new] | 1 | Ancestral Mending heals every ally at 50% |  |
| 7 | *fork* (start) Deep Mending [new] | 1 | Ancestral Mending's lingering heal lasts 2 turns longer |  |
| 8 | **Communion** (ultimate) [kept] | 1 | Commune with the Ancient Ones; their power floods an ally with life. (50 MP, cooldown 8) |  |
| 8 | *fork* Great Communion [kept] | 1 | Communion: reaches every ally, 60% power |  |
| 8 | *fork* Ancestral Shelter [kept] | 1 | Communion: adds Reflect |  |

## Kotodama: "Words of power older than the gods."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Wrath of the Ancients** (skill) | — | Speak a word of the primal power that predates the gods; it lands at the start of your next turn, stronger for the wait. It answers to no element. (20 MP / 5 SP, cooldown 2) |  |
| 1 | Primal Voice [kept] | 3 | +2 arcane; +3% damage (magical attacks) |  |
| 2 | **Spirit Lance** (skill) [kept] | 1 | A spear of pure spirit, unbound by element. A word of power: it lands at the start of your next turn. (20 MP, cooldown 2) |  |
| 2 | Resonant Voice [new] | 2 | Words of power +4% for each one spoken this battle (3 max) | `mech` |
| 3 | Exorcist [kept] | 3 | Exorcism combo +0.1× |  |
| 3 | *fork* Spirit Volley [kept] | 1 | Spirit Lance: hits every foe, 60% power |  |
| 3 | *fork* Binding Word [kept] | 1 | Spirit Lance: adds Sealed; Spirit Lance: +3 duration |  |
| 4 | **Word of Binding** (skill) [new] | 1 | Speak a foe's true name: it is Sealed and slowed for 2 turns (a word of power: it lands at the start of your next turn). 25 MP, cooldown 4. | `mech` |
| 4 | *choice* Wrath Mastery [kept] | 2 | Wrath of the Ancients: +10 power |  |
| 4 | *choice* Word of Power [kept] | 2 | +6% damage (magical attacks); Words of power land 10% harder |  |
| 5 | *fork* Word of Silence [new] | 1 | Word of Binding reaches every foe |  |
| 5 | *fork* Word of Pain [new] | 1 | Word of Binding also deals spirit damage |  |
| 5 | Spite Mastery [new] | 2 | Spite burns 15% harder | `mech` |
| 6 | **Echo of Creation** (skill) [new] | 1 | Speak again the last word of power you spoke, at 70%. 30 MP, cooldown 3. | `fx:echo` |
| 6 | Ancient Tongue [new] | 3 | +3% critical chance with magic |  |
| 7 | *capstone* Unwritten Word [new] | 2 | At 2 ranks, your words of power land at once instead of next turn | `mech` |
| 7 | *capstone* Spite Harvest [new] | 2 | Killing a foe that carries Spite restores 8% MP | `fx:on_kill` |
| 7 | *fork* (start) Whispered Wrath [new] | 1 | Wrath of the Ancients hits one foe at 1.7× |  |
| 7 | *fork* (start) Wrath of Ages [new] | 1 | Wrath of the Ancients leaves Spite on every foe it hits | `mech` |
| 8 | **Voice of Nyxara** (ultimate) [kept] | 1 | Speak a word from before creation; every foe reels. A word of power: it lands at the start of your next turn. (50 MP, cooldown 8) |  |
| 8 | *fork* Unspoken Word [kept] | 1 | Voice of Nyxara: knocks back +1 |  |
| 8 | *fork* Name of Nyxara [kept] | 1 | Voice of Nyxara: one foe, 170% power |  |

