# 搬栗鼠 AcornHop 鸿蒙原生版

基于 ArkTS、ArkUI 与 Stage 模型的 搬栗鼠 AcornHop 鸿蒙原生客户端，面向 HarmonyOS 6.0.2（API 22）及以上的直板手机、折叠屏与平板大屏。

## 实机引擎预览（HarmonyOS 6.0.2 Previewer）

| 登录页（[深色预览](docs/preview-login-phone-dark.jpg)） | 首次传输（320 vp） | 直板手机（浅色） | 直板手机（深色） |
| --- | --- | --- | --- |
| <img src="docs/preview-login-phone.jpg" width="200" alt="登录页"> | <img src="docs/preview-empty-phone.jpg" width="200" alt="首次传输"> | <img src="docs/preview-phone-light.jpg" width="200" alt="直板手机浅色"> | <img src="docs/preview-phone-dark.jpg" width="200" alt="直板手机深色"> |

| 折叠屏展开双栏（760×800 vp） | 平板大屏三栏（1180×820 vp，浅色） | 平板大屏三栏（1180×820 vp，深色） |
| --- | --- | --- |
| <img src="docs/preview-fold-unfolded.jpg" width="260" alt="折叠屏展开双栏"> | <img src="docs/preview-tablet-light.jpg" width="320" alt="平板大屏浅色"> | <img src="docs/preview-tablet-dark.jpg" width="320" alt="平板大屏深色"> |

| 笔记列表（直板） | 笔记全文搜索（直板） | 笔记双栏（折叠屏） | 笔记三栏（平板浅色 / 深色） |
| --- | --- | --- | --- |
| <img src="docs/preview-notes-phone.jpg" width="160" alt="笔记列表"> | <img src="docs/preview-notes-search-phone.jpg" width="160" alt="笔记全文搜索"> | <img src="docs/preview-notes-fold.jpg" width="220" alt="折叠屏笔记双栏"> | <img src="docs/preview-notes-tablet.jpg" width="240" alt="平板笔记浅色"><br><img src="docs/preview-notes-tablet-dark.jpg" width="240" alt="平板笔记深色"> |

> 以上截图由 HarmonyOS 6.0.2 原生 `Previewer` 在临时隔离目录注入示例数据渲染生成（运行 `node apps/harmony/scripts/preview.mjs` 可复现），正式安装包不含任何示例数据。

## 功能对齐清单

- **认证与连接**：支持服务器地址配置（默认 `https://acornhop.aimo.plus`）、邮箱密码登录与注册、华为 ScanKit 扫码登录（解析 `/api/auth/qr-login?data=...`）、Asset Store Kit 凭据持久化、单飞 401 自动刷新令牌与退出登录。
- **实时同步**：纯 ArkTS 实现的 Engine.IO v4 / Socket.IO v4 客户端（与服务端 `socket.io@4.8.3` 互通），支持 `device:register`、`device:heartbeat`、`transfer:new` 增量入列与顶部提示、`transfer:progress`、`device:list`、在线状态指示与断线退避重连。
- **文本与文件传输**：
  - 文本发送（`<= 10KB` 走内联 DB；超长文本自动转为 `.txt` 走 S3 上传）、系统剪贴板粘贴（原生 `PasteButton` 安全控件）。
  - 多文件选择（`DocumentViewPicker`）、相册多图（`PhotoViewPicker`）、相机拍照（`cameraPicker`）、系统分享接收（`ohos.want.action.sendData` / `sendMultipleData`）。
  - 分片流式读取上传至 S3 预签名 URL（真实 ETag 回报、单片最多 3 次重试、进度/速度/ETA 展示、取消并清理会话）。
  - 首页底部可直接选择文件、相册、拍照、粘贴。右上角「下载」打开下载列表，返回时保留传输列表与文字草稿。
  - 传输列表、详情、上传进度和下载列表使用同一套[文件类型图标](docs/file-icons.jpg)。图片优先显示缩略图，下载状态显示在文件名下方。
  - 「全部 / 文件 / 文本」筛选、顶部「加载更多」历史分页、下拉刷新、左滑删除、长文本展开/收起、一键复制、外链复制、图片缩略图缓存、新传输悬浮提示条与一键回底。
- **预览、二维码与下载管理**：文本/原图/文件预览、原生 `QRCode` 下载二维码、ShareKit 系统分享、外链复制、删除；下载列表支持流式落盘进度、PreviewKit 系统预览、`DocumentViewPicker.save` 另存到文件管理、分享、重试、单项移除与清除已完成。
- **笔记**
  - 搜索框位于笔记列表顶部。详情页使用嵌入编辑器的工具栏，点返回或用系统返回手势都回到列表，保留搜索词。
  - 笔记列表、新建、左滑删除、300ms 防抖服务端全文搜索与摘要跳转、原生 ArkWeb 协同编辑器（`/#/notes/embed/:id`，支持高亮定位与令牌刷新自动重载）。
- **个人设置与外观**：头像上传（10MB 限制、预签名 PUT + 确认）与移除、昵称修改、邮箱与连接状态查看、设备列表、浅色/深色/跟随系统主题切换（浅色登录页使用薄荷绿，深色界面使用中性黑灰，品牌文字保留栗橙色）。

## 多端自适应与折叠屏适配

入口 `EntryAbility` 监听 `windowRectChange`、`avoidAreaChange`、`foldStatusChange`、`foldDisplayModeChange`，将系统安全区与物理折痕投影到内容区 `vp`：

- **直板手机 / 折叠屏外屏（`< 600vp`）** 使用单栏主视图，抽屉可切换文件传输、笔记和设置。点记录可打开底部预览弹层。
- **折叠屏展开 / 竖屏平板（`600vp – 839vp`）** 在左侧保留 68vp 导航栏，传输列表与预览面板并排，笔记列表与协同编辑器并排。检测到有效竖向折痕时，分栏中缝自动对齐物理折痕并留白避让。
- **平板横屏大屏（`>= 840vp`）**：经典三栏布局（228vp 常驻侧边栏 + 主列表 + 实时详情/编辑器面板），同时兼容竖向折痕避让。
- **半折叠悬停态（横向折痕）**：上半屏展示传输列表，下半屏展示筛选与输入发送区，完整避开横向折痕。
- 折叠展开、旋转、分屏切换窗口尺寸时，保留当前分区、选中项、输入框草稿、搜索词与正在编辑的笔记 ID。

## 本地构建与测试

```bash
# 运行纯逻辑单测与 Socket.IO v4 实机协议互通测试
node --test apps/harmony/tests/*.test.mjs

# 构建 Debug HAP（自动检测 ~/harmony-cli-6/command-line-tools 或 DevEco Studio）
bash apps/harmony/scripts/build.sh

# 构建 Release HAP
BUILD_MODE=release bash apps/harmony/scripts/build.sh
```

未签名 HAP 输出位于 `apps/harmony/entry/build/default/outputs/default/entry-default-unsigned.hap`。
