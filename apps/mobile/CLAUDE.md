# Mobile App - Claude Code 指南

## 核心规则（不可违背）

### 1. Service 注册规则

**所有 Service 都是全局单例**，在应用入口统一注册：

| 类型         | 注册方式     | 位置              |
| ------------ | ------------ | ----------------- |
| 所有 Service | `register()` | `app/_layout.tsx` |

```typescript
// ✅ 正确：在 _layout.tsx 全局注册
register(ApiService);
register(AuthService);
register(ThemeService);
register(SocketService);
register(HomeService);

// ✅ 页面组件直接使用 observer，不需要 bindServices
export default observer(HomeContentInner);

// ❌ 错误：不要在页面级别使用 bindServices
// 这会创建新的容器，导致 Service 实例不一致
export default bindServices(HomeContent, [HomeService]);
```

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
};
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

### 5. Service 之间访问依赖

所有 Service 都是全局单例，通过 `resolve()` 获取其他 Service：

```typescript
export class HomeService extends Service {
  // ✅ 正确：getter 延迟解析
  get apiService() {
    return this.resolve(ApiService);
  }

  get socketService() {
    return this.resolve(SocketService);
  }

  async loadData() {
    // 直接使用 resolve 的 Service
    const data = await this.apiService.get('/api/data');
  }
}
```

**核心原则**：所有页面共享同一个全局 Service 实例，状态在任何地方修改都会同步更新。

### 7. Toast 规范

**必须使用全局 Toast**，禁止在组件内部创建局部 Toast 状态：

```typescript
// ✅ 正确：使用全局 showToast
import { showToast } from '../components/toast';

const handleCopy = async () => {
  await Clipboard.setStringAsync(url);
  showToast('Link copied');
};

// ❌ 错误：组件内部维护 toast 状态
const [toastMessage, setToastMessage] = useState<string | null>(null);
const showToast = (msg: string) => {
  setToastMessage(msg);
  setTimeout(() => setToastMessage(null), 2000);
};
```

**原因**：

- 全局 Toast 使用 Modal 渲染，可以正确显示在所有其他 Modal 之上
- 局部 Toast 在 Modal 内部会被遮罩层覆盖
- 统一管理，避免重复代码

**使用位置**：

- `app/_layout.tsx` 中渲染 `<ToastInner />`
- 其他地方只导入 `showToast` 函数调用

### 6. API 类型定义

`ApiService` 已自动提取 `data` 包装层，类型写真实结构：

```typescript
// ✅ 正确：类型是真实数据结构
const { transfers } = await this.apiService.get<{ transfers: TransferSession[] }>('/api/transfers');

// ❌ 错误：类型包含 data 包装（已由 ApiService 处理）
const { transfers } = await this.apiService.get<{ data: { transfers: [...] } }>(...);
```

## 目录结构

```
app/
├── _layout.tsx            # 应用入口（register 所有 Service）
├── (auth)/                # 认证相关页面
└── (main)/                # 主页面
src/
├── services/              # 全局 Service（在 _layout.tsx 注册）
├── components/            # 通用组件（使用 useService + observer）
└── theme/                 # 主题配置
```

## Design System

用搬栗鼠 AcornHop 的松鼠和橡果作为品牌标识。导航使用小尺寸图标，登录和空白页可以展示完整插画。传输列表保留文件类型图标和图片缩略图，避免插画干扰操作。多端图标统一从仓库根目录的 `assets/generate-icon.sh` 生成。

### 图标规范

使用 `@expo/vector-icons` 的 `Ionicons`，**禁止使用 emoji 作为图标**：

```typescript
import { Ionicons } from '@expo/vector-icons';

// ✅ 正确
<Ionicons name="attach" size={22} color={colors.textPrimary} />
<Ionicons name="send" size={18} color={colors.accent} />
<Ionicons name={themeService.isDark ? 'sunny' : 'moon-outline'} size={20} color={colors.textPrimary} />

// ❌ 错误：使用 emoji 作为图标
<Text style={styles.icon}>📎</Text>
<Text>🔍</Text>
```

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

## Troubleshooting

### iOS 模拟器启动失败 (Invalid device)

**症状**：

```
Error: xcrun simctl boot <UDID> exited with non-zero code: 148
Invalid device or device pair: <UDID>
```

**原因**：`~/Library/Developer/CoreSimulator/Devices/device_set.plist` 中注册了已删除的模拟器。

**修复步骤**：

1. 查看 plist 内容：

   ```bash
   plutil -p ~/Library/Developer/CoreSimulator/Devices/device_set.plist
   ```

2. 删除失效的模拟器条目：

   ```bash
   # 例如删除 iOS-17-5 下的 iPhone-SE-3rd-generation
   /usr/libexec/PlistBuddy -c "Delete :DefaultDevices:com.apple.CoreSimulator.SimRuntime.iOS-17-5:com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation" ~/Library/Developer/CoreSimulator/Devices/device_set.plist
   ```

3. 重启 Expo 开发服务器：
   ```bash
   pnpm --filter @zen-send/mobile dev
   ```
