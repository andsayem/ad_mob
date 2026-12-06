# Netlify Manager — অ্যাড সিস্টেম নোট (রেফারেন্স)

এই অ্যাপের অ্যাড সিস্টেম High CPM দিচ্ছে আর invalid traffic প্রায় নেই।
অন্য অ্যাপে এই একই প্যাটার্ন কপি করার জন্য এই নোট।

---

## ১. অ্যাপের ভালো দিকগুলো

### অডিয়েন্স ও মনিটাইজেশন
- **দামি niche অডিয়েন্স:** ডেভেলপার / DevOps। SaaS, Cloud, Hosting কোম্পানির বিজ্ঞাপন আসে, তাই CPM বেশি।
- **Tier-1 দেশের ইউজার** (US, EU) আর **iOS + Android দুটোই** আছে।
- **তিন রকম আয়:** অ্যাড + সাবস্ক্রিপশন (In-app purchase) + Rewarded দিয়ে ফিচার আনলক।
- **Pro ইউজার কোনো অ্যাড দেখে না।** সাবস্ক্রিপশন নিলে সাথে সাথে ব্যানারও সরে যায়।
- **Meta mediation** (`gma_mediation_meta`) আছে, তাই নিলামে প্রতিযোগিতা বেশি।

### Pro gate + Rewarded মডেল (খুব কার্যকর)
- পড়া/দেখা ফ্রি; **লেখা/পরিবর্তন করার কাজ** (deploy, env edit, hooks, forms, snippets) Pro-gated।
- ফ্রি ইউজার চাইলে **একটা rewarded অ্যাড দেখে ওই একটা ফিচার ১০ মিনিটের জন্য** আনলক করতে পারে।
- এতে ইউজার নিজে থেকে অ্যাড দেখে (opt-in), ফলে rewarded-এর eCPM সবচেয়ে বেশি আর কোনো বিরক্তি নেই।
- একই popup-এ সাবস্ক্রিপশনের অপশনও থাকে, তাই কেউ বারবার অ্যাড দেখতে না চাইলে কিনে ফেলে।

### নিরাপত্তা / প্রাইভেসি / পলিসি
- Token Secure Storage-এ, ব্যাকএন্ড নেই।
- **UMP consent (GDPR)** আর **iOS ATT** দুটোই ঠিকভাবে করা।
- Settings-এ **"Privacy Options"** বাটন (UMP যেখানে দরকার সেখানে দেখায়)। এটা Google-এর বাধ্যতামূলক নিয়ম।
- Debug build-এ সবসময় Google-এর টেস্ট আইডি (`kDebugMode`), তাই নিজের অ্যাকাউন্টে invalid click-এর ঝুঁকি নেই।
- `SCREENSHOT_MODE` dart-define দিলে স্টোরের স্ক্রিনশটে কোনো অ্যাড আসে না।

### অন্যান্য
- Firebase Analytics-এ rewarded অ্যাড আর purchase-এর প্রতিটা ধাপ লগ হয়।
- `upgrader` দিয়ে নতুন ভার্সনের নোটিশ।
- Riverpod + go_router, পরিষ্কার feature-ভিত্তিক ফোল্ডার।

---

## ২. অ্যাড দেখানোর স্টাইল (সবচেয়ে গুরুত্বপূর্ণ)

মূল নীতি: **ইউজারের ট্যাপের সাথে সাথে কখনো অ্যাড আসবে না।**
স্ক্রিন স্থির হবে → নিরপেক্ষ countdown → তারপর অ্যাড।

### (ক) Banner — Inline Adaptive
- লিস্টের **প্রথম আইটেম** হিসেবে বসানো (sites list, deploys, env, forms, dashboard, notifications)।
- লিস্ট খালি হলে `BannerAbove` দিয়ে কন্টেন্টের উপরে।
- ব্যানারের উপরে ছোট করে **"Advertisement"** লেবেল।
- ব্যানারের নিচে **16px ফাঁকা জায়গা**, যাতে প্রথম কার্ডে ট্যাপ করতে গিয়ে ভুলে ব্যানারে না লাগে।
- একবারই লোড হয়; শুধু স্ক্রিনের প্রস্থ বদলালে (rotation) রিলোড। কীবোর্ড খুললে রিলোড হয় না।
- স্ক্রল করে চোখের বাইরে গেলেও ধরে রাখে (`AutomaticKeepAliveClientMixin`), তাই বারবার request যায় না।
- লোড ফেল করলে **মাত্র একবার, ৬০ সেকেন্ড পরে** retry। no-fill-এ সার্ভারে বারবার request পাঠায় না।

### (খ) Interstitial — শুধু স্ক্রিন থেকে "বের হওয়ার" সময়
- শুধু `site_detail` স্ক্রিন থেকে **Back করে বের হলে** দেখায়, ঢোকার সময় কখনো না।
  (ঢোকার সময় দেখালে ইউজার নতুন কন্টেন্টে ট্যাপ করতে গিয়ে অ্যাডে ক্লিক করে ফেলে, এতে CTR প্রায় ২৫% হয়ে গিয়েছিল।)
- স্ক্রিনে কমপক্ষে **১০ সেকেন্ড** থাকতে হবে। তাড়াতাড়ি ঢুকে বের হলে অ্যাড আসে না।
- দুটো interstitial-এর মাঝে কমপক্ষে **২ মিনিট**।
- Back করার পরে **600ms অপেক্ষা**, যাতে আগের স্ক্রিনটা পুরো render হয়ে যায়।
- তারপর **২ সেকেন্ডের countdown**। এই সময় স্ক্রিনে ট্যাপ করলে অ্যাড বাতিল হয়ে যায়।
- `site_detail`-এ ঢোকার সময়ই interstitial প্রিলোড শুরু হয়, তাই বের হওয়ার সময় অ্যাড তৈরি থাকে।

### (গ) App Open — অ্যাপে ফিরে আসার সময়
- অ্যাপ কমপক্ষে **৩০ সেকেন্ড background-এ** থাকলে তবেই (app switcher-এ এদিক-ওদিক করলে অ্যাড আসে না)।
- দুটো App Open-এর মাঝে **৩ মিনিট** cooldown।
- অন্য কোনো full-screen অ্যাড বন্ধ হওয়ার **৫ সেকেন্ডের মধ্যে** App Open আসে না।
- ফিরে আসার পরে **800ms অপেক্ষা** → countdown (ট্যাপ করলে বাতিল) → অ্যাড।
- লোড হওয়া অ্যাড **৪ ঘণ্টার বেশি পুরনো** হলে বাদ দিয়ে নতুন লোড।
- ইউজার লগইন করা থাকলে তবেই দেখায়।
- নোটিফিকেশন ট্যাপ করে অ্যাপে ঢুকলে App Open দেখায় না।
- প্রতিবার resume-এর পরে পরের বারের জন্য অ্যাড লোড করে রাখে।

### (ঘ) Rewarded — সম্পূর্ণ ইউজারের ইচ্ছায়
- ইউজার নিজে "Watch ad" ট্যাপ করে, তাই countdown নেই আর frequency cap-ও নেই।
- একটা অ্যাড দেখলে একটা ফিচার **১০ মিনিট** আনলক।
- যেকোনো দুটো rewarded-এর মাঝে **১ মিনিট** cooldown।
- বাটনটা লাইভ অবস্থা দেখায়: "Unlocked · 9:42 left" / "Next ad in 0:35" / "Loading ad…"
- বাটন স্ক্রিনে আসতেই অ্যাড প্রিলোড হয়।
- লোড হওয়া অ্যাড **৫৫ মিনিটের বেশি পুরনো** হলে বাদ।
- আনলক SharedPreferences-এ সেভ থাকে, অ্যাপ বন্ধ করে খুললেও থাকে।
  ঘড়ির সময় পাল্টে কেউ ঠকাতে না পারে, সেই চেক-ও আছে।

### Countdown স্ক্রিন (`AdCountdownPage`)
- পুরো স্ক্রিন, opaque। নিচে কিছু দেখা যায় না।
- "Ad starts in" → বড় সংখ্যা আর গোল progress ring → "Loading advertisement..."
- সব ট্যাপ আটকে রাখে। Back বাটন আর swipe-back কাজ করে না।
- অ্যাড **লোড হয়ে তৈরি থাকলে তবেই** countdown দেখায়। ফাঁকা countdown কখনো আসে না।
- অ্যাড 1.5 সেকেন্ডের মধ্যে না আসলে countdown নিজে থেকে বন্ধ হয়, অ্যাপ স্বাভাবিকভাবে চলে।

---

## ৩. অ্যাড ক্লাসগুলো কীভাবে বানানো

```
lib/
├── ads_config.dart                  ← সব Ad Unit ID + provider সুইচ
├── core/
│   ├── ads_service.dart             ← মূল ইঞ্জিন (load/show সব এখানে)
│   ├── ads/
│   │   ├── ads.dart                 ← barrel export
│   │   ├── ad_policy.dart           ← সব টাইমিং/নিয়ম এক জায়গায়
│   │   ├── ad_frequency.dart        ← frequency cap হিসাব
│   │   ├── ad_consent.dart          ← UMP (GDPR) + iOS ATT
│   │   ├── ad_countdown_page.dart   ← অ্যাডের আগের countdown স্ক্রিন
│   │   ├── interstitial_route_observer.dart ← কখন interstitial দেখাবে
│   │   └── ad_logger.dart           ← debug লগ
│   └── widgets/
│       ├── adaptive_banner.dart     ← AdaptiveBanner + BannerAbove
│       └── pro_gate_popup.dart      ← showProGate() (সাবস্ক্রিপশন + rewarded)
├── features/rewards/
│   ├── pro_feature.dart             ← কোন কোন ফিচার Pro (enum)
│   ├── reward_unlocks.dart          ← আনলক state + RewardPolicy
│   └── reward_unlock_button.dart    ← "Watch ad → unlock" বাটন
└── ui/widgets/action_helpers.dart   ← runProAction()
```

### `ads_config.dart` — `AdsConfig`
- `enum AdProvider { admob, adManager, meta }` আর `const adProvider = AdProvider.admob;`
  এক লাইন বদলালেই পুরো অ্যাপ AdMob থেকে Ad Manager-এ চলে যায়।
- প্রতিটা ফরম্যাটের **Android + iOS আলাদা real ID** + Google test ID।
- `effectiveBannerAdUnitId` ইত্যাদি getter: debug হলে test ID, release হলে real ID, provider অনুযায়ী।
- `const adsConfig = AdsConfig(debug: kDebugMode);` গ্লোবাল instance।

### `AdPolicy` — সব নিয়ম এক জায়গায়
`abstract final class`, শুধু `static const` মান। টিউন করতে শুধু এই ফাইল বদলাতে হয়।

| মান | কী করে |
|---|---|
| `countdownDuration = 2s` | অ্যাডের আগের countdown |
| `interstitialMinInterval = 2m` | দুটো interstitial-এর মাঝে |
| `interstitialMinDwell = 10s` | স্ক্রিনে ন্যূনতম থাকার সময় |
| `interstitialMinScreensBetween = 0` | স্ক্রিন-গণনার নিয়ম (0 = বন্ধ) |
| `appOpenShowCooldown = 3m` | দুটো App Open-এর মাঝে |
| `appOpenMinBackground = 30s` | ন্যূনতম background সময় |
| `appOpenAdMaxAge = 4h` | ক্যাশ করা App Open-এর মেয়াদ |
| `postNavigationSettleDelay = 600ms` | Back-এর পরে অপেক্ষা |
| `resumeSettleDelay = 800ms` | Resume-এর পরে অপেক্ষা |
| `adPresentationTimeout = 1500ms` | অ্যাড না আসলে countdown বন্ধ |
| `pendingLoadWaitTimeout = 8s` | চলমান লোডের জন্য অপেক্ষা |
| `interstitialRoutes = {'site_detail'}` | কোন স্ক্রিন থেকে বের হলে interstitial |

### `AdFrequency`
- `_lastInterstitialShownAt`, `_lastAppOpenShownAt`, `_screensSinceLastInterstitial` রাখে।
- `canShowInterstitial`, `isAppOpenCoolingDown`, `recordInterstitialShown()`, `recordAppOpenShown()`, `recordScreenNavigation()`।
- অ্যাড **সত্যি বন্ধ হওয়ার পরে** (dismiss callback-এ) record হয়, শুধু show() ডাকলে না।

### `AdConsent` (UMP + ATT)
- `gather()`: অ্যাপ খোলার সময় একবার consent ফর্ম দেখায় (শুধু EEA/UK ইত্যাদিতে)। একসাথে একাধিক কল এলে একটাই চলে।
- `requestTrackingAuthorization()`: শুধু iOS, UMP-এর পরে, SDK চালুর আগে।
- `canRequestAds()`, `isPrivacyOptionsRequired()`, `showPrivacyOptions()`।
- Debug টেস্ট: `--dart-define=UMP_EEA=true` দিলে EEA ধরে প্রতিবার ফর্ম দেখায়।

### `AdsService` — মূল ইঞ্জিন (~1000 লাইন)
Riverpod-এ `adsServiceProvider` হিসেবে একটা instance।

**Initialization**
- `initialize()`: idempotent। আগে consent → ATT → তারপর `MobileAds.instance.initialize()`।
  init ফেল করলেও `_initialized = true` রাখে, যাতে অ্যাপ আটকে না যায়।
- `canLoadAds()` / `_ensureInitialized()`: প্রতিটা লোডের আগে consent চেক।
  পরে consent দিলে SDK তখন চালু হয়।

**প্রতিটা ফরম্যাটের জন্য একই প্যাটার্ন**
- স্টেট: `_xxxAd`, `_xxxLoadedAt`, `_xxxLoading`, `_xxxLoadCompleter`।
- `loadXxx()`: fire-and-forget, কখনো throw করে না। আগে থেকে অ্যাড থাকলে বা লোড চললে কিছু করে না।
- `loadXxxWithRetry()`: সর্বোচ্চ ৩ বার, প্রতিবার callback-এর জন্য অপেক্ষা (১৫s timeout), মাঝে ২s বিরতি।
- দেখানোর পরে বা ফেল করলে `_scheduleXxxReload()`: ২s পরে পরের অ্যাড লোড।
- মেয়াদ চেক: App Open ৪ ঘণ্টা, Rewarded ৫৫ মিনিট।

**Global mutex**
- `_isFullScreenAdActive`: একসাথে **একটার বেশি full-screen অ্যাড কখনো না**।
- countdown শুরুর **আগেই** lock নেয়, অ্যাড dismiss/fail callback-এ ছাড়ে।
- `_lastFullScreenClosedAt` + `_postAdQuietPeriod (5s)`: একটার পরে আরেকটা অ্যাড চেইন হয় না।

**শেয়ার্ড pipeline `_runFullScreenAd()`** (App Open আর Interstitial দুটোই এটা ব্যবহার করে)
```
gate() চেক → mutex নাও → চলমান লোডের জন্য অপেক্ষা → prepareAd() (অ্যাড আছে কি না, মেয়াদ)
  → অ্যাড না থাকলে চুপচাপ false (countdown দেখায় না)
  → AdCountdownPage.show()
      → শেষ হলে _handOverToAd(): presentAd() + 1.5s-এর মধ্যে onAdShowed আসল কি না
  → finally: অ্যাড স্ক্রিনে না আসলে mutex ছেড়ে দাও
```
- `_handOverToAd()` একটা `Completer<bool> _adPresentation` দিয়ে জানে প্ল্যাটফর্ম অ্যাড সত্যি স্ক্রিন নিয়েছে কি না।
- কমন callback: `_onFullScreenShown`, `_onFullScreenClosed`, `_onFullScreenFailedToShow`।

**Rewarded**
- `showRewardedAd(onEarned:)` → `RewardedAdResult { earned, dismissed, unavailable, busy }` ফেরত দেয়।
- অ্যাড না থাকলে লোড করে সর্বোচ্চ ৮s অপেক্ষা।
- ক্যাশ থেকে অ্যাড বের করে নেয় (একটা rewarded একবারই দেখানো যায়)।
- `onEarned` একবারই কল হয় (`earned` ফ্ল্যাগ)।

**Lifecycle**
- `handleAppDetached()`: অ্যাপ বন্ধ হলে ক্যাশ করা App Open বাদ দেয়।

### `InterstitialRouteObserver` (NavigatorObserver)
- go_router-এর `observers`-এ বসানো।
- `didPush`: স্ক্রিন গণনা; eligible রুট হলে খোলার সময় সেভ + interstitial প্রিলোড।
- `didPop`: ১০s-এর বেশি থাকলে → 600ms অপেক্ষা → `showInterstitialAd(cancelOnInteraction: true)`।
- `_pending` ফ্ল্যাগ: তাড়াতাড়ি পরপর Back করলে দুবার schedule হয় না।
- `isPro` একটা ফাংশন হিসেবে নেয়, যাতে Pro স্ট্যাটাস সবসময় সর্বশেষটা পড়ে।

### `AdCountdownPage`
- `static Future<bool> show(...)`: root navigator-এ opaque route push করে। সম্পূর্ণ হলে `true`, বাতিল হলে `false`।
- একটাই `AnimationController` দিয়ে ring আর সংখ্যা দুটোই চলে (60fps)।
- `PopScope(canPop: false)` + `Listener(HitTestBehavior.opaque)`।
- `_resolved` ফ্ল্যাগ: শেষ হওয়া বা বাতিল একবারই হয়।

### `AdaptiveBanner` (ConsumerStatefulWidget)
- `AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(width)`।
- `_generation` কাউন্টার: পুরনো বা বাতিল হওয়া request-এর callback চিনে সেই অ্যাড dispose করে (leak হয় না)।
- `_pendingAd` আর `_ad` আলাদা, দুটোই `_releaseAd()`-এ dispose।
- `ref.listen(isProProvider)`: Pro হলে সাথে সাথে ব্যানার সরায়।
- AdMob (`BannerAd`) আর Ad Manager (`AdManagerBannerAd`) দুটোই সাপোর্ট।

### `AdLogger`
- `enum AdEvent` (loaded, loadFailed, countdownStarted, showing, closed, blocked, skipped …)।
- শুধু debug-এ প্রিন্ট: `[Ads] Ad Loaded | interstitial`। Release-এ কিছুই না।

### Pro / Rewarded অংশ
- `ProFeature` enum: deploys, siteSettings, envVars, hooks, forms, snippets (label, description, icon সহ)।
- `RewardPolicy`: `unlockDuration = 10m`, `cooldown = 1m`।
- `RewardUnlockNotifier`: `grant(feature)`, SharedPreferences-এ সেভ, Analytics লগ।
- `showProGate(context, ref, feature:)`: Pro বা আনলক থাকলে সরাসরি `true`, না হলে bottom sheet (প্ল্যান + rewarded বাটন)।
- `runProAction(context, ref, feature:, action:, successMessage:)`: যেকোনো Pro কাজ এটা দিয়ে মোড়ানো।
  আগে gate, তারপর লোডিং ডায়ালগসহ কাজ।

### `main.dart`-এ ওয়্যারিং
1. Firebase → SharedPreferences → `runApp`।
2. আগে সাবস্ক্রিপশন init (যাতে `isPro` জানা থাকে) → তারপর `ads.initialize()` → App Open প্রিলোড।
3. `WidgetsBindingObserver.didChangeAppLifecycleState`:
   - `paused/hidden` হলে background-এ যাওয়ার সময় সেভ।
   - `resumed` হলে `canShowAppOpenOnResume()` → 800ms → `showAppOpenAd(cancelOnInteraction: true)` → সবসময় পরেরটা লোড।
   - `detached` হলে `handleAppDetached()`।

---

## ৪. নতুন অ্যাপে কপি করার চেকলিস্ট

- [ ] `lib/core/ads/` পুরো ফোল্ডার + `ads_service.dart` + `ads_config.dart` + `adaptive_banner.dart` কপি।
- [ ] `ads_config.dart`-এ নতুন অ্যাপের Android/iOS real ID বসাও (কোথাও test ID রয়ে গেল কি না দেখে নাও)।
- [ ] `AndroidManifest.xml` / `Info.plist`-এ AdMob App ID; iOS-এ `NSUserTrackingUsageDescription` + SKAdNetwork IDs।
- [ ] AdMob → Privacy & messaging-এ GDPR মেসেজ publish করো।
- [ ] `AdPolicy.interstitialRoutes`-এ নতুন অ্যাপের "কাজ শেষ হওয়ার" স্ক্রিনের route নাম দাও, আর সেই route-এ `name` সেট করো।
- [ ] Router-এ `InterstitialRouteObserver` যোগ করো।
- [ ] `main.dart`-এ lifecycle observer আর init-এর ক্রম (সাবস্ক্রিপশন → অ্যাড) কপি।
- [ ] Settings-এ "Privacy Options" বাটন।
- [ ] থিমের রং অনুযায়ী `AdCountdownPage`-এর `AppTheme` রেফারেন্স ঠিক করো।
- [ ] Rewarded দরকার হলে `ProFeature` enum নতুন অ্যাপের ফিচার দিয়ে বানাও।

## ৫. জানা সমস্যা
- `realNativeAdUnitId`-এ এখনো Google-এর **টেস্ট আইডি**। Native এখন কোথাও ব্যবহার হয় না, কিন্তু চালু করার আগে আসল আইডি বসাতে হবে।
- `netlify-keystore.jks` git-এ track হচ্ছে। `.gitignore`-এ দিয়ে `git rm --cached` করা উচিত।
- `AdsService.initialize()`-এ debug test device ID হার্ডকোড করা (শুধু debug-এ চলে, তাই সমস্যা নেই, তবে নতুন অ্যাপে নিজের ডিভাইসের আইডি দিও)।
