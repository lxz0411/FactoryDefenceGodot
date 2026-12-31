# 离线资源制作

Godot 打开工程时会跳过本目录。已经制作好的资源在 [assets](../assets/)，可以直接运行和导出。制作脚本均从有 `project.godot` 的项目根目录运行。建议在版本控制下执行，重建会覆盖对应的输出文件。下面的 PowerShell 命令使用本机安装路径，换机器时只需替换可执行文件路径。

## 查看模型

用 Blender 打开 [AshenOrbit.blend](AshenOrbit.blend)，从窗口右上角的场景下拉框切换展示页。按 `Home` 可框选整页视图，选中物体后按小键盘句点可以聚焦。工作区默认关闭叠加显示，可在三维视图右上角切换「显示叠加层」。

| 场景 | 内容 |
| --- | --- |
| 01 · 基地与虫群 | 反应堆、无人机、15 种设施、3 种矿脉、补给箱、虫巢和 8 种敌人 |
| 02 · 炮塔特化 | 六种塔各占一行，按 3、6、10 级的分支排列 8 个组合，共 48 种。展开父对象可见所用组件 |
| 03 · 拆件与地表 | 213 个原始网格，按核心、设施、特化、虫群、运输、盆地、荒漠、极昼冰岸和前哨站分组 |
| 04 · 极昼冰岸 | 5 种海兽、速冻机特化、铲雪车、高冰锥和碎冰 |

装配展示页使用链接网格，父对象只负责展示位置、朝向与缩放。特化页每行同一比例。敌人展示按版面调整过大小，父对象的 `game_size` 保留游戏比例。渲染预览采用 Workbench 的顶点色照明。实际游戏使用 [Godot 材质](../render/materials/)，自发光、光照、地面接触阴影、雾、动态效果和调色在运行时叠加。

## 修改数值与界面

参阅 [调表指南](data/README.md)。这一部分只需要 Node.js 22 或更新版本。先在 CSV 中编辑，再运行下列命令。第一次检查如果出现 `Stale`，请确认差异与本次改动相符。

```powershell
node pipeline/compile_catalog.mjs
node pipeline/compile_catalog.mjs --write
node pipeline/compile_catalog.mjs
```

编译器保留已有场景树，按 `metadata/catalog_text` 模板同步绑定文本。手动调整布局、信号、主题、相机、地图标记和静态布景时，请直接编辑 [scenes](../scenes/) 内对应的 Godot 场景。修改纯布局无需重跑制作脚本。改动资源图标颜色、模型配色或装配点时，视涉及的内容执行对应的资源重建。

## 用程序重建模型

本次使用 Blender 4.4.3、Godot 4.8 和锁定版本的 Three.js 0.180.0。依赖安装在 `pipeline/node_modules`。Blender 使用自带的 Python、bpy 和 NumPy。第一次安装 npm 依赖可能需要连接包仓库。

```powershell
$godot = 'D:\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe'
$blender = 'D:\blender\blender.exe'
npm ci --prefix pipeline
node pipeline/blueprints.mjs
& $blender --background --factory-startup --threads 4 --python-exit-code 1 --python pipeline/model_foundry.py
& $godot --headless --path . --script pipeline/pack_meshes.gd
& $godot --headless --path . --script pipeline/pack_breakup.gd
& $godot --headless --path . --script pipeline/pack_outskirts.gd
& $godot --path . --script pipeline/pack_vapor.gd
& $godot --headless --path . --import
.\tests\verify.ps1 -Godot $godot -Only geometry,resources
```

- [blueprints.mjs](blueprints.mjs) 读取 [零件配方](src/view/)，生成基础形体、变换、放样截面、环带、三角面和颜色指令。另行运行原网页的构件配方，生成独立对照数据。装配偏移与转轴保存在 [rigs.json](../assets/data/rigs.json)。
- [model_foundry.py](model_foundry.py) 仅在 Blender 后台模式运行。它在 Blender 内建立网格、硬边、自定义法线及材质属性，保存源文件，并从 Blender 网格读回每个面角与原配方比较。游戏的 `(x, y, z)` 对应 Blender 的 `(x, -z, y)`。只有坐标、法线、色彩和发光均相同的顶点才可合并。
- [assembly_views.py](assembly_views.py) 生成展示页。修改造型请改动配方或建模脚本后重建。直接在 Blender 里移动展示用父对象不会改变游戏资源。重建会覆盖 `AshenOrbit.blend`，请另存个人修改。
- [pack_meshes.gd](pack_meshes.gd) 把二进制中间数据保存为原生 ArrayMesh 和地质纹理。网格使用 Godot 的正面绕序，`CUSTOM0.xyz` 保存浮点法线，`CUSTOM0.w` 保存发光强度，`COLOR` 保存原始 RGB 色值。模型没有减面或自动生成低面数版本。
- [pack_breakup.gd](pack_breakup.gd) 读取设施和旋转组件原网格，将同一零件的旋转中心与包围盒对角线写入 [崩毁数据](../assets/data/breakup.res)。更新设施网格、顶点顺序或特化部件后重跑，随后执行 [战损测试](../tests/destruction_fx.gd)。仅战损效果使用该数据，完整模型与选取范围不受影响。
- [pack_outskirts.gd](pack_outskirts.gd) 使用已打包的岩石与残骸网格烘焙 [边界外景](../scenes/world/outskirts.tscn)，并由 [outskirts_shadows.gd](outskirts_shadows.gd) 写入三种地图轮廓的地表投影。修改外缘分布、模型或地图尺寸后重跑这一步。[边界函数](../render/shaders/playable.gdshaderinc) 确定作战区轮廓。教学使用隘口轮廓。极昼冰岸与赤砂荒原的网格边界相同，外海和冰岸由独立着色器绘制。[大气脚本](../render/atmosphere.gd) 向四周各扩展 12 格，将连通视野塔在界外的覆盖写入同一张视野图。[视野着色器](../render/shaders/survey.gdshader) 对内外网格统一平滑采样。地面、外景和两层雾共享[查询函数](../render/shaders/border_vision.gdshaderinc)。
- [pack_vapor.gd](pack_vapor.gd) 将两通道 64³ 雾场打包为 ImageTexture3D。这一步需要图形设备，会短暂启动引擎窗口。没有改雾场时可沿用已打包的 [vapor.res](../assets/data/vapor.res)。
- [geometry_audit.json](geometry_audit.json) 保存每个零件的面数、顶点数、各通道最大误差和网格摘要。[geometry.gd](../tests/geometry.gd) 重新加载已保存的 Godot 网格，校验顶点、精确法线、发光、颜色和索引。

地震仪的[机械结构与六个模块](src/view/seismograph.js) 通过同一流程在 Blender 生成。修改活塞行程或模块安装位置时，同时检查 [本体](../scenes/units/quake.tscn)、[战场动画](../render/battlefield.gd) 和[震波与传送效果](../render/seismic_fx.gd)。[特效场景](../scenes/world/effects.tscn) 已预置地裂表面与虫群残影批次。

修改材质时，着色器中的 `float` 参数要在场景和材质里写成浮点数，例如 `shader_parameter/edge = 1.0`。整数形式有时在编辑器里显示正常，导出转换后会回落到默认值。导出后可按 [发布包检查](../docs/verification.md) 核对。

如果改了炮头挂点，记得同步相应 [设施场景](../scenes/units/) 的预览位置。增加组件时，请同时检查 [战场场景](../scenes/world/)、[渲染控制](../render/) 的批次、[图鉴](../scenes/dialogs/manual/) 和资源测试。单独改动程序化配方不会自动重排编辑器里的固定节点。

[速冻机](src/view/cryostat.js)、[海兽](src/view/marine.js)和[冰岸场景](src/view/glacier.js)都通过同一条 Blender 建模流程制作。本版共 408661 个顶点、231704 个三角形。海岸位置取自 [ice_shelf.gd](../sim/ice_shelf.gd)，[海面材质](../render/shaders/shelf.gdshader)采样同一张地形遮罩，海浪不会改变寻路。

## 烘焙界面插图、音效和应用图标

这一部分用到了已提供的网页绘图和 Web Audio 配方。使用 Python 3.12、Playwright 1.60.0 和本机 Chromium。已安装上述 npm 依赖时可以跳过第一条命令。若 Python 环境已有兼容版本和浏览器，可跳过安装命令。

```powershell
npm ci --prefix pipeline
python -m pip install playwright==1.60.0
python -m playwright install chromium
node pipeline/art.mjs
python pipeline/rasterize.py
& $godot --headless --path . --script pipeline/pack_icon.gd
& $godot --headless --path . --import
```

[art.mjs](art.mjs) 生成项目标志并打包绘图配方，[rasterize.py](rasterize.py) 通过本地浏览器离线烘焙界面素材和 25 个 44.1 kHz、16 位单声道 WAV。另有 11 枚静态 SVG 标记，直接保存在 [assets/hud](../assets/hud/) 下。如需单独烘焙地震仪图标与声音，先运行 `node pipeline/art.mjs`，再运行 `python pipeline/rasterize.py --seismic`，生成 19 张图与 4 个音效。只更新极昼冰岸的 26 张图片和 4 个音效时，最后一步改用 python pipeline/rasterize.py --polar。不同音频处理环境重复渲染时，少量采样点可能有末位量化差异。Godot 使用 [静态音频场景](../scenes/sound.tscn) 和 [播放控制](../game/sound.gd)。[pack_icon.gd](pack_icon.gd) 将标志制作成 Windows 多尺寸 ICO、安卓启动图标和自适应前后景。

## 全息平板与副官

用 Blender 4.4 的后台模式运行 [tablet_foundry.py](tablet_foundry.py) 可从几何参数重建两个机身和灯光，并覆盖 [FieldTerminal.blend](FieldTerminal.blend) 及两张带透明通道的外壳渲染图。脚本从独立的空白工作区开始，不操作正在编辑的 Blender 会话。

    blender --background --factory-startup --python-exit-code 1 -P pipeline/tablet_foundry.py

横屏按 1360 × 842 设计，竖屏为 624 × 1220。视口画幅为两倍设计尺寸。屏幕、按钮和信息区分别保存在 [tablet.tscn](../scenes/front/tablet.tscn) 与继承的 [tablet_portrait.tscn](../scenes/front/tablet_portrait.tscn)。在 [armory.tscn](../scenes/front/armory.tscn) 中检查设施原始网格、底座与炮头。共享正交视口为 2304 × 576，分成 6 列 2 行。上行六座防御塔，下行五项战术设施。两组下方的 [槽位](../scenes/front/loadout_slot.tscn) 共用缩略图。每个投影材质的 slot 取对应单元格坐标。编辑器预览使用缩略图，运行后自动绑定实时画面。

在完成 art.mjs 打包后，运行 python pipeline/rasterize.py --officer 只更新副官的两个表情和眼睛。眨眼位移以 170 × 188 源画布为基准，闭眼线条位于 [通讯场景](../scenes/hud/transmission.tscn)。调整面部比例时同步检查 [ui/hud/officer.gd](../ui/hud/officer.gd)。

## 三首配乐

[MIDI 制作说明](music/README.md) 列出编曲、音色、分轨、循环、混音与校验命令。静态播放器在 [声音场景](../scenes/sound.tscn) 中。重新烘焙 Web Audio 音效不会改动配乐。

## 更新跨引擎读档样本

日常运行回归测试使用随项目提交的样本。如果原网页测试有更新，可以在具有完整网页仓库和依赖的机器上重新采集。命令运行原网页的 Node 测试并替换 `tests/browser_saves.json.gz`，只采集测试构造的输入。它不会读取浏览器的个人数据。

```powershell
node pipeline/capture_cases.mjs 'E:\工厂塔防'
.\tests\verify.ps1 -Godot $godot -Only browser_saves
```

以上临时文件统一存放于 `pipeline/tmp/`。工程内的 `.gdignore`、`.gitignore` 和导出过滤器让制作工具、第三方依赖、对照数据与正式游戏分开。三维基础形体使用的 Three.js 许可见 [THREE_LICENSE.txt](THREE_LICENSE.txt)。

## 安卓导出

[导出预设](../export_presets.cfg) 的 Android 项使用 Godot 4.8 的预制模板，包名为 com.lxz0411.ashenorbit。手机采用 Mobile 渲染器，尺寸、触屏和返回键由 [主场景](../game/main.gd) 与 [输入](../game/controls.gd) 管理。安卓图标由 [pack_icon.gd](pack_icon.gd) 与 Windows 图标一起烘焙。

1. 安装匹配的导出模板，按 [Godot 安卓导出指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) 配置编辑器的 Java 和 Android SDK 路径。本项目使用 JDK 17、Android 36、Build Tools 36.1、Platform Tools 和命令行工具。
2. 每次发版同步修改项目版本、Windows 资源版本、Android 版本名称与递增的版本代码。预设输出未签名 APK。将它放在项目外，在发布机上用 Android Build Tools 的 apksigner sign 单独签署。使用同一个发布密钥，保留密钥库与口令的独立备份。
3. 用 apksigner verify --verbose --print-certs 检查签名与上版证书指纹，用 zipalign -c -P 16 4 检查最终包。通用包命名为 `AshenOrbit-Android.apk`，仅保留 arm64-v8a 的版本命名为 `AshenOrbit-Android-arm64.apk`。两者使用相同的包名、版本和发布证书。
4. 设置手机锁定竖屏，从桌面冷启动。确认开屏、主界面、战斗和从后台恢复均为横屏，退出后系统仍锁定竖屏。分别验证新装和覆盖更新，检查旧存档。
