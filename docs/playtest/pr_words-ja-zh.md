Requested by Lucas

NOT READY YET: job C4, the Japanese texts, read from beginning to end two times by its author and once more by a second helper. The work is finished. The tests on the last state have not run yet.

Reviewed by a second helper: every changed line and every active text of the file was read. That changed 91 more lines, see "What the review changed".

No native speaker has read these texts, neither before nor now. Both readers were AI helpers.

**What was wrong**

- WREN said ぼく in ten lines, which is the word Juno and Lumi use. She now says わたし everywhere.
- One thing had two or more names: crew (作業班, クルー), base (拠点, 基地), marker (目印, マーカー), slag, dredger, scrap beetle, counting robot, visions.
- The game changed between plain and polite speech while playing. Now play and panels are plain. Settings, save questions, photo notices and letters from people stay polite.
- Goal titles in one list had two forms (〜する and 〜しよう). Now all are 〜する.
- Some lines had lost a part of their meaning, or could be read in a wrong way.
- Half-width brackets and colons, and spaces after ！ and ？, stood between full-width text.

**What changed**

Only `locale/ja.po`: 367 lines. Only translated lines, never their order. The branch name still says zh, but no Chinese line is changed here. Chinese is on its own branch.

**What the review changed**

| What | Before | After |
|---|---|---|
| Continue, on the button and in the text that names it | つづきから, 続ける | つづける |
| Play, Build, Launch on buttons | あそぶ, 建造, 発射 | プレイ, 作る, 発進 |
| yard (was still a garden, a square or a workshop in 13 lines) | 庭, 広場, 作業場 | ヤード |
| Tidewell's ferry (Rime's small lake ferry stays 渡し船) | 渡し船 | フェリー |
| the keeper of the glasshouse, and the diary | 栽培係, 栽培日記 | 温室番, 温室番の日記 |
| the potters of Anvil | 焼き物屋 | 陶工 |
| robots in descriptions | …ロボ | …ロボット |
| Old Barrel (it is an oil drum) | 古いたる | 古いドラム缶 |
| %d:%02d h (play time) | %d:%02d時間 | %d時間%02d分 |
| Launch home (the Japanese word was the one for firing a rocket or a gun) | ふるさとへ発射 | 故郷へ飛び立つ |
| Any order will do. (sounded like "who cares") | 順番はどうでもいいよ。 | どの順番でもいいよ。 |

**The 20 worst lines**

| English | Before | After |
|---|---|---|
| Clean hexes with your crew to find rocket parts. (could be read as "clean the crew and the hexes") | クルーとヘックスをきれいにして、ロケットの部品を探そう。 | クルーといっしょにヘックスをきれいにして、ロケットの部品を探そう。 |
| … They sent it up as men aboard. I think they were joking. Half. (the joke was missing) | …「人が乗る」の合図で上げたんだね。 | …「人が乗る」の合図で上げたんだね。冗談だったんだと思う。半分はね。 |
| Then and now, side by side. I like now. (WREN) | 昔と今が並んでいる。ぼくは今が好きだな。 | 昔と今が並んでいる。わたしは今が好きだな。 |
| You turn it, Lumi. I will listen. (WREN) | きみが回して、Lumi。僕は耳をすませる。 | きみが回して、Lumi。わたしは耳をすませる。 |
| The harbour knows we're here. (WREN) | 港は、ぼくたちがここにいると知っている。 | 港は、わたしたちがここにいると知っている。 |
| Watch a vision (幻 is an illusion) | 幻を見る | 映像を見る |
| Skim (a robot's job) | すくう | 水面掃除 |
| %d ark waves (the Seed Ark, not the Cradle) | 箱舟の波 %d | シードアークの波 %d |
| Bales sell for +%d%% (売値 read like a price) | ベールの売値 +%d%% | ベールの価値 +%d%% |
| Press {cube} on the check. A Perfect adds %d after %d burned. | チェックで{cube}。パーフェクトなら%d加算。受け取りは%d個燃やした後。 | チェックマークが出たら{cube}。パーフェクトなら+%d（ベール%d個の後）。 |
| Or keep cleaning. It counts once you have %s from %s. | 掃除を続けてもいい。%s（%s）を手に入れると数に入る。 | 掃除を続けてもいい。ここから先の分は、%s（%s）を手に入れると数に入る。 |
| Every bale makes x%s money now. | ベールで得られるお金がx%sになった。 | ベールで得られるお金が%s倍になった。 |
| Too rusty to paint until %s | サビだらけ。色は%sから | サビだらけ。塗れるのは%sから |
| A custom look can use the bonus of any design you have unlocked. | カスタム外見は、解放済みのどのデザインのボーナスでも使えます。 | カスタム外見には、解放済みのどのデザインのボーナスも使える。 |
| Wearing a custom look with this bonus | このボーナスでカスタム外見を着用中 | カスタム外見を着用中（このボーナスつき） |
| … then open it in the yard. (庭 is a garden) | 作業台でロッカーを建て、庭で開こう。 | 作業台でロッカーを建て、ヤードで開こう。 |
| %d Heirloom picks | 家宝の選択権 %d | 選べる家宝 %d |
| Employee of the month. What does it do that I don't? | 今月の優秀社員。ぼくがしてない何をしてるんだろう。 | 今月の優秀社員だって。ぼくがしてないことを、何かしてるのかな。 |
| It had just decided Lumi wasn't a badger. | Lumiはアナグマではないと、ちょうど決めたところだった。 | この子はちょうど、Lumiはアナグマじゃないと決めたところだった。 |
| … You will be asked again. | …何も変更されていません。もう一度確認します。 | …何も変更していません。あとでもう一度おたずねします。 |

**Ten more examples**

| English | Before | After |
|---|---|---|
| Follow the marker. Pick up all the trash in each hex. | 目印に向かい、各ヘックスのゴミを全部拾おう。 | マーカーに向かい、各ヘックスのゴミを全部拾おう。 |
| Unpaid. Cancel before assembly starts. | 未払いです。組み立て前ならキャンセルできます。 | 未払い。組み立て前ならキャンセルできる。 |
| No jobs for this mix. Building resumes when a job opens. | この配分に合う作業がありません。作業が見つかると製造を再開します。 | この配分に合う作業がない。作業が見つかると製造を再開する。 |
| Needs full fuel and power. %s | 燃料と電力を満タンにする必要がある。%s | 燃料と電力を満タンにしよう。%s |
| A new request is on its way | 新しい依頼が届きます | もうすぐ新しい依頼が届く |
| Build on the marked spot: %s (%s) | しるしの場所に建てよう：%s (%s) | 印のある場所に建てよう：%s（%s） |
| Ochre to 1% | Ochre 1% | Ochreを1%に |
| Fly to the next base | 次の基地へ飛ぼう | 次の基地へ飛ぶ |
| The counting robot has his numbers back. | 数えるロボットに数字が戻ったね。 | 計数ロボットに数字が戻ったね。 |
| Deeper. Wrong way. | 深くなった。逆だ。 | 深くなった。逆方向だ。 |

**One name for each thing**

- Places and tools: base 基地, outpost 前哨基地, yard ヤード, landing pad 着陸パッド, launch pad 発射台, signal tower 信号塔, workbench 作業台, chest 収納, trash bin ゴミ箱, scale はかり, map マップ (地図 only for drawn maps).
- Play: trash ゴミ, bale ベール, cube キューブ, hex ヘックス, part パーツ, marker マーカー, marked hex 印の付いたヘックス, waypoint 目印, request 依頼, upgrade アップグレード (強化 in short lines), research 研究, streak コンボ, refund 返却.
- People and robots: crew クルー (people of long ago 作業員 or 作業班), robot ロボット, counting robot 計数ロボット, scrap beetle ゴミムシ.
- Things to find: codex 図鑑, field notes フィールドノート, heirloom 家宝, curiosity 珍品, decoration 飾り, vision 映像.
- Story: Seed Ark シードアーク, the Cradle Cradle号, slag 鉱さい, dredger 浚渫船, memo 通達, frontier 辺境.
- Who says what: WREN says わたし and calls Lumi きみ. Juno and Lumi say ぼく. Names of planets and robot models stay in Latin letters.

**How it was tested**

- With a small script outside the game, on the final file: no text is empty, the order of the entries is the old one, and placeholders, tags, key signs and line breaks fit the English. No new wording is one that `tools/words/polish` would replace.
- `git diff`: only lines of translations changed.
- A trial merge with the newest `team/update-one` had no conflict.
- `test_l10n`, `test_l10n_fmt`, `test_ui_fit` and `test_bughunt_language_switch` are in the queue and have not run yet.

UNTESTED: nobody has seen these texts drawn in the running game, so a longer line could still be too wide on a button. Look first at the title menu (つづける, プレイ), the Bot Bay (作る), the rocket (発進, ドライブを作る) and the play time on a profile card (%d時間%02d分).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
