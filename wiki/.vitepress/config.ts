import { defineConfig } from 'vitepress'

const zhNav = [
  { text: '在线体验', link: 'https://tinypinglite.github.io/sakuramedia/demo/?lang=zh' },
  { text: '下载', link: '/zh-CN/download' },
  { text: '快速上手', link: '/zh-CN/guide/introduction' },
  { text: '使用指南', link: '/zh-CN/manual/' },
  { text: '运维参考', link: '/zh-CN/guide/config' },
  { text: '设计理念', link: '/zh-CN/guide/collection-strategy' },
]

const enNav = [
  { text: 'Live Demo', link: 'https://tinypinglite.github.io/sakuramedia/demo/?lang=en' },
  { text: 'Download', link: '/download' },
  { text: 'Getting Started', link: '/guide/introduction' },
  { text: 'User Guide', link: '/manual/' },
  { text: 'Reference', link: '/guide/config' },
  { text: 'Philosophy', link: '/guide/collection-strategy' },
]

const zhSidebar = [
  {
    text: '快速上手',
    collapsed: false,
    items: [
      { text: '为什么选 SakuraMedia', link: '/zh-CN/guide/introduction' },
      { text: '10 分钟部署与首片播放', link: '/zh-CN/guide/quick-start' },
      { text: '存量片库零迁移接入', link: '/zh-CN/guide/zero-migration-existing-library' },
      { text: '与 Emby / Jellyfin / 飞牛共存', link: '/zh-CN/guide/coexist-with-emby-jellyfin' },
      { text: '插件生态与选配指南', link: '/zh-CN/guide/plugins' },
    ],
  },
  {
    text: '使用指南',
    collapsed: false,
    items: [
      { text: '功能与界面导览', link: '/zh-CN/manual/' },
      { text: '存储连接与扫描媒体库', link: '/zh-CN/manual/media-libraries' },
      { text: '导入与媒体库整理', link: '/zh-CN/manual/import' },
      { text: '发现、订阅与自动下载', link: '/zh-CN/manual/subscriptions' },
      { text: '播放、快捷键与投屏', link: '/zh-CN/manual/playback' },
      { text: '以图搜图与文字搜画面', link: '/zh-CN/manual/image-search' },
      { text: '收藏体系：片单、时刻与切片', link: '/zh-CN/manual/collections' },
      { text: 'PornBox 普通视频', link: '/zh-CN/guide/videos' },
      { text: '跨存储无损迁移', link: '/zh-CN/guide/media-storage-transfer' },
      { text: 'STRM 导出与连接 Agent', link: '/zh-CN/guide/strm-export' },
    ],
  },
  {
    text: '运维与开发参考',
    collapsed: false,
    items: [
      { text: '配置字典 (config.toml)', link: '/zh-CN/guide/config' },
      { text: '后台任务与调度', link: '/zh-CN/guide/tasks' },
      { text: 'CLI 常用命令', link: '/zh-CN/guide/commands' },
      { text: '常见问题排查 (FAQ)', link: '/zh-CN/faq' },
      { text: '插件开发指南', link: '/zh-CN/guide/plugin-development' },
    ],
  },
  {
    text: '设计理念',
    collapsed: true,
    items: [
      { text: '为什么做 SakuraMedia', link: '/zh-CN/guide/collection-strategy' },
      { text: '从喜欢的画面开始看', link: '/zh-CN/guide/watch-from-a-frame' },
      { text: '有空的时候，想看的已经在了', link: '/zh-CN/guide/waiting-for-a-movie' },
    ],
  },
]

const enSidebar = [
  {
    text: 'Getting Started',
    collapsed: false,
    items: [
      { text: 'Why SakuraMedia', link: '/guide/introduction' },
      { text: '10-Minute Setup & First Play', link: '/guide/quick-start' },
      { text: 'Zero-Migration Existing Library', link: '/guide/zero-migration-existing-library' },
      { text: 'Using With Emby / Jellyfin / fnOS', link: '/guide/coexist-with-emby-jellyfin' },
      { text: 'Plugin Ecosystem & Guide', link: '/guide/plugins' },
    ],
  },
  {
    text: 'User Guide',
    collapsed: false,
    items: [
      { text: 'Interface & Workflow Guide', link: '/manual/' },
      { text: 'Storage Connections & Scan Libraries', link: '/manual/media-libraries' },
      { text: 'Import & Media Management', link: '/manual/import' },
      { text: 'Discovery, Subscriptions & Auto-Download', link: '/manual/subscriptions' },
      { text: 'Playback, Shortcuts & Casting', link: '/manual/playback' },
      { text: 'Visual & Text Frame Search', link: '/manual/image-search' },
      { text: 'Collections: Lists, Moments & Clips', link: '/manual/collections' },
      { text: 'PornBox Regular Videos', link: '/guide/videos' },
      { text: 'Cross-Storage Media Transfer', link: '/guide/media-storage-transfer' },
      { text: 'STRM Export & Agent Connect', link: '/guide/strm-export' },
    ],
  },
  {
    text: 'Reference & Development',
    collapsed: false,
    items: [
      { text: 'Configuration (config.toml)', link: '/guide/config' },
      { text: 'Background Jobs & Scheduler', link: '/guide/tasks' },
      { text: 'CLI Commands', link: '/guide/commands' },
      { text: 'Troubleshooting FAQ', link: '/faq' },
      { text: 'Plugin Development', link: '/guide/plugin-development' },
    ],
  },
  {
    text: 'Philosophy',
    collapsed: true,
    items: [
      { text: 'Why I Built SakuraMedia', link: '/guide/collection-strategy' },
      { text: 'Start From a Frame You Love', link: '/guide/watch-from-a-frame' },
      { text: 'Ready Whenever You Are Free', link: '/guide/waiting-for-a-movie' },
    ],
  },
]

const zhThemeConfig = {
  nav: zhNav,
  sidebar: zhSidebar,
  footer: {
    message: 'Licensed under PolyForm Noncommercial 1.0.0.',
    copyright: 'Copyright © 2024-present SakuraMedia',
  },
}

const enThemeConfig = {
  nav: enNav,
  sidebar: enSidebar,
  footer: {
    message: 'Licensed under PolyForm Noncommercial 1.0.0.',
    copyright: 'Copyright © 2024-present SakuraMedia',
  },
}

const zhSearchTranslations = {
  button: {
    buttonText: '搜索文档',
    buttonAriaLabel: '搜索文档',
  },
  modal: {
    displayDetails: '显示详细列表',
    resetButtonTitle: '重置搜索条件',
    backButtonTitle: '返回上一处',
    noResultsText: '没有找到结果：',
    footer: {
      selectText: '选择',
      selectKeyAriaLabel: '回车键',
      navigateText: '切换',
      navigateUpKeyAriaLabel: '上箭头',
      navigateDownKeyAriaLabel: '下箭头',
      closeText: '关闭',
      closeKeyAriaLabel: 'Esc 键',
    },
  },
}

const enSearchTranslations = {
  button: {
    buttonText: 'Search docs',
    buttonAriaLabel: 'Search docs',
  },
  modal: {
    displayDetails: 'Display detailed list',
    resetButtonTitle: 'Reset search criteria',
    backButtonTitle: 'Back to previous location',
    noResultsText: 'No results for',
    footer: {
      selectText: 'to select',
      selectKeyAriaLabel: 'enter key',
      navigateText: 'to navigate',
      navigateUpKeyAriaLabel: 'up arrow',
      navigateDownKeyAriaLabel: 'down arrow',
      closeText: 'to close',
      closeKeyAriaLabel: 'escape key',
    },
  },
}

const SITE_ORIGIN = 'https://tinypinglite.github.io'
const SITE_BASE = '/sakuramedia/'
const SITE_URL = `${SITE_ORIGIN}${SITE_BASE}`
const OG_IMAGE_URL = `${SITE_URL}images/readme/home-hero.jpg`

function pagePathFromRelative(relativePath: string): string {
  const normalized = relativePath.replace(/\\/g, '/')
  if (normalized === 'index.md') return ''
  if (normalized.endsWith('/index.md')) return normalized.slice(0, -'index.md'.length)
  return normalized.replace(/\.md$/, '.html')
}

export default defineConfig({
  title: 'SakuraMedia',
  description: 'Self-hosted private media library & multi-platform player for NAS and cloud drives',
  base: SITE_BASE,
  lang: 'en',

  sitemap: {
    hostname: SITE_URL,
    transformItems: (items) =>
      items.filter((item) => !item.url.startsWith('public/') && !item.url.includes('/public/')),
  },

  transformHead({ pageData }) {
    const relPath = pageData.relativePath.replace(/\\/g, '/')
    if (relPath === '404.md' || relPath.startsWith('public/')) return []

    const isZh = relPath.startsWith('zh-CN/')
    const baseRelPath = isZh ? relPath.slice('zh-CN/'.length) : relPath
    const enUrl = `${SITE_URL}${pagePathFromRelative(baseRelPath)}`
    const zhUrl = `${SITE_URL}zh-CN/${pagePathFromRelative(baseRelPath)}`
    const canonicalUrl = isZh ? zhUrl : enUrl
    const pageTitle = pageData.title
      ? `${pageData.title} | SakuraMedia`
      : 'SakuraMedia'
    const pageDescription = pageData.description || (
      isZh
        ? '面向 NAS 与网盘用户的自建私人影库与多端观影工作台'
        : 'Self-hosted private media library & multi-platform player for NAS and cloud drives'
    )

    return [
      ['link', { rel: 'canonical', href: canonicalUrl }],
      ['link', { rel: 'alternate', hreflang: 'en', href: enUrl }],
      ['link', { rel: 'alternate', hreflang: 'zh-CN', href: zhUrl }],
      ['link', { rel: 'alternate', hreflang: 'x-default', href: enUrl }],
      ['meta', { property: 'og:site_name', content: 'SakuraMedia' }],
      ['meta', { property: 'og:type', content: 'website' }],
      ['meta', { property: 'og:locale', content: isZh ? 'zh_CN' : 'en_US' }],
      ['meta', { property: 'og:title', content: pageTitle }],
      ['meta', { property: 'og:description', content: pageDescription }],
      ['meta', { property: 'og:url', content: canonicalUrl }],
      ['meta', { property: 'og:image', content: OG_IMAGE_URL }],
      ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
      ['meta', { name: 'twitter:title', content: pageTitle }],
      ['meta', { name: 'twitter:description', content: pageDescription }],
      ['meta', { name: 'twitter:image', content: OG_IMAGE_URL }],
    ]
  },

  locales: {
    root: {
      label: 'English',
      lang: 'en',
      description: 'Self-hosted private media library & multi-platform player for NAS and cloud drives',
      themeConfig: enThemeConfig,
    },
    'zh-CN': {
      label: '简体中文',
      lang: 'zh-CN',
      description: '面向 NAS 与网盘用户的自建私人影库与多端观影工作台',
      themeConfig: zhThemeConfig,
    },
  },

  themeConfig: {
    logo: '/brand/sakuramedia-logo.png',

    socialLinks: [
      { icon: 'github', link: 'https://github.com/tinypinglite/sakuramedia' },
    ],

    search: {
      provider: 'local',
      options: {
        locales: {
          root: { translations: enSearchTranslations },
          'zh-CN': { translations: zhSearchTranslations },
        },
      },
    },
  },
})
