export type PlatformAssetKey =
  | 'windows'
  | 'macosArm64'
  | 'macosX64'
  | 'linux'
  | 'android'
  | 'ios'

export interface ReleaseAsset {
  name: string
  url: string
  size: number
  sha256Url: string | null
}

export interface LatestReleaseData {
  tagName: string | null
  publishedAt: string | null
  releaseUrl: string
  allReleasesUrl: string
  assets: Record<PlatformAssetKey, ReleaseAsset | null>
}

interface GitHubReleaseAsset {
  name: string
  browser_download_url: string
  size: number
}

interface GitHubReleaseResponse {
  tag_name: string
  published_at: string | null
  html_url: string
  assets: GitHubReleaseAsset[]
}

const DEFAULT_REPO = 'tinypinglite/sakuramedia'

const ASSET_PATTERNS: Record<PlatformAssetKey, RegExp> = {
  windows: /^sakuramedia-windows-.*\.exe$/i,
  macosArm64: /^sakuramedia-macos-.*-arm64\.dmg$/i,
  macosX64: /^sakuramedia-macos-.*-x86_64\.dmg$/i,
  linux: /^sakuramedia-linux-.*\.flatpak$/i,
  android: /^sakuramedia-android-.*\.apk$/i,
  ios: /^sakuramedia-ios-.*\.ipa$/i,
}

function createFallbackData(repo: string): LatestReleaseData {
  const base = `https://github.com/${repo}/releases`
  return {
    tagName: null,
    publishedAt: null,
    releaseUrl: `${base}/latest`,
    allReleasesUrl: base,
    assets: {
      windows: null,
      macosArm64: null,
      macosX64: null,
      linux: null,
      android: null,
      ios: null,
    },
  }
}

function matchAsset(
  assets: GitHubReleaseAsset[],
  pattern: RegExp,
): ReleaseAsset | null {
  const matched = assets.find((item) => pattern.test(item.name))
  if (!matched) return null

  const sha256Asset = assets.find(
    (item) => item.name === `${matched.name}.sha256`,
  )

  return {
    name: matched.name,
    url: matched.browser_download_url,
    size: matched.size,
    sha256Url: sha256Asset?.browser_download_url ?? null,
  }
}

declare const data: LatestReleaseData
export { data }

export default {
  async load(): Promise<LatestReleaseData> {
    const repo = process.env.REPO || DEFAULT_REPO
    const fallback = createFallbackData(repo)

    const headers: Record<string, string> = {
      Accept: 'application/vnd.github+json',
      'User-Agent': 'sakuramedia-wiki-release-loader',
    }
    const token = process.env.GH_TOKEN
    if (token) {
      headers.Authorization = `Bearer ${token}`
    }

    try {
      const response = await fetch(
        `https://api.github.com/repos/${repo}/releases/latest`,
        { headers, signal: AbortSignal.timeout(10000) },
      )
      if (!response.ok) {
        console.warn(
          `[release.data] Failed to fetch latest release for ${repo}: HTTP ${response.status}`,
        )
        return fallback
      }

      const payload = (await response.json()) as GitHubReleaseResponse
      const rawAssets = Array.isArray(payload.assets) ? payload.assets : []

      return {
        tagName: payload.tag_name || null,
        publishedAt: payload.published_at || null,
        releaseUrl: payload.html_url || fallback.releaseUrl,
        allReleasesUrl: fallback.allReleasesUrl,
        assets: {
          windows: matchAsset(rawAssets, ASSET_PATTERNS.windows),
          macosArm64: matchAsset(rawAssets, ASSET_PATTERNS.macosArm64),
          macosX64: matchAsset(rawAssets, ASSET_PATTERNS.macosX64),
          linux: matchAsset(rawAssets, ASSET_PATTERNS.linux),
          android: matchAsset(rawAssets, ASSET_PATTERNS.android),
          ios: matchAsset(rawAssets, ASSET_PATTERNS.ios),
        },
      }
    } catch (error) {
      console.warn(
        `[release.data] Unable to load latest release for ${repo}, falling back to releases page:`,
        error instanceof Error ? error.message : String(error),
      )
      return fallback
    }
  },
}
