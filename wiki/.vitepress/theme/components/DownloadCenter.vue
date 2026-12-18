<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { useData, withBase } from 'vitepress'
import {
  data as release,
  type PlatformAssetKey,
  type ReleaseAsset,
} from '../../data/release.data'

type PlatformId = 'windows' | 'macos' | 'linux' | 'android' | 'ios'

interface DownloadAction {
  key: PlatformAssetKey
  label: string
  sublabel?: string
}

interface PlatformCardCopy {
  id: PlatformId
  group: 'desktop' | 'mobile'
  name: string
  badge?: string
  requirement: string
  summary: string
  hint: string
  actions: DownloadAction[]
}

interface InstallGuideItem {
  id: string
  title: string
  paragraphs: string[]
  command?: string
}

interface PageCopy {
  eyebrow: string
  title: string
  subtitle: string
  latestLabel: string
  publishedPrefix: string
  changelogLink: string
  allReleasesLink: string
  fallbackVersionNote: string
  backendBannerTitle: string
  backendBannerBody: string
  backendBannerLink: string
  currentDeviceBadge: string
  desktopHeading: string
  desktopNote: string
  mobileHeading: string
  mobileNote: string
  downloadFallbackLabel: string
  sha256Label: string
  installHeading: string
  installSubtitle: string
  extrasHeading: string
  dockerTitle: string
  dockerDesc: string
  dockerNote: string
  dockerCopy: string
  dockerCopied: string
  dockerGuideLink: string
  offlineWikiTitle: string
  offlineWikiDesc: string
  offlineWikiNote: string
  offlineWikiAction: string
  platforms: PlatformCardCopy[]
  installGuides: InstallGuideItem[]
}

const DOCKER_IMAGE = 'ghcr.io/tinypinglite/sakuramediabe:latest'
const OFFLINE_WIKI_PATH = '/downloads/sakuramedia-wiki.zip'

const copyMap: Record<string, PageCopy> = {
  'zh-CN': {
    eyebrow: '客户端与部署资源',
    title: '下载 SakuraMedia',
    subtitle: 'Windows、macOS、Linux、Android、iOS 五端原生客户端，以及服务端镜像与离线文档包。',
    latestLabel: '最新正式版',
    publishedPrefix: '发布于',
    changelogLink: '更新日志',
    allReleasesLink: '历史版本与测试版',
    fallbackVersionNote: '当前未拉取到版本快照，点击下方按钮将前往 GitHub Releases 获取最新版。',
    backendBannerTitle: '客户端需要连接自建后端使用',
    backendBannerBody:
      'SakuraMedia 是私有媒体库工作台，客户端不能脱离后端单独运行。建议首次配置使用桌面端，并保持前后端为同一大版本。',
    backendBannerLink: '10 分钟部署后端 →',
    currentDeviceBadge: '当前设备',
    desktopHeading: '桌面端',
    desktopNote: '适合首次初始化配置、批量导入整理、选种策略调试与时间轴精修切片。',
    mobileHeading: '移动端',
    mobileNote: '适合随时浏览片库、追更女优新作、沉浸观影与局域网投屏。',
    downloadFallbackLabel: '前往 Releases 下载',
    sha256Label: 'SHA-256',
    installHeading: '首次安装注意事项',
    installSubtitle: '个人开源项目未购买商业代码签名证书，部分系统首次运行会弹出安全提示，按下方步骤放行即可。',
    extrasHeading: '服务端镜像与离线文档',
    dockerTitle: '后端服务（Docker 镜像）',
    dockerDesc: '在 NAS、迷你主机或 Linux 服务器上通过 Docker Compose 运行，官方镜像已内置本地存储与核心元数据源。',
    dockerNote: '包含 PostgreSQL 编排、目录硬链接规划与可选以图搜图向量服务配置。镜像同时在后端端口内置网页版（不建议使用，未经测试不保证任何功能可用性，请优先下载上方对应平台客户端）。',
    dockerCopy: '复制镜像名',
    dockerCopied: '已复制',
    dockerGuideLink: '查看完整部署指南 →',
    offlineWikiTitle: '离线 Wiki 文档包',
    offlineWikiDesc: '包含中英双语全站文档与截图的单文件压缩包，每次文档更新自动打包生成。',
    offlineWikiNote: '适合无网络环境查阅，或直接发给 AI 助手辅助排查部署与配置问题。',
    offlineWikiAction: '下载 sakuramedia-wiki.zip',
    platforms: [
      {
        id: 'windows',
        group: 'desktop',
        name: 'Windows',
        requirement: 'Windows 10 / 11 · 64 位 (x64)',
        summary: '标准安装向导，开箱内置硬件解码播放能力。',
        hint: '未购买商业签名，弹出 SmartScreen 时点「更多信息 → 仍要运行」。',
        actions: [{ key: 'windows', label: '下载安装程序', sublabel: 'x64 .exe' }],
      },
      {
        id: 'macos',
        group: 'desktop',
        name: 'macOS',
        requirement: 'macOS 12.0 及以上',
        summary: '按芯片架构提供独立 DMG，拖入「应用程序」即可使用。',
        hint: '采用固定自签名证书（未公证），首次需在「隐私与安全性」放行；后续升级不再重复申请本地网络权限。',
        actions: [
          { key: 'macosArm64', label: 'Apple Silicon', sublabel: 'M 系列 · arm64 .dmg' },
          { key: 'macosX64', label: 'Intel 芯片', sublabel: 'x86_64 .dmg' },
        ],
      },
      {
        id: 'linux',
        group: 'desktop',
        name: 'Linux',
        badge: 'Beta',
        requirement: 'x86_64 · 需已安装 Flatpak',
        summary: 'Flatpak 独立捆绑包，已打包 libmpv 播放依赖。',
        hint: '暂不支持内嵌网页登录，配置 115 / 光鸭网盘库时请使用手动凭据登录。',
        actions: [{ key: 'linux', label: '下载 Flatpak 包', sublabel: 'x86_64 .flatpak' }],
      },
      {
        id: 'android',
        group: 'mobile',
        name: 'Android',
        requirement: '64 位 ARM 设备 (arm64-v8a)',
        summary: '已签名正式版 APK，直接安装并支持覆盖升级。',
        hint: '为控制安装包体积仅构建 arm64-v8a 架构，老旧 32 位设备暂不支持。',
        actions: [{ key: 'android', label: '下载 APK 安装包', sublabel: 'arm64-v8a .apk' }],
      },
      {
        id: 'ios',
        group: 'mobile',
        name: 'iOS',
        requirement: 'iOS 15.0 及以上 · 侧载安装',
        summary: '已做预签名的 SideStore-ready IPA，适合原生移动端观影。',
        hint: '未上架 App Store，请通过 SideStore、AltStore 或自签工具安装。',
        actions: [{ key: 'ios', label: '下载 IPA 安装包', sublabel: 'SideStore-ready .ipa' }],
      },
    ],
    installGuides: [
      {
        id: 'windows',
        title: 'Windows 弹出「Windows 已保护你的电脑」怎么办？',
        paragraphs: [
          '安装包未购买商业 EV 代码签名证书，Microsoft Defender SmartScreen 首次遇到新版本时会拦截提示。',
          '在弹窗中点击「更多信息」，再点击底部出现的「仍要运行」即可继续安装。如对文件完整性有疑虑，可核对同目录的 .sha256 文件。',
        ],
      },
      {
        id: 'macos',
        title: 'macOS 提示「无法验证开发者」或阻止打开怎么放行？',
        paragraphs: [
          'macOS 安装包使用固定自签名证书签名（未经 Apple 公证），首次打开会被 Gatekeeper 拦截。',
          '将应用拖入「应用程序」后，先尝试双击打开一次，再打开「系统设置 → 隐私与安全性」，滑到底部点击「仍要打开」并输入密码确认。因为证书身份固定，后续覆盖升级无需重新授权本地网络权限。',
        ],
      },
      {
        id: 'linux',
        title: 'Linux Flatpak 怎么安装和启动？',
        paragraphs: [
          '请先确保系统已安装 Flatpak 并添加 Flathub 源（用于自动拉取 org.freedesktop.Platform 运行时），随后在下载目录执行：',
        ],
        command:
          'flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo\nflatpak install --user ./sakuramedia-linux-*.flatpak\nflatpak run com.example.sakuramedia',
      },
      {
        id: 'ios',
        title: 'iOS 如何使用 SideStore / AltStore 安装 IPA？',
        paragraphs: [
          '发布的 IPA 已对主程序与内嵌动态库完成 ad-hoc 预签名（SideStore-ready），可直接导入 SideStore、AltStore 或你常用的企业/个人证书签名工具进行安装。',
          '使用免费个人 Apple ID 侧载时，SideStore / AltStore 需要每 7 天在局域网或内置 VPN 下刷新一次签名。',
        ],
      },
    ],
  },
  root: {
    eyebrow: 'Clients & Distribution',
    title: 'Download SakuraMedia',
    subtitle:
      'Native clients for Windows, macOS, Linux, Android, and iOS, plus the Docker backend image and offline documentation.',
    latestLabel: 'Latest release',
    publishedPrefix: 'Released',
    changelogLink: 'Release notes',
    allReleasesLink: 'All versions & betas',
    fallbackVersionNote:
      'Release snapshot unavailable during this build. Use the buttons below to download from GitHub Releases.',
    backendBannerTitle: 'Requires a self-hosted SakuraMedia backend',
    backendBannerBody:
      'Clients cannot run standalone without your Docker backend. Start initial setup on desktop and keep client and backend on the same major version.',
    backendBannerLink: '10-Minute Backend Setup →',
    currentDeviceBadge: 'This device',
    desktopHeading: 'Desktop',
    desktopNote:
      'Best for initial setup, bulk media imports, selection policy tuning, and timeline clip editing.',
    mobileHeading: 'Mobile',
    mobileNote:
      'Built for browsing your library, following actor releases, native playback, and casting on the go.',
    downloadFallbackLabel: 'Open GitHub Releases',
    sha256Label: 'SHA-256',
    installHeading: 'First-Time Installation Notes',
    installSubtitle:
      'As an independent open-source project without commercial code-signing certificates, some operating systems prompt on first launch.',
    extrasHeading: 'Backend Image & Offline Docs',
    dockerTitle: 'Backend Server (Docker Image)',
    dockerDesc:
      'Run via Docker Compose on a NAS, mini PC, or Linux server. Local storage and built-in metadata plugins are ready out of the box.',
    dockerNote:
      'Includes PostgreSQL orchestration, same-disk hardlink directory layout, and optional visual search containers. The image also bundles a Web edition on the backend port (not recommended, untested with no guarantee of feature availability—please install a native client above).',
    dockerCopy: 'Copy image',
    dockerCopied: 'Copied',
    dockerGuideLink: 'Read full setup guide →',
    offlineWikiTitle: 'Offline Wiki Archive',
    offlineWikiDesc:
      'A single ZIP bundle with both English and Simplified Chinese Markdown docs and images, rebuilt automatically on every docs update.',
    offlineWikiNote:
      'Handy for offline reading or attaching directly to an AI assistant for configuration troubleshooting.',
    offlineWikiAction: 'Download sakuramedia-wiki.zip',
    platforms: [
      {
        id: 'windows',
        group: 'desktop',
        name: 'Windows',
        requirement: 'Windows 10 / 11 · 64-bit (x64)',
        summary: 'Standard desktop installer with built-in hardware-accelerated playback.',
        hint: 'Unsigned build: if SmartScreen warns you, choose More info → Run anyway.',
        actions: [{ key: 'windows', label: 'Download Installer', sublabel: 'x64 .exe' }],
      },
      {
        id: 'macos',
        group: 'desktop',
        name: 'macOS',
        requirement: 'macOS 12.0 or later',
        summary: 'Dedicated DMG per architecture—drag into Applications to install.',
        hint: 'Signed with a fixed self-signed certificate (not notarized). Allow once in Privacy & Security; future updates keep local network permissions.',
        actions: [
          { key: 'macosArm64', label: 'Apple Silicon', sublabel: 'M-series · arm64 .dmg' },
          { key: 'macosX64', label: 'Intel Mac', sublabel: 'x86_64 .dmg' },
        ],
      },
      {
        id: 'linux',
        group: 'desktop',
        name: 'Linux',
        badge: 'Beta',
        requirement: 'x86_64 · Requires Flatpak',
        summary: 'Self-contained Flatpak bundle with libmpv packaged inside.',
        hint: 'Embedded web login is not yet supported—use manual credentials for cloud drive libraries.',
        actions: [{ key: 'linux', label: 'Download Flatpak', sublabel: 'x86_64 .flatpak' }],
      },
      {
        id: 'android',
        group: 'mobile',
        name: 'Android',
        requirement: '64-bit ARM devices (arm64-v8a)',
        summary: 'Release-signed APK for direct installation and in-place upgrades.',
        hint: 'Built for arm64-v8a only to keep package size compact; older 32-bit devices are not supported.',
        actions: [{ key: 'android', label: 'Download APK', sublabel: 'arm64-v8a .apk' }],
      },
      {
        id: 'ios',
        group: 'mobile',
        name: 'iOS',
        requirement: 'iOS 15.0 or later · Sideload',
        summary: 'Pre-signed SideStore-ready IPA for native mobile playback.',
        hint: 'Not listed on the App Store—sideload via SideStore, AltStore, or your own signing tool.',
        actions: [{ key: 'ios', label: 'Download IPA', sublabel: 'SideStore-ready .ipa' }],
      },
    ],
    installGuides: [
      {
        id: 'windows',
        title: 'Windows shows "Windows protected your PC"',
        paragraphs: [
          'The installer does not carry a commercial EV code-signing certificate, so Microsoft Defender SmartScreen may warn on new releases.',
          'Select "More info" and then "Run anyway" to proceed. You can also verify the installer hash against the matching .sha256 file.',
        ],
      },
      {
        id: 'macos',
        title: 'macOS blocks the app as from an unidentified developer',
        paragraphs: [
          'macOS builds use a fixed self-signed certificate without Apple notarization, so Gatekeeper will block the very first launch.',
          'Drag the app into Applications, try opening it once, then go to System Settings → Privacy & Security and click "Open Anyway". Because the signing identity stays consistent across releases, macOS retains local network permissions when you upgrade.',
        ],
      },
      {
        id: 'linux',
        title: 'How to install and launch the Linux Flatpak',
        paragraphs: [
          'Make sure Flatpak is installed and Flathub is configured (for the org.freedesktop.Platform runtime), then run:',
        ],
        command:
          'flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo\nflatpak install --user ./sakuramedia-linux-*.flatpak\nflatpak run com.example.sakuramedia',
      },
      {
        id: 'ios',
        title: 'How to sideload the iOS IPA with SideStore or AltStore',
        paragraphs: [
          'The IPA is ad-hoc pre-signed (SideStore-ready) across the app bundle and embedded frameworks, ready to import into SideStore, AltStore, or your preferred signing tool.',
          'With a free personal Apple ID, refresh the signature every 7 days inside SideStore or AltStore.',
        ],
      },
    ],
  },
}

const { localeIndex } = useData()

const text = computed(() => copyMap[localeIndex.value] ?? copyMap.root)
const isEnglish = computed(() => localeIndex.value === 'root')

const quickStartLink = computed(() =>
  withBase(isEnglish.value ? '/guide/quick-start' : '/zh-CN/guide/quick-start'),
)

const offlineWikiUrl = computed(() => withBase(OFFLINE_WIKI_PATH))

const desktopPlatforms = computed(() =>
  text.value.platforms.filter((item) => item.group === 'desktop'),
)

const mobilePlatforms = computed(() =>
  text.value.platforms.filter((item) => item.group === 'mobile'),
)

const publishedDate = computed(() => {
  if (!release.publishedAt) return null
  const date = new Date(release.publishedAt)
  if (Number.isNaN(date.getTime())) return null
  const year = date.getUTCFullYear()
  const month = String(date.getUTCMonth() + 1).padStart(2, '0')
  const day = String(date.getUTCDate()).padStart(2, '0')
  return `${year}-${month}-${day}`
})

const detectedPlatform = ref<PlatformId | null>(null)
const copiedDocker = ref(false)
let copyResetTimer: ReturnType<typeof setTimeout> | null = null

function detectClientPlatform(): PlatformId | null {
  if (typeof navigator === 'undefined') return null
  const nav = navigator as Navigator & { userAgentData?: { platform?: string } }
  const ua = (nav.userAgent || '').toLowerCase()
  const platform = (nav.userAgentData?.platform || nav.platform || '').toLowerCase()

  if (ua.includes('android')) return 'android'
  if (
    /iphone|ipad|ipod/.test(ua) ||
    (platform === 'macintel' && (nav.maxTouchPoints ?? 0) > 1)
  ) {
    return 'ios'
  }
  if (platform.includes('win') || ua.includes('windows')) return 'windows'
  if (platform.includes('mac') || ua.includes('mac os')) return 'macos'
  if (platform.includes('linux') || ua.includes('linux')) return 'linux'
  return null
}

function getAsset(key: PlatformAssetKey): ReleaseAsset | null {
  return release.assets[key] ?? null
}

function formatBytes(bytes: number): string {
  const mb = bytes / (1024 * 1024)
  return `${mb.toFixed(1)} MB`
}

async function copyDockerImage() {
  if (typeof navigator === 'undefined' || !navigator.clipboard) return
  try {
    await navigator.clipboard.writeText(DOCKER_IMAGE)
    copiedDocker.value = true
    if (copyResetTimer) clearTimeout(copyResetTimer)
    copyResetTimer = setTimeout(() => {
      copiedDocker.value = false
    }, 2000)
  } catch {
    copiedDocker.value = false
  }
}

onMounted(() => {
  detectedPlatform.value = detectClientPlatform()
})

onUnmounted(() => {
  if (copyResetTimer) clearTimeout(copyResetTimer)
})
</script>

<template>
  <div class="dl-page">
    <header class="dl-hero">
      <div class="dl-hero__copy">
        <p class="dl-hero__eyebrow">{{ text.eyebrow }}</p>
        <h1 class="dl-hero__title">{{ text.title }}</h1>
        <p class="dl-hero__subtitle">{{ text.subtitle }}</p>
      </div>

      <div class="dl-meta">
        <div v-if="release.tagName" class="dl-meta__version">
          <span class="dl-meta__pill">{{ text.latestLabel }}</span>
          <strong class="dl-meta__tag">{{ release.tagName }}</strong>
          <span v-if="publishedDate" class="dl-meta__date">
            {{ text.publishedPrefix }} {{ publishedDate }}
          </span>
        </div>
        <p v-else class="dl-meta__fallback">{{ text.fallbackVersionNote }}</p>

        <div class="dl-meta__links">
          <a :href="release.releaseUrl" target="_blank" rel="noopener">
            {{ text.changelogLink }} ↗
          </a>
          <a :href="release.allReleasesUrl" target="_blank" rel="noopener">
            {{ text.allReleasesLink }} ↗
          </a>
        </div>
      </div>
    </header>

    <aside class="dl-banner" :aria-label="text.backendBannerTitle">
      <div class="dl-banner__text">
        <strong>{{ text.backendBannerTitle }}</strong>
        <span>{{ text.backendBannerBody }}</span>
      </div>
      <a class="dl-banner__link" :href="quickStartLink">
        {{ text.backendBannerLink }}
      </a>
    </aside>

    <section class="dl-section" aria-labelledby="desktop-heading">
      <div class="dl-section__head">
        <h2 id="desktop-heading">{{ text.desktopHeading }}</h2>
        <p>{{ text.desktopNote }}</p>
      </div>

      <div class="dl-grid dl-grid--desktop">
        <article
          v-for="platform in desktopPlatforms"
          :key="platform.id"
          class="dl-card"
          :class="{ 'dl-card--active': detectedPlatform === platform.id }"
        >
          <div class="dl-card__head">
            <div class="dl-card__identity">
              <span class="dl-card__icon" aria-hidden="true">
                <svg v-if="platform.id === 'windows'" viewBox="0 0 24 24" fill="currentColor">
                  <path d="M3 5.5 10.5 4.5v7H3v-6zm8.5-1.15L21 3v8.5h-9.5V4.35zM3 12.5h7.5v7L3 18.5v-6zm8.5 0H21V21l-9.5-1.35V12.5z" />
                </svg>
                <svg v-else-if="platform.id === 'macos'" viewBox="0 0 24 24" fill="currentColor">
                  <path d="M16.36 12.7c.02 2.2 1.93 2.93 1.95 2.94-.02.05-.3 1.05-1 2.07-.6.88-1.23 1.76-2.22 1.78-.97.02-1.28-.57-2.4-.57-1.1 0-1.45.55-2.37.59-.95.04-1.67-.95-2.28-1.83-1.24-1.8-2.19-5.08-.92-7.3.63-1.1 1.76-1.8 2.99-1.82.93-.02 1.81.63 2.38.63.57 0 1.64-.78 2.77-.66.47.02 1.8.19 2.65 1.44-.07.04-1.58.92-1.55 2.73zM14.52 7.12c.5-.61.84-1.45.75-2.29-.72.03-1.6.48-2.12 1.09-.46.53-.87 1.39-.76 2.21.81.06 1.63-.41 2.13-1.01z" />
                </svg>
                <svg v-else viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
                  <rect x="3" y="4" width="18" height="14" rx="2" />
                  <path d="m7 9 3 2.5L7 14" />
                  <path d="M12.5 14H17" />
                  <path d="M8 21h8" />
                </svg>
              </span>
              <div>
                <div class="dl-card__title-row">
                  <h3>{{ platform.name }}</h3>
                  <span v-if="platform.badge" class="dl-tag dl-tag--beta">
                    {{ platform.badge }}
                  </span>
                </div>
                <p class="dl-card__req">{{ platform.requirement }}</p>
              </div>
            </div>
            <span
              v-if="detectedPlatform === platform.id"
              class="dl-tag dl-tag--current"
            >
              {{ text.currentDeviceBadge }}
            </span>
          </div>

          <p class="dl-card__summary">{{ platform.summary }}</p>

          <div class="dl-card__actions">
            <div
              v-for="action in platform.actions"
              :key="action.key"
              class="dl-action"
            >
              <a
                class="dl-btn"
                :class="detectedPlatform === platform.id ? 'dl-btn--brand' : 'dl-btn--default'"
                :href="getAsset(action.key)?.url ?? release.releaseUrl"
                :target="getAsset(action.key) ? undefined : '_blank'"
                rel="noopener"
              >
                <span class="dl-btn__main">
                  <span class="dl-btn__label">
                    {{ getAsset(action.key) ? action.label : `${action.label} · ${text.downloadFallbackLabel}` }}
                  </span>
                  <span v-if="action.sublabel" class="dl-btn__sub">
                    {{ action.sublabel }}
                  </span>
                </span>
                <span v-if="getAsset(action.key)" class="dl-btn__size">
                  {{ formatBytes(getAsset(action.key)!.size) }}
                </span>
              </a>

              <div v-if="getAsset(action.key)" class="dl-action__meta">
                <code class="dl-action__filename">{{ getAsset(action.key)!.name }}</code>
                <a
                  v-if="getAsset(action.key)!.sha256Url"
                  class="dl-action__sha"
                  :href="getAsset(action.key)!.sha256Url!"
                  rel="noopener"
                >
                  {{ text.sha256Label }}
                </a>
              </div>
            </div>
          </div>

          <p class="dl-card__hint">{{ platform.hint }}</p>
        </article>
      </div>
    </section>

    <section class="dl-section" aria-labelledby="mobile-heading">
      <div class="dl-section__head">
        <h2 id="mobile-heading">{{ text.mobileHeading }}</h2>
        <p>{{ text.mobileNote }}</p>
      </div>

      <div class="dl-grid dl-grid--mobile">
        <article
          v-for="platform in mobilePlatforms"
          :key="platform.id"
          class="dl-card"
          :class="{ 'dl-card--active': detectedPlatform === platform.id }"
        >
          <div class="dl-card__head">
            <div class="dl-card__identity">
              <span class="dl-card__icon" aria-hidden="true">
                <svg v-if="platform.id === 'android'" viewBox="0 0 24 24" fill="currentColor">
                  <path d="M17.6 9.48 19.44 6.3a.38.38 0 0 0-.14-.52.38.38 0 0 0-.52.14l-1.88 3.25A11.43 11.43 0 0 0 12 8.1c-1.78 0-3.44.4-4.9 1.07L5.22 5.92a.38.38 0 0 0-.52-.14.38.38 0 0 0-.14.52l1.84 3.18C3.65 11 1.76 13.78 1.5 17.1h21c-.26-3.32-2.15-6.1-4.9-7.62zM7.5 14.5a1 1 0 1 1 0-2 1 1 0 0 1 0 2zm9 0a1 1 0 1 1 0-2 1 1 0 0 1 0 2z" />
                </svg>
                <svg v-else viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">
                  <rect x="6" y="2.5" width="12" height="19" rx="2.5" />
                  <path d="M10.5 5.5h3" />
                  <circle cx="12" cy="18" r="0.8" fill="currentColor" stroke="none" />
                </svg>
              </span>
              <div>
                <div class="dl-card__title-row">
                  <h3>{{ platform.name }}</h3>
                </div>
                <p class="dl-card__req">{{ platform.requirement }}</p>
              </div>
            </div>
            <span
              v-if="detectedPlatform === platform.id"
              class="dl-tag dl-tag--current"
            >
              {{ text.currentDeviceBadge }}
            </span>
          </div>

          <p class="dl-card__summary">{{ platform.summary }}</p>

          <div class="dl-card__actions">
            <div
              v-for="action in platform.actions"
              :key="action.key"
              class="dl-action"
            >
              <a
                class="dl-btn"
                :class="detectedPlatform === platform.id ? 'dl-btn--brand' : 'dl-btn--default'"
                :href="getAsset(action.key)?.url ?? release.releaseUrl"
                :target="getAsset(action.key) ? undefined : '_blank'"
                rel="noopener"
              >
                <span class="dl-btn__main">
                  <span class="dl-btn__label">
                    {{ getAsset(action.key) ? action.label : `${action.label} · ${text.downloadFallbackLabel}` }}
                  </span>
                  <span v-if="action.sublabel" class="dl-btn__sub">
                    {{ action.sublabel }}
                  </span>
                </span>
                <span v-if="getAsset(action.key)" class="dl-btn__size">
                  {{ formatBytes(getAsset(action.key)!.size) }}
                </span>
              </a>

              <div v-if="getAsset(action.key)" class="dl-action__meta">
                <code class="dl-action__filename">{{ getAsset(action.key)!.name }}</code>
                <a
                  v-if="getAsset(action.key)!.sha256Url"
                  class="dl-action__sha"
                  :href="getAsset(action.key)!.sha256Url!"
                  rel="noopener"
                >
                  {{ text.sha256Label }}
                </a>
              </div>
            </div>
          </div>

          <p class="dl-card__hint">{{ platform.hint }}</p>
        </article>
      </div>
    </section>

    <section class="dl-section" aria-labelledby="install-heading">
      <div class="dl-section__head">
        <h2 id="install-heading">{{ text.installHeading }}</h2>
        <p>{{ text.installSubtitle }}</p>
      </div>

      <div class="dl-guides">
        <details
          v-for="guide in text.installGuides"
          :key="guide.id"
          class="dl-guide"
        >
          <summary class="dl-guide__summary">{{ guide.title }}</summary>
          <div class="dl-guide__body">
            <p v-for="(paragraph, idx) in guide.paragraphs" :key="idx">
              {{ paragraph }}
            </p>
            <pre v-if="guide.command" class="dl-guide__code"><code>{{ guide.command }}</code></pre>
          </div>
        </details>
      </div>
    </section>

    <section class="dl-section" aria-labelledby="extras-heading">
      <div class="dl-section__head">
        <h2 id="extras-heading">{{ text.extrasHeading }}</h2>
      </div>

      <div class="dl-grid dl-grid--extras">
        <article class="dl-extra">
          <h3>{{ text.dockerTitle }}</h3>
          <p class="dl-extra__desc">{{ text.dockerDesc }}</p>
          <div class="dl-code-bar">
            <code>{{ DOCKER_IMAGE }}</code>
            <button
              type="button"
              class="dl-code-bar__copy"
              @click="copyDockerImage"
            >
              {{ copiedDocker ? text.dockerCopied : text.dockerCopy }}
            </button>
          </div>
          <p class="dl-extra__note">{{ text.dockerNote }}</p>
          <a class="dl-extra__link" :href="quickStartLink">
            {{ text.dockerGuideLink }}
          </a>
        </article>

        <article class="dl-extra">
          <h3>{{ text.offlineWikiTitle }}</h3>
          <p class="dl-extra__desc">{{ text.offlineWikiDesc }}</p>
          <a class="dl-btn dl-btn--default dl-extra__btn" :href="offlineWikiUrl" download>
            <span class="dl-btn__main">
              <span class="dl-btn__label">{{ text.offlineWikiAction }}</span>
              <span class="dl-btn__sub">Markdown + Images · EN &amp; 简体中文</span>
            </span>
          </a>
          <p class="dl-extra__note">{{ text.offlineWikiNote }}</p>
        </article>
      </div>
    </section>
  </div>
</template>

<style scoped>
.dl-page {
  margin: 0 auto;
  padding: 40px 24px 80px;
  max-width: 1200px;
  color: var(--vp-c-text-1);
}

.dl-hero {
  display: flex;
  flex-direction: column;
  gap: 20px;
  padding-bottom: 24px;
  border-bottom: 1px solid var(--vp-c-divider);
}

.dl-hero__eyebrow {
  margin: 0;
  color: var(--vp-c-brand-1);
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.08em;
  text-transform: uppercase;
}

.dl-hero__title {
  margin: 8px 0 0;
  font-size: 32px;
  font-weight: 700;
  line-height: 1.25;
  letter-spacing: -0.02em;
}

.dl-hero__subtitle {
  margin: 12px 0 0;
  max-width: 720px;
  color: var(--vp-c-text-2);
  font-size: 16px;
  line-height: 1.7;
}

.dl-meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px 24px;
}

.dl-meta__version {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 10px;
}

.dl-meta__pill {
  display: inline-flex;
  align-items: center;
  padding: 2px 10px;
  border-radius: 999px;
  background: var(--vp-c-brand-soft);
  color: var(--vp-c-brand-1);
  font-size: 12px;
  font-weight: 600;
}

.dl-meta__tag {
  font-family: var(--vp-font-family-mono);
  font-size: 16px;
  font-weight: 700;
}

.dl-meta__date,
.dl-meta__fallback {
  margin: 0;
  color: var(--vp-c-text-3);
  font-size: 13px;
}

.dl-meta__links {
  display: flex;
  flex-wrap: wrap;
  gap: 18px;
  font-size: 14px;
  font-weight: 500;
}

.dl-meta__links a {
  color: var(--vp-c-brand-1);
  text-decoration: none;
}

.dl-meta__links a:hover {
  text-decoration: underline;
}

.dl-banner {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px 24px;
  margin-top: 24px;
  padding: 16px 20px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: var(--vp-c-bg-soft);
}

.dl-banner__text {
  display: flex;
  flex-direction: column;
  gap: 4px;
  max-width: 780px;
  font-size: 14px;
  line-height: 1.6;
}

.dl-banner__text strong {
  color: var(--vp-c-text-1);
  font-weight: 600;
}

.dl-banner__text span {
  color: var(--vp-c-text-2);
}

.dl-banner__link {
  flex-shrink: 0;
  color: var(--vp-c-brand-1);
  font-size: 14px;
  font-weight: 600;
  text-decoration: none;
  white-space: nowrap;
}

.dl-banner__link:hover {
  text-decoration: underline;
}

.dl-section {
  margin-top: 40px;
}

.dl-section__head {
  margin-bottom: 18px;
}

.dl-section__head h2 {
  margin: 0;
  font-size: 22px;
  font-weight: 600;
  line-height: 1.4;
}

.dl-section__head p {
  margin: 6px 0 0;
  color: var(--vp-c-text-2);
  font-size: 14px;
  line-height: 1.6;
}

.dl-grid {
  display: grid;
  gap: 18px;
  grid-template-columns: 1fr;
}

.dl-card {
  display: flex;
  flex-direction: column;
  padding: 22px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 14px;
  background: var(--vp-c-bg-soft);
  transition: border-color 0.2s ease;
}

.dl-card--active {
  border-color: var(--vp-c-brand-1);
  box-shadow: 0 0 0 1px var(--vp-c-brand-soft);
}

.dl-card__head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
}

.dl-card__identity {
  display: flex;
  align-items: center;
  gap: 12px;
}

.dl-card__icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  width: 40px;
  height: 40px;
  border-radius: 10px;
  background: var(--vp-c-default-soft);
  color: var(--vp-c-text-1);
}

.dl-card__icon svg {
  width: 22px;
  height: 22px;
}

.dl-card__title-row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.dl-card__title-row h3 {
  margin: 0;
  font-size: 18px;
  font-weight: 600;
  line-height: 1.3;
}

.dl-card__req {
  margin: 2px 0 0;
  color: var(--vp-c-text-3);
  font-size: 12px;
  line-height: 1.4;
}

.dl-tag {
  display: inline-flex;
  align-items: center;
  flex-shrink: 0;
  padding: 2px 8px;
  border-radius: 999px;
  font-size: 11px;
  font-weight: 600;
  line-height: 1.5;
}

.dl-tag--beta {
  background: var(--vp-c-warning-soft);
  color: var(--vp-c-warning-1);
}

.dl-tag--current {
  background: var(--vp-c-brand-soft);
  color: var(--vp-c-brand-1);
}

.dl-card__summary {
  margin: 14px 0 0;
  color: var(--vp-c-text-2);
  font-size: 14px;
  line-height: 1.6;
}

.dl-card__actions {
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin-top: 18px;
}

.dl-action {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.dl-btn {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 11px 14px;
  border-radius: 10px;
  border: 1px solid transparent;
  text-decoration: none;
  transition: background-color 0.2s ease, border-color 0.2s ease, color 0.2s ease;
}

.dl-btn--brand {
  background: var(--vp-c-brand-3);
  color: var(--vp-c-white);
}

.dl-btn--brand:hover {
  background: var(--vp-c-brand-2);
}

.dl-btn--brand .dl-btn__sub,
.dl-btn--brand .dl-btn__size {
  color: rgba(255, 255, 255, 0.85);
}

.dl-btn--default {
  border-color: var(--vp-c-divider);
  background: var(--vp-c-bg);
  color: var(--vp-c-text-1);
}

.dl-btn--default:hover {
  border-color: var(--vp-c-brand-1);
  color: var(--vp-c-brand-1);
}

.dl-btn__main {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.dl-btn__label {
  font-size: 14px;
  font-weight: 600;
  line-height: 1.3;
}

.dl-btn__sub {
  color: var(--vp-c-text-3);
  font-size: 12px;
  line-height: 1.3;
}

.dl-btn__size {
  flex-shrink: 0;
  color: var(--vp-c-text-3);
  font-family: var(--vp-font-family-mono);
  font-size: 12px;
}

.dl-action__meta {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding: 0 2px;
}

.dl-action__filename {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: var(--vp-c-text-3);
  font-family: var(--vp-font-family-mono);
  font-size: 11.5px;
}

.dl-action__sha {
  flex-shrink: 0;
  color: var(--vp-c-text-2);
  font-family: var(--vp-font-family-mono);
  font-size: 11.5px;
  text-decoration: none;
}

.dl-action__sha:hover {
  color: var(--vp-c-brand-1);
  text-decoration: underline;
}

.dl-card__hint {
  margin: auto 0 0;
  padding-top: 14px;
  color: var(--vp-c-text-3);
  font-size: 12.5px;
  line-height: 1.6;
}

.dl-guides {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.dl-guide {
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: var(--vp-c-bg-soft);
}

.dl-guide__summary {
  padding: 15px 18px;
  font-size: 15px;
  font-weight: 600;
  cursor: pointer;
  list-style: none;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.dl-guide__summary::-webkit-details-marker {
  display: none;
}

.dl-guide__summary::after {
  content: '+';
  flex-shrink: 0;
  color: var(--vp-c-text-3);
  font-size: 18px;
  font-weight: 400;
  line-height: 1;
}

.dl-guide[open] .dl-guide__summary::after {
  content: '−';
}

.dl-guide__body {
  padding: 0 18px 16px;
  color: var(--vp-c-text-2);
  font-size: 14px;
  line-height: 1.7;
}

.dl-guide__body p {
  margin: 0 0 10px;
}

.dl-guide__body p:last-child {
  margin-bottom: 0;
}

.dl-guide__code {
  margin: 10px 0 0;
  padding: 12px 14px;
  overflow-x: auto;
  border-radius: 8px;
  background: var(--vp-code-block-bg);
  color: var(--vp-c-text-1);
  font-family: var(--vp-font-family-mono);
  font-size: 12.5px;
  line-height: 1.6;
}

.dl-extra {
  display: flex;
  flex-direction: column;
  padding: 22px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 14px;
  background: var(--vp-c-bg-soft);
}

.dl-extra h3 {
  margin: 0;
  font-size: 18px;
  font-weight: 600;
}

.dl-extra__desc {
  margin: 10px 0 0;
  color: var(--vp-c-text-2);
  font-size: 14px;
  line-height: 1.6;
}

.dl-code-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  margin-top: 16px;
  padding: 10px 12px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
  background: var(--vp-c-bg);
}

.dl-code-bar code {
  overflow-x: auto;
  color: var(--vp-c-text-1);
  font-family: var(--vp-font-family-mono);
  font-size: 13px;
}

.dl-code-bar__copy {
  flex-shrink: 0;
  padding: 4px 10px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 6px;
  background: var(--vp-c-bg-soft);
  color: var(--vp-c-text-2);
  font-size: 12px;
  font-weight: 500;
  cursor: pointer;
  transition: border-color 0.2s ease, color 0.2s ease;
}

.dl-code-bar__copy:hover {
  border-color: var(--vp-c-brand-1);
  color: var(--vp-c-brand-1);
}

.dl-extra__btn {
  margin-top: 16px;
}

.dl-extra__note {
  margin: 12px 0 0;
  color: var(--vp-c-text-3);
  font-size: 12.5px;
  line-height: 1.6;
}

.dl-extra__link {
  display: inline-block;
  margin-top: 14px;
  color: var(--vp-c-brand-1);
  font-size: 14px;
  font-weight: 600;
  text-decoration: none;
}

.dl-extra__link:hover {
  text-decoration: underline;
}

@media (min-width: 640px) {
  .dl-page {
    padding: 48px 48px 96px;
  }

  .dl-hero__title {
    font-size: 38px;
  }

  .dl-grid--mobile,
  .dl-grid--extras {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (min-width: 960px) {
  .dl-page {
    padding: 56px 64px 104px;
  }

  .dl-grid--desktop {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}
</style>
