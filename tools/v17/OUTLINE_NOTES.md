# v17 · 配角（NPC）精灵描边

## 做了什么
给 v1.5 起换用的 v06 美术包**非战斗配角**补 1px 深墨外描边：

- 角色 23 个：`npc_attendant / npc_boatman / npc_child / npc_elder / npc_farmer /
  npc_merchant / npc_mourner / npc_mourner_b / npc_old_woman / npc_qin_guard /
  npc_qin_guard_b / npc_qin_official / npc_qin_official_b / npc_qin_soldier /
  npc_qin_soldier_b / npc_woman / prince_dan / gao_jianli / meng_jia /
  white_guest_a / white_guest_b / white_guest_c / xia_wuju`
- 共 73 张精灵表（`sprite.json` 里 animations 实际引用的 PNG：idle / move /
  guard / skill / light / story_fall），逐帧 288×144 处理。
- 描边色 `#201619 (32,22,25)`，与荆轲/秦舞阳原版精灵的深墨描边同一档
  （见 `tools/sprites/sprite_core.py` 的 DARK 色表）。
- 做法：取 alpha 剪影 → 4 邻域外扩 1px → 只在剪影外上色。**不改动任何原有像素**，
  剪影内 alpha 与颜色逐像素校验一致（73 张全部通过，新增 57900 个描边像素）。
- `03_美术资源/characters/<id>/` 同步了一份同样的图。

## 为什么
v06 包里的这批配角贴图几乎没有深色轮廓。按剪影边界统计，边界像素中深色
（亮度 < 55）占比：`npc_mourner_b 0.4%`、`npc_qin_official_b 3.7%`、
`npc_qin_soldier_b 4.5%`、`npc_old_woman 6.1%`、`npc_attendant 7.7%`、
`npc_mourner 11.6%`；而原版荆轲 35%、秦舞阳 70%。所以缟衣/白衣送行者、
老妇人、侍从在薄雾水面、土墙、浅色石板前会和背景糊在一起。补一层 1px 描边后
轮廓可读，和原版角色放在一起也不突兀。

## 怎么跑 / 怎么回退
- 脚本：`python -I tools/v17/outline_npcs.py --root <工程根> [--art <03_美术资源根>]`
- 幂等：`tools/v17/_backup/` 里已有备份的文件会跳过，重复跑不会叠第二层描边。
- 回退：把 `tools/v17/_backup/<角色>/<文件名>` 按同名路径拷回
  `assets/characters/<角色>/`，再重新导入即可。
- 改图后必须重新导入：Godot 打开工程会自动重导入；或
  `tools\run_godot.ps1 --headless --import`，否则游戏里仍是旧图。
- 数据：`tools/v17/outline_report.json`（每个文件加了多少描边像素）。
- 对比图：`tools/v17/_view/outline_zoom.png`、`_view/outline_mist.png`（改前/改后）。

## 后面章节的验证（v1.7 补记）
描边是改在角色贴图上的，所以整部流程一次生效：序幕、第二～八章、终章出现的每个
NPC 都已经是新图（章节脚本里 spawn 的 NPC 全部落在这 23 个角色里，已逐个 grep 核对）。
实跑截图抽查：
- 第一章（柳岸/古渡）：`_view/ingame_ch1_10_before_after.jpg` —— 白衣宾客与缟衣送行者
  在浅色河滩上完全糊住 → 加描边后每个人轮廓分开。
- 第五章（咸阳宫殿外，群臣/卫士 17 人同框）：`_view/ba_ch5_ch5_06.jpg` —— 暖橙色石阶上
  灰褐衣甲与背景同色，加描边后前后排可数清。
- 第八章（故渡归燕 夜）：`_view/ba_ch8_ch8_06.jpg` —— 深蓝夜色下白袍老者补上轮廓。
- `_view/montage_ch5..ch8.jpg`：各章整段截图（改后）。

## 没动的部分
- 7 种战斗敌兵、秦王：剪影边界本身已有深色轮廓（39%–64%），暂不处理。
- 左下角半身头像（对话头像框内，不压在场景上）。
- v14 旧贴图（`idle.png` / `move.png` / `story_fall_v14.png`，已被 v15 表取代）。
- 想更粗/更黑：改 `outline_npcs.py` 的 `INK` 与 `dilate4` 步数后重跑（需先清备份）。
