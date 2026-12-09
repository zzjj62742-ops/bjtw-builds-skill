# bjtw-builds-gemini

《王者荣耀》边境突围出装与铭文 Skill（融合版），整合了 `bjtw-builds-codex` 的精简内核、严格图文证据纪律与灵活保命位逻辑，以及 `bjtw-builds-workbuddy` 的对话内手机友好表格排版与开箱即用英雄案例库。

## 核心特性

- **双方案按需分化**：根据英雄特性、玩家操作门槛与发育节奏偏好，自由生成两套差异化推荐出装（不预设“强攻击杀 / 保命苟分”等固定标签）。
- **严谨时序与灵活保命位**：前期六格带鞋且不含保命装；后期卖鞋补齐无鞋六件基础终装；按英雄机制单独指定常驻灵活位，团战前临战换入保命装（名刀·司命 / 血魔之怒 / 辉月 / 炽热支配者）。
- **零额度官方索引 + 按需沉淀**：内置 `scripts/sync-official-5v5.ps1` 脚本，可零 AI 额度拉取王者荣耀官网（`pvp.qq.com`）全英雄 5v5 热门出装与铭文到本地 `references/official-5v5-index.json`；已推导英雄按 `references/heroes/<英雄名>.md` 一英雄一文件独立存放，避免上下文膨胀。
- **硬边界与防幻觉纪律**：严格限定边境可购买装备池；掉落小件仅按当局商店合成树核实抵扣（不采信体验服或旧攻略臆测）；结合本地官方 5v5 索引做边境装备池等价映射与二次校准；跳过视频帖与平台 AI 摘要，明确区分来源性质。
- **对话内手机友好排版**：一句话结论 → 两套 4 列 7 行同构装备表 + 三条换装 bullet → 玩法要点 → 免责行，默认不生成任何额外文件。
- **纯 Markdown 仓库**：移除二进制 `.zip` 归档，推荐通过 GitHub Releases 分发打包版本。

## 目录结构

```text
bjtw-builds-gemini/
├── README.md
├── SKILL.md                             # 主技能规范与排版约束
├── scripts/
│   └── sync-official-5v5.ps1            # 零 AI 额度拉取官网全英雄 5v5 数据的同步脚本
└── references/
    ├── equipment-pool.md                # 硬边界装备池、掉落小件、事件节点、5v5 映射与模式机制
    ├── evidence-database.md             # 已核实的静态图文作者资料库与证据缺口
    ├── official-5v5-index.json          # 官网全英雄 5v5 热门出装/铭文与池外标记索引
    └── heroes/                          # 一英雄一文件案例库（刘备、马可波罗、裴擒虎、扁鹊、嬴政、貂蝉、澜）
```

## 刷新官网 5v5 数据（零 AI 额度）

游戏版本大更新后，运行以下命令即可全量刷新 `references/official-5v5-index.json`：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/sync-official-5v5.ps1
```

## 安装与使用

将 `bjtw-builds-gemini` 文件夹复制到你的 Agent 技能目录（如 `~/.gemini/config/skills/bjtw-builds-gemini/` 或 `~/.codex/skills/bjtw-builds-gemini/`），重启会话后直接提问即可，例如：

- `边境突围刘备怎么出装？`
- `边境突围马可波罗出装和铭文`

> 合成配方与装备数值随游戏版本浮动，对局内请以商店面板实时显示为准。
