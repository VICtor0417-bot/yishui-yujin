# 木桩练习版
Godot 4.7.2 打开 project.godot，F5。
秦舞阳已从默认场景移除。木桩不会攻击或死亡，可持续练习；显示命中次数和总伤害。
左键短按松开轻击，连续轻击交替播放两套攻击；长按0.28秒松开重击使用第三套攻击。右键格挡，Space跳跃，Shift闪避，A/D移动，R重置，Esc暂停。
新人物为 LuizMelo 的 Martial Hero 3（CC0），统一126×126画布，专用上升/下落/受击动画。该包缺独立格挡和翻滚，格挡仍使用准备姿态，闪避为冲刺。
轻击震动6像素、重击12像素，叠加方向镜头冲击与木桩回弹、木质音效。参数位于 Arena.gd。

第二轮调校：轻击释放前摇35ms，重击80ms；轻击顿帧35ms、重击85ms。连击缓冲240ms，收招允许移动；攻击前冲保持至少82像素间距。挥空有独立挥刀声。保留6/12像素震屏。
参考：https://www.gamedeveloper.com/design/5-tips-to-make-your-game-animations-better ，https://github.com/CodingQuests/godot-hitbox-hurtbox 。实现为本项目原创调校。

跳跃：按住Space实测约178像素，短按约83像素（5个物理帧后松开），下落加速。保留起跳缓冲与离地宽容窗口。
