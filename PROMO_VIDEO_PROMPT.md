# NETLIFY MANAGER — PREMIUM APP PROMO / MOTION DESIGN VIDEO

Create a highly polished motion-graphic promo video for my Flutter Android app **Netlify Manager**.

It should feel like a premium developer-tool launch film crossed with a motion-design showreel, not a slideshow or a template ad.

The viewer should come away knowing:

* What the app does: manage Netlify sites and deploys from an Android phone
* That it does real work: trigger, publish, cancel and roll back deploys, manage env vars, hooks, forms and snippets
* That the UI is polished
* That it's built for developers

---

# 1. SOURCE MATERIAL

I will provide:

1. Android ADB screen recordings (`adb shell screenrecord`)
2. Screenshots from the app
3. The Netlify Manager app icon (`assets/logo.png`)
4. Optional feature graphic
5. Optional extra recordings

**The supplied screenshots and recordings are the real UI. Use them as the main visual source.**

* Do NOT redesign, invent, replace or hallucinate app screens.
* Do NOT create fake buttons, statistics, dashboards, settings or features.
* You MAY animate the real UI creatively: zoom, pan, crop, 3D perspective, parallax, masks, device frames, depth of field, floating panels, light sweeps, and camera moves.
* The UI itself must stay visually accurate.

---

# 2. PRODUCT

| | |
|---|---|
| Name | **Netlify Manager** |
| Package | `com.oradevs.netlify_manager` |
| Category | Tools / Developer Tools |
| Platform | Android (built with Flutter) |
| Concept | Manage your Netlify sites directly from your phone using the Netlify REST API and your own Personal Access Token |
| Audience | Developers, DevOps engineers, agencies, anyone shipping sites on Netlify |

Netlify Manager is a **third-party app**, not an official Netlify product. The video must never imply otherwise.

---

# 3. WHAT THE APP ACTUALLY CONTAINS (ground truth)

Only these screens and features exist. Use the exact on-screen labels in callouts.

### Onboarding (5 pages)
"Manage Your Sites" → "Track Deployments" → "Environment Variables" → "Webhooks & Forms" → "Get Started"

### Auth screen
* Title "Netlify Manager", subtitle "Manage your Netlify sites on the go"
* **Personal Access Token** field (obscured by default, with a show/hide toggle)
* **Connect to Netlify** button
* **Demo Login** button (loads a demo account, which is safe to film)

### My Sites (home)
* A card list of every Netlify site, with an **HTTPS** badge
* Pull-to-refresh
* An **API rate-limit warning** banner when requests run low

### Site detail: bottom bar **Dashboard · Overview · Deploys · Settings**

**Dashboard tab**
* Site header with **Visit Site** and **Admin** buttons
* **Deploy Activity**: pills for **Total / Published / Failed / Building**, a **Success rate** bar, and a **Last 20 deploys** strip
* **Quick Access** tiles: **Environment Variables · Forms · Hooks · Snippets**

**Overview tab**
* Site ID, Default Domain, Managed DNS, Created, Last Updated
* **Build Settings**: Repository, Branch, Build Command, Publish Dir, Build Image
* **Edit settings** (site name, build command, publish directory)
* **Clear CDN cache**

**Deploys tab** (the hero feature)
* **Trigger Deploy** and **Clear Cache** (clear the cache and deploy) buttons
* Deploy history with status badges (Published / Building / Failed) and a **LIVE** badge on the current deploy
* A live status banner while a deploy builds (the app polls its status)
* A "Deploy actions" menu on each deploy: **Open deploy preview · Copy deploy ID · Publish deploy** (rollback) **· Cancel deploy · Lock / Unlock auto publishing · Delete deploy**
* A banner that shows when auto publishing is locked

**Environment Variables**: list the variables, **Add variable**, **Set value** per deploy context, copy the key or value, delete

**Forms**: forms and their submissions, delete a submission, delete a form

**Hooks**: **Build hooks** ("URLs that start a new build when called") plus **Deploy notifications** (email, webhook and Slack alerts), **Add hook**

**Snippets**: injected scripts, **Add snippet** ("inject a script into every page")

### Settings
* Plan badge (**FREE** or **PRO**)
* **Upgrade to Pro** and **Restore Purchases**
* Account info and a masked token (`••••••••`)
* Logout

### Pro ("Upgrade to Pro" bottom sheet, gold crown, "Unlock powerful features")
The exact benefits, and the ONLY ones to show:

1. Ad-free experience
2. Trigger, publish & roll back deploys
3. Manage environment variables
4. Build hooks & notifications
5. Form submissions & snippets

Plans: Monthly, Yearly and Lifetime. **Do not show prices** because they vary by region.

### Free tier
The free tier shows banner and interstitial ads, and Pro removes them. The free tier can browse sites and deploys, while Pro actions show the Upgrade sheet.

### Do NOT claim (these are not in the current app)
* ZIP upload deploys (the feature is disabled)
* Build logs, log streaming or analytics charts
* Push notifications to the phone
* Creating or deleting sites
* Team or multi-account management
* Anything described as "official" Netlify

---

# 4. VISUAL STYLE

Premium SaaS commercial, developer-tool ad, mobile showcase, and high-end UI presentation all at once.

### Palette: match the app's real theme
| Role | Color |
|---|---|
| Background | `#13131F` (deep ink) |
| Surface / cards | `#1E1E2E` / `#2A2A3E` |
| Primary teal | `#00AD9F` |
| Accent cyan (glows, data lines) | `#32E6E2` |
| Deep teal (gradients) | `#014847` |
| Pro gold (Pro section only) | `#FFD700` → `#FFA000` |
| Status | success `#66BB6A`, building `#FFA726`, failed `#FF6B6B` |
| Text | soft white |

Use gradients and glow with restraint. The teal/cyan accents should feel like they come from the app's own UI.

### Characteristics
Dark, cinematic, with glassmorphism, soft volumetric glow, subtle particles, 3D UI layers, depth, smooth camera, clean type, and high contrast. Keep it minimal but energetic.

### Avoid
Cheap templates, a corporate slideshow feel, excessive glitch, particles everywhere, cartoon styling, stock footage, fake screens, and overloaded text.

---

# 5. SHOT LIST (target 40 s, 9:16 master)

### 0:00–0:04 · HOOK / LOGO
* Darkness. Faint cyan particles drift; a subtle grid or network fades in.
* The Netlify Manager icon emerges with a cinematic 3D orbit, soft teal glow, subtle reflection and controlled light rays.
* Kinetic type: **NETLIFY MANAGER** → **Manage Netlify sites from your phone.**
* Sound: a low swell, then an elegant impact on the logo lock.

### 0:04–0:08 · INTO THE APP
* The logo collapses into a glowing line, the line traces an Android device silhouette, and the screen fills with the real app.
* Use the real **Auth screen**: the token field types in (obscured dots only), then **Connect to Netlify** is tapped.
* A lock and network pulse travels outward, and the screen resolves into **My Sites**.
* Text: **Connect securely with your Personal Access Token.**
* If the footage shows Demo Login, you may use it instead. Never show a token in plain text.

### 0:08–0:14 · YOUR SITES
* The phone at a subtle perspective angle, with a slow push-in. Real site cards cascade in with parallax.
* Callouts point at the real site card and the **HTTPS** badge without covering the UI.
* Text: **YOUR SITES** → **Every Netlify project, in your pocket.**

### 0:14–0:19 · SITE DASHBOARD
* A tapped site card expands (card-expansion or mask reveal) into the **Dashboard** tab.
* Macro zoom on **Deploy Activity**: the Total / Published / Failed / Building pills pop in sequence with soft pulses, the **Success rate** bar fills, and the **Last 20 deploys** strip sweeps left to right.
* A quick pan across the **Overview** tab: domain, Managed DNS, Build Settings.
* Text: **Everything you need.** → **Status. Domains. Build settings.**

### 0:19–0:27 · DEPLOYS (most dynamic sequence)
* A fast camera push into the **Deploys** tab, with vertical timeline motion down the deploy history.
* A pulse on the **LIVE** badge and on each status badge as it lands.
* **Trigger Deploy** is tapped, and the real "Deploy … is building" banner animates in with a rhythmic pulse synced to the beat.
* Open the **Deploy actions** menu and highlight **Publish deploy** as a one-tap rollback.
* Text: **DEPLOYMENTS** → **Trigger. Publish. Roll back.** → **Deploy from anywhere.**
* Only show trigger, publish or cancel if they're in the footage.

### 0:27–0:32 · MANAGEMENT MONTAGE (about 1 s per screen)
Dashboard **Quick Access** tiles act as the hub, and each tile match-cuts into its real screen:
**Environment Variables → Forms → Hooks → Snippets → Clear CDN cache / Edit settings**
* Use directional wipes, 3D card flips, zoom-throughs and light sweeps, with short labels: **ENV VARS · FORMS · BUILD HOOKS · SNIPPETS**
* Blur env var values if any of them are real.

### 0:32–0:35 · POWERED BY THE NETLIFY API (generated motion graphics, allowed)
* An abstract flow: phone, then a secure HTTPS request (a glowing data line), then a conceptual cloud node, then a response travelling back, then the phone UI refreshing.
* Keep it conceptual. Don't depict real Netlify infrastructure or use Netlify's logo as your own branding.
* Text: **Powered by the Netlify API** → **No backend. Your token. Your control.**
  (These claims are accurate: the app talks directly to `api.netlify.com` and stores the token in encrypted secure storage.)

### 0:35–0:38 · UPGRADE TO PRO
* A clean transformation: a free-tier screen with the real ad banner, then a gold light sweep, then the same screen with no ads.
* Show the real **Upgrade to Pro** sheet with the crown rising, glass depth and a soft gold glow, and the 5 real benefit rows animating in one by one.
* Text: **Go Pro**
* Only the 5 benefits listed in section 3. No prices.
* Ads must never be the focus. Show them briefly and only as the "before".

### 0:38–0:44 · FINAL HERO
* The logo sits center, with floating fragments of real UI behind it (a site card, deploy pills, a LIVE badge), teal atmosphere and gentle particles.
* **NETLIFY MANAGER** (large) → **Manage Netlify sites from your phone.** → **Built for developers.**
* End card: **Available on Google Play**, using the official Google Play badge ONLY if I supply it. Otherwise use plain text.
* A small disclaimer line: *"Not affiliated with Netlify, Inc."*

### Optional rapid showreel (5–8 s)
If the pacing allows, add a 0.5–1 s-per-screen burst before the hero shot: Sites, Dashboard, Deploys, Env, Hooks, Forms, Snippets, Settings (PRO badge). Use match cuts, whip pans, morphing masks and motion blur. The UI must stay readable.

---

# 6. MOTION DESIGN

* Motion should be physically believable: eased curves, springs with subtle overshoot, momentum, and controlled motion blur.
* Moving cards get a slight scale, slight perspective and a soft shadow.
* Never plain crossfades between screens. Use spatial transitions (push, expand, 3D rotate, mask reveal, match cut).
* The camera treats the UI as a 3D object: push-in, pull-out, orbit, tilt, pan, macro zoom, depth transitions.
* Keep a clear visual hierarchy so the viewer always knows where to look.

# 7. TYPOGRAPHY

* A bold geometric heading (e.g. Space Grotesk, Sora or Inter Tight), a clean sans body, and optionally a mono accent (JetBrains Mono) for API and developer beats.
* Large kinetic headlines, short phrases, no paragraphs.
* Approved lines: **YOUR SITES · DEPLOY FROM ANYWHERE · TRIGGER. PUBLISH. ROLL BACK. · MANAGE YOUR PROJECTS · POWERED BY THE NETLIFY API · BUILT FOR DEVELOPERS · GO PRO**

# 8. SOUND DESIGN

* Music: modern electronic, futuristic, premium and energetic but not aggressive EDM. About 110–124 BPM, so cuts land on beats.
* SFX: UI clicks on taps, digital pulses on status badges, whooshes on camera moves, soft sub hits on section changes, data-transmission textures in the API section, a confirmation chime on "Deploy published" or the Pro unlock.
* The logo reveal gets a strong but elegant impact.
* Sync every major UI movement to a sound.

---

# 9. REAL FOOTAGE RULES

**Preserve:** UI structure, text, colors, icons, buttons, navigation, site names (if public or demo), deploy info and real functionality.

**You may:** crop, scale, rotate, animate, mask, highlight, frame in a device, add lighting and shadows, add parallax and camera movement, and blur sensitive info.

**You must not:** change functionality, invent screens, buttons, data, deploy results, benefits, analytics or security claims, or restyle the UI into another product.

# 10. PRIVACY (check every frame)

Mask or blur before use:

* Personal Access Tokens (auth field if revealed, the Settings token row)
* **Account email and name** on the Settings screen
* **Site IDs and deploy IDs** (Overview tab, deploy cards, "Deploy xxxxxxxx… is building" banner)
* Private domains, repo URLs and branch names (Overview → Build Settings)
* Env var **values**
* Form submission contents (these may contain personal data)
* Build hook URLs (these are secret trigger URLs)
* Notification emails and webhook URLs

Recommended: record all footage with **Demo Login** so no private data is on screen in the first place.

---

# 11. LENGTH & FORMATS

* **Length:** 30–45 s (target 40 s)
* **Master:** 9:16 vertical, 1080×1920, 30 or 60 fps (Play Store promo, Shorts, Reels, TikTok)
* **Secondary:** 16:9, 1920×1080 (YouTube, website). Place the phone off-center with the type opposite.
* **Optional:** 1:1, 1080×1080
* Keep type and key UI inside the central safe area so every crop works.

---

# 12. FINAL CHECKLIST (before render)

1. All app UI comes from the real app footage. Only the API section uses generated graphics.
2. Every token, email, ID, hook URL, env value and submission is masked.
3. The name is spelled **Netlify Manager** everywhere.
4. No claims beyond section 3 (no ZIP upload, logs, push notifications, prices or "official").
5. The "Not affiliated with Netlify, Inc." line is on the end card.
6. Type is readable on a phone at arm's length.
7. Transitions are smooth and spatial, with no plain crossfades.
8. Audio hits are synced to UI motion.
9. The CTA is clearly visible for at least 2 s.
10. Export the 9:16 master and keep the project adaptable to 16:9.

**Priority: real product → clear storytelling → beautiful motion → premium finish.**
The final impression should be: *"This is a serious mobile management tool for Netlify."*

---

# APPENDIX: CAPTURING FOOTAGE

```bash
# Record (max 180 s per clip); repeat per section
adb shell screenrecord --bit-rate 12000000 /sdcard/nm_deploys.mp4
adb pull /sdcard/nm_deploys.mp4

# Screenshot
adb exec-out screencap -p > nm_sites.png
```

Suggested clips: onboarding swipe; auth → Demo Login → My Sites; open a site → Dashboard; Overview scroll; Deploys → Trigger Deploy → building banner → deploy actions menu; Quick Access → Env / Forms / Hooks / Snippets; Settings (FREE badge) → Upgrade to Pro sheet; one free-tier screen showing the banner ad; the same screen on a Pro build (ad-free).
