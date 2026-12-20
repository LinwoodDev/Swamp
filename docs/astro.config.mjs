import { defineConfig } from "astro/config";
import linwoodStarlight from "@linwooddev/starlight-style";
import starlight from "@astrojs/starlight";
import react from "@astrojs/react";
import { AstroPWAIntegration } from "@vite-pwa/astro";
import manifest from "./webmanifest.json";

// https://astro.build/config
export default defineConfig({
  site: "https://swamp.linwood.dev",
  integrations: [
    starlight({
      plugins: [linwoodStarlight()],
      title: "Linwood Swamp",
      customCss: [
        "./src/styles/custom.scss",
      ],
      logo: {
        src: "./public/img/logo.svg",
      },
      favicon: "./favicon.ico",
      social: [
        {icon: "mastodon", label: "Mastodon", href: "https://floss.social/@linwood"},
        {icon: "matrix", label: "Matrix", href: "https://linwood.dev/matrix"},
        {icon: "discord", label: "Discord", href: "https://linwood.dev/discord"},
        {icon: "blueSky", label: "Bluesky", href: "https://bsky.app/profile/linwood.dev"},
        {icon: "github", label: "GitHub", href: "https://github.com/LinwoodDev/Swamp"},
      ],
      components: {
        Head: "./src/components/Head.astro",
      },
      sidebar: [
        {
          label: "Guides",
          items: [
            // Each item here is one entry in the navigation menu.
            { label: "Introduction", slug: "docs/v1/intro" },
            { label: "Setup", slug: "docs/v1/setup" },
            { label: "API", slug: "docs/v1/api" },
          ],
        },
        {
          label: "Downloads",
          items: [
            { label: "Overview", slug: "downloads" },
            { label: "Docker", slug: "downloads/docker" },
            { label: "Linux", slug: "downloads/linux" },
            { label: "macOS", slug: "downloads/macos" },
            { label: "Windows", slug: "downloads/windows" },
            { label: "Build from source", slug: "downloads/build-your-own" },
          ],
        },
        {
          label: "Community",
          items: [
            {
              label: "Home",
              link: "/community/",
            },
            {
              label: "Branding",
              link: "/community/branding/",
            },
            {
              label: "Changelog",
              link: "/changelog/",
            },
            {
              label: "Contributing",
              link: "/community/contributing/",
            },
            {
              label: "Code of conduct",
              link: "/community/code-of-conduct/",
            },
            {
              label: "FAQ",
              link: "/community/faq/",
            },
            {
              label: "Versions",
              link: "/community/versions/",
            },
            {
              label: "Nightly builds",
              link: "/community/nightly/",
            },
          ],
        },
      ],
    }),
    AstroPWAIntegration({
      includeManifestIcons: false,
      generateSW: {
        skipWaiting: true,
        clientsClaim: true,
        navigateFallback: "/404",
        ignoreURLParametersMatching: [/./],
        globPatterns: [
          "**/*.{html,js,css,png,svg,json,woff2,pf_fragment,pf_index,pf_meta,pagefind,wasm}",
        ],
      },
      experimental: {
        directoryAndTrailingSlashHandler: true,
      },
      registerType: "autoUpdate",
      manifest,
    }),
    react(),
  ],
});
