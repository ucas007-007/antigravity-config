# Antigravity 个人配置与习惯同步仓库

本仓库用于跨设备长期同步 Antigravity 的个人习惯规则（`rules/`）、自建技能（`skills/`）与中文提示词插件（`plugins/antigravity-zh-prompt/`）。

---

## 一、当前电脑首次上传到 GitHub（只需做一次）

1. 打开浏览器，登录 GitHub，新建一个 **Private（私有）** 空仓库（例如命名为 `antigravity-config`，**不要**勾选初始化 README / `.gitignore`）。
2. 连好 VPN。
3. 双击桌面快捷方式 **`同步反重力习惯到GitHub`**。
4. 按提示粘贴刚才新建的仓库 HTTPS 地址（如 `https://github.com/你的用户名/antigravity-config.git`），回车后按弹出的 GitHub 登录框完成一次浏览器授权即可。

---

## 二、办公室电脑迁移步骤（3 分钟完成）

1. 在办公室电脑安装好 Antigravity 并登录账号，连接 VPN。
2. 找一个非系统盘目录（如 `D:\Tools\` 或 `E:\Tools\`），克隆本仓库：
   ```powershell
   git clone https://github.com/你的用户名/antigravity-config.git E:\Tools\AntigravityConfig
   ```
   > 若办公室电脑没有 E 盘，可克隆到 `D:\Tools\AntigravityConfig`，脚本会自动识别所在路径；并建议顺手把 `rules/file-and-install-preferences.md` 中的盘符偏好改为兼顾两台电脑的描述。
3. 进入 `scripts` 文件夹，双击运行 **`setup_machine.bat`**。
   - 它会自动备份办公室电脑原有的同名目录（如有），建立目录联接，并在桌面生成 **`Antigravity (同步启动)`** 与 **`同步反重力习惯到GitHub`** 两个快捷方式。
4. 打开 Antigravity，手动对齐以下两类本机设置（不适合跨机直接覆盖）：
   - **插件**：在 Customizations 中启用 `antigravity-zh-prompt`，并按需从 Marketplace 安装官方插件（原机安装清单如下）：
     - 科研类：`Scientific Literature`、`Chemistry`、`Genomics`、`Structural Biology`、`Science Overview`
     - Google Workspace：`Google Docs`、`Google Sheets`、`Google Slides`
   - **常用界面与权限偏好对照**：
     - 权限预设：`Turbo`
     - 命令自动执行：`Eager`
     - 工作区外文件访问：`Allow`
     - 终端沙箱（Terminal Sandbox）：`关闭`
     - 字号：`16`
     - 语音：`Cleo`（语速 `1.5x`，开启特殊事件提示音）
     - 内置 Swarm：`开启`
     - Remote Control：`开启`（保留新机自动生成的主机名即可）

---

## 三、日常使用方式

- **每次启动（无需担心没连 VPN 卡死）**：
  - 连好 VPN 后双击桌面的 **`Antigravity (同步启动)`**，会自动在最多 8 秒内从 GitHub 拉取最新配置并打开 Antigravity。
  - 若某次忘了连 VPN，8 秒超时后会自动跳过同步并直接打开 Antigravity，不会卡住或报错。
- **修改习惯或新增 Skill 后**：
  - 在任何一台电脑修改了 `rules/` 下的规则或通过 `/learn` 沉淀了新 Skill 后，连好 VPN 双击桌面 **`同步反重力习惯到GitHub`**，即可一键提交并推送到 GitHub。
