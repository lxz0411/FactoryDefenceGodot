# 烬星防线 · 调表指南

想改机枪塔的造价，打开 [units.csv](units.csv)，找到 `gun` 行，修改「合金」列。想改两波之间的整备时长，打开 [rules.csv](rules.csv)，把 `prep` 行的「数值」改成所需秒数。

## 改完如何试玩

1. 保存表格并关闭准备修改的 Godot 场景，避免编辑器中未保存的旧文本覆盖新值。使用 Node.js 22 或更新版本，在含有 `project.godot` 的目录运行 `node pipeline/compile_catalog.mjs`。这一步只检查字段、跨表引用和待更新的文件。出现 `Stale` 表示输出与源表有差异。
2. 运行 `node pipeline/compile_catalog.mjs --write`。编译器更新 `assets/data/catalog.json` 和各场景中标有 `metadata/catalog_text` 的节点文本。标签可在编辑器中直接预览。它们的价格、快捷键和手册正文等内容按元数据内的模板更新，布局、样式和节点连接留在场景里。
3. 重新运行不带 `--write` 的检查。看到 `PASS` 后回到编辑器，重新加载外部改动，按 F5 从主菜单开始新局。只编译数据不用安装 npm 依赖，也不用重建 Blender 资产。已经导出的 EXE 需要重新导出才能带上新值。

**调整地图位置**　实机优先使用 [四个关卡场景](../../scenes/maps/) 里 `Sites`、`Spawns` 和教学关 `Exercises` 的位置及属性。修改既有锚点时按一格一个单位对齐，地形和出生点的 Y 为 0，教学指示点的 Y 保留 0.01，同步更新 `sites.csv`、`posts.csv` 或 `nests.csv` 的对应行并重新编译。纯模拟测试直接读取编译后的数据。用 [landmarks.gd](../../tests/landmarks.gd) 对照两套布局。随机矿脉和外围地形仍由表格和种子决定。

## 从改动目标找到表格

| 想改什么 | 对应表格 | 常用列或 ID |
| --- | --- | --- |
| 初始准备时间、波间时间、提前迎敌奖励 | [rules.csv](rules.csv) | `firstPrep`、`prep`、`earlyPerMinute` |
| 核心升级、修复、视野、管线和设施生命 | [rules.csv](rules.csv) | `coreBonus`、`repairCooldown`、`vision`、`pipePrice`、`pipeSpeed`、`towerHP`、`factoryHP`、`factoryGrowth` |
| 矿机产出、产出间隔、仓库和矿物配色 | [resources.csv](resources.csv) | 采矿量、采矿秒、核心容量、扩展仓库容量 |
| 工厂配方和厂内仓位 | [recipes.csv](recipes.csv) | 消耗、产量、生产秒、每级原料仓、每级成品仓 |
| 每批产量和耗矿 | [industry.csv](industry.csv) | 矿机一列，弹药厂和发电站共用产量与耗矿两列，合金炉的吞吐列同时控制产量和耗矿。100 表示一级批量。表外等级延续末两级的差值 |
| 富矿的距离、每类数量和速度 | [rules.csv](rules.csv) | `richMinDistance`、`richCount`、`richBonus` |
| 实弹武器的等级消耗 | [consumption.csv](consumption.csv) | 按 3、6、10 级分别填写每发的弹药消耗 |
| 设施造价、快捷键、塔的基础属性和提示 | [units.csv](units.csv) | 合金、快捷键、范围、射击间隔秒、伤害、每次消耗、部署提示 |
| 核心、生产、五种防御塔的逐级费用 | [upgrades.csv](upgrades.csv) | 按目标等级填单次合金费用，覆盖 2～10 级 |
| 等级曲线、升级时间、参与击杀门槛 | [levels.csv](levels.csv) | 每行是当前等级，施工秒数和击杀数用于升到下一级 |
| 特化名称、解锁等级、分支和图标颜色 | [skills.csv](skills.csv) | 以塔和等级分组，每组分支 1 和 2 各一条 |
| 特化伤害、连射发数、连锁目标数等 | [effects.csv](effects.csv) | 特化和参数共同确定一个数值 |
| 选敌策略的显示名称和说明 | [priorities.csv](priorities.csv) | `auto`、`strong`、`swift`、`pack` |
| 轨道打击 | [weapons.csv](weapons.csv) | 伤害、半径、弹药、电能、冷却秒 |
| 敌人生命、移速、抗性等级、震击和奖励 | [enemies.csv](enemies.csv) | 敌人 ID 同时关联图鉴、模型和出怪计划 |
| 盾牌等级对应的抗性值 | [resistance.csv](resistance.csv) | 物理和法术共用，平衡常数是 `rules.resistK` |
| 名称、简报、初始合金、推荐配装、首领 | [stages.csv](stages.csv) | 按北境隘口、灰烬盆地、赤砂荒原排序 |
| 正式关卡的波次 | [waves.csv](waves.csv) | 敌数、出怪秒、兵种占比、精英数、灰烬盆地与赤砂荒原的生命倍率 |
| 极昼冰岸的波次 | [polar.csv](polar.csv) | 与 waves.csv 的波次一一对应。包含海兽占比、甲壳与幽鳍占比、海妖数以及整波生命倍率 |
| 虫巢位置和激活时机 | [nests.csv](nests.csv) | 关卡、编号、方向、X、Z、启用波次 |
| 起始矿区及外围障碍物密度 | [maps.csv](maps.csv) | 外圈地形簇数、保留率、初始矿区内外半径、矿脉列表 |
| 正式关卡的固定地形、远矿与补给箱 | [sites.csv](sites.csv) | 坐标及保留标记。灰烬盆地部分障碍物仅用于复现旧版地形 |
| 地形名称、说明和可爆破属性 | [terrain.csv](terrain.csv) | `all` 是共用定义，`dunes` 复用相同地形 ID 和爆破规则 |
| 教学关的矿点、岩石、缺口与部署位置 | [posts.csv](posts.csv) | `gapA`、`gapB` 是需要补墙的两个缺口 |
| 教学六波出怪编队 | [exercises.csv](exercises.csv) | 同一波可有多行。每组按组内起始秒、数量、间隔秒出怪 |
| 副官对白、标题、高亮指令 | [tutorial.csv](tutorial.csv) | 语气可选常规或警报。用「」框选需要强调的词 |
| 指挥手册 | [manual.csv](manual.csv) | 标题和正文，快捷键与数值可引用其他表 |
| 系统操作、战斗及镜头快捷键 | [controls.csv](controls.csv) | 按键、分组、名称。设施选取键在 `units.csv` |
| 操作反馈、发现虫巢和战斗提示 | [notices.csv](notices.csv) | 提示、完成、警报或战损，显示时长单位为毫秒。战损使用红色消息框和三角感叹号 |

## 调表时容易混淆的地方

**生产链**　[资源表](resources.csv) 规定采矿量和采矿周期，[配方表](recipes.csv) 规定一级工厂每批的耗矿、成品数量、周期和仓位。调整 [等级表](industry.csv) 时，耗矿与产量百分比都相对一级配方独立计算。例如三级弹药厂每批耗矿 1 × 200% = 2，基础产出 6 × 265% = 15.9。四级合金炉的吞吐倍率是 200%，每批消耗 2 份钛金矿，基础产出 3 合金。不要再将产量乘一次耗矿倍率。

**加成与管线**　核心加成作用于矿机与工厂的单次产量，富矿额外增加 50% 采矿量。核心等级不改变工厂耗矿。管线按 `pipeSpeed` 运输，同网工厂按各自的每秒需求分矿，满仓后的余量转给其他接收端。改表后执行 [产线测试](../../tests/industry_balance.gd)，核查小数扣料、共享原料、满产上限和跨升级的在制品。

**升级费用**　[价格表](upgrades.csv) 的「升 6 级」列表示从 5 升 6 的一次付款。防御塔、生产设施和核心各有一行，直接填正整数，各行逐级递增。核心和生产设施超过表内等级后，按最后两档费用之差继续递增。[连续升级](../../sim/catalog.gd) 从已预付的队尾查下一档。新订单写入实付价格，过往的在建和排队订单保留原价。建造价仍由 [units.csv](units.csv) 决定。

**参与击杀**　[等级表](levels.csv) 的每一行对应当前等级。「下级击杀数」表示这一等级升到下一级需要参与的击杀数，满级行不再触发升级。参与者登记、同一目标去重和升级退费由 [damage.gd](../../sim/damage.gd) 处理。调整门槛时一并检查手册及 [旧存档测试](../../tests/browser_saves.gd)。

**地震仪**　[特化表](skills.csv) 控制显示名称和说明，[效果表](effects.csv) 的 `resonance`、`aftershock`、`magma`、`acid`、`reaper`、`tunnel` 对应 3A 至 10B。脉冲次数、延迟、燃烧和回溯由 [seismograph.gd](../../sim/seismograph.gd) 结算。调整时间时，可用 [地震仪数值测试](../../tests/seismic.gd) 对照 30 Hz 模拟时钟。

**战斗**　`units.csv` 的伤害是单次命中值。机枪塔有轮内连发，`baseBurst` 是每轮发数，`burstGap` 是轮内间隔。每轮耗时按 1/30 秒模拟步长分别向上取整，详见 [volley_time](../../sim/catalog.gd)。比较持续单体输出时，要用每轮总伤害除以每轮耗时。升级后的成长由 `levels.csv` 的成长进度和 `rules.csv` 中的 `towerGrowth`、`towerCurve` 共同决定。机枪塔和电弧塔的成长部分再乘以 `singleTargetGrowth`，地震仪的成长部分乘以 `quakeGrowth`。两个倍率都只影响升级增量，1 级基础值取自 `units.csv`。实弹消耗在 1 级取自设施表，3、6、10 级按弹药表取绝对值。`powerPerTier` 指耗电塔每达到一个特化等级时，单次射击增加的耗电。按已完成等级和 `tiers` 计算，待选或已选技能数都不影响结果。高压拦截的 `diameter` 是圆柱直径，单位为格。

**平板配置**　`stages.csv` 的「必选」列包含防护墙与视野塔，两者计入 `rules.csv` 的 `tacticSlots`。推荐战术按槽位顺序给出。修改上限时同步调整两个平板布局的静态槽位、计数与存档迁移测试。

**编队**　`waves.csv` 的「敌数」包含巢母、沙虫和首领。赤砂荒原会先按指定数量分配巢母和沙虫，灰烬盆地只分配巢母。最后一波还会留出一个首领位置。普通兵种占比作用于剩余位置，按固定随机种子抽取，实际比例会有小幅变化。`endlessLimit` 只限制无尽波次。

**极昼冰岸**　极昼冰岸沿用每波总敌数与出怪时间。冰霜海妖和利维亚坦占用独立位置，普通海兽仅从海上漩涡出发。速冻机特化用 effects.csv，失去覆盖后的融冰时长、霜甲周期与受伤倍率用 rules.csv。海岸线由 [海岸脚本](../../sim/ice_shelf.gd) 的 COAST 逐行给出最东侧天然陆地的横坐标。调整时确认两个虫巢在陆地，漩涡在水里，矿脉全部在冰上。

**配装和教学**　北境隘口的初始合金留空，由一座机枪塔、一座视野塔和两格防护墙的价格决定。`trainingAmmo` 控制初始弹药。三条生产线的任务会检查整批成品到达核心。前五波使用固定教学点，第六波打开东侧入口，开放自由建造。修改价格、矿机速度、武器强度或出怪次序后，请运行 [教学数值测试](../../tests/lesson_balance.gd) 与 [完整操作测试](../../tests/tutorials.gd)。

**地图和存档**　核心中心为 (0, 0)，X 向东、Z 向南。中心九格留给核心。关卡顺序、瓦片编号、技能 ID 和波次数与存档关联。地形和初始资源建议用新开局核对，继续存档会沿用进度、已建建筑与部分已记录的数值。不要在使用旧档的分支中随意重排关卡或复用 ID。

## 单元格格式

- 用 Excel 或 WPS 的 **CSV UTF-8（逗号分隔）** 保存，支持 BOM。保持中文表头和列名不变，可调整列顺序。按文本导入 ID、颜色和键位，避免自动变成日期或丢失前导零。不要把公式原文、千分位、单位或百分号写进数值列。
- 颜色使用 `#RRGGBB`。列表用半角竖线分隔，如 `gun|mortar|arc|rail`。地形标志用 0 或 1。时间默认为秒，距离单位为格。CSV 单元格内的英文逗号和换行按表格软件通常的双引号规则包裹。显示文案使用纯文本与中文引号，标签、脚本和 HTML 实体不参与渲染。
- 百分数看列名和说明。核心仓容加成 40% 写 `40`，退费比例 80% 写 `0.8`。兵种占比用 0 到 1 的小数。剩余份额分配给普通噬铁虫。
- 指令键可用大写字母、数字、`Space`、`Enter`、`Delete`。设施键用单个字母或数字。WASD、QE 保留给镜头，Esc 和菜单回车保留原生交互。主菜单上的手册和声音开关不能分配给回车键。把 `controls.csv` 的 `pipeLayer` 改成未占用的 `I` 后，铺管、返回地表和手册会同步使用新按键。
- 保留提示中的变量名。比如手册的 `{key_pipeLayer}` 读取铺管键，部署提示的 `{inputName}` 读取矿物名，通知的 `{seconds}` 在事件发生时填入。特化说明中的 `{damage:pct}` 把倍率 0.75 显示为 75，`{interval:less}` 把间隔倍率 0.62 显示为 38，`{damage:more}` 把倍率 1.3 显示为 30。百分号写在花括号后。变量范围见 [interface.js](../src/config/interface.js) 和 [balance.js](../src/config/balance.js)。

## 数据和行为的边界

CSV 配置已有机制。[sim](../../sim/) 负责战斗、物流、寻路与关卡规则，[game](../../game/) 负责输入与流程，[render](../../render/) 驱动三维表现，[ui](../../ui/) 控制界面交互。新攻击方式、敌人行为、三维模型或新教学步骤还需要对应的逻辑和资源。改平衡时，原版对照测试可能出现有意的差异，请先核实影响再维护测试基准。

新战役的宝箱配额由 [sim/terrain.gd](../../sim/terrain.gd) 中的 CACHE_COUNT 控制。固定点、地形生成、可达性和最小间距共同决定最终位置。索敌规则在 [sim/weapons.gd](../../sim/weapons.gd)，名称与说明在 [priorities.csv](priorities.csv)。榴弹炮「广域引信」使用 [effects.csv](effects.csv) 中的 fuse.interval 和 fuse.radius。修改后可运行 [规则测试](../../tests/balance.gd) 检查表现与旧档兼容性。
