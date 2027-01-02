// Runtime bootstrap shared by EntryAbility and RemoteNotificationExtAbility:
//   1. Installs ArkJS Web-standard globals (TextEncoder, TextDecoder, URL, AbortController)
//   2. Loads all 5-language x 5-bundle string tables from rawfile/strings/<bundle>/<lang>.json
//   3. Selects the active system language via @kit.LocalizationKit
//   4. Initializes the C++ FreeType + AndroidMath engine with rawfile/fonts/latinmodern-math.otf

import { util, url } from '@kit.ArkTS';
import { i18n, resourceManager } from '@kit.LocalizationKit';
import * as napi from 'libhermesh_napi.so';
import {
  ArkJsHostConstructors,
  installArkJsPolyfills,
  registerStringTable,
  useLanguage,
} from '../gen/hermesh_sdk';

const BUNDLES: string[] = ['app', 'notifications', 'HermeshKit', 'HermeshSessions', 'HermeshHer'];
const SUPPORTED_LANGS: string[] = ['en', 'de', 'ja', 'ko', 'zh-Hans'];

const loadedLangs: Set<string> = new Set<string>();
let savedResMgr: resourceManager.ResourceManager | null = null;
let mathFontLoaded: boolean = false;
let mathWarmupScheduled: boolean = false;

function loadLanguageTables(resMgr: resourceManager.ResourceManager, lang: string): void {
  if (loadedLangs.has(lang) || SUPPORTED_LANGS.indexOf(lang) < 0) {
    return;
  }
  const decoder = new util.TextDecoder('utf-8');
  for (let bIdx = 0; bIdx < BUNDLES.length; bIdx++) {
    const bundle = BUNDLES[bIdx];
    try {
      const raw = resMgr.getRawFileContentSync(`strings/${bundle}/${lang}.json`);
      const jsonText = decoder.decodeToString(raw);
      const parsed = JSON.parse(jsonText) as Record<string, Object | string>;
      registerStringTable(bundle, lang, parsed);
    } catch {
      // Missing optional table falls back to English key
    }
  }
  loadedLangs.add(lang);
}

export function ensureMathFontLoaded(): void {
  if (mathFontLoaded || savedResMgr === null) {
    return;
  }
  try {
    const fontBytes = savedResMgr.getRawFileContentSync('fonts/latinmodern-math.otf');
    mathFontLoaded = napi.mathInitFont(fontBytes);
  } catch {
    mathFontLoaded = false;
  }
}

export function bootstrapRuntime(resMgr: resourceManager.ResourceManager, initMath: boolean = true): string {
  savedResMgr = resMgr;
  const host: ArkJsHostConstructors = {
    TextEncoder: util.TextEncoder,
    TextDecoder: util.TextDecoder,
    URL: url.URL,
  };
  installArkJsPolyfills(host);

  let sysLang = 'en';
  try {
    sysLang = i18n.System.getSystemLanguage();
  } catch {
    sysLang = 'en';
  }
  const activeLang = useLanguage([sysLang]);
  loadLanguageTables(resMgr, 'en');
  if (activeLang !== 'en') {
    loadLanguageTables(resMgr, activeLang);
  }

  if (initMath && !mathFontLoaded && !mathWarmupScheduled) {
    mathWarmupScheduled = true;
    setTimeout(() => {
      ensureMathFontLoaded();
    }, 800);
  }
  return activeLang;
}
