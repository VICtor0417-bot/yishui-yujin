# 荆轲：易水余烬
Godot 4.7.2 / Compatibility。导入 project.godot 后 F5；也可打开 scenes/RiverbankLevel.tscn 按 F6。

E / Enter 逐句对话；A D 移动；Space 跳；J 轻击；K 重击；L 按住格挡，按下后 0.16 秒精准弹反；Shift 闪避；Esc 暂停。面向对手才可格挡。按教学完成五阶段，失衡后靠近按 E。失败按 E 重试。

参数在 resources/*tres 与 CombatComponent.gd。动画统一位于 resources/Swordsman.tres，替换纹理与帧映射即可；Guard 用 attack 第3帧、处决用第10帧，失衡复用 hurt。双方在友好切磋中不发生真实死亡。

结构：Fighter 角色状态与物理；CombatComponent 数值；AttackData Resource 攻击参数；TutorialManager 进度；DialogueManager 剧情；Riverbank 场景呈现及流程。

测试：引擎命令行 --headless --path 项目 --editor --quit 导入，--headless --path 项目 --script res://tests/smoke.gd 运行集成测试。
