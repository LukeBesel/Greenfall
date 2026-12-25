Requested by Lucas

NOT READY: the two language tests have not run yet. Needs a review. No native speaker has read it.

# Simplified Chinese, read from beginning to end

## What was wrong

Every line had a Chinese text, but many things had two or three names, a few texts said something else than the English, people's names stood in Latin letters in some lines and in Chinese in others, and some sentences were stiff.

## What changed

Only `locale/zh_CN.po`, and only translated lines: no English text, no order, no placeholder. 287 lines are new.

One name for each thing now:

| English | Chinese | also stood there |
| --- | --- | --- |
| profile / save | 档案 / 存档 | 存档 for both |
| Thermal Lance | 热能切割枪 | 热能长矛 (a spear) |
| gnome | 小矮人 | 地精 (a goblin) |
| kelp | 海带 | 海藻 |
| power | 电力 | 能量 |
| memo (the mine on Rime) | 通知 | 通告 |
| launch pads (Rime) / landing pad | 发射台 / 停机坪 | 起落台, 发射台 for both |
| topper | 顶饰 | 头饰 |
| the crew | 队伍 | 机器人们 |
| Pipe Orchard | 管道果园 | 管道林 (a wood) |
| planet, base, robot, rocket | 颗, 座, 台, 枚 | 个, 艘 |
| Nell, Pim, Gus, Marta, Dot, Tomas | 内尔, 皮姆, 格斯, 玛塔, 多特, 托马斯 | Latin letters |

Names of planets, robot models and towns stay in Latin letters, as before. WREN is "she" everywhere.

## Twenty of the worst lines

| English | before | after |
| --- | --- | --- |
| Thermal Lance | 热能长矛 | 热能切割枪 |
| … a powerful telescope … | 一座带远程镜片的小天文台。 | 一座小天文台，里面有一架高倍望远镜。 |
| … I think they were joking. Half. | (missing) | 我想他们是在开玩笑。一半吧。 |
| Each level makes her clearer. | 他的声音就更清楚 | 她的声音就更清楚 |
| Profiles | 存档 | 个人档案 |
| This profile's progress will be erased. | 此存档的进度将被清除。 | 此档案的进度将被清除。 |
| Four gnomes and one duck in a hat. | 四个地精，和一只戴帽子的鸭子。 | 四个小矮人，和一只戴帽子的鸭子。 |
| Read the keeper's diary | 园丁日记 | 管理员日记 |
| … hangs on the landing at North Quay | 北码头的着陆平台上 | 北码头的栈桥上 |
| Fetch kelp and moss | 去取海藻和苔藓 | 去取海带和苔藓 |
| … close to the Landing Yard pad | 降落场发射台附近 | 降落场停机坪附近 |
| Tidewell to 25% | Tidewell达 25% | Tidewell 到 25% |
| they opened the lake on skates | 穿着冰鞋把湖打开的 | 穿着冰鞋划开湖面的 |
| Now the power, Lumi. | 现在该找能量了 | 现在该找电力了 |
| Nell Hollis | Nell Hollis | 内尔·霍利斯 |
| put the lens in its lantern | 把镜片装回灯笼 | 把透镜装回灯笼 |
| Plant first | 先种下 | 先播种 |
| Skims water | 清理水面 | 打捞水面垃圾 |
| No Baler yet. Bring your chest to the bin. | 把胸舱带到垃圾桶去。 | 先去垃圾桶那里倒空胸舱吧。 |
| Ochre will keep going without us. | Ochre 没有我们也能继续。 | 没有我们，Ochre 也能自己运转了。 |

## How far

Read once from beginning to end: all 8916 texts, in the order of the source files. The menus, HUD, goals, tutorial and WREN's lines were read a second time. The lines at the end of the file that the game no longer uses (`#~`) were left alone.

## Tested

A script of my own compared every changed line with the English one: the same placeholders in the same order, the same tags and line breaks, every character in the game's Chinese font, and all other lines of the file unchanged. No problems.

## UNTESTED

- `test_l10n` and `test_l10n_fmt`: not run yet.
- Nothing was looked at in the drawn game, so the length of the lines on buttons is not checked.
- No native speaker has read it.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
