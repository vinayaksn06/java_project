# Good Goods

Good Goods is a mobile-ready storefront packaged as an Android app with Capacitor. Supabase provides the product catalog and order API. Orders are guest checkouts with delivery details; the database calculates prices and stores orders as `payment_pending`. No payment is collected.

## Supabase setup

Project `e-cart` has been created on the Free plan in South Asia (Mumbai). Its project reference is `nhdtmudrslkvgkkjemlc`, and its URL is `https://nhdtmudrslkvgkkjemlc.supabase.co`.

The storefront migration has been applied to this project. For a fresh environment, run [`supabase/migrations/20261224000000_storefront.sql`](./supabase/migrations/20261224000000_storefront.sql) in the Supabase SQL Editor.

Copy the Project URL and the **publishable/anon** key from the Supabase project API settings for local builds. These are intended for a client app; never put a `service_role` key in this app or repository. Copy `.env.example` to `.env` and set `SUPABASE_URL` and `SUPABASE_ANON_KEY`.

The migration seeds the current catalog, enables row-level security, permits public reads only for active products, and exposes a validated `create_order` RPC. Orders and delivery information cannot be read or changed through the public table API. The RPC recalculates totals from database prices. Promo codes remain `SAVE10`, `WELCOME15` (₹100 minimum), and `FREESHIP`; shipping remains ₹5.95 below ₹75. Tax is intentionally zero until the shop's applicable tax rules are configured.

## Build the web assets

Install Node.js 24 or newer, then:

```powershell
npm install
npm run build
```

`npm run build` writes the Capacitor web bundle to `www`. If Supabase values are absent, it creates a demo build and checkout stays disabled.

## Build an Android APK

Install Node.js 24+, JDK 21, and the Android SDK. Then:

```powershell
npm install
npm run build
npx cap add android
npx cap sync android
cd android
.\gradlew.bat assembleDebug
```

The installable debug APK is written to `android\app\build\outputs\apk\debug\app-debug.apk`. The generated `android` directory and APK are ignored by Git; the app source, Capacitor configuration, Supabase migration, and build workflow are version controlled.

## Publish the website with Netlify

The repository includes a Netlify build configuration. Push it to GitHub, then in Netlify choose **Add new site** → **Import an existing project** and connect the repository. Netlify uses `npm run build` and publishes the generated `www` directory.

Before deploying, set `SUPABASE_URL` and `SUPABASE_ANON_KEY` in the site's **Site configuration → Environment variables**. Both are required for a production build; use the Supabase publishable/anon key, never the `service_role` key. Trigger a deploy after saving the variables. Netlify will provide a public `*.netlify.app` URL; you can add a custom domain in the site's domain settings.

## GitHub Actions APK

Push this repository to GitHub and add repository Actions secrets named `SUPABASE_URL` and `SUPABASE_ANON_KEY`. The workflow builds a debug APK on pushes to `main`, pull requests, or manual dispatch, then uploads it as the `good-goods-debug-apk` workflow artifact. A store-distributable release also needs an Android signing keystore and a release-signing workflow; do not commit signing credentials.

## Scope and launch requirements

- Orders are saved in Supabase but remain unpaid. Add and configure a payment provider before accepting paid orders.
- Tax is not configured. Confirm the correct tax and shipping rules before using this for live sales.
- Configure Supabase Auth only if customer accounts/order history are required; this build supports guest orders.
- The project ID is `com.goodgoods.shop`. Change `capacitor.config.json` before the first Android platform generation if a different Android ID is needed.
