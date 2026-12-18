# 手边小厨

手边小厨是一款用 ArkTS 和 ArkUI 开发的鸿蒙离线菜谱应用。它由「大学生做饭指南」更名而来，工程名仍为 StudentCook。当前仓库版本为 **1.2.1**。

冰箱里有番茄和鸡蛋，三个人吃要备多少料？在首页打开「食材找菜」，选中这两种食材，再选「主料齐全」。打开「西红柿炒鸡蛋」，切换到三人份，就能查看换算后的用量。缺的食材可以直接加入采购清单。

| 挑选菜谱 | 按食材匹配 | 换算用量 |
| :---: | :---: | :---: |
| ![按菜系浏览川菜](docs/screenshots/category.png) | ![用番茄和鸡蛋匹配菜谱](docs/screenshots/ingredients.png) | ![西红柿炒鸡蛋三人份](docs/screenshots/portions.png) |

## 1.2.1 版功能

- 从 357 道菜中按菜品、菜系、场景、口味、食材和做法筛选。六个维度共 110 个标签，可配合用时、难度和厨具缩小范围。
- 根据现有食材查找主料齐全或最多缺一种主料的菜。339 道菜支持至少一项用量换算，无法换算的用量保留原文。
- 收藏想做的菜，调整三餐偏好。采购清单支持手动添加、合并用量和只看待购。
- 烹饪时可以放大步骤、查看用料和暂停计时。退出后可以继续上一次的进度。

应用无需登录，不申请网络访问权限。收藏、采购清单和烹饪进度保存在本机。详见[隐私政策](index.html)。

## 运行与测试

1. 用 DevEco Studio 打开仓库根目录，按照 `build-profile.json5` 的 SDK 配置安装组件并同步依赖。
2. 选择 `entry` 模块，连接鸿蒙模拟器或设备。运行前按本机需要配置签名。仓库中的签名配置为空，请勿提交本地证书、密钥或密码。
3. 在工程根目录运行以下命令，检查筛选、食材匹配、用量换算和采购清单等逻辑。

```sh
node scripts/test-discovery.cjs
```

测试脚本默认使用 Windows 上 DevEco Studio 自带的 TypeScript。如果安装位置不同，可将 `DEVECO_HOME` 指向 DevEco Studio 根目录，或将 `TYPESCRIPT_PATH` 指向 TypeScript 模块目录。1.2.1 版共 67 项本地自动化测试，持久化相关测试使用内存模拟。

## 工程与数据

| 路径 | 内容 |
| --- | --- |
| `entry/src/main/ets/pages` | 首页、分类、详情、烹饪、收藏、采购清单和设置等页面 |
| `entry/src/main/ets/model` | 检索、食材匹配、用量换算和本地存储 |
| `entry/src/main/ets/data` | 菜谱和分类标签 |
| `entry/src/main/resources/rawfile` | 离线菜谱图片 |
| `scripts` | 菜谱导入、配方修订、封面选择与回归测试 |

菜谱数据整理自 [HowToCook 1.6.0](https://github.com/Anduin2017/HowToCook/tree/1.6.0)，上游项目采用 [Unlicense](https://github.com/Anduin2017/HowToCook/blob/1.6.0/LICENSE)。仓库已包含运行所需数据。仅在重新导入菜谱时，才需将上游源码解压到 `HowToCook-1.6.0/`，保留现有菜谱和封面，运行 `node scripts/md2json.mjs`。导入后检查图片元数据和数据变更，再运行测试。

## 结题材料

[第 66 组结题报告](report/3末期/第66组结题报告.docx) · [答辩演示文稿](report/3末期/第66组结题汇报.pptx)

报告与演示中的界面截图来自 Mate 90 Pro 模拟器，系统版本为 HarmonyOS 7.0.0.107。

[GitHub 仓库](https://github.com/Bigarade-V/StudentCook) · [GitCode 仓库](https://gitcode.com/Bigarade_V/StudentCook)
