<script setup lang="ts">
import { computed, onMounted, watch } from 'vue'
import { useData, withBase } from 'vitepress'
import DefaultTheme from 'vitepress/theme'
import DemoVideo from './components/DemoVideo.vue'

const LOCALE_PREF_KEY = 'sakuramedia.wiki.locale'

type Chapter = { label: string; time: number }

type HomeCopy = {
  demoEyebrow: string
  demoTitle: string
  demoNote: string
  demoVideoTitle: string
  demoCaption: string
  chapters: Chapter[]
  storyTitle: string
  storyBody: string
  storyLink: string
  featuresTitle: string
  previewTitle: string
  previewAlt: string
  previewCaption: string
  previewLink: string
}

const copy: Record<string, HomeCopy> = {
  'zh-CN': {
    demoEyebrow: '产品实机演示 · 45 秒',
    demoTitle: '45 秒看懂从找片、看画面到留下片段',
    demoNote: '演示采用无版权实拍摄影画面与虚构元数据；视频无旁白，可点下方章节直达。',
    demoVideoTitle: 'SakuraMedia 产品演示',
    demoCaption: '从系统概览、发现漫游、影片详情与缩略图时间轴，到以图搜画面、圈选切片与 PornBox 合集连播。',
    chapters: [
      { label: '系统概览', time: 0 },
      { label: '发现与漫游', time: 4.5 },
      { label: '影片详情', time: 9.5 },
      { label: '缩略图时间轴', time: 14.5 },
      { label: '以图搜画面', time: 22.5 },
      { label: '圈选切片', time: 26.5 },
      { label: 'PornBox 连播', time: 32 },
    ],
    storyTitle: '原片可以有来有去，你的观影记忆应该永远留下来',
    storyBody:
      '硬盘总会满，文件也可能换仓或重下，但你挑出的那部作品、停驻的那一帧时刻、亲手切出的那几分钟片段，才是真正属于你的收藏。',
    storyLink: '阅读 SakuraMedia 的设计理念',
    featuresTitle: '为什么选择 SakuraMedia',
    previewTitle: '多端界面一览',
    previewAlt: 'SakuraMedia 桌面端与移动端界面预览',
    previewCaption: '桌面工作台与移动端原生体验（演示采用无版权摄影画面）。',
    previewLink: '浏览完整使用指南 →',
  },
  root: {
    demoEyebrow: 'Product Tour · 45 Seconds',
    demoTitle: 'From discovery and frame-by-frame scrubbing to lasting keepsakes',
    demoNote: 'Shown with copyright-free photography and fictional metadata; silent video with clickable chapters.',
    demoVideoTitle: 'SakuraMedia product demo',
    demoCaption:
      'System overview, discovery & roam, rich details, thumbnail timeline, visual frame search, standalone clips, and PornBox collection playback.',
    chapters: [
      { label: 'Overview', time: 0 },
      { label: 'Discover', time: 4.5 },
      { label: 'Details', time: 9.5 },
      { label: 'Timeline', time: 14.5 },
      { label: 'Visual Search', time: 22.5 },
      { label: 'Clips', time: 26.5 },
      { label: 'PornBox', time: 32 },
    ],
    storyTitle: 'Files may come and go — what moved you should stay forever',
    storyBody:
      'Disks fill up and files move between local drives and cloud storage, but the titles you curated, the moments you marked, and the clips you cut are what truly make a library yours.',
    storyLink: 'Read the design philosophy',
    featuresTitle: 'Why SakuraMedia',
    previewTitle: 'Across Desktop & Mobile',
    previewAlt: 'SakuraMedia desktop and mobile interface preview',
    previewCaption: 'Native desktop workbench and mobile apps (shown with copyright-free demo photography).',
    previewLink: 'Explore the user guide →',
  },
}

const { localeIndex } = useData()

const text = computed(() => copy[localeIndex.value] ?? copy.root)

const isEnglish = computed(() => localeIndex.value === 'root')

const previewImage = computed(() =>
  withBase(
    isEnglish.value
      ? '/images/readme-en/home-hero.jpg'
      : '/images/readme/home-hero.jpg',
  ),
)

const demoVideoSource = computed(() =>
  isEnglish.value
    ? '/videos/sakuramedia-demo-en.mp4'
    : '/videos/sakuramedia-demo.mp4',
)

const demoPoster = computed(() =>
  isEnglish.value
    ? '/images/readme-en/desktop-overview.png'
    : '/images/readme/desktop-overview.png',
)

const storyLink = computed(() =>
  withBase(
    localeIndex.value === 'root'
      ? '/guide/collection-strategy'
      : '/zh-CN/guide/collection-strategy',
  ),
)

const manualLink = computed(() =>
  withBase(localeIndex.value === 'root' ? '/manual/' : '/zh-CN/manual/'),
)

function readLocalePreference(): string | null {
  try {
    return window.localStorage.getItem(LOCALE_PREF_KEY)
  } catch {
    return null
  }
}

function saveLocalePreference(locale: string): void {
  try {
    window.localStorage.setItem(LOCALE_PREF_KEY, locale)
  } catch {
    // 隐私模式或禁用存储时忽略，不阻断正常浏览。
  }
}

function prefersChineseBrowser(): boolean {
  const langs = navigator.languages?.length ? navigator.languages : [navigator.language]
  const first = langs.find((item) => Boolean(item))
  return Boolean(first && first.toLowerCase().startsWith('zh'))
}

// 保持历史 /zh-CN/ 与 / 路径不变，只在首次直达英文根首页时按浏览器语言自动进中文首页。
onMounted(() => {
  const rootPath = withBase('/')
  const pathname = window.location.pathname
  const isRootHome = pathname === rootPath || pathname === `${rootPath}index.html`
  if (!isRootHome || readLocalePreference() !== null || !prefersChineseBrowser()) {
    return
  }
  const target = `${withBase('/zh-CN/')}${window.location.search}${window.location.hash}`
  window.location.replace(target)
})

watch(localeIndex, (next, prev) => {
  if (prev && next !== prev) {
    saveLocalePreference(next)
  }
})
</script>

<template>
  <DefaultTheme.Layout>
    <template #home-features-before>
      <section id="demo" class="demo" aria-labelledby="demo-title">
        <div class="demo__head">
          <div>
            <p class="demo__eyebrow">{{ text.demoEyebrow }}</p>
            <h2 id="demo-title" class="demo__title">{{ text.demoTitle }}</h2>
          </div>
          <p class="demo__note">{{ text.demoNote }}</p>
        </div>
        <DemoVideo
          :src="demoVideoSource"
          :poster="demoPoster"
          :chapters="text.chapters"
          :title="text.demoVideoTitle"
          :caption="text.demoCaption"
        />
      </section>

      <section class="story" aria-labelledby="story-title">
        <a class="story-card" :href="storyLink">
          <h2 id="story-title">{{ text.storyTitle }}</h2>
          <p>{{ text.storyBody }}</p>
          <span class="story-link">{{ text.storyLink }} <span aria-hidden="true">→</span></span>
        </a>
      </section>

      <h2 class="features-title">{{ text.featuresTitle }}</h2>
    </template>

    <template #home-features-after>
      <section class="preview" aria-labelledby="preview-title">
        <h2 id="preview-title" class="preview__title">{{ text.previewTitle }}</h2>
        <img
          class="preview__img"
          :src="previewImage"
          :alt="text.previewAlt"
          width="2200"
          height="1237"
          loading="lazy"
          decoding="async"
        />
        <p class="preview__caption">
          {{ text.previewCaption }}
          <a :href="manualLink">{{ text.previewLink }}</a>
        </p>
      </section>
    </template>
  </DefaultTheme.Layout>
</template>

<style scoped>
.demo,
.story,
.preview,
.features-title {
  margin: 0 auto 32px;
  padding: 0 24px;
  max-width: 1280px;
}

.demo {
  padding-top: 8px;
}

.demo__head {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 24px;
  margin-bottom: 20px;
}

.demo__eyebrow {
  color: var(--vp-c-brand-1);
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.08em;
}

.demo__title {
  margin-top: 4px;
  color: var(--vp-c-text-1);
  font-size: 24px;
  font-weight: 600;
  line-height: 1.5;
}

.demo__note {
  color: var(--vp-c-text-3);
  font-size: 13px;
  line-height: 1.6;
  text-align: right;
}

.story-card {
  display: block;
  padding: 28px;
  border: 1px solid transparent;
  border-radius: 16px;
  background: var(--vp-c-brand-soft);
  color: var(--vp-c-text-1);
  transition: border-color 0.2s;
}

.story-card:hover {
  border-color: var(--vp-c-brand-1);
}

.story-card:focus-visible {
  outline: 2px solid var(--vp-c-brand-1);
  outline-offset: 4px;
}

.story-card h2 {
  font-size: 24px;
  font-weight: 600;
  line-height: 1.5;
  text-wrap: pretty;
}

.story-card p {
  margin: 12px 0 20px;
  max-width: 760px;
  color: var(--vp-c-text-2);
  font-size: 16px;
  line-height: 1.8;
}

.story-link {
  color: var(--vp-c-brand-1);
  font-size: 15px;
  font-weight: 600;
}

.features-title,
.preview__title {
  margin-bottom: 20px;
  color: var(--vp-c-text-1);
  font-size: 24px;
  font-weight: 600;
  line-height: 1.5;
}

.preview {
  margin-top: 8px;
  margin-bottom: 48px;
}

.preview__img {
  display: block;
  width: 100%;
  height: auto;
  border: 1px solid var(--vp-c-divider);
  border-radius: 16px;
  background: var(--vp-c-bg-soft);
}

.preview__caption {
  margin-top: 12px;
  color: var(--vp-c-text-3);
  font-size: 13px;
  line-height: 1.6;
  text-align: center;
}

.preview__caption a {
  color: var(--vp-c-brand-1);
  font-weight: 600;
  white-space: nowrap;
}

@media (min-width: 640px) {
  .demo,
  .story,
  .preview,
  .features-title {
    padding: 0 48px;
  }

  .story-card {
    padding: 32px 40px;
  }

  .story-card h2 {
    font-size: 28px;
  }
}

@media (min-width: 960px) {
  .demo,
  .story,
  .preview,
  .features-title {
    padding: 0 64px;
  }
}

@media (max-width: 639px) {
  .demo__head {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .demo__note {
    text-align: left;
  }
}
</style>
