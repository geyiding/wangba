# 美术管线（程序化占位美术）

用体素搭场景，按"一体素 = 一像素"做 2:1 等距投影，逐像素光照后映射到统一调色板。输出的是**占位素材**，最终画风按 `docs/美术资源与提示词.md` 出图替换。

## 脚本

| 脚本 | 作用 |
|---|---|
| `build_demo.py` | **主界面 Demo 素材**（引擎实际使用）：背景、精灵、摆放清单、辉光、UI 图集 → `assets/Textures/wangba/` + `scripts/wangba/ArtManifest.lua` |
| `subset_font.py` | 裁剪像素字体 → `assets/Fonts/FusionPixel12.ttf`。**改了界面文案后要重新跑** |
| `build_main.py` | 主界面效果图 `docs/art/main_ui.png`（含 UI 示意），也提供场景布局函数 |
| `build_art.py` | 渲染核心库（体素世界、光照、调色板、辉光）。直接运行会生成早期的单层定调图并**覆盖清单**，平时不要单独跑 |
| `build_scene2.py` | 早期双层剖面楼方案的效果图（已弃用，留作参考） |

```bash
python3 art/build_demo.py
```

```bash
python3 art/subset_font.py
```

```bash
lua5.4 tests/test_render.lua
```

## 字体

`fonts/fusion-pixel-full.ttf` 是 Fusion Pixel（作者 TakWolf，SIL Open Font License 1.1，https://github.com/TakWolf/fusion-pixel-font ），12px 像素中文字体。只在 12px / 24px 下锐利。
