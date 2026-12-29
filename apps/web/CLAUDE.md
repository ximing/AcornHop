# Web App - Claude Code 指南

## 核心规则（不可违背）

### 1. Service 注册规则

| 类型           | 注册方式         | 位置       |
| -------------- | ---------------- | ---------- |
| 全局 Service   | `register()`     | `main.tsx` |
| 页面级 Service | `bindServices()` | 组件导出处 |

```typescript
// ✅ 全局 Service - main.tsx
register(ApiService);
register(HomeService);
register(ToastService);

// ✅ 页面 Service - 组件导出
export default bindServices(LoginContent, [LoginService]);
```

**注意**：`HomeService` 是全局 Service，在 `main.tsx` 中注册，因为 Search/Downloads 等多个页面需要访问它。

### 2. 响应式规则

组件必须用 `observer` 包裹才能响应状态变化：

```typescript
// ✅ 正确
const Component = observer(() => {
  return <div>{service.count}</div>;
});

// ❌ 错误：忘记 observer，不会响应变化
const Component = () => {
  return <div>{service.count}</div>;
}
```

### 3. 不可解构 Observable

```typescript
// ❌ 错误：解构破坏响应式
const { count } = service;

// ✅ 正确：直接访问
service.count;
```

### 4. resolve() 必须用 Getter

```typescript
// ❌ 错误：直接赋值
private apiService = this.resolve(ApiService);

// ✅ 正确：getter 延迟解析
get apiService() {
  return this.resolve(ApiService);
}
```

### 5. Service 访问模式

全局 Service 通过 `useService()` 直接访问，`resolve()` 获取其他 Service：

```typescript
// 组件中使用全局 Service
const homeService = useService(HomeService);
const apiService = useService(ApiService);

// Service 中通过 resolve 访问其他 Service
export class HomeService extends Service {
  get apiService() {
    return this.resolve(ApiService);
  }
}
```

### 6. API 类型定义

`ApiService` 已自动提取 `data` 包装层，类型写真实结构：

```typescript
// ✅ 正确：类型是真实数据结构
const { transfers } = await this.apiService.get<{ transfers: TransferSession[] }>('/api/transfers');

// ❌ 错误：类型包含 data 包装（已由 ApiService 处理）
const { transfers } = await this.apiService.get<{ data: { transfers: [...] } }>(...);
```

## Web-Specific

- **Tailwind CSS v4**: Uses `@tailwindcss/postcss` plugin with PostCSS
- **Theme Tokens**: Design tokens in `src/theme/tokens.ts` are applied as CSS variables on `:root`
- **Dark Mode**: Controlled via `dark` class on `<html>` element
- **@rabjs/react**: Service-based state management using observer/view patterns with dependency injection
- **Web build output**: `apps/server/public/` (served by Express in production)
- **Layout** 由 `AppLayout` 管理。宽屏显示可折叠侧栏，窄屏通过顶部菜单打开导航抽屉。

## 目录结构

```
src/
├── services/              # 全局 Service，在 main.tsx 注册
├── pages/
│   ├── home/              # 文件与文字发送、拖放、传输视图和全局 HomeService
│   ├── notes/             # 笔记目录和编辑器
│   ├── search/            # 兼容旧搜索地址，复用传输页
│   ├── settings/          # 账户、设备、外观和桌面快捷键
│   └── login/             # 登录与统一账号回跳
└── components/
    ├── app-layout/        # 页面容器、连接与共享样式
    ├── nav-content/       # 侧栏和抽屉共用的导航、最近笔记、用户入口
    ├── header/            # 搜索、连接状态、传输任务
    ├── text-input-bar/    # 选择文件或文件夹、发送文字
    ├── transfer-list/     # 虚拟列表、排序、分页与多选
    ├── transfer-item/     # 文件类型、来源、上传进度和行操作
    ├── task-panel/        # 当前会话的上传任务与下载请求
    ├── preview-modal/     # 文字、图片、PDF 和影音预览
    └── toast/             # 通知与确认弹窗
```

## 页面布局模式

- 宽度达到 768px 时显示侧栏。传输区通过 `feed` 容器查询决定列宽、可见列和发送区的排列方式，侧栏折叠后按可用宽度重新排版。
- 传输页内按 `/` 聚焦搜索。类型、时间、名称和文字内容在已载入的记录中筛选。保留“加载更早的记录”入口，查询和排序不能更改服务保存的分页顺序。
- 按住 Shift 连选。批量下载跳过纯文字消息，批量复制读取文字内容。浏览器无法确认另存结果，任务面板只显示“已请求下载”。
- 文字框按 Enter 换行，⌘/Ctrl + Enter 发送。文件夹按文件逐项上传。草稿和任务记录只保存在当前页面会话中。
- ⌘/Ctrl + K 搜索笔记。导航与设置页签使用路由链接，保留浏览器前进、后退和新标签页行为。

## Design System

用搬栗鼠 AcornHop 的松鼠和橡果作为品牌标识。导航使用小尺寸图标，登录和空白页可以展示完整插画。传输列表保留文件类型图标和图片缩略图，避免插画干扰操作。多端图标统一从仓库根目录的 `assets/generate-icon.sh` 生成。

### 颜色

以 `src/theme/tokens.ts` 为准。浅色登录用薄荷绿按钮搭配深色字，链接单独配色。深色模式采用中性黑灰，保留栗橙色品牌文字和状态色。

| 用途 | 浅色 | 深色 |
| --- | --- | --- |
| 页面 | `#F8F7F2` | `#101010` |
| 登录页 | `#F2FCF7` | `#101010` |
| 登录主按钮 | `#A4EECB` | `#EAEAEA` |
| 登录主按钮文字 | `#152D24` | `#161616` |
| 卡片 | `#FFFFFF` | `#1C1C1C` |
| 正文 | `#20372F` | `#F5F5F5` |
| 次要文字 | `#536B60` | `#C2C2C2` |
| 操作强调 | `#17634F` | `#EAEAEA` |
| 品牌点缀 | `#AB471C` | `#FFAE73` |

### 图标

使用 `lucide-react` 图标库，与 Mobile 的 Ionicons 保持视觉一致：

| Mobile (Ionicons) | Web (lucide-react) |
| ----------------- | ------------------ |
| menu              | Menu               |
| search            | Search             |
| chevron-back      | ChevronLeft        |
| folder-outline    | FolderOpen         |
| image-outline     | Image              |
| clipboard-outline | Clipboard          |
| send              | ArrowUp / Send     |
| create-outline    | PenLine            |
| document-outline  | FileText           |
| copy-outline      | Copy               |
| download-outline  | Download           |
| link-outline      | Link               |
| trash-outline     | Trash2             |
